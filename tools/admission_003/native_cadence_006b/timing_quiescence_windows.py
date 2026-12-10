#!/usr/bin/env python3
"""Targeted new-GDS qualification with explicit genuine02ee native reuse.

Run the unchanged18 affected originals once, or one host's OFF/ON/ON/OFF
paused-Step observation. No producer, canonical pointer or original case is
modified. A separate strict reader authenticates copied quiescence metadata.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PureWindowsPath
import platform
import re
import subprocess
import sys
import time
import uuid

import timing_native_runtime_reuse as reuse

ROOT = Path(__file__).resolve().parents[3]
APPLICATION = "33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1"
APPLICATION_TREE = "34e51a3c188ea547bb4b67a899bc397b8092d175"
PROBE = "godot/tests/probe_native_step_quiescence_application.gd"
CONTRACT = "godot/tests/probe_native_step_quiescence_contract.gd"
BASE_PROBE = "godot/tests/probe_native_cadence_step_boundaries.gd"
WORKER = "godot/tests/support/native_cadence_step_worker.gd"
READER = reuse.TOOLS + "/scheduler_read_quiescence.py"
STEP_READER = reuse.TOOLS + "/scheduler_read_step_boundaries.py"
ORDER = (False, True, True, False)
require, sha = reuse.require, reuse.sha


def canonical(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()


def observer_identity():
    def git(*arguments):
        return subprocess.check_output(["git", "-C", str(ROOT), *arguments], timeout=60)
    files = {}
    for name in (reuse.TOOLS + "/timing_quiescence_windows.py", reuse.TOOLS + "/timing_native_runtime_reuse.py", READER, STEP_READER):
        original = git("show", "HEAD:" + name)
        require(hashlib.sha256(original).hexdigest() == sha(ROOT / name), "Uncommitted external quiescence observer")
        files[name] = sha(ROOT / name)
    return {"commit": git("rev-parse", "HEAD").decode().strip(), "tree": git("rev-parse", "HEAD^{tree}").decode().strip(),
            "files": files, "root": str(ROOT)}


def selected_environment(fixed, output, label, observer, enabled, owner="normal", trace=False):
    # The original Mature fixture uses MEGAFLORA_SOURCE_SHA as application
    # identity. Genuine compiled source stays separately explicit in the
    # immutable producer manifest and an additional observer metadata field.
    env = fixed.make_environment(output, label, APPLICATION, reuse.NATIVE_SHA256, "published_poll", "normal")
    env.update(CYBERSAND_NATIVE_STEP_QUIESCENCE="1" if enabled else "0",
               CYBERSAND_006B_OBSERVER_SOURCE=observer["commit"], CYBERSAND_NATIVE_OWNER_POLICY=owner,
               CYBERSAND_006B_COMPILED_SOURCE_REVISION=reuse.COMPILED_SOURCE)
    if trace:
        env["CYBERSAND_NATIVE_OWNER_POLICY_TRACE"] = "1"
    return env


def companion(runner, graphical, raw, execution):
    flags = ("--rendering-driver", "opengl3_angle") if graphical else ()
    return runner.Case("test_native_cadence_step_boundaries", (*flags, "--script", "res://" + PROBE.removeprefix("godot/"), "--",
        "--006b-step-count=64", "--006b-workers=1", "--006b-render-hz=1", "--006b-output=" + str(raw),
        "--006b-execution=" + execution, "--006b-arm=observation"), 240, 20.0, graphical)


def process_values(process, log, case, fixed):
    require(process["status"] == "passed" and type(process["returncode"]) is int and process["returncode"] == 0
            and process["natural_completion"] is True and process["diagnostic_error"] is False
            and process["skip_messages"] == [] and process["launch_error"] is None
            and process["capture_error"] is None and process["timeout_kind"] is None
            and process["timeout_diagnostics"] is None and process["timeout_diagnostic_error"] is None,
            "Original supervised process did not pass naturally")
    text = log.read_text(encoding="utf-8", errors="strict")
    require(sha(log) == process["log_sha256"] and not fixed.runner.case_diagnostic_error(case.name, text, 0)
            and not re.search(r"\bSKIP(?:PED)?\b", text, re.IGNORECASE)
            and "Godot Engine v4.7.stable.official.5b4e0cb0f" in text, "Original log/engine/diagnostic acceptance differs")
    require(process["timeout_seconds"] == case.timeout and process["requires_display"] is case.requires_display
            and process["execution_policy"]["scale"] == 1.0, "Original process watchdog/display changed")
    return text


def original_case_reader(fixed):
    # Preserve the complete original result and Step-image predicates, in
    # addition to process success. This reader is a frozen application input;
    # neither a new fixture nor a redefinition of an original pass is used.
    relative = reuse.TOOLS + "/qualification_read_application.py"
    path = fixed.ROOT / relative
    require(path.read_bytes() == fixed.windows.git(fixed.ROOT, "show", APPLICATION + ":" + relative),
            "Original complete-case reader changed")
    return reuse.load_module(path, "_006b_quiescence_original_case_reader")


def validate_step(report, row, root, fixed, reader, step_reader):
    require(type(row["order"]) is int and 0 <= row["order"] < 4
            and row["quiescence_enabled"] is ORDER[row["order"]] and row["failed"] is False, "Wrong quiescence assignment")
    enabled = row["quiescence_enabled"]
    label = f"{row['order']+1:02d}-" + ("quiescent" if enabled else "reference")
    require(row["directory"] == label and re.fullmatch(r"[0-9a-f]{32}", row["execution_id"]), "Wrong assigned execution identity")
    require(row["binary_before"] == row["binary_after"] == report["binary_identity"], "Actual binary changed around Step")
    env = row["selected_environment"]
    expected = {"CYBERSAND_SOURCE_REVISION": APPLICATION, "CYBERSAND_006B_OBSERVER_SOURCE": report["observer"]["commit"],
        "MEGAFLORA_SOURCE_SHA": APPLICATION, "MEGAFLORA_EXPECTED_NATIVE_SHA256": reuse.NATIVE_SHA256,
        "CYBERSAND_006B_COMPILED_SOURCE_REVISION": reuse.COMPILED_SOURCE,
        "CYBERSAND_NATIVE_CADENCE_MODE": "published_poll", "CYBERSAND_NATIVE_OWNER_POLICY": "normal",
        "CYBERSAND_NATIVE_STEP_QUIESCENCE": "1" if enabled else "0", "CYBERSAND_CI_WATCHDOG_SCALE": "1"}
    require(env == expected,
            "Quiescence launch changed native policy, source or trace context")
    declared = PureWindowsPath(report["evidence_root"]) / label / "actual-quiescence.json"
    require(PureWindowsPath(row["raw_file"]) == declared, "Raw quiescence result escaped assigned process")
    case = companion(fixed.runner, report["graphical"], str(declared), row["execution_id"])
    expected_command = fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"], case, platform="win32")
    expected_command[expected_command.index("--path")+1] = report["project_path"]
    require(row["process"]["command"] == expected_command, "Original quiescence command changed")
    require(PureWindowsPath(row["process"]["log"]).name == row["process"]["log"], "Process log escaped assigned directory")
    text = process_values(row["process"], root / label / row["process"]["log"], case, fixed)
    raw = root / label / "actual-quiescence.json"
    require(sha(raw) == row["raw_sha256"], "Actual quiescence raw bytes changed")
    document = step_reader.strict_json(raw.read_text(encoding="utf-8"))
    result = reader.validate(document, enabled, step_reader, APPLICATION)
    require(result == row["readback"], "Retained quiescence readback differs from original raw")
    base = result["original_step_readback"]
    require(base["execution_id"] == row["execution_id"] and base["requested_arm"] == "observation"
            and base["observer_source_revision"] == report["observer"]["commit"]
            and base["probe_sha256"] == report["application_probes"][PROBE]
            and base["worker_observer_sha256"] == report["application_probes"][WORKER]
            and base["mode"] == "published_poll" and base["platform"] == "Windows"
            and (base["display_server"].lower() != "headless") is report["graphical"], "Actual Step/probe/policy/source identity differs")
    require([p["fixture"] for p in base["phases"]] == ["wall", "falling_water"]
            and all(p["actual_steps"] == 64 for p in base["phases"]), "Actual Step population differs")
    require(type(document["workers_requested"]) is int and document["workers_requested"] == 1
            and type(document["render_hz"]) is int and document["render_hz"] == 1
            and type(document["steps_per_phase_requested"]) is int and document["steps_per_phase_requested"] == 64
            and document["display_server"] == ("Windows" if report["graphical"] else "headless"),
            "Controlled Step worker/render population changed")
    engine = row["process"]["engine_process"]
    require(engine["available"] is True and engine["errors"] == []
            and type(engine["pid"]) is int and engine["pid"] > 0
            and type(engine["start_id"]) is int and type(engine["launcher_start_id"]) is int
            and 0 < engine["launcher_start_id"] <= engine["start_id"]
            and engine["parent_pid"] == engine["launcher_pid"] == row["process"]["pid"]
            and engine["executable"] == report["binary_identity"]["godot_engine"]["path"]
            and engine["launcher_executable"] == report["binary_identity"]["godot_launcher"]["path"], "Actual engine lifetime differs")
    policies = []
    for phase in base["phases"]:
        account = phase["owner_cpu_accounting"]
        require(account["available"] is True and account["process_id"] == engine["pid"], "Copied Step owner belongs to another process")
        policy = account["observed_owner_policy"]
        require(policy["available"] is True and policy["relative_priority"] == 0, "Quiescence changed owner priority")
        policies.append([policy["process_priority_class"], policy["dynamic_boost_disabled"]])
    terminals = [step_reader.strict_json(line.removeprefix("NATIVE_CADENCE_STEP_BOUNDARIES_RESULT "))
        for line in text.splitlines() if line.startswith("NATIVE_CADENCE_STEP_BOUNDARIES_RESULT ")]
    require(terminals == [{"checks": document["checks"], "failures": [], "phases": 2,
                          "steps_per_phase_requested": 64, "output": row["raw_file"]}], "Original Step terminal checks differ")
    return {"readback": result, "process_identity": [engine["pid"], engine["start_id"]],
            "observed_class_and_boost": policies, "raw_sha256": sha(raw)}


def validate_step_campaign(report, root, fixed, reader, step_reader):
    rows = report["executions"]
    require(len(rows) == 4 and [r["order"] for r in rows] == list(range(4)), "Incomplete OFF/ON/ON/OFF campaign")
    values = [validate_step(report, row, root, fixed, reader, step_reader) for row in rows]
    require(len({r["execution_id"] for r in rows}) == 4
            and len({tuple(r["process_identity"]) for r in values}) == 4, "Reused application execution/lifetime")
    require(len({r["readback"]["actual_work_identity_sha256"] for r in values}) == 1, "Unequal actual physical/image/native Step work")
    require(len({tuple(p) for r in values for p in r["observed_class_and_boost"]}) == 1, "Process class/boost changed across quiescence pairs")
    return {"status": "passed", "actual_steps": 512, "exact_physical_image_work_equal": True,
        "actual_work_identity_sha256": values[0]["readback"]["actual_work_identity_sha256"], "executions": values,
        "native_cadence_and_priority_unchanged": True, "original_mature_acceptance": False, "default_selection": False}


def validate_originals(report, root, qualification, fixed, step_reader):
    original_reader = original_case_reader(fixed)
    selected, identities = [], {}
    for group in qualification.GROUPS:
        profile, cases, fixtures, registry_count = qualification.load_population(group)
        selected.extend(cases); identities.update(fixtures)
    require(report["original_profile"] == profile and report["original_fixture_identities"] == identities
            and report["registry_population"] == registry_count
            and report["assigned_cases"] == [fixed.runner.case_dict(c) for c in selected], "Original18 source/descriptor population differs")
    contract = fixed.runner.Case("native_step_quiescence_contract", ("--script", "res://" + CONTRACT.removeprefix("godot/")), 300, 1.0)
    cases = [contract, *selected]
    require(len(report["originals"]) == len(cases) == 19, "Incomplete original18 and additional contract")
    for index, (row, case) in enumerate(zip(report["originals"], cases)):
        require(row["failed"] is False and row["name"] == case.name and row["case"] == fixed.runner.case_dict(case)
                and row["directory"] == f"{index+1:02d}-{case.name}"
                and row["binary_before"] == row["binary_after"] == report["binary_identity"], "Original case assignment/binaries changed")
        command = fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"], case, platform="win32")
        command[command.index("--path")+1] = report["project_path"]
        require(row["process"]["command"] == command, "Original case launch changed")
        expected = {"CYBERSAND_SOURCE_REVISION": APPLICATION, "MEGAFLORA_SOURCE_SHA": APPLICATION,
            "CYBERSAND_006B_COMPILED_SOURCE_REVISION": reuse.COMPILED_SOURCE,
            "MEGAFLORA_EXPECTED_NATIVE_SHA256": reuse.NATIVE_SHA256, "CYBERSAND_NATIVE_CADENCE_MODE": "published_poll",
            "CYBERSAND_NATIVE_OWNER_POLICY": "normal", "CYBERSAND_NATIVE_STEP_QUIESCENCE": "1",
            "CYBERSAND_006B_OBSERVER_SOURCE": report["observer"]["commit"], "CYBERSAND_CI_WATCHDOG_SCALE": "1"}
        require(row["selected_environment"] == expected, "Original case selector/source changed")
        require(PureWindowsPath(row["process"]["log"]).name == row["process"]["log"], "Original log escaped assigned directory")
        text = process_values(row["process"], root / row["directory"] / row["process"]["log"], case, fixed)
        if index == 0:
            actual = [step_reader.strict_json(line.removeprefix("NATIVE_STEP_QUIESCENCE_CONTRACT_RESULT "))
                for line in text.splitlines() if line.startswith("NATIVE_STEP_QUIESCENCE_CONTRACT_RESULT ")]
            require(actual == [row["contract_readback"]] and type(actual[0]["checks"]) is int and actual[0]["checks"] == 600
                    and type(actual[0]["failures"]) is int and actual[0]["failures"] == 0, "Quiescence contract readback changed")
        else:
            require(row["original_readback"] == original_reader.case_result(case.name, text, reuse.NATIVE_SHA256),
                    "Complete original-case result differs")
    return {"status": "passed", "original_case_count": 18, "additional_contract_checks": 600,
            "original_descriptors_and_deadlines_unchanged": True, "default_selection": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application-root", type=Path, required=True)
    parser.add_argument("--producer-root", type=Path, required=True)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--task", choices=("originals", "step", "focused"), required=True)
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(sys.platform == "win32", "Actual Windows execution required")
    require(not args.graphical or args.task in ("step", "focused"), "Original18 descriptors remain unchanged")
    require(args.task != "focused" or args.graphical, "Original focused route requires actual graphical execution")
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    qualification, fixed = reuse.application_tools(args.application_root)
    reader = reuse.load_module(ROOT / READER, "_006b_quiescence_strict_reader")
    step_reader = reader.load_reader(ROOT / STEP_READER)
    report = {"schema": "cybersand.006b.quiescence-windows-campaign.v1", "status": "running", "errors": [],
        "task": args.task, "graphical": args.graphical, "evidence_root": str(output), "project_path": str(fixed.ROOT / "godot"),
        "host": {"hostname": platform.node(), "platform": platform.platform(), "cpu_count": os.cpu_count()},
        "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "executions": [], "originals": [], "native_build_performed": False, "default_selection": False,
        "original_mature_acceptance": False,
        "source_labeling": "MEGAFLORA_SOURCE_SHA and CYBERSAND_SOURCE_REVISION name the actual GDS application; immutable producer/runtime source and CYBERSAND_006B_COMPILED_SOURCE_REVISION name02ee"}
    receipt = output / "quiescence-campaign.json"
    def save(): fixed.runner.write_json(receipt, report)
    save(); started = time.monotonic()
    budget = fixed.runner.scheduling.ExecutionBudget(9600 if args.task == "originals" else 4200, started=started)
    report["execution_budget"] = budget.metadata()
    try:
        with fixed.windows.metadata_budget():
            report["observer"] = observer_identity()
            report["reuse"] = reuse.authenticate(qualification, fixed, args.producer_root, args.native_candidate, APPLICATION)
            require(report["reuse"]["application_source"]["tree"] == APPLICATION_TREE, "Different frozen quiescence application tree")
            report["source"] = report["reuse"]["application_source"]
            report["application_probes"] = {name: sha(fixed.ROOT / name) for name in (PROBE, CONTRACT, BASE_PROBE, WORKER)}
            godot, report["engine"] = fixed.windows.prepare_godot(args.godot_archive.resolve())
            paths = {"godot_launcher": godot, "godot_engine": Path(fixed.runner.restart_context.engine_executable(str(godot))),
                     "native": fixed.ROOT / fixed.windows.NATIVE, "rapier": fixed.ROOT / fixed.windows.RAPIER}
            report["binary_identity"] = fixed.binary_snapshot(paths)
            expected = {"godot_launcher": report["engine"]["console_sha256"], "godot_engine": report["engine"]["runtime_sha256"],
                "native": report["reuse"]["original_verified_runtime"]["cybersand_runtime"]["sha256"],
                "rapier": report["reuse"]["original_verified_runtime"]["rapier_runtime"]["sha256"]}
            require(all(report["binary_identity"][key]["sha256"] == value for key, value in expected.items()), "Actual four binaries differ")
        import_case = fixed.runner.Case("import", ("--editor", "--quit"), 1200, 3.0)
        require(fixed.runner.admit_case(budget, import_case, report, [], receipt, readback=False), "Full original import deadline does not fit")
        directory = output / "00-import"; directory.mkdir()
        env = selected_environment(fixed, output, "import", report["observer"], False)
        report["import"], failed = fixed.runner.run_case(str(godot), import_case, directory, "preflight", env=env)
        save(); require(not failed, "Original import failed")
        if args.task == "originals":
            original_reader = original_case_reader(fixed)
            report["original_complete_case_reader_sha256"] = sha(Path(original_reader.__file__))
            selected, identities = [], {}
            for group in qualification.GROUPS:
                profile, cases, fixtures, registry_count = qualification.load_population(group)
                selected.extend(cases); identities.update(fixtures)
            require(len(selected) == len({c.name for c in selected}) == 18, "Original affected population changed")
            report.update(original_profile=profile, original_fixture_identities=identities, registry_population=registry_count,
                          assigned_cases=[fixed.runner.case_dict(c) for c in selected])
            contract = fixed.runner.Case("native_step_quiescence_contract", ("--script", "res://" + CONTRACT.removeprefix("godot/")), 300, 1.0)
            for index, case in enumerate([contract, *selected]):
                require(fixed.runner.admit_case(budget, case, report, [case], receipt), "Full original case deadline does not fit")
                label = f"{index+1:02d}-{case.name}"; directory = output / label; directory.mkdir()
                env = selected_environment(fixed, output, label, report["observer"], True)
                before = fixed.binary_snapshot(paths)
                process, failed = fixed.runner.run_case(str(godot), case, directory, "preflight" if index == 0 else "case", env=env,
                                                       observe_process_tree=True)
                row = {"name": case.name, "directory": label, "case": fixed.runner.case_dict(case), "process": process,
                    "failed": failed, "binary_before": before, "binary_after": fixed.binary_snapshot(paths),
                    "selected_environment": {k:v for k,v in env.items() if k.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}}
                report["originals"].append(row)
                try:
                    require(before == row["binary_after"] == report["binary_identity"], "Actual original-case binary changed")
                    text = process_values(process, directory / process["log"], case, fixed)
                    if index == 0:
                        values = [step_reader.strict_json(line.removeprefix("NATIVE_STEP_QUIESCENCE_CONTRACT_RESULT "))
                            for line in text.splitlines() if line.startswith("NATIVE_STEP_QUIESCENCE_CONTRACT_RESULT ")]
                        require(len(values) == 1 and type(values[0]["checks"]) is int and values[0]["checks"] == 600
                                and type(values[0]["failures"]) is int and values[0]["failures"] == 0, "Incomplete quiescence contract")
                        row["contract_readback"] = values[0]
                    else:
                        row["original_readback"] = original_reader.case_result(case.name, text, reuse.NATIVE_SHA256)
                except Exception as error:
                    row["failed"] = True; row["error"] = repr(error)
                save()
            require(len(report["originals"]) == 19 and all(r["failed"] is False for r in report["originals"]), "Original affected population incomplete or failed")
            report["comparison"] = validate_originals(report, output, qualification, fixed, step_reader)
        elif args.task == "step":
            for order, enabled in enumerate(ORDER):
                label = f"{order+1:02d}-" + ("quiescent" if enabled else "reference")
                directory = output / label; directory.mkdir(); raw = directory / "actual-quiescence.json"; execution = uuid.uuid4().hex
                case = companion(fixed.runner, args.graphical, raw, execution)
                require(fixed.runner.admit_case(budget, case, report, [case], receipt), "Full Step companion deadline does not fit")
                env = selected_environment(fixed, output, label, report["observer"], enabled)
                before = fixed.binary_snapshot(paths)
                process, failed = fixed.runner.run_case(str(godot), case, directory, "case", env=env, observe_process_tree=True)
                row = {"order": order, "quiescence_enabled": enabled, "directory": label, "execution_id": execution,
                    "raw_file": str(raw), "process": process, "failed": failed, "binary_before": before,
                    "binary_after": fixed.binary_snapshot(paths), "selected_environment": {
                        k:v for k,v in env.items() if k.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}}
                report["executions"].append(row)
                try:
                    require(not failed and raw.is_file(), "Actual Step process failed")
                    row["raw_sha256"] = sha(raw)
                    row["readback"] = reader.validate(step_reader.strict_json(raw.read_text(encoding="utf-8")), enabled, step_reader, APPLICATION)
                    row["validation"] = validate_step(report, row, output, fixed, reader, step_reader)
                except Exception as error:
                    row["failed"] = True; row["error"] = repr(error)
                save()
            report["comparison"] = validate_step_campaign(report, output, fixed, reader, step_reader)
        else:
            original = reuse.load_module(fixed.ROOT / reuse.TOOLS / "scheduler_run_original_policy_abba.py", "_006b_quiescence_original_focused")
            require(original.ROOT == fixed.ROOT and original.runner is fixed.runner, "Original focused supervisor escaped application")
            fixture_paths = ("godot/tests/test_megaflora_performance_app.gd", "godot/tests/fixtures/megaflora_performance_rest_cut.json")
            for name in fixture_paths:
                require((fixed.ROOT / name).read_bytes() == fixed.windows.git(fixed.ROOT, "show", original.BASELINE + ":" + name),
                        "Original focused fixture changed")
            case = original.foundation.select_cases(fixed.runner.discover_cases(), "megaflora")[0]
            require(case.timeout == 1200 and case.requires_display, "Original focused deadline/display changed")
            require(fixed.runner.admit_case(budget, case, report, [case], receipt), "Full original focused deadline does not fit")
            report.update(focused_case=fixed.runner.case_dict(case), original_fixture_sha256={p:sha(fixed.ROOT / p) for p in fixture_paths},
                          equal_physical_work_comparison_claimed=False, unmodified_B_pass=False)
            directory = output / "01-original-focused"; directory.mkdir()
            env = selected_environment(fixed, output, "original-focused", report["observer"], True, "owner_plus_one", True)
            before = fixed.binary_snapshot(paths)
            process, failed = fixed.runner.run_case(str(godot), case, directory, "case", env=env, observe_process_tree=True)
            row = {"directory": directory.name, "process": process, "failed": failed, "errors": [],
                "binary_before": before, "binary_after": fixed.binary_snapshot(paths),
                "selected_environment": {k:v for k,v in env.items() if k.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}}
            report["focused"] = row
            try:
                require(before == row["binary_after"] == report["binary_identity"], "Focused runtime changed")
                raw = process_values(process, directory / process["log"], case, fixed)
                row["owner_scope_trace"] = original.scope_trace(raw, APPLICATION, "owner_plus_one", process)
                row["original_mature_terminal"] = original.original.validate_mature_terminal(raw, process, APPLICATION)
            except Exception as error:
                row["failed"] = True; row["errors"].append(repr(error))
            save()
        with fixed.windows.metadata_budget():
            require(reuse.authenticate(qualification, fixed, args.producer_root, args.native_candidate, APPLICATION) == report["reuse"],
                    "Exact source/compiled-input reuse changed")
            require(fixed.binary_snapshot(paths) == report["binary_identity"] and observer_identity() == report["observer"],
                    "Actual application binary or separate observer changed")
        require(budget.remaining() >= budget.terminal_reserve, "Terminal evidence reserve exhausted")
        require(args.task != "focused" or report["focused"]["failed"] is False, "Original focused route failed naturally or readback refused")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"; report["errors"].append(repr(error))
    report["seconds"] = time.monotonic()-started; save()
    print(json.dumps({"status": report["status"], "task": args.task, "graphical": args.graphical, "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
