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

SUCCESSOR_BRANCHES = {
    "integration/workbench-application-reliability-004",
    "codex/parallel-portfolio-convergence-001",
}


def build_plan(branch, tracing):
    # The cumulative candidate keeps all six original runs. Lifecycle is an
    # additional witness, never a replacement for either repeated fixture.
    historical = {"research/workbench-request-readiness-baseline-001",
                  "research/workbench-request-readiness-causal-closure-001",
                  "research/windows-application-reliability-003"}
    if branch not in SUCCESSOR_BRANCHES | historical:
        raise ValueError("Unregistered readiness source branch; refusing to omit lifecycle silently")
    plan = []
    for repeat in range(1, 4):
        kinds = ["session", "paint"]
        if (repeat + int(tracing)) % 2 == 0:
            kinds.reverse()
        plan.extend({"repeat": repeat, "fixture": kind, "status": "not_executed"} for kind in kinds)
    successor = branch in SUCCESSOR_BRANCHES
    if successor or branch == "research/windows-application-reliability-003":
        plan.append({"repeat": 1, "fixture": "lifecycle", "status": "not_executed"})
    return plan, successor


def lifecycle_completion(text, result, expected):
    if result.get("timed_out") or type(result.get("exit_code")) is not int or result["exit_code"] != 0:
        raise ValueError("Lifecycle fixture did not exit naturally and successfully")
    if sessions.regressions.case_diagnostic_error("test_microscenario_workbench_lifecycle", text, 0):
        raise ValueError("Lifecycle fixture reported an engine error")
    footer = re.findall(r"MICROSCENARIO_WORKBENCH_LIFECYCLE: (\d+) assertions; (\d+) failures", text)
    if len(footer) != 1 or int(footer[0][0]) != expected or int(footer[0][1]) != 0:
        raise ValueError("Lifecycle fixture missing complete assertion witness")
    return {"count": int(footer[0][0]), "failures": int(footer[0][1])}


def candidate_native(manifest, custody_path, source):
    if manifest is None and custody_path is None:
        return None
    if manifest is None or custody_path is None:
        raise ValueError("A native candidate requires its complete input custody record")
    sys.path.insert(0, str(ROOT / "tools/cumulative_runtime_preflight"))
    import custody
    target = "windows" if sys.platform == "win32" else "linux"
    verified = custody.verify(ROOT, custody_path, manifest, target)
    if verified["build_source"] != source:
        raise ValueError("Readiness candidate must be freshly built from the tested source")
    native, rapier = sessions.regressions.runtime_paths()
    native_record = sessions.verify_runtime(ROOT, native, manifest, native=True)
    rapier_record = sessions.verify_runtime(ROOT, rapier, ROOT /
        f"godot/addons/godot-rapier2d/runtime-provenance.{target}.json", native=False)
    # The selected Rapier remains the independently retained production binary.
    custody.admission.committed_runtime(ROOT, ROOT / "godot", source,
        rapier.relative_to(ROOT / "godot").as_posix())
    return {"native": native_record, "rapier": rapier_record, "complete_native_inputs": verified,
            "accepted_runtime_publication": False}


def runtime_inputs(engine, manifest=None, custody_path=None, platform=sys.platform):
    # source_inputs deliberately excludes materialized bin directories. Bind the
    # console wrapper, actual engine, both libraries and external build evidence
    # around the entire seven-run cohort, including its final paint/lifecycle.
    paths = {Path(path) for path in sessions.engine_files(engine, platform)}
    paths.update(sessions.regressions.runtime_paths())
    paths.update(path for path in (manifest, custody_path) if path is not None)
    return {str(path.resolve()): c.digest(path) for path in sorted(paths)}

def write(path, record):
    path.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--engine", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--parent-budget", type=Path, help="Required current-attempt observation on hosted CI")
    p.add_argument("--expected-source", default=os.environ.get("GITHUB_SHA"))
    p.add_argument("--native-build", type=Path, help="Optional exact-source production native candidate manifest")
    p.add_argument("--native-custody", type=Path, help="Sealed complete input custody for --native-build")
    a = p.parse_args()
    a.engine = a.engine.resolve()
    a.output = a.output.resolve()
    a.parent_budget = a.parent_budget.resolve() if a.parent_budget else None
    a.output.mkdir(parents=True, exist_ok=False)
    identity = c.identity(ROOT)
    if identity["source_commit"] != a.expected_source:
        raise ValueError("Wrong requested source")
    if os.environ.get("GITHUB_ACTIONS") == "true" and a.expected_source != os.environ.get("GITHUB_SHA"):
        raise ValueError("Requested source differs from the hosted job")
    budget, binding = parent.load_budget(a.parent_budget)
    tracing = os.environ.get("CYBERSAND_WORKBENCH_READINESS_TRACE") == "1"
    branch = os.environ.get("GITHUB_REF_NAME") or c.git(ROOT, "branch", "--show-current").decode().strip()
    plan, successor = build_plan(branch, tracing)
    runtime = candidate_native(a.native_build, a.native_custody, a.expected_source) or c.runtime(ROOT)
    inputs = sessions.source_inputs()
    runtime_before = runtime_inputs(a.engine, a.native_build, a.native_custody)
    report = {**identity, "trace_enabled": tracing, "startup_trace_enabled": successor, "runtime": runtime,
              "parent": binding, "plan": plan,
              "source_inputs_before": inputs, "complete": False, "disposition": "Draft/HOLD",
              "runtime_inputs_before": runtime_before,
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
                           "--repeat", "1"]
                if a.parent_budget:
                    command += ["--parent-budget", str(a.parent_budget)]
                if a.native_build:
                    command += ["--native-provenance", str(a.native_build.resolve())]
                row["command"] = command
                with (directory / "runner.log").open("wb") as log:
                    process = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
                row["returncode"] = process.returncode
                folder = directory / "original"
                document = json.loads((folder / "session-results.json").read_text(encoding="utf-8"))
                row["original_status"] = document.get("status")
                row["completed"] = document.get("completed")
                verifier.verify_campaign(folder, source_commit=identity["source_commit"],
                    source_tree=identity["source_tree"], platform=sys.platform, graphical=True,
                    expected_cases=("test_workbench_engine_lab_session_native",))
                row["verified_case_scope"] = ["test_workbench_engine_lab_session_native"]
                row["parent_verified"] = True
                row["status"] = "passed" if (process.returncode == 0 and document.get("completed")
                    and document.get("status") == "passed") else "failed"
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
                row["assertions"] = lifecycle_completion(
                    logfile.read_text(encoding="utf-8", errors="replace"), result, 26 if successor else 19)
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
    report["inputs_unchanged"] = False
    report["runtime_unchanged"] = False
    try:
        report["source_inputs_after"] = sessions.source_inputs()
        report["inputs_unchanged"] = report["source_inputs_after"] == inputs
    except (OSError, ValueError) as error:
        report["source_custody_error"] = str(error)
    try:
        report["runtime_inputs_after"] = runtime_inputs(a.engine, a.native_build, a.native_custody)
        report["runtime_unchanged"] = report["runtime_inputs_after"] == runtime_before
    except (OSError, ValueError) as error:
        report["runtime_custody_error"] = str(error)
    report["complete"] = all(row["status"] != "not_executed" for row in plan)
    report["status"] = "passed" if (report["inputs_unchanged"] and report["runtime_unchanged"] and report["complete"]
        and all(row["status"] == "passed" for row in plan)) else "failed"
    write(dest, report)
    return 0 if report["status"] == "passed" else 1

if __name__ == "__main__":
    raise SystemExit(main())
