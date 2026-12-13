#!/usr/bin/env python3
"""Matched ABBA timing of the unchanged, complete botanical scale workloads.

The original 600-native-second budget, recipe and tick horizon are unchanged.
Incomplete windows remain failures and cannot yield a qualified speedup.
"""
from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess

import compare

ROOT = compare.ROOT
APPARATUS = Path("native/bench/megaflora_scale.cpp")
QUICK = ("botanical-monument-512x512", "botanical-forest-512x512", "botanical-fungal-512x512")
FULL = (*QUICK, "botanical-forest-2048x1024", "botanical-forest-8192x1024",
        "botanical-fungal-8192x1024", "botanical-rested-cut-recovery-2048x1024")
NONSEMANTIC_CENSUS = {"owned_storage_estimate_bytes", "reservation_estimate_bytes",
                      "last_tick_visits", "active_chunks", "active_blocks"}


def cpu() -> dict:
    result = {"platform": platform.platform(), "machine": platform.machine(),
              "logical_cpus": os.cpu_count(),
              "affinity": sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None}
    path = Path("/proc/cpuinfo")
    if path.is_file():
        result["cpu_model"] = next((line.split(":", 1)[1].strip() for line in path.read_text().splitlines()
                                    if line.startswith("model name")), "unknown")
    else:
        result["cpu_model"] = platform.processor()
    return result


def seal(directory: Path) -> None:
    inventory = []
    for pattern in ("*.csv", "*.jsonl", "*.ppm"):
        for path in directory.glob(pattern):
            raw = path.read_bytes()
            packed = path.with_suffix(path.suffix + ".gz")
            packed.write_bytes(gzip.compress(raw, compresslevel=6, mtime=0))
            if gzip.decompress(packed.read_bytes()) != raw:
                raise ValueError("Lossless timing evidence compression failed")
            inventory.append({"path": path.name, "bytes": len(raw),
                              "sha256": hashlib.sha256(raw).hexdigest(),
                              "retained_as": packed.name, "retained_sha256": compare.digest(packed)})
            path.unlink()
    compare.write(directory / "raw-inventory.json", inventory)


def export_bundle(directory: Path, binaries: dict, sources: dict, builds: dict) -> dict:
    directory.mkdir(parents=True)
    manifest = {"schema": "cybersand.megaflora-performance.portable-native.v1",
                "source_inputs": sources, "builds": builds, "binaries": {},
                "scope": "Native control/candidate timing; independent graphical evaluator is separate"}
    for role, binary in binaries.items():
        name = role + "-megaflora-scale" + binary.suffix
        target = directory / name
        shutil.copyfile(binary, target)
        target.chmod(binary.stat().st_mode)
        manifest["binaries"][role] = {"file": name, "sha256": compare.digest(target)}
    compare.write(directory / "manifest.json", manifest)
    return manifest


def load_bundle(directory: Path) -> tuple[dict, dict]:
    manifest = json.loads((directory / "manifest.json").read_text())
    if manifest.get("schema") != "cybersand.megaflora-performance.portable-native.v1":
        raise ValueError("Unsupported native comparison bundle")
    control_build, candidate_build = (manifest["builds"][role] for role in ("control", "candidate"))
    keys = ("compiler", "flags", "sanitizers", "static_msvc_runtime", "apparatus_sha256")
    if any(key not in control_build or key not in candidate_build or control_build[key] != candidate_build[key]
           for key in keys):
        raise ValueError("Native bundle compiler/runtime/apparatus custody differs between roles")
    sources = manifest.get("source_inputs", {})
    if (sources.get("apparatus_path") != APPARATUS.as_posix() or
            sources.get("apparatus_sha256") != control_build["apparatus_sha256"]):
        raise ValueError("Native bundle apparatus differs from its source receipt")
    binaries = {}
    for role in ("control", "candidate"):
        source = sources.get(role)
        if not isinstance(source, dict) or manifest["builds"][role].get("source") != source:
            raise ValueError("Native bundle build/source custody differs: " + role)
        inputs = source.get("inputs")
        if not isinstance(inputs, dict) or not inputs or source.get("native_inputs_sha256") != hashlib.sha256(
                json.dumps(inputs, sort_keys=True).encode()).hexdigest():
            raise ValueError("Native bundle input inventory changed: " + role)
        row = manifest["binaries"][role]
        if Path(row["file"]).name != row["file"]:
            raise ValueError("Bundle binary must be a direct file")
        binary = directory / row["file"]
        if not binary.is_file() or binary.is_symlink():
            raise ValueError("Bundle binary must be a regular local file: " + role)
        if compare.digest(binary) != row["sha256"] or row["sha256"] != manifest["builds"][role]["binary_sha256"]:
            raise ValueError("Native bundle identity mismatch: " + role)
        binaries[role] = binary
    return binaries, manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--control-ref")
    source.add_argument("--bundle", type=Path, help="Run already verified portable binaries; no compiler required")
    parser.add_argument("--candidate-root", type=Path, default=ROOT)
    parser.add_argument("--candidate-ref")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--static-runtime", action="store_true", help="MSVC /MT for both portable binaries; default remains /MD")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--quick", action="store_true")
    mode.add_argument("--full", action="store_true")
    parser.add_argument("--case", action="append", help="Explicit diagnostic subset; original case is unchanged")
    parser.add_argument("--workers", nargs="+", type=int, choices=range(1, 17))
    parser.add_argument("--blocks", type=int, default=1, choices=range(1, 5), help="ABBA blocks; two observations per role per block")
    parser.add_argument("--build-only", action="store_true", help="Export source-bound native bundle without claiming timing qualification")
    parser.add_argument("--captures", action="store_true")
    args = parser.parse_args()
    if args.bundle and args.static_runtime:
        parser.error("bundle runtime flags are already frozen; --static-runtime is a build option")
    output = args.output.resolve()
    if output.exists():
        parser.error("output must be new; evidence is immutable")
    output.mkdir(parents=True)
    cases = args.case or list(FULL if args.full else QUICK)
    workers = args.workers or ([1, 2, 4, 6] if args.full else [1, 4])
    report = {"schema": "cybersand.megaflora-performance.timing.v1", "status": "running",
              "hardware": cpu(), "cases": cases, "workers": workers, "abba_blocks": args.blocks,
              "development_subset": args.case is not None or args.workers is not None,
              "native_budget_seconds": 600, "builds": {}, "groups": [],
              "host_note": "Sequential ABBA within one host; frequency and hosted contention are not controlled",
              "observation_policy": "Native timer excludes setup/census/captures/hashes/CSV; complete original windows retained",
              "registered_95_percent_gate_evaluated": False, "physical_owner_acceptance": False,
              "inherited_botanical_campaign_replaced": False}
    compare.write(output / "report.json", report)
    try:
        if args.bundle:
            binaries, bundle = load_bundle(args.bundle.resolve(strict=True))
            report.update(source_inputs=bundle["source_inputs"], builds=bundle["builds"],
                          bundle_manifest_sha256=compare.digest(args.bundle / "manifest.json"))
        else:
            compiler = shutil.which(args.compiler)
            if compiler is None:
                raise ValueError("Compiler not found")
            sources = compare.stage_sources(output, args.control_ref, args.candidate_root.resolve(strict=True),
                                             ROOT / APPARATUS, candidate_ref=args.candidate_ref,
                                             apparatus_path=APPARATUS)
            original_apparatus = subprocess.check_output(["git", "show", sources["control"]["commit"]
                                                          + ":" + APPARATUS.as_posix()], cwd=ROOT)
            if hashlib.sha256(original_apparatus).hexdigest() != sources["apparatus_sha256"]:
                raise ValueError("Scale apparatus differs from the frozen original control workload")
            report["source_inputs"] = sources
            binaries = {}
            for role in ("control", "candidate"):
                binaries[role], receipt = compare.build(output, role, compiler, False, [], sources[role],
                                                        apparatus=APPARATUS, binary_name="megaflora-scale",
                                                        static_runtime=args.static_runtime)
                report["builds"][role] = receipt
                compare.write(output / "report.json", report)
                print("built scale", role, receipt["binary_sha256"], flush=True)
            export_bundle(output / "portable-native", binaries, sources, report["builds"])
        if args.build_only:
            report["status"] = "built-not-runtime-qualified"
            return
        for case in cases:
            for count in workers:
                group = {"case": case, "workers": count, "runs": []}
                report["groups"].append(group)
                for block in range(args.blocks):
                    # Reversing alternate blocks keeps the role sequence ABBA/BAAB.
                    order = ("control", "candidate", "candidate", "control")
                    if block % 2:
                        order = ("candidate", "control", "control", "candidate")
                    for position, role in enumerate(order):
                        sequence = block * 4 + position
                        parent = output / "runs" / f"{case}-w{count}" / f"{sequence}-{role}"
                        parent.parent.mkdir(parents=True, exist_ok=True)
                        command = [str(binaries[role]), str(parent), "--case", case, "--workers", str(count),
                                   "--seconds", "600", "--source-label", report["source_inputs"][role]["commit"]]
                        if case.startswith("botanical-"):
                            command += ["--profile", "botanical"]
                        if not args.captures:
                            command += ["--no-captures"]
                        process = compare.execute(command, output / f"{case}-w{count}-{sequence}-{role}.log",
                                                  output, timeout=1800, measure_memory=True)
                        directory = parent / case
                        result = analyze(directory)
                        if directory.is_dir():
                            seal(directory)
                        group["runs"].append({"role": role, "sequence": sequence,
                                               "process": process, "result": result})
                        compare.write(output / "report.json", report)
                        print(case, "workers", count, role, sequence,
                              "complete", result["complete"], "returncode", process["returncode"], flush=True)
                group.update(compare_group(group["runs"]))
                compare.write(output / "report.json", report)
        report["status"] = "passed" if all(group["qualified_comparison"] for group in report["groups"]) else "failed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
    raise SystemExit(0 if report["status"] == "passed" else 1)


def window(rows: list[dict]) -> dict:
    values = sorted(int(row["native_ns"]) for row in rows)
    if not values:
        return {"ticks": 0, "native_seconds": 0, "ticks_per_second": None,
                "p50_ms": None, "p95_ms": None, "p99_ms": None, "maximum_ms": None}
    total = sum(values)
    return {"ticks": len(values), "native_seconds": total / 1e9,
            "ticks_per_second": len(values) * 1e9 / total,
            "p50_ms": values[math.ceil(len(values) * .5) - 1] / 1e6,
            "p95_ms": values[math.ceil(len(values) * .95) - 1] / 1e6,
            "p99_ms": values[math.ceil(len(values) * .99) - 1] / 1e6,
            "maximum_ms": max(values) / 1e6,
            "visited_cells": sum(int(row["visited_cells"]) for row in rows),
            "scheduled_cores": sum(int(row["scheduled_cores"]) for row in rows),
            "observed_workers_maximum": max(int(row["observed_workers"]) for row in rows)}


def text(path: Path) -> str:
    if path.is_file():
        return path.read_text()
    with gzip.open(path.with_suffix(path.suffix + ".gz"), "rt") as stream:
        return stream.read()


def damage_analysis(rows: list[dict], events: list[dict]) -> dict | None:
    cuts = [event for event in events if event.get("kind") == "cut"]
    if not cuts:
        return None
    if len(cuts) != 1:
        raise ValueError("Original scale workload must contain at most one recorded cut")
    cut = cuts[0]
    tick = cut["before_tick"]
    before = [row for row in rows if int(row["tick"]) < tick]
    after = [row for row in rows if int(row["tick"]) >= tick]
    def active(row):
        return int(row["visited_cells"]) != 0 or int(row["active_blocks_after"]) != 0
    quiet_before = 0
    for row in reversed(before):
        if active(row):
            break
        quiet_before += 1
    growing = [row for row in after if active(row)]
    last_active = max((int(row["tick"]) for row in growing), default=tick - 1)
    response = [row for row in after if int(row["tick"]) <= last_active]
    settled = [row for row in after if int(row["tick"]) > last_active]
    return {"cut_tick": tick, "changed_flora_cells": cut["changed_flora_cells"],
            "cut_rect": cut["rect"], "direct_edit_block_wakes": cut["direct_edit_block_wakes"],
            "consecutive_pre_cut_rest_ticks": quiet_before,
            "return_to_final_rest_tick": int(settled[0]["tick"]) if settled else None,
            "post_cut_peak_active_chunks": max((int(row["active_chunks_after"]) for row in after), default=0),
            "post_cut_peak_active_blocks": max((int(row["active_blocks_after"]) for row in after), default=0),
            "spatial_scope": "Simultaneously active chunk/block counts; not unique touched regions or activation radius",
            "phases": {"pre_cut": window(before), "post_cut": window(after),
                       "response_until_final_rest": window(response), "active_response": window(growing),
                       "final_post_cut_rest": window(settled)}}


def analyze(directory: Path) -> dict:
    summary_path = directory / "summary.json"
    if not summary_path.is_file():
        return {"complete": False, "reason": "Native process did not emit a completed summary",
                "directory": str(directory)}
    summary = json.loads(summary_path.read_text())
    rows = list(csv.DictReader(text(directory / "ticks.csv").splitlines()))
    census = [json.loads(line) for line in text(directory / "snapshots.jsonl").splitlines()]
    events = [json.loads(line) for line in text(directory / "events.jsonl").splitlines()]
    complete = (summary["completed_window"] and summary["completed_ticks"] == summary["planned_ticks"]
                and len(rows) == summary["planned_ticks"] and int(rows[-1]["tick"]) == summary["planned_ticks"])
    if len(rows) != summary["completed_ticks"] or sum(int(row["native_ns"]) for row in rows) != round(summary["native_seconds"] * 1e9):
        # The C++ report prints 12 significant digits, so nanosecond summation
        # needs only its representational rounding allowance, never a timing gate.
        ns = sum(int(row["native_ns"]) for row in rows)
        if len(rows) != summary["completed_ticks"] or abs(ns - summary["native_seconds"] * 1e9) > 1:
            raise ValueError("Native tick ledger differs from summary")
    rest = [row for row in rows if int(row["visited_cells"]) == 0 and int(row["active_blocks_after"]) == 0]
    active = [row for row in rows if int(row["visited_cells"]) != 0 or int(row["active_blocks_after"]) != 0]
    wraps = [row for row in rest if int(row["tick"]) > 1 and (int(row["tick"]) - 1) % 255 == 0]
    nonwrap = [row for row in rest if not (int(row["tick"]) > 1 and (int(row["tick"]) - 1) % 255 == 0)]
    quiet_tail = 0
    for row in reversed(rows):
        if int(row["visited_cells"]) or int(row["active_blocks_after"]):
            break
        quiet_tail += 1
    semantic_census = [{key: value for key, value in row.items() if key not in NONSEMANTIC_CENSUS}
                       for row in census]
    return {"complete": bool(complete), "directory": str(directory), "summary": summary,
            "recipe_sha256": compare.digest(directory / "seed-recipe.rects"),
            "semantic_census": semantic_census, "events": events,
            "all": window(rows), "active": window(active), "rest": window(rest),
            "rest_epoch_wraps": window(wraps), "rest_nonwrap": window(nonwrap),
            "damage": damage_analysis(rows, events),
            "consecutive_final_rest_ticks": quiet_tail,
            "final_rest_start_tick": len(rows) - quiet_tail + 1 if quiet_tail else None,
            "memory": {key: summary[key] for key in ("pre_growth_owned_storage_estimate_bytes",
                       "resident_cell_bytes", "owned_storage_estimate_bytes")},
            "memory_scope": "Native owned/resident storage estimates; not process RSS"}


def compare_group(runs: list[dict]) -> dict:
    result = {"qualified_comparison": False, "runs": runs, "failures": [], "speedups": {}}
    if not runs or not all(row["result"]["complete"] and row["process"]["returncode"] == 0 for row in runs):
        result["failures"].append("At least one full requested native window is incomplete or failed")
        return result
    expected = runs[0]["result"]
    for row in runs[1:]:
        observed = row["result"]
        for key in ("recipe_sha256", "semantic_census", "events"):
            if observed[key] != expected[key]:
                result["failures"].append(f"{row['role']} run {row['sequence']} differs in {key}")
        for key in ("case", "width", "height", "planned_ticks", "completed_ticks", "native_budget_seconds",
                    "configured_workers", "content_hash", "final_flora", "cut_cells", "exact_water_conserved"):
            if observed["summary"][key] != expected["summary"][key]:
                result["failures"].append(f"{row['role']} run {row['sequence']} differs in {key}")
    roles = {role: [row["result"] for row in runs if row["role"] == role] for role in ("control", "candidate")}
    if any(len(values) < 2 for values in roles.values()):
        result["failures"].append("ABBA requires at least two complete observations per role")
    if result["failures"]:
        return result
    result["qualified_comparison"] = True
    result["equal_visited_work"] = len({row["result"]["summary"]["visited_cells"] for row in runs}) == 1
    def phase_comparison(select):
        samples = {role: [select(row)["ticks_per_second"] for row in values] for role, values in roles.items()}
        if any(value is None for values in samples.values() for value in values):
            return None
        # Every phase needs the same observed tick population before timing ratios.
        same_ticks = len({select(row["result"])["ticks"] for row in runs}) == 1
        if not same_ticks:
            return {"comparable": False, "reason": "Different semantic phase classification"}
        return {
            "comparable": True,
            "candidate_over_control": statistics.median(samples["candidate"]) / statistics.median(samples["control"]),
            "control_ticks_per_second": samples["control"], "candidate_ticks_per_second": samples["candidate"],
            "control_p95_ms": [select(row)["p95_ms"] for row in roles["control"]],
            "candidate_p95_ms": [select(row)["p95_ms"] for row in roles["candidate"]],
            "control_p99_ms": [select(row)["p99_ms"] for row in roles["control"]],
            "candidate_p99_ms": [select(row)["p99_ms"] for row in roles["candidate"]],
            "control_max_ms": [select(row)["maximum_ms"] for row in roles["control"]],
            "candidate_max_ms": [select(row)["maximum_ms"] for row in roles["candidate"]]}
    for phase in ("all", "active", "rest", "rest_epoch_wraps", "rest_nonwrap"):
        result["speedups"][phase] = phase_comparison(lambda row: row[phase])
    result["damage_speedups"] = {}
    if all(row["result"].get("damage") is not None for row in runs):
        for phase in expected["damage"]["phases"]:
            result["damage_speedups"][phase] = phase_comparison(lambda row: row["damage"]["phases"][phase])
    return result


if __name__ == "__main__":
    main()
