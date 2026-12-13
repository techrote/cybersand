#!/usr/bin/env python3
"""Matched cumulative native observations using the unchanged #892 apparatus.

This is a development comparison. It neither replaces the original native and
material admission populations nor changes their numerical requirements.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import compare
import timing

CONTROL = "7794b15d44966b255e98065a5b36f49c29bd1f88"
APPARATUS = Path("tools/simulation_qualification/engine_bench.cpp")
ROLES = ("control", "candidate")
WORKLOADS = ("sand_rain", "dense_mixed", "wave_dam", "pf_dam",
             "pf_sealed", "game_mixed", "react_acid", "settled")
WORKERS = (1, 2, 4, 6)
SEMANTICS = ("physical_hash", "completed_ticks", "visited_per_tick", "moved_per_tick",
             "cores_per_tick", "active_chunks", "active_blocks", "deferred_per_tick",
             "dirty_chunks_per_tick", "allocations", "blasts_refused")
METRICS = ("ticks_per_s", "tick_mean_ms", "tick_p50_ms", "tick_p95_ms",
           "tick_p99_ms", "tick_max_ms", "build_ms", "warmup_ms", "hash_ms",
           "destroy_ms", "process_cpu_seconds", "measured_elapsed_seconds",
           "rss_mb", "peak_mb", "rss_after_destroy_mb")


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n")


def validate(row: dict, workload: str, workers: int, warmup: int, ticks: int) -> None:
    expected = {"workload": workload, "side": 512, "workers": workers,
                "warmup": warmup, "ticks": ticks, "completed_ticks": warmup + ticks,
                "diag": 1, "serial": 0, "fine": 0, "gap_us": 0, "blasts_per_tick": 0}
    if any(row.get(key) != value for key, value in expected.items()):
        raise ValueError("Original apparatus dimensions, policy or semantic interval changed")
    # Resting scenes can legitimately have no dispatched work. Record that
    # population instead of pretending every requested worker was useful.
    observed = row.get("workers_observed")
    if type(observed) not in (int, float) or not 0 <= observed <= workers:
        raise ValueError("Impossible observed native worker population")
    for key in (*METRICS, *SEMANTICS[1:]):
        if type(row.get(key)) not in (int, float) or not math.isfinite(row[key]) or row[key] < 0:
            raise ValueError("Missing, negative or nonfinite native observation: " + key)
    fingerprint = row.get("physical_hash")
    if not isinstance(fingerprint, str) or len(fingerprint) != 16 or not all(
            c in "0123456789abcdef" for c in fingerprint) or int(fingerprint, 16) == 0:
        raise ValueError("Missing actual final physical fingerprint")
    if not (row["tick_p50_ms"] <= row["tick_p95_ms"] <= row["tick_p99_ms"] <= row["tick_max_ms"]):
        raise ValueError("Impossible native timing percentile order")
    if row["ticks_per_s"] <= 0 or row["measured_elapsed_seconds"] <= 0:
        raise ValueError("No measured native interval")


def execute(binary: Path, role: str, workload: str, workers: int, warmup: int,
            ticks: int, destination: Path, trace: bool = False) -> dict:
    trace_path = destination.with_suffix(".trace")
    command = [str(binary), workload, "512", str(workers), str(warmup), str(ticks), "--diag", "--hash"]
    if trace:
        command += ["--hash-trace", str(trace_path)]
    environment = {k: v for k, v in os.environ.items() if not k.startswith("ENGINE_BENCH_")}
    environment["ENGINE_BENCH_PJT"] = "2"
    row = {"role": role, "command": command, "environment": {"ENGINE_BENCH_PJT": "2"},
           "executable_sha256": compare.digest(binary), "status": "running"}
    started = time.monotonic()
    try:
        with destination.with_suffix(".stdout").open("wb") as out, destination.with_suffix(".stderr").open("wb") as err:
            process = subprocess.run(command, stdout=out, stderr=err, env=environment, timeout=600)
        row["returncode"] = process.returncode
        if process.returncode != 0:
            raise ValueError("Native process failed with return code " + str(process.returncode))
        data = destination.with_suffix(".stdout").read_text()
        parsed = [json.loads(line) for line in data.splitlines() if line.startswith("{")]
        if len(parsed) != 1:
            raise ValueError("Native process did not emit exactly one terminal result")
        validate(parsed[0], workload, workers, warmup, ticks)
        row["result"] = parsed[0]
        if trace:
            lines = trace_path.read_text().splitlines()
            if len(lines) != warmup + ticks or any(len(line.split()) != 9 or int(line.split()[0]) != index + 1
                                                  for index, line in enumerate(lines)):
                raise ValueError("Native semantic witness omitted a completed interval")
            row["trace_sha256"] = compare.digest(trace_path)
        row["status"] = "passed"
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        row.update(status="failed", error=str(error))
    finally:
        row["wall_seconds"] = time.monotonic() - started
        row["logs"] = {suffix: {"path": destination.with_suffix(suffix).name,
                                "sha256": compare.digest(destination.with_suffix(suffix))}
                       for suffix in (".stdout", ".stderr", ".trace") if destination.with_suffix(suffix).is_file()}
        write(destination.with_suffix(".json"), row)
    return row


def reduce_group(rows: list[dict]) -> dict:
    complete = len(rows) == 4 and all(row["status"] == "passed" for row in rows)
    if not complete or any(sum(row["role"] == role for row in rows) != 2 for role in ROLES):
        return {"complete": False, "state_and_work_equal": False}
    equal = all(len({json.dumps(row["result"][key], sort_keys=True) for row in rows}) == 1 for key in SEMANTICS)
    roles = {role: {key: statistics.median(row["result"][key] for row in rows if row["role"] == role)
                    for key in METRICS} for role in ROLES}
    return {"complete": True, "state_and_work_equal": equal, "roles": roles,
            "candidate_over_control_throughput": roles["candidate"]["ticks_per_s"] / roles["control"]["ticks_per_s"],
            "worst_native_tick_ms": {role: max(row["result"]["tick_max_ms"] for row in rows if row["role"] == role)
                                     for role in ROLES},
            "observed_workers": {role: [row["result"]["workers_observed"] for row in rows if row["role"] == role]
                                 for role in ROLES}}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        parser.error("Output must be new; original experiments are immutable")
    output.mkdir(parents=True)
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("Compiler unavailable")
    candidate = compare.git("rev-parse", "--verify", args.candidate_ref + "^{commit}")
    registration = {"schema": "cybersand.cumulative-mechanical.native-comparison.v1",
        "started_utc": dt.datetime.now(dt.timezone.utc).isoformat(), "control": CONTROL, "candidate": candidate,
        "workloads": WORKLOADS, "workers": WORKERS, "side": 512, "warmup_ticks": [0, 128],
        "measured_ticks": 128, "order": "ABBA, reversed in alternate groups", "observations_per_role": 2,
        "semantic_witness_ticks": 64, "semantic_witness_scope": "All eight original trace channels, every interval, each workload and worker population",
        "hardware": timing.cpu(), "observations_removed": 0, "development_subset": True,
        "original_admission_replaced": False, "performance_requirement_closed": False,
        "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    write(output / "registration.json", registration)
    report = {**registration, "status": "building", "builds": {}, "semantic_witnesses": [], "groups": []}
    try:
        original = subprocess.check_output(["git", "show", CONTROL + ":" + APPARATUS.as_posix()], cwd=ROOT)
        if original != (ROOT / APPARATUS).read_bytes():
            raise ValueError("The original cumulative native apparatus changed")
        sources = compare.stage_sources(output, CONTROL, ROOT, ROOT / APPARATUS,
                                        candidate_ref=candidate, apparatus_path=APPARATUS)
        report["source_inputs"] = sources
        binaries = {}
        for role in ROLES:
            binaries[role], report["builds"][role] = compare.build(output, role, compiler, False, [], sources[role],
                apparatus=APPARATUS, binary_name="engine-bench")
            write(output / "report.json", report)
        runs = output / "runs"
        runs.mkdir()
        report["status"] = "running"
        for workload in WORKLOADS:
            for workers in WORKERS:
                label = f"{workload}-w{workers}"
                witnesses = [execute(binaries[role], role, workload, workers, 0, 64,
                                      runs / (label + "-semantic-" + role), trace=True) for role in ROLES]
                equal = (all(row["status"] == "passed" for row in witnesses)
                         and witnesses[0]["trace_sha256"] == witnesses[1]["trace_sha256"])
                report["semantic_witnesses"].append({"workload": workload, "workers": workers,
                    "all_original_trace_channels_equal": equal, "runs": witnesses})
                for warmup in (0, 128):
                    order = ("control", "candidate", "candidate", "control")
                    if len(report["groups"]) % 2:
                        order = ("candidate", "control", "control", "candidate")
                    rows = [execute(binaries[role], role, workload, workers, warmup, 128,
                             runs / f"{label}-warm{warmup}-{position}-{role}") for position, role in enumerate(order)]
                    group = {"workload": workload, "workers": workers, "warmup": warmup,
                             "runs": rows, **reduce_group(rows)}
                    report["groups"].append(group)
                    write(output / "report.json", report)
                    print(json.dumps({key: group[key] for key in ("workload", "workers", "warmup", "complete", "state_and_work_equal")}), flush=True)
        exact = all(group["complete"] and group["state_and_work_equal"] for group in report["groups"])
        exact = exact and all(row["all_original_trace_channels_equal"] for row in report["semantic_witnesses"])
        if any(compare.digest(binary) != report["builds"][role]["binary_sha256"] for role, binary in binaries.items()):
            raise ValueError("A compiled runtime changed during the registered comparison")
        report["status"] = "passed" if exact else "failed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / "report.json", report)
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
