#!/usr/bin/env python3
"""Read 006B exact-helper specimens; this never certifies application cadence."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import statistics


def require(condition, message):
    if not condition:
        raise ValueError(message)


HEADER_FIELDS = set("kind schema purpose platform clock frequency mode fault count wait_usec timers load_workers "
                    "work_iterations hardware_concurrency interval_usec backlog_ticks begin end process_cpu_before_ns "
                    "process_cpu_after_ns process_cpu_valid load_checksum timer_expiration_observed ready_to_running_observed".split())
WORKER_FIELDS = set("kind worker thread_id begin end cpu_before_ns cpu_after_ns cpu_valid creates closes close_begin close_end "
                    "close_failures close_error create_flags create_access create_error timer_created samples ticks truncated".split())
WAIT_FIELDS = set("kind worker index requested_usec begin end path create_begin create_end set_begin set_end wait_begin wait_end "
                 "due_100ns wait_status error create_called create_ok set_called set_ok wait_called wait_ok".split())
TICK_FIELDS = set("kind worker index start deadline_error_ns digest backlog_reset".split())
BOOL_FIELDS = set("process_cpu_valid timer_expiration_observed ready_to_running_observed cpu_valid timer_created truncated "
                  "create_called create_ok set_called set_ok wait_called wait_ok backlog_reset".split())
TEXT_FIELDS = set("kind purpose platform clock mode fault path wait_policy".split())
SIGNED_FIELDS = {"deadline_error_ns", "due_100ns"}
V3_FIELDS = {"header": {"wait_policy"}, "worker": set(),
             "wait": {"tick_index", "decision_time", "deadline_ns"}, "tick": {"post_wait_time"}}


def object_without_duplicates(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON key")
        result[key] = value
    return result


def types(row, schema):
    require(type(row) is dict, "record must be an object")
    kind = row.get("kind")
    require(type(kind) is str and kind in {"header", "worker", "wait", "tick"}, "unknown record type")
    fields = {"header": HEADER_FIELDS, "worker": WORKER_FIELDS, "wait": WAIT_FIELDS, "tick": TICK_FIELDS}[kind]
    if schema == 3:
        fields = fields | V3_FIELDS[kind]
    require(set(row) == fields, "record fields differ from exact schema")
    for key, value in row.items():
        if key in BOOL_FIELDS:
            require(type(value) is bool, "boolean field has wrong type: " + key)
        elif key in TEXT_FIELDS:
            require(type(value) is str, "text field has wrong type: " + key)
        else:
            require(type(value) is int, "integer field has wrong type: " + key)
            minimum = -(1 << 63) if key in SIGNED_FIELDS else 0
            maximum = (1 << 63) - 1 if key in SIGNED_FIELDS else (1 << 64) - 1
            require(minimum <= value <= maximum, "integer field out of range: " + key)


def work(value, iterations):
    mask = (1 << 64) - 1
    for _ in range(iterations):
        value ^= value >> 12
        value ^= (value << 25) & mask
        value ^= value >> 27
        value = value * 0x2545f4914f6cdd1d & mask
    return value


def distribution(values):
    if not values:
        return None
    values = sorted(values)
    return {"count": len(values), "mean": statistics.fmean(values),
            "p50": values[math.ceil(.50 * len(values)) - 1],
            "p95": values[math.ceil(.95 * len(values)) - 1],
            "p99": values[math.ceil(.99 * len(values)) - 1], "worst": values[-1],
            "minimum": values[0], "percentile_method": "nearest-rank"}


def read(path):
    raw = path.read_bytes()
    rows = [json.loads(line, object_pairs_hook=object_without_duplicates) for line in raw.splitlines()]
    require(rows and type(rows[0]) is dict and rows[0].get("kind") == "header", "missing first header")
    require(type(rows[0].get("schema")) is int and rows[0]["schema"] in {2, 3}, "unsupported schema")
    schema = rows[0]["schema"]
    for row in rows:
        types(row, schema)
    h = rows[0]
    require(h["purpose"] == "actual-helper-synthetic-path-witness", "wrong schema/purpose")
    require(h["mode"] in ({"wait", "poll", "deadline", "bounded"} if schema == 3 else
                          {"wait", "poll", "deadline"}), "unknown mode")
    if schema == 3:
        policy = "min_remaining_cap" if h["mode"] == "bounded" else (
            "remaining" if h["mode"] == "deadline" else "fixed_request")
        require(h["wait_policy"] == policy, "wait policy disagrees with mode")
    require(h["platform"] in {"windows", "posix"}, "unknown platform")
    require(h["clock"] == ("QueryPerformanceCounter" if h["platform"] == "windows" else "CLOCK_MONOTONIC"), "wrong clock/platform")
    require(h["fault"] in {"none", "create", "set", "wait"} and
            (h["platform"] == "windows" or h["fault"] == "none"), "invalid platform fault")
    require(1 <= h["count"] <= 100_000 and 1 <= h["wait_usec"] <= 1_000_000 and
            h["work_iterations"] <= 1_000_000, "invalid bounded inputs")
    if h["mode"] != "wait":
        require(h["count"] <= 3600 and h["wait_usec"] <= 16667 and
                h["count"] * h["timers"] * h["work_iterations"] <= 16_000_000, "unbounded cadence inputs")
    require(h["interval_usec"] == 16667 and h["backlog_ticks"] == 3, "cadence policy changed")
    require(h["frequency"] > 0 and h["end"] > h["begin"], "bad clock bounds")
    require(h["timer_expiration_observed"] is False and h["ready_to_running_observed"] is False,
            "user-mode timestamps cannot authenticate kernel latency")
    require(1 <= h["timers"] <= 16 and 0 <= h["load_workers"] <= 64, "bad populations")
    require(h["process_cpu_valid"] is True and h["process_cpu_after_ns"] >= h["process_cpu_before_ns"],
            "missing/invalid process CPU")
    workers = {}
    for row in rows[1:]:
        require(row.get("kind") in {"worker", "wait", "tick"}, "unknown record")
        wid = row["worker"]
        require(type(wid) is int and 0 <= wid < h["timers"], "invalid worker")
        if row["kind"] == "worker":
            require(wid not in workers, "duplicate worker")
            workers[wid] = {"header": row, "waits": [], "ticks": []}
        else:
            require(wid in workers, "record before worker")
            key = "waits" if row["kind"] == "wait" else "ticks"
            require(row["index"] == len(workers[wid][key]), "noncontiguous record sequence")
            workers[wid][key].append(row)
    require(set(workers) == set(range(h["timers"])), "missing worker")
    scale_ms = 1000 / h["frequency"]
    result = {"schema": f"cybersand.006b.timing-specimen-readback.v{schema}", "status": "PASS",
              "file": path.name, "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw),
              "header": h, "application_qualification": False, "physical_work_qualification": False,
              "timer_expiration_observed": False, "ready_to_running_observed": False, "workers": []}
    for wid, record in sorted(workers.items()):
        w, waits, ticks = record["header"], record["waits"], record["ticks"]
        require(w["truncated"] is False, "bounded record storage exhausted")
        require(w["thread_id"] > 0, "missing OS thread identity")
        require(w["samples"] == len(waits) and w["ticks"] == len(ticks), "count mismatch")
        require(w["cpu_valid"] is True and w["cpu_after_ns"] >= w["cpu_before_ns"], "bad thread CPU")
        require(h["begin"] <= w["begin"] < w["end"] <= h["end"], "worker outside process clock")
        require((len(waits) == h["count"] and not ticks) if h["mode"] == "wait" else len(ticks) == h["count"],
                "fixed-work count mismatch")
        previous_end = w["begin"]
        for s in waits:
            require(previous_end <= s["begin"] < s["end"] <= w["end"], "invalid wait ordering")
            previous_end = s["end"]
            require(0 < s["requested_usec"] <= 1_000_000, "invalid wait request")
            if h["mode"] in {"wait", "poll"}:
                require(s["requested_usec"] == h["wait_usec"], "fixed request changed")
            else:
                require(s["requested_usec"] <= h["interval_usec"], "deadline request exceeds one interval")
                if h["mode"] == "bounded":
                    require(s["requested_usec"] <= h["wait_usec"], "bounded request exceeds cap")
            if schema == 3 and h["mode"] == "wait":
                require(s["tick_index"] == s["decision_time"] == s["deadline_ns"] == 0,
                        "fixed wait has cadence decision fields")
            if h["platform"] == "windows":
                require(s["create_called"] == (s["index"] == 0), "timer must be created once at first call")
                if s["create_called"]:
                    require(s["begin"] <= s["create_begin"] <= s["create_end"] <= s["end"], "bad create boundary")
                    require(s["create_ok"] == w["timer_created"], "creation result disagrees with worker")
                else:
                    require(s["create_begin"] == s["create_end"] == 0 and not s["create_ok"], "absent creation has fields")
                require(s["set_called"] == w["timer_created"], "timer setup presence disagrees with creation")
                if s["set_called"]:
                    require(s["due_100ns"] == -10 * s["requested_usec"], "relative due conversion changed")
                    require(s["begin"] <= s["set_begin"] <= s["set_end"] <= s["end"], "bad set boundary")
                    if s["create_called"]:
                        require(s["create_end"] <= s["set_begin"], "setup precedes creation")
                else:
                    require(s["set_begin"] == s["set_end"] == s["due_100ns"] == 0 and not s["set_ok"],
                            "absent setup has fields")
                require(s["wait_called"] == s["set_ok"], "API wait presence disagrees with setup result")
                if s["wait_called"]:
                    require(s["set_ok"] and s["set_end"] <= s["wait_begin"] <= s["wait_end"] <= s["end"],
                            "bad wait boundary")
                    require(s["wait_ok"] == (s["wait_status"] == 0), "wait outcome mismatch")
                    require(s["wait_status"] <= 0xffffffff and
                            (s["wait_status"] == 0xffffffff or s["error"] == 0), "wait error/status mismatch")
                else:
                    require(s["wait_begin"] == s["wait_end"] == s["wait_status"] == 0 and not s["wait_ok"],
                            "absent wait has fields")
                expected = "fallback_create" if not w["timer_created"] else (
                    "fallback_set" if not s["set_ok"] else ("fallback_wait" if not s["wait_ok"] else "high_resolution_timer"))
                require(s["path"] == expected, "path does not follow actual API outcomes")
                if h["fault"] != "none":
                    require(s["path"] == "fallback_" + h["fault"], "forced fault did not exercise requested path")
                    if h["fault"] == "create":
                        require(w["create_error"] == 50, "forced create error changed")
                    elif h["fault"] == "set":
                        require(s["error"] == 87, "forced setup error changed")
                    else:
                        require(s["error"] == 6 and s["wait_status"] == 0xffffffff, "forced wait error changed")
                if s["path"] == "fallback_create":
                    require(s["error"] == (w["create_error"] if s["index"] == 0 else 0), "cached create failure changed")
                if s["wait_ok"]:
                    require(s["error"] == 0, "successful wait has error")
            else:
                require(s["path"] == "portable_sleep" and not s["create_called"] and not s["set_called"] and
                        not s["wait_called"], "POSIX result falsely claims Windows execution")
                require(not s["create_ok"] and not s["set_ok"] and not s["wait_ok"] and
                        all(s[k] == 0 for k in ("create_begin", "create_end", "set_begin", "set_end", "wait_begin",
                                               "wait_end", "due_100ns", "wait_status", "error")), "POSIX has Windows outcomes")
        if h["platform"] == "windows":
            require(w["creates"] == 1 and w["closes"] == int(w["timer_created"]), "timer lifetime mismatch")
            require(w["create_flags"] == 2 and w["create_access"] == 0x001f0003, "timer flags/access changed")
            require(not w["timer_created"] or w["create_error"] == 0, "successful creation has error")
            require(w["close_failures"] <= w["closes"], "invalid close failure count")
            if w["timer_created"]:
                require(w["end"] <= w["close_begin"] <= w["close_end"] <= h["end"], "bad TLS close boundary")
                require(w["close_failures"] != 0 or w["close_error"] == 0, "successful close has error")
            else:
                require(w["close_begin"] == w["close_end"] == w["close_failures"] == w["close_error"] == 0,
                        "null timer was closed")
        else:
            require(not w["timer_created"] and all(w[k] == 0 for k in (
                "creates", "closes", "create_flags", "create_access", "create_error", "close_begin", "close_end",
                "close_failures", "close_error")), "POSIX timer handle mismatch")
        expected_digest = 0x6a09e667f3bcc909
        for i, t in enumerate(ticks):
            require(w["begin"] <= t["start"] <= w["end"] and
                    (i == 0 or ticks[i-1]["start"] < t["start"]), "bad tick ordering")
            expected_digest = work(expected_digest ^ (i + 1), h["work_iterations"])
            require(t["digest"] == expected_digest, "synthetic work digest does not reproduce")
        if schema == 3 and ticks:
            # Reproduce the specimen's integer clock conversion and original
            # after-wait debt reset. A cap field alone is not policy evidence.
            def nsec(stamp):
                return stamp // h["frequency"] * 1_000_000_000 + stamp % h["frequency"] * 1_000_000_000 // h["frequency"]
            deadline = nsec(w["begin"])
            previous_post = w["begin"]
            wait_index = 0
            lateness_before_reset_ms = []
            for i, t in enumerate(ticks):
                require(previous_post <= t["start"] <= t["post_wait_time"] <= w["end"],
                        "tick decision timestamps out of order")
                require(t["deadline_error_ns"] == nsec(t["start"]) - deadline,
                        "deadline error does not follow original debt policy")
                target = deadline + h["interval_usec"] * 1000
                last_decision = t["start"]
                while wait_index < len(waits) and waits[wait_index]["tick_index"] == i:
                    s = waits[wait_index]
                    require(i + 1 < len(ticks), "last fixed-work tick unexpectedly waited")
                    require(last_decision <= s["decision_time"] <= s["begin"] < s["end"] <= t["post_wait_time"],
                            "wait decision outside its tick")
                    require(s["deadline_ns"] == target and nsec(s["decision_time"]) < target,
                            "wait decision does not follow current deadline")
                    remaining = max(1, (target - nsec(s["decision_time"])) // 1000)
                    expected_request = h["wait_usec"] if h["mode"] == "poll" else (
                        min(remaining, h["wait_usec"]) if h["mode"] == "bounded" else remaining)
                    require(s["requested_usec"] == expected_request, "request does not reproduce wait policy")
                    last_decision = s["end"]
                    wait_index += 1
                require(i + 1 == len(ticks) or nsec(t["post_wait_time"]) >= target,
                        "pacing ended before deadline")
                if i + 1 < len(ticks):
                    lateness_before_reset_ms.append(max(0, nsec(t["post_wait_time"]) - target) / 1_000_000)
                reset = nsec(t["post_wait_time"]) - target > h["interval_usec"] * h["backlog_ticks"] * 1000
                require(t["backlog_reset"] is reset, "backlog reset does not reproduce original policy")
                deadline = nsec(t["post_wait_time"]) if reset else target
                previous_post = t["post_wait_time"]
            require(wait_index == len(waits), "unjoined or out-of-order cadence wait")
        wall_ms = (w["end"] - w["begin"]) * scale_ms
        actual = [(s["end"] - s["begin"]) * scale_ms for s in waits]
        requested = [s["requested_usec"] / 1000 for s in waits]
        intervals = [(b["start"] - a["start"]) * scale_ms for a, b in zip(ticks, ticks[1:])]
        cpu_ms = (w["cpu_after_ns"] - w["cpu_before_ns"]) / 1_000_000
        result["workers"].append({"worker": wid, "thread_id": w["thread_id"], "wall_ms": wall_ms,
            "thread_cpu_ms": cpu_ms, "thread_cpu_percent_of_core": 100 * cpu_ms / wall_ms,
            "wait_calls": len(waits), "wait_paths": dict(Counter(s["path"] for s in waits)),
            "requested_ms": distribution(requested), "actual_ms": distribution(actual),
            "excess_ms": distribution([a-r for a, r in zip(actual, requested)]),
            "set_call_ms": distribution([(s["set_end"]-s["set_begin"]) * scale_ms for s in waits if s["set_called"]]),
            "wait_api_ms": distribution([(s["wait_end"]-s["wait_begin"]) * scale_ms for s in waits if s["wait_called"]]),
            "tick_intervals_ms": distribution(intervals),
            "deadline_error_ms": distribution([t["deadline_error_ns"]/1_000_000 for t in ticks]),
            "cadence_hz": 1000 / statistics.fmean(intervals) if intervals else None,
            "backlog_resets": sum(t["backlog_reset"] for t in ticks),
            "synthetic_tick_count": len(ticks), "final_synthetic_digest": ticks[-1]["digest"] if ticks else None,
            "timer_created": w["timer_created"], "creates": w["creates"], "closes": w["closes"],
            "close_failures": w["close_failures"], "close_error": w["close_error"], "create_error": w["create_error"]})
        if schema == 3 and ticks:
            result["workers"][-1]["lateness_before_reset_ms"] = distribution(lateness_before_reset_ms)
            result["workers"][-1]["fixed_schedule_drift_ms"] = distribution([
                (nsec(t["start"]) - nsec(w["begin"]) - i * h["interval_usec"] * 1000) / 1_000_000
                for i, t in enumerate(ticks)])
    wall_ns = (h["end"]-h["begin"]) * 1e9 / h["frequency"]
    result["process_cpu_percent_of_core"] = 100 * (h["process_cpu_after_ns"]-h["process_cpu_before_ns"]) / wall_ns
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    value = json.dumps(read(args.input), indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(value)
    else:
        print(value, end="")
