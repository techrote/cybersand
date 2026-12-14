#!/usr/bin/env python3
"""Execute a matched, explicit Godot workload with different setup amortization.

This is a scoped infrastructure experiment. It cannot replace either complete
platform coverage reducer. Case commands, process/profile isolation, terminal
checks, independent readbacks and watchdogs come from the canonical runner.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import shutil
import subprocess
import sys
import time

import godot_coverage_contract as contracts
import run_foundation_regressions as sequence
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
from performance_history import strict_json

ROOT = runner.ROOT
CASES = ROOT / "tools/ci/godot_schedule_probe_cases.json"
REFERENCE = "521cf16d94e16e49811fd4707556b96fcc642c36"
SCHEMA = "cybersand-godot-scheduling-probe-v1"
PROBE_INPUTS = ("tools/ci/godot_schedule_probe.py", "tools/ci/godot_schedule_probe_cases.json",
                "tools/ci/godot_coverage_contract.py", "tools/ci/run_foundation_regressions.py")


def require(value, message):
    if not value:
        raise ValueError(message)


def tested_inputs():
    return {**windows.tested_inputs(ROOT), **{name: runner.sha256(ROOT / name) for name in PROBE_INPUTS}}


def select_cases(document, discovered):
    require(isinstance(document, dict) and isinstance(document.get("cases"), list),
            "Missing explicit probe workload")
    expected = [contracts.execution_contract(row) for row in document["cases"]]
    names = [row["name"] for row in expected]
    require(len(names) == 32 and len(set(names)) == len(names),
            "The matched workload must contain exactly 32 unique original cases")
    candidates = [case for case in discovered if case.name in names]
    require(Counter(case.name for case in candidates) == Counter(names),
            "Missing or duplicated original probe case")
    by_name = {case.name: case for case in candidates}
    selected = [by_name[name] for name in names]
    require([contracts.execution_contract(runner.case_dict(case)) for case in selected] == expected,
            "An original case command, deadline or display predicate changed")
    require(all(windows.runner.architecture_context.windows_applicable(case) for case in selected),
            "The matched workload must be applicable to both actual platforms")
    require(all(len(unit) == 1 for unit in runner.architecture_context.scheduling_units(selected)),
            "The explicit probe must not split a producer/reopen dependency unit")
    return selected


def layout(cases, capacity):
    require(type(capacity) is int and capacity in (16, 32), "Only matched 16/32 layouts are registered")
    previous = runner.scheduling.MAX_CASES_PER_SHARD
    try:
        # An explicit experimental configuration, not a change to the default
        # planner, case predicates, source bytes or reported production profile.
        runner.scheduling.MAX_CASES_PER_SHARD = capacity
        shards, _ = runner.build_shard_plan(cases, math.ceil(len(cases) / capacity))
    finally:
        runner.scheduling.MAX_CASES_PER_SHARD = previous
    runner.validate_shard_plan(cases, shards)
    require(all(0 < len(shard) <= capacity for shard in shards), "Invalid probe layout")
    return shards


def restore_clean_import_cache(root=ROOT):
    """Recreate only the three committed portable bootstrap records."""
    names = subprocess.check_output(["git", "ls-files", "-z", "--", "godot/.godot"],
                                    cwd=root, timeout=60).decode().split("\0")
    names = {name for name in names if name}
    expected = {"godot/.godot/.gdignore", "godot/.godot/extension_list.cfg",
                "godot/.godot/global_script_class_cache.cfg"}
    require(names == expected, "Portable bootstrap inventory changed; review clean-import setup")
    cache = root / "godot/.godot"
    require(not cache.is_symlink(), "Generated import cache must not be a symlink")
    data = {name: subprocess.check_output(["git", "show", "HEAD:" + name], cwd=root, timeout=60)
            for name in sorted(names)}
    if cache.exists():
        shutil.rmtree(cache)
    cache.mkdir(parents=True)
    for name, value in data.items():
        (root / name).write_bytes(value)


def verify_native_reuse(platform, reference):
    """Use existing publication guards and retain the actual historical producer."""
    import check_repository
    spec = importlib.util.spec_from_file_location("ci_probe_baseline_build_inputs", ROOT / "tools/development_baseline010/common.py")
    build_inputs = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(build_inputs)
    require(reference == REFERENCE, "Runtime reuse is bound to the admitted reference commit")
    require(build_inputs.git("rev-parse", reference + "^{commit}") == reference, "Reference is not a commit")
    current = build_inputs.source(ROOT)
    scopes = [*build_inputs.SOURCE_DIRS, *build_inputs.BUILD_FILES,
              *current["native_definition_inputs_sha256"]]
    require(not build_inputs.git("diff", "--name-only", reference, "HEAD", "--", *scopes),
            "Compiled/build/definition inputs differ from the admitted reference")
    proof = {}
    for kind, directory, filename in (
        ("native", "cybersand_native", "runtime-provenance.linux.json" if platform == "linux" else "runtime-provenance.json"),
        ("backend", "godot-rapier2d", "runtime-provenance." + platform + ".json"),
    ):
        path = ROOT / "godot/addons" / directory / filename
        raw = path.read_bytes()
        require(raw == subprocess.check_output(["git", "show", "HEAD:" + path.relative_to(ROOT).as_posix()],
                                               cwd=ROOT, timeout=60), "Published provenance has uncommitted changes")
        require(raw == subprocess.check_output(["git", "show", reference + ":" + path.relative_to(ROOT).as_posix()],
                                               cwd=ROOT, timeout=60), "Published producer provenance differs from the admitted reference")
        manifest = strict_json(raw)
        require(check_repository.is_production_provenance(manifest), "Expected admitted production provenance")
        errors = check_repository.verify_production_provenance(ROOT, manifest, platform, kind)
        require(not errors, "; ".join(errors))
        binary = ROOT / manifest["artifact"]
        require(binary.is_file() and not binary.is_symlink() and binary.stat().st_size == manifest["size"]
                and runner.sha256(binary) == manifest["sha256"], "A runtime is missing, stale or an LFS pointer")
        proof[kind] = {"artifact": manifest["artifact"], "sha256": manifest["sha256"], "size": manifest["size"],
                       "producer_source": manifest["build_commit"], "manifest_sha256": hashlib.sha256(raw).hexdigest(),
                       "original_artifact": manifest["build_custody"]["original_artifact"]}
    return {"reference_source": reference, "compiled_build_input_count": len(current["compiled_inputs_sha256"]),
            "definition_input_count": len(current["native_definition_inputs_sha256"]),
            "definition_sha256": current["native_definition_sha256"],
            "compiled_build_inputs_sha256": contracts.canonical_digest(current["compiled_inputs_sha256"]),
            "definition_inputs_sha256": contracts.canonical_digest(current["native_definition_inputs_sha256"]),
            "runtime_reuse": proof, "runtime_rebuilt": False,
            "historical_application_results_are_current_qualification": False,
            "mapped_module_observation": "Not independently renewed by this scheduling probe; original comprehensive predicates remain required"}


def execution_command(report, case):
    """Reconstruct the original command using the recorded producer paths."""
    platform = report.get("platform")
    require(platform in ("linux", "windows"), "Missing actual producer platform")
    project = report.get("project_path")
    path_type = PureWindowsPath if platform == "windows" else PurePosixPath
    require(isinstance(project, str) and "\0" not in project and path_type(project).is_absolute()
            and path_type(project).name == "godot", "Invalid producer project path")
    command = runner.case_command(report["engine_path"], case,
                                  platform="win32" if platform == "windows" else "linux")
    command[command.index("--path") + 1] = project
    return command


def validate_terminal(report, directory):
    require(report.get("schema") == SCHEMA and report.get("full_regression_qualification") is False,
            "Invalid scoped report")
    expected = report.get("case_contracts", [])
    require(len(expected) == 32 and len({row["name"] for row in expected}) == 32, "Missing probe case contracts")
    require(report.get("case_contracts_sha256") == contracts.canonical_digest(expected), "Case contracts changed")
    original_cases = select_cases(strict_json(CASES.read_bytes()), runner.discover_cases())
    require(expected == [contracts.execution_contract(runner.case_dict(case)) for case in original_cases],
            "Recorded workload differs from the original registered contracts")
    require(report.get("source_inputs_before_sha256") == report.get("source_inputs_after_sha256")
            and re.fullmatch(r"[0-9a-f]{64}", str(report.get("source_inputs_before_sha256", ""))),
            "Source/runtime inputs changed during execution")
    rows = []
    capacity = report.get("capacity")
    require(type(capacity) is int and capacity in (16, 32), "Invalid observed partition capacity")
    groups = report.get("groups", [])
    require(len(groups) == math.ceil(32 / capacity), "Missing or extra probe groups")
    expected_layout = layout(original_cases, capacity)
    for index, group in enumerate(groups):
        require(group.get("directory") == "group-" + str(index), "Incorrect probe group directory")
        require(not (directory / group["directory"]).is_symlink(), "A probe group directory is a symlink")
        require(group.get("completed") is True and not group.get("incomplete_cases"), "Incomplete probe group")
        results = group.get("results", [])
        require(sum(row.get("role") == "preflight" for row in results) == 1, "Missing unique clean import")
        require(results and results[0].get("role") == "preflight" and results[0].get("name") == "import",
                "Clean import must precede the cases")
        require(len(results) == len(expected_layout[index]) + 1
                and all(row.get("role") == "case" for row in results[1:]),
                "Unknown or additional processes changed the matched workload")
        cases = [row for row in results if row.get("role") == "case"]
        require(0 < len(cases) <= capacity and [row["name"] for row in cases] == group.get("assigned_cases"),
                "Actual group differs from its declared cases or capacity")
        require(group["assigned_cases"] == [case.name for case in expected_layout[index]],
                "Actual group order differs from the deterministic source plan")
        for row in results:
            require(row.get("status") == "passed" and type(row.get("returncode")) is int and row["returncode"] == 0
                    and row.get("natural_completion") is True and not row.get("skip_messages"),
                    "A probe process failed, skipped, timed out or did not finish naturally")
            require(row.get("diagnostic_error") is False, "Original diagnostic predicate did not pass")
            require(all(row.get(field) is None for field in ("timeout_kind", "launch_error",
                        "capture_error", "timeout_diagnostic_error")), "A process retained an execution error")
            name = row.get("log", "")
            require(isinstance(name, str) and Path(name).name == name and name not in ("", ".", ".."), "Unsafe log path")
            path = directory / group["directory"] / name
            require(path.is_file() and not path.is_symlink() and runner.sha256(path) == row.get("log_sha256"),
                    "A probe log is missing or corrupt")
            text = path.read_text(encoding="utf-8", errors="replace")
            require(not runner.case_diagnostic_error(row["name"], text, row["returncode"])
                    and not re.search(r"\bskipped\b|^\s*SKIP\b", text, flags=re.IGNORECASE | re.MULTILINE),
                    "Original raw log reports an error or skip")
        rows.extend(row for row in results if row.get("role") == "case")
        imported = runner.Case("import", ("--editor", "--quit"),
            runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        require(results[0].get("command") == execution_command(report, imported)
                and results[0].get("timeout_seconds") == imported.timeout,
                "Original import command or watchdog changed")
    require(Counter(row["name"] for row in rows) == Counter(row["name"] for row in expected),
            "Missing or duplicated actual probe executions")
    contracts_by_name = {row["name"]: row for row in expected}
    for row in rows:
        contract = contracts_by_name[row["name"]]
        require(row.get("timeout_seconds") == contract["timeout_seconds"]
                and row.get("requires_display") is contract["requires_display"], "Actual case execution contract changed")
        case = runner.Case(contract["name"], tuple(contract["flags"]), contract["timeout_seconds"], 1,
                           contract["requires_display"])
        require(row.get("command") == execution_command(report, case),
                "Actual case command differs from the original contract")
    return len(rows)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capacity", type=int, choices=(16, 32), required=True)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--reference", default=REFERENCE)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    require(not output.exists(), "Preserve previous probe evidence")
    output.mkdir(parents=True)
    platform = "windows" if sys.platform == "win32" else "linux" if sys.platform.startswith("linux") else "unsupported"
    require(platform != "unsupported", "Actual Linux or Windows execution is required")
    started = time.monotonic()
    report = {"schema": SCHEMA, "status": "failed", "full_regression_qualification": False,
              "scope": "Matched 32-case setup-amortization experiment; original complete platform reducers remain required",
              "platform": platform, "project_path": str(ROOT / "godot"),
              "capacity": args.capacity, "groups": [], "errors": [],
              "source": runner.execution_telemetry.source_identity(ROOT),
              "host": runner.execution_telemetry.host_identity(), "execution_policy": runner.execution_policy.identity(),
              "production_scheduling": runner.scheduling.profile_identity()}
    destination = output / "probe.json"
    runner.write_json(destination, report)
    try:
        require(report["source"]["tracked_delta_sha256"] is None, "Probe source must be committed and clean")
        if os.environ.get("GITHUB_ACTIONS") == "true":
            require(report["source"]["commit"] == os.environ.get("GITHUB_SHA"),
                    "Actual checkout differs from the hosted tested SHA")
        selected = select_cases(strict_json(CASES.read_bytes()), runner.discover_cases())
        report["case_contracts"] = [contracts.execution_contract(runner.case_dict(case)) for case in selected]
        report["case_contracts_sha256"] = contracts.canonical_digest(report["case_contracts"])
        report["native_reuse"] = verify_native_reuse(platform, args.reference)
        with windows.metadata_budget():
            if platform == "windows":
                godot, engine = windows.prepare_godot(args.godot_archive.resolve())
            else:
                require(args.godot is not None, "Linux requires an executable from the pinned archive")
                godot = args.godot.resolve()
                engine = sequence.prepare_linux_godot(godot, args.godot_archive.resolve())
            report["engine"] = engine
            report["engine_path"] = str(godot)
            before = tested_inputs()
        report["source_inputs_before_sha256"] = contracts.canonical_digest(before)
        os.environ["CYBERSAND_SOURCE_REVISION"] = report["source"]["commit"]
        os.environ.update(runner.native_qualification_environment(
            report["native_reuse"]["runtime_reuse"]["native"]["sha256"], report["source"]["commit"]))
        # The 190-minute job reserves 20 minutes for setup, ten for artifacts
        # and ten for action/post overhead.
        # The shared clock starts before source/engine preparation. Reserve the
        # final metadata allowance inside the same 150-minute step, so setup
        # cannot silently extend the parent beyond its child-admission budget.
        # Each child retains its original predicate and cleanup allowance.
        budget = runner.scheduling.ExecutionBudget(8700, started=started)
        for index, shard in enumerate(layout(selected, args.capacity)):
            restore_clean_import_cache()
            folder = output / ("group-" + str(index))
            folder.mkdir()
            group = {"directory": folder.name, "completed": False, "assigned_cases": [case.name for case in shard],
                     "results": [], "log_sha256": {}, "identity": report["source"]}
            report["groups"].append(group)
            runner.write_json(destination, report)
            # Reuse the existing original sequence executor, including its full
            # next-child admission, independent readbacks and import-failure rule.
            sequence.execute_cases(str(godot), shard, folder, group, budget)
            runner.write_json(destination, report)
        with windows.metadata_budget():
            after = tested_inputs()
        report["source_inputs_after_sha256"] = contracts.canonical_digest(after)
        report["source_drift"] = sorted(path for path in before.keys() | after.keys() if before.get(path) != after.get(path))
        report["case_count"] = validate_terminal(report, output)
        report["case_and_import_launches"] = sum(len(group["results"]) for group in report["groups"])
        report["engine_version_launches"] = 1
        report["engine_launches"] = report["case_and_import_launches"] + report["engine_version_launches"]
        report["status"] = "passed"
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["elapsed_seconds"] = round(time.monotonic() - started, 3)
    runner.write_json(destination, report)
    print(json.dumps({key: report.get(key) for key in ("status", "platform", "capacity", "case_count", "engine_launches", "elapsed_seconds", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
