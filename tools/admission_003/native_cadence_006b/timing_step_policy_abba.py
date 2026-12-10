#!/usr/bin/env python3
"""Separate Windows paused-Step ABBA with genuine frozen application custody.

Each process performs 64 unchanged Wall and 64 material-changing Water Steps.
The external observer reuses the original supervisor, strict Step reader and
application owner-scope trace reader. No native build or original-case mutation
is performed. UI acknowledgement remains an observed interval, not GPU timing.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PureWindowsPath
import platform
import re
import subprocess
import sys
import time
import uuid

import timing_application_wpr as application

ROOT = Path(__file__).resolve().parents[3]
TOOLS = "tools/admission_003/native_cadence_006b"
PROBE = "godot/tests/probe_native_cadence_step_boundaries.gd"
WORKER = "godot/tests/support/native_cadence_step_worker.gd"
READER = TOOLS + "/scheduler_read_step_boundaries.py"
SCOPE_READER = TOOLS + "/scheduler_run_original_policy_abba.py"
ASSIGNMENTS = ("reference", "candidate", "candidate", "reference")
SELECTORS = {"reference": ("published_poll", "normal"),
             "candidate": ("interruptible_remaining_deadline", "owner_plus_one")}
require, digest, load = application.require, application.digest, application.load


def module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec); spec.loader.exec_module(result)
    return result


def helpers(root):
    fixed = application.application_tools(root)
    scope = module(fixed.ROOT / SCOPE_READER, "_006b_step_original_scope_reader")
    require(scope.ROOT == fixed.ROOT and scope.runner is fixed.runner and scope.windows is fixed.windows,
            "Original scope imports escaped the frozen application")
    step = module(ROOT / READER, "_006b_step_strict_observer_reader")
    identities = application.application_tool_identity(fixed)
    for path in (fixed.ROOT / SCOPE_READER, fixed.ROOT / TOOLS / "read_production_policy.py",
                 fixed.ROOT / TOOLS / "run_production_policy_abba.py"):
        identities[path.relative_to(fixed.ROOT).as_posix()] = digest(path)
    return fixed, scope, step, identities


def observer_identity():
    names = (PROBE, WORKER, READER, TOOLS + "/timing_step_policy_abba.py",
             TOOLS + "/timing_application_wpr.py", TOOLS + "/timing_wpr.py",
             TOOLS + "/read_timing_specimen.py")
    def git(*args): return subprocess.check_output(["git", "-C", str(ROOT), *args]).decode().strip()
    files = {}
    for name in names:
        original = subprocess.check_output(["git", "-C", str(ROOT), "show", "HEAD:" + name])
        require(hashlib.sha256(original).hexdigest() == digest(ROOT / name), "Uncommitted Step observer: " + name)
        files[name] = digest(ROOT / name)
    return {"commit": git("rev-parse", "HEAD"), "tree": git("rev-parse", "HEAD^{tree}"),
            "root": str(ROOT), "files": files,
            "scope": "Separate observer checkout; application and genuine producer remain frozen"}


def case(runner, graphical, raw, execution, probe, worker):
    driver = ("--rendering-driver", "opengl3_angle") if graphical else ()
    return runner.Case("test_native_cadence_step_boundaries", (*driver, "--script", str(probe), "--",
        "--006b-step-worker=" + str(worker), "--006b-step-count=64", "--006b-workers=1", "--006b-render-hz=60",
        "--006b-output=" + str(raw), "--006b-execution=" + execution, "--006b-arm=observation"),
        240, 20.0, graphical)


def check_binary_join(report):
    binaries, runtime, engine = report["binary_identity"], report["runtime"], report["engine"]
    require(set(binaries) == {"godot_launcher", "godot_engine", "native", "rapier"}, "Incomplete runtime table")
    require(runtime["runtime_source_commit"] == runtime["runtime_build_commit"] == report["source"]["commit"],
            "Genuine producer source differs from clean application")
    expected = {"godot_launcher": engine["console_sha256"], "godot_engine": engine["runtime_sha256"],
                "native": runtime["cybersand_runtime"]["sha256"], "rapier": runtime["rapier_runtime"]["sha256"]}
    for name, sha in expected.items():
        require(type(binaries[name]["bytes"]) is int and binaries[name]["bytes"] > 0
                and binaries[name]["sha256"] == sha and PureWindowsPath(binaries[name]["path"]).is_absolute(),
                "Actual binary differs from authenticated producer/engine: " + name)
    require(binaries["native"]["bytes"] == runtime["cybersand_runtime"]["size"]
            and binaries["rapier"]["bytes"] == runtime["rapier_runtime"]["size"], "Native producer size differs")


def phase_scope_join(document, readback, scopes, scope_reader):
    """Join measured phase accounts to the already-validated actual lifetime."""
    results = []
    raw_scopes = scopes["raw_rows"]
    previous_phase_end = 0
    for phase, derived in zip(document["phases"], readback["phases"]):
        cpu = derived["owner_cpu_accounting"]
        require(cpu["available"] is True and cpu["observed_owner_policy"]["available"] is True,
                "Actual Step owner CPU/policy witness unavailable")
        first = phase["initial_physical"]["owner_cpu_before"]
        last = phase["final_physical"]["owner_cpu_after"]
        require(first["observed_godot_usec"] >= previous_phase_end,
                "Step phase observation windows overlap or regress")
        previous_phase_end = last["observed_godot_usec"]
        matches = [s for s in scopes["scopes"] if s["process_id"] == cpu["process_id"]
            and s["thread_id"] == cpu["thread_id"]
            and s["entry_accounting"]["observed_godot_usec"] <= first["observed_godot_usec"]
            and s["finished_accounting"]["observed_godot_usec"] >= last["observed_godot_usec"]]
        require(len(matches) == 1, "Step phase has no unique authenticated owner lifetime")
        selected = matches[0]
        edges = {r["event"]: r for r in raw_scopes if r["worker_instance_id"] == selected["worker_instance_id"]
                 and r["policy"]["loop_scope_serial"] == selected["loop_scope_serial"]
                 and r["accounting"]["process_id"] == selected["process_id"]
                 and r["accounting"]["thread_id"] == selected["thread_id"]}
        require(set(edges) == {"entered", "finished"}, "Step owner lifetime edges differ")
        accounts = [phase["initial_physical"]["owner_cpu_after"], phase["final_physical"]["owner_cpu_before"]]
        clock = scope_reader.clock_reader.read_thread_clock(accounts, "Windows",
            phase["rows"][0]["request_usec"], phase["rows"][-1]["ui_ack_upper_observed_usec"])
        require(clock["available"] is True, "Step request/ack clock coverage unavailable")
        scope_clock = selected["paired_scope_clock"]
        require(clock["frequency"] == scope_clock["frequency"]
                and max(clock["godot_qpc_origin_bounds"][0], scope_clock["godot_qpc_origin_bounds"][0])
                <= min(clock["godot_qpc_origin_bounds"][1], scope_clock["godot_qpc_origin_bounds"][1]),
                "Step and lifetime observations disagree on actual clock origin")
        policy = scope_reader.owner_reader.read(edges["entered"]["policy"], edges["finished"]["policy"],
                                                "Windows", accounts, clock)
        observed = cpu["observed_owner_policy"]
        require(policy["observed_policy"] == {k: observed[k] for k in policy["observed_policy"]},
                "Phase owner policy differs from lifetime coverage")
        results.append({"fixture": phase["fixture"], "worker_instance_id": selected["worker_instance_id"],
            "loop_scope_serial": selected["loop_scope_serial"], "process_id": cpu["process_id"],
            "thread_id": cpu["thread_id"], "request_to_ack_clock": clock, "owner_policy": policy,
            "scope": "Actual owner lifetime and conservative QPC coverage of first request through final observed ACK; no GPU completion claim"})
    return results


def validate_row(report, row, evidence, fixed, scope_reader, step_reader):
    expected_order = row["order"]
    require(type(expected_order) is int and 0 <= expected_order < 4, "Invalid ABBA order")
    assigned = ASSIGNMENTS[expected_order]; mode, owner = SELECTORS[assigned]
    directory = f"{expected_order + 1:02d}-{assigned}"
    require(row["assigned_arm"] == assigned and row["directory"] == directory, "ABBA assignment differs")
    require(type(row["execution_id"]) is str and re.fullmatch(r"[a-f0-9]{32}", row["execution_id"]), "Invalid execution identity")
    require(row["binary_before"] == row["binary_after"] == report["binary_identity"], "Actual runtime changed")
    process = row["process"]
    require(row["failed"] is False and process["status"] == "passed" and type(process["returncode"]) is int
            and process["returncode"] == 0 and process["natural_completion"] is True
            and process["diagnostic_error"] is False and process["timeout_diagnostics"] is None
            and process["timeout_diagnostic_error"] is None, "Original supervised Step process failed")
    environment = row["selected_environment"]
    expected_env = {"CYBERSAND_NATIVE_CADENCE_MODE": mode, "CYBERSAND_NATIVE_OWNER_POLICY": owner,
        "CYBERSAND_NATIVE_OWNER_POLICY_TRACE": "1", "CYBERSAND_CI_WATCHDOG_SCALE": "1",
        "CYBERSAND_SOURCE_REVISION": report["source"]["commit"],
        "CYBERSAND_006B_OBSERVER_SOURCE": report["observer"]["commit"]}
    require(all(environment.get(k) == v for k, v in expected_env.items()), "Actual launch selector/source differs")
    declared = PureWindowsPath(report["evidence_root"]) / directory / "actual-step-boundaries.json"
    require(PureWindowsPath(row["raw_file"]) == declared, "Step raw path escaped assigned directory")
    probe = PureWindowsPath(report["observer"]["root"]) / PROBE
    worker = PureWindowsPath(report["observer"]["root"]) / WORKER
    expected_case = case(fixed.runner, report["graphical"], str(declared), row["execution_id"], str(probe), str(worker))
    command = fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"], expected_case, platform="win32")
    command[command.index("--path") + 1] = report["project_path"]
    require(process["command"] == command and process["timeout_seconds"] == 240
            and process["requires_display"] is report["graphical"]
            and process["execution_policy"]["scale"] == 1.0, "Original Step command/watchdog changed")
    require(PureWindowsPath(process["log"]).name == process["log"], "Step log escaped execution directory")
    log = evidence / directory / process["log"]
    require(digest(log) == row["log_sha256"] == process["log_sha256"], "Step log changed")
    text = log.read_text(encoding="utf-8", errors="strict")
    require(not fixed.runner.case_diagnostic_error(expected_case.name, text, process["returncode"])
            and not re.search(r"\bSKIP(?:PED)?\b", text, re.IGNORECASE), "Original diagnostic policy rejected Step log")
    require("Godot Engine v4.7.stable.official.5b4e0cb0f" in text, "Actual engine banner absent")
    engine = process["engine_process"]
    require(fixed.runner.restart_context.engine_pid(process) == engine["pid"] and engine["available"] is True
            and engine["errors"] == [] and engine["executable"] == report["binary_identity"]["godot_engine"]["path"]
            and engine["launcher_executable"] == report["binary_identity"]["godot_launcher"]["path"]
            and engine["parent_pid"] == engine["launcher_pid"] == process["pid"]
            and type(engine["start_id"]) is int and type(engine["launcher_start_id"]) is int
            and 0 < engine["launcher_start_id"] <= engine["start_id"], "Actual engine-child lifetime differs")
    raw = evidence / directory / "actual-step-boundaries.json"
    require(digest(raw) == row["raw_sha256"], "Step raw bytes changed")
    document = step_reader.strict_json(raw.read_text(encoding="utf-8"))
    readback = step_reader.validate(document, report["source"]["commit"])
    require(readback == row["readback"] and readback["execution_id"] == row["execution_id"]
            and readback["requested_arm"] == "observation" and readback["mode"] == mode
            and readback["observer_source_revision"] == report["observer"]["commit"], "Step raw/observer/assignment join changed")
    require(readback["probe_sha256"] == report["observer"]["files"][PROBE]
            and readback["worker_observer_sha256"] == report["observer"]["files"][WORKER], "Actual external observer bytes differ")
    require(document["steps_per_phase_requested"] == 64 and document["workers_requested"] == 1
            and document["render_hz"] == 60 and document["platform"] == "Windows"
            and document["display_server"] == ("Windows" if report["graphical"] else "headless"), "Step work/display recipe differs")
    terminal = [step_reader.strict_json(line.removeprefix("NATIVE_CADENCE_STEP_BOUNDARIES_RESULT "))
                for line in text.splitlines() if line.startswith("NATIVE_CADENCE_STEP_BOUNDARIES_RESULT ")]
    require(terminal == [{"checks": document["checks"], "failures": [], "phases": 2,
                         "steps_per_phase_requested": 64, "output": row["raw_file"]}], "Step terminal/JSON population differs")
    scopes = scope_reader.scope_trace(text, report["source"]["commit"], owner, process)
    require(scopes == row["owner_scope_trace"], "Original lifetime trace readback changed")
    joined = phase_scope_join(document, readback, scopes, scope_reader)
    require(joined == row["phase_policy_joins"], "Actual phase policy/lifetime join changed")
    return {"readback": readback, "phase_policy_joins": joined,
            "actual_process_identity": [engine["pid"], engine["start_id"]],
            "process_tree_resources": process.get("process_tree_resources"),
            "process_cpu_scope": "Original whole-process observation including startup and per-Step image-hash observer work"}


def validate_campaign(report, evidence, fixed, scope_reader, step_reader):
    require(report["schema"] == "cybersand.006b.paused-step-policy-abba.v1" and type(report["graphical"]) is bool,
            "Unknown Step campaign")
    require(report["plan"] == {"order": list(ASSIGNMENTS), "steps_per_phase": 64, "phases": ["wall", "falling_water"],
                               "workers": 1, "render_hz": 60, "per_process_watchdog_seconds": 240}, "Step plan changed")
    check_binary_join(report)
    require(len(report["executions"]) == 4 and [r["order"] for r in report["executions"]] == list(range(4)), "Incomplete Step ABBA")
    rows = [validate_row(report, row, evidence, fixed, scope_reader, step_reader) for row in report["executions"]]
    require(len({r["execution_id"] for r in report["executions"]}) == 4
            and len({tuple(r["actual_process_identity"]) for r in rows}) == 4, "ABBA reused an application lifetime")
    require(len({r["readback"]["actual_work_identity_sha256"] for r in rows}) == 1, "Actual Step image/physical/native work differs")
    contexts = {(join["owner_policy"]["observed_policy"]["process_priority_class"],
                 join["owner_policy"]["observed_policy"]["dynamic_boost_disabled"])
                for row in rows for join in row["phase_policy_joins"]}
    require(len(contexts) == 1, "Process class or boost context changed across Step ABBA")
    return {"status": "passed", "actual_steps": 512, "same_physical_image_and_native_work": True,
            "actual_work_identity_sha256": rows[0]["readback"]["actual_work_identity_sha256"],
            "actual_process_identities": [r["actual_process_identity"] for r in rows],
            "process_class_and_boost": list(next(iter(contexts))), "executions": rows,
            "production_selection": False, "original_mature_qualification": False,
            "scope": "Separate paused-Step ABBA; request/native/publication/ACK boundaries retain strict original reader semantics"}


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--application-root", type=Path, required=True)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--native-candidate", type=Path)
    p.add_argument("--godot-archive", type=Path)
    p.add_argument("--graphical", action="store_true")
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--replay", type=Path, help="Recompute retained campaign value joins; ZIP/Git custody remains separately verified")
    args = p.parse_args(argv)
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    fixed, scope, step, helper_identity = helpers(args.application_root)
    if args.replay:
        original = load(args.replay)
        require(original.get("status") == "passed" and original.get("errors") == [],
                "Replay requires a successful terminal campaign with no recorded errors")
        require(original["source"]["commit"] == args.expected_source and original["application_tools"] == helper_identity,
                "Replay helper/source differs from frozen application")
        result = validate_campaign(original, args.replay.resolve().parent, fixed, scope, step)
        require(result == original.get("comparison"), "Retained comparison differs from independently recomputed campaign")
        fixed.runner.write_json(output / "step-policy-replay.json", result)
        return 0
    require(sys.platform == "win32" and args.native_candidate and args.godot_archive, "Actual Windows and genuine producer inputs required")
    report = {"schema": "cybersand.006b.paused-step-policy-abba.v1", "status": "running", "graphical": args.graphical,
        "plan": {"order": list(ASSIGNMENTS), "steps_per_phase": 64, "phases": ["wall", "falling_water"],
                 "workers": 1, "render_hz": 60, "per_process_watchdog_seconds": 240},
        "host": {"hostname": platform.node(), "platform": platform.platform(), "cpu_count": os.cpu_count()},
        "evidence_root": str(output), "project_path": str(fixed.ROOT / "godot"), "application_tools": helper_identity,
        "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "executions": [], "errors": [], "production_selection": False, "original_mature_qualification": False,
        "original_33_check_step_qualification": False, "scope_trace_enabled_in_both_arms": True}
    receipt = output / "step-policy-campaign.json"
    def save(): fixed.runner.write_json(receipt, report)
    save(); started = time.monotonic()
    try:
        with fixed.windows.metadata_budget():
            report["observer"] = observer_identity(); report["source"] = fixed.source_identity(args.expected_source)
            report["runtime"] = fixed.windows.verify_retained_runtime(fixed.ROOT, native_candidate=args.native_candidate.resolve())
            godot, report["engine"] = fixed.windows.prepare_godot(args.godot_archive.resolve())
            paths = {"godot_launcher": godot, "godot_engine": Path(fixed.runner.restart_context.engine_executable(str(godot))),
                     "native": fixed.ROOT / fixed.windows.NATIVE, "rapier": fixed.ROOT / fixed.windows.RAPIER}
            report["binary_identity"] = fixed.binary_snapshot(paths); check_binary_join(report)
        native_sha = report["binary_identity"]["native"]["sha256"]
        import_dir = output / "00-import"; import_dir.mkdir()
        import_case = fixed.runner.Case("import", ("--editor", "--quit"), fixed.runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        environment = fixed.make_environment(output, "import", args.expected_source, native_sha, "published_poll")
        report["import"], failed = fixed.runner.run_case(str(godot), import_case, import_dir, "preflight", env=environment)
        save(); require(not failed, "Original import failed")
        for order, assigned in enumerate(ASSIGNMENTS):
            mode, owner = SELECTORS[assigned]
            label = f"{order + 1:02d}-{assigned}"; directory = output / label; directory.mkdir()
            raw = directory / "actual-step-boundaries.json"; execution = uuid.uuid4().hex
            environment = fixed.make_environment(output, label, args.expected_source, native_sha, mode)
            environment.update(CYBERSAND_NATIVE_OWNER_POLICY=owner, CYBERSAND_NATIVE_OWNER_POLICY_TRACE="1",
                               CYBERSAND_006B_OBSERVER_SOURCE=report["observer"]["commit"])
            original_case = case(fixed.runner, args.graphical, raw, execution, ROOT / PROBE, ROOT / WORKER)
            before = fixed.binary_snapshot(paths)
            require(before == report["binary_identity"], "Binary changed before Step process")
            process, failed = fixed.runner.run_case(str(godot), original_case, directory, "case", env=environment, observe_process_tree=True)
            row = {"order": order, "assigned_arm": assigned, "directory": label, "execution_id": execution,
                "raw_file": str(raw), "process": process, "failed": failed,
                "binary_before": before, "binary_after": fixed.binary_snapshot(paths),
                "selected_environment": {k:v for k,v in environment.items() if k.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}}
            report["executions"].append(row)
            try:
                log = directory / process["log"]; row["log_sha256"] = digest(log)
                text = log.read_text(encoding="utf-8", errors="strict")
                require(not failed and raw.is_file(), "Original Step process did not complete")
                row["raw_sha256"] = digest(raw); document = step.strict_json(raw.read_text(encoding="utf-8"))
                row["readback"] = step.validate(document, args.expected_source)
                row["owner_scope_trace"] = scope.scope_trace(text, args.expected_source, owner, process)
                row["phase_policy_joins"] = phase_scope_join(document, row["readback"], row["owner_scope_trace"], scope)
                row["validation"] = validate_row(report, row, output, fixed, scope, step)
            except Exception as error:
                row["failed"] = True; row["error"] = repr(error)
            save()
        with fixed.windows.metadata_budget():
            require(fixed.source_identity(args.expected_source) == report["source"], "Clean application source changed")
            require(observer_identity() == report["observer"], "External Step observer changed")
            require(fixed.binary_snapshot(paths) == report["binary_identity"], "Runtime changed after Step ABBA")
        report["comparison"] = validate_campaign(report, output, fixed, scope, step)
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"; report["errors"].append(repr(error))
    report["seconds"] = time.monotonic() - started; save()
    print(json.dumps({"status": report["status"], "processes": len(report["executions"]), "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
