#!/usr/bin/env python3
"""Independent adverse controls for the 006B synthetic timing reader.

The synthetic records here exercise schema and causal-path validation only.
They are never timer observations, application runs, or physical-work evidence.
The production specimen reader is loaded from the explicitly supplied path.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def synthetic_work(value, count):
    # Independent literal replay of the declared synthetic xorshift workload.
    mask = 0xFFFFFFFFFFFFFFFF
    for _ in range(count):
        value = (value ^ (value >> 12)) & mask
        value = (value ^ (value << 25)) & mask
        value = (value ^ (value >> 27)) & mask
        value = (value * 0x2545F4914F6CDD1D) & mask
    return value


def fixture(platform="windows", fault="none", cadence=False):
    header = dict(kind="header", schema=2, purpose="actual-helper-synthetic-path-witness",
                  platform=platform, clock="QueryPerformanceCounter" if platform == "windows" else "CLOCK_MONOTONIC",
                  frequency=1_000_000, mode="poll" if cadence else "wait", fault=fault,
                  count=2, wait_usec=250, timers=1, load_workers=0, work_iterations=2,
                  hardware_concurrency=4, interval_usec=16667, backlog_ticks=3,
                  begin=1_000_000, end=1_020_000 if cadence else 1_002_000,
                  process_cpu_before_ns=100_000, process_cpu_after_ns=500_000,
                  process_cpu_valid=True, load_checksum=0, timer_expiration_observed=False,
                  ready_to_running_observed=False)
    is_windows = platform == "windows"
    created = is_windows and fault != "create"
    worker = dict(kind="worker", worker=0, thread_id=7, begin=1_000_010,
                  end=1_019_000 if cadence else 1_001_000,
                  cpu_before_ns=50_000, cpu_after_ns=150_000, cpu_valid=True,
                  creates=int(is_windows), closes=int(created), close_begin=0, close_end=0,
                  close_failures=0, close_error=0, create_flags=2 if is_windows else 0,
                  create_access=0x001F0003 if is_windows else 0,
                  create_error=50 if fault == "create" else 0, timer_created=created,
                  samples=1 if cadence else 2, ticks=2 if cadence else 0, truncated=False)
    if created:
        worker.update(close_begin=worker["end"] + 1, close_end=worker["end"] + 2)
    rows = [header, worker]
    for index in range(worker["samples"]):
        begin = 1_000_100 + index * 400
        end = 1_016_716 if cadence else begin + 300
        create_called = is_windows and index == 0
        set_called = created
        set_ok = set_called and fault != "set"
        wait_called = set_ok
        wait_ok = wait_called and fault != "wait"
        error = (50 if index == 0 else 0) if fault == "create" else (87 if fault == "set" else (6 if fault == "wait" else 0))
        rows.append(dict(kind="wait", worker=0, index=index, requested_usec=250, begin=begin, end=end,
                         path=("portable_sleep" if not is_windows else ("high_resolution_timer" if fault == "none" else "fallback_" + fault)),
                         create_begin=begin + 1 if create_called else 0,
                         create_end=begin + 2 if create_called else 0,
                         set_begin=begin + 3 if set_called else 0,
                         set_end=begin + 4 if set_called else 0,
                         wait_begin=begin + 5 if wait_called else 0,
                         wait_end=end - 1 if wait_called else 0,
                         due_100ns=-2500 if set_called else 0,
                         wait_status=0xFFFFFFFF if fault == "wait" else 0, error=error,
                         create_called=create_called, create_ok=create_called and created,
                         set_called=set_called, set_ok=set_ok, wait_called=wait_called, wait_ok=wait_ok))
    if cadence:
        digest = 0x6A09E667F3BCC909
        for index in range(2):
            digest = synthetic_work(digest ^ (index + 1), header["work_iterations"])
            rows.append(dict(kind="tick", worker=0, index=index, start=1_000_050 + index * 16667,
                             deadline_error_ns=40_000, digest=digest, backlog_reset=False))
    return rows


def encoded(rows):
    return ("\n".join(json.dumps(row, separators=(",", ":")) for row in rows) + "\n").encode()


def main(args):
    spec = importlib.util.spec_from_file_location("independently_loaded_006b_reader", args.reader)
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    report = dict(schema="cybersand.006b.independent-timing-reader-controls.v1", status="running",
                  reader=str(args.reader), reader_sha256=sha(args.reader), controls_sha256=sha(__file__),
                  scope="Synthetic adversaries and independently supplied real records; no application, timer, or physical acceptance.",
                  synthetic_positive_controls=[], actual_positive_controls=[], adverse_controls=[])
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="006b-reader-controls-") as temporary:
        path = Path(temporary) / "control.jsonl"

        def evaluate(name, raw, adverse):
            path.write_bytes(raw)
            error = None
            try:
                value = reader.read(path)
                if value.get("application_qualification") is not False or value.get("physical_work_qualification") is not False:
                    raise AssertionError("reader promoted synthetic evidence")
            except (ValueError, KeyError, TypeError, IndexError, AssertionError) as exc:
                error = str(exc)
            row = dict(name=name, sha256=hashlib.sha256(raw).hexdigest(), bytes=len(raw),
                       accepted=error is None, error=error)
            report["adverse_controls" if adverse else "synthetic_positive_controls"].append(row)

        positives = {
            "windows-success": fixture(),
            "windows-create-refusal-cached": fixture(fault="create"),
            "windows-set-refusal": fixture(fault="set"),
            "windows-wait-refusal": fixture(fault="wait"),
            "portable-waits": fixture(platform="posix"),
            "windows-synthetic-cadence": fixture(cadence=True),
            "portable-synthetic-cadence": fixture(platform="posix", cadence=True),
        }
        for name, rows in positives.items():
            evaluate(name, encoded(rows), False)

        def mutate(name, rows, operation):
            changed = copy.deepcopy(rows)
            operation(changed)
            evaluate(name, encoded(changed), True)

        base = positives["windows-synthetic-cadence"]
        # Exact scalar types and field population, independently enumerated from
        # accepted fixture data rather than imported reader schema constants.
        for row_index in [0, 1, 2, 3]:
            row = base[row_index]
            for field, value in row.items():
                prefix = row["kind"] + "." + field
                mutate("missing-" + prefix, base,
                       lambda rows, i=row_index, k=field: rows[i].pop(k))
                if type(value) is int:
                    for label, replacement in [("bool", bool(value)), ("float", float(value)),
                                               ("string", str(value)), ("too-large", 1 << 65)]:
                        mutate(label + "-" + prefix, base,
                               lambda rows, i=row_index, k=field, v=replacement: rows[i].__setitem__(k, v))
                elif type(value) is bool:
                    mutate("integer-" + prefix, base,
                           lambda rows, i=row_index, k=field, v=int(value): rows[i].__setitem__(k, v))
                else:
                    mutate("null-" + prefix, base,
                           lambda rows, i=row_index, k=field: rows[i].__setitem__(k, None))
            mutate("extra-" + row["kind"], base,
                   lambda rows, i=row_index: rows[i].__setitem__("unexpected", 0))

        ordinary = positives["windows-success"]
        def set_fields(rows, row_number, **fields):
            rows[row_number].update(fields)
        for name, index, values in [
            ("kernel-expiration-claim", 0, dict(timer_expiration_observed=True)),
            ("kernel-ready-claim", 0, dict(ready_to_running_observed=True)),
            ("unrecognized-schema", 0, dict(schema=1)),
            ("changed-rate", 0, dict(interval_usec=20000)),
            ("changed-backlog", 0, dict(backlog_ticks=4)),
            ("bad-clock-domain", 0, dict(clock="CLOCK_MONOTONIC")),
            ("bad-frequency", 0, dict(frequency=0)),
            ("process-cpu-reversal", 0, dict(process_cpu_after_ns=0)),
            ("missing-process-cpu", 0, dict(process_cpu_valid=False)),
            ("worker-cpu-reversal", 1, dict(cpu_after_ns=0)),
            ("missing-worker-cpu", 1, dict(cpu_valid=False)),
            ("truncated", 1, dict(truncated=True)),
            ("sample-count", 1, dict(samples=1)),
            ("wrong-timer-flags", 1, dict(create_flags=0)),
            ("wrong-timer-access", 1, dict(create_access=0)),
            ("create-count", 1, dict(creates=2)),
            ("close-count", 1, dict(closes=0)),
            ("unjoined-creation", 1, dict(timer_created=False)),
            ("close-before-worker-end", 1, dict(close_begin=1_000_999)),
            ("close-after-process-end", 1, dict(close_end=2_000_000)),
            ("successful-close-error", 1, dict(close_error=6)),
            ("too-many-close-failures", 1, dict(close_failures=2)),
            ("shortened-fixed-wait", 2, dict(requested_usec=249, due_100ns=-2490)),
            ("wrong-relative-due", 2, dict(due_100ns=-250)),
            ("absent-set-success", 2, dict(set_called=False)),
            ("absent-wait-success", 2, dict(wait_called=False)),
            ("setup-before-create", 2, dict(set_begin=1_000_100)),
            ("wait-before-setup", 2, dict(wait_begin=1_000_100)),
            ("successful-wait-status", 2, dict(wait_status=0xFFFFFFFF)),
            ("successful-wait-error", 2, dict(error=6)),
            ("false-fallback-path", 2, dict(path="fallback_wait")),
            ("unexpected-recreation", 3, dict(create_called=True)),
            ("noncontiguous-index", 3, dict(index=2)),
            ("overlapping-waits", 3, dict(begin=1_000_200)),
        ]:
            mutate(name, ordinary, lambda rows, i=index, values=values: set_fields(rows, i, **values))
        for fault in ["create", "set", "wait"]:
            rows = positives["windows-" + {"create":"create-refusal-cached", "set":"set-refusal", "wait":"wait-refusal"}[fault]]
            mutate("forced-" + fault + "-wrong-error", rows,
                   lambda changed: changed[2].__setitem__("error", 0))
        mutate("cached-create-error-not-zero", positives["windows-create-refusal-cached"],
               lambda rows: rows[3].__setitem__("error", 50))
        mutate("forged-synthetic-digest", base, lambda rows: rows[-1].__setitem__("digest", 17))
        mutate("lost-first-tick", base, lambda rows: rows.pop(3))
        mutate("duplicate-worker", ordinary, lambda rows: rows.insert(2, copy.deepcopy(rows[1])))
        mutate("record-before-worker", ordinary, lambda rows: rows.__setitem__(slice(1, 3), [rows[2], rows[1]]))
        mutate("missing-worker", ordinary, lambda rows: rows.__setitem__(slice(1, None), []))
        mutate("duplicate-header", ordinary, lambda rows: rows.insert(1, copy.deepcopy(rows[0])))
        mutate("posix-false-windows-path", positives["portable-waits"],
               lambda rows: rows[2].__setitem__("path", "high_resolution_timer"))
        mutate("posix-false-timer", positives["portable-waits"],
               lambda rows: rows[1].__setitem__("timer_created", True))
        evaluate("duplicate-json-key", encoded(ordinary).replace(b'"schema":2', b'"schema":2,"schema":2', 1), True)
        evaluate("empty-record-set", b"", True)
        evaluate("non-object-record", b"[]\n", True)
        evaluate("malformed-json", b"{\n", True)
        for actual in args.actual:
            parsed = reader.read(actual)
            assert parsed["application_qualification"] is False and parsed["physical_work_qualification"] is False
            report["actual_positive_controls"].append(dict(path=str(actual), sha256=sha(actual), status="PASS"))

    report["unexpectedly_accepted"] = [r["name"] for r in report["adverse_controls"] if r["accepted"]]
    report["unexpectedly_rejected"] = [r["name"] for r in report["synthetic_positive_controls"] if not r["accepted"]]
    report["status"] = "FAIL" if report["unexpectedly_accepted"] or report["unexpectedly_rejected"] else "PASS"
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({k: report[k] for k in ["status", "unexpectedly_accepted", "unexpectedly_rejected"]} |
                     dict(adverse_count=len(report["adverse_controls"]), positive_count=len(report["synthetic_positive_controls"]),
                          actual_count=len(report["actual_positive_controls"]), output=str(args.output))))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reader", type=Path, required=True)
    parser.add_argument("--actual", type=Path, action="append", default=[])
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
