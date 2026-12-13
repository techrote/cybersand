#!/usr/bin/env python3
"""Compare two cold primary launches with exactly one authenticated shader change.

The original Windows archive remains immutable. Both arms are explicitly sealed
diagnostic extractions: the current cumulative control and one bounded successor
shader. Neither is an owner evaluator or source-matched qualification of the
complete later application. Original failures remain FAIL.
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
CONTROL_SOURCE = "e5a3cd523fac560fc42b2d56e0c3beac807309e7"
CONTROL_SHADER_SHA = "ca77dae5687f0ba9e8393918b28971ffea751c9a6bcbd3fa3a36ad50495e1d32"
CANDIDATE_SHADER_SHA = "19675a10f073523e771025de4b8eb861ad965b4889cad92acfbb7420642c038b"
CANDIDATE_INPUT = "tools/cumulative_mechanical/experiments/material_palette_angle_noise.gdshader"
PROBE = "godot/tests/probe_palette_dispatch.gd"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def assemble_diagnostic_variant(extracted: Path, manifest: dict, candidate: bytes,
                                source: str, *, arm: str = "candidate") -> dict:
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
    expected = {"control": CONTROL_SHADER_SHA, "candidate": CANDIDATE_SHADER_SHA}
    if arm not in expected or digest(candidate) != expected[arm]:
        raise ValueError("Diagnostic overlay differs from its registered arm")
    if arm == "control" and source != CONTROL_SOURCE:
        raise ValueError("Diagnostic control source differs")
    identity = {
        "schema": "cybersand.cmr001.authenticated-shader-overlay.v2",
        "arm": arm,
        "baseline_archive_sha256": original.ARCHIVE_SHA,
        "baseline_source_commit": original.SOURCE,
        "baseline_manifest_sha256": digest(manifest_bytes),
        "overlay_source_commit": source,
        "overlay_source_path": CANDIDATE_INPUT if arm == "candidate" else SHADER,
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


def probe_frames(log: str, folder: Path) -> dict[str, dict]:
    """Bind the complete six-frame observation to actual retained raw bytes."""
    prefix = "PALETTE_DISPATCH_DIAGNOSTIC "
    terminal = [json.loads(line[len(prefix):]) for line in log.splitlines() if line.startswith(prefix)]
    if len(terminal) != 1 or terminal[0].get("ok") is not True:
        raise ValueError("Palette probe requires one passing terminal report")
    report = terminal[0]
    if report.get("variant") != "bounded" or report.get("material_slots") != 198:
        raise ValueError("Palette probe variant or catalogue differs")
    expected = {f"bounded-{layout}-{condition}.raw" for layout in ("blocks", "bars") for condition in (0, 128, 255)}
    frames = {}
    for row in report.get("rows", []):
        capture = row.get("capture", {})
        name = capture.get("raw")
        if name not in expected or name in frames or capture.get("size") != [320, 160]:
            raise ValueError("Palette probe has missing, duplicate or unexpected frames")
        data = (folder / name).read_bytes()
        if not data or digest(data) != capture.get("raw_sha256"):
            raise ValueError("Palette raw framebuffer differs from its observation")
        frames[name] = {"sha256": digest(data), "bytes": len(data), "format": capture.get("format")}
    if set(frames) != expected:
        raise ValueError("Palette probe did not cover the complete frame population")
    return frames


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
    original.write(evidence / "comparison.json", {
        "schema":"cybersand.cmr001.cold-shader-diagnostic.v2", "ok":False,
        "phase":"authenticating-inputs", "expected_archive_sha256":original.ARCHIVE_SHA,
        "complete_later_application_qualified":False, "owner_evaluator":False,
        "physical_owner_acceptance":False, "disposition":"Draft/HOLD", "arms":[]})
    try:
        return run_diagnostic(args, out, evidence, cwd)
    except Exception as error:
        receipt = json.loads((evidence / "comparison.json").read_text(encoding="utf-8"))
        receipt.update(ok=False, refusal={"type":type(error).__name__, "reason":str(error)})
        original.write(evidence / "comparison.json", receipt)
        raise


def run_diagnostic(args, out: Path, evidence: Path, cwd: Path) -> int:
    archives = list(args.download.rglob("CyberSand-Cumulative-Mechanical-001-Windows.zip"))
    if len(archives) != 1 or digest(archives[0].read_bytes()) != original.ARCHIVE_SHA:
        raise ValueError("Immutable first archive identity differs")
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=original.ROOT, text=True).strip()
    candidate = (original.ROOT / CANDIDATE_INPUT).read_bytes()
    committed = subprocess.check_output(["git", "show", source + ":" + CANDIDATE_INPUT], cwd=original.ROOT)
    if candidate != committed or digest(candidate) != CANDIDATE_SHADER_SHA:
        raise ValueError("The registered candidate shader differs from committed source")
    # CI checkout may be shallow. Fetch the immutable control identity explicitly;
    # do not substitute a moving branch or the archive's older shader.
    subprocess.run(["git", "fetch", "--no-tags", "--depth=1", "origin", CONTROL_SOURCE],
                   cwd=original.ROOT, check=True)
    control = subprocess.check_output(["git", "show", CONTROL_SOURCE + ":" + SHADER], cwd=original.ROOT)
    if digest(control) != CONTROL_SHADER_SHA:
        raise ValueError("The registered current cumulative control shader differs")
    probe = (original.ROOT / PROBE).read_bytes()
    if probe != subprocess.check_output(["git", "show", source + ":" + PROBE], cwd=original.ROOT):
        raise ValueError("The external palette observer differs from committed source")
    record = {"schema":"cybersand.cmr001.cold-shader-diagnostic.v2", "archive_source":original.SOURCE,
              "archive_sha256":original.ARCHIVE_SHA, "observer_and_shader_source":source,
              "original_shader_sha256":ORIGINAL_SHADER_SHA, "control_source":CONTROL_SOURCE,
              "control_shader_sha256":CONTROL_SHADER_SHA, "candidate_shader_sha256":digest(candidate),
              "candidate_input_path":CANDIDATE_INPUT, "candidate_selected_in_application":False,
              "external_probe_sha256":digest(probe),
              "only_replaced_path":SHADER, "original_main_deadline_seconds":60,
              "process_watchdog_seconds":600, "complete_later_application_qualified":False,
              "owner_evaluator":False, "physical_owner_acceptance":False, "disposition":"Draft/HOLD",
              "ok":False, "arms":[]}
    keys = ("APPDATA", "LOCALAPPDATA", "CYBERSAND_CUMULATIVE_CAPTURE",
            "CYBERSAND_LAUNCH_READY_RECEIPT", "CYBERSAND_LAUNCH_QUIT_AFTER_READY",
            "CYBERSAND_PALETTE_DISPATCH_VARIANT", "CYBERSAND_SHADER_CAPTURE", "CYBERSAND_SOURCE_REVISION")
    previous = {key:os.environ.get(key) for key in keys}
    try:
        for arm, shader, shader_source in (("control", control, CONTROL_SOURCE), ("candidate", candidate, source)):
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
            manifest = assemble_diagnostic_variant(extracted, manifest, shader, shader_source, arm=arm)
            baseline = dict(manifest["files_sha256"])
            sealed_metadata = metadata_digests(extracted)
            arm_record = {"name":arm, "sealed_original_payload_verified":True,
                          "modified_diagnostic_extraction":True,
                          "diagnostic_variant":manifest.get("diagnostic_variant"),
                          "launch_manifest_sha256":sealed_metadata[original.artifact.MANIFEST],
                          "launch_metadata_sha256":sealed_metadata, "rows":[]}
            record["arms"].append(arm_record)
            os.environ.update({"APPDATA":str(out / arm / "profile/Roaming"),
                               "LOCALAPPDATA":str(out / arm / "profile/Local"),
                               "CYBERSAND_CUMULATIVE_CAPTURE":str(evidence / arm / "images"),
                               "CYBERSAND_LAUNCH_QUIT_AFTER_READY":"0", "CYBERSAND_SOURCE_REVISION":original.SOURCE})
            for graphical in (False, True):
                label = arm + "-primary-" + ("graphical" if graphical else "headless")
                ready = evidence / (label + "-ready.json")
                os.environ["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(ready)
                command = [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c",
                           str(extracted / "Open Cumulative Workbench.cmd"), "-Smoke"]
                if graphical:
                    command.append("-GraphicalSmoke")
                row = original.run_process(label, command, evidence, 600,
                                               "CUMULATIVE_MECHANICAL_WORKBENCH", cwd=cwd)
                text = (evidence / (label + ".log")).read_text(encoding='utf-8', errors="replace")
                phases = [line for line in text.splitlines() if line.startswith((
                    "WORKBENCH_LAUNCH_PROGRESS ", "WORKBENCH_LAUNCH_READY ", "CUMULATIVE_MECHANICAL_WORKBENCH "))]
                arm_record["rows"].append({"graphical":graphical,"process":row,"phase_observations":phases,
                    "ready_receipt":json.loads(ready.read_text(encoding="utf-8")) if ready.is_file() else None})
                original.write(evidence / "comparison.json", record)
                # This verifies that the one registered replacement is still the
                # only changed sealed input, then removes fresh import products.
                if not graphical:
                    original.packaging.clean_generated_products(extracted, baseline)
                else:
                    # Keep this launch's generated class/import cache for the
                    # external visual probe; it adds no shader or project input.
                    # Full generated-product validation/removal follows the probe.
                    observed = original.packaging.inventory(extracted)
                    if any(observed.get(name) != sha for name, sha in baseline.items()):
                        raise ValueError("Diagnostic immutable payload changed during graphical launch")
                if metadata_digests(extracted) != sealed_metadata:
                    raise ValueError("Diagnostic package metadata changed during execution")
            arm_record["ok"] = all(r["process"]["status"] == "pass" and r["process"]["returncode"] == 0
                                   for r in arm_record["rows"])
            engines = list(extracted.glob("Godot*_console.exe"))
            if len(engines) != 1:
                raise ValueError("Expected one sealed console engine for graphical equality")
            label = arm + "-palette-bounded"
            captures = evidence / arm / "palette"
            os.environ.update({"CYBERSAND_PALETTE_DISPATCH_VARIANT":"bounded",
                               "CYBERSAND_SHADER_CAPTURE":str(captures), "CYBERSAND_SOURCE_REVISION":shader_source})
            command = [str(engines[0]), "--rendering-method", "gl_compatibility", "--audio-driver", "Dummy",
                       "--path", str(extracted / "godot"), "--script", str(original.ROOT / PROBE)]
            process = original.run_process(label, command, evidence, 600, "PALETTE_DISPATCH_DIAGNOSTIC", cwd=cwd)
            arm_record["palette_process"] = process
            arm_record["palette_cache_state"] = "after primary graphical launch; visual equality only"
            if process["status"] == "pass" and process["returncode"] == 0:
                arm_record["palette_frames"] = probe_frames((evidence / (label + ".log")).read_text(encoding="utf-8", errors="replace"), captures)
            else:
                arm_record["ok"] = False
            original.packaging.clean_generated_products(extracted, baseline)
            if metadata_digests(extracted) != sealed_metadata:
                raise ValueError("Diagnostic package metadata changed during palette execution")
            original.write(evidence / "comparison.json", record)
        record["candidate_arm_ok"] = record["arms"][1]["ok"]
        control_frames, candidate_frames = (arm.get("palette_frames", {}) for arm in record["arms"])
        record["raw_frames_identical"] = (bool(control_frames) and control_frames == candidate_frames and
            all((evidence / "control" / "palette" / name).read_bytes() ==
                (evidence / "candidate" / "palette" / name).read_bytes() for name in control_frames))
        record["ok"] = all(arm["ok"] for arm in record["arms"]) and record["raw_frames_identical"]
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
