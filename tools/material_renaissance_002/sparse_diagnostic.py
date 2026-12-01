#!/usr/bin/env python3
"""Prospectively record bounded sparse-rest A/B, A/A and EP1v2 diagnostics.

This is not the registered 108-process material gate. It keeps that apparatus
unchanged, uses all its tick intervals and cannot promote a runtime or clear a
previous failure. Supply six source-bound standalone probes compiled beforehand.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess

from performance_analysis import median_process, partition


def utc() -> str:
    return datetime.now(timezone.utc).isoformat()


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binaries", type=Path, required=True)
    parser.add_argument("--output-directory", type=Path, required=True)
    parser.add_argument("--affinity", default="5-8")
    parser.add_argument("--repeats", type=int, default=9)
    args = parser.parse_args()
    if args.repeats < 3 or args.repeats % 2 == 0:
        parser.error("use an odd repeat count of at least three")
    if args.output_directory.exists():
        parser.error("choose a fresh directory; never overwrite measurements")
    binaries = {f"{role}-{opt}": (args.binaries / f"{role}-{opt}").resolve(strict=True)
                for role in ("accepted", "predecessor", "ep1v2") for opt in ("o2", "o3")}
    plan = []
    for opt in ("o2", "o3"):
        for workers in (1, 4):
            for comparison, left, right in (
                ("accepted-vs-predecessor", "accepted", "predecessor"),
                ("identical-predecessor-control", "predecessor", "predecessor"),
                ("predecessor-vs-isolated-ep1v2", "predecessor", "ep1v2"),
            ):
                for repeat in range(args.repeats):
                    roles = (("baseline", left), ("candidate", right))
                    if repeat % 2:
                        roles = tuple(reversed(roles))
                    for role, executable in roles:
                        plan.append({"comparison": comparison, "optimization": opt,
                                     "workers": workers, "repeat": repeat, "role": role,
                                     "binary": f"{executable}-{opt}"})
    registration = {
        "schema": "mr002-sparse-diagnostic-registration-v1", "recorded_before_measurement": utc(),
        "disposition": "DIAGNOSTIC_ONLY_NO_REGISTERED_GATE_REPLACEMENT",
        "baseline_source": "2e8d81dd9510657e537e52a6e9e493e9576bf89c",
        "predecessor_source": "b9f3e0f579a63b286a9cbf77968578debb0988c0",
        "ep1v2_donor": "06807a3a484738f612015458c3f61bd2a154814a",
        "ep1v2_scope": "only the World::begin_tick epoch-reset hunk; diagnostic source copy",
        "compiler": subprocess.check_output(["g++", "--version"], text=True).splitlines()[0],
        "common_flags": "-std=c++20 -pthread", "o2_flags": "-O2", "o3_flags": "-O3 -DNDEBUG",
        "host": platform.platform(), "available_affinity": sorted(os.sched_getaffinity(0)),
        "cpu_model": next((x.partition(":")[2].strip() for x in Path("/proc/cpuinfo").read_text().splitlines()
                           if x.startswith("model name")), "unknown"),
        "process_affinity": args.affinity, "apparatus": "unchanged native/bench/material_renaissance.cpp",
        "fixture": {"scene": "sparse_rest", "size": 2048, "ticks": 4096, "warmup": 32, "seed": 807},
        "repeats_per_group": args.repeats, "planned_processes": len(plan),
        "planned_semantic_ticks": len(plan) * 4096,
        "binary_sha256": {name: sha256(path) for name, path in binaries.items()},
        "process_plan": plan,
        "interpretation": "No significance claim, no selected rerun, no removed interval; A/A diagnoses sensitivity.",
    }
    args.output_directory.mkdir(parents=True)
    (args.output_directory / "registration.json").write_text(json.dumps(registration, indent=2) + "\n")
    before = utc()
    runs = []
    with (args.output_directory / "runs.jsonl").open("x") as raw:
        for index, row in enumerate(plan):
            command = ["taskset", "-c", args.affinity, str(binaries[row["binary"]]), "--scene", "sparse_rest",
                       "--size", "2048", "--ticks", "4096", "--warmup", "32", "--seed", "807",
                       "--workers", str(row["workers"])]
            started = utc()
            process = subprocess.run(command, text=True, capture_output=True, timeout=120)
            if process.returncode:
                (args.output_directory / "failure.json").write_text(json.dumps({"row": row, "command": command,
                    "returncode": process.returncode, "stdout": process.stdout, "stderr": process.stderr}, indent=2))
                raise RuntimeError("probe failed; original diagnostics retained")
            result = json.loads(process.stdout)
            expected = {"scene": "sparse_rest", "side": 2048, "workers": row["workers"],
                        "semantic_ticks": 4096, "warmup_ticks": 32, "seed": 807}
            if any(result.get(key) != value for key, value in expected.items()):
                raise RuntimeError("probe returned a fixture outside the recorded plan")
            result.update(row)
            result.update(command=command, started_at=started, completed_at=utc())
            partition(result)
            raw.write(json.dumps(result, sort_keys=True) + "\n")
            raw.flush()
            runs.append(result)
            if (index + 1) % (2 * args.repeats) == 0:
                print(f"{index+1}/{len(plan)} {row['comparison']} {row['optimization']} workers={row['workers']}", flush=True)
    groups = []
    for comparison, optimization, workers in sorted({(r["comparison"], r["optimization"], r["workers"]) for r in runs}):
        selected = [r for r in runs if (r["comparison"], r["optimization"], r["workers"]) ==
                    (comparison, optimization, workers)]
        medians = {role: median_process([partition(r) for r in selected if r["role"] == role])
                   for role in ("baseline", "candidate")}
        ratio = medians["candidate"]["ticks_per_second"] / medians["baseline"]["ticks_per_second"]
        groups.append({"comparison": comparison, "optimization": optimization, "workers": workers,
            "retention": ratio, "descriptive_95_percent_comparison": ratio >= 0.95,
            "all_state_tuples_equal": len({(r["setup_tuple_digest"], r["final_tuple_digest"]) for r in selected}) == 1,
            "median_processes": medians,
            "per_process_throughput": {role: [r["ticks_per_second"] for r in selected if r["role"] == role]
                                       for role in ("baseline", "candidate")},
            "all_process_partitions": [partition(r) for r in selected]})
    summary = {"schema": "mr002-sparse-diagnostic-summary-v1", "started_at": before, "completed_at": utc(),
               "disposition": "DIAGNOSTIC_ONLY_REGISTERED_FAILURES_UNCHANGED", "groups": groups,
               "processes": len(runs), "measured_semantic_ticks": sum(r["semantic_ticks"] for r in runs),
               "registration_sha256": sha256(args.output_directory / "registration.json"),
               "runs_sha256": sha256(args.output_directory / "runs.jsonl")}
    (args.output_directory / "summary.json").write_text(json.dumps(summary, indent=2, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
