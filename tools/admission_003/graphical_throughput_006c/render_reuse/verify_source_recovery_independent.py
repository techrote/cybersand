#!/usr/bin/env python3
"""Audit a 006C intermediate/final source pack without candidate-object fallback."""
from __future__ import annotations

import argparse
import collections
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tarfile
import tempfile
import zlib

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"


def require(value, why):
    if not value:
        raise ValueError(why)


def strict(raw):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "duplicate JSON key " + key)
            result[key] = value
        return result
    return json.loads(raw, object_pairs_hook=pairs,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError(value)))


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def environment():
    result = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
    result.update(GIT_NO_LAZY_FETCH="1", GIT_NO_REPLACE_OBJECTS="1", GIT_OPTIONAL_LOCKS="0",
                  GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_SYSTEM=os.devnull)
    return result


def git(repo, *arguments, raw=None, okay=True):
    process = subprocess.run(["git", *arguments], cwd=repo, env=environment(), input=raw,
                             capture_output=True)
    if okay:
        require(process.returncode == 0, process.stderr.decode(errors="replace"))
    return process


def init(repo):
    subprocess.run(["git", "init", "--bare", "--template=", "--object-format=sha1", str(repo)],
                   env=environment(), check=True, capture_output=True)
    require(not (repo / "objects/info/alternates").exists(), "unexpected alternates")


def object_id(kind, raw):
    return hashlib.sha1((kind + " " + str(len(raw)) + "\0").encode() + raw).hexdigest()


def write_object(repo, kind, raw, expected):
    require(object_id(kind, raw) == expected, "Git object bytes differ: " + expected)
    path = repo / "objects" / expected[:2] / expected[2:]
    if not path.exists():
        path.parent.mkdir(exist_ok=True)
        path.write_bytes(zlib.compress((kind + " " + str(len(raw)) + "\0").encode() + raw, 1))


def tree_entries(raw):
    offset = 0
    names = set()
    while offset < len(raw):
        space = raw.index(b" ", offset)
        nul = raw.index(b"\0", space)
        mode, name = raw[offset:space].decode(), raw[space + 1:nul].decode()
        require(name not in names and name not in ("", ".", "..") and "/" not in name,
                "ambiguous tree entry")
        names.add(name)
        target = raw[nul + 1:nul + 21].hex()
        require(len(target) == 40, "truncated tree object")
        yield mode, name, target
        offset = nul + 21
    require(offset == len(raw), "tree trailing bytes")


class Objects:
    def __init__(self, repo):
        self.process = subprocess.Popen(["git", "cat-file", "--batch"], cwd=repo,
            env=environment(), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.cache = {}

    def read(self, identity):
        if identity not in self.cache:
            self.process.stdin.write((identity + "\n").encode())
            self.process.stdin.flush()
            header = self.process.stdout.readline().decode().split()
            require(len(header) == 3 and header[0] == identity, "missing isolated object " + identity)
            raw = self.process.stdout.read(int(header[2]))
            require(len(raw) == int(header[2]) and self.process.stdout.read(1) == b"\n", "short object")
            require(object_id(header[1], raw) == identity, "object-ID mismatch")
            self.cache[identity] = (header[1], raw)
        return self.cache[identity]

    def close(self):
        self.process.stdin.close()
        require(self.process.wait() == 0, self.process.stderr.read().decode())


def audit(package, workspace, temporary_parent, allow_intermediate_derived_review_drift=False,
          historical_receipt_root=None):
    build = strict((package / "BUILD-VERIFIED.json").read_bytes())
    manifest_raw = (package / "bundle-manifest.json").read_bytes()
    manifest = strict(manifest_raw)
    plan_raw, inventory_raw = [(package / name).read_bytes()
                               for name in ("source-plan.json", "source-inventory.json")]
    plan, inventory = strict(plan_raw), strict(inventory_raw)
    require(manifest["baseline"] == BASE and manifest["baseline_tree"] == BASE_TREE, "baseline drift")
    require(manifest["source_packet_is_an_application"] is False, "source-only packet mislabeled as application")
    for row in build["files"]:
        path = package / row["path"]
        require(path.parent == package and path.is_file() and not path.is_symlink(), "invalid package path")
        raw = path.read_bytes()
        require(len(raw) == row["bytes"] and sha(raw) == row["sha256"], "build member changed: " + row["path"])
    require(sha(plan_raw) == manifest["source_plan_sha256"] and
            sha(inventory_raw) == manifest["source_inventory_sha256"], "plan/inventory joins differ")
    require(build["application_head"] == manifest["application_head"] and
            build["application_tree"] == manifest["application_tree"] and
            build["final_selection"] is manifest["final_selection"], "application binding differs")
    bundle_raw = (package / manifest["bundle"]["file"]).read_bytes()
    require(len(bundle_raw) == manifest["bundle"]["bytes"] and
            sha(bundle_raw) == manifest["bundle"]["sha256"], "bundle digest differs")
    header_raw, pack = bundle_raw.split(b"\n\n", 1)
    lines = header_raw.decode().splitlines()
    require(lines.pop(0) == "# v2 git bundle" and pack.startswith(b"PACK"), "bundle format differs")
    prerequisites, heads = [], {}
    for line in lines:
        if line.startswith("-"):
            prerequisites.append(line[1:].split(" ", 1)[0])
        else:
            identity, ref = line.split(" ", 1)
            require(ref not in heads and re.fullmatch(r"[0-9a-f]{40}", identity), "duplicate/invalid bundle head")
            heads[ref] = identity
    require(prerequisites == [BASE] and heads == manifest["references"], "bundle references differ")

    baseline_manifest_raw = (package / "B-compact-source-manifest.json").read_bytes()
    baseline_manifest = strict(baseline_manifest_raw)
    require(baseline_manifest["baseline"] == BASE and baseline_manifest["tree"] == BASE_TREE and
            baseline_manifest["complete_git_object_database"] is False and
            baseline_manifest["complete_historical_capture_bytes"] is False, "compact scope differs")
    expected_rows = baseline_manifest["selected_source_files"] + baseline_manifest["tree_and_commit_metadata"]
    expected = {row["path"]: row for row in expected_rows}
    require(len(expected) == len(expected_rows), "duplicate compact member")
    with tempfile.TemporaryDirectory(prefix="006c-independent-source-audit-", dir=temporary_parent) as temporary:
        temporary = Path(temporary)
        baseline_store, patch_store, pack_store = [temporary / name for name in ("B-only.git", "patch.git", "pack.git")]
        for store in (baseline_store, patch_store, pack_store):
            init(store)
        imported, tree_bytes, seen = set(), {}, set()
        with tarfile.open(package / "B-compact-source.tar.gz", "r|gz") as tar:
            for member in tar:
                path = PurePosixPath(member.name)
                require(member.isfile() and member.name not in seen and not path.is_absolute() and
                        ".." not in path.parts, "unsafe/duplicate compact member")
                seen.add(member.name)
                raw = tar.extractfile(member).read()
                if member.name == "manifest.json":
                    require(raw == baseline_manifest_raw, "embedded compact manifest differs")
                    continue
                row = expected[member.name]
                require(len(raw) == row["bytes"] and sha(raw) == row["sha256"], "compact payload differs")
                require(object_id(row["git_type"], raw) == row["git_object"], "compact object differs")
                if row["git_type"] == "tree":
                    tree_bytes[row["git_object"]] = raw
                if row["path"].startswith("project/"):
                    require(member.mode == int(row["git_mode"], 8) & 0o777, "compact mode differs")
                write_object(baseline_store, row["git_type"], raw, row["git_object"])
                imported.add(row["git_object"])
        require(seen == set(expected) | {"manifest.json"}, "compact file population differs")
        baseline_objects = Objects(baseline_store)
        require(baseline_objects.read(BASE)[0] == "commit" and
                baseline_objects.read(BASE)[1].splitlines()[0] == ("tree " + BASE_TREE).encode(), "B commit differs")
        paths, trees_seen = {}, set()
        def descend(identity, prefix, stack):
            require(identity in tree_bytes and identity not in stack, "incomplete/cyclic B tree")
            trees_seen.add(identity)
            for mode, name, target in tree_entries(tree_bytes[identity]):
                if mode in ("40000", "040000"):
                    descend(target, prefix + name + "/", stack | {identity})
                else:
                    require(prefix + name not in paths, "duplicate B path")
                    paths[prefix + name] = (mode, target)
        descend(BASE_TREE, "", set())
        require(trees_seen == set(tree_bytes), "unrelated B tree metadata")
        selected_paths = set()
        for row in baseline_manifest["selected_source_files"]:
            require(row["path"] == "project/" + row["git_path"] and
                    paths[row["git_path"]] == (row["git_mode"], row["git_object"]), "compact path not bound to B")
            selected_paths.add(row["git_path"])
        require(sorted(set(paths) - selected_paths) == baseline_manifest["omitted_paths"], "omitted population differs")
        allowed_B = {BASE} | set(tree_bytes) | {identity for _, identity in paths.values()}
        require(imported <= allowed_B, "non-B object in compact seed")
        require(git(baseline_store, "cat-file", "-e", manifest["application_head"], okay=False).returncode != 0,
                "candidate commit leaked into initial B store")

        # Apply before importing the bundle, using only authenticated B seed
        # objects. Existing candidate objects cannot rescue a binary patch.
        shutil.copytree(baseline_store / "objects", patch_store / "objects", dirs_exist_ok=True,
                        copy_function=os.link)
        git(patch_store, "read-tree", BASE)
        git(patch_store, "apply", "--cached", "--binary", str(package / "B-to-application.patch"))
        tree_result = git(patch_store, "write-tree", okay=False)
        missing_B = []
        if tree_result.returncode:
            # Unchanged omitted captures may remain B prerequisite references;
            # no missing new/candidate blob is allowed by this fallback.
            stage = git(patch_store, "ls-files", "--stage", "-z").stdout
            ids = {row.split(b"\t", 1)[0].split()[1].decode() for row in stage.split(b"\0") if row}
            statuses = git(patch_store, "cat-file", "--batch-check", raw=("\n".join(sorted(ids)) + "\n").encode()).stdout
            missing_B = [line.split()[0] for line in statuses.decode().splitlines() if line.endswith(" missing")]
            require(missing_B and set(missing_B) <= allowed_B, "patch requires missing non-B objects")
            tree_result = git(patch_store, "write-tree", "--missing-ok")
        patched_tree = tree_result.stdout.decode().strip()
        require(patched_tree == manifest["application_tree"], "independently reconstructed application tree differs")
        # The original B-only store remains unmodified and physically contains
        # only B objects; the separate patch store is never a source provider.
        require(git(baseline_store, "cat-file", "-e", manifest["application_head"], okay=False).returncode != 0,
                "patch source contaminated B-only provider")

        git(pack_store, "index-pack", "--stdin", raw=pack)
        indexes = list((pack_store / "objects/pack").glob("*.idx"))
        require(len(indexes) == 1 and not (pack_store / "objects/info/alternates").exists(), "pack is not isolated")
        listing = git(pack_store, "verify-pack", "-v", str(indexes[0])).stdout.decode()
        packed = {fields[0]: fields[1] for line in listing.splitlines()
                  if (fields := line.split()) and re.fullmatch(r"[0-9a-f]{40}", fields[0])}
        pack_objects = Objects(pack_store)
        external_reads = set()
        def get(identity):
            if identity in packed:
                return pack_objects.read(identity)
            require(identity in allowed_B and identity in imported, "unprovided external source object " + identity)
            external_reads.add(identity)
            return baseline_objects.read(identity)
        def at(commit, path):
            kind, raw = get(commit)
            require(kind == "commit", "source owner is not a commit")
            target = next(line[5:].decode() for line in raw.splitlines() if line.startswith(b"tree "))
            parts = path.split("/")
            require(all(part not in ("", ".", "..") for part in parts), "unsafe source path")
            for component in parts:
                kind, raw = get(target)
                require(kind == "tree", "non-tree source parent")
                matches = [(mode, oid) for mode, name, oid in tree_entries(raw) if name == component]
                require(len(matches) == 1, "missing/ambiguous source path " + path)
                target = matches[0][1]
            kind, raw = get(target)
            require(kind == "blob", "non-blob source payload")
            return target, raw
        edges = 0
        for identity, kind in packed.items():
            actual_kind, raw = get(identity)
            require(actual_kind == kind, "pack object type differs")
            if kind == "commit":
                references = [line.split(b" ", 1)[1].decode() for line in raw.split(b"\n\n", 1)[0].splitlines()
                              if line.startswith((b"tree ", b"parent "))]
            elif kind == "tree":
                references = [oid for _, _, oid in tree_entries(raw)]
            else:
                require(kind == "blob", "unsupported pack object type")
                references = []
            require(all(oid in packed or oid in allowed_B for oid in references), "edge outside pack/B prerequisite")
            edges += len(references)
        for ref, identity in heads.items():
            require(identity in packed, "ref tip absent from pack: " + ref)
            kind, raw = get(identity)
            require(kind == "commit" and raw.splitlines()[0] ==
                    ("tree " + manifest["commit_trees"][identity]).encode(), "ref tree differs")
        for target in plan["commit_targets"]:
            require(heads.get(target["proposed_ref"]) == target["object"] and
                    manifest["commit_trees"][target["object"]] == target["tree"], "measured source tip was omitted")
        for measured in ("86a624506da702edd1c18de6d8632fcba4c20c8b", "af87ef98bf09f21efb32b8c0a2ab1c46b77c2634",
                         "79448d4c779d556b0a97a1b196e611c70b2a8a37", "ea64b2de0b11f8d2edbdcdff9b0c3cc4ee0bb547",
                         "a230893d240f0994f1eb0e0621688e40d21341d7", "bde1651a7f2c596b8236dd5b1b0c444438cef0f2"):
            require(measured in heads.values(), "required measured source tip absent")
        packet = manifest["source_packet_commit"]
        require(heads.get("refs/006c-recovery/source-blobs/" + packet) == packet and
                packet != manifest["application_head"], "source packet/application scope differs")
        require(at(packet, "metadata/source-plan.json")[1] == plan_raw and
                at(packet, "metadata/source-inventory.json")[1] == inventory_raw, "embedded/external metadata differs")
        assessment = at(packet, "metadata/critical-path-assessment.md")[1]
        require(sha(assessment) == manifest["critical_path_assessment"]["sha256"] and
                assessment == at(manifest["application_head"], plan["required_assessment_path"])[1], "assessment drift")
        require(not plan["unresolved"] and plan["source_count"] == plan["resolved_count"] == len(plan["source_records"]),
                "incomplete source plan")
        source_ids = {row["sha256"] for row in plan["source_records"]}
        require(len(source_ids) == len(plan["source_records"]) and source_ids ==
                {row["sha256"] for row in inventory["source_sha256"]}, "source population drift")
        kinds = collections.Counter()
        for row in plan["source_records"]:
            value = row["resolution"]
            kinds[value["kind"]] += 1
            if value["kind"] == "git_lfs_runtime_or_asset":
                identity, raw = at(value["commit"], value["path"])
                fields = dict(line.split(" ", 1) for line in raw.decode().splitlines())
                require(identity == value["pointer_blob"] and fields["oid"] == "sha256:" + row["sha256"] and
                        int(fields["size"]) == value["bytes"] and value["raw_bytes_are_not_inside_git_bundle"] is True,
                        "LFS pointer binding differs")
                continue
            if value["kind"] == "git_blob":
                identity, raw = at(value["commit"], value["path"])
                require(identity == value["blob"], "source blob identity differs")
                transform = value["checkout_transform"]
                if transform == "lf_to_crlf":
                    require(b"\r" not in raw, "ambiguous CRLF transform")
                    raw = raw.replace(b"\n", b"\r\n")
                elif transform == "crlf_to_lf":
                    raw = raw.replace(b"\r\n", b"\n")
                else:
                    require(transform == "identity", "unknown source transform")
            else:
                require(value["kind"] in ("retained_source_file", "verified_archive_member"), "unknown source resolution")
                raw = at(packet, "payloads/" + row["sha256"])[1]
            require(len(raw) == value["bytes"] and sha(raw) == row["sha256"], "complete source digest differs")
        for digest, size in manifest["source_packet_payloads"].items():
            raw = at(packet, "payloads/" + digest)[1]
            require(len(raw) == size and sha(raw) == digest, "additional packet payload differs")
        require(plan["derived_native_state_sha256"] == inventory["derived_native_state_sha256"], "derived state drift")
        derived_ids = {row["sha256"] for row in plan["derived_native_state_sha256"]}
        require(not derived_ids & source_ids, "native state conflated with source bytes")
        receipt_map = {row["path"]: row for row in inventory["receipts"]}
        evolved_reviews = []
        historical_receipts = []
        receipt_providers = {}
        for receipt, row in receipt_map.items():
            path = workspace / receipt
            require(path.resolve().is_relative_to(workspace.resolve()) and path.is_file(), "missing inventoried receipt")
            raw = path.read_bytes()
            if len(raw) != row["bytes"] or sha(raw) != row["sha256"]:
                if historical_receipt_root is not None:
                    historical = historical_receipt_root / (row["sha256"] + ".json")
                    require(historical.resolve().is_relative_to(workspace.resolve()), "historical provider escaped workspace")
                    if historical.is_file():
                        old_raw = historical.read_bytes()
                        require(len(old_raw) == row["bytes"] and sha(old_raw) == row["sha256"], "historical receipt digest differs")
                        receipt_providers[receipt] = historical
                        historical_receipts.append({"original_path": receipt, "provider": str(historical),
                            "bytes": len(old_raw), "recorded_sha256": row["sha256"],
                            "current_path_sha256": sha(raw), "exact_historical_bytes_recovered": True,
                            "scope": "Explicit content-addressed historical provider; the evolved live path is not relabeled as the old receipt."})
                        continue
                require(allow_intermediate_derived_review_drift and manifest["final_selection"] is False and
                        receipt.startswith("qualification-evidence/") and receipt.endswith("-independent-review.json"),
                        "receipt bytes changed since intermediate inventory: " + receipt)
                evolved_reviews.append({"path": receipt, "recorded_bytes": row["bytes"],
                    "recorded_sha256": row["sha256"], "current_bytes": len(raw), "current_sha256": sha(raw),
                    "scope": "Derived review evolved after the intermediate build; current bytes do not replace the recorded receipt."})
        evolved_paths = {row["path"] for row in evolved_reviews}
        observations = collections.defaultdict(list)
        for is_state, rows in ((False, inventory["source_sha256"]), (True, inventory["derived_native_state_sha256"])):
            for row in rows:
                for occurrence in row["occurrences"]:
                    for receipt in occurrence["receipts"]:
                        observations[receipt].append((occurrence["pointer"], row["sha256"], is_state))
        preview_correlations = set()
        occurrence_count = 0
        for receipt, requested in observations.items():
            path = receipt_providers.get(receipt, workspace / receipt)
            require(path.resolve().is_relative_to(workspace.resolve()) and path.is_file(), "missing receipt " + receipt)
            raw = path.read_bytes()
            require(receipt in evolved_paths or
                    (len(raw) == receipt_map[receipt]["bytes"] and sha(raw) == receipt_map[receipt]["sha256"]),
                    "receipt changed during independent audit: " + receipt)
            data = strict(raw)
            for pointer, expected_sha, is_state in requested:
                parts = [part.replace("~1", "/").replace("~0", "~") for part in pointer[1:].split("/")]
                current, parent = data, None
                for part in parts:
                    parent = current
                    current = current[int(part)] if isinstance(current, list) else current[part]
                require(current == expected_sha, "recorded source/state occurrence differs")
                if is_state:
                    require(receipt not in evolved_paths, "native state evidence changed")
                    require(parts[-1] == "source_sha256" and
                            "/architecture-context/architecture/collaborative/flagships/" in receipt,
                            "state classifier escaped architecture scope")
                    if receipt.endswith("-previews.json"):
                        require({"stage_id", "preview_sha256", "projected_sha256", "budget", "module_contacts"} <= parent.keys(),
                                "unproved architecture preview shape")
                        preview_correlations.add(expected_sha)
                    else:
                        require(receipt.endswith(("-session.json", "-workflow.json")), "unknown copied state receipt")
                occurrence_count += 1
        require(preview_correlations == derived_ids, "uncorroborated derived state identity")
        require("inline" in plan["unrecorded_outer_controller"] and "not archived" in plan["unrecorded_outer_controller"] and
                "unqualified" in plan["unrecorded_outer_controller"], "outer-controller gap was hidden")
        baseline_objects.close()
        pack_objects.close()
        return {"schema": "cybersand.006c.independent-source-recovery-audit.v1", "passed": True,
            "package": str(package), "application_head": manifest["application_head"],
            "application_tree": manifest["application_tree"], "final_selection": manifest["final_selection"],
            "bundle_sha256": sha(bundle_raw), "bundle_bytes": len(bundle_raw), "explicit_prerequisite": BASE,
            "baseline_tree": BASE_TREE, "compact_B_source_files": len(selected_paths),
            "compact_B_tree_metadata_objects": len(trees_seen), "compact_B_omitted_payloads": len(baseline_manifest["omitted_paths"]),
            "complete_B_database_or_capture_population_claimed": False,
            "only_B_objects_seeded_before_patch": len(imported), "candidate_commit_absent_before_patch": True,
            "patch_applied_before_bundle_import": True, "patch_tree": patched_tree,
            "write_tree_missing_ok_required": bool(missing_B), "missing_index_objects_all_B_prerequisite": len(missing_B),
            "pack_loaded_into_separate_empty_repository_without_alternates": True,
            "packed_objects": len(packed), "graph_edges_verified": edges, "ref_tips_verified": len(heads),
            "packed_B_prerequisite_object_overlap": sorted(set(packed) & allowed_B),
            "external_objects_read_only_from_physical_B_only_store": len(external_reads),
            "recorded_source_identity_count": len(source_ids), "source_resolution_counts": dict(kinds),
            "actual_source_bytes_hashed": len(source_ids) - kinds["git_lfs_runtime_or_asset"],
            "LFS_records_are_pointer_bindings_not_embedded_raw_runtime": kinds["git_lfs_runtime_or_asset"],
            "packet_payloads_hashed": len(manifest["source_packet_payloads"]),
            "source_and_state_receipt_files_rehashed": len(observations), "source_and_state_occurrences_verified": occurrence_count,
            "all_inventory_receipt_files_checked": len(receipt_map),
            "all_inventory_receipts_still_match_recorded_bytes": not evolved_reviews and not historical_receipts,
            "all_inventoried_receipt_full_bytes_recovered": not evolved_reviews,
            "explicit_historical_receipt_providers": historical_receipts,
            "explicitly_permitted_intermediate_derived_review_drift": evolved_reviews,
            "all_recorded_source_and_state_fields_still_match": True,
            "architecture_native_state_identities_separate_from_source": len(derived_ids),
            "outer_controller_gap": plan["unrecorded_outer_controller"],
            "scope": "Exact intermediate/final source recovery as declared, not application acceptance or a complete B historical archive."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--temporary-parent", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--allow-intermediate-derived-review-drift", action="store_true",
                        help="Record evolved qualification reviews only; every recorded source/state field must still agree. Never allowed for final selection.")
    parser.add_argument("--historical-receipt-root", type=Path,
                        help="Explicit content-addressed old receipt directory; exact recorded full size/SHA required, with evolved path separately retained.")
    args = parser.parse_args()
    report = audit(args.package.resolve(), args.workspace.resolve(), args.temporary_parent.resolve(),
                   args.allow_intermediate_derived_review_drift,
                   args.historical_receipt_root.resolve() if args.historical_receipt_root else None)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
