#!/usr/bin/env python3
"""Bounded three-source ordinary timing, with unchanged fixtures and all samples.

This is a development comparison, not a replacement for the complete admission
matrix. The original adverse AMD host and full botanical preservation are
separate requirements. Registration is written before compilation or execution.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import io
import json
import math
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import sys
import tarfile
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import compare
import timing

APPARATUS = Path("native/bench/material_renaissance.cpp")
ROLES = ("baseline", "frozen", "candidate")
CASES = ((512, 4), (1024, 4), (512, 1))
METRICS = ("ticks_per_second", "median_tick_ms", "p95_tick_ms", "p99_tick_ms")
SEMANTICS = ("setup_tuple_digest", "final_tuple_digest", "visited_cells", "moved_cells",
             "scheduled_cores", "water_quantity", "mean_active_blocks", "maximum_active_blocks")


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


def validate(row: dict, side: int, workers: int) -> None:
    expected = dict(scene="active_liquids", side=side, workers=workers, seed=807,
                    warmup_ticks=32, semantic_ticks=128, first_tick=32, last_tick=160)
    if any(row.get(key) != value for key, value in expected.items()):
        raise ValueError("original fixture or completed interval changed")
    values = row.get("tick_ms")
    if not isinstance(values, list) or len(values) != 128 or any(
            type(v) not in (int, float) or not math.isfinite(v) or v < 0 for v in values):
        raise ValueError("original native interval sequence incomplete")
    total = math.fsum(values)
    if total <= 0:
        raise ValueError("empty native timing")
    ordered = sorted(values)
    derived = {"elapsed_ms": total, "ticks_per_second": 128000.0 / total,
               "median_tick_ms": ordered[63], "p95_tick_ms": ordered[math.ceil(.95 * 128) - 1],
               "p99_tick_ms": ordered[math.ceil(.99 * 128) - 1], "maximum_tick_ms": max(values)}
    if any(not math.isclose(row.get(k, -1), v, rel_tol=1e-9, abs_tol=1e-9)
           for k, v in derived.items()):
        raise ValueError("summary differs from original native intervals")
    if row.get("observed_workers") != workers:
        raise ValueError("requested worker population did not participate")


def reduce_group(rows: list[dict]) -> dict:
    if any(not any(r["role"] == role for r in rows) for role in ROLES):
        raise ValueError("missing comparison role")
    state_work_equal = all(len({json.dumps(row[key], sort_keys=True) for row in rows}) == 1
                           for key in SEMANTICS)
    roles = {}
    for role in ROLES:
        chosen = [r for r in rows if r["role"] == role]
        roles[role] = {key: statistics.median(r[key] for r in chosen) for key in METRICS}
        roles[role].update(repeats=len(chosen), per_repeat_p99_ms=[r["p99_tick_ms"] for r in chosen],
                           worst_tick_ms=max(r["maximum_tick_ms"] for r in chosen))
    ratios = {role: {control: {
        "throughput": roles[role]["ticks_per_second"] / roles[control]["ticks_per_second"],
        "p50": roles[role]["median_tick_ms"] / roles[control]["median_tick_ms"],
        "p95": roles[role]["p95_tick_ms"] / roles[control]["p95_tick_ms"],
        "p99": roles[role]["p99_tick_ms"] / roles[control]["p99_tick_ms"],
    } for control in ("baseline", "frozen")} for role in ("frozen", "candidate")}
    return {"state_and_work_equal": state_work_equal, "roles": roles, "ratios": ratios,
            "identical_work": {key: rows[0][key] for key in SEMANTICS},
            "candidate_median_floor_met": ratios["candidate"]["baseline"]["throughput"] >= .95,
            "candidate_tail_limit_met": ratios["candidate"]["baseline"]["p99"] <= 1.10}


def build(output: Path, role: str, ref: str, compiler: str, apparatus: bytes) -> dict:
    sha = compare.git("rev-parse", "--verify", ref + "^{commit}", root=ROOT)
    stage = output / "sources" / role
    stage.mkdir(parents=True)
    archive = subprocess.check_output(["git", "archive", sha, "native/include", "native/src"], cwd=ROOT)
    with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
        bundle.extractall(stage, filter="data")
    target = stage / APPARATUS
    target.parent.mkdir(parents=True)
    target.write_bytes(apparatus)
    binary = output / (role + "-ordinary")
    inputs = compare.native_inputs(stage)
    command = [compiler, "-std=c++20", "-O2", "-pthread", "-Inative/include",
               *[f"native/src/{name}.cpp" for name in compare.CORE], str(APPARATUS), "-o", str(binary)]
    started = time.monotonic()
    completed = subprocess.run(command, cwd=stage, text=True, capture_output=True, timeout=1800)
    (output / (role + "-build.log")).write_text(completed.stdout + completed.stderr)
    result = dict(source=sha, tree=compare.git("rev-parse", sha + "^{tree}"), inputs=inputs,
                  native_inputs_sha256=hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest(),
                  command=command, compiler=subprocess.check_output([compiler, "--version"], text=True).splitlines()[0],
                  returncode=completed.returncode, build_seconds=time.monotonic() - started,
                  apparatus_sha256=hashlib.sha256(apparatus).hexdigest(), binary=str(binary))
    if completed.returncode == 0:
        result["binary_sha256"] = compare.digest(binary)
    write(output / (role + "-build.json"), result)
    if completed.returncode:
        raise ValueError(role + " build failed; original log retained")
    return result


def verify_reused_build(receipt: dict, ref: str, compiler: str, apparatus: bytes) -> None:
    """Check immutable source and complete compile command before binary reuse."""
    archive = subprocess.check_output(["git", "archive", ref, "native/include", "native/src"], cwd=ROOT)
    with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
        expected_inputs = {entry.name: hashlib.sha256(bundle.extractfile(entry).read()).hexdigest()
                           for entry in bundle.getmembers()
                           if entry.isfile() and Path(entry.name).suffix in (".hpp", ".h", ".cpp", ".inc")}
    expected_command = [compiler, "-std=c++20", "-O2", "-pthread", "-Inative/include",
                        *[f"native/src/{name}.cpp" for name in compare.CORE],
                        str(APPARATUS), "-o", receipt["binary"]]
    if (receipt["source"] != ref or receipt["tree"] != compare.git("rev-parse", ref + "^{tree}")
            or receipt["inputs"] != expected_inputs
            or receipt["native_inputs_sha256"] != hashlib.sha256(json.dumps(expected_inputs, sort_keys=True).encode()).hexdigest()
            or receipt["command"] != expected_command or receipt["returncode"] != 0
            or receipt["apparatus_sha256"] != hashlib.sha256(apparatus).hexdigest()
            or receipt["compiler"] != subprocess.check_output([compiler, "--version"], text=True).splitlines()[0]
            or receipt["binary_sha256"] != compare.digest(Path(receipt["binary"]))):
        raise ValueError("reused build is not the exact registered source, command, apparatus and binary")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline-ref", default="2e8d81dd9510657e537e52a6e9e493e9576bf89c")
    parser.add_argument("--frozen-ref", default="58186571629d0eba0cd9616b14b04b60921c77a5")
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--repeats", type=int, default=12, choices=range(1, 13))
    parser.add_argument("--build-only", action="store_true")
    reuse = parser.add_mutually_exclusive_group()
    reuse.add_argument("--reuse-builds", type=Path,
                        help="Reuse exact source/apparatus/compiler/binary identities from a prior build-only run")
    reuse.add_argument("--reuse-reference-builds", type=Path,
                       help="Reuse only unchanged baseline/frozen builds, and compile this candidate")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        parser.error("output must be new; every prior sample is retained")
    output.mkdir(parents=True)
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("compiler unavailable")
    refs = {role: compare.git("rev-parse", getattr(args, role + "_ref") + "^{commit}") for role in ROLES}
    apparatus = (ROOT / APPARATUS).read_bytes()
    report = {"schema": "cybersand.material-closure-004.ordinary-dispatch.v1", "status": "registered",
              "started_utc": dt.datetime.now(dt.timezone.utc).isoformat(), "sources": refs,
              "hardware": timing.cpu(), "builds": {}, "groups": [], "full_admission_matrix": False,
              "original_amd_host": "AMD EPYC 7763" in timing.cpu().get("cpu_model", ""),
              "registration": {"cases": CASES, "repeats_per_role": args.repeats, "warmup_ticks": 32,
                  "measured_ticks": 128, "seed": 807, "maximum_p99_ratio": 1.10, "median_floor": .95,
                  "order": "three rotating source positions; reverse every three repeats",
                  "observations_removed": 0, "statistic": "ratio of medians of per-process percentiles"},
              "physical_owner_acceptance": False, "ordinary_requirement_closed": False}
    write(output / "registration.json", report)
    try:
        for role in ROLES:
            reused = args.reuse_builds or (args.reuse_reference_builds if role != "candidate" else None)
            if reused:
                receipt = json.loads((reused / (role + "-build.json")).read_text())
                verify_reused_build(receipt, refs[role], compiler, apparatus)
                write(output / (role + "-build.json"), receipt)
            else:
                receipt = build(output, role, refs[role], compiler, apparatus)
            report["builds"][role] = receipt
            write(output / "report.json", report)
        if args.build_only:
            report["status"] = "built-not-executed"
            return 0
        report["status"] = "running"
        with (output / "original-runs.jsonl").open("w") as raw:
            for side, workers in CASES:
                rows = []
                for repeat in range(args.repeats):
                    shift = repeat % 3
                    order = ROLES[shift:] + ROLES[:shift]
                    if (repeat // 3) % 2:
                        order = order[::-1]
                    for position, role in enumerate(order):
                        command = [report["builds"][role]["binary"], "--scene", "active_liquids", "--size", str(side),
                                   "--workers", str(workers), "--ticks", "128", "--warmup", "32", "--seed", "807"]
                        start = time.monotonic()
                        process = subprocess.run(command, text=True, capture_output=True, timeout=600)
                        stem = f"{side}-w{workers}-r{repeat:02d}-{position}-{role}"
                        (output / (stem + ".stdout")).write_text(process.stdout)
                        (output / (stem + ".stderr")).write_text(process.stderr)
                        receipt = {"role": role, "repeat": repeat, "position": position, "command": command,
                                   "returncode": process.returncode, "wall_seconds": time.monotonic() - start}
                        if process.returncode:
                            raw.write(json.dumps(receipt, sort_keys=True) + "\n"); raw.flush()
                            raise ValueError(stem + " failed; original process retained")
                        row = json.loads(process.stdout)
                        receipt.update(row)
                        raw.write(json.dumps(receipt, sort_keys=True) + "\n"); raw.flush()
                        validate(row, side, workers)
                        rows.append(receipt)
                group = {"side": side, "workers": workers, **reduce_group(rows)}
                report["groups"].append(group)
                write(output / "report.json", report)
                print(json.dumps({"side": side, "workers": workers,
                                  "ratios": group["ratios"]["candidate"], "equal": group["state_and_work_equal"]}), flush=True)
        report["status"] = "completed" if all(g["state_and_work_equal"] for g in report["groups"]) else "failed"
        return 0 if report["status"] == "completed" else 1
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(output / "report.json", report)


if __name__ == "__main__":
    raise SystemExit(main())
