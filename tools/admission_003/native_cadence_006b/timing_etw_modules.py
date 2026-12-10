#!/usr/bin/env python3
"""Read-only module/sample addendum to an authenticated actual-application ETL.

Sample counts identify observed instruction-pointer modules, not exact CPU time,
stacks, renderer ownership, or timer expiration. Original scheduler reduction is
replayed without changing its schema or interpretation.
"""
from __future__ import annotations
import argparse
from collections import Counter, defaultdict
import json
import os
from pathlib import Path
import subprocess

import timing_application_etw as application_etw
from timing_etw_read import digest, integer, rows, safe_file, validate_decoded
from timing_application_wpr import load
from read_timing_specimen import require


def validate_modules(path):
    records = rows(path)
    require(len(records) >= 2, "Module decoder header/terminal missing")
    head, tail = records[0], records[-1]
    require(type(head) is dict and set(head) == {"kind", "schema", "clock_type", "frequency", "events_lost",
        "buffers_lost", "processors", "target_pid", "begin_qpc", "end_qpc", "raw_timestamps"}
        and head["kind"] == "header" and head["schema"] == "cybersand.006b.etw-modules.v1", "Module header schema")
    for key in ("clock_type", "frequency", "events_lost", "buffers_lost", "processors", "target_pid", "begin_qpc", "end_qpc"):
        integer(head[key], key)
    require(head["raw_timestamps"] is True and head["clock_type"] == 1 and head["frequency"] > 0
        and head["processors"] > 0 and 0 < head["target_pid"] <= 0xffffffff
        and 0 < head["begin_qpc"] < head["end_qpc"] and head["events_lost"] == head["buffers_lost"] == 0,
        "Module QPC/loss/scope contract")
    require(type(tail) is dict and set(tail) == {"kind", "process_trace_result", "close_trace_result", "total_events",
        "selected_records", "thread_records", "image_records", "sample_records", "name_records", "truncated", "property_errors", "optional_property_errors"}
        and tail["kind"] == "terminal", "Module terminal schema")
    for key in ("process_trace_result", "close_trace_result", "total_events", "selected_records", "thread_records", "image_records", "sample_records", "name_records"):
        integer(tail[key], key)
    require(tail["process_trace_result"] == tail["close_trace_result"] == 0 and tail["truncated"] is False
        and tail["property_errors"] == [], "Module decoder errors/loss/truncation")
    require(type(tail["optional_property_errors"]) is list, "Optional metadata diagnostics must be a list")
    for optional in tail["optional_property_errors"]:
        require(type(optional) is dict and set(optional) == {"property", "error", "count"}
            and optional["property"] in {"ThreadName", "BasePriority", "PagePriority", "IoPriority", "ThreadFlags", "StartAddr", "Win32StartAddr"},
            "Unknown optional metadata failure")
        integer(optional["error"], "optional error", 1, 0xffffffff)
        integer(optional["count"], "optional failure count", 1)
    body = records[1:-1]
    require(len(body) == tail["selected_records"] <= 1_000_000
        and tail["total_events"] >= len(body), "Module selected population mismatch")
    counts = Counter()
    for row in body:
        require(type(row) is dict and row.get("kind") in {"thread", "thread_name", "image", "sample"}, "Module record kind")
        kind = row["kind"]; counts[kind] += 1
        integer(row["timestamp"], "timestamp", 1)
        integer(row["version"], "version", 0, 255)
        if kind in {"thread", "thread_name"}:
            required = {"kind", "timestamp", "opcode", "version", "process_id", "thread_id", "thread_name"}
            optional = {"base_priority", "page_priority", "io_priority", "thread_flags", "start_address", "win32_start_address"} if kind == "thread" else set()
            require(required <= set(row) <= required | optional, "Thread metadata schema")
            integer(row["process_id"], "thread PID", 0, 0xffffffff)
            integer(row["thread_id"], "thread TID", 0, 0xffffffff)
            integer(row["opcode"], "thread opcode", 1, 72)
            require(row["opcode"] in ({1, 2, 3, 4} if kind == "thread" else {72}), "Thread opcode mismatch")
            require(row["thread_name"] is None or type(row["thread_name"]) is str, "Thread name type")
            require(kind != "thread_name" or row["process_id"] == head["target_pid"] and row["thread_name"] is not None,
                    "Named thread target mismatch")
            for key in set(row) - required:
                integer(row[key], key, 0, (1 << 64)-1 if key.endswith("address") else 0xffffffff)
                require(row["process_id"] == head["target_pid"], "Unexpected foreign thread metadata")
        elif kind == "image":
            require(set(row) == {"kind", "timestamp", "opcode", "version", "process_id", "base", "size", "path"}, "Image schema")
            integer(row["opcode"], "image opcode", 2, 10)
            integer(row["process_id"], "image PID", 0, 0xffffffff)
            integer(row["base"], "image base", 1)
            integer(row["size"], "image size", 1)
            require(row["opcode"] in {2, 3, 4, 10} and row["process_id"] in {0, 4, head["target_pid"]}
                and row["base"] + row["size"] <= 1 << 64 and type(row["path"]) is str and row["path"]
                and "\0" not in row["path"], "Invalid image range/path")
        else:
            require(set(row) == {"kind", "timestamp", "version", "thread_id", "instruction_pointer", "cpu"}, "Sample schema")
            integer(row["thread_id"], "sample TID", 0, 0xffffffff)
            integer(row["instruction_pointer"], "sample IP")
            integer(row["cpu"], "sample CPU", 0, head["processors"]-1)
            require(head["begin_qpc"] <= row["timestamp"] <= head["end_qpc"], "Sample outside requested QPC scope")
    require(all(counts[kind] == tail[field] for kind, field in (("thread", "thread_records"), ("thread_name", "name_records"),
        ("image", "image_records"), ("sample", "sample_records"))), "Module terminal kind counts differ")
    return head, tail, body


def image_epochs(images):
    """Use observed load/start-rundown and unload records; end-rundown never opens an earlier lifetime."""
    active, epochs, issues = {}, [], []
    for row in sorted(images, key=lambda r: r["timestamp"]):
        key = (row["process_id"], row["base"])
        prior = active.get(key)
        same = prior is not None and prior["size"] == row["size"] and prior["path"] == row["path"]
        if row["opcode"] == 4:
            continue  # Presence at end does not establish presence at an earlier sample.
        if row["opcode"] == 2:
            if same:
                prior["end_qpc"] = row["timestamp"]; del active[key]
            else:
                issues.append({"reason": "unmatched image unload", "record": row})
                if prior:
                    prior["valid"] = False; del active[key]
            continue
        if prior:
            if same and row["opcode"] == 3:
                continue  # Duplicate start-rundown witness, no new address lifetime.
            prior["valid"] = False
            issues.append({"reason": "load/start-rundown replaced an unclosed address lifetime", "record": row})
        current = {"process_id": row["process_id"], "base": row["base"], "size": row["size"], "path": row["path"],
                   "begin_qpc": row["timestamp"], "end_qpc": None, "opening_opcode": row["opcode"], "valid": True}
        active[key] = current; epochs.append(current)
    return epochs, issues


def reduce_modules(head, body, owner, cycles, context):
    pid, begin, end = head["target_pid"], head["begin_qpc"], head["end_qpc"]
    identities = defaultdict(list)
    for row in body:
        if row["kind"] == "thread": identities[row["thread_id"]].append(row)
    admitted, refused = {}, {}
    for tid, records in identities.items():
        observed = {r["process_id"] for r in records}
        if pid not in observed: continue
        if observed != {pid} or any(begin <= r["timestamp"] <= end and r["opcode"] in {1, 2} for r in records):
            refused[tid] = "ambiguous PID or a thread lifetime boundary within requested scope"
        else:
            admitted[tid] = records
    require(owner in admitted, "Actual native owner identity/lifetime is ambiguous in module decode")
    epochs, image_issues = image_epochs([r for r in body if r["kind"] == "image"])
    module_counts, names, bases = defaultdict(Counter), defaultdict(list), defaultdict(list)
    for row in body:
        if row["kind"] in {"thread", "thread_name"} and row["thread_id"] in admitted:
            if row["thread_name"]:
                names[row["thread_id"]].append({"timestamp": row["timestamp"], "name": row["thread_name"], "opcode": row["opcode"]})
            if "base_priority" in row:
                bases[row["thread_id"]].append({"timestamp": row["timestamp"], "base_priority": row["base_priority"], "opcode": row["opcode"]})
    joined = []
    for sample in (r for r in body if r["kind"] == "sample" and r["thread_id"] in admitted):
        stamp, ip = sample["timestamp"], sample["instruction_pointer"]
        candidates = {(r["path"], r["base"], r["size"]) for r in epochs if r["valid"]
            and r["base"] <= ip < r["base"] + r["size"] and stamp > r["begin_qpc"] + 1
            and (r["end_qpc"] is None or stamp < r["end_qpc"] - 1)}
        label = next(iter(candidates))[0] if len(candidates) == 1 else "<unmapped>" if not candidates else "<ambiguous>"
        module_counts[sample["thread_id"]][label] += 1
        joined.append(dict(sample, module=label))
    long = []
    for cycle in context:
        lo, hi = cycle["ready_qpc"], cycle["switch_in_qpc"]
        counts = Counter((s["thread_id"], s["module"]) for s in joined if lo + 1 < s["timestamp"] < hi - 1)
        long.append({"ready_qpc": lo, "switch_in_qpc": hi, "ready_ms": cycle["ready_ms"],
            "sample_modules": [{"thread_id": tid, "module": module, "samples": count} for (tid, module), count in counts.most_common()]})
    peers = sorted({o["thread_id"] for c in context for cpu in c["cpu_observations"] for o in cpu["occupants"]
                    if o["observed_process_ids"] == [pid]})
    return {"native_owner_thread_id": owner, "same_process_long_ready_peer_ids": peers,
        "threads": [{"thread_id": tid, "native_owner": tid == owner, "long_ready_peer": tid in peers,
                     "observed_names": names[tid], "observed_base_priorities": bases[tid], "samples": sum(module_counts[tid].values()),
                     "sample_modules": [{"module": module, "samples": n} for module, n in module_counts[tid].most_common()]}
                    for tid in sorted(admitted)], "refused_thread_lifetimes": refused, "image_epochs": epochs,
        "image_lifetime_issues": image_issues, "long_ready_sample_modules": long,
        "admitted_target_samples": len(joined), "all_scope_samples": sum(r["kind"] == "sample" for r in body),
        "sample_count_is_cpu_time": False, "stack_or_function_attribution": False,
        "module_lifetime_scope": "Only observed load/start-rundown opens a range; unload closes it; end-rundown alone does not map earlier IPs; one-tick image boundaries excluded",
        "interpretation": "Sampled instruction-pointer module counts for unambiguous target-process thread lifetimes. No symbols, stacks, exact CPU-time conversion or unobserved renderer-role claim."}


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--application", type=Path, required=True)
    p.add_argument("--application-root", type=Path, required=True)
    p.add_argument("--scheduler-join", type=Path, required=True)
    p.add_argument("--scheduler-decoded", type=Path, required=True)
    p.add_argument("--decoder", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--decoded", type=Path)
    p.add_argument("--replay-join", type=Path)
    args = p.parse_args(argv)
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    receipt = output / "application-module-join.json"
    report = {"schema": "cybersand.006b.application-module-join.v1", "status": "READING", "performance_admission": False,
              "timer_expiration_observed": False, "sample_count_is_cpu_time": False, "reader_sha256": digest(Path(__file__))}
    try:
        application, capture, etl, _ = application_etw.validate_application(args.application.resolve(), args.application_root)
        prior = load(args.scheduler_join)
        require(prior["schema"] == "cybersand.006b.application-etw-join.v1"
            and prior["status"] == "APPLICATION_SCHEDULER_INTERVALS_OBSERVED"
            and prior["application_sha256"] == digest(args.application) and prior["etl_sha256"] == digest(etl)
            and prior["decoded_sha256"] == digest(args.scheduler_decoded), "Original scheduler join custody mismatch")
        old_header, _, events = validate_decoded(args.scheduler_decoded)
        require(old_header["schema"] == 2 and old_header["frequency"] == capture["frequency"], "Original scheduler clock/schema")
        pid, tid = capture["native_owner"]["process_id"], capture["native_owner"]["thread_id"]
        begin, end = capture["begin_qpc"], capture["end_qpc"]
        scoped = [e for e in events if begin <= e["timestamp"] <= end]
        reduced = application_etw.reduce_worker(scoped, capture["frequency"], tid)
        identities = [r for r in rows(args.scheduler_decoded) if r["kind"] == "thread_identity"]
        context = application_etw.context_intervals(scoped, identities, reduced["complete_waiting_ready_running"], capture["frequency"])
        for field, expected in (("details", reduced), ("context", context)):
            path = safe_file(args.scheduler_join.parent, prior[field])
            require(digest(path) == prior[field + "_sha256"] and load(path) == expected, "Original scheduler reduction does not replay")
        decoder = args.decoder.resolve(); require(decoder.is_file(), "Actual decoder binary absent")
        replay = args.decoded is not None
        require(replay == (args.replay_join is not None), "Replay requires both retained output and receipt")
        decoded = args.decoded.resolve() if replay else output / "module-events.jsonl"
        report.update(application_sha256=digest(args.application), etl_sha256=digest(etl), scheduler_join_sha256=digest(args.scheduler_join),
            scheduler_decoded_sha256=digest(args.scheduler_decoded), decoder_sha256=digest(decoder),
            application_source=application["source"]["commit"], application_tree=application["source"]["tree"],
            native_owner=capture["native_owner"], decoder_executed_this_run=not replay,
            observer_files={Path(f).name: digest(Path(f)) for f in (__file__, application_etw.__file__, Path(__file__).with_suffix(".cpp"))})
        if replay:
            original = load(args.replay_join)
            require(original["schema"] == report["schema"] and original["status"] == "MODULE_SAMPLES_OBSERVED"
                and original["decoder_returncode"] == 0 and original["decoded_sha256"] == digest(decoded)
                and all(original[k] == report[k] for k in ("application_sha256", "etl_sha256", "scheduler_join_sha256", "scheduler_decoded_sha256", "decoder_sha256")),
                "Retained module decode custody mismatch")
            report.update(decoder_returncode=0, original_join_sha256=digest(args.replay_join))
        else:
            require(os.name == "nt", "Actual fresh ETL decode requires Windows")
            command = [str(decoder), str(etl), str(decoded), str(pid), str(begin), str(end)]
            report["command"] = command
            process = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
            (output / "decoder.log").write_bytes(process.stdout); report["decoder_returncode"] = process.returncode
            require(process.returncode == 0, "Actual module decoder failed")
        report["decoded_sha256"] = digest(decoded)
        head, tail, body = validate_modules(decoded)
        require((head["target_pid"], head["begin_qpc"], head["end_qpc"], head["frequency"], head["processors"])
            == (pid, begin, end, capture["frequency"], old_header["processors"]), "Module decoder QPC/target mismatch")
        details = reduce_modules(head, body, tid, reduced["complete_waiting_ready_running"], context)
        detail_path = output / "module-sample-details.json"
        detail_path.write_text(json.dumps(details, indent=2, sort_keys=True) + "\n")
        report.update(header=head, terminal=tail, details=detail_path.name, details_sha256=digest(detail_path),
            admitted_target_samples=details["admitted_target_samples"], same_process_long_ready_peer_ids=details["same_process_long_ready_peer_ids"],
            status="MODULE_SAMPLES_OBSERVED" if details["admitted_target_samples"] else "NO_TARGET_SAMPLES_OBSERVED")
    except Exception as error:
        report.update(status="UNQUALIFIED", error=repr(error))
    receipt.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": report["status"], "receipt": str(receipt)}))
    return int(report["status"] != "MODULE_SAMPLES_OBSERVED")


if __name__ == "__main__":
    raise SystemExit(main())
