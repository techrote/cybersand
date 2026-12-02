#!/usr/bin/env python3
"""Require complete, source-bound Windows native performance observations."""
from __future__ import annotations
import argparse
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "simulation_qualification"))
from performance import plans


def read_rows(path: Path) -> list[dict]:
    rows = [json.loads(line) for line in path.read_text(encoding="utf-8-sig").splitlines() if line.strip()]
    if not rows or not all(isinstance(row, dict) for row in rows):
        raise ValueError("Missing or invalid measurements: " + str(path))
    return rows


def timing_inventory() -> set[tuple]:
    result = set()
    for plan, cases in plans(4096).items():
        for workload, side, workers, warmup, ticks, extra, overrides in cases:
            arguments = (workload, str(side), str(workers), str(warmup), str(ticks), *extra, "--diag")
            environment = json.dumps({"ENGINE_BENCH_PJT": "2", **overrides}, sort_keys=True)
            for repeat in range(3):
                for variant in ("baseline", "candidate"):
                    result.add((plan, arguments, environment, repeat, variant))
    return result


def check_timing(rows: list[dict], binaries: dict[str, str]) -> int:
    expected = timing_inventory()
    seen = set()
    for row in rows:
        key = (row.get("plan"), tuple(row.get("command", [])[1:]),
               json.dumps(row.get("environment"), sort_keys=True), row.get("repeat"), row.get("variant"))
        if key not in expected or key in seen:
            raise ValueError("Unexpected or duplicate timing observation")
        seen.add(key)
        if (row.get("passed") is not True or row.get("exit") != 0
                or row.get("executable_sha256") != binaries[key[-1]]):
            raise ValueError("Unsuccessful or foreign timing observation")
        arguments = key[1]
        if any(row.get(field) != int(arguments[index])
               for field, index in (("side", 1), ("workers", 2), ("warmup", 3), ("ticks", 4))):
            raise ValueError("Observed workload differs from requested timing scope")
        if row.get("workload") != arguments[0] or row.get("completed_ticks") != int(arguments[3]) + int(arguments[4]):
            raise ValueError("Incomplete native semantic work")
        quantiles = [row.get(field) for field in ("tick_p50_ms", "tick_p95_ms", "tick_p99_ms", "tick_max_ms")]
        if any(type(value) not in (int, float) or not math.isfinite(value) or value < 0 for value in quantiles):
            raise ValueError("Invalid native latency observation")
        if quantiles != sorted(quantiles):
            raise ValueError("Unordered native latency quantiles")
    if seen != expected:
        raise ValueError("Incomplete native timing inventory")
    return len(seen)


def check_lifecycle(rows: list[dict], binaries: dict[str, str], sources: dict[str, str]) -> int:
    expected = set()
    for side in (4096, 8192, 16384):
        for temperature in (False, True):
            for active in (False, True):
                arguments = ("--side", str(side), "--workers", "4", "--ticks", "32", "--cores", "8192", "--diag")
                arguments += ("--temp",) if temperature else ()
                arguments += ("--active",) if active else ()
                for repeat in range(3):
                    for variant in ("baseline", "candidate"):
                        expected.add((arguments, repeat, variant))
    seen = set()
    for row in rows:
        key = (tuple(row.get("command", [])[1:]), row.get("repeat"), row.get("variant"))
        if key not in expected or key in seen:
            raise ValueError("Unexpected or duplicate lifecycle observation")
        seen.add(key)
        if (row.get("passed") is not True or row.get("exit") != 0
                or row.get("executable_sha256") != binaries[key[-1]]
                or row.get("source_commit") != sources[key[-1]]
                or row.get("completed_ticks") != 32 or row.get("requested_ticks") != 32):
            raise ValueError("Incomplete or foreign lifecycle observation")
    if seen != expected:
        raise ValueError("Incomplete native lifecycle inventory")
    return len(seen)


def verify(directory: Path, source: str) -> dict:
    identity = json.loads((directory / "identity.json").read_text())
    controls = identity.get("controls", {})
    if (identity.get("source_sha") != source or identity.get("platform") != "windows"
            or identity.get("status") != "verified"
            or set(controls) != {"accepted_main", "native_donor", "admission_donor", "cumulative"}
            or controls["cumulative"].get("source_commit") != source):
        raise ValueError("Missing exact-source Windows controls")
    result = {}
    for role in ("accepted_main", "native_donor", "admission_donor"):
        result[role] = check_timing(read_rows(directory / (role + ".jsonl")), {
            "baseline": controls[role]["executables"]["engine_bench"],
            "candidate": controls["cumulative"]["executables"]["engine_bench"]})
    result["lifecycle"] = check_lifecycle(read_rows(directory / "lifecycle.jsonl"),
        {variant: controls[role]["executables"]["world_lifecycle"]
         for variant, role in (("baseline", "accepted_main"), ("candidate", "cumulative"))},
        {variant: controls[role]["source_commit"]
         for variant, role in (("baseline", "accepted_main"), ("candidate", "cumulative"))})
    completions = list(directory.glob("CyberSand-native-results-*/complete.json"))
    if len(completions) != 1:
        raise ValueError("Missing unique extracted launcher completion")
    completion = json.loads(completions[0].read_text(encoding="utf-8-sig"))
    if (completion.get("source_sha") != source or completion.get("status") != "passed"
            or completion.get("smoke_only") is not True or completion.get("measurements") != 4):
        raise ValueError("Incomplete extracted launcher execution")
    return {"source_sha": source, "status": "passed", "observations": result,
            "scope": "hosted Windows native controls; physical owner acceptance remains outstanding"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    args = parser.parse_args()
    value = verify(args.directory, args.source_sha)
    (args.directory / "complete.json").write_text(json.dumps(value, indent=2) + "\n")
    print(json.dumps(value, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
