#!/usr/bin/env python3
"""Matched original/observation-only Windows Architecture component.

Both arms execute fresh original flagship production, graphics, all four full
routes and fresh-process reopen. Original process and 180-second route deadlines
remain. A failed original or observed arm makes this diagnostic campaign fail.
This is not full-regression or owner acceptance.
"""
from __future__ import annotations
import argparse
from dataclasses import replace
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
from check_art_runtime import check as check_runtime
from run_art_collaborative_gates import source_identity

NAMES = ("test_architecture_flagships_native", "test_architecture_flagships_render",
         "test_architecture_gameplay", "test_architecture_gameplay_reopen")
PROBE = "res://tests/probe_cumulative_architecture_recovery.gd"
PRODUCT_SOURCE = "8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8"
PRODUCT_PATHS = ("native/include", "native/src", "godot/native_extension", "godot/scripts",
                 "godot/shaders", "godot/project.godot", "godot/addons/cybersand_native",
                 "godot/addons/godot-rapier2d")


def cases_for(arm: str) -> list[runner.Case]:
    if arm not in {"original", "observed"}:
        raise ValueError("Unknown diagnostic arm")
    all_cases = {case.name: case for case in runner.discover_cases()}
    cases = [all_cases[name] for name in NAMES]
    if arm == "observed":
        cases = [replace(case, flags=("--script", PROBE))
                 if case.name == "test_architecture_gameplay" else case for case in cases]
    return cases


def write(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("Actual Windows execution is required")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    if source != os.environ.get("GITHUB_SHA"):
        raise ValueError("Checkout is not the workflow source")
    source_before = source_identity(output / "source-admission-failure.json")
    subprocess.run(["git", "diff", "--exit-code", PRODUCT_SOURCE, source, "--", *PRODUCT_PATHS], cwd=ROOT, check=True)
    report = {"schema": "cybersand.cumulative-recovery.architecture-observation.v1",
              "source": source, "source_before": source_before,
              "product_source": PRODUCT_SOURCE, "status": "running",
              "complete": False, "arms": [], "physical_owner_acceptance": False,
              "full_regression_qualification": False, "scope": __doc__}
    path = output / "architecture-observation.json"
    write(path, report)
    try:
        with windows.metadata_budget():
            engine, report["engine"] = windows.prepare_godot(args.godot_archive.resolve(strict=True))
            report["runtime"] = check_runtime(ROOT, "windows")
            before = windows.tested_inputs(ROOT)
        report["inputs_before"] = before
        report["probe_sha256"] = runner.sha256(ROOT / "godot/tests/probe_cumulative_architecture_recovery.gd")
        write(path, report)
        os.environ["CYBERSAND_SOURCE_REVISION"] = source
        for arm in ("original", "observed"):
            directory = output / arm
            directory.mkdir()
            cases = cases_for(arm)
            contexts = runner.architecture_context.prepare_contexts(cases, directory)
            arm_report = {"arm": arm, "status": "running", "results": [], "observations": [],
                          "cases": [{"name": c.name, "flags": c.flags, "timeout": c.timeout,
                                     "requires_display": c.requires_display} for c in cases]}
            report["arms"].append(arm_report)
            imported = runner.Case("import", ("--editor", "--quit"),
                                   runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
            record, failed = runner.run_case(str(engine), imported, directory, "preflight")
            arm_report["results"].append(record)
            write(path, report)
            if failed:
                arm_report.update(status="failed", incomplete_reason="original import failed")
                continue
            for case in cases:
                record, _failed = runner.run_case(str(engine), case, directory, "case",
                    **runner.context_case_kwargs(case, contexts, arm_report["results"]))
                record["log_sha256"] = runner.sha256(directory / record["log"])
                arm_report["results"].append(record)
                if case.name == "test_architecture_gameplay":
                    prefix = "CUMULATIVE_ARCHITECTURE_OBSERVATION "
                    arm_report["observations"] = [json.loads(line[len(prefix):])
                        for line in (directory / record["log"]).read_text(encoding="utf-8", errors="replace").splitlines()
                        if line.startswith(prefix)]
                write(path, report)
            arm_report["status"] = "passed" if all(row["status"] == "passed" for row in arm_report["results"]) else "failed"
            if arm == "observed" and not arm_report["observations"]:
                arm_report.update(status="failed", observation_error="No actual timing observations")
            write(path, report)
        with windows.metadata_budget():
            after = windows.tested_inputs(ROOT)
        report["inputs_after"] = after
        report["source_after"] = source_identity(output / "source-completion-failure.json")
        report["immutable_inputs"] = before == after and report["source_after"] == source_before
        report["complete"] = len(report["arms"]) == 2 and all(len(arm["results"]) == 5 for arm in report["arms"])
        report["status"] = "passed" if report["complete"] and report["immutable_inputs"] and all(
            arm["status"] == "passed" for arm in report["arms"]) else "failed"
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        write(path, report)
    print(json.dumps({key: report.get(key) for key in ("source", "status", "complete", "immutable_inputs", "error")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
