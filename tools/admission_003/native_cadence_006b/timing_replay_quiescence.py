#!/usr/bin/env python3
"""Replay frozen quiescence numerical/semantic values without changing artifacts.

The observer is frozen separately from the GDS application and genuine native
producer. This adapter adds no result exceptions. Full original ZIP, genuine
producer and complete source custody remain a separate qualification receipt.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path, PureWindowsPath
import subprocess
import sys

APPLICATION = "33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1"
TREE = "34e51a3c188ea547bb4b67a899bc397b8092d175"
OBSERVER = "87be82aea6195a9af18a098f096df35d8f1395b0"
OBSERVER_TREE = "e88e0913799a5f16a3ed9d18d3c44fa570a5cae8"
COMPILED = "02ee99eb882890301af2946c4566ab8b64e587eb"
NATIVE = "f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad"
TOOLS = "tools/admission_003/native_cadence_006b"


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def load_module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def original_file(repository, source, name):
    return subprocess.check_output(["git", "-C", str(repository), "show", source + ":" + name], timeout=60)


def frozen_imports(repository, roots, explicit):
    paths = set(explicit)
    for module in list(sys.modules.values()):
        name = getattr(module, "__file__", None)
        if name:
            path = Path(name).resolve()
            if path.suffix == ".py" and any(path.is_relative_to(root) for root in roots):
                paths.add(path)
    result = {}
    for path in sorted(paths):
        root = next(root for root in roots if path.is_relative_to(root))
        relative = path.relative_to(root).as_posix()
        source = roots[root]
        require(path.read_bytes() == original_file(repository, source, relative), "Frozen helper changed: " + relative)
        result[source + ":" + relative] = sha(path)
    return result


def focused(report, root, driver, fixed):
    original = driver.reuse.load_module(fixed.ROOT / TOOLS / "scheduler_run_original_policy_abba.py", "_006b_replay_original_focused")
    case = original.foundation.select_cases(fixed.runner.discover_cases(), "megaflora")[0]
    require(case.timeout == 1200 and case.requires_display and report["graphical"] is True
            and report["focused_case"] == fixed.runner.case_dict(case), "Original focused descriptor differs")
    fixture_paths = ("godot/tests/test_megaflora_performance_app.gd", "godot/tests/fixtures/megaflora_performance_rest_cut.json")
    for name in fixture_paths:
        require((fixed.ROOT / name).read_bytes() == fixed.windows.git(fixed.ROOT, "show", original.BASELINE + ":" + name)
                and sha(fixed.ROOT / name) == report["original_fixture_sha256"][name], "Original focused fixture differs")
    row = report["focused"]
    require(row["failed"] is False and row["errors"] == [] and row["directory"] == "01-original-focused"
            and row["binary_before"] == row["binary_after"] == report["binary_identity"], "Focused process failed or runtime changed")
    expected = {"CYBERSAND_SOURCE_REVISION": APPLICATION, "MEGAFLORA_SOURCE_SHA": APPLICATION,
        "MEGAFLORA_EXPECTED_NATIVE_SHA256": NATIVE, "CYBERSAND_006B_COMPILED_SOURCE_REVISION": COMPILED,
        "CYBERSAND_006B_OBSERVER_SOURCE": OBSERVER, "CYBERSAND_NATIVE_CADENCE_MODE": "published_poll",
        "CYBERSAND_NATIVE_OWNER_POLICY": "owner_plus_one", "CYBERSAND_NATIVE_OWNER_POLICY_TRACE": "1",
        "CYBERSAND_NATIVE_STEP_QUIESCENCE": "1", "CYBERSAND_CI_WATCHDOG_SCALE": "1"}
    require(row["selected_environment"] == expected, "Focused actual environment differs")
    command = fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"], case, platform="win32")
    command[command.index("--path") + 1] = report["project_path"]
    require(command == row["process"]["command"], "Focused original command differs")
    require(PureWindowsPath(row["process"]["log"]).name == row["process"]["log"], "Focused log escaped assigned directory")
    raw = driver.process_values(row["process"], root / row["directory"] / row["process"]["log"], case, fixed)
    scope = original.scope_trace(raw, APPLICATION, "owner_plus_one", row["process"])
    terminal = original.original.validate_mature_terminal(raw, row["process"], APPLICATION)
    require(scope == row["owner_scope_trace"] and terminal == row["original_mature_terminal"], "Focused original reader values differ")
    require(report["equal_physical_work_comparison_claimed"] is False and report["unmodified_B_pass"] is False,
            "Focused route acquired unsupported comparison credit")
    return {"status": "passed", "owner_scope_trace": scope, "original_mature_terminal": terminal,
            "original_deadline_seconds": 1200, "equal_work_comparison": False, "unmodified_B_pass": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application-root", required=True, type=Path)
    parser.add_argument("--observer-root", required=True, type=Path)
    parser.add_argument("--repository-root", required=True, type=Path)
    parser.add_argument("--campaign", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    result = {"schema": "cybersand.006b.quiescence-frozen-value-replay.v1", "status": "failed", "errors": [],
              "original_campaign_sha256": sha(args.campaign), "application_source": APPLICATION,
              "compiled_source": COMPILED, "observer_source": OBSERVER, "replay_adapter_sha256": sha(__file__),
              "outer_zip_producer_and_complete_source_custody_independently_required": True,
              "default_selection": False, "no_original_artifact_modified": True}
    try:
        application, observer = args.application_root.resolve(), args.observer_root.resolve()
        sys.path.insert(0, str(observer / TOOLS))
        driver = load_module(observer / TOOLS / "timing_quiescence_windows.py", "_006b_frozen_quiescence_driver")
        require(driver.ROOT == observer and driver.APPLICATION == APPLICATION and driver.APPLICATION_TREE == TREE,
                "Frozen observer identity differs")
        qualification, fixed = driver.reuse.application_tools(application)
        reader = driver.reuse.load_module(observer / driver.READER, "_006b_frozen_quiescence_reader")
        step = reader.load_reader(observer / driver.STEP_READER)
        report = step.strict_json(args.campaign.read_text(encoding="utf-8"))
        require(report["status"] == "passed" and report["errors"] == [], "Original campaign did not pass")
        require(report["schema"] == "cybersand.006b.quiescence-windows-campaign.v1"
                and report["run_id"] == "48596112930" and report["run_attempt"] == "1", "Different original campaign")
        require(report["source"]["commit"] == APPLICATION and report["source"]["tree"] == TREE
                and report["observer"]["commit"] == OBSERVER and report["observer"]["tree"] == OBSERVER_TREE
                and report["reuse"]["application_source"] == report["source"],
                "Application/observer source differs")
        require(report["reuse"]["compiled_source"] == COMPILED and report["reuse"]["exact_compiled_input_count"] == 157
                and report["reuse"]["manifest_rewritten"] is False and report["reuse"]["new_native_build_claimed"] is False
                and report["native_build_performed"] is False and report["binary_identity"]["native"]["sha256"] == NATIVE,
                "Compiled source/binary or native-reuse labeling differs")
        runtime = report["reuse"]["original_verified_runtime"]
        expected_binaries = {"godot_launcher": report["engine"]["console_sha256"],
                            "godot_engine": report["engine"]["runtime_sha256"],
                            "native": runtime["cybersand_runtime"]["sha256"],
                            "rapier": runtime["rapier_runtime"]["sha256"]}
        require(set(report["binary_identity"]) == set(expected_binaries)
                and all(report["binary_identity"][key]["sha256"] == value for key, value in expected_binaries.items()),
                "Actual four binaries differ from retained runtime/engine witnesses")
        explicit = [observer / TOOLS / "timing_quiescence_windows.py", observer / TOOLS / "timing_native_runtime_reuse.py",
                    observer / driver.READER, observer / driver.STEP_READER,
                    application / TOOLS / "qualification_application.py", application / TOOLS / "run_production_policy_abba.py"]
        require(set(report["observer"]["files"]) == {path.relative_to(observer).as_posix() for path in explicit if path.is_relative_to(observer)},
                "Original observer file population differs")
        for name, digest in report["observer"]["files"].items():
            require(sha(observer / name) == digest, "Recorded observer bytes differ")
        root = args.campaign.resolve().parent
        if report["task"] == "step":
            comparison = driver.validate_step_campaign(report, root, fixed, reader, step)
            require(comparison == report["comparison"], "Original Step comparison values differ")
        elif report["task"] == "originals":
            comparison = driver.validate_originals(report, root, qualification, fixed, step)
            require(comparison == report["comparison"], "Original18 semantic comparison values differ")
            explicit.append(application / TOOLS / "qualification_read_application.py")
        else:
            require(report["task"] == "focused", "Unknown retained task")
            comparison = focused(report, root, driver, fixed)
            explicit.append(application / TOOLS / "scheduler_run_original_policy_abba.py")
        result.update(frozen_imported_helpers=frozen_imports(args.repository_root, {application: APPLICATION, observer: OBSERVER}, explicit),
                      task=report["task"], graphical=report["graphical"], original_status=report["status"],
                      comparison=comparison, status="passed")
    except Exception as error:
        result["errors"].append(repr(error))
    (output / "quiescence-frozen-replay.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({k: result.get(k) for k in ("status", "task", "graphical", "errors")}, sort_keys=True))
    return int(result["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
