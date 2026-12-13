#!/usr/bin/env python3
"""Qualify only the recovered recorder consumer against current source/runtimes.

Retain the original recorder and transaction fixtures, their registered budgets,
and #783's real Linux short-write / Windows sharing-lock subprocess population.
This does not admit other #783 consumers or claim storage power-loss durability.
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
import run_godot_regressions as runner

CASES = {
    "test_gameplay_recorder": ("GAMEPLAY_RECORDER_RESULT ", 189, 0),
    # The unchanged fixture includes nine additional real symlink assertions
    # on Linux. Windows retains its existing 153-assertion population.
    "test_workbench_file_transaction": ("FILE_TRANSACTION_RESULT ", 153 if os.name == "nt" else 162, []),
}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    engine = parser.add_mutually_exclusive_group(required=True)
    engine.add_argument("--godot", type=Path)
    engine.add_argument("--godot-archive", type=Path)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    result = {"scope": "Recorder storage consumer, existing regression and real OS faults",
              "status": "failed", "results": [], "disposition": "Draft/HOLD",
              "other_783_consumers_qualified": False, "physical_owner_acceptance": False,
              "power_loss_durability": False}
    try:
        source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        if source != args.expected_source:
            raise ValueError("Checkout differs from requested source")
        result["source"] = source
        result["tree"] = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip()
        result["custody"] = qualify.source_custody(require_clean=True)
        platform = "windows" if os.name == "nt" else "linux"
        # The current production verifier owns the complete expanded native
        # source inventory, including terramechanics and M5 compile inputs.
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
        imported = qualify.execute("import", [str(binary), "--headless", "--path", "godot", "--editor", "--quit"],
                                   output, 1200)
        result["results"].append(imported)
        if imported["status"] != "pass":
            raise ValueError("Original exact-source import failed")
        registered = {case.name: case for case in runner.discover_cases()}
        for name, (marker, checks, failures) in CASES.items():
            case = registered[name]
            row = qualify.execute(name, [str(binary), "--headless", "--path", "godot", *case.flags],
                                  output, case.timeout, marker)
            result["results"].append(row)
            if row["status"] != "pass":
                raise ValueError("Complete registered component failed: " + name)
            text = (output / (name + ".log")).read_text(encoding="utf-8")
            reports = [json.loads(line.removeprefix(marker)) for line in text.splitlines() if line.startswith(marker)]
            if (len(reports) != 1 or reports[0].get("checks") != checks
                    or reports[0].get("failures") != failures):
                raise ValueError("Original plus recovered fixture population was incomplete: " + name)
            result[name] = reports[0]
        fault_dir = output / "os-faults"
        row = qualify.execute("os-faults", [sys.executable,
            "tools/ci/run_recorder_storage_qualification.py", "--godot", str(binary),
            "--project", "godot", "--evidence", str(fault_dir)], output, 120)
        result["results"].append(row)
        if row["status"] != "pass":
            raise ValueError("Original real OS storage population failed")
        faults = json.loads((fault_dir / "report.json").read_text(encoding="utf-8"))
        expected_faults = ["none", "locked-manifest" if os.name == "nt" else "short-write"]
        if (faults.get("source_head") != source or faults.get("passed") is not True
                or faults.get("completed") is not True
                or [case["fault"] for case in faults["cases"]] != expected_faults
                or not all(case["passed"] and case["natural_completion"] for case in faults["cases"])):
            raise ValueError("OS fault population or source binding was incomplete")
        result["os_faults"] = faults
        result["status"] = "passed"
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        result["error"] = str(error)
        print(result["error"], file=sys.stderr)
    finally:
        (output / "qualification.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return 0 if result["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
