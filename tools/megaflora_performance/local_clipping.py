#!/usr/bin/env python3
"""Compare one paid, root-preserving Oak clip against an exact source control.

This diagnostic supplements the unchanged registered broad-cut campaign. It
does not produce performance claims. Candidate cache hits run the literal
kernel oracle; every full physical/canonical checkpoint and response row must
match across sources and configured worker counts.
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil

import compare

BASE = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
APPARATUS = Path("native/bench/megaflora_local_clipping.cpp")
CHECKPOINTS = ("before-clip", "after-removal", "response-1", "response-2",
               "response-16", "response-64", "response-256", "response-1024", "response-4096")
EXPECTED = {name + suffix for name in CHECKPOINTS for suffix in (".cyps", ".cells")}


def checked_snapshots(directory: Path) -> dict[str, bytes]:
    inventory = json.loads((directory / "snapshot-inventory.json").read_text())
    if set(inventory) != EXPECTED:
        raise ValueError("Local clipping physical/canonical checkpoint set is incomplete")
    result = {}
    for name, row in inventory.items():
        path = directory / row["retained_as"]
        if path.parent != directory or compare.digest(path) != row["retained_sha256"]:
            raise ValueError("Retained local clipping snapshot changed: " + name)
        raw = gzip.decompress(path.read_bytes())
        if len(raw) != row["bytes"] or hashlib.sha256(raw).hexdigest() != row["sha256"]:
            raise ValueError("Original local clipping snapshot changed: " + name)
        result[name] = raw
    result["response.csv"] = (directory / "response.csv").read_bytes()
    if len(result["response.csv"].splitlines()) != 4097:
        raise ValueError("The full 4,096-tick response trace is required")
    return result


def compare_runs(left: Path, right: Path) -> dict:
    a, b = checked_snapshots(left), checked_snapshots(right)
    different = [name for name in sorted(a.keys() | b.keys()) if a.get(name) != b.get(name)]
    return dict(passed=not different, files=len(a), mismatches=different)


def observation(log: Path) -> dict:
    rows = [json.loads(line.split(" ", 1)[1]) for line in log.read_text().splitlines()
            if line.startswith("LOCAL_CLIPPING ")]
    if len(rows) != 1:
        raise ValueError("Exactly one completed clipping receipt is required")
    row = rows[0]
    row["net_remaining_credit_spent"] = row["energy_before"] - row["removed_credit"] - row["energy_after"]
    if not (row["root_structure_unchanged"] and row["repaired_after_ticks"] and
            row["returned_to_rest_after_ticks"] and row["net_remaining_credit_spent"] > 0):
        raise ValueError("The clip must preserve roots, spend finite credit, repair and rest")
    return row


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--control-ref", default=BASE)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--candidate-root", type=Path, default=compare.ROOT)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--workers", type=int, nargs="+", default=[1, 4])
    args = parser.parse_args()
    if len(set(args.workers)) != len(args.workers) or any(not 1 <= n <= 16 for n in args.workers):
        parser.error("Use distinct worker counts between one and sixteen")
    output = args.output.resolve()
    if output.exists():
        parser.error("Evidence is immutable; choose a fresh output directory")
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("Compiler was not found")
    output.mkdir(parents=True)
    apparatus = compare.ROOT / APPARATUS
    shutil.copyfile(apparatus, output / "apparatus.cpp")
    report = dict(schema="cybersand.megaflora-performance.local-clipping.v1", status="running",
                  scope="Separate paid local clipping diagnostic; full state and response parity, no timing or scaling claim",
                  physical_owner_acceptance=False, driver_sha256=compare.digest(Path(__file__)),
                  shared_compare_sha256=compare.digest(Path(compare.__file__)),
                  apparatus_sha256=compare.digest(apparatus), platform=platform.platform(),
                  machine=platform.machine(), affinity=sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None,
                  recipe=dict(width=192, height=256, ground=220, seed_x=96, material="BroadOak",
                              precut_ticks=32768, clip=[96, 219, 1, 1], response_ticks=4096,
                              chunk_size=64, workers=args.workers),
                  builds={}, runs=[], source_comparisons=[], worker_comparisons=[])
    try:
        source = compare.stage_sources(output, args.control_ref, args.candidate_root, apparatus,
                                       candidate_ref=args.candidate_ref, apparatus_path=APPARATUS)
        report["source_inputs"] = source
        binaries = {}
        for role in ("control", "candidate"):
            defines = [] if role == "control" else ["CYBERSAND_BOTANICAL_NOOP_CACHE", "CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE"]
            binaries[role], report["builds"][role] = compare.build(
                output, role, compiler, False, defines, source[role],
                apparatus=APPARATUS, binary_name="local-clipping")
            compare.write(output / "report.json", report)
        directories = {}
        for workers in args.workers:
            for role in ("control", "candidate"):
                name = role + "-w" + str(workers)
                directory = output / "runs" / name
                directory.parent.mkdir(parents=True, exist_ok=True)
                log = output / (name + ".log")
                run = dict(role=role, workers=workers, process=compare.execute(
                    [str(binaries[role]), str(directory), "96", "219", str(workers)], log, output))
                report["runs"].append(run)
                compare.write(output / "report.json", report)
                if run["process"]["returncode"] != 0:
                    raise ValueError("Native local clipping failed: " + name)
                run["observation"] = observation(log)
                compare.seal(directory)
                checked_snapshots(directory)
                directories[role, workers] = directory
            result = dict(workers=workers, **compare_runs(directories["control", workers], directories["candidate", workers]))
            report["source_comparisons"].append(result)
            compare.write(output / "report.json", report)
            print("source comparison", result, flush=True)
        for role in ("control", "candidate"):
            for workers in args.workers[1:]:
                result = dict(role=role, workers=[args.workers[0], workers],
                              **compare_runs(directories[role, args.workers[0]], directories[role, workers]))
                report["worker_comparisons"].append(result)
        checks = report["source_comparisons"] + report["worker_comparisons"]
        report["status"] = "passed" if all(row["passed"] for row in checks) else "failed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
    raise SystemExit(0 if report["status"] == "passed" else 1)


if __name__ == "__main__":
    main()
