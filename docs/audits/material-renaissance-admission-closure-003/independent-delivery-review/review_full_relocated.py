#!/usr/bin/env python3
"""Reread actual relocated Windows receipts; no large-archive replay or execution.

The unchanged frozen application validators inspect original logs and frames.
Complete verify_relocated against the actual 2.2 GB engineering archive remains
the distinct hosted observer's scope. No stub or reconstructed archive is used.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import gzip
import hashlib
import json
from pathlib import Path, PureWindowsPath
import tempfile

from review_downloaded_delivery import load_publication, process_pair, read, require, runtime, sha, unique, unpack, write


def review(root, spec, output):
    require(not output.exists(), "Choose a fresh relocated receipt review directory")
    require(spec.get("platform") == "windows" and set(spec.get("artifacts", {})) == {"runtime", "consumer"},
            "Actual Windows runtime and relocated consumer artifacts are required")
    job = spec["producer_job"]
    require(job.get("name") == "Qualified Windows assembly and relocated offline evaluator" and
            job.get("run_id") == spec["run_id"] and job.get("run_attempt") == spec["run_attempt"] and
            job.get("head_sha") == spec["source_commit"] and job.get("status") == "completed" and
            job.get("conclusion") == "success", "Original relocated job did not pass for this source/attempt")
    steps = [r for r in job["steps"] if r.get("name") == "Verify the immutable archive in a relocated directory"]
    require(len(steps) == 1 and steps[0].get("status") == "completed" and steps[0].get("conclusion") == "success",
            "Original actual execution step did not pass")
    output.mkdir(parents=True)
    report = {"schema": "cybersand.material-closure.relocated-consumer-receipt-byte-review.v1",
        "observed_utc": datetime.now(timezone.utc).isoformat(), "status": "running",
        **{k: spec[k] for k in ("source_commit", "run_id", "run_attempt")}, "reviewer_sha256": sha(Path(__file__)),
        "artifact_reader_sha256": sha(Path(__file__).with_name("review_downloaded_delivery.py")), "artifacts": {},
        "new_target_execution": False, "runtime_publication_performed": False, "physical_owner_acceptance": False,
        "complete_engineering_archive_locally_replayed": False, "complete_frozen_verify_relocated_locally_executed": False,
        "distinct_hosted_full_archive_observer_required": True, "disposition": "Draft/HOLD"}
    try:
        raw_manifest = gzip.decompress(Path(spec["original_engineering_manifest_gzip"]).read_bytes())
        require(hashlib.sha256(raw_manifest).hexdigest() == spec["engineering_manifest_sha256"], "Original parent manifest changed")
        manifest = json.loads(raw_manifest)
        write(output / "original-api-custody.json", spec)
        with tempfile.TemporaryDirectory(prefix="material-relocated-receipt-") as temporary:
            temporary = Path(temporary)
            extracted = {}
            for role, definition in spec["artifacts"].items():
                extracted[role] = temporary / role
                report["artifacts"][role] = unpack(role, definition, spec, extracted[role], output)
            pub = load_publication(root)
            before = pub.custody.source_identity(root)
            require(before["source_commit"] == spec["source_commit"], "Verifier checkout is not the selected source")
            candidate, candidate_dir, report["runtime"] = runtime(pub, extracted["runtime"], spec)
            candidate_digest = sha(candidate_dir / pub.custody.MANIFEST)
            require(all(manifest.get(k) == candidate[k] for k in ("source_commit", "source_tree", "native_sha256")),
                    "Engineering manifest differs from the actual runtime producer")
            engine = manifest["files_sha256"]["Godot_v4.7-stable_win64_console.exe"]
            receipt_path = unique(extracted["consumer"], "relocated-package/package-execution.json")
            directory, receipt = receipt_path.parent, read(receipt_path)
            require(receipt.get("status") == "passed" and receipt.get("schema") == "cybersand.megaflora002.package-execution.v1" and
                    receipt.get("source_commit") == candidate["source_commit"] and receipt.get("owner_acceptance") == "PENDING" and
                    receipt.get("sealed_archive_consumed") is True and receipt.get("relocated_zip_executed") is True and
                    receipt.get("archive_sha256") == spec["engineering_archive_sha256"] and
                    receipt.get("archive_bytes") == spec["engineering_archive_bytes"] and
                    receipt.get("package_manifest_sha256") == spec["engineering_manifest_sha256"], "Original archive receipt differs")
            for field, relative in (("inherited_execution_sha256", "inherited/package-execution.json"),
                                    ("botanical_execution_sha256", "botanical/execution.json")):
                require(receipt.get(field) == sha(directory / relative), "Original relocated receipt join changed")
            audition = directory / "inherited/audition"
            ordinary = pub.renaissance.audition_package.verified_execution(audition, candidate, graphical=True,
                candidate_digest=candidate_digest, godot_digest=engine, additional_frames=pub.captures.AUDITION_SCENES)
            renaissance = pub.renaissance.verify_execution(directory / "inherited/renaissance", candidate, True, engine)
            botanical = pub.botanical.verify_execution(directory / "botanical", candidate, engine)
            processes = process_pair(pub, directory / "botanical", botanical, 7200)
            pub.verify_process(directory, "botanical-extraction", read(directory / "botanical-extraction.receipt.json"), 7800)
            package = read(audition / "package-execution.json")
            require(package.get("status") == "passed" and package.get("relocated_with_bundled_tools") is True and
                    package.get("delivered_archive", {}).get("sha256") == spec["engineering_archive_sha256"] and
                    package.get("delivered_archive", {}).get("bytes") == spec["engineering_archive_bytes"] and
                    package.get("package_manifest_sha256") == spec["engineering_manifest_sha256"], "Inherited archive receipt differs")
            inventory = package.get("files_sha256", {})
            require(isinstance(inventory, dict) and inventory, "Original extracted-package inventory is absent")
            for name, digest in inventory.items():
                relative = Path(name)
                require(not relative.is_absolute() and ".." not in relative.parts and sha(audition / relative) == digest,
                        "Original extracted-package evidence changed: " + name)
            launcher = package.get("shipped_launcher", {})
            pub.verify_process(audition, "shipped-launcher", launcher.get("process", {}), 300)
            launch = pub.evaluator.audition.verified_launcher(audition, manifest, launcher)
            command = launcher["process"]["command"]
            require(PureWindowsPath(command[0]).name == "Open Workbench.cmd" and PureWindowsPath(command[0]).is_absolute() and
                    " " in str(PureWindowsPath(command[0]).parent), "Actual shipped launcher/relocated path differs")
            isolated = {}
            for name, marker in (("test_material_lab_ui", "MATERIAL_LAB_UI:"), ("test_material_lab_world", "Materials Lab World UI:")):
                value = package.get("isolated_authoring", {}).get(name, {})
                pub.verify_process(audition, "isolated-" + name, value, 1800)
                text = (audition / ("isolated-" + name + ".log")).read_text(encoding="utf-8", errors="replace")
                require(value.get("completion") == pub.evaluator.audition.qualification.completion(text, marker),
                        "Bundled-authoring completion differs from its original log")
                isolated[name] = {k: value[k] for k in ("elapsed_seconds", "exit_code", "timeout_seconds", "log_sha256")}
            retained = {}
            for name in ("package-execution.json", "inherited/package-execution.json", "inherited/audition/package-execution.json",
                         "botanical/execution.json", "botanical-extraction.receipt.json"):
                raw = (directory / name).read_bytes()
                target = output / ("original-" + name.replace("/", "-") + ".gz")
                target.write_bytes(gzip.compress(raw, compresslevel=9, mtime=0))
                retained[name] = {"raw_bytes": len(raw), "raw_sha256": hashlib.sha256(raw).hexdigest(), "gzip": target.name,
                                  "gzip_sha256": sha(target)}
            require(pub.custody.source_identity(root) == before, "Frozen verification source changed")
            report.update(status="passed", source_tree=before["source_tree"], native_sha256=candidate["native_sha256"], godot_sha256=engine,
                original_consumer_receipt_sha256=sha(receipt_path), original_archive_revalidation_receipt=receipt["archive_revalidation"],
                original_job={k: job[k] for k in ("id", "name", "status", "conclusion", "started_at", "completed_at")},
                ordinary_audition_case_count=len(ordinary["cases"]), exact_current_scene_frames=7 + len(pub.captures.AUDITION_SCENES),
                extended_botanical_landscapes=botanical["completion"]["workbench_frame_observations"], botanical_processes=processes,
                extended_botanical_frames=len(botanical["completion"]["frames"]) + len(botanical["completion"]["comparison_frames"]),
                inherited_renaissance_case_count=len(renaissance["cases"]), isolated_authoring=isolated,
                shipped_launcher_process=launcher["process"], shipped_launcher_frame=launch["frame"], original_receipts=retained,
                scope="Complete actual relocated consumer artifact and original application/launcher/authoring receipts. The exact 40 current-scene frames and thirteen extended landscapes were newly executed here. Dedicated ten-landscape and mature-cut populations retain their separate producer/independent-consumer scope. Full unchanged archive-to-consumer verification remains the distinct hosted observer's scope; the 2.2 GB engineering ZIP was not locally read or reconstructed.")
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
    print(json.dumps({k: result[k] for k in ("status", "source_commit", "run_id", "run_attempt", "scope")}))


if __name__ == "__main__":
    main()
