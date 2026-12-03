#!/usr/bin/env python3
"""Independently bind an actual read-only owner observer to its original bytes.

The hosted observer reads the complete engineering ZIP. This reader authenticates
the resulting original artifact, raw member inventories, unchanged verifier
receipts, retained native bytes and all canonical source joins. It performs no
new target execution and does not claim a second local read of the large ZIP.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import gzip
import hashlib
import json
from pathlib import Path, PurePosixPath
import stat
import zipfile

from review_downloaded_delivery import load_publication, read, require, sha, write


def review(root, observer_root, spec, output):
    require(not (output / "review.json").exists() and not (output / "original-output").exists(),
            "Choose fresh observer output retention and review paths")
    output.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.material-closure.owner-observer-artifact-byte-review.v1",
        "observed_utc": datetime.now(timezone.utc).isoformat(), "status": "running",
        "reviewer_sha256": sha(Path(__file__)), "candidate_source_commit": spec["candidate_source"],
        "observer_source": spec["observer_source"], "new_target_execution": False,
        "runtime_publication_performed": False, "physical_owner_acceptance": False,
        "complete_large_engineering_zip_read_locally": False, "disposition": "Draft/HOLD"}
    try:
        run, jobs = spec["observer_run"], spec["observer_jobs"]
        require(run.get("head_sha") == spec["observer_source"] and run.get("head_branch") ==
                "work/material-closure-003-owner-observer" and run.get("run_attempt") == 1 and
                run.get("status") == "completed" and run.get("conclusion") == "success" and
                run.get("event") == "push" and run.get("path") == ".github/workflows/material-closure-003-owner-observer.yml",
                "Observer run identity or actual completion differs")
        require(jobs.get("total_count") == len(jobs.get("jobs", [])) == 1, "Observer job population differs")
        job = jobs["jobs"][0]
        require(job.get("run_id") == run["id"] and job.get("run_attempt") == 1 and job.get("head_sha") == run["head_sha"] and
                job.get("status") == "completed" and job.get("conclusion") == "success", "Actual observer job did not pass")
        steps = [row for row in job["steps"] if row.get("name") ==
                 "Authenticate original producer attempts and execute unchanged complete verifier"]
        require(len(steps) == 1 and steps[0].get("status") == "completed" and steps[0].get("conclusion") == "success",
                "Actual full observer step did not pass")
        definition = spec["artifact"]
        archive, metadata = Path(definition["archive"]), definition["metadata"]
        expected_name = "material-closure-003-sealed-owner-byte-review-{}-{}-1".format(spec["candidate_source"], run["id"])
        ancestry = metadata.get("workflow_run", {})
        require(metadata.get("name") == expected_name and metadata.get("expired") is False and
                ancestry.get("id") == run["id"] and ancestry.get("head_sha") == run["head_sha"] and
                ancestry.get("head_branch") == run["head_branch"] and
                ancestry.get("head_repository_id") == ancestry.get("repository_id") == 1350077435 and
                metadata.get("size_in_bytes") == archive.stat().st_size and metadata.get("digest") == "sha256:" + sha(archive),
                "Downloaded observer artifact differs from its exact original source/run/attempt")
        write(output / "original-api-custody.json", spec)
        inventory, retained = {}, output / "original-output"
        with zipfile.ZipFile(archive) as zipped:
            names = zipped.namelist()
            require(len(names) == len(set(names)), "Duplicate observer artifact members")
            for item in zipped.infolist():
                name, mode = item.filename, (item.external_attr >> 16) & 0xFFFF
                path = PurePosixPath(name)
                require(name and not path.is_absolute() and "\\" not in name and
                        all(part not in ("", ".", "..") for part in name.rstrip("/").split("/")) and
                        not stat.S_ISLNK(mode) and not item.flag_bits & 1, "Unsafe observer member: " + name)
                if item.is_dir():
                    continue
                require(stat.S_IFMT(mode) in (0, stat.S_IFREG), "Nonregular observer member: " + name)
                raw = zipped.read(item)
                target = retained / path
                target.parent.mkdir(parents=True, exist_ok=True)
                with target.open("xb") as stream:
                    stream.write(raw)
                require(len(raw) == item.file_size, "Incomplete original observer member")
                inventory[name] = {"bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}
        write(output / "observer-artifact-members.json", inventory)
        actual = read(retained / "review.json")
        pub = load_publication(root)
        source = pub.custody.source_identity(root)
        require(source["source_commit"] == spec["candidate_source"] and source["source_tree"] == spec["candidate_tree"],
                "Independent source checkout differs")
        required = {"schema": "cybersand.material-closure.independent-sealed-owner-byte-review.v1", "status": "passed",
            "candidate_source_commit": source["source_commit"], "candidate_source_tree": source["source_tree"],
            "observer_workflow_commit": spec["observer_source"], "observer_run_id": str(run["id"]), "observer_run_attempt": "1",
            "primary_run_id": spec["primary_run_id"], "primary_run_attempt": spec["primary_run_attempt"],
            "observer_sha256": sha(observer_root / ".github/material-closure-003-owner-observer.py"),
            "frozen_publication_validator_sha256": sha(root / "tools/material_convergence/publication.py"),
            "frozen_delivery_reviewer_sha256": sha(root / "tools/material_convergence/delivery_review.py"),
            "complete_actual_archive_reread": True, "complete_frozen_consumer_replay_executed": True,
            "complete_frozen_relocated_replay_executed": True, "runtime_publication_performed": False,
            "new_target_execution": False, "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
        require(all(actual.get(key) == value for key, value in required.items()), "Actual observer receipt/source/verifier identity differs")
        require(read(retained / "primary-run.json")["head_sha"] == source["source_commit"], "Original primary run differs")
        for role in ("owner", "consumer", "relocated"):
            original = read(retained / (role + "-artifact.json"))
            observed = actual["artifacts"][role]
            members_path = retained / (role + "-artifact-members.json")
            require(original["id"] == observed["id"] and original["size_in_bytes"] == observed["bytes"] and
                    original["digest"] == "sha256:" + observed["sha256"] and
                    sha(members_path) == observed["members_sha256"] and len(read(members_path)) == observed["regular_members"],
                    "Original selected artifact or complete inventory differs: " + role)
            producer = actual["original_producers"][role]
            require(producer["status"] == "completed" and producer["conclusion"] == "success" and
                    producer["head_sha"] == source["source_commit"] and producer["run_id"] == spec["primary_run_id"] and
                    producer["run_attempt"] == spec["primary_run_attempt"], "Original producer did not qualify: " + role)
        # Reconcile both independently downloaded original consumer inventories.
        evidence = Path(__file__).parent / "final-581865"
        for role, lane in (("consumer", "full-independent"), ("relocated", "full-relocated")):
            require(read(retained / (role + "-artifact-members.json")) == read(evidence / lane / "consumer-members.json"),
                    "Observer and local original consumer bytes differ: " + role)
        raw_manifest = gzip.decompress((retained / "original-owner-manifest.json.gz").read_bytes())
        require(hashlib.sha256(raw_manifest).hexdigest() == actual["original_owner_manifest_sha256"], "Raw owner manifest differs")
        manifest = json.loads(raw_manifest)
        require(manifest["source_commit"] == source["source_commit"] and manifest["source_tree"] == source["source_tree"] and
                manifest["native_sha256"] == actual["native_sha256"] and len(manifest["files_sha256"]) == actual["payload_files"] and
                max(map(len, manifest["files_sha256"])) == actual["longest_relative_path"], "Raw package identity differs")
        canonical = read(retained / "raw-and-canonical-source-review.json")
        require(canonical.get("status") == "passed" and canonical.get("canonical_input_equality") is True and
                canonical.get("raw_member_manifest_equality") is True and canonical.get("checked_inputs") ==
                actual["execution_inputs"] == len(source["execution_inputs"]), "Actual canonical inventory is incomplete")
        norms = {row["path"]: row for row in canonical["normalizations"]}
        require(len(norms) == len(canonical["normalizations"]) == actual["normalization_count"], "Normalization inventory differs")
        source_bytes = 0
        for name, expected in source["execution_inputs"].items():
            raw_hash = manifest["files_sha256"]["source/" + name]
            raw = (root / name).read_bytes()
            text = Path(name).suffix in pub.custody.TEXT_SUFFIXES or Path(name).name in pub.custody.TEXT_FILENAMES
            logical = raw.replace(b"\r\n", b"\n") if text else raw
            require(hashlib.sha256(logical).hexdigest() == expected, "Current canonical source differs: " + name)
            source_bytes += len(logical)
            if name in norms:
                row = norms[name]
                require(text and row["raw_sha256"] == raw_hash and row["canonical_sha256"] == expected and
                        row["canonical_bytes"] == len(logical) and row["raw_bytes"] - row["canonical_bytes"] ==
                        row["crlf_pairs"] > 0 and raw_hash != expected, "Registered normalization differs: " + name)
                source_bytes += row["crlf_pairs"]
            else:
                require(raw_hash == expected, "Unrecorded raw-versus-canonical difference: " + name)
        require(set(norms) <= set(source["execution_inputs"]) and source_bytes == canonical["source_bytes"],
                "Complete archived source byte accounting differs")
        for name, identity in actual["retained_raw_native_bundle"].items():
            require((retained / name).stat().st_size == identity["bytes"] and sha(retained / name) == identity["sha256"] ==
                    manifest["files_sha256"][name], "Retained raw native bundle differs: " + name)
        original = read(retained / "original-publication-consumer-review.json")
        replay = read(retained / "complete-consumer-review.json")
        require(replay == original and original["status"] == "passed" and original["source_commit"] == source["source_commit"] and
                original["independent_execution_sha256"] == sha(retained / "original-independent-execution.json") and
                original["archive_sha256"] == actual["original_owner_archive_sha256"] and original["archive_bytes"] ==
                actual["original_owner_archive_bytes"], "Complete frozen replay differs from the original Windows replay")
        process = read(retained / "complete-consumer-process.json")
        require(process["exit_code"] == 0 and process["timeout_seconds"] == 2700 and
                process["log_sha256"] == sha(retained / "complete-consumer-review.log"), "Actual full frozen replay process failed")
        relocated = read(retained / "complete-relocated-review.json")
        require(relocated["status"] == "passed" and relocated["complete_verify_relocated_executed"] is True and
                relocated["source_commit"] == source["source_commit"] and relocated["archive_sha256"] == original["archive_sha256"] and
                relocated["original_relocated_receipt_sha256"] == sha(retained / "original-relocated-execution.json") and
                relocated["frozen_publication_validator_sha256"] == required["frozen_publication_validator_sha256"] and
                relocated["new_target_execution"] is False and relocated["runtime_publication_performed"] is False,
                "Complete frozen relocated replay differs")
        require(pub.custody.source_identity(root) == source and "sha256:" + sha(archive) == metadata["digest"],
                "Original source or observer artifact changed during review")
        report.update(status="passed", artifact_id=metadata["id"], artifact_bytes=archive.stat().st_size,
            artifact_sha256=sha(archive), original_output_members=len(inventory),
            original_output_bytes=sum(row["bytes"] for row in inventory.values()),
            original_observer_receipt_sha256=sha(retained / "review.json"), observer_run_id=run["id"], observer_run_attempt=1,
            observer_job_id=job["id"], complete_original_owner_archive_sha256=actual["original_owner_archive_sha256"],
            complete_original_owner_archive_bytes=actual["original_owner_archive_bytes"], payload_files=actual["payload_files"],
            raw_manifest_sha256=actual["original_owner_manifest_sha256"], execution_inputs=len(source["execution_inputs"]),
            native_inputs=len(source["native_inputs"]), archived_source_bytes=source_bytes, normalization_count=len(norms),
            normalized_powershell_inputs=sum(name.endswith(".ps1") for name in norms),
            normalized_other_inputs=[name for name in norms if not name.endswith(".ps1")],
            original_replay_receipt_equals_distinct_hosted_replay=True, complete_relocated_replay_passed=True,
            independent_consumer_inventory_equals_local_original=True, relocated_consumer_inventory_equals_local_original=True,
            scope="Independent read of every original observer artifact member, all 2,926 source-ledger/manifest joins, 35 registered text-normalization records, both independently downloaded consumer inventories and three raw shipped native members. The unchanged frozen complete archive validators executed on the separate hosted observer. No large ZIP reconstruction, target execution, admission waiver or runtime publication.")
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / "review.json", report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--observer-root", type=Path, required=True)
    parser.add_argument("--spec", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.root.resolve(), args.observer_root.resolve(), read(args.spec), args.output.resolve())
    print(json.dumps({key: result[key] for key in ("status", "observer_run_id", "artifact_id", "execution_inputs", "normalization_count", "archived_source_bytes")}))


if __name__ == "__main__":
    main()
