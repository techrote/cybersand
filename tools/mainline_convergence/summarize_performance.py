#!/usr/bin/env python3
"""Reduce complete native campaigns without pooling run quantiles or host scopes."""
from __future__ import annotations
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
from statistics import median

import native_worker_scaling as scaling
import verify_windows_results as qualification

TIMING = ("tick_mean_ms", "tick_p50_ms", "tick_p95_ms", "tick_p99_ms", "tick_max_ms",
          "ticks_per_s", "process_cpu_seconds", "measured_elapsed_seconds", "build_ms",
          "destroy_ms", "rss_before_mb", "rss_mb", "peak_mb", "rss_after_destroy_mb")
LIFECYCLE = ("construct_ms", "reserve_ms", "temperature_ms", "paint_ms", "destroy_ms",
             "tick_mean_ms", "tick_p50_ms", "tick_p95_ms", "tick_max_ms", "owned_estimate_bytes",
             "rss_before_bytes", "rss_reserved_bytes", "rss_temperature_bytes", "rss_live_bytes",
             "rss_retired_bytes", "rss_peak_bytes", "rss_reported_peak_bytes")


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def distribution(values: list[float]) -> dict:
    if not values:
        raise ValueError("An empty sample is not a completed observation")
    return {"observations": len(values), "values_in_repeat_order": values,
            "median": median(values), "minimum": min(values), "maximum": max(values)}


def compare(baseline: list[dict], candidate: list[dict], fields: tuple[str, ...]) -> dict:
    baseline = sorted(baseline, key=lambda row: row["repeat"])
    candidate = sorted(candidate, key=lambda row: row["repeat"])
    repeats = [row["repeat"] for row in baseline]
    if repeats != [0, 1, 2] or repeats != [row["repeat"] for row in candidate]:
        raise ValueError("Expected three matched, individually complete repetitions")
    result = {}
    for field in fields:
        left, right = ([row[field] for row in group] for group in (baseline, candidate))
        before, after = median(left), median(right)
        result[field] = {"baseline": distribution(left), "candidate": distribution(right),
                         "candidate_change_percent_of_medians": 100 * (after / before - 1) if before > 0 else None,
                         "paired_change_percent": [100 * (b / a - 1) if a > 0 else None for a, b in zip(left, right)]}
    return result


def native_groups(rows: list[dict]) -> list[dict]:
    groups = defaultdict(lambda: defaultdict(list))
    for row in rows:
        key = (row["plan"], tuple(row["command"][1:]), json.dumps(row["environment"], sort_keys=True))
        groups[key][row["variant"]].append(row)
    result = []
    for (plan, arguments, environment), variants in sorted(groups.items()):
        masks = int(arguments[arguments.index("--bodies") + 1]) if "--bodies" in arguments else 0
        result.append({"registered_plan": plan, "workload": arguments[0], "side": int(arguments[1]),
                       "workers": int(arguments[2]), "warmup_ticks": int(arguments[3]),
                       "measured_ticks": int(arguments[4]), "native_transient_masks": masks,
                       "physical_actors": 0, "environment": json.loads(environment),
                       "metrics": compare(variants["baseline"], variants["candidate"], TIMING)})
    return result


def lifecycle_groups(rows: list[dict]) -> list[dict]:
    groups = defaultdict(lambda: defaultdict(list))
    for row in rows:
        value = dict(row)
        # Whole-process RSS differences do not identify an allocator leak.
        value["rss_live_minus_before_bytes"] = row["rss_live_bytes"] - row["rss_before_bytes"]
        value["rss_retired_minus_before_bytes"] = row["rss_retired_bytes"] - row["rss_before_bytes"]
        groups[(row["side"], row["temperature"], row["active_island"])][row["variant"]].append(value)
    fields = LIFECYCLE + ("rss_live_minus_before_bytes", "rss_retired_minus_before_bytes")
    return [{"side": side, "temperature": temperature, "active_island": active,
             "workers": 4, "measured_ticks": 32,
             "metrics": compare(variants["baseline"], variants["candidate"], fields)}
            for (side, temperature, active), variants in sorted(groups.items())]


def worker_groups(rows: list[dict]) -> list[dict]:
    groups = defaultdict(lambda: defaultdict(list))
    for row in rows:
        measured = dict(row["measurement"], repeat=row["repeat"])
        key = tuple(measured[field] for field in ("workload", "side", "workers", "warmup", "ticks"))
        groups[key][row["role"]].append(measured)
    return [{"workload": workload, "side": side, "workers": workers,
             "warmup_ticks": warmup, "measured_ticks": ticks,
             "metrics": compare(variants["accepted_main"], variants["cumulative"], TIMING)}
            for (workload, side, workers, warmup, ticks), variants in sorted(groups.items())]


def summarize(directory: Path, source: str, platform: str) -> dict:
    paths = ["identity.json", "lifecycle.jsonl", "worker-scaling.jsonl", "worker-scaling.host.json",
             "accepted_main.jsonl", "native_donor.jsonl", "admission_donor.jsonl"]
    if platform == "windows":
        for path in sorted(directory.glob("CyberSand-native-results-*/*")):
            if path.name in ("complete.json", "measurements.jsonl"):
                paths.append(path.relative_to(directory).as_posix())
    inputs = {name: digest(directory / name) for name in paths}
    # Completion is re-derived from raw inventory, never from a success label.
    verified = qualification.verify(directory, source, platform=platform)
    identity = json.loads((directory / "identity.json").read_text(encoding="utf-8"))
    worker_rows = qualification.read_rows(directory / "worker-scaling.jsonl")
    worker_count = scaling.check_rows(worker_rows, identity, source)
    host = json.loads((directory / "worker-scaling.host.json").read_text(encoding="utf-8"))
    if host.get("source_sha") != source or host.get("system", "").lower() != platform:
        raise ValueError("Native host metadata is not bound to this source/platform")
    comparisons = {}
    for role in ("accepted_main", "native_donor", "admission_donor"):
        filename = role + ".jsonl"
        comparisons[role] = native_groups(qualification.read_rows(directory / filename))
    result = {"schema": "mainline-native-performance-summary-v1", "source_sha": source,
            "platform": platform, "status": "complete-observations", "qualification": verified,
            "worker_observations": worker_count, "host": host, "controls": identity["controls"],
            "input_sha256": inputs,
            "native_comparisons": comparisons,
            "lifecycle": lifecycle_groups(qualification.read_rows(directory / "lifecycle.jsonl")),
            "worker_scaling": worker_groups(worker_rows),
            "interpretation": [
                "Each latency quantile remains a per-process measured-tick quantile. The reported median is the median of three run quantiles, not a pooled tick quantile.",
                "Cumulative observations from different predecessor batches remain separate; no cross-batch pooling or cross-host comparison is performed.",
                "Positive latency/CPU changes are retained adverse observations, not statistical significance claims. Throughput has the opposite direction of benefit.",
                "Native transient masks are not physical actors. Native tick latency and throughput are not graphical FPS, input latency or complete Workbench admission.",
                "Lifecycle samples compare equal semantic work. Process RSS and native owned estimates have different scopes; retired RSS alone does not establish a leak.",
                "Hosted observations do not establish the AMD owner's admission target or physical acceptance."]}
    if {name: digest(directory / name) for name in paths} != inputs:
        raise ValueError("Native observation bytes changed while being reduced")
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = summarize(args.directory, args.source_sha, args.platform)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({"status": result["status"], "source_sha": args.source_sha,
                      "platform": args.platform, "worker_observations": result["worker_observations"]}))


if __name__ == "__main__":
    main()
