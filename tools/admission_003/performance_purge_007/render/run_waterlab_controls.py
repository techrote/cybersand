#!/usr/bin/env python3
"""Four fresh-process Water Feel mode/paired-RGBA functional controls.

Uses an already delivered, fixed portable ZIP and the original recovery
integrity/process helpers. No production or packaged observer file is changed.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import sys

from read_waterlab_controls import compare_cases, read_case, require, sha

SOURCE = "cb372da107f94e37d151ad29543889fec035fc38"
TREE = "9d606375f66f302450c3b725839c341a6dc55152"
RECOVERY_BLOB = "5a5c7148a6afe5f9c5371b376e1549b95c516e9f"
PACKAGE = {"file": "CYBERSAND-007-selected-007-Windows.zip", "source": SOURCE, "tree": TREE,
           "bytes": 99631376, "sha256": "b779ac805f5572be98b9268e2a8c47027f0ab2fbb1fb8c33ff959fef007d4ceb"}
NATIVE_SHA = "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
RAPIER_SHA = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
CASES = (("waterlab-coverage", False), ("waterlab-coverage", True),
         ("waterlab-oriented", True), ("waterlab-oriented", False))
ENVIRONMENT_KEYS = (
    "CYBERSAND_PALETTE_RGBA_CACHE", "CYBERSAND_VAPOUR_SEED_SCAN",
    "CYBERSAND_RENDER_PADDED_COPY", "CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES",
    "CYBERSAND_WATER_NEIGHBOUR_REUSE_006A", "CYBERSAND_EXACT_MATERIAL_UPLOAD",
    "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE", "CYBERSAND_NATIVE_OWNER_POLICY",
    "CYBERSAND_NATIVE_CADENCE_MODE", "CYBERSAND_NATIVE_STEP_QUIESCENCE",
    "CYBERSAND_NATIVE_STEP_STATUS", "CYBERSAND_PALETTE_CACHE",
    "CYBERSAND_PALETTE_MATERIAL_DOMAIN", "CYBERSAND_PALETTE_STATIC_REGION_CACHE",
    "CYBERSAND_PALETTE_FULL_HISTORY",
)


def load_recovery(path):
    raw = path.read_bytes()
    blob = hashlib.sha1(b"blob " + str(len(raw)).encode("ascii") + b"\0" + raw).hexdigest()
    require(blob == RECOVERY_BLOB, "Recovery helper differs from the previously executed source")
    specification = importlib.util.spec_from_file_location("waterlab_original_recovery", path)
    require(specification is not None and specification.loader is not None, "Cannot load original recovery helper")
    module = importlib.util.module_from_spec(specification)
    specification.loader.exec_module(module)
    return module


@contextmanager
def process_environment(values):
    # This single-process sequential runner restores its own environment after
    # each child. Original run_owned still strips credentials and PSModulePath.
    saved = dict(os.environ)
    try:
        for key in list(os.environ):
            if key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_")):
                del os.environ[key]
        os.environ.update(values)
        yield
    finally:
        os.environ.clear()
        os.environ.update(saved)


def run_controls(package, recovery_module, helper, output, *, seconds=10):
    require(sys.platform == "win32", "This route requires actual Windows execution")
    require(sys.version_info >= (3, 11), "Python 3.11 or newer is required by original file_digest")
    require(type(seconds) is int and seconds == 10, "The bounded functional plan uses ten seconds per timed window")
    package, recovery_module, helper, output = (
        Path(value).resolve() for value in (package, recovery_module, helper, output))
    require(not output.exists(), "Preserve earlier evidence; choose a fresh output directory")
    profiles_root = output.with_name(output.name + "-profiles")
    require(not profiles_root.exists(), "Fresh user profiles are required")
    require(helper.is_file() and recovery_module.is_file(), "Missing external source helper")
    output.mkdir(parents=True)
    profiles_root.mkdir()
    recovery = load_recovery(recovery_module)
    extracted = output / "extracted"
    receipts = output / "receipts"
    receipts.mkdir()
    report = {"schema": "cybersand007.water-feel-control-run.v1", "status": "FAIL",
              "source": SOURCE, "tree": TREE, "package": PACKAGE, "cases": [],
              "scope": "Original public Water Feel Apply/reset and real modes 1/2; four functional paired/RGBA controls, no FPS or GPU ranking",
              "watchdogs": {"ordinary_preparation_seconds": 300, "each_case_seconds": 600,
                            "case_count": 4, "ordinary_case_thresholds_changed": False},
              "physical_acceptance": False, "original_gate_acceptance": False, "merge_authorized": False}
    sources = {"helper": helper, "runner": Path(__file__).resolve(),
               "reader": Path(__file__).resolve().with_name("read_waterlab_controls.py"),
               "original_recovery": recovery_module}
    source_hashes = {name: sha(path) for name, path in sources.items()}
    report["control_sources_sha256"] = source_hashes
    manifest = None

    def checkpoint():
        recovery.write_json(receipts / "waterlab-execution.json", report)

    checkpoint()
    try:
        manifest, report["integrity"] = recovery.inspect_package(package, PACKAGE, extracted)
        require(manifest["arm"] == "selected-007" and len(manifest["files_sha256"]) == 1926,
                "Corrected selected portable inventory differs")
        require(manifest["runtime"]["native"]["sha256"] == NATIVE_SHA and
                sha(extracted / "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll") == RAPIER_SHA,
                "Genuine native/Rapier bytes differ")
        recovery.write_json(receipts / "PACKAGE.json", manifest)
        profiles = recovery.read_json(extracted / "profiles.json")
        recovery.write_json(receipts / "profiles.json", profiles)
        candidates = [profile for profile in profiles if profile["name"] == "candidate"]
        require(len(candidates) == 1, "Unique packaged candidate profile is required")
        candidate_environment = {key: str(value) for key, value in candidates[0]["environment"].items()}
        require(all(re.fullmatch(r"CYBERSAND_[A-Z0-9_]+", key) for key in candidate_environment),
                "Invalid packaged environment key")
        report["packaged_candidate_environment"] = candidate_environment
        ready_path = extracted / "logs/ordinary-play-ready.json"
        require(not ready_path.exists(), "Do not accept a stale ordinary readiness receipt")
        prep = receipts / "ordinary-preparation"
        prep.mkdir()
        with process_environment({}):
            report["ordinary_preparation"] = recovery.run_owned(
                recovery.batch_command(extracted, "000PLAY.bat", "-Smoke", "-Workers", "1"),
                extracted, prep / "ordinary-play.log", 300)
        require(report["ordinary_preparation"]["status"] == "PASS", "Actual packaged ordinary launch/import failed")
        ready = recovery.read_json(ready_path)
        recovery.validate_ready(ready, SOURCE)
        recovery.write_json(prep / "original-readiness.json", ready)
        checkpoint()

        for index, (fixture, rgba) in enumerate(CASES, 1):
            label = f"{index:02d}-{fixture}-{'rgba' if rgba else 'paired'}"
            folder = receipts / label
            folder.mkdir()
            profile_root = profiles_root / label
            appdata, localdata = profile_root / "AppData", profile_root / "LocalAppData"
            appdata.mkdir(parents=True)
            localdata.mkdir()
            environment = dict(candidate_environment)
            environment.update({
                "CYBERSAND_PALETTE_RGBA_CACHE": "1" if rgba else "0",
                "CYBERSAND_WATER_NEIGHBOUR_REUSE_006A": "0",
                "CYBERSAND_EXACT_MATERIAL_UPLOAD": "0",
                "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE": "0",
                "CYBERSAND_PALETTE_STATIC_REGION_CACHE": "0",
                "CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES": "0",
                "CYBERSAND_PALETTE_FULL_HISTORY": "0", "CYBERSAND_PALETTE_CACHE": "1",
                "CYBERSAND_PALETTE_STATIC_REGION_TRACE": "0", "CYBERSAND_EMISSION_REUSE_TRACE": "0",
                "CYBERSAND_SOURCE_REVISION": SOURCE, "CYBERSAND_007_ARM": "selected-007",
                "CYBERSAND_007_PROFILE": "waterlab-rgba" if rgba else "waterlab-paired",
                "CYBERSAND_007_FIXTURE": fixture, "CYBERSAND_007_VIEW": "source-default",
                "CYBERSAND_007_SECONDS": str(seconds), "CYBERSAND_007_WORKERS": "1",
                "CYBERSAND_007_OUTPUT": str(folder), "GODOT_SILENCE_ROOT_WARNING": "1",
                "APPDATA": str(appdata), "LOCALAPPDATA": str(localdata),
            })
            expected = {name: environment.get(name, "") for name in ENVIRONMENT_KEYS}
            recovery.write_json(folder / "configuration.json",
                                {"fixture": fixture, "rgba": rgba, "environment": environment,
                                 "base_profile": "candidate", "scope": "External functional supplement"})
            command = [str(extracted / "Godot_v4.7-stable_win64_console.exe"),
                       "--audio-driver", "Dummy", "--path", str(extracted / "godot"),
                       "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle",
                       "--resolution", "1920x1080", "--script", str(helper), "--", "--workbench"]
            row = {"case": label, "fixture": fixture, "rgba": rgba, "status": "FAIL"}
            try:
                with process_environment(environment):
                    row["process"] = recovery.run_owned(command, extracted, folder / "process.log", 600)
                require(row["process"]["status"] == "PASS", "Water Feel helper process failed or timed out")
                log = (folder / "process.log").read_text(encoding="utf-8-sig", errors="replace")
                require(re.search(r"(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:)", log) is None,
                        "Godot reported an error; retain the complete log")
                summary = read_case(folder, manifest, source_hashes["helper"], fixture, rgba, expected, seconds)
                recovery.write_json(folder / "control-readback.json", summary)
                row.update(summary)
            except Exception as error:
                row["error"] = type(error).__name__ + ": " + str(error)
            report["cases"].append(row)
            checkpoint()
            print("WATERLAB_CONTROL", json.dumps(row), flush=True)
        report["matched_inputs"] = compare_cases(report["cases"])
        report["status"] = "PASS"
    except Exception as error:
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        if manifest is not None:
            changed = [name for name, digest in manifest["files_sha256"].items()
                       if not (extracted / name).is_file() or sha(extracted / name) != digest]
            report["post_run_immutable_inputs"] = {
                "status": "PASS" if not changed else "FAIL", "files": len(manifest["files_sha256"]), "changed": changed}
            if changed:
                report["status"] = "FAIL"
        changed_sources = [name for name, path in sources.items()
                           if not path.is_file() or sha(path) != source_hashes[name]]
        report["post_run_control_sources"] = {"status": "PASS" if not changed_sources else "FAIL",
                                              "changed": changed_sources}
        if changed_sources:
            report["status"] = "FAIL"
        report["artifact_scope"] = "Retain receipts/ including every raw frame/upload row, PNG and process log; extracted/ and sibling profile caches are reproducible runtime staging, not evidence artifacts"
        checkpoint()
    print("WATERLAB_RESULT", report["status"], flush=True)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", type=Path, required=True, help="Already acquired corrected selected portable ZIP")
    parser.add_argument("--recovery-module", type=Path, required=True, help="Exact windows_recovery.py from 483261d29f9e42524279567962a50fc8ce65e49d")
    parser.add_argument("--helper", type=Path, default=Path(__file__).resolve().parents[1] / "gameplay_waterlab_probe.gd")
    parser.add_argument("--output", type=Path, required=True, help="Fresh Windows staging/evidence root")
    arguments = parser.parse_args()
    return 0 if run_controls(arguments.package, arguments.recovery_module, arguments.helper,
                            arguments.output)["status"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
