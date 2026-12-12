#!/usr/bin/env python3
"""Read actual compact producer bytes without claiming pending Windows execution."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import gzip
from pathlib import Path
import shutil
import tempfile
import zipfile

from review_downloaded_delivery import load_publication, read, require, runtime, sha, unique, unpack, write


def review(root, spec, output):
    require(not output.exists(), "Choose a fresh producer-review output")
    require(spec.get("platform") == "windows" and set(spec.get("artifacts", {})) ==
            {"runtime", "package", "producer"}, "Exact runtime/package/producer artifacts required")
    output.mkdir(parents=True)
    report = {"schema": "material-closure-003-compact-producer-byte-review/v1",
              "observed_utc": datetime.now(timezone.utc).isoformat(), "status": "running",
              **{key: spec[key] for key in ("source_commit", "run_id", "run_attempt")},
              "reviewer_sha256": sha(Path(__file__)), "artifacts": {},
              "application_execution_status": "BOTH_ACTUAL_WINDOWS_CONSUMERS_PENDING",
              "new_target_execution": False, "full_engineering_archive_locally_replayed": False,
              "runtime_publication_performed": False, "physical_owner_acceptance": False,
              "disposition": "Draft/HOLD"}
    try:
        with tempfile.TemporaryDirectory(prefix="material-compact-producer-review-") as temporary:
            temporary = Path(temporary)
            extracted = {}
            for role, definition in spec["artifacts"].items():
                extracted[role] = temporary / role
                report["artifacts"][role] = unpack(role, definition, spec, extracted[role], output)
            pub = load_publication(root)
            before = pub.custody.source_identity(root)
            require(before["source_commit"] == spec["source_commit"], "Exact frozen source required")
            candidate, _, report["runtime"] = runtime(pub, extracted["runtime"], spec)
            compact = pub.private_module("independent_compact_producer", "tools/material_convergence/compact.py", {"publication": pub})
            archive = unique(extracted["package"], ".zip")
            sidecar = read(unique(extracted["package"], ".identity.json"))
            identity = compact.verify_archive(archive, sidecar["archive_sha256"], spec["source_commit"])
            require(all(sidecar.get(key) == value for key, value in identity.items()) and
                    sidecar.get("execution_status") == "BOTH_ACTUAL_WINDOWS_CONSUMERS_PENDING" and
                    sidecar.get("physical_owner_acceptance") is False and sidecar.get("disposition") == "Draft/HOLD",
                    "Original compact sidecar or producer disposition differs")
            sealed, inventory = temporary / "sealed", {}
            with zipfile.ZipFile(archive) as zipped:
                require(sum(item.file_size for item in zipped.infolist()) + 64 * 1024 * 1024 <
                        shutil.disk_usage(temporary).free, "Insufficient extraction space")
                for item in zipped.infolist():
                    if item.is_dir():
                        continue
                    compact.safe_name(item.filename)
                    target = sealed / item.filename
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with zipped.open(item) as original, target.open("xb") as copied:
                        shutil.copyfileobj(original, copied)
                    inventory[item.filename] = {"bytes": target.stat().st_size, "sha256": sha(target)}
            manifest = compact.verify(sealed, spec["source_commit"])
            require(read(sealed / compact.CANDIDATE) == candidate and
                    sha(sealed / compact.NATIVE) == candidate["native_sha256"], "Original producer runtime differs")
            producer_manifest_path = unique(extracted["producer"], "compact-candidate-manifest.json")
            require(producer_manifest_path.read_bytes() == (sealed / compact.MANIFEST).read_bytes(),
                    "Producer manifest differs from the actual archive")
            original = read(unique(extracted["producer"], "engineering-producer.identity.json"))
            relation = manifest["engineering_archive"]
            require(original.get("source_commit") == candidate["source_commit"] and
                    original.get("archive_sha256") == relation["sha256"] and
                    original.get("archive_bytes") == relation["bytes"] and
                    original.get("package_manifest_sha256") == relation["manifest_sha256"] and
                    original.get("archive_revalidation") == relation["raw_revalidation"],
                    "Original engineering relationship differs")
            parent = read(sealed / compact.PARENT)
            canonical = []
            for target, original_name in manifest["parent_members"].items():
                key = original_name.removeprefix("source/")
                if original_name.startswith("source/") and key in candidate["execution_inputs"]:
                    raw = (sealed / target).read_bytes()
                    path = Path(key)
                    normalized = raw.replace(b"\r\n", b"\n") if (
                        path.suffix in pub.custody.TEXT_SUFFIXES or path.name in pub.custody.TEXT_FILENAMES) else raw
                    import hashlib
                    expected = candidate["execution_inputs"][key]
                    require(hashlib.sha256(normalized).hexdigest() == expected, "Canonical input mismatch")
                    canonical.append({"source_path": key, "compact_path": target,
                                      "raw_sha256": sha(sealed / target), "canonical_sha256": expected,
                                      "normalization_changed_bytes": raw != normalized})
            write(output / "inner-members.json", inventory)
            write(output / "canonical-included-source-inputs.json", canonical)
            for name, path in (("original-compact-manifest.json.gz", sealed / compact.MANIFEST),
                               ("original-engineering-manifest.json.gz", sealed / compact.PARENT)):
                (output / name).write_bytes(gzip.compress(path.read_bytes(), mtime=0))
            require(compact.verify_archive(archive, sidecar["archive_sha256"], spec["source_commit"]) == identity and
                    compact.verify(sealed, spec["source_commit"]) == manifest and
                    pub.custody.source_identity(root) == before, "Archive, payload or frozen source changed")
            report.update(status="passed", source_tree=candidate["source_tree"],
                compact_archive=identity, complete_raw_inner_members=len(inventory),
                complete_raw_inner_bytes=sum(row["bytes"] for row in inventory.values()),
                payload_files=len(manifest["files_sha256"]),
                payload_bytes=sum(inventory[name]["bytes"] for name in manifest["files_sha256"]),
                longest_relative_path=max(inventory, key=len),
                longest_relative_path_characters=max(map(len, inventory)),
                original_engineering_archive=relation,
                original_engineering_payload_files=len(parent["files_sha256"]),
                original_engineering_longest_relative_path_characters=max(map(len, parent["files_sha256"])),
                canonical_source_members=len(canonical),
                canonical_normalization_difference_count=sum(row["normalization_changed_bytes"] for row in canonical),
                retained_launcher_names=["Open Workbench.cmd", "Verify and Open Workbench.cmd"],
                engine_sha256=sha(sealed / "Godot_v4.7-stable_win64_console.exe"),
                rapier_sha256=sha(sealed / compact.RAPIER),
                frozen_compact_validator_sha256=sha(root / "tools/material_convergence/compact.py"),
                full_engineering_archive_required=True,
                scope="Actual compact producer archive and every raw payload member independently reread, exact frozen dependency layout and included canonical source inputs verified. The original full archive is referenced through its raw manifest and producer receipt; it was not downloaded here. Actual Windows compact consumer execution remains pending.")
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / "review.json", report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--spec", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.root.resolve(), read(args.spec), args.output.resolve())
    print({key: result[key] for key in ("status", "payload_files", "payload_bytes", "longest_relative_path_characters")})


if __name__ == "__main__":
    main()
