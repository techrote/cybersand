"""Original Workbench save/reopen custody for the complete Godot population.

The two named pairs retain the dedicated Workbench assertions and verifier.
Direct Godot execution preserves its externally witnessed process ID;
the existing bounded owner supplies process-group/Job retirement.
"""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import bounded_campaign_process as bounded
import execution_policy

SEED = "test_workbench_maintenance_preferences_seed"
REOPEN = "test_workbench_maintenance_preferences_restart"
CANVAS_SEED = "test_workbench_canvas"
CANVAS_REOPEN = "test_workbench_canvas_reopen"
PAIRS = ((SEED, REOPEN), (CANVAS_SEED, CANVAS_REOPEN))
NAMES = frozenset(name for pair in PAIRS for name in pair)
CONTEXT_ENV = "WB_RESTART_CONTEXT_DIR"
APPLICATION = "Cyber Sand Reference Sandbox"
DETAILS = {
    SEED: ("preferences-restart", "preferences-seed", "WB_PREFERENCES_RESTART ", "preferences-restart.json"),
    REOPEN: ("preferences-restart", "preferences-reopen", "WB_PREFERENCES_RESTART ", "preferences-restart.json"),
    CANVAS_SEED: ("canvas-restart", "canvas-save-load", "WORKBENCH_CANVAS ", None),
    CANVAS_REOPEN: ("canvas-restart", "canvas-reopen", "WB_CANVAS_REOPEN ", "canvas-reopen.json"),
}
SOURCE_INPUTS = ("tools/ci/_workbench_maintenance_context.py",
                 "tools/ci/bounded_campaign_process.py",
                 "tools/wb_ergonomics/common.py",
                 "tools/wb_ergonomics/qualification_maintenance.py")
ROOT = Path(__file__).resolve().parents[2]


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def strict_pairs(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate preference evidence key")
        result[key] = value
    return result


def reject_constant(value):
    raise ValueError("Nonfinite preference evidence: " + value)


def parse(raw):
    return json.loads(raw, object_pairs_hook=strict_pairs, parse_constant=reject_constant)


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def phase(name):
    require(name in NAMES, "Unregistered Workbench restart phase")
    return DETAILS[name][1]


def is_seed(name):
    return name in (SEED, CANVAS_SEED)


def context_parts(name):
    return ("architecture-context", "workbench", DETAILS[name][0])


def arguments(name, context, writer=None):
    result = ["--", "--wb-evidence=" + str(context / phase(name))]
    if name in (SEED, REOPEN):
        result.append("--wb-preferences-phase=" + ("seed" if name == SEED else "reopen"))
    if not is_seed(name):
        writer = writer or {}
        pid = str(writer.get("process", {}).get("pid", 0))
        sha = writer.get("restart_input", {}).get("sha256", "")
        if name == REOPEN:
            result += ["--wb-preferences-writer-pid=" + pid, "--wb-preferences-sha256=" + sha]
        else:
            result += ["--wb-writer-pid=" + pid, "--wb-saved-sha256=" + sha]
    return result


def saved_writer(name, context):
    seed = SEED if name in (SEED, REOPEN) else CANVAS_SEED
    try:
        value = parse((context / phase(seed) / "record.json").read_bytes())
        require(isinstance(value, dict), "Malformed original writer record")
        return value
    except (OSError, ValueError, TypeError):
        # Failed producers still execute their original consumer with invalid
        # witnesses. The fixture and the separate dependency verdict both fail.
        return {}


def summary(record, output, context):
    raw = (output / record["log"]).read_bytes()
    require(digest(output / record["log"]) == record["log_sha256"], "Changed restart process log")
    marker, receipt = DETAILS[record["name"]][2:]
    payloads = [line[len(marker):] for line in raw.decode("utf-8").splitlines() if line.startswith(marker)]
    require(len(payloads) == 1, "Missing or duplicated original restart footer")
    if record["name"] == CANVAS_SEED:
        match = re.fullmatch(r"(\d+) checks, (\d+) failures", payloads[0])
        require(match is not None, "Malformed original canvas writer footer")
        result = {"checks": int(match[1]), "failures": int(match[2])}
    else:
        result = parse(payloads[0])
        require(isinstance(result, dict), "Malformed original restart result")
        require(result.get("graphical") is True, "Original restart fixture ran headlessly")
        require(result == parse((context / phase(record["name"]) / receipt).read_bytes()),
                "Original restart footer and fixture receipt differ")
        require(result.get("process_id") == record["pid"],
                "Fixture PID is not the externally owned Godot PID")
    require(type(result.get("checks")) is int and result["checks"] > 0
            and type(result.get("failures")) is int and result["failures"] == 0
            and not result.get("errors"), "Original restart phase reported incomplete checks")
    return result


def verify_owner(owner, record, platform):
    require(isinstance(owner, dict) and isinstance(record, dict), "Malformed restart ownership record")
    require(platform in ("linux", "win32"), "Unknown restart qualification platform")
    require(type(record.get("pid")) is int and record["pid"] > 0
            and type(owner.get("returncode")) is int
            and owner.get("schema") == "gen006-campaign-process-owner-v1"
            and owner.get("command") == record["command"] and owner.get("pid") == record["pid"]
            and owner.get("timeout_seconds") == record["timeout_seconds"]
            and owner.get("process_created") is True and owner.get("retired") is True
            and owner.get("status") == "retired" and owner.get("returncode") == 0
            and owner.get("timed_out") is False and owner.get("parent_left_descendants") is False
            and not owner.get("original_error") and not owner.get("retirement_error"),
            "Preference process did not finish naturally with proven retirement")
    proof = owner.get("retirement_proof", {})
    require(isinstance(proof, dict), "Malformed restart retirement proof")
    require(proof.get("complete") is True, "Preference process retirement is unproven")
    if platform == "win32":
        retained = proof.get("retained_job_pids")
        lifetime = proof.get("job_lifetime_processes")
        require(owner.get("method") == "suspended-windows-process-job"
                and proof.get("scope") == "exact retained Windows process handles"
                and proof.get("stable_lifetime_count") is True
                and type(lifetime) is int and lifetime > 0
                and isinstance(retained, list) and len(retained) == lifetime
                and all(type(pid) is int and pid > 0 for pid in retained)
                and len(set(retained)) == lifetime and record["pid"] in retained
                and proof.get("unassigned_direct_child") is None,
                "Preference phase lacks its exact Windows process handle")
    else:
        require(owner.get("method") == "owned-linux-process-group"
                and proof.get("scope") == "cooperating Linux process group",
                "Preference phase lacks its original Linux process owner")


def original_verifier(context, name):
    seed, reopen = PAIRS[0] if name in PAIRS[0] else PAIRS[1]
    method = "verify_preferences_restart" if seed == SEED else "verify_canvas_restart"
    # Keep the unchanged verifier's ordinary import layout in its own process.
    program = (
        "import json,sys; from pathlib import Path; "
        "sys.path.insert(0,sys.argv[1]); import qualification_maintenance as q; "
        "root=Path(sys.argv[2]); "
        "writer=json.loads((root/sys.argv[4]/'record.json').read_bytes()); "
        "reader=json.loads((root/sys.argv[5]/'record.json').read_bytes()); "
        "getattr(q,sys.argv[3])(writer,reader,root); "
        "print('ORIGINAL_WORKBENCH_RESTART_VERIFIED')"
    )
    result = subprocess.run([sys.executable, "-c", program, str(ROOT / "tools/wb_ergonomics"),
                             str(context), method, phase(seed), phase(reopen)],
                            cwd=ROOT, env={**os.environ, "PYTHONDONTWRITEBYTECODE": "1"},
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=execution_policy.watchdog_seconds("operation_seconds"), check=False)
    require(result.returncode == 0, "Original Workbench restart verifier failed: "
            + result.stdout.decode("utf-8", errors="replace")[-4000:])
    return result.stdout


def run_case(runner, godot, case, output, role, *, env=None, failed_context_producers=()):
    output = output.resolve()
    context = output.joinpath(*context_parts(case.name))
    process_env = dict(os.environ if env is None else env)
    require(process_env.get(CONTEXT_ENV) == str(context), "Missing exact isolated preference context")
    userdata = output / "architecture-context/userdata" / ("workbench-" + DETAILS[case.name][0])
    profile_keys = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")
    require(all(key in process_env and Path(process_env[key]).resolve().is_relative_to(userdata.resolve())
                for key in profile_keys), "Restart did not receive its complete isolated profile")
    location = context / phase(case.name)
    location.mkdir(exist_ok=False)
    command = runner.case_command(godot, case, restart_context=True)
    command += arguments(case.name, context, saved_writer(case.name, context) if not is_seed(case.name) else None)
    if case.name in (CANVAS_SEED, CANVAS_REOPEN):
        process_env["CYBERSAND_WORKBENCH_TEST_NAME"] = "canvas-regression"
        process_env["CYBERSAND_WORKBENCH_REOPEN"] = "0" if is_seed(case.name) else "1"
    log = output / (case.name + ".log")
    owner_path = location / "process-owner.json"
    began = time.monotonic()
    owner = {}
    error = None
    try:
        with log.open("wb") as stream:
            bounded.run_campaign(command, cwd=runner.ROOT, timeout=case.timeout, record_path=owner_path,
                                 env=process_env, stdout=stream, stderr=subprocess.STDOUT)
    except (OSError, ValueError, subprocess.SubprocessError, bounded.CampaignRetirementError) as caught:
        error = f"{type(caught).__name__}: {caught}"
    if owner_path.is_file():
        owner = parse(owner_path.read_bytes())
    text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
    print(text, end="", flush=True)
    timed_out = owner.get("timed_out", False)
    code = owner.get("returncode")
    diagnostic = runner.case_diagnostic_error(case.name, text, code)
    skipped = [line for line in text.splitlines() if re.search(r"\bskipped\b|^\s*SKIP\b", line, re.I)]
    elapsed = round(time.monotonic() - began, 3)
    record = {
        "name": case.name, "role": role, "execution_policy": execution_policy.identity(),
        "natural_completion": code is not None and not timed_out,
        "resources": {"available": False, "scope": "direct owned preference process"},
        "user_environment": {key: process_env[key] for key in profile_keys},
        "status": "failed", "seconds": elapsed, "monotonic_seconds": elapsed, "diagnostic_seconds": 0.0,
        "timeout_seconds": case.timeout, "timeout_kind": "case_deadline" if timed_out else None,
        "returncode": code, "diagnostic_error": diagnostic, "launch_error": error,
        "capture_error": None, "skip_messages": skipped, "requires_display": case.requires_display,
        "command": command, "log": log.name, "log_sha256": digest(log) if log.is_file() else None,
        "pid": owner.get("pid"), "timeout_diagnostics": None, "timeout_diagnostic_error": None,
        "executable_sha256": digest(command[0]) if Path(command[0]).is_file() else None,
        "last_progress": runner.diagnostics.last_progress(text), "last_heartbeat": runner.diagnostics.last_progress(text),
        "diagnostics": None, "process_owner": owner_path.relative_to(output).as_posix(),
        "process_owner_sha256": digest(owner_path) if owner_path.is_file() else None,
    }
    row = {"passed": False, "process": {"pid": record["pid"], "argv": command}}

    try:
        require(not error and not diagnostic and not skipped and not failed_context_producers,
                "Original preference phase or its producer failed")
        verify_owner(owner, record, sys.platform)
        row["summary"] = summary(record, output, context)
        if is_seed(case.name):
            user = (Path(process_env["APPDATA"]) / "Godot/app_userdata" if sys.platform == "win32"
                    else Path(process_env["XDG_DATA_HOME"]) / "godot/app_userdata") / APPLICATION
            relative = "workbench-interface-v1.json" if case.name == SEED else "workbench/setup-canvas-regression.json"
            filename = "saved-preferences.json" if case.name == SEED else "saved-start.json"
            source = user / relative
            require(source.resolve().is_relative_to(output) and not source.is_symlink(),
                    "Preference input escaped its original private profile")
            saved = location / filename
            with saved.open("xb") as stream:
                stream.write(source.read_bytes())
            require(digest(saved) == digest(source), "Closed restart bytes changed before custody")
            if case.name == SEED:
                require(digest(saved) == row["summary"]["settings_file_sha256"], "Preference file differs from writer receipt")
            row["restart_input"] = {"relative_path": relative,
                "evidence_path": phase(case.name) + "/" + filename,
                "bytes": saved.stat().st_size, "sha256": digest(saved), "user_data_dir": str(user)}
        row["passed"] = True
        write(location / "record.json", row)
        if not is_seed(case.name):
            (context / "original-verifier.log").write_bytes(original_verifier(context, case.name))
        record["status"] = "passed"
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as caught:
        row["passed"] = False
        record["preference_context_error"] = f"{type(caught).__name__}: {caught}"
    write(location / "record.json", row)
    if failed_context_producers:
        record["failed_context_producers"] = list(failed_context_producers)
    runner.execution_telemetry.record_case(output, record, text, root=runner.ROOT)
    write(location / "original-process.json", record)
    return record, record["status"] != "passed"


def verify_pairs(output, records, platform):
    for pair in PAIRS:
        selected = {row["name"]: row for row in records if row.get("name") in pair}
        if not selected:
            continue
        require(set(selected) == set(pair), "Incomplete original Workbench restart pair")
        context = output.joinpath(*context_parts(pair[0]))
        for name in pair:
            record = selected[name]
            location = context / phase(name)
            require(parse((location / "original-process.json").read_bytes()) == record,
                    "Restart custody differs from its original shard process")
            require(digest(location / "process-owner.json") == record["process_owner_sha256"],
                    "Restart process-owner receipt changed")
            verify_owner(parse((location / "process-owner.json").read_bytes()), record, platform)
            row = parse((location / "record.json").read_bytes())
            require(row.get("passed") is True
                    and row.get("process") == {"pid": record["pid"], "argv": record["command"]}
                    and row.get("summary") == summary(record, output, context),
                    "Restart custody is not bound to its original process and footer")
        original_verifier(context, pair[0])
