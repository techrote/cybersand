#!/usr/bin/env python3
"""Independently reduce complete ordinary Workbench session evidence."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
import hashlib
import json
import math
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
    require(finite_number(record.get("seconds")) and record["seconds"] >= 0,
            "Process wall-time measurement is invalid: " + name)
    require(not graphical or record.get("requires_display") is True, "Graphical execution was not observed: " + name)
    path = evidence_path(folder, record.get("log"))
    require(sessions.digest(path) == record.get("log_sha256"), "Original process output changed: " + name)
    text = path.read_text(encoding="utf-8", errors="strict")
    require(not sessions.regressions.case_diagnostic_error(name, text, 0), "Original output contains an application error: " + name)
    require(not re.search(r"\bskipped\b|^\s*SKIP\b", text, re.I | re.M), "Original output reports skipped execution: " + name)
    return text


def finite_number(value) -> bool:
    return type(value) in (int, float) and math.isfinite(value)


def utc_timestamp(value: str) -> datetime:
    require(isinstance(value, str), "Missing parent-budget UTC timestamp")
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError as error:
        raise ValueError("Invalid parent-budget UTC timestamp") from error
    require(parsed.tzinfo is not None and parsed.utcoffset().total_seconds() == 0,
            "Parent-budget timestamp is not UTC")
    return parsed


def retained_parent_json(folder: Path, entry: dict, role: str, expected: str, maximum: int) -> dict:
    require(isinstance(entry, dict) and entry == {
        "file": "parent-budget/" + role.replace("_", "-") + ".json", "sha256": expected},
        "Missing or contradictory retained parent-budget file: " + role)
    path = evidence_path(folder, entry["file"])
    with path.open("rb") as stream:
        raw = stream.read(maximum + 1)
    require(len(raw) <= maximum and hashlib.sha256(raw).hexdigest() == expected,
            "Original parent-budget evidence changed: " + role)

    def unique_pairs(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "Duplicate parent-budget JSON field")
            result[key] = value
        return result

    def invalid_constant(value):
        raise ValueError("Nonfinite parent-budget JSON value: " + value)

    value = json.loads(raw, object_pairs_hook=unique_pairs, parse_constant=invalid_constant)
    require(isinstance(value, dict), "Original parent-budget JSON is not an object")
    return value


def verify_budget(folder: Path, document: dict) -> None:
    """Check recorded admission independently, without restarting a past clock."""
    identity = document["identity"]
    parent = document.get("parent_budget")
    require(isinstance(parent, dict), "Missing independently reviewable parent budget")
    binding, execution = parent.get("identity"), parent.get("execution")
    require(isinstance(binding, dict) and isinstance(execution, dict), "Incomplete parent-budget identity")
    policy = identity["execution_policy"]
    values = policy["watchdogs"]
    reserve = values["godot_metadata_seconds"]
    local_seconds = values["godot_job_minutes"] * 60 - values["godot_setup_seconds"] - values["aggregate_headroom_seconds"]
    anchor = parent.get("started_monotonic")
    require(finite_number(anchor) and anchor >= 0, "Invalid parent-budget monotonic anchor")
    if binding.get("scope") == "current-hosted-job":
        retained = binding.get("retained_files")
        require(isinstance(retained, dict) and set(retained) == {"receipt", "api_response"},
                "Missing original hosted parent-budget evidence")
        receipt_hash = binding.get("receipt_sha256")
        api_hash = (binding.get("api_response") or {}).get("sha256")
        require(all(isinstance(value, str) and re.fullmatch(r"[0-9a-f]{64}", value)
                    for value in (receipt_hash, api_hash)), "Missing parent-budget original hashes")
        receipt = retained_parent_json(folder, retained["receipt"], "receipt", receipt_hash, 64 * 1024)
        payload = retained_parent_json(folder, retained["api_response"], "api_response", api_hash, 2 * 1024 * 1024)
        require(receipt == binding.get("receipt") and receipt.get("schema") == "workbench-session-parent-budget-v1",
                "Retained parent-budget receipt contradicts the campaign")
        context = receipt.get("context")
        require(isinstance(context, dict) and context.get("repository") == "techrote/cybersand"
                and context.get("source_commit") == identity["source_commit"]
                and type(context.get("run_id")) is int and context["run_id"] > 0
                and type(context.get("run_attempt")) is int and context["run_attempt"] > 0
                and str(context["run_id"]) == identity["run_id"]
                and str(context["run_attempt"]) == identity["run_attempt"]
                and isinstance(context.get("job_key"), str) and context["job_key"]
                and isinstance(context.get("runner_name_sha256"), str)
                and re.fullmatch(r"[0-9a-f]{64}", context["runner_name_sha256"]),
                "Parent-budget source, run, attempt or runner does not match the campaign")
        jobs = payload.get("jobs")
        require(isinstance(jobs, list) and type(payload.get("total_count")) is int
                and payload["total_count"] == len(jobs) <= 100 and all(isinstance(row, dict) for row in jobs),
                "Original parent-budget job inventory is incomplete")
        matches = [row for row in jobs if row.get("status") == "in_progress"
                   and isinstance(row.get("runner_name"), str)
                   and hashlib.sha256(row["runner_name"].encode()).hexdigest() == context["runner_name_sha256"]]
        require(len(matches) == 1, "Original parent-budget running job is missing or ambiguous")
        job = matches[0]
        require(type(job.get("id")) is int and job["id"] > 0
                and type(job.get("run_id")) is int and type(job.get("run_attempt")) is int
                and job.get("run_id") == context["run_id"] and job.get("run_attempt") == context["run_attempt"]
                and job.get("head_sha") == identity["source_commit"]
                and receipt.get("job") == {"id": job["id"], "name": job.get("name"), "started_at": job.get("started_at")},
                "Original parent-budget job identity contradicts the receipt")
        observed = receipt.get("observation")
        require(isinstance(observed, dict) and observed.get("response_sha256") == api_hash
                and finite_number(observed.get("monotonic_before_request"))
                and observed["monotonic_before_request"] == anchor,
                "Parent-budget clock or response was replaced")
        server = utc_timestamp(observed.get("server_utc"))
        try:
            header = parsedate_to_datetime(observed.get("server_date_header"))
        except (TypeError, ValueError) as error:
            raise ValueError("Invalid original parent-budget API Date") from error
        require(header is not None and header.tzinfo is not None and header.astimezone(timezone.utc) == server,
                "Original parent-budget API Date contradicts the receipt")
        parent_minutes = math.ceil(values["hosted_job_minutes"])
        require(type(receipt.get("parent_minutes")) is int and receipt["parent_minutes"] == parent_minutes
                and 1 <= parent_minutes <= 360 and finite_number(receipt.get("clock_margin_seconds"))
                and receipt["clock_margin_seconds"] == 1.0
                and receipt.get("policy") == {"sha256": policy["sha256"], "scale": policy["scale"]},
                "Parent-budget canonical allowance or policy changed")
        elapsed = (server - utc_timestamp(job.get("started_at"))).total_seconds()
        require(0 <= elapsed < parent_minutes * 60 - 1, "Original parent-budget job clock is exhausted or inconsistent")
        expected_seconds = min(parent_minutes * 60 - elapsed - 1, local_seconds)
    else:
        require(binding == {"scope": "local-policy-envelope", "hosted_job_deadline_claimed": False}
                and identity.get("run_id") == "local" and identity.get("run_attempt") == "local",
                "Hosted session cannot substitute a fresh local parent clock")
        expected_seconds = local_seconds
    require(execution == {"execution_seconds": expected_seconds, "terminal_reserve_seconds": reserve,
                          "admission": "full-case-watchdog-plus-readback-cleanup-and-terminal-reserve"},
            "Parent-budget execution envelope or final reserve changed")

    # Admissions and completed intervals use the SAME parent monotonic clock.
    # The separate perf_counter process durations are useful measurements but
    # cannot establish a millisecond-exact decrement of a differently quantized
    # Windows clock. Permit only serialization rounding on the common clock.
    tolerance = 0.003
    previous_remaining = expected_seconds
    admissions = [(document.get("identity_admission"), "source-and-runtime-identity",
                   values["godot_import_seconds"], False, document.get("identity_budget_interval"), 0.0),
                  (document.get("preflight_admission"), "import",
                   document["preflight"].get("timeout_seconds"), False,
                   document.get("preflight_budget_interval"), document["preflight"].get("monotonic_seconds"))]
    admissions.extend((row.get("budget_admission"), row["evidence_directory"],
                       row["process"].get("timeout_seconds"), True, row.get("parent_budget_interval"),
                       row["process"].get("monotonic_seconds"))
                      for row in document["results"])
    cleanup = sessions.regressions.execution_policy.godot_process_cleanup_seconds()
    for admission, stage, timeout, readback, interval, process_seconds in admissions:
        require(isinstance(admission, dict) and finite_number(timeout) and timeout > 0
                and isinstance(interval, dict) and finite_number(process_seconds) and process_seconds >= 0,
                "Missing or invalid parent-budget process admission")
        required = timeout + cleanup + (values["operation_seconds"] if readback else 0) + reserve
        remaining = admission.get("remaining_seconds")
        require(admission.get("admitted") is True and admission.get("stage") == stage
                and finite_number(admission.get("required_seconds")) and admission["required_seconds"] == required
                and admission.get("terminal_reserve_seconds") == reserve
                and finite_number(remaining) and remaining >= required
                and remaining <= previous_remaining + tolerance,
                "Parent-budget admission shortened, restarted, reordered or exceeded its allowance: " + stage)
        completed = interval.get("completed_remaining_seconds")
        require(set(interval) == {"clock", "stage", "started_remaining_seconds", "completed_remaining_seconds"}
                and interval.get("clock") == "time.monotonic" and interval.get("stage") == stage
                and interval.get("started_remaining_seconds") == remaining
                and finite_number(completed) and 0 <= completed <= remaining
                and completed <= remaining - process_seconds + tolerance,
                "Parent-budget completed interval is missing, changed or inconsistent: " + stage)
        previous_remaining = completed
    final = document.get("finalization_budget")
    require(isinstance(final, dict) and final.get("required_seconds") == reserve
            and finite_number(final.get("remaining_seconds")) and final["remaining_seconds"] >= reserve
            and final["remaining_seconds"] <= previous_remaining + tolerance,
            "Parent-budget final evidence reserve is missing or contradictory")


def verify_campaign(folder: Path, *, source_commit: str, source_tree: str,
                    platform: str | None = None, graphical: bool = False,
                    current_inputs: dict | None = None,
                    expected_cases: tuple[str, ...] | None = None) -> dict:
    document = json.loads(evidence_path(folder, "session-results.json").read_text(encoding="utf-8"))
    manifest = sessions.load_manifest()
    selected = manifest["cases"]
    if expected_cases is not None:
        # A fixed focused caller must declare its complete expected subset.
        # The default remains the entire original registry for package readers;
        # evidence cannot choose or reduce its own acceptance denominator.
        require(isinstance(expected_cases, tuple) and bool(expected_cases)
                and all(isinstance(name, str) for name in expected_cases)
                and len(set(expected_cases)) == len(expected_cases), "Invalid explicit expected session population")
        registered = {case["name"]: case for case in manifest["cases"]}
        require(set(expected_cases) <= registered.keys(), "Unknown expected session case")
        selected = [case for case in manifest["cases"] if case["name"] in expected_cases]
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
            and document.get("selected_cases") == selected, "Session campaign does not cover the complete registered matrix for its required scope")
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
                for case in selected for phase in case["phases"]]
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
    verify_budget(folder, document)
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
