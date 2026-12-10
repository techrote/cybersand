#!/usr/bin/env python3
"""Independent byte, alias and Git-closure verification of the 006B archive.

This does not import the packer or infer scientific admission from file custody.
No runtime, source checkout or original artifact is changed.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import struct
import subprocess
import tempfile
import zipfile

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
MANIFEST = "006B-RECOVERY-MANIFEST.json"
BUNDLE = "source/006B-B-prerequisite.bundle"
MANDATORY = {MANIFEST, BUNDLE, "006B-HANDOFF.json", "006B-CAUSAL-AND-QUALIFICATION-REPORT.md",
             "README-START-HERE.md", "source/changed-files.json", "source/bundle-heads.txt",
             "source/bundle-verification.json", "baseline/B-native-linux.so", "baseline/B-native-linux-provenance.json",
             "evidence/EXPANDED-COPY-RECOVERY.json", "evidence/ORIGINAL-ARCHIVE-MEMBERS.json"}
HEX40 = re.compile(r"[0-9a-f]{40}\Z")
HEX64 = re.compile(r"[0-9a-f]{64}\Z")


def require(value, message):
    if not value:
        raise ValueError(message)


def strict_json(data):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result
    def constant(value):
        raise ValueError("Nonfinite JSON constant: " + value)
    return json.loads(data, object_pairs_hook=unique, parse_constant=constant)


def stream_digest(stream):
    size, digest = 0, hashlib.sha256()
    while block := stream.read(1024*1024):
        size += len(block)
        digest.update(block)
    return size, digest.hexdigest()


def path_digest(path):
    with Path(path).open("rb") as stream:
        return stream_digest(stream)


def canonical_member(name):
    require(type(name) is str and name and "\x00" not in name, "Empty/NUL archive member")
    normalized = name.replace("\\", "/")
    path = PurePosixPath(normalized)
    require(not path.is_absolute() and ".." not in path.parts and not re.match(r"^[A-Za-z]:", normalized),
            "Unsafe archive member: " + name)
    require(path.parts, "Empty normalized archive member")
    return path.as_posix()


def member_index(z):
    result, normalized = {}, set()
    for info in z.infolist():
        name = info.filename
        require(name == info.orig_filename, "Truncated ZIP member name")
        canonical = canonical_member(name)
        require(name not in result and canonical not in normalized, "Colliding ZIP member: " + name)
        result[name] = info
        normalized.add(canonical)
    return result


def exact_digest_fields(row):
    require(type(row["bytes"]) is int and row["bytes"] >= 0 and type(row["sha256"]) is str
            and HEX64.fullmatch(row["sha256"]), "Malformed member digest/size")
    return row["bytes"], row["sha256"]


def verify_bundle(path, repo, source, tree, scratch):
    """Prove original PACK closure while using the repository only for thin bases.

    index-pack may append resolved delta bases. We verify the original byte
    region is unchanged and separate objects by actual pack offsets. Appended
    bases must belong to published B; every needed post-B object must occur in
    the original region, so the repository cannot silently fill a missing new
    object. This avoids copying B's approximately 1.2GB object history.
    """
    env = {**os.environ, "GIT_NO_LAZY_FETCH": "1"}
    def git(*args, cwd=repo, data=None):
        return subprocess.check_output(["git", *args], cwd=cwd, input=data, stderr=subprocess.PIPE, env=env)
    def object_ids(*revisions, cwd, allow_external_leaves=False):
        # A blob:none checkout may omit historical B leaf contents. Their IDs
        # are still bound by the retained tree objects; they are prerequisites,
        # never evidence that a new object was included in this bundle.
        lines = git("rev-list", "--objects", "--no-object-names", "--missing=print-info",
                    *revisions, cwd=cwd).decode().splitlines()
        ids, missing = set(), []
        for line in lines:
            if line.startswith("?"):
                oid, details = line[1:].split(" ", 1)
                require(allow_external_leaves and details.rsplit(" ", 1)[-1] == "type=blob",
                        "Missing commit/tree or post-baseline object prevents recovery proof")
                missing.append(oid)
            else:
                oid = line
            require(HEX40.fullmatch(oid), "Malformed rev-list object identity")
            ids.add(oid)
        return ids, missing
    with path.open("rb") as stream:
        version = stream.readline()
        require(version in (b"# v2 git bundle\n", b"# v3 git bundle\n"), "Unknown Git bundle format")
        heads, prerequisites, capabilities = [], [], []
        while True:
            line = stream.readline()
            require(line, "Unterminated bundle header")
            if line == b"\n": break
            if line.startswith(b"@"):
                capabilities.append(line.rstrip().decode("ascii"))
                continue
            if line.startswith(b"-"):
                value = line[1:].split(b" ", 1)[0].decode("ascii")
                require(HEX40.fullmatch(value), "Malformed bundle prerequisite")
                prerequisites.append(value)
            else:
                value, name = line.rstrip(b"\n").split(b" ", 1)
                value, name = value.decode("ascii"), name.decode("utf-8")
                require(HEX40.fullmatch(value) and name, "Malformed bundle head")
                heads.append({"commit": value, "ref": name})
        offset = stream.tell()
        header = stream.read(12)
    require(set(capabilities) <= {"@object-format=sha1"}, "Unsupported bundle capability")
    require(heads and len({x["ref"] for x in heads}) == len(heads), "Missing/duplicate bundle heads")
    require(len(set(prerequisites)) == len(prerequisites), "Duplicate prerequisite")
    require(source in {x["commit"] for x in heads}, "Selected source is not an advertised bundle head")
    require(len(header) == 12 and header[:4] == b"PACK", "Missing bundle PACK")
    pack_version, original_count = struct.unpack(">II", header[4:])
    require(pack_version in (2, 3), "Unsupported PACK version")
    body_end = path.stat().st_size - offset - 20
    require(body_end >= 12, "Truncated bundle PACK")
    # Do not mistake the input checkout's artificial shallow boundary for the
    # raw parent graph. This view has no shallow file or remote, and writes only
    # its own index/pack; the authenticated repository stays read-only.
    bare = scratch / "bundle-object-verification.git"
    git("init", "--bare", str(bare))
    objects = Path(git("rev-parse", "--git-path", "objects").decode().strip())
    if not objects.is_absolute(): objects = (repo / objects).resolve()
    (bare / "objects/info/alternates").write_text(str(objects)+"\n")
    for prerequisite in prerequisites:
        run = subprocess.run(["git", "merge-base", "--is-ancestor", prerequisite, BASE], cwd=bare,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
        require(run.returncode == 0, "Prerequisite is not supplied by published B: " + prerequisite)
    verified = subprocess.run(["git", "bundle", "verify", str(path)], cwd=bare, capture_output=True, env=env)
    require(verified.returncode == 0, "Git bundle verification refused")
    with path.open("rb") as stream:
        stream.seek(offset)
        indexed = subprocess.run(["git", "index-pack", "--stdin", "--fix-thin", "--keep=006b-independent-verification"],
                                 cwd=bare, stdin=stream, capture_output=True, env=env)
    require(indexed.returncode == 0, "Git rejected actual bundle PACK bytes")
    packs = list((bare / "objects/pack").glob("*.pack"))
    require(len(packs) == 1, "One independently indexed PACK required")
    pack = packs[0]
    with path.open("rb") as original, pack.open("rb") as rebuilt:
        original.seek(offset+12); rebuilt.seek(12)
        remaining = body_end-12
        while remaining:
            amount = min(1024*1024, remaining)
            require(original.read(amount) == rebuilt.read(amount), "index-pack rewrote the original object region")
            remaining -= amount
    listing = git("verify-pack", "-v", str(pack.with_suffix(".idx")), cwd=bare).decode()
    original_ids, added_ids = set(), set()
    for line in listing.splitlines():
        fields = line.split()
        if len(fields) < 5 or not HEX40.fullmatch(fields[0]): continue
        position = int(fields[4])
        require(position >= 12, "Invalid indexed object offset")
        (original_ids if position < body_end else added_ids).add(fields[0])
    require(len(original_ids) == original_count, "Original PACK object count/region disagrees")
    base_ids, external_missing_leaves = object_ids(BASE, cwd=bare, allow_external_leaves=True)
    require(added_ids <= base_ids, "Thin bundle needed an undeclared post-B delta base")
    head_ids = sorted({x["commit"] for x in heads})
    needed, _ = object_ids(*head_ids, "--not", BASE, cwd=bare)
    require(needed <= original_ids, "Bundle omits objects required outside published B")
    for head in heads:
        require(head["commit"] in original_ids or head["commit"] in base_ids, "Advertised source object absent")
    actual_tree = git("rev-parse", source+"^{tree}", cwd=bare).decode().strip()
    require(actual_tree == tree, "Indexed selected source tree differs")
    return {"status": "passed", "heads": heads, "prerequisites": prerequisites,
            "required_external_baseline": BASE, "original_pack_objects": len(original_ids),
            "raw_parent_graph_used_without_checkout_shallow_boundary": True,
            "external_baseline_leaf_blobs_not_materialized_locally": len(external_missing_leaves),
            "resolved_thin_bases": len(added_ids), "required_post_baseline_objects": len(needed),
            "all_required_post_baseline_objects_present_in_original_pack": True,
            "source": source, "tree": actual_tree,
            "scope": "Actual Git PACK verified and indexed; original object region byte-checked; every appended thin base is reachable from complete raw B history and every required post-B object is in the original bundle. Missing B leaf blobs remain explicit external-history prerequisites; no missing commit/tree or post-B object is admitted."}


def verify(args):
    archive, repo, workspace = args.archive.resolve(), args.repo.resolve(), args.workspace.resolve()
    require(HEX40.fullmatch(args.expected_source), "Full expected source commit required")
    source = subprocess.check_output(["git", "rev-parse", args.expected_source+"^{commit}"], cwd=repo, text=True).strip()
    tree = subprocess.check_output(["git", "rev-parse", source+"^{tree}"], cwd=repo, text=True).strip()
    before = path_digest(archive)
    receipt = strict_json(args.receipt.read_bytes())
    require(exact_digest_fields(receipt) == before and receipt["source"] == source and receipt["tree"] == tree,
            "External archive receipt/source differs")
    checked_members, originals, aliases_checked, source_comparisons = 0, [], 0, 0
    with tempfile.TemporaryDirectory(prefix="006b-archive-verify-", dir=args.scratch) as temp:
        scratch = Path(temp)
        with zipfile.ZipFile(archive) as z:
            infos = member_index(z)
            require(MANDATORY <= set(infos), "Required deliverables absent from archive root")
            manifest = strict_json(z.read(MANIFEST))
            require(manifest["schema"] == "cybersand.006b.recovery-manifest.v1"
                    and manifest["source"] == source and manifest["tree"] == tree
                    and manifest["required_base_commit"] == BASE, "Manifest source or baseline differs")
            for key in ("original_archives", "expanded_copies"):
                require(type(manifest[key]) is int and manifest[key] >= 0, "Malformed manifest count")
            rows = manifest["members_excluding_this_manifest"]
            require(type(rows) is list and len({r["path"] for r in rows}) == len(rows), "Duplicate manifest member")
            expected = {r["path"]: r for r in rows}
            require(set(infos) == set(expected) | {MANIFEST}, "Archive and complete manifest differ")
            for name, row in expected.items():
                require(not infos[name].is_dir(), "Unexpected directory manifest entry")
                with z.open(name) as stream: actual = stream_digest(stream)
                require(actual == exact_digest_fields(row) and actual[0] == infos[name].file_size, "Member changed: " + name)
                if name.startswith(("evidence/", "intake/")) and (workspace / name).is_file():
                    require(path_digest(workspace / name) == actual, "Retained source bytes changed: " + name)
                    source_comparisons += 1
                checked_members += 1
            for name in ("006B-HANDOFF.json", "source/changed-files.json"):
                strict_json(z.read(name))
            for name in ("README-START-HERE.md", "006B-CAUSAL-AND-QUALIFICATION-REPORT.md"):
                require(z.read(name).decode("utf-8").strip(), "Empty required readable deliverable")
            archives = strict_json(z.read("evidence/ORIGINAL-ARCHIVE-MEMBERS.json"))
            require(type(archives) is list and len({a["path"] for a in archives}) == len(archives), "Duplicate original archive")
            actual_archives = {n for n in expected if n.lower().endswith(".zip")}
            require({a["path"] for a in archives} == actual_archives, "Original ZIP inventory incomplete")
            members = {}
            for archived in archives:
                name = archived["path"]
                require(exact_digest_fields(archived) == exact_digest_fields(expected[name]), "Original ZIP bytes changed")
                with tempfile.SpooledTemporaryFile(max_size=8*1024*1024) as spool:
                    with z.open(name) as stream: shutil.copyfileobj(stream, spool, 1024*1024)
                    spool.seek(0)
                    with zipfile.ZipFile(spool) as original:
                        nested = member_index(original)
                        wanted = archived["members"]
                        require(len({m["member"] for m in wanted}) == len(wanted), "Duplicate original-member inventory")
                        require({m["member"] for m in wanted} == {n for n, i in nested.items() if not i.is_dir()}, "Original member population differs")
                        for item in wanted:
                            require(item["archive"] == name, "Original member points to another archive")
                            with original.open(item["member"]) as stream: actual = stream_digest(stream)
                            require(actual == exact_digest_fields(item) and actual[0] == nested[item["member"]].file_size,
                                    "Original ZIP member changed")
                            members[(name, item["member"])] = actual
                originals.append({"path": name, "sha256": archived["sha256"], "members": len(archived["members"])})
            expansion = strict_json(z.read("evidence/EXPANDED-COPY-RECOVERY.json"))
            require(expansion["schema"] == "cybersand.006b.expanded-copies.v1", "Unknown alias schema")
            alias_names = set()
            materialized_names = {canonical_member(n) for n in infos}
            for alias in expansion["copies"]:
                name = alias["expanded_path"]
                canonical = canonical_member(name)
                require(canonical not in materialized_names and canonical not in alias_names, "Duplicate/materialized alias")
                alias_names.add(canonical)
                require(members.get((alias["archive"], alias["member"])) == exact_digest_fields(alias), "Alias does not recover exact original bytes")
                original_path = workspace / name
                if original_path.is_file():
                    require(path_digest(original_path) == exact_digest_fields(alias), "Expanded source differs from alias")
                    source_comparisons += 1
                aliases_checked += 1
            require(manifest["original_archives"] == len(originals) and manifest["expanded_copies"] == aliases_checked,
                    "Manifest aggregate counts differ")
            changed = strict_json(z.read("source/changed-files.json"))
            require(changed["baseline"] == BASE and changed["source"] == source and changed["tree"] == tree, "Changed-source inventory identity differs")
            raw = subprocess.check_output(["git", "diff", "--raw", "--no-abbrev", "--no-renames", "-z", BASE, source], cwd=repo)
            fields = raw.split(b"\0"); expected_changes = {}
            for index in range(0, len(fields)-1, 2):
                metadata, name = fields[index].decode().split(), fields[index+1].decode()
                expected_changes[name] = {"status": metadata[4], "mode": metadata[1],
                                          "baseline_blob": metadata[2], "selected_blob": metadata[3]}
            require(len({r["path"] for r in changed["files"]}) == len(changed["files"])
                    and {r["path"] for r in changed["files"]} == set(expected_changes), "Changed-file population differs")
            changed_members = set()
            for row in changed["files"]:
                require(all(row[k] == v for k, v in expected_changes[row["path"]].items()), "Changed-file Git identity differs")
                if row["mode"] == "000000": continue
                name = "source/changed-files/" + row["path"]
                data = subprocess.check_output(["git", "cat-file", "blob", row["selected_blob"]], cwd=repo)
                actual = (len(data), hashlib.sha256(data).hexdigest())
                require(name in expected and exact_digest_fields(row) == actual == exact_digest_fields(expected[name]), "Changed-file content differs")
                changed_members.add(name)
            require(changed_members == {n for n in expected if n.startswith("source/changed-files/")}, "Unlisted changed source copy")
            bundle_path = scratch / "006B.bundle"
            with z.open(BUNDLE) as inp, bundle_path.open("wb") as out: shutil.copyfileobj(inp, out, 1024*1024)
            bundle = verify_bundle(bundle_path, repo, source, tree, scratch)
            heads = subprocess.check_output(["git", "bundle", "list-heads", str(bundle_path)], cwd=repo)
            require(heads == z.read("source/bundle-heads.txt"), "Retained bundle heads differ")
            source_receipt = strict_json(z.read("source/bundle-verification.json"))
            require(source_receipt["schema"] == "cybersand.006b.bundle-custody.v1"
                    and source_receipt["sha256"] == expected[BUNDLE]["sha256"]
                    and source_receipt["required_base_history"] == BASE
                    and source_receipt["actual_prerequisites"] == bundle["prerequisites"]
                    and source_receipt["all_prerequisites_in_base_history"] is True,
                    "Declared bundle custody differs from independent proof")
            required_sources = source_receipt["required_sources"]
            require(type(required_sources) is list and required_sources
                    and len({r["commit"] for r in required_sources}) == len(required_sources),
                    "Missing/duplicate required executed source")
            required_ids = {r["commit"] for r in required_sources}
            requested = set(args.require_source) | {source}
            require(all(type(c) is str and HEX40.fullmatch(c) for c in requested)
                    and requested <= required_ids, "Required executed source omitted")
            for row in required_sources:
                commit = row["commit"]
                require(type(commit) is str and HEX40.fullmatch(commit), "Malformed executed source")
                actual_tree = subprocess.check_output(["git", "rev-parse", commit+"^{tree}"], cwd=repo, text=True).strip()
                require(row["tree"] == actual_tree, "Executed-source tree differs")
                covering = sorted({h["commit"] for h in bundle["heads"] if subprocess.run(
                    ["git", "merge-base", "--is-ancestor", commit, h["commit"]], cwd=repo,
                    stdout=subprocess.PIPE, stderr=subprocess.PIPE).returncode == 0})
                require(covering and type(row["covering_bundle_heads"]) is list
                        and sorted(set(row["covering_bundle_heads"])) == covering,
                        "Executed source is not covered by actual bundle heads")
            baseline_provenance = subprocess.check_output(["git", "show",
                BASE+":godot/addons/cybersand_native/runtime-provenance.linux.json"], cwd=repo)
            require(z.read("baseline/B-native-linux-provenance.json") == baseline_provenance,
                    "Retained B provenance differs from B Git source")
            baseline_record = strict_json(baseline_provenance)
            require(type(baseline_record["size"]) is int and baseline_record["size"] >= 0
                    and type(baseline_record["sha256"]) is str and HEX64.fullmatch(baseline_record["sha256"]),
                    "Malformed authenticated B binary provenance")
            baseline_digest = (baseline_record["size"], baseline_record["sha256"])
            require(exact_digest_fields(expected["baseline/B-native-linux.so"]) == baseline_digest,
                    "Retained B binary does not match its original provenance")
    require(path_digest(archive) == before, "Delivered archive changed during verification")
    for key in ("members", "original_archives", "exact_expanded_copy_aliases"):
        require(type(receipt[key]) is int and receipt[key] >= 0, "Malformed external receipt count")
    require(receipt["members"] == checked_members+1 and receipt["original_archives"] == len(originals)
            and receipt["exact_expanded_copy_aliases"] == aliases_checked, "External receipt aggregate counts differ")
    return {"schema": "cybersand.006b.independent-recovery-verification.v1", "status": "passed",
            "archive": str(archive), "bytes": before[0], "sha256": before[1], "source": source, "tree": tree,
            "manifest_members_verified": checked_members, "manifest_self_excluded": True,
            "original_archives": originals, "exact_aliases_verified": aliases_checked,
            "retained_workspace_byte_comparisons": source_comparisons, "changed_files_verified": len(expected_changes),
            "required_deliverables": sorted(MANDATORY), "source_bundle": bundle,
            "required_executed_sources_verified": required_sources,
            "baseline_native_binary_verified": {"bytes": baseline_digest[0], "sha256": baseline_digest[1], "source": BASE},
            "verifier_sha256": path_digest(Path(__file__))[1],
            "scientific_or_performance_admission_inferred": False,
            "scope": "Independent full byte/CRC streaming, original ZIP and alias recovery, source diff and Git PACK closure; scientific and lifecycle results require their named readers"}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--archive", type=Path, required=True)
    p.add_argument("--receipt", type=Path, required=True)
    p.add_argument("--repo", type=Path, required=True)
    p.add_argument("--workspace", type=Path, required=True)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--require-source", action="append", default=[])
    p.add_argument("--scratch", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    require(not args.output.exists(), "Never overwrite an independent verification receipt")
    args.scratch.mkdir(parents=True, exist_ok=True)
    try:
        result = verify(args)
    except Exception as error:
        result = {"schema": "cybersand.006b.independent-recovery-verification.v1", "status": "failed",
                  "archive": str(args.archive), "error": repr(error), "verifier_sha256": path_digest(Path(__file__))[1]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({k: result[k] for k in ("status", "archive", "sha256", "error") if k in result}))
    raise SystemExit(0 if result["status"] == "passed" else 1)


if __name__ == "__main__":
    main()
