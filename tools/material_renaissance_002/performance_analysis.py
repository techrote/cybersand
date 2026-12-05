#!/usr/bin/env python3
"""Attribute retained native sparse-rest time without changing any gate.

The pre-existing byte epoch wraps on absolute semantic ticks 256, 511, ... .
This reducer partitions original intervals at those known ticks. It never
removes them from throughput, chooses a new representative or clears a HOLD.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def reset_tick(absolute_tick: int) -> bool:
    return absolute_tick > 1 and (absolute_tick - 1) % 255 == 0


def partition(run: dict) -> dict:
    """Keep a whole original process, including every reset and outlier."""
    ticks = run["semantic_ticks"]
    first = run["first_tick"]
    intervals = run["tick_ms"]
    if (not isinstance(ticks, int) or ticks <= 0 or not isinstance(first, int)
            or first < 0 or len(intervals) != ticks
            or run["last_tick"] - first != ticks):
        raise ValueError("incomplete semantic interval sequence")
    if any(not math.isfinite(v) or v < 0 for v in intervals):
        raise ValueError("invalid original interval")
    total = math.fsum(intervals)
    if (total <= 0 or not math.isclose(total, run["elapsed_ms"], rel_tol=1e-9, abs_tol=1e-9)
            or not math.isclose(1000 * ticks / total, run["ticks_per_second"], rel_tol=1e-9)):
        raise ValueError("original aggregate disagrees with retained intervals")
    indices = [i for i in range(ticks) if reset_tick(first + i + 1)]
    reset = math.fsum(intervals[i] for i in indices)
    ordinary = math.fsum(v for i, v in enumerate(intervals) if not reset_tick(first + i + 1))
    if not math.isclose(reset + ordinary, total, rel_tol=1e-12, abs_tol=1e-12):
        raise ValueError("interval partition did not preserve the complete time")
    return {
        "role": run["role"], "repeat": run["repeat"],
        "scene": run["scene"], "side": run["side"], "workers": run["workers"],
        "first_tick": first, "last_tick": run["last_tick"], "semantic_ticks": ticks,
        "ticks_per_second": run["ticks_per_second"], "all_intervals_ms": total,
        "reset_ticks": [first + i + 1 for i in indices], "reset_count": len(indices),
        "reset_intervals_ms": reset, "ordinary_intervals_ms": ordinary,
        "reset_share": reset / total, "observed_material_workers": run["observed_workers"],
        "visited_cells": run["visited_cells"], "zero_work_ticks": run["zero_work_ticks"],
        "setup_tuple_digest": run["setup_tuple_digest"],
        "final_tuple_digest": run["final_tuple_digest"],
    }


def median_process(rows: list[dict]) -> dict:
    if not rows or len(rows) % 2 == 0:
        raise ValueError("an odd original process count is required for exact median attribution")
    return sorted(rows, key=lambda row: (row["ticks_per_second"], row["repeat"]))[len(rows) // 2]


def analyze(path: Path) -> dict:
    runs = [json.loads(line) for line in path.read_text().splitlines() if line.strip()]
    # Validate all original records, including active rows, before selecting the
    # narrow diagnostic family. This does not re-register or rerun their gates.
    partitions = [partition(run) for run in runs]
    sparse = [row for row in partitions if row["scene"] == "sparse_rest"]
    groups = []
    for side, workers in sorted({(row["side"], row["workers"]) for row in sparse}):
        group = [row for row in sparse if row["side"] == side and row["workers"] == workers]
        medians = {}
        for role in ("baseline", "candidate"):
            rows = [row for row in group if row["role"] == role]
            medians[role] = median_process(rows)
        baseline, candidate = medians["baseline"], medians["candidate"]
        retention = candidate["ticks_per_second"] / baseline["ticks_per_second"]
        groups.append({
            "side": side, "workers": workers, "original_throughput_retention": retention,
            "original_95_percent_gate_pass": retention >= 0.95,
            "median_processes": medians,
            "median_process_total_difference_ms": candidate["all_intervals_ms"] - baseline["all_intervals_ms"],
            "median_process_reset_difference_ms": candidate["reset_intervals_ms"] - baseline["reset_intervals_ms"],
            "median_process_ordinary_difference_ms": candidate["ordinary_intervals_ms"] - baseline["ordinary_intervals_ms"],
            "all_original_processes": group,
        })
    manifest = path.parent / "probe-binaries.sha256"
    binary_hashes = {}
    if manifest.exists():
        for line in manifest.read_text().splitlines():
            value, name = line.split(maxsplit=1)
            binary_hashes[Path(name).name] = value
    return {
        "schema": "mr002-sparse-epoch-attribution-v1",
        "disposition": "DIAGNOSTIC_ONLY_REGISTERED_FAILURES_UNCHANGED",
        "raw_sha256": sha256(path), "raw_filename": path.name,
        "campaign_name": path.parent.name,
        "original_processes": len(runs),
        "original_semantic_ticks": sum(row["semantic_ticks"] for row in runs),
        "binary_hashes": binary_hashes,
        "reset_rule": "absolute tick >= 256 and (tick - 1) modulo 255 == 0",
        "median_rule": "the original middle process by throughput; no interval removed",
        "groups": groups,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--runs", type=Path, action="append", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("choose a new output; retained evidence is never overwritten")
    result = {"schema": "mr002-retained-performance-localization-v1",
              "campaigns": [analyze(path) for path in args.runs]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
