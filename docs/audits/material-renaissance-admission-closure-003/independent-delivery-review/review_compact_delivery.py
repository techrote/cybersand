#!/usr/bin/env python3
"""Reread one final compact archive and one actual Windows consumer artifact.

Uses the frozen source's existing validators and the audit artifact reader.
The spec has exact source/run/attempt, platform windows and artifact roles
runtime/package/consumer. It never launches an executable or publishes bytes.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import importlib.util
import json
from pathlib import Path, PureWindowsPath
import shutil
import sys
import tempfile
import zipfile

from review_downloaded_delivery import load_publication, process_pair, read, require, runtime, sha, unique, unpack, write


def consumer_job(spec):
    """Bind the selected actual terminal job, not just an artifact suffix."""
    job = spec.get("consumer_job", {})
    roles = {
        "Compact evaluator independently relocated Windows execution": "material-closure-003-compact-relocated",
        "Compact evaluator independently downloaded Windows execution": "material-closure-003-compact-independent",
    }
    require(job.get("name") in roles and job.get("run_id") == spec["run_id"] and
            job.get("run_attempt") == spec["run_attempt"] and job.get("head_sha") == spec["source_commit"] and
            job.get("status") == "completed" and job.get("conclusion") == "success",
            "The actual selected compact Windows consumer job did not pass for this source/attempt")
    steps = [row for row in job.get("steps", []) if row.get("name") ==
             "Execute actual shipped compact launcher and complete application population"]
    require(len(steps) == 1 and steps[0].get("status") == "completed" and
            steps[0].get("conclusion") == "success", "The actual complete compact application step did not pass")
    expected = roles[job["name"]] + "-{}-{}-{}".format(spec["source_commit"], spec["run_id"], spec["run_attempt"])
    require(spec["artifacts"]["consumer"]["metadata"].get("name") == expected,
            "The actual compact consumer artifact belongs to the other route or source/attempt")
    return job


def review(root, spec, output):
    require(not output.exists(), "Choose a fresh independent compact review directory")
    require(spec.get("platform") == "windows" and set(spec.get("artifacts", {})) ==
            {"runtime", "package", "consumer"}, "Windows runtime, actual compact package and consumer are required")
    job = consumer_job(spec)
    output.mkdir(parents=True)
    report = {"schema": "cybersand.material-closure.independent-compact-byte-review.v1",
              "observed_utc": datetime.now(timezone.utc).isoformat(), "status": "running",
              **{key: spec[key] for key in ("source_commit", "run_id", "run_attempt")},
              "reviewer_sha256": sha(Path(__file__)),
              "artifact_reader_sha256": sha(Path(__file__).with_name("review_downloaded_delivery.py")),
              "artifacts": {}, "checks": [], "new_target_execution": False,
              "original_consumer_job": job,
              "runtime_publication_performed": False, "physical_owner_acceptance": False,
              "disposition": "Draft/HOLD"}
    try:
        with tempfile.TemporaryDirectory(prefix="material-independent-compact-") as temporary:
            temporary = Path(temporary)
            extracted = {}
            for role, definition in spec["artifacts"].items():
                extracted[role] = temporary / role
                report["artifacts"][role] = unpack(role, definition, spec, extracted[role], output)
            pub = load_publication(root)
            before = pub.custody.source_identity(root)
            require(before["source_commit"] == spec["source_commit"], "Review checkout is not the exact selected source")
            candidate, candidate_directory, report["runtime"] = runtime(pub, extracted["runtime"], spec)
            compact = pub.private_module("independent_compact", "tools/material_convergence/compact.py", {"publication": pub})
            archive = unique(extracted["package"], ".zip")
            identity_path = unique(extracted["package"], ".identity.json")
            identity = read(identity_path)
            archive_identity = compact.verify_archive(archive, identity["archive_sha256"], spec["source_commit"])
            require(all(identity.get(key) == value for key, value in archive_identity.items()),
                    "Original compact sidecar differs from the actual downloaded inner ZIP")
            sealed = temporary / "sealed-compact"
            with zipfile.ZipFile(archive) as zipped:
                for item in zipped.infolist():
                    if item.is_dir():
                        continue
                    compact.safe_name(item.filename)
                    target = sealed / item.filename
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with zipped.open(item) as original, target.open("xb") as copied:
                        shutil.copyfileobj(original, copied)
            manifest = compact.verify(sealed, spec["source_commit"])
            require(read(sealed / compact.CANDIDATE) == candidate and
                    sha(sealed / compact.NATIVE) == candidate["native_sha256"],
                    "Compact candidate differs from the original runtime producer")
            execution_path = unique(extracted["consumer"], "compact-execution.json")
            evidence, execution = execution_path.parent, read(execution_path)
            require(execution.get("schema") == "cybersand.material-closure.compact-execution.v1" and
                    execution.get("status") == "passed" and execution.get("archive") == archive_identity and
                    all(execution.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_sha256")) and
                    execution.get("physical_owner_acceptance") is False and execution.get("disposition") == "Draft/HOLD" and
                    all(execution.get(key) is True for key in ("engineering_package_required_for_qualification",
                        "sealed_payload_unchanged", "original_archive_unchanged", "shipped_launcher_natural_shutdown")),
                    "Actual compact consumer failed or belongs to another source/archive")
            engine_sha = sha(sealed / "Godot_v4.7-stable_win64_console.exe")
            launcher = execution.get("shipped_launcher", {})
            command = launcher.get("process", {}).get("command", [])
            require(isinstance(command, list) and len(command) == 6 and
                    command[:4] == ["cmd.exe", "/d", "/c", "call"] and command[-1] == "--qualification" and
                    PureWindowsPath(command[4]).is_absolute() and
                    PureWindowsPath(command[4]).name == "Open Workbench.cmd" and " " in str(PureWindowsPath(command[4]).parent),
                    "Consumer did not execute the actual shipped compact launcher in its spaced directory")
            unrelated = evidence / "unrelated working directory"
            pub.verify_process(unrelated, "shipped-launcher", launcher["process"], 1200)
            pub.evaluator.audition.verified_launcher(unrelated, manifest, launcher)
            report["checks"].append({"name": "actual_shipped_launcher_native_frame_and_natural_exit", "status": "passed"})
            families = {"audition", "botanical", "legacy-botanical", "performance-application", "presentation"}
            require(set(execution.get("executions", {})) == families, "Compact consumer omitted an application family")
            for name in sorted(families):
                filename = "presentation.json" if name == "presentation" else "execution.json"
                receipt = evidence / name / filename
                require(execution["executions"][name] == {"receipt": name + "/" + filename, "sha256": sha(receipt)},
                        "Actual application receipt changed: " + name)
            pub.renaissance.audition_package.verified_execution(evidence / "audition", candidate,
                graphical=True, platform="windows", godot_digest=engine_sha,
                cases=pub.custody.CASES[:1], additional_frames=pub.captures.AUDITION_SCENES)
            botanical = pub.botanical.verify_execution(evidence / "botanical", candidate, engine_sha)
            legacy = pub.evaluator.legacy_app.verify_execution(evidence / "legacy-botanical", candidate, engine_sha)
            mature = pub.app.verify_execution(root, evidence / "performance-application", candidate, engine_sha)
            processes = {
                "extended_botanical": process_pair(pub, evidence / "botanical", botanical, 7200),
                "original_botanical": process_pair(pub, evidence / "legacy-botanical", legacy, 1800),
                "mature_cut_edit_reopen": process_pair(pub, evidence / "performance-application", mature, 3600),
            }
            presentation = pub.renaissance.verify_presentation(evidence / "presentation", candidate, engine_sha)
            pub.verify_process(evidence / "presentation-import", "import", execution["presentation_import"], 900)
            report["checks"] += [{"name": name, "status": "passed",
                                  "receipt_sha256": execution["executions"][name]["sha256"]} for name in sorted(families)]
            require(compact.verify_archive(archive, identity["archive_sha256"], spec["source_commit"]) == archive_identity and
                    compact.verify(sealed, spec["source_commit"]) == manifest,
                    "Original compact archive or reconstructed sealed payload changed during review")
            require(pub.custody.source_identity(root) == before, "Review source changed")
            report.update(status="passed", source_tree=candidate["source_tree"],
                actual_compact_archive=archive_identity, godot_sha256=engine_sha,
                consumer_receipt_sha256=sha(execution_path), full_engineering_archive_reference=manifest["engineering_archive"],
                current_scene_frames=7 + len(pub.captures.AUDITION_SCENES), material_slots=198,
                extended_landscapes=botanical["completion"]["workbench_frame_observations"],
                original_landscapes=legacy["completion"]["workbench_frame_observations"], presentation_atlas=presentation["atlas"],
                natural_exit_processes=processes,
                raw_parent_manifest_sha256=sha(sealed / compact.PARENT),
                full_engineering_archive_locally_replayed=False,
                scope="Actual compact archive raw members and selected-source inputs plus complete original Windows consumer receipts, frames and logs independently reread. The large engineering archive is referenced, not downloaded or replayed by this review.")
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
    print(json.dumps({key: result[key] for key in ("status", "source_commit", "run_id", "run_attempt")}))


if __name__ == "__main__":
    main()
