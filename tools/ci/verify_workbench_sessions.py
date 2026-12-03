#!/usr/bin/env python3
"""Independently reduce complete ordinary Workbench session evidence."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

import run_workbench_sessions as sessions


def require(condition, message):
    if not condition:
        raise ValueError(message)


def evidence_path(folder: Path, name: str) -> Path:
    require(isinstance(name, str) and name and not Path(name).is_absolute()
            and "\\" not in name and ":" not in name
            and all(part not in ("", ".", "..") for part in name.split("/")), "Invalid evidence path")
    path = folder / name
    for member in (path, *path.parents):
        if member == folder:
            break
        require(not member.is_symlink(), "Linked evidence path")
    require(path.is_file() and path.resolve().is_relative_to(folder.resolve()), "Missing evidence file: " + name)
    return path


def verify_process(folder: Path, record: dict, name: str, *, graphical: bool = False) -> str:
    require(record.get("name") == name and record.get("status") == "passed"
            and record.get("natural_completion") is True and type(record.get("returncode")) is int
            and record["returncode"] == 0 and record.get("diagnostic_error") is False
            and record.get("timeout_kind") is None and record.get("launch_error") is None
            and record.get("skip_messages") == [],
            "Process did not complete naturally and successfully: " + name)
    require(not graphical or record.get("requires_display") is True, "Graphical execution was not observed: " + name)
    path = evidence_path(folder, record.get("log"))
    require(sessions.digest(path) == record.get("log_sha256"), "Original process output changed: " + name)
    text = path.read_text(encoding="utf-8", errors="strict")
    require(not sessions.regressions.case_diagnostic_error(name, text, 0), "Original output contains an application error: " + name)
    require(not re.search(r"\bskipped\b|^\s*SKIP\b", text, re.I | re.M), "Original output reports skipped execution: " + name)
    return text


def verify_campaign(folder: Path, *, source_commit: str, source_tree: str,
                    platform: str | None = None, graphical: bool = False,
                    current_inputs: dict | None = None) -> dict:
    document = json.loads(evidence_path(folder, "session-results.json").read_text(encoding="utf-8"))
    manifest = sessions.load_manifest()
    identity = document.get("identity", {})
    require(document.get("schema_version") == 1 and document.get("status") == "passed"
            and document.get("completed") is True and document.get("inputs_unchanged") is True,
            "Session campaign is incomplete or unsuccessful")
    require(identity.get("source_commit") == source_commit and identity.get("source_tree") == source_tree
            and identity.get("source_status") == [] and identity.get("allow_worktree") is False,
            "Session campaign does not identify the exact clean application source")
    require(platform is None or identity.get("platform") == platform, "Session platform differs from required platform")
    require(not graphical or document.get("graphical") is True, "Graphical session campaign is required")
    campaign_id = identity.get("campaign_id")
    require(isinstance(campaign_id, str) and re.fullmatch(r"[0-9a-f]{32}", campaign_id)
            and document.get("campaign_id") == campaign_id, "Missing or contradictory campaign identity")
    require(identity.get("execution_policy") == sessions.regressions.execution_policy.identity(),
            "Session execution policy differs from the current unchanged contract")
    require(identity.get("manifest_sha256") == sessions.digest(sessions.MANIFEST)
            and document.get("selected_cases") == manifest["cases"], "Session campaign does not cover the complete registered matrix")
    require(current_inputs is None or identity.get("tested_inputs") == current_inputs,
            "Session inputs differ from the packaging checkout")
    require(isinstance(identity.get("tested_inputs"), dict) and identity["tested_inputs"]
            and all(isinstance(value, str) and re.fullmatch(r"[0-9a-f]{64}", value)
                    for value in identity["tested_inputs"].values()), "Missing actual session source hashes")
    require(json.loads(evidence_path(folder, "identity.json").read_text(encoding="utf-8")) == identity,
            "Contradictory independent identity record")
    repeats = document.get("repeats")
    require(type(repeats) is int and 1 <= repeats <= 100, "Unregistered session repetition count")
    expected = [(repeat, case, phase) for repeat in range(1, repeats + 1)
                for case in manifest["cases"] for phase in case["phases"]]
    rows = document.get("results")
    require(isinstance(rows, list) and len(rows) == document.get("planned_processes") == len(expected),
            "Session campaign has missing, duplicated or extra processes")
    preflight = document.get("preflight", {})
    verify_process(folder / "preflight", preflight, "import")
    require(preflight.get("execution_policy") == identity["execution_policy"]
            and preflight.get("timeout_seconds", 0) >= sessions.regressions.execution_policy.watchdog_seconds("godot_import_seconds")
            and preflight.get("command") == [identity["engine"]["path"], "--headless", "--path",
                                               identity.get("project_path"), "--editor", "--quit"],
            "Import command or watchdog differs")
    cases = {case.name: sessions.selected_execution_case(case, graphical) for case in sessions.regressions.discover_cases()}
    for row, (repeat, case, phase) in zip(rows, expected):
        require((row.get("repeat"), row.get("case"), row.get("phase")) == (repeat, case["name"], phase["id"])
                and row.get("families") == case["families"] and row.get("executed") is True
                and row.get("status") == "passed", "Unexpected, incomplete or mixed session phase")
        location = f"repeat-{repeat:03d}/{case['name']}/{phase['id']}"
        require(row.get("evidence_directory") == location, "Session evidence belongs to another execution")
        process = row.get("process", {})
        text = verify_process(folder / location, process, case["name"], graphical=graphical)
        context_binding = row.get("phase_context", {})
        require(context_binding.get("file") == "phase-context.json", "Missing phase execution context")
        context_file = evidence_path(folder / location, "phase-context.json")
        require(sessions.digest(context_file) == context_binding.get("sha256"), "Phase context identity changed")
        fixture = "godot/tests/" + case["name"] + ".gd"
        if document.get("graphical") is True and case["name"] == "test_workbench_engine_lab":
            capture = identity.get("engine_lab_capture")
            require(isinstance(capture, dict) and set(capture) == {"output_directory"}
                    and isinstance(capture["output_directory"], str) and bool(capture["output_directory"]),
                    "Missing graphical Engine Lab capture contract")
        capture_environment = sessions.capture_environment(identity, case, phase, repeat)
        require(not capture_environment or document.get("graphical") is True,
                "Engine Lab capture requires a graphical campaign")
        expected_context = {"schema_version": 1, "campaign_id": campaign_id, "repeat": repeat,
                            "case": case["name"], "phase": phase["id"],
                            "profile_directory": f"repeat-{repeat:03d}/{case['name']}/profile",
                            "phase_environment": {**phase["environment"], **capture_environment},
                            "source_commit": source_commit, "source_tree": source_tree,
                            "fixture": {"path": fixture, "sha256": identity["tested_inputs"][fixture]},
                            "engine_sha256": identity["engine"]["sha256"], "manifest_sha256": identity["manifest_sha256"],
                            "run_id": identity["run_id"], "run_attempt": identity["run_attempt"], "process": process}
        require(json.loads(context_file.read_text(encoding="utf-8")) == expected_context,
                "Phase context contains another source, process, profile or attempt")
        expected_script = "res://tests/" + case["name"] + ".gd"
        command = process.get("command", [])
        require(isinstance(command, list) and command and command[0] == identity["engine"]["path"]
                and command.count("--path") == 1 and command.index("--path") + 1 < len(command)
                and command[command.index("--path") + 1] == identity.get("project_path")
                and command.count("--script") == 1 and command.index("--script") + 1 < len(command)
                and command[command.index("--script") + 1] == expected_script,
                "Process did not execute its registered fixture")
        require(not graphical or ("--headless" not in command and "--rendering-method" in command
                and command[command.index("--rendering-method") + 1] == "gl_compatibility"
                and ("--display-driver" not in command or command[command.index("--display-driver") + 1] != "headless")),
                "Graphical command differs")
        require(process.get("execution_policy") == identity["execution_policy"] and case["name"] in cases
                and process.get("timeout_seconds", 0) >= cases[case["name"]].timeout, "Fixture watchdog was weakened")
        receipt = sessions.completion(text, case["marker"], expected_phase=phase.get("receipt_phase"), expected_source=source_commit)
        require(not graphical or receipt.get("display") != "headless", "Fixture reported headless display")
        require(receipt == row.get("completion"), "Stored completion differs from the original process output")
        if capture_environment:
            screenshots = row.get("screenshots", {})
            required = set(sessions.ENGINE_LAB_SCREENSHOT_FILES if receipt.get("render_thread") == "separate"
                           else sessions.ENGINE_LAB_SCREENSHOT_FILES[:1])
            require(isinstance(screenshots, dict) and required <= screenshots.keys()
                    and screenshots.keys() <= set(sessions.ENGINE_LAB_SCREENSHOT_FILES),
                    "Missing or unexpected Engine Lab framebuffer evidence")
            for name, expected_hash in screenshots.items():
                require(sessions.digest(evidence_path(folder / location, name)) == expected_hash,
                        "Engine Lab framebuffer evidence changed")
    summary = sessions.summarize(document)
    require(summary == document.get("summary") and summary["complete_and_passed"]
            and summary["natural_zero_exits"] == len(expected), "Contradictory session reduction or exit denominator")
    return document


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--source", required=True)
    parser.add_argument("--tree", required=True)
    parser.add_argument("--platform", choices=("linux", "win32"))
    parser.add_argument("--graphical", action="store_true")
    args = parser.parse_args()
    try:
        result = verify_campaign(args.folder, source_commit=args.source, source_tree=args.tree,
                                 platform=args.platform, graphical=args.graphical)
    except (OSError, ValueError, KeyError, IndexError, TypeError) as error:
        parser.error(str(error))
    print(json.dumps({"verified": str(args.folder), "summary": result["summary"]}, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
