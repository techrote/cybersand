#!/usr/bin/env python3
"""Compare two cold primary launches with exactly one authenticated shader change.

The original Windows archive remains immutable. The candidate arm is explicitly
a modified diagnostic extraction, never an owner evaluator or a source-matched
qualification of the complete later application. Original failures remain FAIL.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import subprocess
import zipfile

import diagnose_first_archive as original

SHADER = "godot/shaders/material_palette.gdshader"
ORIGINAL_SHADER_SHA = "fff1610ec555e7a689292f1acc950cee3fbff53f3c9604619cd2099d3cbb8425"
CANDIDATE_SHADER_SHA = "ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def assemble_diagnostic_variant(extracted: Path, manifest: dict, candidate: bytes,
                                source: str) -> dict:
    """Seal the deliberate one-file experiment before its strict launcher runs.

    ``source_commit`` continues to identify the original archive baseline. The
    separate diagnostic identity records the one committed overlay; this mixed
    source specimen is never a source-matched later Workbench evaluator.
    """
    baseline = manifest["files_sha256"]
    if manifest["source_commit"] != original.SOURCE or baseline.get(SHADER) != ORIGINAL_SHADER_SHA:
        raise ValueError("Diagnostic baseline differs from the registered original")
    for name, expected in baseline.items():
        if digest((extracted / name).read_bytes()) != expected:
            raise ValueError("Diagnostic baseline payload differs: " + name)
    manifest_bytes = (extracted / original.artifact.MANIFEST).read_bytes()
    seal_bytes = (extracted / original.artifact.SEAL).read_bytes()
    if seal_bytes.decode("utf-8").strip() != digest(manifest_bytes):
        raise ValueError("Diagnostic baseline manifest seal differs")
    identity = {
        "schema": "cybersand.cmr001.authenticated-shader-overlay.v1",
        "baseline_archive_sha256": original.ARCHIVE_SHA,
        "baseline_source_commit": original.SOURCE,
        "baseline_manifest_sha256": digest(manifest_bytes),
        "overlay_source_commit": source,
        "overlay_path": SHADER,
        "original_sha256": ORIGINAL_SHADER_SHA,
        "overlay_sha256": digest(candidate),
        "complete_source_matched_application": False,
        "owner_evaluator": False,
    }
    identity["identity_sha256"] = digest(json.dumps(identity, sort_keys=True,
                                                    separators=(",", ":")).encode("utf-8"))
    changed = copy.deepcopy(manifest)
    changed["diagnostic_variant"] = identity
    changed["files_sha256"][SHADER] = digest(candidate)
    (extracted / SHADER).write_bytes(candidate)
    # The original strict launcher validates this complete new sealed inventory.
    # Do not skip verification or silently edit a qualified archive after launch.
    original.artifact.write_manifest(extracted, changed)
    return changed


def metadata_digests(extracted: Path) -> dict[str, str]:
    return {name: digest((extracted / name).read_bytes()) for name in original.artifact.METADATA}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--download", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("Actual Windows execution is required")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    evidence = out / "evidence"
    evidence.mkdir()
    cwd = out / "unrelated launch directory"
    cwd.mkdir()
    archives = list(args.download.rglob("CyberSand-Cumulative-Mechanical-001-Windows.zip"))
    if len(archives) != 1 or digest(archives[0].read_bytes()) != original.ARCHIVE_SHA:
        raise ValueError("Immutable first archive identity differs")
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=original.ROOT, text=True).strip()
    candidate = (original.ROOT / SHADER).read_bytes()
    committed = subprocess.check_output(["git", "show", source + ":" + SHADER], cwd=original.ROOT)
    if candidate != committed or digest(candidate) != CANDIDATE_SHADER_SHA:
        raise ValueError("The registered candidate shader differs from committed source")
    record = {"schema":"cybersand.cmr001.cold-shader-diagnostic.v1", "archive_source":original.SOURCE,
              "archive_sha256":original.ARCHIVE_SHA, "observer_and_shader_source":source,
              "original_shader_sha256":ORIGINAL_SHADER_SHA, "candidate_shader_sha256":digest(candidate),
              "only_replaced_path":SHADER, "original_main_deadline_seconds":60,
              "process_watchdog_seconds":600, "complete_later_application_qualified":False,
              "owner_evaluator":False, "physical_owner_acceptance":False, "disposition":"Draft/HOLD",
              "ok":False, "arms":[]}
    keys = ("APPDATA", "LOCALAPPDATA", "CYBERSAND_CUMULATIVE_CAPTURE",
            "CYBERSAND_LAUNCH_READY_RECEIPT", "CYBERSAND_LAUNCH_QUIT_AFTER_READY")
    previous = {key:os.environ.get(key) for key in keys}
    try:
        for arm in ("original", "candidate"):
            extracted = out / (arm + " extraction with spaces")
            extracted.mkdir()
            with zipfile.ZipFile(archives[0]) as bundle:
                if bundle.testzip() is not None:
                    raise ValueError("Original archive CRC failed")
                for entry in bundle.infolist():
                    path = (extracted / entry.filename).resolve()
                    if entry.is_dir() or not path.is_relative_to(extracted):
                        raise ValueError("Unexpected archive member")
                bundle.extractall(extracted)
            manifest = json.loads((extracted / original.artifact.MANIFEST).read_text(encoding="utf-8"))
            if manifest["source_commit"] != original.SOURCE or manifest["primary_launcher"] != "Open Cumulative Workbench.cmd":
                raise ValueError("Original source or primary route differs")
            baseline = dict(manifest["files_sha256"])
            for name, expected in baseline.items():
                if digest((extracted / name).read_bytes()) != expected:
                    raise ValueError("Original sealed payload differs: " + name)
            if baseline[SHADER] != ORIGINAL_SHADER_SHA:
                raise ValueError("Original shader differs from the registered control")
            if arm == "candidate":
                manifest = assemble_diagnostic_variant(extracted, manifest, candidate, source)
                baseline = dict(manifest["files_sha256"])
            sealed_metadata = metadata_digests(extracted)
            arm_record = {"name":arm, "sealed_original_payload_verified":True,
                          "modified_diagnostic_extraction":arm == "candidate",
                          "diagnostic_variant":manifest.get("diagnostic_variant"),
                          "launch_manifest_sha256":sealed_metadata[original.artifact.MANIFEST],
                          "launch_metadata_sha256":sealed_metadata, "rows":[]}
            record["arms"].append(arm_record)
            os.environ.update({"APPDATA":str(out / arm / "profile/Roaming"),
                               "LOCALAPPDATA":str(out / arm / "profile/Local"),
                               "CYBERSAND_CUMULATIVE_CAPTURE":str(evidence / arm / "images"),
                               "CYBERSAND_LAUNCH_QUIT_AFTER_READY":"0"})
            for graphical in (False, True):
                label = arm + "-primary-" + ("graphical" if graphical else "headless")
                ready = evidence / (label + "-ready.json")
                os.environ["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(ready)
                command = [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c",
                           str(extracted / "Open Cumulative Workbench.cmd"), "-Smoke"]
                if graphical:
                    command.append("-GraphicalSmoke")
                row = original.qualify.execute(label, command, evidence, 600,
                                               "CUMULATIVE_MECHANICAL_WORKBENCH", cwd=cwd)
                text = (evidence / (label + ".log")).read_text(errors="replace")
                phases = [line for line in text.splitlines() if line.startswith((
                    "WORKBENCH_LAUNCH_PROGRESS ", "WORKBENCH_LAUNCH_READY ", "CUMULATIVE_MECHANICAL_WORKBENCH "))]
                arm_record["rows"].append({"graphical":graphical,"process":row,"phase_observations":phases,
                    "ready_receipt":json.loads(ready.read_text()) if ready.is_file() else None})
                original.write(evidence / "comparison.json", record)
                # This verifies that the one registered replacement is still the
                # only changed sealed input, then removes fresh import products.
                original.packaging.clean_generated_products(extracted, baseline)
                if metadata_digests(extracted) != sealed_metadata:
                    raise ValueError("Diagnostic package metadata changed during execution")
            arm_record["ok"] = all(r["process"]["status"] == "pass" and r["process"]["returncode"] == 0
                                   for r in arm_record["rows"])
        record["candidate_arm_ok"] = record["arms"][1]["ok"]
        record["ok"] = all(arm["ok"] for arm in record["arms"])
    finally:
        for key, value in previous.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        original.write(evidence / "comparison.json", record)
    print(json.dumps({"ok":record["ok"], "candidate_arm_ok":record.get("candidate_arm_ok"), "source":source}))
    return 0 if record["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
