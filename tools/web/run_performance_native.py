#!/usr/bin/env python3
"""Run a bounded, source-bound native/standalone-WASM corpus, retaining failures.

The child executable has one process lifetime per row. This isolates startup and
retirement, prevents an earlier world's allocated capacity contaminating a later
one, and makes timeouts terminal. Node/WASM is never labelled browser execution.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
CORPUS = Path(__file__).with_name("performance_lab_corpus.json")


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def host() -> dict:
    memory = {}
    path = Path("/proc/meminfo")
    if path.exists():
        for line in path.read_text().splitlines():
            name, value = line.split(":", 1)
            if name in {"MemTotal", "MemAvailable", "SwapTotal", "SwapFree"}:
                memory[name + "_bytes"] = int(value.split()[0]) * 1024
    return {"platform": platform.platform(), "machine": platform.machine(),
            "logical_cpus": os.cpu_count(),
            "affinity": sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None,
            "load_average": list(os.getloadavg()) if hasattr(os, "getloadavg") else None,
            "memory": memory}


def source_identity() -> dict:
    paths = sorted(set(ROOT.glob("native/include/**/*")) | set(ROOT.glob("native/src/**/*"))
                   | {ROOT / "tools/bench/web_performance_native.cpp", Path(__file__).resolve(), CORPUS})
    inputs = {str(p.relative_to(ROOT)): digest(p) for p in paths if p.is_file()}
    return {"commit": git("rev-parse", "HEAD"), "tree": git("rev-parse", "HEAD^{tree}"),
            "working_tree_status": git("status", "--porcelain"), "inputs": inputs,
            "inputs_sha256": hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()}


def parse_json(text: str | bytes):
    """Reject nonstandard NaN/Infinity tokens before receipts enter analysis."""
    def reject_constant(value: str):
        raise ValueError("non-finite JSON constant: " + value)
    return json.loads(text, parse_constant=reject_constant)


def run_child_to_files(command: list[str], stdout_path: Path, stderr_path: Path,
                       timeout: float) -> subprocess.CompletedProcess:
    """Retain original bytes; regular files make Node's final writes synchronous.

    POSIX pipe stdout is asynchronous in Node. Emscripten pthread shutdown can
    exit before a long JSON line drains, even with an exit status of zero.
    Output is emitted after the corpus timing window. This changes transport,
    and preserves partial files on timeout, without changing the measured work.
    """
    with stdout_path.open("xb") as stdout, stderr_path.open("xb") as stderr:
        return subprocess.run(command, stdout=stdout, stderr=stderr, timeout=timeout)


WORLD_PHASES = frozenset(("total", "begin_metadata", "boundary_events", "pressure",
                         "wave", "active_chunks", "gather_cores", "prepare_jobs",
                         "material_dispatch", "merge_jobs", "finish_activity", "post_tick"))
WAVE_PHASES = frozenset(("prepare", "columns", "flux", "apply", "merge", "launch"))
POOL_FIELDS = frozenset(("dispatches", "tasks", "dispatch_ns", "owner_wait_ns",
                        "task_wall_ns", "first_task_delay_ns", "completion_tail_ns",
                        "reduction_ns", "maximum_task_ns_cumulative",
                        "maximum_open_task_spans_cumulative"))
RUNTIME_PROFILES = {"native": "native", "compat": "wasm-compat", "threaded": "wasm-pthreads"}
INSTRUMENTATION = {False: "existing-counters-only", True: "compile-time-phase-and-pool"}


def unsigned(value) -> bool:
    return type(value) is int and 0 <= value <= (1 << 64) - 1


def finite_number(value) -> bool:
    if type(value) not in (int, float):
        return False
    try:
        return math.isfinite(value)
    except OverflowError:
        return False


def finite_numbers(value) -> bool:
    if isinstance(value, float):
        return math.isfinite(value)
    if isinstance(value, dict):
        return all(finite_numbers(v) for v in value.values())
    if isinstance(value, list):
        return all(finite_numbers(v) for v in value)
    return True


def validate_row(row: dict, fixture: dict, workers: int, warmup: int, ticks: int,
                 build_receipt: dict | None = None, *,
                 profile: str | None = None, instrumented: bool | None = None) -> list[str]:
    """Validate observations, never silently repair a missing/wrong receipt."""
    if not isinstance(row, dict):
        return ["native receipt must be an object"]
    if (type(workers) is not int or not 1 <= workers <= 8
            or type(warmup) is not int or warmup < 0
            or type(ticks) is not int or ticks < 1):
        return ["requested worker/tick metadata is invalid"]
    errors = []
    if build_receipt is not None:
        if (not isinstance(build_receipt, dict)
                or build_receipt.get("profile") not in RUNTIME_PROFILES
                or type(build_receipt.get("instrumented")) is not bool):
            return ["build receipt lacks an explicit profile and instrumentation mode"]
        profile, instrumented = build_receipt["profile"], build_receipt["instrumented"]
    if not finite_numbers(row):
        errors.append("native receipt contains non-finite numbers")
    if row.get("schema") != "cybersand-web-performance-native-v1" or row.get("ok") is not True:
        errors.append("native row did not attest its schema and success")
    if row.get("fixture") != fixture["id"]:
        errors.append("fixture differs from the requested recipe")
    expected = {"workers": workers, "side": fixture["side"], "warmup_ticks": warmup,
                "measured_ticks": ticks, "cold_ticks": 1, "completed_ticks": 1 + warmup + ticks,
                "sample_stride": 1, "recipe_version": 1, "total_cells": fixture["side"] ** 2}
    for key, value in expected.items():
        if not unsigned(row.get(key)) or row[key] != value:
            errors.append("requested metadata differs: " + key)
    hash_version = 2 if fixture["id"] == "current-mixed1024" else 6
    if type(row.get("physical_state_hash_version")) is not int or row["physical_state_hash_version"] != hash_version:
        errors.append("physical hash version differs from the registered solver")
    for key in ("physical_state_hash", "state_hash", "content_hash"):
        value = row.get(key)
        if not isinstance(value, str) or len(value) != 16 or any(c not in "0123456789abcdef" for c in value):
            errors.append("missing or invalid " + key)
    runtime = row.get("runtime")
    if runtime not in RUNTIME_PROFILES.values() or (profile is not None and runtime != RUNTIME_PROFILES.get(profile)):
        errors.append("native runtime differs from the attested build profile")
    observed_instrumentation = row.get("instrumentation")
    if (observed_instrumentation not in INSTRUMENTATION.values()
            or (instrumented is not None and observed_instrumentation != INSTRUMENTATION[instrumented])):
        errors.append("native instrumentation differs from the attested build")
    has_instrumentation = observed_instrumentation == INSTRUMENTATION[True]
    for key in ("setup_ns", "measured_wall_ns", "terminal_hash_ns"):
        if not unsigned(row.get(key)):
            errors.append("missing or invalid clock: " + key)
    wall = row.get("measured_wall_ns")
    rate = row.get("semantic_native_ticks_per_second")
    progression = row.get("nominal_game_seconds_per_wall_second")
    if (not finite_number(rate) or rate <= 0 or not unsigned(wall) or wall == 0
            or not math.isclose(rate, ticks * 1e9 / wall, rel_tol=1e-9, abs_tol=1e-9)):
        errors.append("semantic rate does not match the measured work and wall clock")
    if (not finite_number(progression) or progression <= 0 or not finite_number(rate)
            or not math.isclose(progression, rate / 60, rel_tol=1e-9, abs_tol=1e-9)):
        errors.append("nominal progression differs from the declared fixed quantum")
    distribution = row.get("native_ns")
    if not isinstance(distribution, dict):
        errors.append("native distribution is missing or invalid")
    else:
        if type(distribution.get("count")) is not int or distribution["count"] != ticks:
            errors.append("native distribution does not cover all measured ticks")
        for key in ("mean", "p50", "p95", "p99", "max"):
            if not finite_number(distribution.get(key)) or distribution[key] < 0:
                errors.append("missing or invalid native distribution clock: " + key)
    samples = row.get("samples")
    if not isinstance(samples, list) or not all(isinstance(s, dict) for s in samples):
        return errors + ["samples must be an array of objects"]
    if len(samples) != 1 + warmup + ticks:
        errors.append("sample count differs from cold/warmup/measured contract")
    sample_counters = ("native_ns", "command_admission_ns", "observation_ns",
                       "visited_cells", "moved_cells", "active_chunks_before",
                       "active_chunks_after", "active_blocks_after", "scheduled_cores",
                       "chunk_allocations", "temperature_allocations", "task_claimants",
                       "wave_solved_chunks", "wave_tasks_per_pass")
    prior_max_task = prior_peak = 0
    for index, sample in enumerate(samples):
        if type(sample.get("tick")) is not int or sample["tick"] != index + 1:
            errors.append("completed tick sequence is not contiguous")
        expected_phase = "cold" if index == 0 else "warmup" if index <= warmup else "measured"
        if sample.get("phase") != expected_phase:
            errors.append("sample phase differs from its tick window")
        for key in sample_counters:
            if not unsigned(sample.get(key)):
                errors.append("missing or invalid sample counter: " + key)
        jobs = sample.get("phase_jobs")
        if not isinstance(jobs, list) or len(jobs) != 4 or not all(unsigned(v) for v in jobs):
            errors.append("four scheduler phase job counts are required")
        claimant = sample.get("task_claimants")
        if unsigned(claimant) and claimant > workers:
            errors.append("task claimants exceed the requested worker count")
        wave = sample.get("wave_phase_ns")
        if not isinstance(wave, dict) or set(wave) != WAVE_PHASES or not all(unsigned(v) for v in wave.values()):
            errors.append("complete finite Wave phase clocks are required")
        phase, pool = sample.get("world_phase_ns"), sample.get("pool")
        if not has_instrumentation:
            if phase is not None or pool is not None:
                errors.append("default-off receipt unexpectedly contains laboratory clocks")
            continue
        if not isinstance(phase, dict) or set(phase) != WORLD_PHASES or not all(unsigned(v) for v in phase.values()):
            errors.append("instrumented receipt requires the exact complete World phase clocks")
        else:
            total = phase["total"]
            if not unsigned(sample.get("native_ns")) or total > sample["native_ns"] + 1000:
                errors.append("inner World clock exceeds enclosing native clock")
            if sum(v for k, v in phase.items() if k != "total") > total + 1000:
                errors.append("disjoint World phases exceed their enclosing clock")
        if not isinstance(pool, dict) or set(pool) != POOL_FIELDS or not all(unsigned(v) for v in pool.values()):
            errors.append("instrumented receipt requires complete finite pool counters")
        else:
            dispatch = pool["dispatch_ns"]
            if any(pool[key] > dispatch + 1000 for key in
                   ("owner_wait_ns", "first_task_delay_ns", "completion_tail_ns")):
                errors.append("pool owner phases exceed enclosing dispatch time")
            if pool["task_wall_ns"] > workers * dispatch + 1000 * workers:
                errors.append("pool elapsed task spans exceed worker-envelope bounds")
            peak = pool["maximum_open_task_spans_cumulative"]
            max_task = pool["maximum_task_ns_cumulative"]
            if peak > workers or peak < prior_peak or max_task < prior_max_task:
                errors.append("cumulative task span maxima are invalid")
            prior_peak, prior_max_task = peak, max_task
    measured_native = [s.get("native_ns") for s in samples if s.get("phase") == "measured"]
    if len(measured_native) == ticks and measured_native and all(unsigned(v) for v in measured_native):
        ordered = sorted(measured_native)
        observed = {"p50": ordered[(ticks * 50 + 99) // 100 - 1],
                    "p95": ordered[(ticks * 95 + 99) // 100 - 1],
                    "p99": ordered[(ticks * 99 + 99) // 100 - 1],
                    "max": ordered[-1], "mean": sum(ordered) / ticks}
        if isinstance(distribution, dict):
            for key, value in observed.items():
                if (not finite_number(distribution.get(key))
                        or not math.isclose(distribution[key], value, rel_tol=1e-9, abs_tol=1e-9)):
                    errors.append("native distribution differs from raw measured samples: " + key)
        if unsigned(wall) and wall + 1000 * ticks < sum(measured_native):
            errors.append("measured wall clock is shorter than its native tick work")
    return list(dict.fromkeys(errors))


def parity_key(row: dict) -> tuple:
    return tuple(row.get(key) for key in
                 ("physical_state_hash_version", "physical_state_hash", "state_hash", "content_hash"))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", type=Path, required=True)
    parser.add_argument("--build-receipt", type=Path,
                        help="Compiler/source receipt; defaults to EXECUTABLE.build.json")
    parser.add_argument("--runtime", choices=("native", "node-wasm"), default="native")
    parser.add_argument("--node", default="node")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--fixtures", default="", help="Comma-separated IDs; default is the full registered corpus")
    parser.add_argument("--workers", default="1,2,4,6")
    parser.add_argument("--repeats", type=int, default=3)
    parser.add_argument("--warmup", type=int)
    parser.add_argument("--ticks", type=int)
    parser.add_argument("--row-timeout", type=int, default=240)
    parser.add_argument("--label", default="baseline")
    args = parser.parse_args()
    if not 1 <= args.repeats <= 10 or not 1 <= args.row_timeout <= 1200:
        parser.error("repeats must be 1..10 and row-timeout 1..1200 seconds")
    if args.warmup is not None and not 0 <= args.warmup <= 2000:
        parser.error("warmup must be 0..2000")
    if args.ticks is not None and not 1 <= args.ticks <= 2000:
        parser.error("ticks must be 1..2000")
    workers = [int(x) for x in args.workers.split(",")]
    if not workers or len(set(workers)) != len(workers) or any(w < 1 or w > 8 for w in workers):
        parser.error("unique workers must be 1..8")
    corpus = parse_json(CORPUS.read_bytes())
    selected = args.fixtures.split(",") if args.fixtures else [f["id"] for f in corpus["fixtures"]]
    known = {f["id"]: f for f in corpus["fixtures"]}
    if len(set(selected)) != len(selected) or any(f not in known for f in selected):
        parser.error("unknown or duplicate fixture")
    if args.output.exists():
        parser.error("use a new output directory to preserve original runs")
    executable = args.executable.resolve()
    if not executable.is_file():
        parser.error("executable does not exist")
    build_path = args.build_receipt or Path(str(executable) + ".build.json")
    if not build_path.is_file():
        parser.error("a source-bound build receipt is required; use build_performance_native.py")
    build_receipt = parse_json(build_path.read_bytes())
    source = source_identity()
    if (build_receipt.get("schema") != "cybersand-web-performance-build-v1"
            or build_receipt.get("status") != "complete"
            or build_receipt.get("source_unchanged") is not True
            or build_receipt.get("source", {}).get("inputs_sha256") != source["inputs_sha256"]):
        parser.error("build receipt does not attest the current complete source inputs")
    if build_receipt.get("profile") not in RUNTIME_PROFILES or type(build_receipt.get("instrumented")) is not bool:
        parser.error("build receipt lacks an explicit profile and instrumentation mode")
    args.output.mkdir(parents=True)
    binaries = {executable.name: digest(executable)}
    if args.runtime == "node-wasm":
        for path in sorted(executable.parent.glob(executable.stem + ".*")):
            if path.suffix in {".wasm", ".js", ".mjs"}:
                binaries[path.name] = digest(path)
    if build_receipt.get("binaries") != binaries:
        parser.error("executable/companion bytes differ from their build receipt")
    if (args.runtime == "native") != (build_receipt.get("profile") == "native"):
        parser.error("requested runtime differs from build profile")
    if build_receipt.get("profile") == "compat" and workers != [1]:
        parser.error("compatibility WASM accepts only one worker")
    report = {"schema": "cybersand-web-performance-campaign-v1", "status": "running",
              "label": args.label, "runtime": args.runtime,
              "scope": "Private native corpus; Node WASM is not a browser or Godot application measurement.",
              "source": source, "corpus_sha256": digest(CORPUS),
              "build_receipt": build_receipt, "build_receipt_sha256": digest(build_path),
              "binaries": binaries, "rows": [], "parity_failures": [], "host_start": host()}
    report_path = args.output / "campaign.json"
    save = lambda: report_path.write_text(json.dumps(report, indent=2) + "\n")
    save()
    expected = {}
    failed = False
    # Alternate worker order by repetition, avoiding a consistent cold-to-hot bias.
    for repeat in range(args.repeats):
        for name in selected:
            fixture = known[name]
            warmup = args.warmup if args.warmup is not None else fixture["warmup"]
            ticks = args.ticks if args.ticks is not None else fixture["ticks"]
            for worker in workers if repeat % 2 == 0 else list(reversed(workers)):
                stem = f"r{repeat + 1}-{name}-w{worker}"
                command = ([args.node, str(executable)] if args.runtime == "node-wasm" else [str(executable)])
                command += [name, str(worker), str(warmup), str(ticks), "1"]
                receipt = {"id": stem, "fixture": name, "requested_workers": worker,
                           "warmup": warmup, "ticks": ticks, "repeat": repeat + 1,
                           "command": command, "host_before": host()}
                start = time.monotonic()
                try:
                    stdout_path = args.output / (stem + ".stdout.txt")
                    stderr_path = args.output / (stem + ".stderr.txt")
                    child = run_child_to_files(command, stdout_path, stderr_path, args.row_timeout)
                    receipt["exit_code"] = child.returncode
                    row = parse_json(stdout_path.read_bytes())
                    receipt["errors"] = validate_row(row, fixture, worker, warmup, ticks,
                                                     profile=build_receipt["profile"],
                                                     instrumented=build_receipt["instrumented"])
                    if child.returncode:
                        receipt["errors"].append("child exited unsuccessfully")
                    receipt["native"] = row
                    if not receipt["errors"]:
                        key = (name, warmup, ticks)
                        hashes = parity_key(row)
                        if key in expected and expected[key] != hashes:
                            report["parity_failures"].append(stem)
                            receipt["errors"].append("equal-work terminal hashes differ")
                        expected.setdefault(key, hashes)
                except (subprocess.TimeoutExpired, ValueError, OSError, TypeError) as error:
                    receipt["errors"] = [type(error).__name__ + ": " + str(error)]
                    # Original output files already contain every delivered byte,
                    # including on timeout. Never replace them with empty buffers.
                receipt["process_wall_ms"] = (time.monotonic() - start) * 1000
                receipt["host_after"] = host()
                receipt["ok"] = not receipt["errors"]
                failed |= not receipt["ok"]
                report["rows"].append(receipt)
                save()
                print(stem + (" PASS" if receipt["ok"] else " FAIL " + "; ".join(receipt["errors"])), flush=True)
    report["source_unchanged"] = source_identity()["inputs_sha256"] == report["source"]["inputs_sha256"]
    report["host_end"] = host()
    report["status"] = "failed" if failed or not report["source_unchanged"] else "complete"
    save()
    return int(report["status"] != "complete")


if __name__ == "__main__":
    raise SystemExit(main())
