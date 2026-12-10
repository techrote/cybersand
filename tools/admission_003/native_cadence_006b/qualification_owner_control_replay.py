#!/usr/bin/env python3
"""Independent custody and bounded-policy admission for the owner-only control.

The frozen application still executes published_poll in every arm. This reader
does not map Godot time to QPC and does not infer which individual physical ticks
overlap the intervention. No original receipt or weaker scope text is rewritten.
"""
from __future__ import annotations

import argparse
import hashlib
import itertools
import json
import math
from pathlib import Path, PureWindowsPath
import re
import subprocess
import sys

import qualification_fixed_work_replay as fixed_custody

require = fixed_custody.require
load = fixed_custody.load
sha = fixed_custody.sha
SOURCE = fixed_custody.SOURCE
TREE = fixed_custody.TREE
TOOLS = fixed_custody.TOOLS
OBSERVER = "1e3cf52340d3910699b611deb72d7c18a1f09e10"
OBSERVER_TREE = "a147284c95584179546565bf7cb4910157d0d372"
ORDER = ["reference", "owner_plus_one", "owner_plus_one", "reference"]
POLICY_SCOPE = "Read-only policy snapshots; not current ETW dynamic priority or a policy-cause attribution"
OBSERVED_SCOPE_CORRECTION = (
    "Authenticated bounded intervention after the warmup marker and before supervised process completion. "
    "The original scope phrase 'inside the measured interval' is stronger than the retained witnesses: "
    "no terminal native QPC marker exists, so whole-exposure overlap with the 600-tick measured interval "
    "and treatment assignment to individual ticks are not independently established. Complete physical "
    "work equality is admitted separately; no Godot/QPC epoch mapping is used."
)


def positive_int(value, label, maximum=None):
    require(type(value) is int and value > 0 and (maximum is None or value <= maximum), label + " must be a positive integer")


def finite_float(value, label):
    require(type(value) is float and math.isfinite(value), label + " must be a finite float")


def snapshot(row):
    require(type(row) is dict and set(row) == {"begin_qpc", "end_qpc", "scope", "process_query",
            "relative_thread_priority", "dynamic_boost_disabled", "process_priority_class"}, "Exact policy snapshot schema")
    positive_int(row["begin_qpc"], "Policy snapshot begin")
    positive_int(row["end_qpc"], "Policy snapshot end")
    require(row["begin_qpc"] <= row["end_qpc"] and row["scope"] == POLICY_SCOPE, "Policy snapshot order/scope")
    query = row["process_query"]
    require(type(query) is dict and set(query) == {"access_mask", "available", "error"}
            and query["available"] is True and type(query["access_mask"]) is int and query["access_mask"] == 0x1000
            and type(query["error"]) is int and query["error"] == 0, "Query-only process access/error witness")
    values = {}
    for name in ("relative_thread_priority", "dynamic_boost_disabled", "process_priority_class"):
        item = row[name]
        require(type(item) is dict and set(item) == {"available", "error", "reason", "value"}
                and item["available"] is True and type(item["error"]) is int and item["error"] == 0
                and item["reason"] == "", "Policy query did not succeed: " + name)
        require(type(item["value"]) is (bool if name == "dynamic_boost_disabled" else int), "Policy query scalar type: " + name)
        values[name] = item["value"]
    return values


def policy(record, assigned, execution, process, account):
    keys = {"actual_hold_seconds", "applied", "assigned_policy", "before", "changed_policy_exposure_seconds", "changes",
            "early_application_completion", "errors", "execution_id", "frequency", "handles_closed", "hold_begin_qpc",
            "native_owner", "pre_write_process_join", "production_selection", "requested_seconds", "restore_begin_qpc",
            "restored", "schema", "source", "status", "validation"}
    require(type(record) is dict and set(record) == keys, "Exact retained control schema")
    require(record["schema"] == "cybersand.006b.owner-policy-control.v1" and record["status"] == "RESTORED"
            and record["assigned_policy"] == assigned and assigned in ("reference", "owner_plus_one")
            and record["execution_id"] == execution and record["source"] == SOURCE
            and record["production_selection"] is False and record["errors"] == [] and record["handles_closed"] is True
            and record["early_application_completion"] is False, "Control identity/completion/cleanup differs")
    finite_float(record["requested_seconds"], "Requested hold")
    require(record["requested_seconds"] == 8.0, "Original requested hold changed")
    positive_int(record["frequency"], "QPC frequency")
    before, applied, restored = [snapshot(record[key]) for key in ("before", "applied", "restored")]
    require(before["relative_thread_priority"] == 0 and before["process_priority_class"] in (0x20, 0x4000, 0x8000),
            "Original OS policy outside bounded experiment")
    require(restored == before and applied == dict(before, relative_thread_priority=1 if assigned == "owner_plus_one" else 0),
            "Only the authenticated owner's relative priority may change, and must restore")
    owner = record["native_owner"]
    require(type(owner) is dict and set(owner) == {"access_mask", "creation_filetime", "handle_retained_through_trace",
            "policy_handle_access_mask", "process_id", "thread_id"}, "Exact retained thread-handle identity")
    for name in ("process_id", "thread_id"):
        positive_int(owner[name], "Native owner " + name, 0xffffffff)
        require(owner[name] == account[name], "Controlled thread differs from actual warmup/native owner")
    positive_int(owner["creation_filetime"], "Native owner thread creation")
    require(type(owner["access_mask"]) is int and owner["access_mask"] == 0x0800
            and type(owner["policy_handle_access_mask"]) is int and owner["policy_handle_access_mask"] == 0x0c00
            and owner["handle_retained_through_trace"] is True, "Retained policy handle access/lifetime changed")
    join = record["pre_write_process_join"]
    require(type(join) is dict and set(join) == {"controller_pid", "controller_start_id", "engine_process", "launcher_parent_pid", "scope"}
            and join["scope"] == "Original OS identity observer before any policy write", "Pre-write identity schema/scope")
    positive_int(join["controller_pid"], "Controller PID", 0xffffffff)
    positive_int(join["controller_start_id"], "Controller creation")
    require(type(join["launcher_parent_pid"]) is int and join["launcher_parent_pid"] == join["controller_pid"]
            and join["engine_process"] == process["engine_process"], "Pre-write process identity differs from original supervisor")
    engine = join["engine_process"]
    require(owner["process_id"] == engine["pid"] and 0 < join["controller_start_id"] <= engine["launcher_start_id"]
            <= engine["start_id"] <= owner["creation_filetime"], "Controller/launcher/engine/thread FILETIME lifetime order")
    resources = process["process_tree_resources"]
    require(resources["schema"] == "cybersand.cumulative-recovery.process-tree-observation.v1"
            and resources["available"] is True and resources["original_acceptance_unchanged"] is True
            and resources["root_pid"] == process["pid"] and resources["root_start_id"] == engine["launcher_start_id"],
            "Original OS process-tree authority differs")
    require([engine["pid"], engine["start_id"]] in resources["process_identities"]
            and [process["pid"], engine["launcher_start_id"]] in resources["process_identities"], "Actual OS process lifetimes absent")
    launcher_samples = [item for sample in resources["samples"] for item in sample["processes"]
                        if item["pid"] == process["pid"] and item["start_id"] == engine["launcher_start_id"]]
    require(launcher_samples and all(item["parent_pid"] == join["controller_pid"] for item in launcher_samples),
            "Pre-write controller is not the actual sampled launcher parent")
    changes = record["changes"]
    require(type(changes) is list and len(changes) == (2 if assigned == "owner_plus_one" else 0), "Unexpected policy-write population")
    for row, value in zip(changes, (1, 0)):
        require(type(row) is dict and set(row) == {"requested_relative_priority", "api_success", "win32_error", "before_qpc", "after_qpc"},
                "Exact policy API witness schema")
        require(type(row["requested_relative_priority"]) is int and row["requested_relative_priority"] == value
                and row["api_success"] is True and type(row["win32_error"]) is int and row["win32_error"] == 0,
                "Policy write refused or outside assignment")
    stamps = [record["before"]["begin_qpc"], record["before"]["end_qpc"]]
    if changes:
        stamps += [changes[0]["before_qpc"], changes[0]["after_qpc"]]
    stamps += [record["applied"]["begin_qpc"], record["applied"]["end_qpc"], record["hold_begin_qpc"], record["restore_begin_qpc"]]
    if changes:
        stamps += [changes[1]["before_qpc"], changes[1]["after_qpc"]]
    stamps += [record["restored"]["begin_qpc"], record["restored"]["end_qpc"]]
    require(all(type(x) is int and 0 < x <= (1 << 63)-1 for x in stamps) and stamps == sorted(stamps), "Complete read/write/hold/restore QPC order")
    hold = (record["restore_begin_qpc"] - record["hold_begin_qpc"]) / record["frequency"]
    exposure = (changes[1]["after_qpc"] - changes[0]["before_qpc"]) / record["frequency"] if changes else 0.0
    finite_float(record["actual_hold_seconds"], "Actual hold")
    finite_float(record["changed_policy_exposure_seconds"], "Conservative policy exposure")
    require(7.99 <= hold <= 9.0 and record["actual_hold_seconds"] == hold
            and record["changed_policy_exposure_seconds"] == exposure and 0.0 <= exposure <= 9.0,
            "Bounded hold/exposure not independently reproduced")
    result = {"assigned_policy": assigned, "actual_hold_seconds": hold, "changed_policy_exposure_seconds": exposure,
              "before": before, "applied": applied, "restored": restored,
              "whole_process_policy_changed": False, "production_selection": False}
    require(record["validation"] == result, "Frozen policy validation did not independently reproduce")
    return result


def outer_identity(document, repo, producer, inputs):
    require(document["schema"] == "cybersand.006b.owner-policy-campaign.v1" and document["status"] == "COMPLETED_UNSELECTED_CONTROL"
            and document["errors"] == [] and document["production_selection"] is False
            and document["original_mature_qualification"] is False and document["run_id"] == "48576283403"
            and document["run_attempt"] == "1", "Original control campaign identity/outcome/scope")
    plan = document["plan"]
    require(type(plan["graphical"]) is bool and plan == {"fixtures": ["wall", "sand_water"], "workers": [1, 4],
            "ticks": 600, "warmup": 120, "assigned_order": ORDER, "priority_hold_seconds": 8.0,
            "wait_mode": "published_poll", "graphical": plan["graphical"]}, "Original control recipe/order/policy")
    require(all(type(n) is int for n in plan["workers"]) and type(plan["ticks"]) is int and type(plan["warmup"]) is int,
            "Original control recipe scalar types")
    finite_float(plan["priority_hold_seconds"], "Planned hold")
    host = document["host"]
    require(set(host) == {"cpu_count", "hostname", "system"} and type(host["cpu_count"]) is int and host["cpu_count"] == 4
            and all(type(host[k]) is str and host[k] for k in ("hostname", "system")), "Actual control host identity")
    observer = document["observer"]
    require(set(observer) == {"commit", "tree", "files"} and observer["commit"] == OBSERVER and observer["tree"] == OBSERVER_TREE,
            "Frozen observer source differs")
    observer_paths = [TOOLS + p for p in ("timing_owner_priority_experiment.py", "timing_owner_priority_controls.py",
                                        "timing_application_wpr.py", "timing_wpr.py", "read_timing_specimen.py")]
    require(set(observer["files"]) == set(observer_paths), "Observer source population differs")
    for path, digest in observer["files"].items():
        require(hashlib.sha256(fixed_custody.blob(repo, OBSERVER, path)).hexdigest() == digest, "Observer Git input differs: " + path)
    application_paths = [TOOLS + p for p in ("run_fixed_work.py", "read_fixed_work.py")] + [
        "tools/ci/run_godot_regressions.py", "tools/ci/run_windows_godot_regressions.py",
        "godot/tests/probe_native_cadence_fixed_work.gd", "godot/tests/support/native_cadence_fixed_worker.gd"]
    require(set(document["application_tools"]) == set(application_paths), "Sealed application helper population differs")
    for path, digest in document["application_tools"].items():
        require(hashlib.sha256(fixed_custody.blob(repo, SOURCE, path)).hexdigest() == digest, "Application helper Git input differs: " + path)
    source = document["source"]
    require(set(source) == {"commit", "tree", "inputs"} and source["commit"] == SOURCE and source["tree"] == TREE
            and set(source["inputs"]) == set(inputs), "Sealed application source/input population differs")
    runtime = document["runtime"]
    require(runtime["runtime_source_commit"] == runtime["runtime_build_commit"] == SOURCE
            and runtime["native_source_inputs"] == producer["source_inputs"]
            and runtime["cybersand_runtime"] == {"path": fixed_custody.WINDOWS_NATIVE, "size": producer["windows_native_bytes"], "sha256": producer["windows_native_sha256"]}
            and runtime["rapier_runtime"] == {"path": fixed_custody.WINDOWS_RAPIER, "size": 9985536, "sha256": fixed_custody.WINDOWS_RAPIER_SHA}
            and runtime["runtime_provenance"] == {"path": "source-built-candidate-provenance.json", "sha256": producer["windows_manifest_sha256"]},
            "Actual runtime does not join genuine producer")
    eol = []
    for path, digest in source["inputs"].items():
        if path in (fixed_custody.WINDOWS_NATIVE, fixed_custody.WINDOWS_RAPIER):
            require(digest == (producer["windows_native_sha256"] if path == fixed_custody.WINDOWS_NATIVE else fixed_custody.WINDOWS_RAPIER_SHA),
                    "Materialized runtime input differs")
        elif digest != inputs[path]["git_sha256"]:
            rule = inputs[path]
            require(rule["text"] is True and rule["attributes"]["text"] in ("set", "auto")
                    and rule["attributes"]["eol"] in ("unspecified", "crlf") and rule["attributes"]["filter"] == "unspecified"
                    and digest == rule["windows_crlf_sha256"], "Application input differs beyond Git-permitted EOL: " + path)
            eol.append(path)
    require(len(eol) == 110 and all(source["inputs"][p] == h for p, h in producer["source_inputs"].items()),
            "Checkout or actual compiled-input identity changed")
    require(document["engine"] == fixed_custody.ENGINES["windows"], "Pinned engine differs")
    binaries = document["binary_identity"]
    expected = {"native": (producer["windows_native_sha256"], producer["windows_native_bytes"]),
                "rapier": (fixed_custody.WINDOWS_RAPIER_SHA, 9985536),
                "godot_engine": (document["engine"]["runtime_sha256"], 178485256),
                "godot_launcher": (document["engine"]["console_sha256"], 198152)}
    require(set(binaries) == set(expected), "Binary custody population changed")
    for name, (digest, size) in expected.items():
        row = binaries[name]
        require(set(row) == {"bytes", "path", "sha256"} and type(row["bytes"]) is int and row["bytes"] == size
                and row["sha256"] == digest and type(row["path"]) is str and PureWindowsPath(row["path"]).is_absolute(),
                "Actual runtime binary differs: " + name)
    project = PureWindowsPath(binaries["native"]["path"]).parents[3]
    require(PureWindowsPath(binaries["native"]["path"]) == project.parent / fixed_custody.WINDOWS_NATIVE
            and PureWindowsPath(binaries["rapier"]["path"]) == project.parent / fixed_custody.WINDOWS_RAPIER,
            "Actual application/native/Rapier path join")
    require([(g["fixture"], g["workers"]) for g in document["groups"]] == list(itertools.product(plan["fixtures"], plan["workers"])),
            "Complete original control group population/order")
    return {"project": str(project), "source_inputs": len(inputs), "compiled_inputs": len(producer["source_inputs"]),
            "exact_git_permitted_crlf_representations": len(eol), "original_scope_preserved": document["scope"],
            "independent_scope_correction": OBSERVED_SCOPE_CORRECTION}


def replay_group(fixed, document, group, base, project):
    require(set(group) == {"equal_physical_work", "executions", "fixed_work_speed_ratio", "fixture", "graphical", "platform", "status", "ticks", "warmup", "workers"},
            "Exact original control group schema")
    require(group["fixture"] in ("wall", "sand_water") and type(group["workers"]) is int and group["workers"] in (1, 4)
            and type(group["ticks"]) is int and group["ticks"] == 600 and type(group["warmup"]) is int and group["warmup"] == 120
            and group["platform"] == "windows" and group["graphical"] is document["plan"]["graphical"]
            and group["status"] == "PASSED_CONTROL" and group["equal_physical_work"] is True, "Original group work/status differs")
    rows = group["executions"]
    require(type(rows) is list and len(rows) == 4 and [r["assigned_policy"] for r in rows] == ORDER, "Original bounded intervention ABBA assignment")
    result = {"fixture": group["fixture"], "workers": group["workers"], "graphical": group["graphical"], "executions": []}
    ids, lifetimes, controllers, frequencies, before_values = set(), set(), set(), set(), []
    for ordinal, row in enumerate(rows):
        require(set(row) == {"assigned_policy", "binary_after", "control", "control_sha256", "directory", "execution_id", "failed",
                "marker_sha256", "order", "policy_validation", "process", "process_join", "raw_sha256", "readback", "selected_environment"},
                "Exact original execution receipt schema")
        require(type(row["order"]) is int and row["order"] == ordinal and row["failed"] is False
                and row["binary_after"] == document["binary_identity"], "Execution order/failure/binary custody")
        execution = row["execution_id"]
        require(type(execution) is str and re.fullmatch(r"[0-9a-f]{32}", execution) and execution not in ids, "Unique actual execution identity")
        ids.add(execution)
        label = f"{group['fixture']}-w{group['workers']}-{ordinal}-{ORDER[ordinal]}"
        require(row["directory"] == label, "Assigned evidence directory changed")
        directory = base / label
        raw, marker_path, control_path = [directory / name for name in ("actual-fixed-work.json", "trace-ready.json", "owner-policy-control.json")]
        require(sha(raw) == row["raw_sha256"] and sha(marker_path) == row["marker_sha256"] and sha(control_path) == row["control_sha256"],
                "Original raw/marker/control byte custody")
        control = load(control_path)
        require(control == row["control"], "Retained standalone and embedded control receipts differ")
        doc, marker = load(raw), load(marker_path)
        readback = fixed.read_fixed_work.read(raw, SOURCE)
        require(readback == row["readback"] and readback["execution_id"] == execution and readback["requested_arm"] == "observation"
                and readback["wait_policy_before"]["mode"] == readback["wait_policy_after"]["mode"] == "published_poll"
                and readback["native_wait_path_witness"]["available"] is False,
                "Actual native source/work/polling path or independent value readback differs")
        require(readback["platform"] == "Windows" and readback["graphical"] is group["graphical"]
                and readback["identity"]["fixture"] == group["fixture"] and readback["identity"]["workers_requested"] == group["workers"]
                and readback["identity"]["measured_ticks"] == 600 and readback["identity"]["warmup"] == 120,
                "Actual physical recipe/display differs")
        require(set(marker) == {"schema", "execution_id", "source_revision", "account"}
                and marker["schema"] == "cybersand.006b.fixed-work-trace-ready.v1" and marker["execution_id"] == execution
                and marker["source_revision"] == SOURCE and marker["account"] == doc["result"]["thread_accounting_begin"],
                "Warmup marker and actual native accounting identity differ")
        environment = row["selected_environment"]
        require(set(environment) == {"CYBERSAND_SOURCE_REVISION", "CYBERSAND_NATIVE_CADENCE_MODE", "CYBERSAND_CI_WATCHDOG_SCALE", "CYBERSAND_006B_TRACE_READY"}
                and environment["CYBERSAND_SOURCE_REVISION"] == SOURCE and environment["CYBERSAND_NATIVE_CADENCE_MODE"] == "published_poll"
                and environment["CYBERSAND_CI_WATCHDOG_SCALE"] == "1", "Actual launch environment differs")
        declared_marker = PureWindowsPath(environment["CYBERSAND_006B_TRACE_READY"])
        require(declared_marker.is_absolute() and declared_marker.name == "trace-ready.json" and declared_marker.parent.name == label,
                "Warmup marker escaped assigned evidence directory")
        # The exact raw argument is retained in the original command. Only its
        # pathname is independently joined to the assigned marker directory.
        process = row["process"]
        raw_flags = [s for s in process["command"] if s.startswith("--006b-output=")]
        require(len(raw_flags) == 1 and PureWindowsPath(raw_flags[0].split("=", 1)[1]) == declared_marker.parent / "actual-fixed-work.json",
                "Original output command/path assignment differs")
        case = fixed.companion_case(group, raw_flags[0].split("=", 1)[1], execution, "observation")
        expected_command = fixed.runner.case_command(document["binary_identity"]["godot_launcher"]["path"], case, platform="win32")
        path_index = expected_command.index("--path") + 1
        require(process["command"].count("--path") == 1 and PureWindowsPath(process["command"][path_index]) == PureWindowsPath(project),
                "Original application project differs from hashed binaries")
        expected_command[path_index] = process["command"][path_index]
        require(process["command"] == expected_command and process["requires_display"] is group["graphical"],
                "Complete original supervised command/driver/arm differs")
        process_readback = fixed_custody.inspect_process(fixed, process, directory, "test_native_cadence_fixed_work", 240,
                                                       "windows", document["binary_identity"])
        join = fixed.worker_process_join(doc, process)
        legacy = {k:v for k,v in join.items() if k != "native_owner_start_id"}
        require(row["process_join"] == legacy and all(type(row["process_join"][k]) is int for k in ("launcher_pid", "native_owner_process_id", "native_owner_thread_id")),
                "Frozen derived process join differs; creation is independently derived")
        lifetime = (join["native_owner_process_id"], join["native_owner_start_id"])
        require(lifetime not in lifetimes, "Reused actual application process lifetime")
        lifetimes.add(lifetime)
        validated = policy(control, ORDER[ordinal], execution, process, marker["account"])
        require(row["policy_validation"] == validated, "Original row policy validation differs")
        before_values.append(validated["before"])
        frequencies.add(control["frequency"])
        controllers.add((control["pre_write_process_join"]["controller_pid"], control["pre_write_process_join"]["controller_start_id"]))
        result["executions"].append({"execution_id":execution, "assigned_policy":ORDER[ordinal], "native_process_join":join,
            "native_thread_creation_filetime":control["native_owner"]["creation_filetime"], "policy":validated,
            "raw_sha256":sha(raw), "control_sha256":sha(control_path), "marker_sha256":sha(marker_path),
            "process":process_readback, "identity_sha256":readback["identity_sha256"],
            **{k:readback[k] for k in ("native_start_cadence_hz", "elapsed_seconds", "worker_cpu_ms", "worker_cpu_percent_of_core",
                "native_computation_ms", "native_start_intervals_ms", "deadline_error_ms", "backlog_resets", "application_frame_intervals_ms", "shutdown_ms")}})
    require(len(frequencies) == 1 and len(controllers) == 1 and all(v == before_values[0] for v in before_values),
            "Controller/QPC or original OS policy changed across ABBA")
    require(len({r["identity_sha256"] for r in result["executions"]}) == 1, "Actual fixed physical work differs")
    refs = [result["executions"][0], result["executions"][3]]
    changed = result["executions"][1:3]
    ratio = sum(r["elapsed_seconds"] for r in refs) / sum(r["elapsed_seconds"] for r in changed)
    require(group["fixed_work_speed_ratio"] == ratio, "Original full-work completion ratio differs")
    result.update(status="PASSED_BOUNDED_CONTROL", equal_physical_work=True, fixed_work_speed_ratio=ratio,
                  controller=list(next(iter(controllers))), qpc_frequency=next(iter(frequencies)),
                  reference_cadence_hz=[r["native_start_cadence_hz"] for r in refs],
                  changed_cadence_hz=[r["native_start_cadence_hz"] for r in changed],
                  reference_owner_cpu_ms=[r["worker_cpu_ms"] for r in refs],
                  changed_owner_cpu_ms=[r["worker_cpu_ms"] for r in changed],
                  production_selection=False, exact_intervention_measured_window_overlap_established=False)
    return result


def main(args):
    repo, root, producers = args.repo.resolve(), args.artifacts.resolve(), args.producer_artifacts.resolve()
    sys.path.insert(0, str(repo / TOOLS))
    import run_fixed_work as fixed
    require(sha(fixed.read_fixed_work.__file__) == hashlib.sha256(fixed_custody.blob(repo, SOURCE, TOOLS+"read_fixed_work.py")).hexdigest(),
            "Actual raw-value reader changed")
    require(sha(fixed.runner.__file__) == hashlib.sha256(fixed_custody.blob(repo, SOURCE, "tools/ci/run_godot_regressions.py")).hexdigest(),
            "Original supervisor diagnostic code changed")
    require(sha(fixed.windows.__file__) == hashlib.sha256(fixed_custody.blob(repo, SOURCE, "tools/ci/run_windows_godot_regressions.py")).hexdigest(),
            "Original Windows source/runtime identity code changed")
    require(subprocess.check_output(["git", "-C", str(repo), "rev-parse", OBSERVER+"^{tree}"], timeout=60).decode().strip() == OBSERVER_TREE,
            "Exact frozen observer tree differs")
    producer = fixed_custody.producer_identity(repo, producers, {r["id"]:r for r in load(producers/"artifact-index.json")})
    inputs = fixed_custody.git_hashes(repo, fixed.windows.INPUT_SCOPES)
    index = {r["id"]:r for r in load(root/"artifact-index.json")}
    report = {"schema":"cybersand.006b.independent-owner-control-replay.v1", "status":"READING",
              "reader_sha256":sha(__file__), "shared_custody_reader_sha256":sha(fixed_custody.__file__),
              "group_validator_sha256":sha(fixed.__file__), "raw_value_reader_sha256":sha(fixed.read_fixed_work.__file__),
              "source":SOURCE, "tree":TREE, "observer_source":OBSERVER, "observer_tree":OBSERVER_TREE,
              "producer":producer, "campaigns":[], "production_selection":False, "original_mature_qualification":False,
              "independent_scope_correction":OBSERVED_SCOPE_CORRECTION,
              "limits":["Only two observations per arm and no control of external host contention",
                  "Windows thread CPU accounting is coarse; no energy measurement", "No Ready-to-Running or timer-expiration attribution from this untraced controller",
                  "Bounded external controller is not a production owner-priority lifecycle implementation"]}
    for aid in args.artifact_id:
        custody = fixed_custody.artifact(root, index[aid])
        base = root/str(aid)/"owner-policy-control"
        path = base/"owner-policy-campaign.json"
        document = load(path)
        outer = outer_identity(document, repo, producer, inputs)
        imported = fixed_custody.inspect_process(fixed, document["import"], base/"00-import", "import", 1200,
                                                 "windows", document["binary_identity"])
        require(document["import"]["command"] == [document["binary_identity"]["godot_launcher"]["path"], "--headless", "--path",
                outer["project"], "--editor", "--quit"], "Original import command differs")
        groups = [replay_group(fixed, document, group, base, outer["project"]) for group in document["groups"]]
        all_rows = [r for g in groups for r in g["executions"]]
        require(len({r["execution_id"] for r in all_rows}) == len({(r["native_process_join"]["native_owner_process_id"],
            r["native_process_join"]["native_owner_start_id"]) for r in all_rows}) == 16,
            "Sixteen distinct actual process lifetimes/executions required")
        require(len({tuple(g["controller"]) for g in groups}) == 1 and len({g["qpc_frequency"] for g in groups}) == 1,
                "Controller/QPC changed across campaign")
        report["campaigns"].append({"artifact":custody, "original_campaign_sha256":sha(path), "host":document["host"],
            "graphical":document["plan"]["graphical"], "outer_identity":outer, "import":imported, "groups":groups,
            "actual_distinct_processes":16, "measured_native_ticks":9600, "warmup_native_ticks":1920,
            "original_records_modified":False, "status":"PASSED_BOUNDED_CONTROL"})
    require(len({c["graphical"] for c in report["campaigns"]}) == len(report["campaigns"]), "Repeated display cohort")
    report.update(status="PASSED_BOUNDED_CONTROL", actual_processes=16*len(report["campaigns"]),
                  balanced_groups=4*len(report["campaigns"]))
    require(not args.output.exists(), "Refusing to overwrite evidence")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":report["status"], "actual_processes":report["actual_processes"], "sha256":sha(args.output)}))


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",type=Path,required=True);p.add_argument("--artifacts",type=Path,required=True)
    p.add_argument("--producer-artifacts",type=Path,required=True)
    p.add_argument("--artifact-id",type=int,action="append",required=True)
    p.add_argument("--output",type=Path,required=True)
    main(p.parse_args())
