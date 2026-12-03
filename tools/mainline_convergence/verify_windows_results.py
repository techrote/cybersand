#!/usr/bin/env python3
"""Require complete, source-bound native performance observations on each host."""
from __future__ import annotations
import argparse
import json
import math
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "simulation_qualification"))
from performance import plans
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ci"))
from mainline_convergence_request import REQUIRED_ANCESTORS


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


def finite_metrics(row: dict, fields: tuple[str, ...], positive: tuple[str, ...] = ()) -> None:
    for field in fields:
        value = row.get(field)
        if type(value) not in (int, float) or not math.isfinite(value) or value < 0 or (field in positive and value == 0):
            raise ValueError("Missing or invalid observed metric: " + field)


def native_metrics(row: dict) -> None:
    finite_metrics(row, ("tick_mean_ms", "tick_p50_ms", "tick_p95_ms", "tick_p99_ms", "tick_max_ms",
        "ticks_per_s", "process_cpu_seconds", "measured_elapsed_seconds", "build_ms", "destroy_ms",
        "rss_before_mb", "rss_mb", "peak_mb", "rss_after_destroy_mb"),
        ("ticks_per_s", "measured_elapsed_seconds", "rss_before_mb", "rss_mb", "peak_mb", "rss_after_destroy_mb"))
    quantiles = [row[field] for field in ("tick_p50_ms", "tick_p95_ms", "tick_p99_ms", "tick_max_ms")]
    if quantiles != sorted(quantiles):
        raise ValueError("Unordered native latency quantiles")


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
        native_metrics(row)
    if seen != expected:
        raise ValueError("Incomplete native timing inventory")
    return len(seen)


def check_lifecycle(rows: list[dict], binaries: dict[str, str], sources: dict[str, str],
                    *, sides=(4096, 8192, 16384)) -> int:
    if sides not in ((4096, 8192), (4096, 8192, 16384)):
        raise ValueError("Unregistered complete lifecycle platform scope")
    expected = set()
    for side in sides:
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
        arguments = key[0]
        if (row.get("schema") != 1 or row.get("side") != int(arguments[1]) or row.get("workers") != 4
                or row.get("temperature") is not ("--temp" in arguments)
                or row.get("active_island") is not ("--active" in arguments)
                or row.get("diagnostics") is not True or row.get("parallel_job_threshold") != 2
                or row.get("core_capacity") != 8192 or row.get("rss_available") is not True
                or row.get("rss_peak_method") != "max_reported_hwm_and_observed_rss"):
            raise ValueError("Observed lifecycle scope or memory availability differs")
        finite_metrics(row, ("construct_ms", "reserve_ms", "temperature_ms", "paint_ms", "destroy_ms",
            "tick_mean_ms", "tick_p50_ms", "tick_p95_ms", "tick_max_ms", "chunks", "owned_estimate_bytes",
            "rss_before_bytes", "rss_reserved_bytes", "rss_temperature_bytes", "rss_live_bytes", "rss_retired_bytes",
            "rss_peak_bytes", "rss_reported_peak_bytes"),
            ("chunks", "owned_estimate_bytes", "rss_before_bytes", "rss_live_bytes", "rss_peak_bytes"))
        quantiles = [row[field] for field in ("tick_p50_ms", "tick_p95_ms", "tick_max_ms")]
        if quantiles != sorted(quantiles):
            raise ValueError("Unordered lifecycle latency quantiles")
    if seen != expected:
        raise ValueError("Incomplete native lifecycle inventory")
    return len(seen)


def check_smoke(rows: list[dict], source: str, controls: dict) -> None:
    roles = ["accepted_main", "native_donor", "admission_donor", "cumulative"]
    if [row.get("role") for row in rows] != roles:
        raise ValueError("Incomplete or reordered extracted-launcher measurements")
    for row, role in zip(rows, roles):
        if (row.get("source_sha") != controls[role]["source_commit"] or row.get("harness_sha") != source
                or row.get("executable_sha256") != controls[role]["executables"]["engine_bench"]
                or row.get("repeat") != 0 or row.get("native_transient_masks") != 0
                or row.get("smoke_only") is not True or row.get("fixture") != "package smoke only"):
            raise ValueError("Foreign or mismatched extracted-launcher observation")
        measured = row.get("measurement", {})
        expected = dict(workload="wave_dam", side=128, workers=1, warmup=0, ticks=4, completed_ticks=4)
        if any(measured.get(key) != value for key, value in expected.items()):
            raise ValueError("Incomplete extracted-launcher semantic work")
        native_metrics(measured)


def validate_identity(identity: dict, source: str, platform: str) -> dict:
    if platform not in ("linux", "windows") or re.fullmatch(r"[0-9a-f]{40}", source) is None:
        raise ValueError("Unregistered native platform/source")
    expected = dict(REQUIRED_ANCESTORS, cumulative=source)
    if platform == "linux":
        expected["cumulative_verify"] = source
    controls = identity.get("controls", {})
    if (identity.get("source_sha") != source or identity.get("platform") != platform
            or identity.get("status") != "verified" or set(controls) != set(expected)):
        raise ValueError("Missing exact-source native controls")
    for role, commit in expected.items():
        control = controls[role]
        mode = "verify" if role == "cumulative_verify" else "release"
        targets = ("engine_bench",) if role == "cumulative_verify" else ("engine_bench", "world_lifecycle")
        if (control.get("source_commit") != commit or control.get("mode") != mode
                or any(re.fullmatch(r"[0-9a-f]{64}", control.get("executables", {}).get(target, "")) is None for target in targets)):
            raise ValueError("Foreign source, build mode or executable identity: " + role)
    return controls


def verify(directory: Path, source: str, *, platform="windows") -> dict:
    identity = json.loads((directory / "identity.json").read_text())
    controls = validate_identity(identity, source, platform)
    result = {}
    for role in ("accepted_main", "native_donor", "admission_donor"):
        result[role] = check_timing(read_rows(directory / (role + ".jsonl")), {
            "baseline": controls[role]["executables"]["engine_bench"],
            "candidate": controls["cumulative"]["executables"]["engine_bench"]})
    result["lifecycle"] = check_lifecycle(read_rows(directory / "lifecycle.jsonl"),
        {variant: controls[role]["executables"]["world_lifecycle"]
         for variant, role in (("baseline", "accepted_main"), ("candidate", "cumulative"))},
        {variant: controls[role]["source_commit"]
         for variant, role in (("baseline", "accepted_main"), ("candidate", "cumulative"))},
        sides=(4096, 8192) if platform == "linux" else (4096, 8192, 16384))
    if platform == "windows":
        completions = list(directory.glob("CyberSand-native-results-*/complete.json"))
        if len(completions) != 1:
            raise ValueError("Missing unique extracted launcher completion")
        completion = json.loads(completions[0].read_text(encoding="utf-8-sig"))
        if (completion.get("source_sha") != source or completion.get("status") != "passed"
                or completion.get("smoke_only") is not True or completion.get("measurements") != 4):
            raise ValueError("Incomplete extracted launcher execution")
        check_smoke(read_rows(completions[0].parent / "measurements.jsonl"), source, controls)
    return {"source_sha": source, "platform": platform, "status": "passed", "observations": result,
            "scope": "hosted " + platform.title() + " native controls; physical owner acceptance remains outstanding"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), default="windows")
    args = parser.parse_args()
    value = verify(args.directory, args.source_sha, platform=args.platform)
    (args.directory / "complete.json").write_text(json.dumps(value, indent=2) + "\n")
    print(json.dumps(value, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
