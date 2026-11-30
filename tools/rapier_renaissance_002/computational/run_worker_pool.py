#!/usr/bin/env python3
"""Bounded exact-header pool research. No World, Rapier, renderer or owner FPS."""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import platform
import random
import statistics
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def host():
    result = {"platform": platform.platform(), "processor": platform.processor(),
              "logical_cpu_count": os.cpu_count(),
              "affinity": sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None,
              "load_average": os.getloadavg() if hasattr(os, "getloadavg") else None}
    cpu = Path("/proc/cpuinfo")
    if cpu.exists():
        result["cpu_model"] = next((line.split(":", 1)[1].strip() for line in cpu.read_text().splitlines()
                                    if line.startswith("model name")), None)
    for filename in ["/sys/fs/cgroup/cpu.max", "/sys/fs/cgroup/cpu.stat", "/proc/meminfo"]:
        path = Path(filename)
        result[filename] = path.read_text() if path.exists() else "unavailable"
    return result

def summary(values):
    values = sorted(values)
    if not values:
        return None
    return {"count": len(values), "mean": statistics.fmean(values), "median": statistics.median(values),
            "p95": values[min(len(values)-1, int(.95*len(values)))],
            "p99": values[min(len(values)-1, int(.99*len(values)))], "min": values[0], "max": values[-1]}

def save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, separators=(",", ":")) + "\n", encoding="utf-8")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--repetitions", type=int, default=3, choices=range(1, 6))
    parser.add_argument("--dispatches", type=int, default=400)
    parser.add_argument("--smoke", action="store_true")
    parser.add_argument("--contention-note", default="Shared hosted environment; unrelated activity is not controlled.")
    args = parser.parse_args()
    if not 1 <= args.dispatches <= 10000:
        parser.error("--dispatches must be within 1..10000")
    cases = [
        ("tiny_serial", "serial", 1, 1, 0), ("tiny_2_all", "all-workers", 2, 1, 0),
        ("tiny_6_all", "all-workers", 6, 1, 0), ("tiny_12_all", "all-workers", 12, 1, 0),
        ("tiny_6_tasks", "actual-tasks", 6, 1, 0),
        ("tiny2_6_all", "all-workers", 6, 2, 0), ("tiny2_6_tasks", "actual-tasks", 6, 2, 0),
        ("compute_serial", "serial", 1, 24, 8191), ("compute_2_all", "all-workers", 2, 24, 8191),
        ("compute_6_all", "all-workers", 6, 24, 8191), ("compute_12_all", "all-workers", 12, 24, 8191),
        ("compute_6_tasks", "actual-tasks", 6, 24, 8191)]
    if args.smoke:
        cases = [("smoke_all", "all-workers", 2, 3, 10), ("smoke_tasks", "actual-tasks", 2, 3, 10)]
    data = {"schema": "rr002-worker-pool-experiment-v2", "evidence_class": "measured-experimental-apparatus",
            "started_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
            "source_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
            "source_file_sha256": {str(p.relative_to(ROOT)): sha(p) for p in
                [ROOT / "native/src/persistent_worker_pool.hpp", HERE / "worker_pool_probe.cpp", Path(__file__)]},
            "host_before": host(), "contention_note": args.contention_note,
            "scope": "Exact pool primitive, synthetic task body. No native World or physics/application throughput.",
            "runs": [], "failures": []}
    with tempfile.TemporaryDirectory(prefix="rr002-pool-") as temporary:
        executable = Path(temporary) / ("worker_pool_probe.exe" if os.name == "nt" else "worker_pool_probe")
        command = [args.compiler, "-std=c++20", "-O2", "-pthread", "-I", str(ROOT),
                   str(HERE / "worker_pool_probe.cpp"), "-o", str(executable)]
        data["build_command"] = command
        data["compiler_version"] = subprocess.check_output([args.compiler, "--version"], text=True).splitlines()[0]
        try:
            built = subprocess.run(command, capture_output=True, text=True, timeout=60)
            data["build"] = {"returncode": built.returncode, "stdout": built.stdout, "stderr": built.stderr}
            if built.returncode:
                data["failures"].append({"reason": "build failed"})
        except subprocess.TimeoutExpired as error:
            data["failures"].append({"reason": "build timeout", "stdout": str(error.stdout), "stderr": str(error.stderr)})
        if data["failures"]:
            data["pass"] = False
            save(args.output, data)
            return 1
        data["executable_sha256"] = sha(executable)
        randomizer = random.Random(2002)
        for repeat in range(args.repetitions):
            ordered = list(cases)
            randomizer.shuffle(ordered)
            for name, policy, workers, tasks, work in ordered:
                command = [str(executable), "--policy", policy, "--workers", str(workers), "--tasks", str(tasks),
                           "--work", str(work), "--warmup", "20" if args.smoke else "40", "--dispatches",
                           str(min(10, args.dispatches) if args.smoke else args.dispatches)]
                before = time.monotonic()
                row = {"case": name, "repeat": repeat, "command": command}
                try:
                    completed = subprocess.run(command, text=True, capture_output=True, timeout=60)
                    row.update(returncode=completed.returncode, stdout=completed.stdout, stderr=completed.stderr)
                    row["measurement"] = json.loads(completed.stdout)
                    row["dispatch_usec_summary"] = summary(row["measurement"]["dispatch_usec"])
                    if completed.returncode or not row["measurement"]["correct"]:
                        data["failures"].append({"case": name, "repeat": repeat, "reason": "runtime or checksum failure"})
                except (subprocess.TimeoutExpired, json.JSONDecodeError, KeyError) as error:
                    row["error"] = str(error)
                    data["failures"].append({"case": name, "repeat": repeat, "reason": type(error).__name__})
                row["process_wall_seconds"] = time.monotonic() - before
                data["runs"].append(row)
                save(args.output, data)
                print(name, repeat, row.get("dispatch_usec_summary", row.get("error")), flush=True)
    data["host_after"] = host()
    data["finished_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
    data["pass"] = not data["failures"]
    save(args.output, data)
    return int(not data["pass"])

if __name__ == "__main__":
    raise SystemExit(main())
