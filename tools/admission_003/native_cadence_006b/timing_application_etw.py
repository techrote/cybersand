#!/usr/bin/env python3
"""Read whole-worker scheduler evidence from a bounded actual Main trace.

No Godot/QPC epoch equivalence, per-timer wait attribution or timer-expiration
timestamp is assumed. The complete companion's physical work and cadence are
reported separately from the partial QPC trace observation window.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import json
import os
from pathlib import Path, PureWindowsPath
import subprocess

from read_timing_specimen import distribution, require
from timing_application_wpr import application_tool_identity, application_tools, load, marker_identity
from timing_etw_read import digest, integer, rows, safe_file, validate_decoded


def ordered_pair(a, b):
    return b["timestamp"] > a["timestamp"] and (a["cpu"] == b["cpu"] or b["timestamp"] - a["timestamp"] > 1)


def reduce_worker(events, frequency, tid):
    """Admit complete intervals individually; preserve boundary/ambiguity loss."""
    selected = sorted([e for e in events if e["new_tid"] == tid or e["opcode"] == 36 and e["old_tid"] == tid],
                      key=lambda e: e["timestamp"])
    pending = None
    cycles, preemptions, unknown, refusals = [], [], [], []
    running_start = None
    running_intervals = []
    orphan_ready = orphan_in = 0
    for event in selected:
        if event["opcode"] == 50:
            if pending is None:
                orphan_ready += 1
            elif pending["out"]["old_state"] == 5 and pending.get("ready") is None:
                pending["ready"] = event
            elif pending["out"]["old_state"] != 1:
                pending["issues"].append("unexpected or duplicate ReadyThread")
            continue
        if event["old_tid"] == tid:
            if running_start is not None:
                if running_start["cpu"] == event["cpu"] and ordered_pair(running_start, event):
                    running_intervals.append({"switch_in_qpc": running_start["timestamp"],
                        "switch_out_qpc": event["timestamp"], "cpu": event["cpu"],
                        "scheduled_running_ms": (event["timestamp"]-running_start["timestamp"])*1000/frequency})
                else:
                    refusals.append({"reason": "unjoined running CPU/order", "in": running_start, "out": event})
                running_start = None
            if pending is not None:
                refusals.append({"reason": "switch-out before preceding interval completed", "interval": pending})
            pending = {"out": event, "issues": []}
        if event["new_tid"] != tid:
            continue
        if pending is None:
            orphan_in += 1
            running_start = event
            continue
        out, ready = pending["out"], pending.get("ready")
        chain = [out, ready, event] if ready is not None else [out, event]
        if not all(ordered_pair(a, b) for a, b in zip(chain, chain[1:])):
            pending["issues"].append("nonpositive or cross-CPU one-QPC-tick ambiguous interval")
        if pending["issues"]:
            refusals.append({"reason": "ambiguous/inconsistent interval", "interval": pending, "in": event})
        elif out["old_state"] == 5 and ready is not None:
            cycles.append({"switch_out_qpc": out["timestamp"], "ready_qpc": ready["timestamp"],
                "switch_in_qpc": event["timestamp"], "waiting_to_ready_ms": (ready["timestamp"]-out["timestamp"])*1000/frequency,
                "ready_to_running_ms": (event["timestamp"]-ready["timestamp"])*1000/frequency,
                "switch_out_cpu": out["cpu"], "switch_in_cpu": event["cpu"], "ready_event_cpu": ready["cpu"],
                "wait_reason": out["old_reason"], "priority_before": out["old_priority"], "priority_after": event["new_priority"],
                "ideal_processor_byte_before": out["old_ideal_cpu"], "ready_adjust_reason": ready["adjust_reason"],
                "ready_adjust_increment": ready["adjust_increment"], "ready_flags": ready["ready_flags"],
                "readier_header_pid": ready["header_pid"], "readier_header_tid": ready["header_tid"],
                "readier_cause_identified": False})
        elif out["old_state"] == 1:
            preemptions.append({"switch_out_qpc": out["timestamp"], "switch_in_qpc": event["timestamp"],
                "ready_ms": (event["timestamp"]-out["timestamp"])*1000/frequency,
                "switch_out_cpu": out["cpu"], "switch_in_cpu": event["cpu"], "old_reason": out["old_reason"],
                "priority_before": out["old_priority"], "priority_after": event["new_priority"]})
        else:
            unknown.append({"switch_out_qpc": out["timestamp"], "switch_in_qpc": event["timestamp"],
                "old_state": out["old_state"], "old_reason": out["old_reason"],
                "offcpu_ms": (event["timestamp"]-out["timestamp"])*1000/frequency,
                "ready_missing_for_waiting": out["old_state"] == 5})
        pending = None
        running_start = event
    if pending is not None:
        refusals.append({"reason": "incomplete end-of-window interval", "interval": pending})
    return {"selected_events": len(selected), "complete_waiting_ready_running": cycles,
            "complete_preempted_ready": preemptions, "unknown_offcpu": unknown,
            "refused_or_boundary_intervals": refusals, "orphan_ready_events": orphan_ready,
            "orphan_switch_in_events": orphan_in, "complete_scheduled_running_intervals": running_intervals}


def context_intervals(events, identities, cycles, frequency, limit=12):
    """Observed running occupants during longest Ready intervals, all CPUs.

    This does not identify eligible processors or priority/affinity policy.
    Adjacent CSwitch transitions must agree on the intervening running TID.
    """
    cpus = defaultdict(list)
    for event in events:
        if event["opcode"] == 36:
            cpus[event["cpu"]].append(event)
    segments = {}
    for cpu, switches in cpus.items():
        switches.sort(key=lambda e: e["timestamp"])
        segments[cpu] = [(a, b) for a, b in zip(switches, switches[1:])
                         if a["timestamp"] < b["timestamp"]]
    pids = defaultdict(set)
    for identity in identities:
        pids[identity["thread_id"]].add(identity["process_id"])
    result = []
    for cycle in sorted(cycles, key=lambda c: c["ready_to_running_ms"], reverse=True)[:limit]:
        start, end = cycle["ready_qpc"], cycle["switch_in_qpc"]
        row = {"ready_qpc": start, "switch_in_qpc": end, "ready_ms": cycle["ready_to_running_ms"],
               "eventual_switch_in_cpu": cycle["switch_in_cpu"], "cpu_observations": [],
               "processor_eligibility_known": False, "policy_cause_identified": False}
        for cpu, spans in sorted(segments.items()):
            occupants = Counter()
            invalid = 0
            for a, b in spans:
                lo, hi = max(start, a["timestamp"]), min(end, b["timestamp"])
                if hi <= lo:
                    continue
                if a["new_tid"] != b["old_tid"]:
                    invalid += hi-lo
                    continue
                occupants[(a["new_tid"], a["new_priority"])] += hi-lo
            covered = sum(occupants.values())
            row["cpu_observations"].append({"cpu": cpu, "known_covered_ms": covered*1000/frequency,
                "unjoined_transition_ms": invalid*1000/frequency,
                "uncovered_boundary_ms": max(0, end-start-covered-invalid)*1000/frequency,
                "occupants": [{"thread_id": tid, "observed_process_ids": sorted(pids[tid]),
                    "process_identity_unambiguous": len(pids[tid]) == 1, "observed_switch_in_priority": priority,
                    "running_ms": ticks*1000/frequency} for (tid, priority), ticks in occupants.most_common()]})
        result.append(row)
    return result


def validate_priority_snapshot(snapshot):
    require(type(snapshot) is dict and set(snapshot) == {"begin_qpc", "end_qpc", "process_query", "scope",
        "relative_thread_priority", "dynamic_boost_disabled", "process_priority_class"}, "Policy snapshot schema")
    integer(snapshot["begin_qpc"], "policy begin", 1)
    integer(snapshot["end_qpc"], "policy end", snapshot["begin_qpc"])
    require(type(snapshot["scope"]) is str, "Policy scope must be explicit text")
    query = snapshot["process_query"]
    require(type(query) is dict and set(query) == {"available", "access_mask", "error"}
            and type(query["available"]) is bool and type(query["access_mask"]) is int
            and query["access_mask"] == 0x1000, "Read-only process query schema")
    require(query["error"] is None or type(query["error"]) is int and 0 <= query["error"] <= 0xffffffff, "Process query error type")
    require(not query["available"] or query["error"] == 0, "Successful process query has failure code")
    for key in ("relative_thread_priority", "dynamic_boost_disabled", "process_priority_class"):
        value = snapshot[key]
        require(type(value) is dict and set(value) == {"available", "value", "error", "reason"}
                and type(value["available"]) is bool and type(value["reason"]) is str, "Read-only policy query schema")
        require(value["error"] is None or type(value["error"]) is int and 0 <= value["error"] <= 0xffffffff, "Policy error type")
        if value["available"]:
            require(type(value["error"]) is int and value["error"] == 0 and value["reason"] == "", "Successful policy query has failure code")
            if key == "dynamic_boost_disabled":
                require(type(value["value"]) is bool, "Boost disabled is a boolean")
            elif key == "relative_thread_priority":
                require(type(value["value"]) is int and value["value"] in {-15, -7, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 15},
                        "Unsupported Win32 relative thread priority")
            else:
                require(query["available"] and type(value["value"]) is int
                        and value["value"] in {0x20, 0x40, 0x80, 0x100, 0x4000, 0x8000}, "Unsupported Win32 process priority class")
        else:
            require(value["value"] is None and value["reason"], "Unavailable policy query falsely supplies a value")


def validate_application(path, application_root):
    fixed = application_tools(application_root)
    report = load(path)
    require(report["schema"] == "cybersand.006b.application-trace.v1" and report["status"] == "CAPTURED_UNDECODED",
            "Application capture incomplete")
    require(report["performance_admission"] is False and report["original_mature_qualification"] is False
            and report["application_qualification"] is False and report["errors"] == [], "Diagnostic scope changed")
    plan = report["plan"]
    require(set(plan) == {"fixture", "workers", "ticks", "warmup", "graphical", "platform"}
            and plan["fixture"] in {"wall", "sand_water"} and plan["platform"] == "windows"
            and type(plan["graphical"]) is bool, "Unexpected application plan")
    for name, low, high in (("workers", 1, 32), ("ticks", 2, 3600), ("warmup", 2, 600)):
        integer(plan[name], name, low, high)
    integer(report["trace_seconds"], "trace_seconds", 1, 60)
    process = report["process"]
    require(report["process_failed"] is False and process["status"] == "passed" and type(process["returncode"]) is int
            and process["returncode"] == 0 and process["natural_completion"] is True and not process["diagnostic_error"],
            "Original supervised application did not complete naturally")
    require(report["binary_before"] == report["binary_after"], "Actual binary changed")
    binaries, runtime, engine = report["binary_before"], report["runtime"], report["engine"]
    require(set(binaries) == {"godot_launcher", "godot_engine", "native", "rapier"}, "Binary population changed")
    require(binaries["native"]["sha256"] == runtime["cybersand_runtime"]["sha256"]
            and binaries["rapier"]["sha256"] == runtime["rapier_runtime"]["sha256"]
            and binaries["godot_launcher"]["sha256"] == engine["console_sha256"]
            and binaries["godot_engine"]["sha256"] == engine["runtime_sha256"],
            "Observed binary table differs from retained producer/engine identities")
    source = report["source"]["commit"]
    require(application_tool_identity(fixed) == report["application_tools"], "Archived application tools differ")
    directory = path.parent
    require(report["raw_file"] == "case/actual-fixed-work.json" and report["marker_file"] == "trace-ready.json"
            and report["capture_file"] == "capture/application-wpr-capture.json", "Assigned evidence paths changed")
    raw = directory / report["raw_file"]
    marker_path = directory / report["marker_file"]
    capture_path = directory / report["capture_file"]
    require(digest(raw) == report["raw_sha256"] and digest(marker_path) == report["marker_sha256"]
            and digest(capture_path) == report["capture_sha256"], "Application evidence bytes changed")
    parsed = fixed.read_fixed_work.read(raw, source)
    require(parsed == report["readback"], "Completed actual work readback changed")
    document = load(raw)
    require(fixed.worker_process_join(document, process) == report["worker_process_join"], "Supervised native owner PID join changed")
    marker = load(marker_path)
    account = marker_identity(marker, report["execution_id"], source)
    require(account == document["result"]["thread_accounting_begin"], "Marker differs from actual warmup accounting")
    require(document["execution_id"] == report["execution_id"] and document["fixture"] == plan["fixture"]
            and document["workers_requested"] == plan["workers"] and document["ticks_requested"] == plan["ticks"]
            and document["warmup_requested"] == plan["warmup"] and parsed["graphical"] is plan["graphical"], "Application plan mismatch")
    require(report["mode"] in {"published_poll", "native_inner_poll", "interruptible_sliced_deadline"}
            and parsed["wait_policy_after"]["mode"] == report["mode"], "Requested scheduling path did not execute")
    arm = "reference" if report["mode"] == "published_poll" else "candidate"
    require(document["requested_arm"] == arm, "Application arm mismatch")
    original_root = PureWindowsPath(report["evidence_root"])
    require(original_root.is_absolute(), "Original Windows evidence root missing")
    original_raw = str(original_root / "case" / "actual-fixed-work.json")
    case = fixed.companion_case(plan, original_raw, report["execution_id"], arm)
    expected = fixed.runner.case_command(report["binary_before"]["godot_launcher"]["path"], case, platform="win32")
    expected[expected.index("--path")+1] = report["project_path"]
    require(process["command"] == expected and process["timeout_seconds"] == 240
            and process["requires_display"] is plan["graphical"], "Original command/watchdog mismatch")
    environment = report["selected_environment"]
    require(environment == {"CYBERSAND_NATIVE_CADENCE_MODE": report["mode"], "CYBERSAND_SOURCE_REVISION": source,
        "CYBERSAND_CI_WATCHDOG_SCALE": "1", "CYBERSAND_006B_TRACE_READY": str(original_root / "trace-ready.json")},
        "Observed diagnostic environment mismatch")
    capture = load(capture_path)
    require(capture == report["capture"] and capture["schema"] == "cybersand.006b.application-wpr-capture.v1"
            and capture["status"] == "CAPTURED_UNDECODED" and capture["start_acknowledged"] is True
            and capture["stop_acknowledged"] is True and capture["owned_session_after_stop"] == "idle"
            and capture["thread_handle_closed"] is True and capture["application_complete_at_begin"] is False,
            "Owned trace/worker lifetime not authenticated")
    require(capture["default_session_before"] == "idle" and capture["profile"] == "GeneralProfile.Verbose"
            and capture["logging_mode"] == "Memory" and capture["application_qualification"] is False
            and capture["performance_admission"] is False, "Owned diagnostic session scope changed")
    integer(capture["window_limit_seconds"], "trace window request", 1, 60)
    require(capture["window_limit_seconds"] == report["trace_seconds"]
            and capture["stop_reason"] in {"application_completed", "bounded_window_elapsed"}, "Trace bound/retirement mismatch")
    require(capture["marker"] == marker and capture["marker_sha256"] == digest(marker_path)
            and capture["execution_id"] == report["execution_id"] and capture["source_revision"] == source,
            "Trace marker identity mismatch")
    owner = capture["native_owner"]
    require(set(owner) == {"thread_id", "process_id", "creation_filetime", "access_mask", "handle_retained_through_trace"},
            "Live owner schema")
    integer(owner["thread_id"], "live thread", 1, 0xffffffff)
    integer(owner["process_id"], "live process", 1, 0xffffffff)
    require(owner["thread_id"] == account["thread_id"] and owner["process_id"] == account["process_id"]
            and owner["handle_retained_through_trace"] is True and type(owner["access_mask"]) is int and owner["access_mask"] == 0x0800,
            "Live read-only worker witness mismatch")
    integer(owner["creation_filetime"], "thread creation", 1)
    integer(capture["frequency"], "QPC frequency", 1)
    integer(capture["begin_qpc"], "trace begin", 1)
    integer(capture["end_qpc"], "trace end", capture["begin_qpc"]+1)
    for label in ("priority_before", "priority_after"):
        if label not in capture:
            continue  # Original v1 capture has no optional read-only snapshots.
        snapshot = capture[label]
        validate_priority_snapshot(snapshot)
    trace = safe_file(capture_path.parent, capture["trace"]["file"])
    require(digest(trace) == capture["trace"]["sha256"] and trace.stat().st_size == capture["trace"]["bytes"], "ETL custody changed")
    return report, capture, trace, parsed


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application", type=Path, required=True)
    parser.add_argument("--application-root", type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument("--decoder", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--decoded", type=Path)
    parser.add_argument("--replay-join", type=Path)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    destination = output / "application-etw-join.json"
    report = {"schema": "cybersand.006b.application-etw-join.v1", "status": "READING",
              "reader_sha256": digest(Path(__file__)), "application_qualification": False,
              "performance_admission": False, "timer_expiration_observed": False,
              "timer_api_attribution": False, "godot_qpc_epochs_joined": False,
              "policy_cause_identified": False}
    try:
        application_path = args.application.resolve()
        application, capture, etl, physical = validate_application(application_path, args.application_root)
        tid, pid = capture["native_owner"]["thread_id"], capture["native_owner"]["process_id"]
        begin, end = capture["begin_qpc"], capture["end_qpc"]
        decoder = args.decoder.resolve()
        require(decoder.is_file(), "Retained actual Windows decoder binary missing")
        replay = args.decoded is not None
        require(replay == (args.replay_join is not None), "Portable replay needs decoded file and original successful receipt")
        decoded = args.decoded.resolve() if replay else output / "scheduler-events.jsonl"
        report.update(application_sha256=digest(application_path), etl_sha256=digest(etl), decoder_sha256=digest(decoder),
                      source=application["source"], binary_identity=application["binary_after"],
                      retained_decode_replay=replay, decoder_executed_this_run=not replay,
                      observation_scope={"thread_id": tid, "process_id": pid, "begin_qpc": begin, "end_qpc": end,
                                         "frequency": capture["frequency"], "scope": "Partial whole-worker QPC window"})
        if replay:
            original = load(args.replay_join)
            require(original["schema"] == report["schema"] and original["decoder_returncode"] == 0
                    and all(original[k] == report[k] for k in ("application_sha256", "etl_sha256", "decoder_sha256"))
                    and original["decoded_sha256"] == digest(decoded), "Retained decode custody mismatch")
            report.update(decoder_returncode=0, original_join_sha256=digest(args.replay_join))
        else:
            require(os.name == "nt", "Fresh ETL decoding requires actual Windows")
            command = [str(decoder), str(etl), str(decoded), f"{tid},{begin},{end}", "--priority-context"]
            report["command"] = command
            process = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
            (output / "decoder.log").write_bytes(process.stdout)
            report["decoder_returncode"] = process.returncode
            require(process.returncode == 0, "Actual Windows decoder failed")
        report["decoded_sha256"] = digest(decoded)
        header, terminal, events = validate_decoded(decoded)
        require(header["schema"] == 2 and header["frequency"] == capture["frequency"], "Full context/raw QPC domain missing")
        identities = [r for r in rows(decoded) if r["kind"] == "thread_identity"]
        owner_identities = [r for r in identities if r["thread_id"] == tid]
        require(owner_identities and {r["process_id"] for r in owner_identities} == {pid}, "ETW thread/PID identity ambiguous or absent")
        require(not any(begin <= r["timestamp"] <= end and r["opcode"] == 1 for r in owner_identities),
                "Owner TID starts anew inside observed window")
        scoped = [e for e in events if begin <= e["timestamp"] <= end]
        reduced = reduce_worker(scoped, header["frequency"], tid)
        cycles = reduced["complete_waiting_ready_running"]
        preemptions = reduced["complete_preempted_ready"]
        details = output / "worker-scheduler-intervals.json"
        details.write_text(json.dumps(reduced, indent=2, sort_keys=True)+"\n")
        priority = context_intervals(scoped, identities, cycles, header["frequency"])
        context = output / "long-ready-cpu-context.json"
        context.write_text(json.dumps(priority, indent=2, sort_keys=True)+"\n")
        switched_in = [e for e in scoped if e["opcode"] == 36 and e["new_tid"] == tid]
        switched_out = [e for e in scoped if e["opcode"] == 36 and e["old_tid"] == tid]
        readied = [e for e in scoped if e["opcode"] == 50 and e["new_tid"] == tid]
        report.update(etw_header=header, etw_terminal=terminal, owner_identity_events=owner_identities,
            complete_waiting_ready_running=len(cycles), complete_preempted_ready=len(preemptions),
            waiting_to_ready_ms=distribution([c["waiting_to_ready_ms"] for c in cycles]),
            ready_to_running_ms=distribution([c["ready_to_running_ms"] for c in cycles]),
            preempted_ready_ms=distribution([c["ready_ms"] for c in preemptions]),
            scope_seconds=(end-begin)/header["frequency"], unknown_offcpu_intervals=len(reduced["unknown_offcpu"]),
            refused_or_boundary_intervals=len(reduced["refused_or_boundary_intervals"]),
            orphan_ready_events=reduced["orphan_ready_events"], orphan_switch_in_events=reduced["orphan_switch_in_events"],
            complete_scheduled_running_ms=sum(row["scheduled_running_ms"] for row in reduced["complete_scheduled_running_intervals"]),
            scheduled_running_scope="Complete switch-in/out pairs only; includes intervening interrupts, excludes trace boundary fragments; not GetThreadTimes CPU accounting",
            read_only_priority_before=capture.get("priority_before"), read_only_priority_after=capture.get("priority_after"),
            priority_context={"switch_in_cpus": dict(Counter(e["cpu"] for e in switched_in)),
                "switch_in_priorities": dict(Counter(e["new_priority"] for e in switched_in)),
                "switch_out_priorities": dict(Counter(e["old_priority"] for e in switched_out)),
                "ready_adjust_reason_increment": dict(Counter(f"{e['adjust_reason']}:{e['adjust_increment']}" for e in readied)),
                "old_wait_reasons": dict(Counter(e["old_reason"] for e in switched_out)),
                "consecutive_switch_in_cpu_changes": sum(a["cpu"] != b["cpu"] for a, b in zip(switched_in, switched_in[1:]))},
            details=details.name, details_sha256=digest(details), context=context.name, context_sha256=digest(context),
            complete_companion_readback=physical,
            interpretation="Whole-worker complete Waiting/Ready/Running chains inside the bounded raw-QPC trace. "
                "Waiting causes and timer expiration remain unidentified. Ready-to-Running is observed dispatcher latency. "
                "Native cadence/CPU/work readback covers the separate complete companion interval; its Godot epoch is not mapped "
                "to this partial ETW window. Observed priorities and CPU occupants do not establish processor eligibility or policy cause.")
        report["status"] = "APPLICATION_SCHEDULER_INTERVALS_OBSERVED" if cycles else "INSUFFICIENT_COMPLETE_CYCLES"
    except Exception as error:
        report.update(status="UNQUALIFIED", error=repr(error))
    destination.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print(json.dumps({"status": report["status"], "receipt": str(destination)}))
    return 0 if report["status"] == "APPLICATION_SCHEDULER_INTERVALS_OBSERVED" else 1


if __name__ == "__main__":
    raise SystemExit(main())
