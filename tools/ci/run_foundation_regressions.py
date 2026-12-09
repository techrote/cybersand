#!/usr/bin/env python3
"""Focused replay of the unchanged original cumulative Water and mature cases.

This is explicitly not full-suite qualification. Original discovery, graphical
commands, environment, strict log rules, process ownership and case watchdogs
remain in run_godot_regressions; this entry point only chooses the two cases.
"""

import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time
import zipfile

import run_godot_regressions as runner
import run_windows_godot_regressions as windows

ROOT = runner.ROOT
SELF = "tools/ci/run_foundation_regressions.py"
ORIGINAL_CASES = {
    "water": "test_workbench_water_composition_native",
    "megaflora": "test_megaflora_performance_app",
}


def select_cases(cases: list[runner.Case], selection: str) -> list[runner.Case]:
    if selection not in {*ORIGINAL_CASES, "both"}:
        raise ValueError("Unknown focused foundation selection")
    names = list(ORIGINAL_CASES.values()) if selection == "both" else [ORIGINAL_CASES[selection]]
    selected = [case for name in names for case in cases if case.name == name]
    if Counter(case.name for case in selected) != Counter(names):
        raise ValueError("Original foundation case is missing or duplicated")
    for case in selected:
        if (case.timeout != 1200.0 or not case.requires_display
                or case.flags != ("--script", "res://tests/" + case.name + ".gd")
                or not runner.architecture_context.windows_applicable(case)):
            raise ValueError("Original foundation graphical case contract changed: " + case.name)
    return selected


def prepare_linux_godot(binary: Path, archive: Path) -> dict:
    lock = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text(encoding="utf-8"))
    if archive.stat().st_size != lock["editor"]["size"] or runner.sha256(archive) != lock["editor"]["sha256"]:
        raise ValueError("Official Linux Godot archive differs from the pinned lock")
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None:
            raise ValueError("Official Linux Godot ZIP integrity failure")
        members = [entry for entry in bundle.infolist() if entry.filename == binary.name]
        if len(members) != 1:
            raise ValueError("Official Linux archive does not identify the selected executable")
        digest = hashlib.sha256()
        with bundle.open(members[0]) as handle:
            for block in iter(lambda: handle.read(1024 * 1024), b""):
                digest.update(block)
        if binary.stat().st_size != members[0].file_size or runner.sha256(binary) != digest.hexdigest():
            raise ValueError("Extracted Linux Godot differs from the pinned archive bytes")
    version = subprocess.check_output([str(binary), "--version"], text=True, timeout=windows.metadata_remaining()).strip()
    if version != lock["godot_version"]:
        raise ValueError("Pinned Linux Godot version mismatch")
    return {"version": version, "archive_sha256": lock["editor"]["sha256"],
            "archive_size": archive.stat().st_size, "runtime_sha256": digest.hexdigest()}


def tested_inputs() -> dict[str, str]:
    result = windows.tested_inputs(ROOT)
    result[SELF] = runner.sha256(ROOT / SELF)
    return result


def execute_cases(godot: str, cases: list[runner.Case], output: Path, report: dict,
                  budget: runner.scheduling.ExecutionBudget) -> None:
    report_path = output / "foundation-execution.json"
    contexts = runner.architecture_context.prepare_contexts(cases, output)
    import_case = runner.Case("import", ("--editor", "--quit"),
        runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
    for index, case in enumerate([import_case, *cases]):
        remaining = cases[max(0, index - 1):]
        if not runner.admit_case(budget, case, report, remaining, report_path, readback=index > 0):
            return
        record, failed = runner.run_case(godot, case, output, "preflight" if index == 0 else "case",
            **runner.context_case_kwargs(case, contexts, report["results"]))
        report["results"].append(record)
        report["log_sha256"][record["log"]] = runner.sha256(output / record["log"])
        report["executed_case_count"] = sum(row["role"] == "case" for row in report["results"])
        runner.write_json(report_path, report)
        if failed and index == 0:
            runner.mark_incomplete(report, cases, reason="import_failed")
            return
        # A failed original never prevents the other selected original from
        # running with its complete unchanged watchdog.
    actual = Counter(row["name"] for row in report["results"] if row["role"] == "case")
    if actual != Counter(case.name for case in cases):
        raise RuntimeError("Original foundation cases were not executed exactly once")
    if budget.remaining() < budget.terminal_reserve:
        runner.mark_incomplete(report, [], reason="aggregate_terminal_reserve_exhausted")
        return
    report["completed"] = True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("windows", "linux"), required=True)
    parser.add_argument("--case", choices=(*ORIGINAL_CASES, "both"), default="both", dest="selection")
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--godot", type=Path, help="Linux executable extracted from --godot-archive")
    parser.add_argument("--native-candidate", type=Path, help="Separate same-run Windows build artifact")
    parser.add_argument("--runtime-artifact", type=Path, help="Separate same-run Linux build artifact")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--execution-seconds", type=float)
    args = parser.parse_args()
    if args.platform == "windows" and (args.native_candidate is None or args.runtime_artifact or args.godot):
        parser.error("Windows requires --native-candidate and uses the pinned archive executable")
    if args.platform == "linux" and (args.runtime_artifact is None or args.godot is None or args.native_candidate):
        parser.error("Linux requires --runtime-artifact and --godot")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    report = {"schema": "cybersand.foundation-original-focused.v1", "status": "running",
        "completed": False, "scope": "Focused unchanged original Water/mature cases; not full cumulative coverage",
        "full_regression_qualification": False, "physical_owner_acceptance": False,
        "selection": args.selection, "platform": platform.platform(), "python_version": platform.python_version(),
        "results": [], "log_sha256": {}, "errors": [], "executed_case_count": 0,
        "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    path = output / "foundation-execution.json"
    runner.write_json(path, report)
    try:
        if (args.platform == "windows" and sys.platform != "win32") or (args.platform == "linux" and not sys.platform.startswith("linux")):
            raise RuntimeError("Focused qualification requires the actual selected operating system")
        budget = runner.scheduling.ExecutionBudget(args.execution_seconds, started=started)
        discovered = runner.discover_cases()
        cases = select_cases(discovered, args.selection)
        report.update(original_discovered_case_count=len(discovered), assigned_cases=[case.name for case in cases],
            case_plan=[runner.case_dict(case) for case in cases], execution_budget=budget.metadata(),
            execution_policy=runner.execution_policy.identity())
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            if source != args.expected_source:
                raise RuntimeError("Checkout differs from the requested exact source")
            report.update(source_commit=source, source_tree=windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip())
            if args.platform == "windows":
                identity = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate)
                native_hash = identity["cybersand_runtime"]["sha256"]
                runtime_paths = [windows.NATIVE, windows.RAPIER]
                godot, engine = windows.prepare_godot(args.godot_archive.resolve())
            else:
                native, rapier = runner.runtime_paths()
                identity = runner.verify_source_built_runtime(args.runtime_artifact, source, native, rapier)
                native_hash = identity["native_sha256"]
                runtime_paths = [str(item.relative_to(ROOT)) for item in (native, rapier)]
                godot = args.godot.resolve()
                engine = prepare_linux_godot(godot, args.godot_archive.resolve())
            report.update(runtime_identity=identity, godot_identity=engine)
            windows.git(ROOT, "diff", "--exit-code", "HEAD", "--", *windows.INPUT_SCOPES, SELF,
                        ":!godot/.godot", *[":!" + item for item in runtime_paths])
            report["tested_inputs"] = tested_inputs()
        os.environ["CYBERSAND_SOURCE_REVISION"] = source
        os.environ.update(runner.native_qualification_environment(native_hash, source))
        execute_cases(str(godot), cases, output, report, budget)
        with windows.metadata_budget():
            after = tested_inputs()
            report["source_drift"] = sorted(relative for relative in report["tested_inputs"].keys() | after.keys()
                if report["tested_inputs"].get(relative) != after.get(relative))
            if report["source_drift"]:
                raise RuntimeError("Tested source or runtime changed during focused qualification")
        report["status"] = "passed" if report["completed"] and all(row["status"] == "passed" for row in report["results"]) else "failed"
    except (OSError, RuntimeError, ValueError, KeyError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        report["status"] = "failed"
        report["errors"].append(str(error))
    observed = {row["name"] for row in report["results"] if row.get("role") == "case"}
    report["incomplete_cases"] = [name for name in report.get("assigned_cases", []) if name not in observed]
    report["seconds"] = round(time.monotonic() - started, 3)
    runner.write_json(path, report)
    print("Focused foundation:", report["status"], "executed", report["executed_case_count"], "/", len(report.get("assigned_cases", [])))
    for error in report["errors"]:
        print("ERROR:", error)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
