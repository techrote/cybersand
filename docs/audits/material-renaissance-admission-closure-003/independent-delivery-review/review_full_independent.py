#!/usr/bin/env python3
"""Reread the original independent Windows artifact and its actual full replay.

This supplementary reader executes no target program and does not reconstruct
the large engineering archive. The separate hosted owner observer performs the
complete frozen archive-to-consumer join against that original archive.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import gzip
import hashlib
import json
from pathlib import Path
import tempfile

from review_downloaded_delivery import load_publication, process_pair, read, require, runtime, sha, unique, unpack, write


def review(root, spec, output):
    require(not output.exists(), "Choose a fresh original independent-consumer review directory")
    require(spec.get("platform") == "windows" and set(spec.get("artifacts", {})) == {"runtime", "consumer"},
            "Actual Windows runtime and original independent consumer artifacts are required")
    job = spec["producer_job"]
    require(job.get("name") == "Independently downloaded Windows archive and shipped commands" and
            job.get("run_id") == spec["run_id"] and job.get("run_attempt") == spec["run_attempt"] and
            job.get("head_sha") == spec["source_commit"] and job.get("status") == "completed" and
            job.get("conclusion") == "success", "Original independent Windows job did not pass")
    replay_steps = [row for row in job["steps"] if row.get("name") ==
                    "Replay complete publication consumer contract against the actual archive"]
    require(len(replay_steps) == 1 and replay_steps[0].get("status") == "completed" and
            replay_steps[0].get("conclusion") == "success", "Actual complete frozen consumer replay did not pass")
    output.mkdir(parents=True)
    report = {"schema": "cybersand.material-closure.independent-consumer-receipt-byte-review.v1",
        "observed_utc": datetime.now(timezone.utc).isoformat(), "status": "running",
        **{key: spec[key] for key in ("source_commit", "run_id", "run_attempt")},
        "reviewer_sha256": sha(Path(__file__)),
        "artifact_reader_sha256": sha(Path(__file__).with_name("review_downloaded_delivery.py")),
        "artifacts": {}, "new_target_execution": False, "runtime_publication_performed": False,
        "physical_owner_acceptance": False, "complete_engineering_archive_locally_replayed": False,
        "complete_frozen_verify_independent_locally_executed": False,
        "distinct_hosted_full_archive_observer_required": True, "disposition": "Draft/HOLD"}
    try:
        raw_manifest = gzip.decompress(Path(spec["original_engineering_manifest_gzip"]).read_bytes())
        require(hashlib.sha256(raw_manifest).hexdigest() == spec["engineering_manifest_sha256"], "Original parent manifest changed")
        manifest = json.loads(raw_manifest)
        write(output / "original-api-custody.json", spec)
        with tempfile.TemporaryDirectory(prefix="material-independent-receipt-") as temporary:
            temporary = Path(temporary)
            extracted = {}
            for role, definition in spec["artifacts"].items():
                extracted[role] = temporary / role
                report["artifacts"][role] = unpack(role, definition, spec, extracted[role], output)
            pub = load_publication(root)
            before = pub.custody.source_identity(root)
            require(before["source_commit"] == spec["source_commit"], "Verifier checkout differs from the selected source")
            candidate, candidate_dir, report["runtime"] = runtime(pub, extracted["runtime"], spec)
            candidate_digest = sha(candidate_dir / pub.custody.MANIFEST)
            require(all(manifest.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_sha256")),
                    "Original engineering manifest differs from the actual source-bound runtime")
            engine = manifest["files_sha256"]["Godot_v4.7-stable_win64_console.exe"]
            receipt_path = unique(extracted["consumer"], "independent-windows/independent-execution.json")
            directory, receipt = receipt_path.parent, read(receipt_path)
            require(receipt.get("schema") == "cybersand.megaflora-performance.independent-package.v1" and
                    receipt.get("status") == "passed" and receipt.get("source_commit") == candidate["source_commit"] and
                    receipt.get("native_sha256") == candidate["native_sha256"] and receipt.get("disposition") == "Draft/HOLD" and
                    receipt.get("physical_owner_acceptance") is False and all(receipt.get(key) is True for key in
                    ("fresh_extraction_path_contains_spaces", "unrelated_working_directory", "shipped_launcher_natural_shutdown")),
                    "Actual independent execution identity, relocation or natural completion differs")
            for key in ("archive_sha256", "archive_bytes", "package_manifest_sha256"):
                expected = spec[{"archive_sha256": "engineering_archive_sha256", "archive_bytes": "engineering_archive_bytes",
                                 "package_manifest_sha256": "engineering_manifest_sha256"}[key]]
                require(receipt.get(key) == expected, "Original full engineering archive receipt differs: " + key)
            processes = {}
            expected = {"verify": ("verify", 1200), "diagnostics": ("diagnostics", 1200), "botanical": ("botanical", 7800),
                "legacy_botanical": ("legacy-botanical", 3000), "native_comparison": ("native-comparison", 7800),
                "mature_application": ("mature-application", 4500)}
            require(set(receipt.get("processes", {})) == set(expected), "Independent shipped-command population changed")
            for key, (stem, timeout) in expected.items():
                checked = pub.verify_process(directory, stem, receipt["processes"][key], timeout)
                processes[key] = {field: checked[field] for field in ("elapsed_seconds", "exit_code", "timeout_seconds", "log_sha256")}
            launcher = receipt["shipped_launcher"]
            pub.verify_process(directory, "shipped-launcher", launcher["process"], 300)
            pub.verify_shipped_commands(receipt)
            launch = pub.evaluator.audition.verified_launcher(directory, manifest, launcher)
            diagnostics = read(directory / "owner-diagnostics/diagnostics.json")
            require(diagnostics.get("schema") == "cybersand.megaflora-performance.owner-diagnostics.v1" and
                    diagnostics.get("source_commit") == candidate["source_commit"] and
                    diagnostics.get("native_sha256") == candidate["native_sha256"] and
                    diagnostics.get("manifest_sha256") == receipt["package_manifest_sha256"] and
                    diagnostics.get("physical_owner_acceptance") is False and
                    str(diagnostics.get("platform", "")).startswith("Windows"), "Actual owner diagnostics differ")
            botanical = pub.botanical.verify_execution(directory / "botanical", candidate, engine)
            legacy = pub.evaluator.legacy_app.verify_execution(directory / "legacy-botanical", candidate, engine)
            mature = pub.app.verify_execution(root, directory / "mature-application", candidate, engine)
            natural = {"extended_botanical": process_pair(pub, directory / "botanical", botanical, 7200),
                "original_botanical": process_pair(pub, directory / "legacy-botanical", legacy, 1800),
                "mature_cut_edit_reopen": process_pair(pub, directory / "mature-application", mature, 3600)}
            for key, path in (("botanical_execution_sha256", "botanical/execution.json"),
                    ("legacy_execution_sha256", "legacy-botanical/execution.json"),
                    ("native_comparison_sha256", "native-comparison/report.json"),
                    ("mature_application_sha256", "mature-application/execution.json")):
                require(receipt.get(key) == sha(directory / path), "Original execution receipt join changed: " + key)
            replay_path = unique(extracted["consumer"], "evidence/publication-consumer-review.json")
            replay = read(replay_path)
            checks = {"schema": "cybersand.material-closure.complete-consumer-review.v1", "status": "passed",
                "source_commit": candidate["source_commit"], "source_tree": candidate["source_tree"],
                "native_sha256": candidate["native_sha256"], "candidate_manifest_sha256": candidate_digest,
                "archive_sha256": receipt["archive_sha256"], "archive_bytes": receipt["archive_bytes"],
                "package_manifest_sha256": receipt["package_manifest_sha256"],
                "independent_execution_sha256": sha(receipt_path), "execution_inputs": len(candidate["execution_inputs"]),
                "native_inputs": len(candidate["native_inputs"]), "complete_verify_independent_executed": True,
                "runtime_publication_performed": False, "new_application_execution": False,
                "physical_owner_acceptance": False, "disposition": "Draft/HOLD",
                "publication_validator_sha256": sha(root / "tools/material_convergence/publication.py"),
                "reviewer_sha256": sha(root / "tools/material_convergence/delivery_review.py")}
            require(all(replay.get(key) == value for key, value in checks.items()), "Original complete frozen replay identity differs")
            retained = {}
            for path in [receipt_path, replay_path, directory / "owner-diagnostics/diagnostics.json"] + [
                    directory / name for name in ("botanical/execution.json", "legacy-botanical/execution.json",
                    "mature-application/execution.json", "native-comparison/report.json")]:
                name = path.relative_to(extracted["consumer"]).as_posix()
                raw = path.read_bytes()
                target = output / ("original-" + name.replace("/", "-") + ".gz")
                target.write_bytes(gzip.compress(raw, compresslevel=9, mtime=0))
                retained[name] = {"raw_bytes": len(raw), "raw_sha256": hashlib.sha256(raw).hexdigest(),
                    "gzip": target.name, "gzip_sha256": sha(target)}
            require(pub.custody.source_identity(root) == before, "Frozen source changed during original receipt review")
            report.update(status="passed", source_tree=before["source_tree"], native_sha256=candidate["native_sha256"],
                godot_sha256=engine, original_consumer_receipt_sha256=sha(receipt_path),
                actual_complete_consumer_replay=replay, actual_complete_consumer_replay_sha256=sha(replay_path),
                actual_complete_consumer_replay_step=replay_steps[0],
                original_job={key: job[key] for key in ("id", "name", "status", "conclusion", "started_at", "completed_at")},
                original_archive_revalidation_receipt=receipt["archive_revalidation"], shipped_command_processes=processes,
                shipped_launcher_process=launcher["process"], shipped_launcher_frame=launch["frame"],
                natural_application_processes=natural,
                extended_botanical_landscapes=botanical["completion"]["workbench_frame_observations"],
                original_botanical_landscapes=legacy["completion"]["workbench_frame_observations"],
                extended_botanical_frames=len(botanical["completion"]["frames"]) + len(botanical["completion"]["comparison_frames"]),
                original_botanical_frames=len(pub.evaluator.legacy_app.FRAMES), original_receipts=retained,
                scope="Complete original small consumer artifact and actual shipped commands, launcher, 23-landscape, mature-cut/reopen and frozen complete-replay receipts. The full archive-to-consumer join remains the separate hosted owner observer; actual native rows receive an independent specialist review. No reconstructed archive, new target execution or runtime publication.")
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
    print(json.dumps({key: result[key] for key in ("status", "source_commit", "run_id", "run_attempt", "scope")}))


if __name__ == "__main__":
    main()
