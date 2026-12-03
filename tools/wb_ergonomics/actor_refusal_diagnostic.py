#!/usr/bin/env python3
"""One original graphical actor case with raw replay; never full B admission."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

SCHEMA = "wb-actor-refusal-focused-diagnostic-v1"
SCOPE = "source-graphical-diagnostic-only"
CASE = ("actor-interaction", "test_workbench_actor_interaction.gd", "WB_ACTOR_SANDBOX_INTERACTION", None)
IMPORT_SECONDS = 300
PROCESS_SECONDS = 900
PHASE_SECONDS = 300


def original_modules(source):
    sys.path.insert(0, str(source / "tools/wb_ergonomics"))
    import common
    import qualification_maintenance
    return common, qualification_maintenance


def selected_identity(source, expected_source, expected_tree, common, original):
    identity = common.identity(source)
    common.need(identity == {"source_commit": expected_source, "source_tree": expected_tree},
                "Diagnostic checked out another source")
    common.need([case for case in original.CASES if case[0] == CASE[0]] == [CASE],
                "Original actor population changed")
    policy = source / "godot/tests/support/ci_execution_policy.json"
    common.need(json.loads(policy.read_bytes())["watchdogs"]["operation_seconds"] == PHASE_SECONDS,
                "Original 300-second phase changed")
    return identity


def run(args):
    source, engine, output = args.source.resolve(), args.engine.resolve(), args.output.resolve()
    common, original = original_modules(source)
    common.need(not output.exists(), "Use a fresh diagnostic output/profile")
    output.mkdir(parents=True)
    record = {"schema": SCHEMA, "scope": SCOPE, "whole_b_admission": False,
              "population": [CASE[0]], "import_seconds": IMPORT_SECONDS,
              "process_seconds": PROCESS_SECONDS, "phase_seconds": PHASE_SECONDS,
              "producer": {key: os.environ.get(key, "") for key in
                           ("GITHUB_REPOSITORY", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_JOB", "GITHUB_SHA")},
              "case_outcome": "not-started"}
    try:
        record["source"] = selected_identity(source, args.expected_source, args.expected_tree, common, original)
        record["runtime"] = common.runtime(source, "linux")
        version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
        common.need(version == common.VERSION, "Pinned Godot 4.7 is required")
        record["engine"] = {"version": version, "sha256": common.digest(engine)}
        common.write_json(output / "attempt.json", record)
        record["import"] = common.execute(
            common.engine_flags(engine, source, graphical=False) + ["--editor", "--quit"],
            output / "import.log", common.environment(source, output / "profiles/import"),
            timeout=IMPORT_SECONDS, cwd=source)
        common.need(record["import"]["exit_code"] == 0 and not record["import"]["timed_out"],
                    "Original source import failed")
        location = output / CASE[0]
        location.mkdir()
        command = common.engine_flags(engine, source) + ["--script", "res://tests/" + CASE[1],
                  "--", "--wb-evidence=" + str(location)]
        record["script"] = "godot/tests/" + CASE[1]
        record["script_sha256"] = common.digest(source / record["script"])
        record["process"] = common.execute(command, location / "process.log",
            common.environment(source, output / "profiles" / CASE[0]), timeout=PROCESS_SECONDS, cwd=source)
        process = record["process"]
        record["case_outcome"] = ("timeout" if process["timed_out"] else
                                  "natural-pass" if process["exit_code"] == 0 else "natural-failure")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        record["setup_error"] = str(error)
        record["case_outcome"] = "startup-failure"
    finally:
        common.write_json(output / "attempt.json", record)
    print("WB_ACTOR_DIAGNOSTIC_PROCESS " + record["case_outcome"], flush=True)
    return 0 if record["case_outcome"] == "natural-pass" else 1


def replay(args):
    source, engine, output = args.source.resolve(), args.engine.resolve(), args.output.resolve()
    common, original = original_modules(source)
    result = {"schema": SCHEMA, "scope": SCOPE, "whole_b_admission": False,
              "original_case_passed": False, "raw_result_replayed": False}
    try:
        record = json.loads((output / "attempt.json").read_bytes())
        result["attempt_sha256"] = common.digest(output / "attempt.json")
        identity = selected_identity(source, args.expected_source, args.expected_tree, common, original)
        common.need(record.get("schema") == SCHEMA and record.get("scope") == SCOPE
                    and record.get("whole_b_admission") is False and record.get("population") == [CASE[0]]
                    and record.get("source") == identity, "Foreign or incomplete focused diagnostic")
        common.need([record.get(key) for key in ("import_seconds", "process_seconds", "phase_seconds")]
                    == [IMPORT_SECONDS, PROCESS_SECONDS, PHASE_SECONDS], "Diagnostic bounds changed")
        common.need(record.get("runtime") == common.runtime(source, "linux")
                    and record.get("engine") == {"version": common.VERSION, "sha256": common.digest(engine)},
                    "Diagnostic engine/runtime identity differs")
        imported = record.get("import", {})
        common.need(imported.get("exit_code") == 0 and imported.get("timed_out") is False
                    and imported.get("log_sha256") == common.digest(output / "import.log"), "Original import failed/changed")
        import_text = (output / "import.log").read_text(encoding="utf-8", errors="replace")
        common.need(not any(value in import_text for value in ("SCRIPT ERROR:", "Parse Error:", "Failed to load script")),
                    "Original import contains a script error")
        process = record.get("process", {})
        location = output / CASE[0]
        common.need(record.get("script") == "godot/tests/" + CASE[1]
                    and record.get("script_sha256") == common.digest(source / record["script"]),
                    "Executed fixture source differs")
        common.need(process.get("log_sha256") == common.digest(location / "process.log"), "Original process log changed")
        expected = common.engine_flags(engine, source) + ["--script", "res://tests/" + CASE[1],
                   "--", "--wb-evidence=" + str(location)]
        common.need(process.get("argv") == expected and "--headless" not in expected, "Original graphical command differs")
        text = (location / "process.log").read_text(encoding="utf-8", errors="replace")
        footer = [line[len(CASE[2]) + 1:] for line in text.splitlines() if line.startswith(CASE[2] + " ")]
        common.need(len(footer) == 1, "Original process has no unique completed actor footer")
        result["original_summary"] = json.loads(footer[0])
        prefix = "WB_ACTOR_REFUSAL_DIAGNOSTIC "
        traces = [json.loads(line[len(prefix):]) for line in text.splitlines() if line.startswith(prefix)]
        result["diagnostic_receipts"] = traces
        result["raw_result_replayed"] = True
        common.need(process.get("exit_code") == 0 and process.get("timed_out") is False,
                    "Original actor process failed or exceeded 900 seconds")
        common.need(record.get("case_outcome") == "natural-pass", "Producer disposition differs")
        common.need(result["original_summary"] == original.summary(location, CASE, source),
                    "Original actor assertions did not replay")
        summary = result["original_summary"]
        phases = summary.get("phases", [])
        common.need(summary.get("checks") == 92 and len(phases) == 6
                    and phases[-1].get("label") == "accepted live paint and independent NPC progression"
                    and phases[-1].get("requested_rapier_ticks") == 12
                    and phases[-1].get("native_ticks", -1) >= 11
                    and phases[-1].get("rapier_ticks", -1) >= 12
                    and all(phase.get("passed") is True for phase in phases),
                    "Original actor population or coupled progression is incomplete")
        common.need(len(traces) == 1 and traces[0].get("trace", {}).get("capacity") == 16384
                    and traces[0]["trace"].get("dropped") == 0
                    and isinstance(traces[0]["trace"].get("events"), list)
                    and bool(traces[0]["trace"]["events"]), "Bounded diagnostic trace is missing or incomplete")
        result["original_case_passed"] = True
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        result["replay_error"] = str(error)
    output.mkdir(parents=True, exist_ok=True)
    common.write_json(output / "replay.json", result)
    print("WB_ACTOR_DIAGNOSTIC_REPLAY " + ("original-case-pass" if result["original_case_passed"] else
          "original-case-not-qualified: " + result.get("replay_error", "incomplete")), flush=True)
    return 0 if result["original_case_passed"] else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("run", "replay"))
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-tree", required=True)
    args = parser.parse_args()
    return run(args) if args.action == "run" else replay(args)


if __name__ == "__main__":
    raise SystemExit(main())
