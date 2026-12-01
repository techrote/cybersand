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


def validate_row(row: dict, fixture: dict, workers: int, warmup: int, ticks: int) -> list[str]:
    """Validate observations, never silently repair a missing/wrong receipt."""
    errors = []
    if row.get("schema") != "cybersand-web-performance-native-v1" or row.get("ok") is not True:
        errors.append("native row did not attest its schema and success")
    if row.get("fixture") != fixture["id"]:
        errors.append("fixture differs from the requested recipe")
    expected = {"workers": workers, "side": fixture["side"], "warmup_ticks": warmup,
                "measured_ticks": ticks, "cold_ticks": 1, "completed_ticks": 1 + warmup + ticks,
                "sample_stride": 1, "recipe_version": 1,
                "total_cells": fixture["side"] ** 2}
    for key, value in expected.items():
        if row.get(key) != value:
            errors.append("requested metadata differs: " + key)
    if row.get("physical_state_hash_version") != (2 if fixture["id"] == "current-mixed1024" else 6):
        errors.append("physical hash version differs from the registered solver")
    if row.get("native_ns", {}).get("count") != ticks:
        errors.append("native distribution does not cover all measured ticks")
    for key in ("physical_state_hash", "state_hash", "content_hash"):
        value = row.get(key)
        if not isinstance(value, str) or len(value) != 16 or any(c not in "0123456789abcdef" for c in value):
            errors.append("missing or invalid " + key)
    samples = row.get("samples", [])
    measured = [s for s in samples if s.get("phase") == "measured"]
    cold = [s for s in samples if s.get("phase") == "cold"]
    warming = [s for s in samples if s.get("phase") == "warmup"]
    if len(cold) != 1 or len(warming) != warmup or len(measured) != ticks:
        errors.append("sample count differs from cold/warmup/measured contract")
    if samples and [s.get("tick") for s in samples] != list(range(1, 2 + warmup + ticks)):
        errors.append("completed tick sequence is not contiguous")
    for sample in samples:
        phase = sample.get("world_phase_ns")
        if phase:
            total = phase.get("total", -1)
            if total < 0 or total > sample.get("native_ns", -1) + 1000:
                errors.append("inner World clock exceeds enclosing native clock")
                break
            terms = [v for k, v in phase.items() if k != "total"]
            if any(not isinstance(v, (int, float)) or v < 0 for v in terms) or sum(terms) > total + 1000:
                errors.append("disjoint World phases exceed their enclosing clock")
                break
    return errors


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
    corpus = json.loads(CORPUS.read_text())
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
    build_receipt = json.loads(build_path.read_text())
    source = source_identity()
    if (build_receipt.get("schema") != "cybersand-web-performance-build-v1"
            or build_receipt.get("status") != "complete"
            or build_receipt.get("source_unchanged") is not True
            or build_receipt.get("source", {}).get("inputs_sha256") != source["inputs_sha256"]):
        parser.error("build receipt does not attest the current complete source inputs")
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
                    child = subprocess.run(command, capture_output=True, text=True, timeout=args.row_timeout)
                    (args.output / (stem + ".stdout.txt")).write_text(child.stdout)
                    (args.output / (stem + ".stderr.txt")).write_text(child.stderr)
                    receipt["exit_code"] = child.returncode
                    row = json.loads(child.stdout)
                    receipt["errors"] = validate_row(row, fixture, worker, warmup, ticks)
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
                except (subprocess.TimeoutExpired, json.JSONDecodeError, OSError, TypeError) as error:
                    receipt["errors"] = [type(error).__name__ + ": " + str(error)]
                    if isinstance(error, subprocess.TimeoutExpired):
                        (args.output / (stem + ".stdout.txt")).write_bytes(error.stdout or b"")
                        (args.output / (stem + ".stderr.txt")).write_bytes(error.stderr or b"")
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
