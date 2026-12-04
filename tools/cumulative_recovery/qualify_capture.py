#!/usr/bin/env python3
"""Qualify one original capture-related case on the exact Linux/Windows source.

The five original capture fixtures retain their 1,200-second watchdogs.
The separate native host provenance observer retains its registered complex-fixture watchdog. Each job owns a fresh profile and original import. Only the paused
capture worker may differ from preserved R product sources; U/R native and
Rapier bytes remain pinned. This is a focused campaign, not full regression,
portable evaluator qualification or physical owner acceptance.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import check_art_runtime as custody
import run_art_collaborative_gates as source_guard
import run_godot_regressions as runner

CASES = ("test_paint_editor_executor", "test_paint_editor_native",
         "test_paint_editor_workbench", "test_art_undo", "test_megaflora002_app")
OBSERVER_CASE = "test_liquid_host_evidence"
OBSERVER_SOURCE = "c35778c484d75c5224dd771217566db80700b88b"
PRESERVED_SOURCE = "8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8"
PRODUCT_PATHS = ("native/include", "native/src", "godot/native_extension",
                 "godot/scripts", "godot/shaders", "godot/project.godot")
WORKER_PATH = "godot/scripts/simulation_worker.gd"
RUNTIME_PINS = {
    "linux": {"native": "8c251a300a9fd2d8d483dc629273a4cb32e4a31dc248d2e8159bb174c5292a22",
              "backend": "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e"},
    "windows": {"native": "caa4a06bdd7eaa6b885363cb5fcf6ca76336b937920e818156ddb8d6bf088fe4",
                "backend": "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"},
}


def registered_case(name: str) -> runner.Case:
    if name not in (*CASES, OBSERVER_CASE):
        raise ValueError("Case is outside the original capture and provenance observer populations")
    case = next(case for case in runner.discover_cases() if case.name == name)
    expected_timeout = (runner.execution_policy.case_seconds(name, False, complex_fixture=True)
                        if name == OBSERVER_CASE else 1200)
    if (case.flags != ("--script", "res://tests/" + name + ".gd")
            or case.requires_display or case.timeout != expected_timeout):
        raise ValueError("Original registered capture fixture, display mode or deadline changed")
    return case


def source_scope(source: str) -> dict:
    changed = subprocess.check_output(
        ["git", "diff", "--name-only", "-z", PRESERVED_SOURCE, source, "--", *PRODUCT_PATHS],
        cwd=ROOT).decode("utf-8").split("\0")
    changed = sorted(path for path in changed if path)
    if set(changed) - {WORKER_PATH}:
        raise ValueError("Product changes exceed the held paused capture worker: " + ", ".join(changed))
    fixtures = {}
    for name in CASES:
        path = "godot/tests/" + name + ".gd"
        original = subprocess.check_output(["git", "show", PRESERVED_SOURCE + ":" + path], cwd=ROOT)
        actual = (ROOT / path).read_bytes()
        if actual != original:
            raise ValueError("Original complete fixture changed: " + path)
        fixtures[path] = hashlib.sha256(actual).hexdigest()
    # Preserve the already-published fail-fast observer and its original policy.
    observer_inputs = {}
    for path in ("godot/tests/test_liquid_host_evidence.gd", "godot/scripts/liquid_host_evidence.gd",
                 "tools/ci/run_godot_regressions.py", "tools/ci/execution_policy.py",
                 "godot/tests/support/ci_execution_policy.json"):
        original = subprocess.check_output(["git", "show", OBSERVER_SOURCE + ":" + path], cwd=ROOT)
        actual = (ROOT / path).read_bytes()
        if actual != original:
            raise ValueError("Original published observer or watchdog changed: " + path)
        observer_inputs[path] = hashlib.sha256(actual).hexdigest()
    return {"observer_inputs": observer_inputs, "preserved_product_source": PRESERVED_SOURCE, "product_delta": changed,
            "worker_sha256": runner.sha256(ROOT / WORKER_PATH),
            "original_fixture_sha256": fixtures, "all_five_original_fixtures_unchanged": True}


def check_runtime(platform: str) -> dict:
    runtime = custody.check(ROOT, platform)
    for kind, expected in RUNTIME_PINS[platform].items():
        if runtime["provenance"][kind]["runtime_sha256"] != expected:
            raise ValueError("Held capture campaign requires preserved U/R " + kind + " bytes")
    return runtime


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--case", required=True, choices=(*CASES, OBSERVER_CASE))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.cumulative-recovery.capture-qualification.v1",
              "status": "failed", "scope": __doc__, "case": args.case, "results": [],
              "original_failures_preserved": True, "full_regression_qualification": False,
              "evaluator_qualified": False, "physical_owner_acceptance": False,
              "disposition": "Draft/HOLD"}
    receipt = output / "capture-qualification.json"

    def save() -> None:
        receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n",
                           encoding="utf-8")

    save()
    try:
        source = source_guard.source_identity(output / "source-admission-failure.json")
        report["source_before"] = source
        if source["commit"] != args.expected_source:
            raise ValueError("Checkout is not the requested exact source")
        report["source_scope"] = source_scope(source["commit"])
        platform = "windows" if os.name == "nt" else "linux"
        report["platform"] = platform
        runtime = check_runtime(platform)
        report["runtime_before"] = runtime
        manifest = json.loads((ROOT / custody.PROVENANCE[platform]).read_text(encoding="utf-8"))
        engine = args.godot.resolve(strict=True)
        engine_identity = {"sha256": runner.sha256(engine), "version": subprocess.check_output(
            [str(engine), "--version"], text=True, timeout=60).strip()}
        report["engine"] = engine_identity
        if engine_identity != {"sha256": manifest["godot_sha256"], "version": manifest["godot_version"]}:
            raise ValueError("Official Godot executable differs from its committed engine pin")
        case = registered_case(args.case)
        report["registered_case"] = runner.case_dict(case)
        imported = runner.Case("import", ("--editor", "--quit"),
                               runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        report["registered_import"] = runner.case_dict(imported)
        profile = output / "profile"
        profile.mkdir()
        environment = dict(os.environ, XDG_DATA_HOME=str(profile), XDG_CONFIG_HOME=str(profile),
                           APPDATA=str(profile), LOCALAPPDATA=str(profile / "local"),
                           CYBERSAND_SOURCE_REVISION=source["commit"], GODOT_SILENCE_ROOT_WARNING="1")
        environment.update(runner.native_qualification_environment(manifest["sha256"], source["commit"]))
        save()
        record, failed = runner.run_case(str(engine), imported, output, "preflight", env=environment)
        report["results"].append(record)
        save()
        if not failed:
            record, failed = runner.run_case(str(engine), case, output, "case", env=environment)
            report["results"].append(record)
            save()
        else:
            report["incomplete_reason"] = "Original import failed; application case was not launched"
        report["source_after"] = source_guard.source_identity(output / "source-readback-failure.json")
        report["source_scope_after"] = source_scope(source["commit"])
        report["runtime_after"] = check_runtime(platform)
        report["immutable_inputs"] = (source == report["source_after"]
            and report["source_scope"] == report["source_scope_after"]
            and runtime == report["runtime_after"]
            and runner.sha256(engine) == engine_identity["sha256"])
        report["status"] = "passed" if not failed and report["immutable_inputs"] else "failed"
    except (OSError, ValueError, KeyError, TypeError, StopIteration, RuntimeError,
            subprocess.SubprocessError) as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        save()
    print("RECOVERY_CAPTURE_QUALIFICATION " + json.dumps({key: report.get(key) for key in
          ("source_before", "platform", "case", "status", "immutable_inputs", "error")}, sort_keys=True))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
