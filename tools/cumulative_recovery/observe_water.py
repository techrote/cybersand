#!/usr/bin/env python3
"""Same-job original and observation-only Water application replay on Windows.

Both arms retain the complete original registry case, graphical selectors,
280-draw/2,056-publication populations and all inner/outer deadlines. The
observed arm substitutes an inherited fixture that times the original host
callbacks. Both arms use the same bounded external process-tree observer.
Original failures remain failures; this is not full-regression acceptance.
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
import check_art_runtime as custody
import run_art_collaborative_gates as source_guard
import run_godot_regressions as runner

CASE_NAME = "test_workbench_water_composition_native"
ORIGINAL_SCRIPT = "res://tests/test_workbench_water_composition_native.gd"
OBSERVED_SCRIPT = "res://tests/probe_cumulative_water_recovery.gd"
CLOCK_PREFIX = "RECOVERY_WATER_CALLBACK_CLOCKS "
PRODUCT_SOURCE = "8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8"
PRODUCT_PATHS = ("native/include", "native/src", "godot/native_extension",
                 "godot/scripts", "godot/shaders", "godot/project.godot")


def case_for(arm: str) -> runner.Case:
    if arm not in {"original", "observed"}:
        raise ValueError("Unknown Water diagnostic arm")
    case = next(case for case in runner.discover_cases() if case.name == CASE_NAME)
    if case.flags.count(ORIGINAL_SCRIPT) != 1:
        raise ValueError("Original Water registry script binding changed")
    if arm == "observed":
        case = replace(case, flags=tuple(OBSERVED_SCRIPT if part == ORIGINAL_SCRIPT else part
                                         for part in case.flags))
    return case


def write(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n",
                    encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("This matched qualification requires actual Windows execution")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / "water-observation.json"
    report = {"schema": "cybersand.cumulative-recovery.water-observation.v1",
              "status": "failed", "scope": __doc__, "arms": [],
              "complete_two_arm_execution": False, "full_regression_qualification": False,
              "physical_owner_acceptance": False, "original_failures_preserved": True,
              "disposition": "Draft/HOLD", "common_external_process_observer": True,
              "arm_order": ["original", "observed"],
              "timing_limits": "Fixed arm order and observer costs may affect elapsed time. "
                               "Callback/interval clocks are wall durations, not CPU or GPU time."}
    write(receipt, report)
    try:
        source = source_guard.source_identity(output / "source-admission-failure.json")
        if source["commit"] != args.expected_source:
            raise ValueError("Checkout is not the requested exact source")
        report["source_before"] = source
        subprocess.run(["git", "diff", "--exit-code", PRODUCT_SOURCE, source["commit"],
                        "--", *PRODUCT_PATHS], cwd=ROOT, check=True)
        report["unchanged_product_source"] = PRODUCT_SOURCE
        runtime = custody.check(ROOT, "windows")
        report["runtime_before"] = runtime
        manifest = json.loads((ROOT / custody.PROVENANCE["windows"]).read_text(encoding="utf-8"))
        engine = args.godot.resolve(strict=True)
        engine_identity = {"sha256": runner.sha256(engine), "version": subprocess.check_output(
            [str(engine), "--version"], text=True, timeout=60).strip()}
        if engine_identity != {"sha256": manifest["godot_sha256"], "version": manifest["godot_version"]}:
            raise ValueError("Official engine differs from its independently committed pin")
        report["engine"] = engine_identity
        report["fixture_sha256"] = {script: runner.sha256(ROOT / "godot" / script.removeprefix("res://"))
                                    for script in (ORIGINAL_SCRIPT, OBSERVED_SCRIPT)}
        imported = runner.Case("import", ("--editor", "--quit"),
                               runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        report["registered_import"] = runner.case_dict(imported)
        for arm in report["arm_order"]:
            directory = output / arm
            directory.mkdir()
            profile = directory / "profile"
            profile.mkdir()
            environment = dict(os.environ, XDG_DATA_HOME=str(profile), XDG_CONFIG_HOME=str(profile),
                               APPDATA=str(profile), LOCALAPPDATA=str(profile / "local"),
                               CYBERSAND_SOURCE_REVISION=source["commit"], GODOT_SILENCE_ROOT_WARNING="1")
            environment.update(runner.native_qualification_environment(manifest["sha256"], source["commit"]))
            case = case_for(arm)
            arm_report = {"arm": arm, "case": runner.case_dict(case), "results": [],
                          "callback_clock_observations": [], "status": "running"}
            report["arms"].append(arm_report)
            write(receipt, report)
            record, import_failed = runner.run_case(str(engine), imported, directory, "preflight", env=environment)
            arm_report["results"].append(record)
            write(receipt, report)
            if import_failed:
                arm_report.update(status="failed", incomplete_reason="Original import failed")
            else:
                record, case_failed = runner.run_case(str(engine), case, directory, "case", env=environment,
                                                       observe_process_tree=True)
                arm_report["results"].append(record)
                lines = (directory / record["log"]).read_text(encoding="utf-8", errors="replace").splitlines()
                observations = [json.loads(line[len(CLOCK_PREFIX):]) for line in lines if line.startswith(CLOCK_PREFIX)]
                arm_report["callback_clock_observations"] = observations
                observation_valid = not observations if arm == "original" else bool(observations) and any(
                    row.get("frame_interval_wall_usec", {}).get("pre_draw_to_post_draw", {}).get("count", 0) > 0
                    for row in observations)
                arm_report["clock_observation_valid"] = observation_valid
                arm_report["status"] = "passed" if not case_failed and observation_valid else "failed"
                if not observation_valid:
                    arm_report["observation_error"] = "Unexpected original clocks or missing observed graphical draw spans"
            # A failed original case still reaches the observed arm. Source or
            # runtime mutation cannot become a supposedly matched comparison.
            after = source_guard.source_identity(directory / "source-completion-failure.json")
            after_runtime = custody.check(ROOT, "windows")
            arm_report["immutable_inputs"] = (after == source and after_runtime == runtime
                                               and runner.sha256(engine) == engine_identity["sha256"])
            write(receipt, report)
            if not arm_report["immutable_inputs"]:
                raise ValueError("Matched Water inputs changed during an arm")
        report["source_after"] = source_guard.source_identity(output / "source-readback-failure.json")
        report["runtime_after"] = custody.check(ROOT, "windows")
        report["immutable_inputs"] = (source == report["source_after"] and runtime == report["runtime_after"]
                                       and runner.sha256(engine) == engine_identity["sha256"])
        report["complete_two_arm_execution"] = len(report["arms"]) == 2 and all(
            len(arm["results"]) == 2 for arm in report["arms"])
        report["status"] = "passed" if report["complete_two_arm_execution"] and report["immutable_inputs"] and all(
            arm["status"] == "passed" for arm in report["arms"]) else "failed"
    except (OSError, ValueError, KeyError, TypeError, StopIteration, RuntimeError,
            subprocess.SubprocessError) as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    finally:
        write(receipt, report)
    print("RECOVERY_WATER_PAIR " + json.dumps({key: report.get(key) for key in
          ("source_before", "status", "complete_two_arm_execution", "immutable_inputs", "error")}, sort_keys=True))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
