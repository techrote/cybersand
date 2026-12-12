#!/usr/bin/env python3
"""Read bounded POD wait observations after the owned process has retired."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics
import struct

MAGIC, SLOTS, CAPACITY, EVERY = 0x314C4C4F50534243, 8, 2048, 2048
SLOT_BYTES = 256 + 80 * CAPACITY
FILE_BYTES = 128 + SLOTS * SLOT_BYTES
SLOT_FIELDS = ("thread_id start_tick end_tick calls creates create_failures last_create_error arms arm_failures "
    "last_arm_error waits wait_failures last_wait_result last_wait_error fallback_calls closes close_failures "
    "last_close_error samples dropped_samples observer_ticks retired").split()
ROW_FIELDS = "committed call start_tick end_tick requested_usec mechanism create_error arm_error wait_result wait_error".split()


def require(value, message):
    if not value: raise ValueError(message)


def distribution(values):
    if not values: return {"count":0}
    ordered = sorted(values)
    return {"count":len(values), "median":statistics.median(values),
        "p95":ordered[math.ceil(.95*len(values))-1], "p99":ordered[math.ceil(.99*len(values))-1], "maximum":ordered[-1]}


def readback(path):
    path = Path(path)
    require(path.stat().st_size == FILE_BYTES, "Poll mapping length differs from fixed bound")
    raw = path.read_bytes()
    header = struct.unpack_from("<16Q", raw)
    require(header[:6] == (MAGIC, 1, FILE_BYTES, SLOTS, CAPACITY, EVERY), "Unknown poll mapping schema or capacity")
    total_threads, dropped_threads, frequency, process_id, start_tick = header[6:11]
    require(frequency > 0 and process_id > 0 and start_tick > 0, "Poll clock/process identity absent")
    require(dropped_threads == max(0, total_threads - SLOTS), "Thread drop accounting differs")
    report = {"schema":"cybersand.poll-diagnostic-readback.v1", "diagnostic_only":True,
        "admission":False, "sha256":hashlib.sha256(raw).hexdigest(), "bytes":len(raw),
        "process_id":process_id, "ticks_per_second":frequency, "threads_observed":total_threads,
        "threads_dropped":dropped_threads, "per_thread_capacity":CAPACITY, "sampling_every":EVERY,
        "threads":[], "clock_join":"No automatic join to Godot-relative event times; each stream retains its own identities",
        "timing_scope":"Sampled elapsed call including waits, descheduling and hooks; not ownCPU or GPU time"}
    for index in range(min(total_threads, SLOTS)):
        offset = 128 + index * SLOT_BYTES
        counters = struct.unpack_from("<32Q", raw, offset)
        values = dict(zip(SLOT_FIELDS, counters))
        require(values["thread_id"] > 0 and values["samples"] <= CAPACITY, "Invalid thread/sample identity")
        require(values["retired"] in (0,1), "Invalid thread retirement flag")
        rows = []
        for row_index in range(values["samples"]):
            fields = struct.unpack_from("<10Q", raw, offset + 256 + row_index * 80)
            row = dict(zip(ROW_FIELDS, fields))
            require(row["committed"] == row_index + 1 and 0 < row["call"] <= values["calls"], "Incomplete or misindexed wait sample")
            require(row["end_tick"] >= row["start_tick"] > 0 and 0 < row["requested_usec"] <= 1000000,
                    "Invalid wait time/request")
            require(row["mechanism"] in (1,2), "Wait mechanism was not recorded")
            require(not rows or row["call"] > rows[-1]["call"], "Poll samples duplicate or regress")
            row["elapsed_usec"] = (row["end_tick"] - row["start_tick"]) * 1e6 / frequency
            row["overshoot_usec"] = row["elapsed_usec"] - row["requested_usec"]
            rows.append(row)
        steady = [row for row in rows if row["call"] > 16]
        values.update(index=index, rows=rows, elapsed_usec=distribution([row["elapsed_usec"] for row in steady]),
            overshoot_usec=distribution([row["overshoot_usec"] for row in steady]),
            recorder_wall_seconds=values["observer_ticks"]/frequency,
            startup_samples=min(16,len(rows)), steady_samples=len(steady))
        report["threads"].append(values)
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mapping", type=Path); parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.write_text(json.dumps(readback(args.mapping), indent=2, sort_keys=True) + "\n")
