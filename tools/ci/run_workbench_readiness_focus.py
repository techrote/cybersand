"""Fixed focused reproduction of the two historical readiness failures.

Reuse original session runner, ergonomic process flags, assertions, and readers.
This is a scoped experiment, not a substitute for full application qualification.
"""
import argparse
import json
import os
import re
from pathlib import Path
import subprocess
import sys

import run_workbench_sessions as sessions
import verify_workbench_sessions as verifier
import workbench_session_budget as parent
from execution_policy import case_seconds

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/wb_ergonomics"))
import common as c
import qualification_maintenance as ergonomics

def write(path, record):
    path.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--engine", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--parent-budget", type=Path, required=True)
    a = p.parse_args()
    a.engine = a.engine.resolve()
    a.output = a.output.resolve()
    a.parent_budget = a.parent_budget.resolve()
    a.output.mkdir(parents=True, exist_ok=False)
    identity = c.identity(ROOT)
    if identity["source_commit"] != os.environ.get("GITHUB_SHA"):
        raise ValueError("Wrong hosted source")
    budget, binding = parent.load_budget(a.parent_budget)
    tracing = os.environ.get("CYBERSAND_WORKBENCH_READINESS_TRACE") == "1"
    plan = []
    for repeat in range(1, 4):
        kinds = ["session", "paint"]
        if (repeat + int(tracing)) % 2 == 0:
            kinds.reverse()
        plan.extend({"repeat": repeat, "fixture": kind, "status": "not_executed"} for kind in kinds)
    successor = os.environ.get("GITHUB_REF_NAME") == "integration/workbench-application-reliability-004"
    if successor or os.environ.get("GITHUB_REF_NAME") == "research/windows-application-reliability-003":
        plan.append({"repeat": 1, "fixture": "lifecycle", "status": "not_executed"})
    report = {**identity, "trace_enabled": tracing, "startup_trace_enabled": successor, "runtime": c.runtime(ROOT),
              "parent": binding, "plan": plan,
              "scope": "focused; separate hosted runner allocations, not full qualification"}
    dest = a.output / "focus.json"
    write(dest, report)
    paint_engine = a.engine.with_name(a.engine.name.replace("_console.exe", ".exe"))
    if not paint_engine.is_file():
        raise ValueError("Original direct ergonomics engine absent")
    stopped = False
    for row in plan:
        if stopped:
            break
        kind = row["fixture"]
        directory = a.output / ("%s-%02d" % (kind, row["repeat"]))
        directory.mkdir()
        try:
            if kind == "session":
                command = [sys.executable, str(ROOT / "tools/ci/run_workbench_sessions.py"),
                           "--godot", str(a.engine), "--output", str(directory / "original"),
                           "--case", "test_workbench_engine_lab_session_native", "--graphical",
                           "--repeat", "1", "--parent-budget", str(a.parent_budget)]
                row["command"] = command
                with (directory / "runner.log").open("wb") as log:
                    process = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
                row["returncode"] = process.returncode
                folder = directory / "original"
                document = json.loads((folder / "session-results.json").read_text(encoding="utf-8"))
                row["original_status"] = document.get("status")
                row["completed"] = document.get("completed")
                verifier.verify_budget(folder, document)
                row["parent_verified"] = True
                row["status"] = "passed" if process.returncode == 0 and document.get("completed") else "failed"
                # Never overlap a successor with an uncertain or timed-out child.
                stopped = not bool(document.get("completed")) or any(
                    item.get("process", {}).get("timed_out") for item in document.get("results", []))
            elif kind == "lifecycle":
                profile = directory / "profile"
                profile.mkdir()
                env = c.environment(ROOT, profile, source_identity=identity)
                env["CYBERSAND_WORKBENCH_STARTUP_TRACE"] = "1" if successor else "0"
                # The original six cases and their imports run first. This
                # additional case has the canonical graphical case allowance.
                timeout = int(case_seconds("test_microscenario_workbench_lifecycle", True))
                receipt = budget.admission(timeout, readback=True)
                receipt["stage"] = "lifecycle"
                row["lifecycle_admission"] = receipt
                write(dest, report)
                if not receipt.get("admitted"):
                    raise ValueError("Lifecycle watchdog cannot be admitted")
                logfile = directory / "lifecycle.log"
                result = c.execute(c.engine_flags(a.engine, ROOT) + [
                    "--script", "res://tests/test_microscenario_workbench_lifecycle.gd"],
                    logfile, env, timeout=timeout, cwd=ROOT)
                row["lifecycle"] = result
                row["lifecycle_interval"] = sessions.complete_parent_stage(budget, receipt)
                write(dest, report)
                if result.get("timed_out"):
                    stopped = True
                    raise ValueError("Lifecycle fixture timed out")
                if result.get("exit_code") != 0:
                    raise ValueError("Lifecycle fixture process failed")
                footer = re.findall(r"MICROSCENARIO_WORKBENCH_LIFECYCLE: (\d+) assertions; (\d+) failures",
                                    logfile.read_text(encoding="utf-8", errors="replace"))
                if len(footer) != 1 or int(footer[0][0]) != (26 if successor else 19) or int(footer[0][1]) != 0:
                    raise ValueError("Lifecycle fixture missing complete assertion witness")
                row["assertions"] = {"count": int(footer[0][0]), "failures": int(footer[0][1])}
                row["status"] = "passed"
            else:
                profile = directory / "profile"
                profile.mkdir()
                env = c.environment(ROOT, profile, source_identity=identity)
                env["CYBERSAND_WORKBENCH_READINESS_TRACE"] = "1" if tracing else "0"
                env["CYBERSAND_WORKBENCH_STARTUP_TRACE"] = "1" if successor else "0"
                for stage, timeout, argv in (
                    ("import", 300, c.engine_flags(paint_engine, ROOT, graphical=False) + ["--editor", "--quit"]),
                    ("paint", 900, c.engine_flags(paint_engine, ROOT) + [
                        "--script", "res://tests/test_workbench_deferred_paint.gd", "--",
                        "--wb-evidence=" + str(directory)])):
                    receipt = budget.admission(timeout, readback=True)
                    receipt["stage"] = stage
                    row[stage + "_admission"] = receipt
                    write(dest, report)
                    if not receipt.get("admitted"):
                        raise ValueError("Original watchdog cannot be admitted")
                    logfile = directory / ("process.log" if stage == "paint" else "import.log")
                    result = c.execute(argv, logfile, env, timeout=timeout, cwd=ROOT)
                    row[stage] = result
                    row[stage + "_interval"] = sessions.complete_parent_stage(budget, receipt)
                    write(dest, report)
                    if result.get("timed_out"):
                        stopped = True
                        raise ValueError("Timed out; preserve retirement uncertainty")
                    if result.get("exit_code") != 0:
                        raise ValueError("Original process failed")
                case = next(case for case in ergonomics.CASES if case[0] == "deferred-paint")
                row["assertions"] = ergonomics.summary(directory, case, ROOT)
                row["status"] = "passed"
        except Exception as exc:
            row["status"] = "failed"
            row["error"] = repr(exc)
            # If the original process result is absent, do not assume cleanup.
            if kind == "session" and not row.get("completed"):
                stopped = True
            if kind == "paint" and "paint" not in row:
                stopped = True
        write(dest, report)
    return 0 if all(row["status"] == "passed" for row in plan) else 1

if __name__ == "__main__":
    raise SystemExit(main())
