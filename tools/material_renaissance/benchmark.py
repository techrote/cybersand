#!/usr/bin/env python3
"""Paired native MATERIAL-RENAISSANCE-001 performance and state comparison."""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import statistics
import subprocess
import sys
import time

BASELINE_SOURCE = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
UNCHANGED = ("sparse_rest", "active_liquids")
NEW = ("heavy_growth", "mature_ecology")
MINIMUM_RETENTION = 0.95
TAIL_REVIEW_RATIO = 1.10


def digest(path: Path) -> str:
    result = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def cpu_model() -> str:
    path = Path("/proc/cpuinfo")
    if path.exists():
        for line in path.read_text().splitlines():
            if line.startswith("model name"):
                return line.partition(":")[2].strip()
    return platform.processor() or "unreported"


def write_json(path: Path, report: dict) -> None:
    temporary = path.with_suffix(path.suffix + ".partial")
    temporary.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    temporary.replace(path)


def execute(binary: Path, args: argparse.Namespace, scene: str, side: int, workers: int) -> dict:
    warmup = args.mature_warmup if scene == "mature_ecology" else args.warmup
    ticks = args.sparse_ticks if scene == "sparse_rest" else args.ticks
    command = [str(binary), "--scene", scene, "--size", str(side),
               "--workers", str(workers), "--ticks", str(ticks),
               "--warmup", str(warmup), "--seed", str(args.seed)]
    begin = time.monotonic()
    process = subprocess.run(command, text=True, capture_output=True, timeout=args.timeout)
    if process.returncode:
        raise RuntimeError(json.dumps({"command": command, "returncode": process.returncode,
                                       "stdout": process.stdout, "stderr": process.stderr}))
    result = json.loads(process.stdout.strip())
    expected = {"scene": scene, "side": side, "workers": workers, "warmup_ticks": warmup, "seed": args.seed}
    if any(result.get(key) != value for key, value in expected.items()):
        raise RuntimeError("native probe returned a different fixture or execution configuration")
    if result.get("semantic_ticks") != ticks or result.get("last_tick") - result.get("first_tick") != ticks:
        raise RuntimeError("native probe did not complete every requested semantic tick")
    if len(result.get("tick_ms", [])) != ticks or any(not math.isfinite(value) or value < 0 for value in result["tick_ms"]):
        raise RuntimeError("missing or invalid original tick intervals")
    total = sum(result["tick_ms"])
    if total <= 0 or not math.isclose(result["elapsed_ms"], total, rel_tol=1e-9, abs_tol=1e-9):
        raise RuntimeError("native aggregate timing disagrees with original intervals")
    if not math.isclose(result["ticks_per_second"], 1000.0 * ticks / total, rel_tol=1e-9):
        raise RuntimeError("native throughput is not derived from completed semantic work")
    result["command"] = command
    result["wall_seconds_including_setup"] = time.monotonic() - begin
    result["stderr"] = process.stderr
    return result


def reduce_group(scene: str, side: int, workers: int, runs: list[dict]) -> dict:
    row = {"scene": scene, "side": side, "workers": workers,
           "unchanged_default_workload": scene in UNCHANGED}
    for role in ("baseline", "candidate"):
        values = [run for run in runs if run["role"] == role]
        if not values:
            continue
        row[role] = {key: statistics.median(run[key] for run in values)
                     for key in ("ticks_per_second", "median_tick_ms", "p95_tick_ms", "p99_tick_ms",
                                 "peak_process_rss_bytes", "mean_active_blocks", "maximum_active_blocks",
                                 "resident_chunks", "zero_work_ticks", "living_cells", "nano_cells")}
        row[role]["observed_workers_maximum"] = max(run["observed_workers"] for run in values)
        row[role]["repeats"] = len(values)
        row[role]["deterministic_repeat_digests"] = len({run["final_tuple_digest"] for run in values}) == 1
        row[role]["setup_tuple_digest"] = values[0]["setup_tuple_digest"]
        row[role]["final_tuple_digest"] = values[0]["final_tuple_digest"]
    if scene in UNCHANGED:
        baseline, candidate = row["baseline"], row["candidate"]
        retention = candidate["ticks_per_second"] / baseline["ticks_per_second"]
        row["throughput_retention"] = retention
        row["median_throughput_gate_pass"] = retention >= MINIMUM_RETENTION
        row["tuple_identity_pass"] = (
            baseline["deterministic_repeat_digests"] and candidate["deterministic_repeat_digests"] and
            baseline["setup_tuple_digest"] == candidate["setup_tuple_digest"] and
            baseline["final_tuple_digest"] == candidate["final_tuple_digest"])
        row["p95_tail_ratio"] = candidate["p95_tick_ms"] / max(baseline["p95_tick_ms"], 1.0e-12)
        row["p99_tail_ratio"] = candidate["p99_tick_ms"] / max(baseline["p99_tick_ms"], 1.0e-12)
        row["tail_review_required"] = max(row["p95_tail_ratio"], row["p99_tail_ratio"]) > TAIL_REVIEW_RATIO
    return row


def parse() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--baseline-source", default=BASELINE_SOURCE)
    parser.add_argument("--candidate-source", default="unrecorded")
    parser.add_argument("--compiler-description", default="unrecorded; caller must retain build command")
    parser.add_argument("--sizes", type=int, nargs="+", default=[512, 1024, 2048])
    parser.add_argument("--workers", type=int, nargs="+", default=[1, 4])
    parser.add_argument("--repeats", type=int, default=3)
    parser.add_argument("--ticks", type=int, default=128)
    parser.add_argument("--sparse-ticks", type=int, default=4096)
    parser.add_argument("--warmup", type=int, default=32)
    parser.add_argument("--mature-warmup", type=int, default=1024)
    parser.add_argument("--seed", type=int, default=807)
    parser.add_argument("--timeout", type=float, default=600.0)
    parser.add_argument("--enforce", action="store_true", help="nonzero exit for missing coverage or throughput/identity failure")
    args = parser.parse_args()
    if any(size not in (512, 1024, 2048) for size in args.sizes) or any(worker not in (1, 4) for worker in args.workers):
        parser.error("sizes/workers outside registered matrix")
    if len(set(args.sizes)) != len(args.sizes) or len(set(args.workers)) != len(args.workers):
        parser.error("duplicate matrix inputs are not independent coverage")
    if args.repeats < 1 or args.ticks < 1 or args.sparse_ticks < 1 or args.warmup < 0 or args.mature_warmup < 0:
        parser.error("invalid repeat/tick budget")
    args.baseline = args.baseline.resolve(strict=True)
    args.candidate = args.candidate.resolve(strict=True)
    args.output = args.output.resolve()
    if args.output.exists() or args.output.with_suffix(".runs.jsonl").exists():
        parser.error("choose a fresh output; prior failures/measurements are never overwritten")
    return args


def main() -> int:
    args = parse()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    runs_path = args.output.with_suffix(".runs.jsonl")
    report = {
        "schema": "cybersand.material-renaissance.performance.v1",
        "started_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "baseline_source": args.baseline_source, "candidate_source": args.candidate_source,
        "compiler_description": args.compiler_description,
        "executables": {role: {"path": str(path), "sha256": digest(path)}
                        for role, path in (("baseline", args.baseline), ("candidate", args.candidate))},
        "hardware": {"platform": platform.platform(), "machine": platform.machine(),
                     "cpu_model": cpu_model(), "logical_cpus": os.cpu_count()},
        "backend": "native C++ World / PhasedInPlace / Current Water / default material profile",
        "limits": "Hosted CPU timing only; no renderer, GPU, frame interval or physical-owner claim.",
        "registration": {"minimum_median_throughput_retention": MINIMUM_RETENTION,
                         "tail_review_ratio": TAIL_REVIEW_RATIO, "raw_intervals": str(runs_path),
                         "required_sizes": [512, 1024, 2048], "required_workers": [1, 4],
                         "minimum_repeats": 3, "minimum_measured_ticks": 128,
                         "minimum_sparse_ticks": 4096,
                         "required_unchanged_warmup": 32, "required_mature_warmup": 1024,
                         "paired_order": "baseline/candidate on even repeats, candidate/baseline on odd repeats",
                         "tuple_schema": "row-major ID:u8,a:u16LE,b:u8,temperature:i16LE; SHA256; no policy/catalogue identity"},
        "configuration": {key: getattr(args, key) for key in ("sizes", "workers", "repeats", "ticks", "sparse_ticks", "warmup", "mature_warmup", "seed")},
        "groups": [], "completed": False,
    }
    write_json(args.output, report)
    try:
        with runs_path.open("x") as raw:
            for scene in UNCHANGED + NEW:
                for side in args.sizes:
                    for workers in args.workers:
                        runs = []
                        for repeat in range(args.repeats):
                            roles = (("baseline", "candidate") if repeat % 2 == 0 else ("candidate", "baseline")) if scene in UNCHANGED else ("candidate",)
                            for role in roles:
                                binary = args.baseline if role == "baseline" else args.candidate
                                result = execute(binary, args, scene, side, workers)
                                result.update(role=role, repeat=repeat)
                                runs.append(result)
                                raw.write(json.dumps(result, sort_keys=True) + "\n")
                                raw.flush()
                                print(f"{scene} {side} workers={workers} {role} repeat={repeat} "
                                      f"{result['ticks_per_second']:.3f} semantic ticks/s", flush=True)
                        report["groups"].append(reduce_group(scene, side, workers, runs))
                        write_json(args.output, report)
        coverage = (sorted(set(args.sizes)) == [512, 1024, 2048] and sorted(set(args.workers)) == [1, 4]
                    and args.repeats >= 3 and args.ticks >= 128 and args.sparse_ticks >= 4096 and args.warmup == 32
                    and args.mature_warmup >= 1024 and re.fullmatch(r"[0-9a-f]{40}", args.candidate_source) is not None
                    and args.baseline_source == BASELINE_SOURCE and not args.compiler_description.startswith("unrecorded"))
        unchanged = [row for row in report["groups"] if row["unchanged_default_workload"]]
        repeat_ok = all(row[role]["deterministic_repeat_digests"] for row in report["groups"]
                        for role in ("baseline", "candidate") if role in row)
        parity = []
        for scene in UNCHANGED + NEW:
            for side in args.sizes:
                rows = [row for row in report["groups"] if row["scene"] == scene and row["side"] == side]
                if len({row["workers"] for row in rows}) == 2:
                    parity.append({"scene": scene, "side": side, "pass": len({row["candidate"]["final_tuple_digest"] for row in rows}) == 1})
        hard_pass = (coverage and repeat_ok and all(item["pass"] for item in parity)
                     and all(row["median_throughput_gate_pass"] and row["tuple_identity_pass"] for row in unchanged))
        tail_review = any(row["tail_review_required"] for row in unchanged)
        report.update(completed=True, completed_utc=dt.datetime.now(dt.timezone.utc).isoformat(),
                      registered_coverage_complete=coverage, candidate_worker_parity=parity,
                      mandatory_numeric_and_identity_gates_pass=hard_pass, tail_review_required=tail_review,
                      disposition=("HOLD_FOR_TAIL_REVIEW" if tail_review else "NUMERIC_GATES_PASS") if hard_pass else "GATE_FAILURE_OR_INCOMPLETE_COVERAGE")
        write_json(args.output, report)
        print(json.dumps({"output": str(args.output), "disposition": report["disposition"]}), flush=True)
        return 1 if args.enforce and not hard_pass else 0
    except Exception as error:
        report["error"] = str(error)
        report["disposition"] = "INCOMPLETE_EXECUTION"
        write_json(args.output, report)
        print(str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
