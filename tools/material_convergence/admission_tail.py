#!/usr/bin/env python3
"""Source-frozen, counterbalanced ordinary-liquid admission investigation.

This bounded experiment retains the original fixtures, windows and thresholds.
It does not replace the complete registered ordinary or botanical populations.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import io
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import statistics
import subprocess
import sys
import tarfile
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "material_renaissance"))
import benchmark

LEGACY = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
FROZEN = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
ROLES = ("legacy", "frozen", "candidate")
CASES = ((512, 4), (1024, 4), (512, 1))
REPEATS = 12
APPARATUS = "native/bench/material_renaissance.cpp"
CORE = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery")
EQUAL_WORK = ("setup_tuple_digest", "final_tuple_digest", "visited_cells", "moved_cells",
              "scheduled_cores", "water_quantity", "mean_active_blocks", "maximum_active_blocks")


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def order(repeat: int) -> tuple[str, ...]:
    offset = repeat % len(ROLES)
    rotated = ROLES[offset:] + ROLES[:offset]
    return rotated if (repeat // len(ROLES)) % 2 == 0 else rotated[::-1]


def validate_request(value: object) -> str:
    if not isinstance(value, dict) or set(value) != {"schema", "candidate_sha", "purpose"}:
        raise ValueError("Request must contain exactly schema, candidate_sha and purpose")
    if value["schema"] != "cybersand.material-admission-tail.request.v1":
        raise ValueError("Unsupported request schema")
    candidate = value["candidate_sha"]
    if not isinstance(candidate, str) or not re.fullmatch(r"[0-9a-f]{40}", candidate):
        raise ValueError("Candidate must be one complete immutable Git commit")
    if not isinstance(value["purpose"], str) or not value["purpose"].strip():
        raise ValueError("Request must state its bounded experimental purpose")
    return candidate


def validate_observation(row: dict, side: int, workers: int) -> None:
    expected = {"scene": "active_liquids", "side": side, "workers": workers,
                "observed_workers": workers, "warmup_ticks": 32, "first_tick": 32,
                "last_tick": 160, "semantic_ticks": 128, "seed": 807,
                "living_cells": 0, "nano_cells": 0}
    if any(row.get(k) != v for k, v in expected.items()):
        raise ValueError("Wrong fixture, semantic window, population or observed workers")
    values = row.get("tick_ms")
    if (not isinstance(values, list) or len(values) != 128 or
            any(not isinstance(x, (int, float)) or isinstance(x, bool) or
                not math.isfinite(x) or x < 0 for x in values)):
        raise ValueError("Missing or invalid original interval population")
    total = sum(values)
    if (total <= 0 or not math.isclose(row["elapsed_ms"], total, rel_tol=1e-9, abs_tol=1e-9) or
            not math.isclose(row["ticks_per_second"], 128000 / total, rel_tol=1e-9)):
        raise ValueError("Aggregate timing does not agree with original intervals")
    for key, q in (("median_tick_ms", .5), ("p95_tick_ms", .95), ("p99_tick_ms", .99)):
        if not math.isclose(row[key], sorted(values)[math.ceil(q * len(values)) - 1], rel_tol=1e-9):
            raise ValueError("Percentile does not agree with original intervals: " + key)
    if not math.isclose(row["maximum_tick_ms"], max(values), rel_tol=1e-9):
        raise ValueError("Worst tick does not agree with original intervals")
    if any(not isinstance(row.get(k), str) or not re.fullmatch(r"[0-9a-f]{64}", row[k])
           for k in ("setup_tuple_digest", "final_tuple_digest")):
        raise ValueError("Missing complete physical-tuple identity")


def reduce_population(rows: list[dict]) -> dict:
    expected = {(role, side, workers, repeat) for role in ROLES
                for side, workers in CASES for repeat in range(REPEATS)}
    keys = [(r["role"], r["side"], r["workers"], r["repeat"]) for r in rows]
    if len(keys) != len(expected) or set(keys) != expected:
        raise ValueError("Incomplete or duplicate source/case/repeat population")
    groups = []
    for side, workers in CASES:
        case = [r for r in rows if r["side"] == side and r["workers"] == workers]
        for row in case:
            validate_observation(row, side, workers)
        if any(len({r[k] for r in case}) != 1 for k in EQUAL_WORK):
            raise ValueError("Physical state or counted work differs across sources/repeats")
        comparisons = {}
        for role, reference in (("candidate", "legacy"), ("candidate", "frozen"), ("frozen", "legacy")):
            pair = [dict(r, role="candidate" if r["role"] == role else "baseline")
                    for r in case if r["role"] in (role, reference)]
            comparisons[role + "_over_" + reference] = benchmark.reduce_group(
                "active_liquids", side, workers, pair)
        observations = {}
        for role in ROLES:
            repeat_rows = sorted((r for r in case if r["role"] == role), key=lambda r: r["repeat"])
            observations[role] = {
                "repeats": [{k: r[k] for k in ("repeat", "ticks_per_second", "median_tick_ms",
                    "p95_tick_ms", "p99_tick_ms", "maximum_tick_ms", "observed_workers",
                    "peak_process_rss_bytes")} for r in repeat_rows],
                "worst_tick_ms": max(r["maximum_tick_ms"] for r in repeat_rows),
                "median_process_peak_rss_bytes": statistics.median(r["peak_process_rss_bytes"] for r in repeat_rows),
            }
        groups.append({"side": side, "workers": workers, "comparisons": comparisons,
                       "observations": observations, "equal_work": {k: case[0][k] for k in EQUAL_WORK},
                       "epoch_wrap_ticks": [t for t in range(33, 161) if (t - 1) % 255 == 0]})
    met = all(g["comparisons"]["candidate_over_legacy"]["median_throughput_gate_pass"] and
              not g["comparisons"]["candidate_over_legacy"]["tail_review_required"] for g in groups)
    return {"schema": "cybersand.material-admission-tail.result.v1", "groups": groups,
            "original_numeric_criteria_met_in_subset": met, "all_original_samples_retained": True,
            "processes": len(rows), "measured_intervals": sum(len(r["tick_ms"]) for r in rows),
            "full_registered_population_completed": False, "physical_owner_acceptance": False,
            "admission_requirement_closed": False,
            "disposition": "BOUNDED_EXPERIMENT_ONLY" if met else "HOLD_IN_EXPERIMENTAL_SUBSET"}


def execute(command: list[str], directory: Path, name: str, *, cwd: Path,
            timeout: int, affinity: list[int] | None = None) -> tuple[dict, bytes]:
    if affinity:
        command = ["taskset", "-c", ",".join(map(str, affinity)), *command]
    receipt = {"command": command, "cwd": str(cwd), "timeout_seconds": timeout,
               "started_utc": datetime.now(timezone.utc).isoformat(), "returncode": None,
               "natural_exit": False, "status": "running"}
    write(directory / (name + "-process.json"), receipt)
    started = time.monotonic()
    with (directory / (name + ".stdout")).open("wb") as out, (directory / (name + ".stderr")).open("wb") as err:
        process = subprocess.Popen(command, cwd=cwd, stdout=out, stderr=err, start_new_session=True)
        try:
            code = process.wait(timeout=timeout)
            receipt.update(returncode=code, natural_exit=code >= 0,
                           status="natural_exit" if code >= 0 else "terminated_by_signal")
        except subprocess.TimeoutExpired:
            try:
                os.killpg(process.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                process.wait(timeout=10)
            # A compiler driver exit alone does not establish descendant exit.
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            receipt.update(returncode=process.returncode, status="timed_out")
        finally:
            receipt["wall_seconds"] = time.monotonic() - started
            for stream in ("stdout", "stderr"):
                payload = (directory / (name + "." + stream)).read_bytes()
                receipt[stream] = {"bytes": len(payload), "sha256": sha(payload)}
            write(directory / (name + "-process.json"), receipt)
    if receipt["status"] != "natural_exit" or receipt["returncode"] != 0:
        raise RuntimeError(name + " did not complete successfully; original receipts retained")
    return receipt, (directory / (name + ".stdout")).read_bytes()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++-13")
    args = parser.parse_args()
    candidate = validate_request(json.loads(args.request.read_text()))
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("Requested compiler is unavailable")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    candidate = git("rev-parse", "--verify", candidate + "^{commit}")
    subprocess.run(["git", "merge-base", "--is-ancestor", candidate, "HEAD"], cwd=ROOT, check=True)
    subprocess.run(["git", "diff", "--exit-code", candidate, "--", "native/include", "native/src"], cwd=ROOT, check=True)
    affinity = sorted(os.sched_getaffinity(0))
    if len(affinity) < 4:
        raise RuntimeError("Original four-worker population is unsupported on this host")
    sources = {"legacy": LEGACY, "frozen": FROZEN, "candidate": candidate}
    apparatus = subprocess.check_output(["git", "show", FROZEN + ":" + APPARATUS], cwd=ROOT)
    if (ROOT / APPARATUS).read_bytes() != apparatus:
        raise RuntimeError("The registered native apparatus changed")
    execution_inputs = {}
    for path in (Path(__file__).resolve(), ROOT / "tools/material_renaissance/benchmark.py"):
        relative = path.relative_to(ROOT).as_posix()
        payload = path.read_bytes()
        committed = subprocess.check_output(["git", "show", "HEAD:" + relative], cwd=ROOT)
        if payload != committed:
            raise RuntimeError("The execution driver or registered reducer changed: " + relative)
        execution_inputs[relative] = sha(payload)
    metadata = {
        "schema": "cybersand.material-admission-tail.execution.v1", "execution_sha": git("rev-parse", "HEAD"),
        "execution_tree": git("rev-parse", "HEAD^{tree}"), "sources": sources, "platform": platform.platform(),
        "cpu_model": benchmark.cpu_model(), "logical_cpus": os.cpu_count(), "host_affinity": affinity,
        "timing_affinity": {"1": affinity[:1], "4": affinity[:4]}, "compiler": subprocess.check_output([compiler, "--version"], text=True),
        "apparatus_sha256": sha(apparatus), "request": json.loads(args.request.read_text()),
        "request_sha256": sha(args.request.read_bytes()), "driver_sha256": sha(Path(__file__).read_bytes()),
        "execution_inputs": execution_inputs,
        "workflow_context": {k: os.environ.get(k) for k in ("GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_JOB", "GITHUB_SHA", "RUNNER_OS", "RUNNER_ARCH", "ImageOS", "ImageVersion")},
        "cases": CASES, "orders": [order(i) for i in range(REPEATS)], "source_inputs": {}, "binaries": {},
        "scope": "Single-host supplementary experiment. Original AMD adverse receipt remains; another CPU is not an AMD substitute. No publication or full-matrix admission is authorized.",
    }
    write(output / "execution.json", metadata)
    for role, source in sources.items():
        stage = output / "sources" / role
        stage.mkdir(parents=True)
        archive = subprocess.check_output(["git", "archive", source, "native/include", "native/src"], cwd=ROOT)
        with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
            bundle.extractall(stage, filter="data")
        (stage / "apparatus.cpp").write_bytes(apparatus)
        inputs = {p.relative_to(stage).as_posix(): sha(p.read_bytes()) for p in sorted(stage.rglob("*")) if p.is_file()}
        metadata["source_inputs"][role] = {"commit": source, "tree": git("rev-parse", source + "^{tree}"), "inputs": inputs,
                                            "inputs_sha256": sha(json.dumps(inputs, sort_keys=True).encode())}
        binary = output / (role + "-ordinary")
        command = [compiler, "-std=c++20", "-O2", "-pthread", "-I", str(stage / "native/include"),
                   *(str(stage / "native/src" / (name + ".cpp")) for name in CORE), str(stage / "apparatus.cpp"), "-o", str(binary)]
        execute(command, output, role + "-build", cwd=ROOT, timeout=3600)
        if inputs != {p.relative_to(stage).as_posix(): sha(p.read_bytes()) for p in sorted(stage.rglob("*")) if p.is_file()}:
            raise RuntimeError("Frozen source inputs changed during compilation")
        metadata["binaries"][role] = {"path": binary.name, "sha256": sha(binary.read_bytes())}
        write(output / "execution.json", metadata)
    rows = []
    for side, workers in CASES:
        for repeat in range(REPEATS):
            for role in order(repeat):
                binary = output / metadata["binaries"][role]["path"]
                if sha(binary.read_bytes()) != metadata["binaries"][role]["sha256"]:
                    raise RuntimeError("Native binary identity changed")
                command = [str(binary), "--scene", "active_liquids", "--size", str(side), "--workers", str(workers),
                           "--ticks", "128", "--warmup", "32", "--seed", "807"]
                name = f"{side}-w{workers}-r{repeat:02d}-{role}"
                receipt, raw = execute(command, output, name, cwd=ROOT, timeout=600, affinity=affinity[:workers])
                row = json.loads(raw)
                validate_observation(row, side, workers)
                row.update(role=role, repeat=repeat, command=receipt["command"], process_receipt=name + "-process.json")
                rows.append(row)
                with (output / "runs.jsonl").open("a", encoding="utf-8") as stream:
                    stream.write(json.dumps(row) + "\n")
                print(name, f"{row['ticks_per_second']:.6f} ticks/s, p99 {row['p99_tick_ms']:.6f} ms", flush=True)
    result = reduce_population(rows)
    result["execution_sha256"] = sha((output / "execution.json").read_bytes())
    write(output / "result.json", result)
    inventory = {p.relative_to(output).as_posix(): {"bytes": p.stat().st_size, "sha256": sha(p.read_bytes())}
                 for p in sorted(output.rglob("*")) if p.is_file()}
    write(output / "inventory.json", inventory)
    print(json.dumps({"result": str(output / "result.json"), "disposition": result["disposition"]}), flush=True)
    return 0 if result["original_numeric_criteria_met_in_subset"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
