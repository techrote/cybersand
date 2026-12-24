#!/usr/bin/env python3
"""Run one registered Godot case with the suite's own process, watchdog, log and verdict rules.

A split case may be named by its whole fixture, which then runs undivided.
"""

import argparse
import os
from pathlib import Path
import subprocess

import execution_policy
import run_godot_regressions as runner


def select(name: str) -> runner.Case:
    for case in runner.discover_cases():
        if case.name == name:
            return case
        if runner.whole_name(case.name) == name:
            flags = tuple(flag for flag in case.flags if not flag.startswith("--case-part="))
            return runner.replace(case, name=name, flags=flags[:-1] if flags[-1] == "--" else flags)
    raise SystemExit("Unknown registered Godot case: " + name)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--case", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    case = select(args.case)
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=runner.ROOT, text=True).strip()
    runtime, _rapier = runner.runtime_paths()
    os.environ["CYBERSAND_SOURCE_REVISION"] = source
    os.environ.update(runner.native_qualification_environment(runner.sha256(runtime), source))
    args.output.mkdir(parents=True)
    report = {"source_sha": source, "runtime_sha256": runner.sha256(runtime), "results": []}
    importing = runner.Case("import", ("--editor", "--quit"), execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
    for selected, role in ((importing, "preflight"), (case, "case")):
        record, failed = runner.run_case(args.godot, selected, args.output, role)
        report["results"].append(record)
        runner.write_json(args.output / "result.json", report)
        if failed:
            runner.publish_failure_summary(report, args.output)
            return 1
    print(f"{case.name}: passed in {record['seconds']} s")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
