#!/usr/bin/env python3
"""Replay one original censored/failing application case with exact runtime custody.

The registered fixture, display mode, selectors and watchdog remain unchanged.
Each hosted matrix job retains one original result. This is diagnostic evidence,
not full-regression qualification or a causal closure of the predecessor failure.
"""
from __future__ import annotations

import argparse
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

CASES = (
    "test_workbench_running_workshop",
    "test_workbench_water_composition_native",
    "test_workbench_presentation_submission",
    "test_megaflora002_app",
    "test_megaflora_performance_app",
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--case", required=True, choices=CASES)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--observe-process-tree", action="store_true",
                        help="Retain bounded read-only CPU/RSS samples of the original process and descendants")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {
        "schema": "cybersand.cumulative-recovery.application-diagnostic.v1",
        "status": "failed", "scope": __doc__, "case": args.case, "results": [],
        "original_failures_preserved": True, "full_regression_qualification": False,
        "physical_owner_acceptance": False, "disposition": "Draft/HOLD",
    }
    receipt = output / "diagnostic.json"

    def save() -> None:
        receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n",
                           encoding="utf-8")

    save()
    try:
        source = source_guard.source_identity(output / "source-admission-failure.json")
        report["source"] = source
        if source["commit"] != args.expected_source:
            raise ValueError("Checkout is not the requested exact source")
        platform = "windows" if os.name == "nt" else "linux"
        report["platform"] = platform
        runtime = custody.check(ROOT, platform)
        report["runtime_before"] = runtime
        manifest = json.loads((ROOT / custody.PROVENANCE[platform]).read_text(encoding="utf-8"))
        engine = args.godot.resolve(strict=True)
        engine_identity = {
            "sha256": runner.sha256(engine),
            "version": subprocess.check_output([str(engine), "--version"], text=True, timeout=60).strip(),
        }
        report["engine"] = engine_identity
        if engine_identity != {"sha256": manifest["godot_sha256"], "version": manifest["godot_version"]}:
            raise ValueError("Godot executable differs from the independently committed engine pin")
        # Discover the original Case; never construct a shorter or headless
        # substitute for the registered display mode, selector or watchdog.
        case = next(case for case in runner.discover_cases() if case.name == args.case)
        report["registered_case"] = runner.case_dict(case)
        report["fixture_sha256"] = runner.sha256(ROOT / "godot/tests" / (args.case + ".gd"))
        profile = output / "profile"
        profile.mkdir()
        environment = dict(os.environ, XDG_DATA_HOME=str(profile), XDG_CONFIG_HOME=str(profile),
                           APPDATA=str(profile), LOCALAPPDATA=str(profile / "local"),
                           CYBERSAND_SOURCE_REVISION=source["commit"], GODOT_SILENCE_ROOT_WARNING="1")
        # The manifest was independently admitted against source and materialized
        # bytes above. Do not derive the expected pin from the installed binary.
        environment.update(runner.native_qualification_environment(manifest["sha256"], source["commit"]))
        imported = runner.Case("import", ("--editor", "--quit"),
                               runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        report["registered_import"] = runner.case_dict(imported)
        save()
        record, failed = runner.run_case(str(engine), imported, output, "preflight", env=environment)
        report["results"].append(record)
        save()
        if not failed:
            record, failed = runner.run_case(str(engine), case, output, "case", env=environment,
                                           observe_process_tree=args.observe_process_tree)
            report["results"].append(record)
            save()
        else:
            report["incomplete_reason"] = "Original import failed; application case was not launched"
        after = source_guard.source_identity(output / "source-readback-failure.json")
        report["source_after"] = after
        report["runtime_after"] = custody.check(ROOT, platform)
        report["immutable_inputs"] = (
            source == after and runtime == report["runtime_after"]
            and runner.sha256(engine) == engine_identity["sha256"]
        )
        report["status"] = "passed" if not failed and report["immutable_inputs"] else "failed"
    except (OSError, ValueError, KeyError, TypeError, StopIteration, RuntimeError,
            subprocess.SubprocessError) as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        save()
    print("CUMULATIVE_RECOVERY_DIAGNOSTIC " + json.dumps(
        {key: report.get(key) for key in ("case", "source", "status", "immutable_inputs", "error")},
        sort_keys=True))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
