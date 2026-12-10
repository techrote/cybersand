#!/usr/bin/env python3
"""Balanced synthetic 006B helper campaign with exact input/binary receipts.

Compile native/bench/worker_cadence_timing.cpp using the platform compiler first.
This runner executes that binary; it does not build or qualify a native DLL.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time

from read_timing_specimen import read, require

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
HEADER = ROOT / "godot/native_extension/worker_poll_wait.hpp"
ORIGINAL_HEADER_SHA256 = "397a336b05e51c98b56cd39ea504887ab77e01f302995c95c10c03a98868328b"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def main(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    binary = args.binary.resolve()
    require(binary.is_file(), "specimen binary missing")
    require(digest(HEADER) == ORIGINAL_HEADER_SHA256, "actual B helper changed: re-review specimen basis")
    source = git("rev-parse", "HEAD")
    if args.expected_source:
        require(source == args.expected_source, "source mismatch")
    loads = [int(s) for s in args.loads.split(",")]
    require(loads and len(set(loads)) == len(loads) and all(0 <= n <= 64 for n in loads), "bad load populations")
    caps = [int(s) for s in args.bounded_caps.split(",")] if args.bounded_caps else []
    require(len(set(caps)) == len(caps) and all(n in {500, 1000, 2000, 4000} for n in caps),
            "bounded candidate caps must be distinct values from 500,1000,2000,4000")
    inputs = [HEADER, ROOT / "native/bench/worker_cadence_timing.cpp", Path(__file__), HERE / "read_timing_specimen.py"]
    record = {"schema": "cybersand.006b.timing-specimen-campaign.v1", "status": "running",
              "start_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
              "source": source, "tree": git("rev-parse", "HEAD^{tree}"),
              "working_tree_status": git("status", "--porcelain", "--untracked-files=normal"),
              "inputs": {p.relative_to(ROOT).as_posix(): digest(p) for p in inputs},
              "binary": {"name": binary.name, "sha256": digest(binary), "bytes": binary.stat().st_size},
              "platform": platform.platform(), "python": sys.version, "os_cpu_count": os.cpu_count(),
              "available_affinity": sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None,
              "kernel_attribution": False, "application_qualification": False, "physical_work_qualification": False,
              "comparisons": [], "cases": []}
    if caps:
        record["bounded_caps_usec"] = caps
    receipt = output / "timing-campaign.json"

    def save():
        receipt.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n")

    def execute(name, mode, count, usec, timers=1, load=0, fault="none", iterations=0):
        path = output / (name + ".jsonl")
        command = [str(binary), str(path), mode, str(count), str(usec), str(timers), str(load), fault,
                   str(iterations), "confirm-synthetic"]
        case = {"name": name, "command": command, "status": "running"}
        record["cases"].append(case)
        save()
        before = time.monotonic()
        try:
            # The specimen creates threads only, never children. subprocess.run
            # terminates/reaps that one process on timeout; no descendant tree.
            process = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                     text=True, timeout=args.case_timeout, cwd=ROOT)
            log = output / (name + ".log")
            log.write_text(process.stdout)
            case.update(returncode=process.returncode, elapsed_seconds=time.monotonic()-before,
                        log=log.name, log_sha256=digest(log), timed_out=False)
            require(process.returncode == 0, "specimen execution failed: " + name)
            parsed = read(path)
            parsed_path = output / (name + ".summary.json")
            parsed_path.write_text(json.dumps(parsed, indent=2, sort_keys=True) + "\n")
            case.update(status="PASS", raw=path.name, raw_sha256=digest(path),
                        summary=parsed_path.name, summary_sha256=digest(parsed_path))
            return parsed
        except subprocess.TimeoutExpired as exc:
            case.update(status="FAIL", timed_out=True, elapsed_seconds=time.monotonic()-before,
                        error=str(exc))
            return None
        except Exception as exc:
            case.update(status="FAIL", elapsed_seconds=time.monotonic()-before, error=repr(exc))
            return None
        finally:
            save()

    save()
    if not args.cadence_only:
        for usec, count in [(100, 2000), (250, 4000), (1000, 1000), (5000, 200), (16667, 120)]:
            execute(f"duration-{usec}", "wait", count, usec)
        for timers in [4, 8]:
            execute(f"concurrent-{timers}", "wait", 2000, 250, timers=timers)
        if os.name == "nt":
            for fault in ["create", "set", "wait"]:
                execute(f"fault-{fault}", "wait", 32, 250, fault=fault)
    for load in loads:
        for cap in caps or [None]:
            comparison_mode = "bounded" if cap is not None else "deadline"
            pair = {"load_workers": load, "order": ["poll", comparison_mode, comparison_mode, "poll"],
                    "ticks_per_case": args.ticks, "work_iterations": args.work_iterations, "runs": []}
            if cap is not None:
                pair["bounded_cap_usec"] = cap
            record["comparisons"].append(pair)
            for index, mode in enumerate(pair["order"]):
                cap_name = f"-cap{cap}" if cap is not None else ""
                result = execute(f"cadence-load{load}{cap_name}-{index}-{mode}", mode, args.ticks,
                                 cap if mode == "bounded" else 250, load=load, iterations=args.work_iterations)
                pair["runs"].append(result["workers"][0] if result else None)
            complete = all(row is not None for row in pair["runs"])
            pair["synthetic_work_equal"] = complete and len({row["final_synthetic_digest"] for row in pair["runs"]}) == 1
            pair["application_work_equal"] = None
            save()
    record["end_utc"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
    record["status"] = "PASS" if all(c["status"] == "PASS" for c in record["cases"]) and all(
        c["synthetic_work_equal"] for c in record["comparisons"]) else "FAIL"
    record["interpretation"] = ("An exact-helper API-path and synthetic fixed-work witness. It does not split timer expiration "
                                "from Ready-to-Running delay, and does not qualify CyberSand application cadence or physics.")
    save()
    print(json.dumps({"status": record["status"], "receipt": str(receipt), "cases": len(record["cases"])}))
    return 0 if record["status"] == "PASS" else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-source")
    parser.add_argument("--loads", default="0,2,4,8")
    parser.add_argument("--ticks", type=int, default=180)
    parser.add_argument("--work-iterations", type=int, default=1024)
    parser.add_argument("--case-timeout", type=int, default=90)
    parser.add_argument("--cadence-only", action="store_true")
    parser.add_argument("--bounded-caps", help="Compare each specified cap against unchanged 250us polling in ABBA order")
    args = parser.parse_args()
    require(2 <= args.ticks <= 3600 and 0 <= args.work_iterations <= 1_000_000 and 1 <= args.case_timeout <= 300,
            "invalid bounded campaign arguments")
    raise SystemExit(main(args))
