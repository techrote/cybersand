#!/usr/bin/env python3
"""Separate Windows actual-World width 1..32 correctness pairs.

The frozen 02ee application and its genuine producer remain separate from this
observer. Every width executes normal/published polling and +1/remaining waits,
alternating AB/BA. These are correctness pairs, never a balanced timing claim.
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

ROOT = Path(__file__).resolve().parents[3]
TOOLS = "tools/admission_003/native_cadence_006b"
APPLICATION = "02ee99eb882890301af2946c4566ab8b64e587eb"
APPLICATION_TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
PROBE = TOOLS + "/qualification_population_probe.gd"
WORKER = TOOLS + "/qualification_population_worker.gd"
BASE_PROBE = "godot/tests/probe_native_cadence_fixed_work.gd"
BASE_WORKER = "godot/tests/support/native_cadence_fixed_worker.gd"
BASE_PROBE_SHA = "ae6a3250a1d1bc20ebb9b76d907ba05ff4b3dfa16424b03d4fd492439a8fa253"
SELECTORS = {"reference": ("published_poll", "normal"),
             "candidate": ("interruptible_remaining_deadline", "owner_plus_one")}
PLAN = {"widths": list(range(1, 33)), "fixture": "sand_water", "warmup": 120,
        "measured_ticks": 180, "order": "odd widths AB; even widths BA", "processes": 64,
        "platform": "Windows", "display_server": "headless", "per_process_watchdog_seconds": 240}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def integer(value, low=0, high=2**63-1):
    return type(value) is int and low <= value <= high


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def canonical(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()


def unique(pairs):
    out = {}
    for key, value in pairs:
        require(key not in out, "Duplicate JSON key: " + key)
        out[key] = value
    return out


def load(path):
    path = Path(path)
    require(path.stat().st_size <= 32 * 1024 * 1024, "Unbounded observation")
    def refuse(value):
        raise ValueError("Nonfinite JSON number: " + value)
    return json.loads(path.read_bytes(), object_pairs_hook=unique, parse_constant=refuse)


def application_tools(root):
    root = Path(root).resolve()
    directory = root / TOOLS
    sys.path.insert(0, str(directory))
    path = directory / "run_production_policy_abba.py"
    spec = importlib.util.spec_from_file_location("_006b_population_frozen_application", path)
    fixed = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(fixed)
    require(fixed.ROOT == root and Path(fixed.runner.__file__).resolve().parents[2] == root
            and Path(fixed.read_fixed_work.__file__).resolve().parent == directory
            and Path(fixed.read_production_policy.__file__).resolve().parent == directory,
            "Helper import escaped frozen application checkout")
    files = {path, root / BASE_PROBE, root / BASE_WORKER,
             root / "godot/tests/support/ci_execution_policy.json"}
    for module in list(sys.modules.values()):
        name = getattr(module, "__file__", None)
        if name:
            name = Path(name).resolve()
            if name.is_relative_to(root) and name.suffix == ".py":
                files.add(name)
    return fixed, {p.relative_to(root).as_posix(): digest(p) for p in sorted(files)}


def observer_identity():
    def git(*arguments):
        return subprocess.check_output(["git", "-C", str(ROOT), *arguments], timeout=180)
    files = {}
    for name in (PROBE, WORKER, TOOLS + "/qualification_population.py"):
        original = git("show", "HEAD:" + name)
        require(hashlib.sha256(original).hexdigest() == digest(ROOT / name), "Uncommitted observer: " + name)
        files[name] = digest(ROOT / name)
    return {"commit": git("rev-parse", "HEAD").decode().strip(),
            "tree": git("rev-parse", "HEAD^{tree}").decode().strip(), "root": str(ROOT), "files": files}


def assignments(width):
    require(integer(width, 1, 32), "Worker width outside full population")
    return ("reference", "candidate") if width % 2 else ("candidate", "reference")


def label(width, order, arm):
    return f"w{width:02d}-{order+1}-{arm}"


def case(runner, probe, raw, execution, width, arm):
    return runner.Case("test_native_cadence_fixed_work", ("--script", str(probe), "--",
        "--006b-output=" + str(raw), "--006b-fixture=sand_water", "--006b-workers=" + str(width),
        "--006b-ticks=180", "--006b-warmup=120", "--006b-execution=" + execution,
        "--006b-arm=" + arm), 240, 20.0, False)


def validate_sidecar(document, observation, readback, observer, helpers, fixed):
    require(type(document) is dict and set(document) == {
        "schema", "execution_id", "source_revision", "observer_source_revision", "probe_sha256",
        "worker_sha256", "base_worker_sha256", "terminal"}
        and document["schema"] == "cybersand.006b.actual-worker-population-observer.v1", "Population sidecar schema")
    require(document["execution_id"] == observation["execution_id"]
            and document["source_revision"] == observation["source_revision"] == APPLICATION
            and document["observer_source_revision"] == observer["commit"], "Population execution/source identity")
    require(document["probe_sha256"] == observer["files"][PROBE]
            and document["worker_sha256"] == observer["files"][WORKER]
            and document["base_worker_sha256"] == helpers[BASE_WORKER], "Population actual observer source differs")
    terminal, result = document["terminal"], observation["result"]
    require(type(terminal) is dict and set(terminal) == {
        "schema", "collection_count", "collection_started_usec", "collection_completed_usec", "accounting",
        "backend", "world_instance_id", "world_generation", "trace_generation", "completed_tick",
        "actual_worker_capacity", "physical_hash", "physical_hash_version", "retirement_requested", "wave", "statistics", "scope"}
        and terminal["schema"] == "cybersand.006b.actual-worker-population-terminal.v1", "Terminal owner population schema")
    require(integer(terminal["collection_count"], 1, 1) and terminal["retirement_requested"] is True
            and terminal["backend"] == "native-phased", "Population did not observe one retired native owner")
    require(type(terminal["world_instance_id"]) is str
            and re.fullmatch(r"-?[1-9][0-9]{0,19}", terminal["world_instance_id"])
            and -(2**63) <= int(terminal["world_instance_id"]) < 2**63, "Actual native World instance identity")
    require(all(integer(terminal[k], 1) for k in ("world_generation", "trace_generation", "completed_tick", "physical_hash_version"))
            and terminal["world_generation"] == result["world_generation"]
            and terminal["trace_generation"] == result["trace_generation"]
            and terminal["completed_tick"] == result["actual_last_tick"] == result["target_tick"]
            and terminal["physical_hash"] == result["physical_hash_after_last_tick"]
            and terminal["physical_hash_version"] == result["physical_hash_version"], "Terminal actual physical/generation join")
    width = observation["workers_requested"]
    require(integer(terminal["actual_worker_capacity"], 1, 32) and terminal["actual_worker_capacity"] == width,
            "Configured World capacity differs from requested worker width")
    end, account = result["thread_accounting_end"], terminal["accounting"]
    require(type(account) is dict and set(account) == set(end)
            and all(type(account[k]) is type(end[k]) for k in end)
            and account["schema"] == "cybersand.native-owner-thread-accounting.v3"
            and account["valid"] is True, "Terminal actual owner accounting schema")
    stable = {"schema", "valid", "cycles_valid", "effective_accounting_resolution_known", "thread_id", "process_id", "method"}
    require(all(account[k] == end[k] for k in stable), "Population was collected by a different owner")
    require(all(integer(account[k]) for k in ("cpu_nanoseconds", "cycles", "observed_godot_usec"))
            and account["cpu_nanoseconds"] >= end["cpu_nanoseconds"] and account["cycles"] >= end["cycles"],
            "Terminal owner CPU counters regressed")
    require(integer(terminal["collection_started_usec"], end["observed_godot_usec"])
            and integer(terminal["collection_completed_usec"], terminal["collection_started_usec"])
            and terminal["collection_started_usec"] <= account["clock_godot_usec"]
            <= account["observed_godot_usec"] <= terminal["collection_completed_usec"], "Terminal collection timing bounds")
    fixed.read_production_policy.read_account_policy([end, account], "Windows")
    clock = fixed.read_fixed_work.read_thread_clock([end, account], "Windows",
        terminal["collection_started_usec"], terminal["collection_completed_usec"])
    previous = readback["native_clock_join"]
    require(clock["available"] is True and clock["frequency"] == previous["frequency"]
            and max(clock["godot_qpc_origin_bounds"][0], previous["godot_qpc_origin_bounds"][0])
            <= min(clock["godot_qpc_origin_bounds"][1], previous["godot_qpc_origin_bounds"][1]),
            "Terminal and fixed-work clocks have different origins")
    wave, statistics = terminal["wave"], terminal["statistics"]
    require(type(wave) is dict and wave.get("healthy") is True and wave.get("enabled") is True
            and integer(wave.get("completed_tick"), 1) and wave["completed_tick"] == terminal["completed_tick"]
            and integer(wave.get("workers_requested"), 1, 32) and wave["workers_requested"] == width,
            "Actual Wave health/tick/configuration join")
    require(all(integer(wave.get(k)) for k in ("workers_observed", "maximum_participants", "ticks", "rounds", "last_tasks", "last_solved_chunks"))
            and wave["workers_observed"] <= width and wave["maximum_participants"] <= width
            and wave["ticks"] == terminal["completed_tick"]
            and type(wave.get("water_quantity")) is str and re.fullmatch(r"0|[1-9][0-9]*", wave["water_quantity"]),
            "Actual Wave work/participation diagnostics")
    completion = wave.get("task_completion")
    require(type(completion) is dict and set(completion) == {"schema", "mode", "completed_dispatches", "completed_tasks"}
            and completion["schema"] == "PUBPRES-TASK-COMPLETION-V1" and completion["mode"] in ("actual_tasks", "all_workers")
            and all(integer(completion[k]) for k in ("completed_dispatches", "completed_tasks")), "Actual native pool completion diagnostics")
    require(type(statistics) is dict and set(statistics) == {
        "ok", "completed_tick", "limits", "values", "phase_jobs_last_tick", "scope", "unavailable"}
        and statistics["ok"] is True and integer(statistics["completed_tick"], 1)
        and statistics["completed_tick"] == terminal["completed_tick"], "Actual native statistics completed-tick join")
    values = statistics["values"]
    require(type(values) is dict and set(values) == {
        "resident_chunks", "active_chunks", "resident_cell_bytes", "active_blocks_after", "visited_cells", "moved_cells",
        "scheduled_cores", "worker_threads_observed", "chunk_allocations", "temperature_field_allocations", "deferred_events_processed"}
        and all(integer(v) for v in values.values()) and values["worker_threads_observed"] == wave["workers_observed"],
        "Independent native adapter participation/work join")
    phases = statistics["phase_jobs_last_tick"]
    require(type(phases) is list and len(phases) == 4 and all(integer(v) for v in phases), "Original four-phase task population")
    require(type(statistics["limits"]) is dict and set(statistics["limits"]) == {
        "maximum_chunks", "active_chunks", "active_cores", "deferred_events", "maximum_explosion_radius"}
        and all(integer(v) for v in statistics["limits"].values()), "Native configured limits")
    require(statistics["scope"] == "completed native tick counts and current storage; worker_threads_observed is maximum distinct task-claiming participants in one dispatch, not utilization"
            and statistics["unavailable"] == ["total heap allocations", "per-worker utilization", "per-worker time share",
                "pending queue occupancy/high-water", "per-cell sleeping status"], "Original native statistics observation scope changed")
    physical = {"fixed_work": readback["identity"], "actual_worker_capacity": width,
        "completed_tick": terminal["completed_tick"], "water_quantity": wave["water_quantity"],
        "wave_work": {k: wave[k] for k in ("ticks", "rounds", "last_tasks", "last_solved_chunks")},
        "task_completion": completion, "phase_jobs_last_tick": phases,
        "terminal_statistics": {k: v for k, v in values.items() if k != "worker_threads_observed"}}
    participation = {"workers_observed": wave["workers_observed"], "maximum_participants": wave["maximum_participants"]}
    return {"actual_worker_capacity": width, "world_instance_id": terminal["world_instance_id"],
        "process_id": account["process_id"], "thread_id": account["thread_id"], "physical_work": physical,
        "physical_work_identity_sha256": canonical(physical), "observed_participation": participation,
        "terminal_clock_join": clock,
        "collection_usec": terminal["collection_completed_usec"]-terminal["collection_started_usec"],
        "scope": "Terminal owner observations; configured capacity and actual task-claiming participation stay distinct"}


def binary_join(report):
    binaries, runtime, engine = report["binary_identity"], report["runtime"], report["engine"]
    require(set(binaries) == {"godot_launcher", "godot_engine", "native", "rapier"}, "Incomplete binary table")
    require(report["source"]["commit"] == APPLICATION and report["source"]["tree"] == APPLICATION_TREE
            and runtime["runtime_source_commit"] == runtime["runtime_build_commit"] == APPLICATION,
            "Frozen application/genuine producer source differs")
    expected = {"godot_launcher": engine["console_sha256"], "godot_engine": engine["runtime_sha256"],
        "native": runtime["cybersand_runtime"]["sha256"], "rapier": runtime["rapier_runtime"]["sha256"]}
    require(all(integer(binaries[k]["bytes"], 1) and binaries[k]["sha256"] == sha
                and PureWindowsPath(binaries[k]["path"]).is_absolute() for k, sha in expected.items())
            and binaries["native"]["bytes"] == runtime["cybersand_runtime"]["size"]
            and binaries["rapier"]["bytes"] == runtime["rapier_runtime"]["size"], "Actual binaries differ from genuine producer/pinned engine")


def validate_row(report, row, evidence, fixed):
    width, order, arm = row["width"], row["order"], row["assigned_arm"]
    require(integer(width, 1, 32) and integer(order, 0, 1) and assignments(width)[order] == arm, "Worker-width assignment changed")
    directory = label(width, order, arm)
    require(row["directory"] == directory and type(row["execution_id"]) is str
            and re.fullmatch(r"[0-9a-f]{32}", row["execution_id"]), "Population execution assignment")
    require(row["binary_before"] == row["binary_after"] == report["binary_identity"], "Binary changed around actual World execution")
    mode, owner = SELECTORS[arm]
    env = row["selected_environment"]
    required_env = {"CYBERSAND_NATIVE_CADENCE_MODE": mode, "CYBERSAND_NATIVE_OWNER_POLICY": owner,
        "CYBERSAND_SOURCE_REVISION": APPLICATION, "CYBERSAND_006B_OBSERVER_SOURCE": report["observer"]["commit"],
        "CYBERSAND_CI_WATCHDOG_SCALE": "1"}
    require(all(env.get(k) == v for k, v in required_env.items())
            and "CYBERSAND_006B_TRACE_READY" not in env and "CYBERSAND_NATIVE_OWNER_POLICY_TRACE" not in env,
            "Actual population selector/source/watchdog or tracing changed")
    process = row["process"]
    require(row["failed"] is False and process["status"] == "passed" and integer(process["returncode"], 0, 0)
            and process["natural_completion"] is True and process["diagnostic_error"] is False
            and process["timeout_diagnostics"] is None and process["timeout_diagnostic_error"] is None,
            "Original supervised population process did not complete naturally")
    declared_raw = PureWindowsPath(report["evidence_root"]) / directory / "actual-fixed-work.json"
    require(PureWindowsPath(row["raw_file"]) == declared_raw, "Raw population path escaped assigned directory")
    original_case = case(fixed.runner, PureWindowsPath(report["observer"]["root"]) / PROBE,
                         str(declared_raw), row["execution_id"], width, arm)
    command = fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"], original_case, platform="win32")
    command[command.index("--path")+1] = report["project_path"]
    require(process["command"] == command and process["timeout_seconds"] == 240
            and process["requires_display"] is False and process["execution_policy"]["scale"] == 1.0,
            "Original population command or watchdog changed")
    require(type(process["log"]) is str and PureWindowsPath(process["log"]).name == process["log"], "Population log path escaped directory")
    log = evidence / directory / process["log"]
    require(digest(log) == row["log_sha256"] == process["log_sha256"], "Population process log changed")
    text = log.read_text(encoding="utf-8", errors="strict")
    require(not fixed.runner.case_diagnostic_error(original_case.name, text, 0)
            and not re.search(r"\bSKIP(?:PED)?\b", text, re.IGNORECASE)
            and "Godot Engine v4.7.stable.official.5b4e0cb0f" in text, "Original process diagnostic/engine policy failed")
    engine = process["engine_process"]
    require(engine["available"] is True and engine["errors"] == []
            and integer(engine["pid"], 1) and integer(engine["start_id"], 1)
            and integer(engine["launcher_start_id"], 1, engine["start_id"])
            and engine["parent_pid"] == engine["launcher_pid"] == process["pid"]
            and engine["executable"] == report["binary_identity"]["godot_engine"]["path"]
            and engine["launcher_executable"] == report["binary_identity"]["godot_launcher"]["path"], "Actual population engine lifetime differs")
    raw = evidence / directory / "actual-fixed-work.json"
    require(digest(raw) == row["raw_sha256"], "Population raw observation changed")
    observation = load(raw)
    readback = fixed.read_fixed_work.read(raw, APPLICATION)
    require(readback == row["readback"] and readback["schema"] == "cybersand.006b.fixed-work-readback.v3"
            and readback["execution_id"] == row["execution_id"] and readback["requested_arm"] == arm
            and readback["wait_policy_after"]["mode"] == mode
            and readback["owner_policy_witness"]["requested"] == owner
            and readback["platform"] == "Windows" and readback["display_server"] == "headless", "Actual population policy/source/display join")
    work = readback["identity"]
    require(work["fixture"] == "sand_water" and work["workers_requested"] == width
            and work["warmup"] == 120 and work["measured_ticks"] == 180, "Actual native physical recipe/count changed")
    if arm == "candidate":
        require(readback["owner_policy_witness"]["policy_applied"] is True
                and readback["owner_policy_witness"]["complete_measured_work_covered"] is True
                and readback["owner_policy_witness"]["restoration_verified"] is True, "Candidate owner policy did not cover and restore work")
    joined = fixed.worker_process_join(observation, process)
    require(joined == row["worker_process_join"], "Actual native owner/process lifetime join changed")
    terminal = [json.loads(line.removeprefix("NATIVE_CADENCE_FIXED_WORK_RESULT "), object_pairs_hook=unique)
                for line in text.splitlines() if line.startswith("NATIVE_CADENCE_FIXED_WORK_RESULT ")]
    require(terminal == [{"checks": observation["checks"], "failures": [], "fixture": "sand_water",
                         "ticks_requested": 180, "output": row["raw_file"]}], "Original fixed-work footer population differs")
    sidecar = evidence / directory / "actual-fixed-work.json.population.json"
    require(digest(sidecar) == row["population_sha256"], "Population copied sidecar changed")
    population = validate_sidecar(load(sidecar), observation, readback, report["observer"], report["application_tools"], fixed)
    require(population == row["population_readback"]
            and population["process_id"] == joined["native_owner_process_id"]
            and population["thread_id"] == joined["native_owner_thread_id"], "Actual population sidecar owner join changed")
    return {"width": width, "assigned_arm": arm, "execution_id": row["execution_id"],
        "actual_process_identity": [engine["pid"], engine["start_id"]],
        "population": population, "readback": readback,
        "process_tree_resources": process.get("process_tree_resources")}


def validate_campaign(report, evidence, fixed):
    require(report["schema"] == "cybersand.006b.actual-worker-population-campaign.v1"
            and canonical(report["plan"]) == canonical(PLAN) and report["production_selection"] is False, "Population plan/schema changed")
    binary_join(report)
    require(report["application_tools"][BASE_PROBE] == BASE_PROBE_SHA, "Frozen fixed-work probe differs")
    require(len(report["executions"]) == 64
            and [(r["width"], r["order"], r["assigned_arm"]) for r in report["executions"]]
            == [(width, order, arm) for width in range(1, 33) for order, arm in enumerate(assignments(width))],
            "Incomplete or reordered full physical worker population")
    actual = [validate_row(report, row, evidence, fixed) for row in report["executions"]]
    require(len({r["execution_id"] for r in actual}) == 64
            and len({tuple(r["actual_process_identity"]) for r in actual}) == 64, "Reused population execution/lifetime")
    pairs = []
    for width in range(1, 33):
        rows = [r for r in actual if r["width"] == width]
        require(len({r["population"]["physical_work_identity_sha256"] for r in rows}) == 1,
                "Unequal actual physical/native work within worker width " + str(width))
        contexts = {(r["readback"]["owner_policy_witness"]["observed_policy"]["process_priority_class"],
                     r["readback"]["owner_policy_witness"]["observed_policy"]["dynamic_boost_disabled"]) for r in rows}
        require(len(contexts) == 1, "Process class/boost changed within worker width")
        observed = {r["assigned_arm"]: r["population"]["observed_participation"] for r in rows}
        pairs.append({"width": width, "physical_work_equal": True,
            "physical_work_identity_sha256": rows[0]["population"]["physical_work_identity_sha256"],
            "actual_observed_participation": observed,
            "observed_participation_equal": observed["reference"] == observed["candidate"]})
    return {"status": "PHYSICAL_CORRECTNESS_PAIRS_COMPLETE", "actual_processes": 64,
        "actual_measured_ticks": 64*180, "actual_warmup_ticks": 64*120, "pairs": pairs,
        "all_protected_fields_equal": all(r["observed_participation_equal"] for r in pairs),
        "participation_differences": [r for r in pairs if not r["observed_participation_equal"]],
        "executions": actual, "balanced_abba_admitted": False, "cross_width_equality_claimed": False,
        "original_mature_qualification": False, "production_selection": False,
        "scope": "Windows headless correctness pairs for actual configured native World widths 1..32; all participation differences retained; terminal participation is not per-worker utilization"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application-root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--native-candidate", type=Path)
    parser.add_argument("--godot-archive", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--replay", type=Path, help="Recompute retained value joins; ZIP/Git producer custody remains independently required")
    args = parser.parse_args(argv)
    require(args.expected_source == APPLICATION, "This observer is pinned to the reviewed 02ee application")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    fixed, helpers = application_tools(args.application_root)
    if args.replay:
        original = load(args.replay)
        require(original["status"] == "passed" and original["errors"] == [], "Retained population campaign did not pass")
        require(original["application_tools"] == helpers, "Frozen application replay helpers differ")
        result = validate_campaign(original, args.replay.resolve().parent, fixed)
        require(result == original["comparison"], "Recomputed population comparison differs from retained result")
        fixed.runner.write_json(output / "population-replay.json", result)
        return 0
    require(sys.platform == "win32" and args.native_candidate and args.godot_archive,
            "Actual Windows/genuine producer and pinned Godot archive required")
    report = {"schema": "cybersand.006b.actual-worker-population-campaign.v1", "status": "running",
        "plan": PLAN, "evidence_root": str(output), "project_path": str(fixed.ROOT / "godot"),
        "host": {"hostname": platform.node(), "platform": platform.platform(), "cpu_count": os.cpu_count()},
        "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "application_tools": helpers, "executions": [], "errors": [], "production_selection": False,
        "balanced_abba_admitted": False, "original_mature_qualification": False}
    receipt = output / "population-campaign.json"
    def save():
        fixed.runner.write_json(receipt, report)
    save()
    started = time.monotonic()
    try:
        with fixed.windows.metadata_budget():
            report["observer"] = observer_identity()
            report["source"] = fixed.source_identity(APPLICATION)
            report["runtime"] = fixed.windows.verify_retained_runtime(fixed.ROOT, native_candidate=args.native_candidate.resolve())
            godot, report["engine"] = fixed.windows.prepare_godot(args.godot_archive.resolve())
            paths = {"godot_launcher": godot, "godot_engine": Path(fixed.runner.restart_context.engine_executable(str(godot))),
                     "native": fixed.ROOT / fixed.windows.NATIVE, "rapier": fixed.ROOT / fixed.windows.RAPIER}
            report["binary_identity"] = fixed.binary_snapshot(paths)
            binary_join(report)
        native_sha = report["binary_identity"]["native"]["sha256"]
        import_dir = output / "00-import"
        import_dir.mkdir()
        original_import = fixed.runner.Case("import", ("--editor", "--quit"),
            fixed.runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        env = fixed.make_environment(output, "import", APPLICATION, native_sha, "published_poll", "normal")
        report["import"], failed = fixed.runner.run_case(str(godot), original_import, import_dir, "preflight", env=env)
        save()
        require(not failed, "Original frozen project import failed")
        for width in range(1, 33):
            for order, arm in enumerate(assignments(width)):
                mode, owner = SELECTORS[arm]
                name = label(width, order, arm)
                directory = output / name
                directory.mkdir()
                raw = directory / "actual-fixed-work.json"
                execution = uuid.uuid4().hex
                env = fixed.make_environment(output, name, APPLICATION, native_sha, mode, owner)
                env["CYBERSAND_006B_OBSERVER_SOURCE"] = report["observer"]["commit"]
                original_case = case(fixed.runner, ROOT / PROBE, raw, execution, width, arm)
                before = fixed.binary_snapshot(paths)
                require(before == report["binary_identity"], "Binary changed before actual population execution")
                process, failed = fixed.runner.run_case(str(godot), original_case, directory, "case", env=env, observe_process_tree=True)
                row = {"width": width, "order": order, "assigned_arm": arm, "directory": name,
                    "execution_id": execution, "raw_file": str(raw), "process": process, "failed": failed,
                    "binary_before": before, "binary_after": fixed.binary_snapshot(paths),
                    "selected_environment": {k:v for k,v in env.items() if k.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}}
                report["executions"].append(row)
                try:
                    row["log_sha256"] = digest(directory / process["log"])
                    require(not failed and raw.is_file(), "Actual population process failed or raw result absent")
                    row["raw_sha256"] = digest(raw)
                    observation = load(raw)
                    row["readback"] = fixed.read_fixed_work.read(raw, APPLICATION)
                    row["worker_process_join"] = fixed.worker_process_join(observation, process)
                    sidecar = directory / "actual-fixed-work.json.population.json"
                    row["population_sha256"] = digest(sidecar)
                    row["population_readback"] = validate_sidecar(load(sidecar), observation, row["readback"],
                                                                  report["observer"], helpers, fixed)
                    row["validation"] = validate_row(report, row, output, fixed)
                except Exception as error:
                    row["failed"] = True
                    row["error"] = repr(error)
                save()
        with fixed.windows.metadata_budget():
            require(fixed.source_identity(APPLICATION) == report["source"], "Frozen application source changed")
            require(observer_identity() == report["observer"], "Separate population observer changed")
            require(fixed.binary_snapshot(paths) == report["binary_identity"], "Actual binary changed after population sweep")
            require(all(digest(fixed.ROOT / p) == sha for p, sha in helpers.items()), "Frozen application helper changed")
        report["comparison"] = validate_campaign(report, output, fixed)
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(repr(error))
    report["seconds"] = time.monotonic()-started
    save()
    print(json.dumps({"status": report["status"], "processes": len(report["executions"]), "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
