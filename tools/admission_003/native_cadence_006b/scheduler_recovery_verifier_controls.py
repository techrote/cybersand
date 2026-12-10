#!/usr/bin/env python3
"""Synthetic Git/ZIP custody controls; never executes the application."""
from __future__ import annotations
import argparse
from copy import deepcopy
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import warnings
import zipfile


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--verifier", type=Path, required=True)
    p.add_argument("--scratch", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    spec = importlib.util.spec_from_file_location("synthetic_recovery_verifier", args.verifier)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    results = []
    def encoded(value): return (json.dumps(value, sort_keys=True)+"\n").encode()
    def hash_bytes(data): return hashlib.sha256(data).hexdigest()
    with tempfile.TemporaryDirectory(prefix="006b-recovery-controls-", dir=args.scratch) as temp:
        root = Path(temp); repo = root/"repo"; repo.mkdir()
        workspace = root/"workspace"; (workspace/"evidence/extracted").mkdir(parents=True)
        def git(*a): return subprocess.check_output(["git", *a], cwd=repo, stderr=subprocess.PIPE).decode().strip()
        git("init", "--initial-branch=base"); git("config", "user.name", "Synthetic recovery control")
        git("config", "user.email", "synthetic@example.invalid")
        (repo/"prior.txt").write_text("Raw parent exists before the synthetic B boundary.\n")
        git("add", "."); git("commit", "-m", "Synthetic prior history")
        prior = git("rev-parse", "HEAD")
        baseline_binary = b"Synthetic authenticated baseline native binary\n"
        baseline_provenance = encoded({"size": len(baseline_binary), "sha256": hash_bytes(baseline_binary)})
        provenance_path = repo/"godot/addons/cybersand_native/runtime-provenance.linux.json"
        provenance_path.parent.mkdir(parents=True)
        provenance_path.write_bytes(baseline_provenance)
        text = "".join(f"controlled-line-{i:06d}: repeated baseline source bytes\n" for i in range(10000))
        (repo/"controlled.txt").write_text(text); git("add", "."); git("commit", "-m", "Synthetic baseline")
        base = git("rev-parse", "HEAD"); m.BASE = base
        git("checkout", "-b", "middle"); (repo/"controlled.txt").write_text(text.replace("000101", "changed101"))
        git("commit", "-am", "Synthetic intermediate"); middle = git("rev-parse", "HEAD")
        middle_bundle = root/"middle.bundle"; git("bundle", "create", str(middle_bundle), "base..middle")
        git("checkout", "-b", "donor")
        (repo/"controlled.txt").write_text(text.replace("000101", "changed101").replace("000205", "changed205"))
        (repo/"new.txt").write_text("new source input\n"); git("add", "."); git("commit", "-m", "Synthetic donor")
        source, tree = git("rev-parse", "HEAD"), git("rev-parse", "HEAD^{tree}")
        bundle = root/"good.bundle"; git("bundle", "create", str(bundle), "base..donor")
        def bundle_control(name, path, chosen=source, chosen_tree=tree, positive=False):
            scratch = root/name; scratch.mkdir()
            try: value = m.verify_bundle(path, repo, chosen, chosen_tree, scratch)
            except ValueError as error:
                assert not positive, (name, error)
                results.append({"case": name, "rejected": True, "reason": str(error)})
            else:
                assert positive, name
                results.append({"case": name, "passed": True, "original_objects": value["original_pack_objects"],
                                "resolved_bases": value["resolved_thin_bases"]})
        bundle_control("complete_thin_bundle", bundle, positive=True)
        raw_prior = root/"raw-prior.bundle"
        raw_prior.write_bytes(bundle.read_bytes().replace(("-"+base).encode(), ("-"+prior).encode(), 1))
        (repo/".git/shallow").write_text(base+"\n")
        try: bundle_control("raw_history_ancestor_under_shallow_boundary", raw_prior, positive=True)
        finally: (repo/".git/shallow").unlink()
        bundle_control("wrong_selected_source", bundle, chosen=base)
        bundle_control("wrong_selected_tree", bundle, chosen_tree="0"*40)
        missing = root/"missing.bundle"
        missing.write_bytes(middle_bundle.read_bytes().replace((middle+" refs/heads/middle").encode(), (source+" refs/heads/middle").encode(), 1))
        bundle_control("missing_objects_despite_available_alternate", missing)
        undeclared = root/"undeclared.bundle"; git("bundle", "create", str(undeclared), "middle..donor")
        undeclared.write_bytes(undeclared.read_bytes().replace(("-"+middle).encode(), ("-"+base).encode(), 1))
        bundle_control("undeclared_post_baseline_delta_base", undeclared)
        corrupt = root/"corrupt.bundle"; data = bytearray(bundle.read_bytes()); data[-1] ^= 1; corrupt.write_bytes(data)
        bundle_control("corrupt_actual_pack", corrupt)
        data = io.BytesIO()
        with zipfile.ZipFile(data, "w") as z: z.writestr("original/result.txt", b"exact original observation\n")
        original = data.getvalue(); (workspace/"evidence/original.zip").write_bytes(original)
        observation = b"exact original observation\n"; (workspace/"evidence/extracted/result.txt").write_bytes(observation)
        nested = {"archive": "evidence/original.zip", "member": "original/result.txt",
                  "bytes": len(observation), "sha256": hash_bytes(observation)}
        members = {m.BUNDLE: bundle.read_bytes(), "source/bundle-heads.txt": subprocess.check_output(["git", "bundle", "list-heads", str(bundle)], cwd=repo),
                   "source/bundle-verification.json": encoded({"schema": "cybersand.006b.bundle-custody.v1",
                       "sha256": hash_bytes(bundle.read_bytes()), "required_base_history": base,
                       "actual_prerequisites": [base], "all_prerequisites_in_base_history": True,
                       "required_sources": [{"commit": c, "tree": git("rev-parse", c+"^{tree}"),
                                             "covering_bundle_heads": [source]} for c in (source,middle)]}),
                   "baseline/B-native-linux.so": baseline_binary,
                   "baseline/B-native-linux-provenance.json": baseline_provenance,
                   "006B-HANDOFF.json": encoded({"source": source, "scope": "synthetic"}),
                   "006B-CAUSAL-AND-QUALIFICATION-REPORT.md": b"Synthetic custody control only.\n",
                   "README-START-HERE.md": b"Restore the declared synthetic baseline first.\n",
                   "evidence/original.zip": original,
                   "evidence/ORIGINAL-ARCHIVE-MEMBERS.json": encoded([{"path": "evidence/original.zip", "bytes": len(original), "sha256": hash_bytes(original), "members": [nested]}]),
                   "evidence/EXPANDED-COPY-RECOVERY.json": encoded({"schema": "cybersand.006b.expanded-copies.v1", "copies": [{"expanded_path": "evidence/extracted/result.txt", **nested}]})}
        changed = []
        raw = subprocess.check_output(["git", "diff", "--raw", "--no-abbrev", "--no-renames", "-z", base, source], cwd=repo).split(b"\0")
        for index in range(0, len(raw)-1, 2):
            metadata, name = raw[index].decode().split(), raw[index+1].decode()
            content = subprocess.check_output(["git", "cat-file", "blob", metadata[3]], cwd=repo)
            changed.append({"path": name, "status": metadata[4], "mode": metadata[1], "baseline_blob": metadata[2],
                            "selected_blob": metadata[3], "bytes": len(content), "sha256": hash_bytes(content)})
            members["source/changed-files/"+name] = content
        members["source/changed-files.json"] = encoded({"schema": "cybersand.006b.changed-files.v1", "baseline": base,
                                                         "source": source, "tree": tree, "files": changed})
        def archive_control(name, mutate=None, positive=False, duplicate=False):
            contents = deepcopy(members)
            if mutate: mutate(contents)
            manifest = {"schema": "cybersand.006b.recovery-manifest.v1", "source": source, "tree": tree,
                        "required_base_commit": base, "original_archives": 1, "expanded_copies": 1,
                        "members_excluding_this_manifest": [{"path": n, "bytes": len(b), "sha256": hash_bytes(b)} for n,b in sorted(contents.items())]}
            archive = root/(name+".zip")
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", UserWarning)
                with zipfile.ZipFile(archive, "w") as z:
                    for n,b in contents.items(): z.writestr(n,b)
                    z.writestr(m.MANIFEST, encoded(manifest))
                    if duplicate: z.writestr("README-START-HERE.md", contents["README-START-HERE.md"])
            receipt = root/(name+"-receipt.json")
            receipt.write_bytes(encoded({"bytes": archive.stat().st_size, "sha256": hash_bytes(archive.read_bytes()), "source": source,
                                        "tree": tree, "members": len(contents)+1+int(duplicate), "original_archives": 1, "exact_expanded_copy_aliases": 1}))
            passed = SimpleNamespace(archive=archive, repo=repo, workspace=workspace, expected_source=source,
                                     require_source=[source,middle], receipt=receipt, scratch=root)
            try: value = m.verify(passed)
            except ValueError as error:
                assert not positive, (name,error)
                results.append({"case": name, "rejected": True, "reason": str(error)})
            else:
                assert positive, name
                results.append({"case": name, "passed": True, "members": value["manifest_members_verified"], "aliases": value["exact_aliases_verified"]})
        archive_control("complete_archive", positive=True)
        archive_control("missing_root_deliverable", lambda d:d.pop("README-START-HERE.md"))
        archive_control("duplicate_outer_member", duplicate=True)
        def mutate_json(contents, name, change):
            value = json.loads(contents[name]); change(value); contents[name] = encoded(value)
        archive_control("wrong_alias_bytes", lambda d:mutate_json(d,"evidence/EXPANDED-COPY-RECOVERY.json",lambda a:a["copies"][0].__setitem__("sha256","0"*64)))
        archive_control("wrong_original_member_bytes", lambda d:mutate_json(d,"evidence/ORIGINAL-ARCHIVE-MEMBERS.json",lambda a:a[0]["members"][0].__setitem__("sha256","0"*64)))
        archive_control("wrong_changed_git_object", lambda d:mutate_json(d,"source/changed-files.json",lambda a:a["files"][0].__setitem__("selected_blob","0"*40)))
        archive_control("unlisted_changed_source", lambda d:d.__setitem__("source/changed-files/phantom.txt", b"unlisted source\n"))
        archive_control("traversing_member", lambda d:d.__setitem__("../escaped.txt",b"refused\n"))
        archive_control("wrong_baseline_binary", lambda d:d.__setitem__("baseline/B-native-linux.so", b"other binary\n"))
        archive_control("wrong_baseline_provenance", lambda d:mutate_json(d,"baseline/B-native-linux-provenance.json",lambda a:a.__setitem__("sha256","0"*64)))
        archive_control("wrong_executed_source_tree", lambda d:mutate_json(d,"source/bundle-verification.json",lambda a:a["required_sources"][1].__setitem__("tree","0"*40)))
        archive_control("missing_executed_source", lambda d:mutate_json(d,"source/bundle-verification.json",lambda a:a["required_sources"].pop()))
        archive_control("wrong_executed_source_head", lambda d:mutate_json(d,"source/bundle-verification.json",lambda a:a["required_sources"][1].__setitem__("covering_bundle_heads",[base])))
        archive_control("non_boolean_prerequisite_claim", lambda d:mutate_json(d,"source/bundle-verification.json",lambda a:a.__setitem__("all_prerequisites_in_base_history",1)))
        archive_control("wrong_actual_prerequisite_claim", lambda d:mutate_json(d,"source/bundle-verification.json",lambda a:a.__setitem__("actual_prerequisites",[middle])))
    result = {"schema": "cybersand.006b.independent-recovery-verifier-controls.v1", "status": "passed",
              "verifier_sha256": hashlib.sha256(args.verifier.read_bytes()).hexdigest(),
              "controls_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(), "controls": results,
              "scope": "Synthetic Git/ZIP object custody only; actual application/runtime is not executed"}
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({"status": "passed", "positive": sum(r.get("passed",False) for r in results), "rejections": sum(r.get("rejected",False) for r in results)}))


if __name__ == "__main__":
    main()
