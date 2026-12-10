#!/usr/bin/env python3
"""Actual production owner policy and wait ablations, with full physical-work custody.

A/B/B/A assignment is separate from the probe's observation arm. Each process
uses one genuine candidate binary. These companions do not replace any original
Mature/Wave/Step case, alter its deadline, or grant production selection.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path, PureWindowsPath
import platform
import sys
import time
import uuid

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools/admission_003/completion_002/qualification"))
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
import run_foundation_regressions as foundation
from isolated_cli import fresh_environment
from run_candidate_controls import source_identity
import read_fixed_work
import read_production_policy

# Two independently controlled axes; no implicit change to physical cadence.
EXPERIMENTS = {
    "owner_priority": (("published_poll", "normal"), ("published_poll", "owner_plus_one")),
    "owner_wait": (("published_poll", "owner_plus_one"), ("interruptible_remaining_deadline", "owner_plus_one")),
    "owner_combined": (("published_poll", "normal"), ("interruptible_remaining_deadline", "owner_plus_one")),
}


def configuration(experiment, arm):
    require(experiment in EXPERIMENTS and arm in ("reference", "candidate"), "Unknown explicit production experiment")
    return EXPERIMENTS[experiment][0 if arm == "reference" else 1]


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def make_environment(output, label, source, native_sha, mode, owner="normal"):
    base = {key: value for key, value in os.environ.items()
            if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
    environment = fresh_environment(output / "profiles", label, base)
    environment.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                       GODOT_SILENCE_ROOT_WARNING="1", CYBERSAND_NATIVE_CADENCE_MODE=mode, CYBERSAND_NATIVE_OWNER_POLICY=owner,
                       **runner.native_qualification_environment(native_sha, source))
    return environment


def binary_snapshot(paths):
    return {name:{"path":str(path.resolve()), "bytes":path.stat().st_size, "sha256":runner.sha256(path)}
            for name,path in paths.items()}


def companion_case(group, raw, execution_id, arm):
    flags = ("--", f"--006b-output={raw}", f"--006b-fixture={group['fixture']}",
             f"--006b-workers={group['workers']}", f"--006b-ticks={group['ticks']}",
             f"--006b-warmup={group['warmup']}", f"--006b-execution={execution_id}", f"--006b-arm={arm}")
    driver = ("--rendering-driver", "opengl3_angle") if group["graphical"] and group["platform"] == "windows" else ()
    return runner.Case("test_native_cadence_fixed_work", (*driver, "--script",
        "res://tests/probe_native_cadence_fixed_work.gd", *flags), 240, 20.0, group["graphical"])


def worker_process_join(document, process):
    require(type(process["pid"]) is int and process["pid"] > 0, "Actual launched process identity absent")
    accounts = [document["result"]["thread_accounting_begin"], document["result"]["thread_accounting_end"]]
    require(all(a["valid"] is True for a in accounts), "Actual owner CPU/process accounting unavailable")
    expected = runner.restart_context.engine_pid(process) if document["platform"] == "Windows" else process["pid"]
    require(type(expected) is int and expected > 0 and all(a["process_id"] == expected for a in accounts),
            "Native owner belongs to another application process")
    if document["platform"] == "Windows":
        creation = process["engine_process"]["start_id"]
    else:
        observed = process["process_tree_resources"]
        require(observed["schema"] == "cybersand.cumulative-recovery.process-tree-observation.v1"
                and observed["available"] is True and observed["root_pid"] == expected
                and observed["original_acceptance_unchanged"] is True, "Linux process identity observer unavailable")
        creation = observed["root_start_id"]
        require([expected, creation] in observed["process_identities"], "Linux creation identity was not observed")
    require(type(creation) is int and creation > 0, "Actual application process creation identity absent")
    return {"launcher_pid":process["pid"], "native_owner_process_id":expected,
            "native_owner_start_id":creation,
            "native_owner_thread_id":accounts[0]["thread_id"],
            "authority":"Original Win32 engine-child identity observer" if document["platform"] == "Windows"
                        else "Original supervisor's actual Linux child PID"}


def validate_campaign_group(group, source, engine, runtime, host, binaries, *, replay_root=None):
    """Admit ABBA only with the execution receipts, not four free-standing JSONs."""
    rows = group["executions"]
    require(set(binaries)=={"godot_launcher","godot_engine","native","rapier"},"Complete four-binary custody table required")
    if group["platform"]=="windows":
        require(runtime["runtime_source_commit"]==runtime["runtime_build_commit"]==source["commit"],
                "Genuine Windows producer source differs from actual application")
        expected_hashes={"native":runtime["cybersand_runtime"]["sha256"],"rapier":runtime["rapier_runtime"]["sha256"],
                         "godot_launcher":engine["console_sha256"],"godot_engine":engine["runtime_sha256"]}
        require(binaries["native"]["bytes"]==runtime["cybersand_runtime"]["size"]
                and binaries["rapier"]["bytes"]==runtime["rapier_runtime"]["size"],"Actual native/Rapier producer sizes differ")
    else:
        require(runtime["source_sha"]==source["commit"] and runtime["authority"]=="same-run-build-artifact",
                "Genuine Linux producer source differs from actual application")
        expected_hashes={"native":runtime["native_sha256"],"rapier":runtime["rapier_sha256"],
                         "godot_launcher":engine["runtime_sha256"],"godot_engine":engine["runtime_sha256"]}
    require(all(type(binaries[k]["bytes"]) is int and binaries[k]["bytes"]>0 and binaries[k]["sha256"]==v
                for k,v in expected_hashes.items()),"Four actual binaries do not join producer and pinned engine")
    require(group["candidate_mode"] in EXPERIMENTS
            and group["fixture"] in ("wall", "sand_water") and type(group["workers"]) is int
            and 1 <= group["workers"] <= 32 and type(group["graphical"]) is bool
            and group["platform"] in ("windows", "linux"), "Invalid declared campaign cohort")
    require(type(group["ticks"]) is int and 2 <= group["ticks"] <= 3600
            and type(group["warmup"]) is int and 2 <= group["warmup"] <= 600
            and type(group["group_index"]) is int and group["group_index"] > 0, "Invalid fixed-work group bounds")
    require(len(rows) == 4, "Incomplete ABBA group")
    expected = ["reference", "candidate", "candidate", "reference"]
    require([row["requested_arm"] for row in rows] == expected, "Wrong campaign assignment")
    require(len({row["execution_id"] for row in rows}) == 4, "Repeated campaign execution")
    actual = []
    process_joins = []
    legacy_join_rows = []
    for index, row in enumerate(rows):
        process = row["process"]
        require(row["failed"] is False and process["status"] == "passed" and type(process["returncode"]) is int
                and process["returncode"] == 0
                and process["natural_completion"] is True and not process["diagnostic_error"],
                "Application process did not complete naturally")
        require(type(row["order"]) is int and row["order"] == index and row["source"] == source and row["engine"] == engine
                and row["runtime"] == runtime and row["host"] == host, "Source/binary/host custody changed")
        require(row["binary_before"] == row["binary_after"] == binaries, "Binary changed across actual execution")
        mode, owner = configuration(group["candidate_mode"], expected[index])
        require(row["selected_environment"]["CYBERSAND_NATIVE_CADENCE_MODE"] == mode,
                "Assigned mode differs from actual launched environment")
        require(row["selected_environment"]["CYBERSAND_NATIVE_OWNER_POLICY"] == owner,
                "Assigned owner policy differs from actual launched environment")
        require(row["selected_environment"]["CYBERSAND_SOURCE_REVISION"] == source["commit"],
                "Launch source differs from authenticated source")
        require(row["selected_environment"]["CYBERSAND_CI_WATCHDOG_SCALE"] == "1", "Original watchdog scale changed")
        label = f"{group['group_index']:02d}-{group['fixture']}-w{group['workers']}-{group['candidate_mode']}-{index}-{expected[index]}"
        path_type = PureWindowsPath if group["platform"] == "windows" else Path
        declared_root = path_type(group["evidence_root"])
        declared_raw = path_type(row["raw_file"])
        require(declared_root.is_absolute() and declared_raw == declared_root / label / "actual-fixed-work.json",
                "Raw observation escaped its assigned execution directory")
        raw = Path(replay_root) / label / "actual-fixed-work.json" if replay_root is not None else Path(row["raw_file"])
        require(raw.is_file(), "Assigned raw observation is missing")
        readback = read_fixed_work.read(raw, source["commit"])
        require(readback == row["readback"], "Raw observation changed after process")
        require(readback["execution_id"] == row["execution_id"] and readback["requested_arm"] == "observation",
                "Raw execution differs from assigned execution")
        require(readback["wait_policy_after"]["mode"] == mode, "Requested native path did not execute")
        require(readback["schema"] == "cybersand.006b.fixed-work-readback.v3"
                and readback["owner_policy_witness"]["requested"] == owner,
                "Actual scope witness differs from assigned production policy")
        if owner == "owner_plus_one" and group["platform"] == "windows":
            require(readback["owner_policy_witness"]["policy_applied"] is True
                    and readback["owner_policy_witness"]["complete_measured_work_covered"] is True
                    and readback["owner_policy_witness"]["restoration_verified"] is True,
                    "Actual owner scope did not cover and restore complete native work")
        work = readback["identity"]
        require(work["fixture"] == group["fixture"] and work["workers_requested"] == group["workers"]
                and work["measured_ticks"] == group["ticks"] and work["warmup"] == group["warmup"],
                "Actual work differs from assigned campaign recipe")
        require(readback["platform"].lower() == group["platform"] and readback["graphical"] is group["graphical"],
                "Actual display/platform differs from requested campaign")
        # Compare the complete original-supervisor command, including all user
        # arguments once, so duplicate overrides cannot defeat plan matching.
        case = companion_case(group, row["raw_file"], row["execution_id"], "observation")
        expected_command = runner.case_command(binaries["godot_launcher"]["path"], case,
                                               platform="win32" if group["platform"] == "windows" else "linux")
        if replay_root is not None:
            # Only the original project path varies when replaying an archive.
            require(type(group["project_path"]) is str, "Original project path absent")
            expected_command[expected_command.index("--path")+1] = group["project_path"]
        require(process["command"] == expected_command and process["timeout_seconds"] == 240
                and process["requires_display"] is group["graphical"], "Observed command/watchdog custody")
        document = json.loads(raw.read_bytes(), object_pairs_hook=read_fixed_work.unique)
        computed_join = worker_process_join(document, process)
        retained_join = row["worker_process_join"]
        require(type(retained_join) is dict and all(type(retained_join.get(key)) is int for key in
                ("launcher_pid", "native_owner_process_id", "native_owner_thread_id")), "Derived process join scalar types")
        if "native_owner_start_id" in retained_join:
            require(type(retained_join["native_owner_start_id"]) is int and retained_join == computed_join,
                    "Application process join changed")
        else:
            # Frozen initial campaigns emitted this exact four-field derived
            # join. Authenticate those values unchanged, then independently
            # derive the missing creation identity from the original retained
            # OS observer receipt. No old raw/derived record is rewritten.
            legacy = {key:value for key,value in computed_join.items() if key != "native_owner_start_id"}
            require(retained_join == legacy, "Legacy derived process join changed")
            legacy_join_rows.append(index)
        process_joins.append(computed_join)
        actual.append(readback)
    require(len({row["identity_sha256"] for row in actual}) == 1, "Unequal actual physical work")
    if group["platform"] == "windows":
        observed=[row["owner_policy_witness"]["observed_policy"] for row in actual]
        require(all(p["available"] for p in observed) and len({(p["process_priority_class"],p["dynamic_boost_disabled"]) for p in observed})==1,
                "Actual process priority class or owner boost policy changed across ABBA")
    require(len({(row["platform"], row["engine"], row["display_server"]) for row in actual}) == 1,
            "Actual engine/display environment changed")
    require(len({(r["native_owner_process_id"], r["native_owner_start_id"]) for r in process_joins}) == 4,
            "Four distinct OS-created application processes are required")
    reference = [actual[0], actual[3]]
    candidate = actual[1:3]
    reference_seconds = sum(row["elapsed_seconds"] for row in reference)/2
    candidate_seconds = sum(row["elapsed_seconds"] for row in candidate)/2
    return {"status": "passed", "balanced_abba_admitted": True, "actual_physical_work_equal": True,
            "independent_process_creation_joins":process_joins, "legacy_derived_join_rows":legacy_join_rows,
            "process_creation_authority":"Original retained OS process receipts; independently derived by current validator without changing old records",
            "identity": actual[0]["identity"], "reference_seconds_mean": reference_seconds,
            "candidate_seconds_mean": candidate_seconds,
            "fixed_work_speed_ratio": reference_seconds/candidate_seconds,
            "reference_cadence_hz": [row["native_start_cadence_hz"] for row in reference],
            "candidate_cadence_hz": [row["native_start_cadence_hz"] for row in candidate],
            "reference_worker_cpu_ms": [row["worker_cpu_ms"] for row in reference],
            "candidate_worker_cpu_ms": [row["worker_cpu_ms"] for row in candidate],
            "host_contention_control": "Sequential ABBA on one actual runner; external host contention remains observable uncertainty",
            "original_mature_qualification": False, "production_selection": False}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("windows", "linux"), required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--native-candidate", type=Path)
    parser.add_argument("--runtime-artifact", type=Path)
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--fixtures", nargs="+", choices=("wall", "sand_water"), default=["wall", "sand_water"])
    parser.add_argument("--workers", nargs="+", type=int, choices=range(1, 33), default=[1, 4])
    parser.add_argument("--modes", nargs="+", choices=tuple(EXPERIMENTS),
                        default=list(EXPERIMENTS))
    parser.add_argument("--ticks", type=int, default=600)
    parser.add_argument("--warmup", type=int, default=120)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    require(2 <= args.ticks <= 3600 and 2 <= args.warmup <= 600, "Bounded actual native work")
    require(len(set(args.fixtures)) == len(args.fixtures) and len(set(args.workers)) == len(args.workers)
            and len(set(args.modes)) == len(args.modes), "Duplicate cohort")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / "fixed-work-campaign.json"
    report = {"schema": "cybersand.006b.production-policy-campaign.v1", "status": "running", "groups": [],
              "errors": [], "graphical_requested": args.graphical, "full_qualification": False,
              "original_mature_qualification": False, "production_selection": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "host": {"hostname": platform.node(), "system": platform.platform(), "cpu_count": os.cpu_count(),
                       "runner_name": os.environ.get("RUNNER_NAME"), "process_id": os.getpid()},
              "plan": {"fixtures": args.fixtures, "workers": args.workers, "modes": args.modes,
                       "ticks": args.ticks, "warmup": args.warmup, "order": ["A", "B", "B", "A"]}}
    started = time.monotonic()
    runner.write_json(receipt, report)
    try:
        require((sys.platform == "win32" and args.platform == "windows")
                or (sys.platform.startswith("linux") and args.platform == "linux"), "Actual selected OS required")
        budget = runner.scheduling.ExecutionBudget(started=started)
        report["execution_budget"] = budget.metadata()
        with windows.metadata_budget():
            report["source"] = source_identity(args.expected_source)
            if args.platform == "windows":
                require(args.native_candidate and not args.godot and not args.runtime_artifact,
                        "Windows needs source-matched producer artifact")
                identity = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
                native_sha = identity["cybersand_runtime"]["sha256"]
                godot, engine = windows.prepare_godot(args.godot_archive.resolve())
                paths = {"godot_launcher":godot, "godot_engine":Path(runner.restart_context.engine_executable(str(godot))),
                         "native":ROOT / windows.NATIVE, "rapier":ROOT / windows.RAPIER}
                hashes = {"godot_launcher":engine["console_sha256"], "godot_engine":engine["runtime_sha256"],
                          "native":native_sha, "rapier":identity["rapier_runtime"]["sha256"]}
            else:
                require(args.runtime_artifact and args.godot and not args.native_candidate,
                        "Linux needs source-matched producer artifact and pinned engine")
                native, rapier = runner.runtime_paths()
                identity = runner.verify_source_built_runtime(args.runtime_artifact.resolve(), args.expected_source, native, rapier)
                native_sha = identity["native_sha256"]
                godot = args.godot.resolve()
                engine = foundation.prepare_linux_godot(godot, args.godot_archive.resolve())
                paths = {"godot_launcher":godot, "godot_engine":godot, "native":native, "rapier":rapier}
                hashes = {"godot_launcher":engine["runtime_sha256"], "godot_engine":engine["runtime_sha256"],
                          "native":native_sha, "rapier":identity["rapier_sha256"]}
            binaries = binary_snapshot(paths)
            require(all(binaries[name]["sha256"] == digest for name,digest in hashes.items()),
                    "Runtime changed after independently pinned producer/engine validation")
            report.update(runtime=identity, engine=engine, binary_identity=binaries,
                          driver_sha256=runner.sha256(Path(__file__)), reader_sha256=runner.sha256(Path(read_fixed_work.__file__)),
                          policy_reader_sha256=runner.sha256(Path(read_production_policy.__file__)))
        import_dir = output / "00-import"
        import_dir.mkdir()
        import_case = runner.Case("import", ("--editor", "--quit"),
                                 runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        environment = make_environment(output, "import", args.expected_source, native_sha, "published_poll")
        require(runner.admit_case(budget, import_case, report, [], receipt, readback=False), "Import full deadline does not fit")
        record, failed = runner.run_case(str(godot), import_case, import_dir, "preflight", env=environment)
        report["import"] = record
        runner.write_json(receipt, report)
        require(not failed, "Original import preflight failed")
        group_index = 0
        for fixture in args.fixtures:
            for workers in args.workers:
                for candidate_mode in args.modes:
                    group_index += 1
                    group = {"fixture": fixture, "workers": workers, "candidate_mode": candidate_mode,
                             "ticks":args.ticks, "warmup":args.warmup, "graphical":args.graphical,
                             "platform":args.platform, "group_index":group_index, "evidence_root":str(output),
                             "project_path":str(ROOT / "godot"), "executions": [], "status": "running"}
                    report["groups"].append(group)
                    for order, arm in enumerate(("reference", "candidate", "candidate", "reference")):
                        mode, owner = configuration(candidate_mode, arm)
                        label = f"{group_index:02d}-{fixture}-w{workers}-{candidate_mode}-{order}-{arm}"
                        directory = output / label
                        directory.mkdir()
                        raw = directory / "actual-fixed-work.json"
                        execution_id = uuid.uuid4().hex
                        # This is an additional 240-second companion bound; no
                        # existing case or its watchdog is replaced/extended.
                        case = companion_case(group, raw, execution_id, "observation")
                        environment = make_environment(output, label, args.expected_source, native_sha, mode, owner)
                        require(runner.admit_case(budget, case, report, [case], receipt), "Companion full deadline does not fit")
                        binary_before = binary_snapshot(paths)
                        require(binary_before == binaries, "Binary changed before process launch")
                        record, failed = runner.run_case(str(godot), case, directory, "case", env=environment,
                                                        observe_process_tree=True)
                        binary_after = binary_snapshot(paths)
                        entry = {"order": order, "execution_id": execution_id, "requested_arm": arm,
                                 "source": report["source"], "engine": engine, "runtime": identity, "host": report["host"],
                                 "process": record, "failed": failed, "raw_file": str(raw),
                                 "binary_before":binary_before, "binary_after":binary_after,
                                 "selected_environment": {k: environment[k] for k in ("CYBERSAND_NATIVE_CADENCE_MODE", "CYBERSAND_NATIVE_OWNER_POLICY",
                                     "CYBERSAND_SOURCE_REVISION", "CYBERSAND_CI_WATCHDOG_SCALE")}}
                        group["executions"].append(entry)
                        try:
                            require(not failed, "Original supervisor rejected companion process")
                            require(binary_after == binaries, "Binary changed during process execution")
                            entry["readback"] = read_fixed_work.read(raw, args.expected_source)
                            document = json.loads(raw.read_bytes(), object_pairs_hook=read_fixed_work.unique)
                            entry["worker_process_join"] = worker_process_join(document, record)
                        except Exception as error:
                            entry["failed"] = True
                            entry["reader_error"] = type(error).__name__ + ": " + str(error)
                        runner.write_json(receipt, report)
                    try:
                        group["comparison"] = validate_campaign_group(group, report["source"], engine, identity, report["host"], binaries)
                        group["status"] = "passed"
                    except Exception as error:
                        group["status"] = "failed"
                        group["error"] = type(error).__name__ + ": " + str(error)
                    runner.write_json(receipt, report)
        with windows.metadata_budget():
            require(source_identity(args.expected_source) == report["source"], "Source changed during campaign")
            require(binary_snapshot(paths) == binaries, "Binary changed after campaign")
            require(runner.sha256(Path(__file__)) == report["driver_sha256"]
                    and runner.sha256(Path(read_fixed_work.__file__)) == report["reader_sha256"]
                    and runner.sha256(Path(read_production_policy.__file__)) == report["policy_reader_sha256"], "Campaign reader changed")
        require(len(report["groups"]) == len(args.fixtures)*len(args.workers)*len(args.modes), "Incomplete cohort")
        require(budget.remaining() >= budget.terminal_reserve, "Terminal evidence allowance exhausted")
        report["status"] = "passed" if all(g["status"] == "passed" for g in report["groups"]) else "failed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic()-started
    runner.write_json(receipt, report)
    print(json.dumps({"status": report["status"], "groups": len(report["groups"]), "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
