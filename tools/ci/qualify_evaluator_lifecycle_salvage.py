#!/usr/bin/env python3
"""Run one original #939 evaluator fixture with its full registered allowance.

Hosted cases run independently on both platforms. The displayed cases exercise
the real ordinary launcher and native workers; they are not physical input or
owner hardware acceptance. The early-close case deliberately remains headless.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import qualify
import check_art_runtime
from ci_json import loads_json
import run_godot_regressions as runner

CASES = {
    "test_art_owner_evaluator_early_close": "ART_OWNER_EVALUATOR_EARLY_CLOSE",
    "test_art_owner_evaluator_sessions": "ART_OWNER_EVALUATOR_SESSIONS",
    "test_art_owner_evaluator_transition_close": "ART_OWNER_EVALUATOR_TRANSITION_CLOSE",
}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    engine = parser.add_mutually_exclusive_group(required=True)
    engine.add_argument("--godot", type=Path)
    engine.add_argument("--godot-archive", type=Path)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--case", choices=CASES, required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    result = {"scope": "Original evaluator lifecycle fixture against current source and retained runtimes",
              "status": "failed", "case": args.case, "results": [], "disposition": "Draft/HOLD",
              "physical_input_qualified": False, "owner_hardware_acceptance": False}
    prior_source = os.environ.get("CYBERSAND_SOURCE_REVISION")
    try:
        source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        if source != args.expected_source:
            raise ValueError("Checkout differs from requested source")
        result["source"] = source
        result["tree"] = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip()
        result["custody"] = qualify.source_custody(require_clean=True)
        platform = "windows" if os.name == "nt" else "linux"
        # Current admission owns the complete 228-input native inventory and
        # retained build/source evidence, including terramechanics and M5.
        result["runtime"] = check_art_runtime.check(ROOT, platform)
        result["native_source_count"] = result["runtime"]["materialized_pair"]["native_source_inputs"]
        if args.godot_archive:
            binary, identity = qualify.prepare_engine(args.godot_archive.resolve())
        else:
            binary = args.godot.resolve()
            with qualify.isolated_engine_profile() as env:
                version = subprocess.check_output([str(binary), "--version"], cwd=ROOT,
                                                  env=env, text=True, timeout=30).strip()
            lock = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text())
            if version != lock["godot_version"]:
                raise ValueError("Godot version differs from pinned runtime")
            identity = {"version": version, "binary_sha256": qualify.workloads.sha(binary)}
        result["engine"] = identity
        os.environ["CYBERSAND_SOURCE_REVISION"] = source
        imported = qualify.execute("import", [str(binary), "--headless", "--path", "godot", "--editor", "--quit"],
                                   output, 1200)
        result["results"].append(imported)
        if imported["status"] != "pass":
            raise ValueError("Exact-source import failed")
        matched = [case for case in runner.discover_cases() if case.name == args.case]
        if len(matched) != 1:
            raise ValueError("Original fixture missing or duplicated in current registry")
        case = matched[0]
        graphical = args.case != "test_art_owner_evaluator_early_close"
        if case.requires_display != graphical or not runner.architecture_context.windows_applicable(case):
            raise ValueError("Original display/platform applicability differs")
        result["requires_display"] = graphical
        row = qualify.execute(case.name, runner.case_command(str(binary), case), output, case.timeout)
        result["results"].append(row)
        text = (output / (case.name + ".log")).read_text(encoding="utf-8")
        if row["status"] != "pass" or not row["joined"] or runner.case_diagnostic_error(case.name, text, row["returncode"]):
            raise ValueError("Original fixture did not naturally complete its full lifecycle contract")
        marker = CASES[case.name]
        result["completion_footer"] = next(line for line in text.splitlines() if line.startswith(marker + ":"))
        if graphical:
            result["fixture"] = loads_json(next(line[len(marker) + 8:] for line in text.splitlines()
                                                if line.startswith(marker + "_RESULT ")))
            observers = [loads_json(line[len("ART_OWNER_EVALUATOR "):]) for line in text.splitlines()
                         if line.startswith("ART_OWNER_EVALUATOR ")]
            if len(observers) != 1:
                raise ValueError("Expected one actual observer admission record")
            observer = observers[0]
            expected_display = "Windows" if os.name == "nt" else "X11"
            # Engine.get_version_info().string is the human-facing form; the
            # CLI's full revision was independently checked during admission.
            if (observer.get("source") != source or observer.get("godot") != "4.7-stable (official)"
                    or observer.get("display") != expected_display or observer.get("automatic_requests") is not False):
                raise ValueError("Actual observer source, engine, graphical display or request policy differs")
            result["observer"] = observer
        result["status"] = "passed"
    except (OSError, ValueError, KeyError, RuntimeError, StopIteration, subprocess.SubprocessError) as error:
        result["error"] = str(error)
        print(result["error"], file=sys.stderr)
    finally:
        if prior_source is None:
            os.environ.pop("CYBERSAND_SOURCE_REVISION", None)
        else:
            os.environ["CYBERSAND_SOURCE_REVISION"] = prior_source
        (output / "qualification.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return 0 if result["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
