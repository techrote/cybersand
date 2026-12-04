#!/usr/bin/env python3
"""Reduce complete native builder observations without implying graphical latency."""
import argparse
import json
import math
from pathlib import Path
import statistics

FIXTURES = {"mixed2048-current", "mixed2048-wave", "wave512", "dense2048-wave"}
PHASES = ("total_us", "setup_us", "install_us", "capture_us", "ledger_us")


def read(paths):
    groups = {}
    for path in paths:
        rows = [json.loads(line) for line in path.read_text().splitlines() if line.strip()]
        if not rows:
            raise ValueError(f"empty campaign: {path}")
        seen = set()
        for row in rows:
            key = (row["fixture"], row["workers"])
            identity = (*key, row["sample"])
            if row.get("scope") != "native-builder-only" or row["fixture"] not in FIXTURES:
                raise ValueError(f"unexpected scope or fixture: {path}")
            if identity in seen or row["sample"] < 0 or not row.get("source"):
                raise ValueError(f"duplicate sample or missing source: {path}")
            if any(not isinstance(row[field], int) or row[field] < 0 for field in PHASES):
                raise ValueError(f"invalid timing: {path}")
            seen.add(identity)
            groups.setdefault(key, []).append(row)
        per_fixture = {fixture: sorted(row["sample"] for row in rows if row["fixture"] == fixture)
                       for fixture in FIXTURES}
        sample_counts = {len(samples) for samples in per_fixture.values()}
        if len(sample_counts) != 1 or 0 in sample_counts:
            raise ValueError(f"incomplete fixture campaign: {path}")
        if any(samples != list(range(len(samples))) for samples in per_fixture.values()):
            raise ValueError(f"incomplete sample sequence: {path}")
    return groups


def distribution(values):
    values = sorted(values)
    nearest = lambda quantile: values[max(0, math.ceil(len(values) * quantile) - 1)]
    return {"samples": len(values), "p50_us": statistics.median(values),
            "p95_us": nearest(.95), "p99_us": nearest(.99), "worst_us": max(values)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, nargs="+", required=True)
    parser.add_argument("--candidate", type=Path, nargs="+", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    baseline, candidate = read(args.baseline), read(args.candidate)
    if baseline.keys() != candidate.keys():
        raise ValueError("baseline/candidate fixture inventories differ")
    result = {"schema": "mainline-native-builder-comparison-v1", "scope": "native-builder-only",
              "limitations": ["Not complete Workbench Place/Reset/Restore or drawn-frame latency.",
                              "Different hardware cannot establish the owner's 250 ms admission objective.",
                              "Small sample tail percentiles are observations, not tail guarantees."],
              "comparisons": []}
    for key in sorted(baseline):
        old, new = baseline[key], candidate[key]
        if len(old) != len(new):
            raise ValueError(f"unmatched sample counts: {key}")
        for field in ("physical_hash", "state_hash", "cells"):
            if len({row[field] for row in old + new}) != 1:
                raise ValueError(f"baseline/candidate identity differs for {field}: {key}")
        entry = {"fixture": key[0], "workers": key[1], "cells": old[0]["cells"],
                 "physical_hash": old[0]["physical_hash"], "state_hash": old[0]["state_hash"],
                 "baseline_sources": sorted({row["source"] for row in old}),
                 "candidate_sources": sorted({row["source"] for row in new}), "phases": {}}
        for phase in PHASES:
            before = distribution([row[phase] for row in old])
            after = distribution([row[phase] for row in new])
            entry["phases"][phase] = {"baseline": before, "candidate": after,
                "median_change_us": after["p50_us"] - before["p50_us"],
                "median_ratio": after["p50_us"] / before["p50_us"] if before["p50_us"] else None}
        result["comparisons"].append(entry)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"out": str(args.out), "comparisons": len(result["comparisons"]),
                      "complete": True, "exact_initial_hashes": True}))


if __name__ == "__main__":
    main()
