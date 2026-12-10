#!/usr/bin/env python3
"""Strict QPC-band reduction for an explicit owner-priority reversal trace.

Replay the original whole-worker decoder/reader first. Then join separately
authenticated policy API witnesses to three nonoverlapping scheduler bands.
Native tick/physical work and frame statistics retain their complete companion
scope; no Godot/QPC epoch mapping or per-band native cadence is invented.
"""
from __future__ import annotations
import argparse
from collections import Counter
import json
from pathlib import Path

import timing_application_etw as application_etw
import timing_priority_reversal_wpr as reversal
from timing_etw_read import digest, safe_file, validate_decoded
from timing_application_wpr import load
from read_timing_specimen import distribution, require


def validate_external_control(application, directory):
    require(application["external_policy_file"] == "priority-reversal-control.json", "Assigned reversal path changed")
    path = safe_file(directory, application["external_policy_file"])
    require(digest(path) == application["external_policy_sha256"], "Reversal control bytes changed")
    record = load(path)
    require(record == application["external_policy"] and record["execution_id"] == application["execution_id"]
        and record["source"] == application["source"]["commit"]
        and record["assigned_policy"] == application["external_policy_assignment"], "Reversal application/source/assignment join differs")
    validation = reversal.validate_reversal(record, application["capture"])
    require(validation == application["reversal_validation"], "Saved reversal validation changed")
    require(record["policy_control_file"] == "owner-policy-control.json", "Original policy controller path changed")
    controller = safe_file(directory, record["policy_control_file"])
    require(digest(controller) == record["policy_control_sha256"] and load(controller) == record["policy_control"],
            "Original bounded policy receipt changed")
    policy = record["policy_control"]
    require(policy["execution_id"] == application["execution_id"] and policy["source"] == application["source"]["commit"]
        and policy["pre_write_process_join"]["engine_process"] == application["process"]["engine_process"],
        "Policy operation belongs to a different source/process lifetime")
    require(application["plan"]["ticks"] == 1800 and application["plan"]["warmup"] == 120
        and application["mode"] == "published_poll" and application["trace_seconds"] == 12,
        "Reversal changed the sealed wait or work plan")
    return record, validation


def reduce_band(events, band, tid, frequency):
    begin, end = band["begin_qpc"], band["end_qpc"]
    selected = [r for r in events if begin <= r["timestamp"] <= end]
    detail = application_etw.reduce_worker(selected, frequency, tid)
    cycles = detail["complete_waiting_ready_running"]
    ready = [r["ready_to_running_ms"] for r in cycles]
    waiting = [r["waiting_to_ready_ms"] for r in cycles]
    seconds = (end - begin) / frequency
    incoming = [r for r in selected if r["opcode"] == 36 and r["new_tid"] == tid]
    report = {"begin_qpc": begin, "end_qpc": end, "seconds": seconds, "complete_waiting_ready_running": len(cycles),
        "waiting_to_ready_ms": distribution(waiting), "ready_to_running_ms": distribution(ready),
        "complete_ready_total_ms": sum(ready), "complete_waiting_total_ms": sum(waiting),
        "complete_ready_fraction_of_band": sum(ready) / (seconds * 1000),
        "long_ready": {str(threshold): {"count": sum(x >= threshold for x in ready),
            "count_per_second": sum(x >= threshold for x in ready) / seconds,
            "total_ms": sum(x for x in ready if x >= threshold)} for threshold in (1, 10, 25, 50)},
        "complete_preempted_ready": len(detail["complete_preempted_ready"]),
        "preempted_ready_ms": distribution([r["ready_ms"] for r in detail["complete_preempted_ready"]]),
        "complete_scheduled_running_ms": sum(r["scheduled_running_ms"] for r in detail["complete_scheduled_running_intervals"]),
        "running_scope": "Scheduled switch-in/out intervals, including intervening interrupts; not GetThreadTimes CPU",
        "switch_in_priorities": dict(Counter(r["new_priority"] for r in incoming)),
        "switch_in_cpus": dict(Counter(r["cpu"] for r in incoming)),
        "unknown_offcpu_intervals": len(detail["unknown_offcpu"]),
        "refused_or_boundary_intervals": len(detail["refused_or_boundary_intervals"]),
        "orphan_ready_events": detail["orphan_ready_events"], "orphan_switch_in_events": detail["orphan_switch_in_events"],
        "per_band_native_cadence_measured": False, "timer_expiration_observed": False}
    return report, detail


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--application", type=Path, required=True)
    p.add_argument("--application-root", type=Path, required=True)
    p.add_argument("--decoder", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--decoded", type=Path)
    p.add_argument("--replay-join", type=Path, help="Retained original whole-worker ETW join")
    args = p.parse_args(argv)
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    receipt = output / "priority-reversal-join.json"
    report = {"schema": "cybersand.006b.priority-reversal-join.v1", "status": "READING", "reader_sha256": digest(Path(__file__)),
        "performance_admission": False, "production_selection": False, "godot_qpc_epochs_joined": False,
        "timer_expiration_observed": False, "same_process_intervention": True}
    try:
        original_args = ["--application", str(args.application), "--application-root", str(args.application_root),
                         "--decoder", str(args.decoder), "--output", str(output / "whole-worker")]
        require((args.decoded is None) == (args.replay_join is None), "Portable replay requires original decoded data and receipt")
        if args.decoded is not None:
            original_args += ["--decoded", str(args.decoded), "--replay-join", str(args.replay_join)]
        require(application_etw.main(original_args) == 0, "Original whole-worker scheduler admission failed")
        application = load(args.application)
        record, validation = validate_external_control(application, args.application.parent)
        whole_path = output / "whole-worker/application-etw-join.json"; whole = load(whole_path)
        decoded = args.decoded if args.decoded is not None else output / "whole-worker/scheduler-events.jsonl"
        header, terminal, events = validate_decoded(decoded)
        require(header["schema"] == 2 and header["frequency"] == record["frequency"], "Raw QPC event domain changed")
        report.update(application_sha256=digest(args.application), source=application["source"]["commit"],
            tree=application["source"]["tree"], external_policy_sha256=application["external_policy_sha256"],
            assigned_policy=record["assigned_policy"], validation=validation, native_owner=record["native_owner"],
            whole_worker_join=whole_path.relative_to(output).as_posix(), whole_worker_join_sha256=digest(whole_path),
            decoded_sha256=digest(decoded), etl_sha256=whole["etl_sha256"], decoder_sha256=digest(args.decoder),
            decoder_executed_this_run=args.decoded is None, etw_header=header, etw_terminal=terminal,
            complete_companion_readback=whole["complete_companion_readback"], bands={})
        for label in ("pre", "intervention", "post"):
            metrics, details = reduce_band(events, record["bands"][label], record["native_owner"]["thread_id"], record["frequency"])
            detail_path = output / (label + "-scheduler-intervals.json")
            detail_path.write_text(json.dumps(details, indent=2, sort_keys=True) + "\n")
            report["bands"][label] = dict(metrics, details=detail_path.name, details_sha256=digest(detail_path))
        require(all(row["complete_waiting_ready_running"] > 0 for row in report["bands"].values()), "A reversal band lacks complete scheduler cycles")
        report.update(status="REVERSAL_SCHEDULER_BANDS_OBSERVED", interpretation="The authenticated same owner executes unchanged published polling throughout. "
            "Actual policy API boundaries define pre/intervention/post QPC bands; boundary-crossing or ambiguous scheduler chains are excluded. "
            "Waiting-to-Ready and Ready-to-Running remain distinct. The complete 1800-tick physical work/frame/cadence record has a separate Godot clock "
            "and is not apportioned into these bands. Reference and intervention processes require an independent same-work comparison; no production benefit is selected here.")
    except Exception as error:
        report.update(status="UNQUALIFIED", error=repr(error))
    receipt.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": report["status"], "receipt": str(receipt)}))
    return int(report["status"] != "REVERSAL_SCHEDULER_BANDS_OBSERVED")


if __name__ == "__main__":
    raise SystemExit(main())
