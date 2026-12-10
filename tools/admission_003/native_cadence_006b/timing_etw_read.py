#!/usr/bin/env python3
"""Join decoded ReadyThread/CSwitch records to exact specimen QPC API boundaries.

This does not observe a timer-expiration event. A ReadyThread event within a
successful owned timer wait supplies an observed scheduler transition, whose
causal readier remains unidentified without stack/timer-specific evidence.
"""
from __future__ import annotations

import argparse
import bisect
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import subprocess

from read_timing_specimen import distribution, object_without_duplicates, read, require


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def safe_file(directory, name):
    require(type(name) is str and Path(name).name == name, "expected one local file name")
    path = directory / name
    require(path.is_file(), "required local file absent: " + name)
    return path


def rows(path):
    return [json.loads(line, object_pairs_hook=object_without_duplicates) for line in path.read_bytes().splitlines()]


def integer(value, label, low=0, high=(1 << 64) - 1):
    require(type(value) is int and low <= value <= high, "invalid integer: " + label)


def validate_decoded(path):
    records = rows(path)
    require(len(records) >= 2, "missing ETW header/terminal")
    h, end = records[0], records[-1]
    header_fields = {"kind", "schema", "raw_timestamps", "clock_type", "frequency", "events_lost", "buffers_lost",
                     "processors", "provider_version", "timer_expiration_observed"}
    terminal_fields = {"kind", "process_trace_result", "close_trace_result", "total_events", "thread_events",
                       "ready_events", "switch_events", "selected_events", "truncated", "property_errors"}
    require(type(h) is dict and type(h.get("schema")) is int and h["schema"] in {1, 2}, "wrong ETW schema")
    context = h["schema"] == 2
    if context:
        header_fields.add("priority_context")
        terminal_fields.add("selected_identities")
    require(set(h) == header_fields and h.get("kind") == "header",
            "wrong ETW header")
    require(type(end) is dict and set(end) == terminal_fields and end.get("kind") == "terminal", "wrong ETW terminal")
    for key in ("schema", "clock_type", "frequency", "events_lost", "buffers_lost", "processors", "provider_version"):
        integer(h[key], key)
    require(h["raw_timestamps"] is True and h["clock_type"] == 1 and h["frequency"] > 0,
            "ETW clock is not authenticated raw QPC")
    require(h["processors"] > 0, "ETW processor count absent")
    require(h["timer_expiration_observed"] is False, "decoder cannot claim timer expiration")
    if context:
        require(h["priority_context"] is True, "v2 context must be explicit")
    require(h["events_lost"] == h["buffers_lost"] == 0, "trace lost events/buffers")
    for key in ("process_trace_result", "close_trace_result", "total_events", "thread_events", "ready_events",
                "switch_events", "selected_events"):
        integer(end[key], key)
    require(end["process_trace_result"] == end["close_trace_result"] == 0 and end["truncated"] is False and
            end["property_errors"] == [], "ETW decoding incomplete or failed")
    body = records[1:-1]
    require(all(type(row) is dict for row in body), "ETW records must be objects")
    identities = [row for row in body if row.get("kind") == "thread_identity"]
    events = [row for row in body if row.get("kind") != "thread_identity"]
    if context:
        integer(end["selected_identities"], "selected_identities")
        require(len(identities) == end["selected_identities"], "ETW identity count mismatch")
    else:
        require(not identities, "v1 decoder cannot contain identity records")
    require(len(events) == end["selected_events"], "ETW event count mismatch")
    require(len(body) <= 1_000_000, "decoder record bound exceeded")
    require(end["total_events"] >= end["thread_events"] >= end["ready_events"] + end["switch_events"] >= len(events),
            "ETW population counters inconsistent")
    if context:
        require(len(events) == end["ready_events"] + end["switch_events"] and
                end["thread_events"] >= len(body), "full scheduling context incomplete")
    fields = {"kind", "timestamp", "opcode", "version", "cpu", "new_tid", "old_tid", "header_tid", "header_pid",
              "old_state", "old_reason", "ready_flags"}
    if context:
        fields |= {"new_priority", "old_priority", "old_ideal_cpu", "adjust_reason", "adjust_increment"}
    for event in events:
        require(type(event) is dict and set(event) == fields and event["kind"] == "event", "bad ETW event schema")
        for key, value in event.items():
            if key == "kind":
                continue
            signed_byte = key in {"old_state", "old_reason", "ready_flags", "new_priority", "old_priority",
                                  "old_ideal_cpu", "adjust_reason", "adjust_increment"}
            integer(value, key, -128 if signed_byte else 0, 127 if signed_byte else (1 << 64) - 1)
        require(event["opcode"] in {36, 50}, "unsupported ETW event")
        require(event["timestamp"] > 0 and event["version"] <= 255 and event["cpu"] <= 255, "invalid ETW header field")
        require(all(event[key] <= 0xffffffff for key in ("new_tid", "old_tid", "header_tid", "header_pid")),
                "thread/process identifier overflow")
        if context:
            if event["opcode"] == 50:
                require(event["old_tid"] == event["old_state"] == event["old_reason"] == event["new_priority"] ==
                        event["old_priority"] == event["old_ideal_cpu"] == 0, "ReadyThread has switch-only fields")
            else:
                require(event["ready_flags"] == event["adjust_reason"] == event["adjust_increment"] == 0,
                        "CSwitch has ready-only fields")
    for identity in identities:
        require(set(identity) == {"kind", "timestamp", "opcode", "thread_id", "process_id"}, "wrong identity schema")
        integer(identity["timestamp"], "identity timestamp", 1)
        integer(identity["opcode"], "identity opcode", 1, 4)
        integer(identity["thread_id"], "identity thread", 0, 0xffffffff)
        integer(identity["process_id"], "identity process", 0, 0xffffffff)
    return h, end, events


def reduce_wait(sample, relevant, frequency, tid):
    """Track complete off-CPU intervals only; retain every incomplete transition."""
    state = "running"
    block = ready = out = None
    current_readier = None
    issues = []
    cycles = []
    preemptions = []
    unknown_offcpu = []
    # Equal cross-CPU QPC stamps have ambiguous sub-tick order. No arbitrary
    # priority sorting is used to turn a tied group into an exact causal join.
    if any(a["timestamp"] == b["timestamp"] for a, b in zip(relevant, relevant[1:])):
        return {"wait_index": sample["index"], "status": "AMBIGUOUS_EQUAL_TIMESTAMPS", "events": relevant,
                "ready_cycles": [], "ready_preemptions": [], "unknown_offcpu": [], "issues": ["equal timestamps"]}
    if any(a["cpu"] != b["cpu"] and b["timestamp"] - a["timestamp"] <= 1
           for a, b in zip(relevant, relevant[1:])):
        return {"wait_index": sample["index"], "status": "AMBIGUOUS_CROSS_CPU_ORDER", "events": relevant,
                "ready_cycles": [], "ready_preemptions": [], "unknown_offcpu": [],
                "issues": ["cross-CPU event separation within one QPC tick"]}
    for event in relevant:
        when = event["timestamp"]
        if event["opcode"] == 50:
            if state == "waiting":
                ready = when
                state = "ready_from_wait"
                current_readier = event
            elif state == "preempted_ready":
                # A thread already switched out Ready needs no unblocking
                # attribution. Keep its ReadyThread as diagnostic context.
                pass
            else:
                issues.append("ReadyThread without one preceding Waiting switch-out")
                state = "unknown"
            continue
        if event["old_tid"] == tid:
            if state != "running":
                issues.append("switch-out while not known running")
            out = when
            if event["old_state"] == 5:
                state, block, ready = "waiting", when, None
            elif event["old_state"] == 1:
                state, block, ready = "preempted_ready", None, when
            else:
                state, block, ready = "offcpu_unknown", None, None
        if event["new_tid"] == tid:
            if state == "ready_from_wait" and block is not None and ready is not None:
                cycles.append({"switch_out_qpc": block, "ready_qpc": ready, "switch_in_qpc": when,
                    "waiting_to_ready_ms": (ready-block)*1000/frequency,
                    "ready_to_running_ms": (when-ready)*1000/frequency,
                    "readier_header_tid": current_readier["header_tid"],
                    "readier_header_pid": current_readier["header_pid"],
                    "readier_flags": current_readier["ready_flags"], "readier_cause_identified": False})
            elif state == "preempted_ready" and out is not None:
                preemptions.append({"switch_out_qpc": out, "switch_in_qpc": when,
                                    "ready_ms": (when-out)*1000/frequency})
            elif state == "offcpu_unknown" and out is not None:
                unknown_offcpu.append({"switch_out_qpc": out, "switch_in_qpc": when,
                                       "offcpu_ms": (when-out)*1000/frequency})
            else:
                issues.append("switch-in without a complete scoped off-CPU interval")
            state, block, ready, out = "running", None, None, None
    if state != "running":
        issues.append("incomplete final off-CPU interval")
    return {"wait_index": sample["index"], "status": "PARTIAL" if issues else "OBSERVED",
            "events": relevant, "ready_cycles": cycles, "ready_preemptions": preemptions,
            "unknown_offcpu": unknown_offcpu, "issues": issues}


def main(args):
    capture_path = args.capture.resolve()
    capture = json.loads(capture_path.read_text(), object_pairs_hook=object_without_duplicates)
    require(capture["schema"] == "cybersand.006b.wpr-capture.v1" and capture["status"] == "CAPTURED_UNDECODED",
            "WPR capture not closed and authenticated")
    require(capture["stop_acknowledged"] is True and capture["owned_session_after_stop"] == "idle", "WPR not retired")
    directory = capture_path.parent
    trace = safe_file(directory, capture["trace"]["file"])
    require(digest(trace) == capture["trace"]["sha256"] and trace.stat().st_size == capture["trace"]["bytes"], "ETL custody mismatch")
    specimens = []
    scopes = []
    require(len(capture["specimens"]) == 2 and {s["mode"] for s in capture["specimens"]} == {"poll", "deadline"},
            "expected both diagnostic specimen modes")
    for entry in capture["specimens"]:
        path = safe_file(directory, entry["raw"])
        require(digest(path) == entry["raw_sha256"], "specimen bytes changed")
        parsed = read(path)
        require(parsed["header"]["platform"] == "windows" and parsed["header"]["mode"] == entry["mode"], "specimen identity differs")
        worker = parsed["workers"][0]
        require(parsed["header"]["timers"] == 1 and worker["thread_id"] == entry["thread_id"] and
                parsed["header"]["frequency"] == entry["frequency"] and parsed["header"]["begin"] == entry["begin"] and
                parsed["header"]["end"] == entry["end"], "capture/raw QPC identity mismatch")
        scopes.append(f"{entry['thread_id']},{entry['begin']},{entry['end']}")
        specimens.append((entry, path, parsed))
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    replaying = args.replay_join is not None
    require((args.decoded is not None) == replaying, "retained decode replay needs both --decoded and --replay-join")
    decoded = args.decoded.resolve() if replaying else output / "scheduler-events.jsonl"
    decoder = args.decoder.resolve()
    require(decoder.is_file() and (replaying or os.name == "nt"), "real Windows ETL decoder required")
    command = None if replaying else [str(decoder), str(trace), str(decoded), *scopes]
    if command is not None and args.priority_context:
        command.append("--priority-context")
    report = {"schema": "cybersand.006b.etw-join.v1", "status": "DECODING",
              "capture_sha256": digest(capture_path), "etl_sha256": digest(trace),
              "decoder_sha256": digest(decoder), "reader_sha256": digest(Path(__file__)), "command": command,
              "specimen_reader_sha256": digest(Path(__file__).with_name("read_timing_specimen.py")),
              "retained_decode_replay": replaying, "decoder_executed_this_run": not replaying,
              "decoder_returncode": None, "decoded_sha256": None,
              "application_qualification": False, "timer_expiration_observed": False, "readier_cause_identified": False,
              "rows": []}
    destination = output / "etw-join.json"
    destination.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    try:
        if replaying:
            original = json.loads(args.replay_join.read_text(), object_pairs_hook=object_without_duplicates)
            require(original["schema"] == "cybersand.006b.etw-join.v1" and
                    original["decoder_returncode"] == 0 and original["capture_sha256"] == digest(capture_path) and
                    original["etl_sha256"] == digest(trace) and original["decoder_sha256"] == digest(decoder) and
                    original["decoded_sha256"] == digest(decoded), "retained hosted decode custody mismatch")
            report.update(decoder_returncode=0, decoded_sha256=digest(decoded),
                          original_join_sha256=digest(args.replay_join),
                          decoded_origin="Retained successful Windows decode, revalidated without executing decoder")
        else:
            process = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
            (output / "decoder.log").write_bytes(process.stdout)
            report.update(decoder_returncode=process.returncode,
                          decoded_sha256=digest(decoded) if decoded.is_file() else None)
            require(process.returncode == 0, "ETL decoder failed; retain raw diagnostic")
        header, terminal, events = validate_decoded(decoded)
        report.update(etw_header=header, etw_terminal=terminal)
        identities = [r for r in rows(decoded) if r["kind"] == "thread_identity"] if header["schema"] == 2 else []
        for entry, path, parsed in specimens:
            require(header["frequency"] == entry["frequency"], "QPC frequencies differ")
            tid = entry["thread_id"]
            selected = sorted([e for e in events if entry["begin"] <= e["timestamp"] <= entry["end"] and
                               (e["new_tid"] == tid or e["opcode"] == 36 and e["old_tid"] == tid)], key=lambda e: e["timestamp"])
            stamps = [e["timestamp"] for e in selected]
            api_waits = [s for s in rows(path) if s["kind"] == "wait" and s["wait_called"]]
            waits = [s for s in api_waits if s["wait_ok"] and s["path"] == "high_resolution_timer"]
            joined = []
            for sample in waits:
                first = bisect.bisect_left(stamps, sample["wait_begin"])
                last = bisect.bisect_right(stamps, sample["wait_end"])
                value = reduce_wait(sample, selected[first:last], header["frequency"], tid)
                value.update(api_begin_qpc=sample["wait_begin"], api_end_qpc=sample["wait_end"],
                             requested_usec=sample["requested_usec"], path=sample["path"])
                joined.append(value)
            cycles = [c for row in joined if row["status"] == "OBSERVED" for c in row["ready_cycles"]]
            preemptions = [c for row in joined if row["status"] == "OBSERVED" for c in row["ready_preemptions"]]
            detail = output / (entry["mode"] + "-scheduler-join.json")
            detail.write_text(json.dumps(joined, indent=2, sort_keys=True) + "\n")
            report["rows"].append({"mode": entry["mode"], "thread_id": tid, "events": len(selected),
                "wait_api_calls": len(api_waits), "successful_timer_wait_api_calls": len(waits),
                "failed_wait_api_calls_excluded": len(api_waits) - len(waits),
                "matched_wait_cycles": len(cycles), "matched_ready_preemptions": len(preemptions),
                "partial_waits": sum(r["status"] == "PARTIAL" for r in joined),
                "ambiguous_tied_waits": sum(r["status"] == "AMBIGUOUS_EQUAL_TIMESTAMPS" for r in joined),
                "ambiguous_cross_cpu_waits": sum(r["status"] == "AMBIGUOUS_CROSS_CPU_ORDER" for r in joined),
                "waits_without_offcpu_events": sum(not r["events"] for r in joined),
                "waiting_to_ready_ms": distribution([c["waiting_to_ready_ms"] for c in cycles]),
                "ready_to_running_ms": distribution([c["ready_to_running_ms"] for c in cycles]),
                "preempted_ready_ms": distribution([c["ready_ms"] for c in preemptions]),
                "detail": detail.name, "detail_sha256": digest(detail), "clock_uncertainty_qpc_ticks": 1})
            if header["schema"] == 2:
                switched_in = [e for e in selected if e["opcode"] == 36 and e["new_tid"] == tid]
                switched_out = [e for e in selected if e["opcode"] == 36 and e["old_tid"] == tid]
                readied = [e for e in selected if e["opcode"] == 50]
                pids = sorted({i["process_id"] for i in identities if i["thread_id"] == tid})
                report["rows"][-1]["priority_context"] = {
                    "process_ids_observed_for_tid": pids,
                    "process_identity_unambiguous": len(pids) == 1,
                    "switch_in_cpus": dict(Counter(e["cpu"] for e in switched_in)),
                    "consecutive_switch_in_cpu_changes": sum(a["cpu"] != b["cpu"] for a, b in zip(switched_in, switched_in[1:])),
                    "switch_in_priorities": dict(Counter(e["new_priority"] for e in switched_in)),
                    "switch_out_priorities": dict(Counter(e["old_priority"] for e in switched_out)),
                    "switch_out_ideal_processor_bytes": dict(Counter(e["old_ideal_cpu"] for e in switched_out)),
                    "ready_adjust_reason_increment": dict(Counter(f"{e['adjust_reason']}:{e['adjust_increment']}" for e in readied)),
                    "policy_attribution": False,
                    "scope": "Observed scheduling fields; no affinity, priority, quantum, or QoS policy was changed or inferred."}
        report["status"] = "SCHEDULER_INTERVALS_OBSERVED" if all(r["matched_wait_cycles"] for r in report["rows"]) else "INSUFFICIENT_MATCHED_EVENTS"
        report["interpretation"] = ("Complete unmatched-free Waiting/Ready/Running event chains inside real timer wait API calls "
            "are reported separately from tied/incomplete chains. Waiting-to-Ready includes timer/kernel delay; it is not a timer "
            "expiration timestamp. Ready-to-Running is observed dispatcher latency with +/-1 QPC tick cross-CPU ordering uncertainty. "
            "This synthetic specimen does not authenticate CyberSand workload causality.")
    except Exception as exc:
        report.update(status="UNQUALIFIED", error=repr(exc))
    destination.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": report["status"], "receipt": str(destination)}))
    return 0 if report["status"] == "SCHEDULER_INTERVALS_OBSERVED" else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--decoder", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--decoded", type=Path, help="Retained decoded records for a read-only portable replay")
    parser.add_argument("--replay-join", type=Path, help="Original successful Windows join receipt authenticating retained decode")
    parser.add_argument("--priority-context", action="store_true", help="Read-only v2 full scheduling context and priority fields")
    raise SystemExit(main(parser.parse_args()))
