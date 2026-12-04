#!/usr/bin/env python3
"""Separately registered 3600-native-second full largest-forest ABBA.

This calls the unchanged scale implementation through a small, separately
identified adapter. It never changes or qualifies the original 600-second gate.
"""
from __future__ import annotations
import argparse
import csv
from decimal import Decimal
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import time

import compare
import maturity_witness
import timing

APPARATUS = Path("native/bench/megaflora_extended_window.cpp")
ORIGINAL = Path("native/bench/megaflora_scale.cpp")
CASE = "botanical-forest-8192x1024"
CONTROL = maturity_witness.CONTROL


def validate_extended_total(total_ns, reported_seconds):
    """Check exactly the original writer's twelve-significant-digit precision.

    Above 1000 seconds its last printed digit represents ten nanoseconds. This
    supplement records that allowance; it does not change the original reader.
    """
    maturity_witness.require(total_ns > 0 and reported_seconds.is_finite() and reported_seconds > 0,
                             "invalid extended duration")
    quantum_seconds = Decimal(10) ** (reported_seconds.adjusted() - 11)
    allowance_ns = quantum_seconds * Decimal(1_000_000_000) / 2
    maturity_witness.require(abs(Decimal(total_ns) - reported_seconds * 1_000_000_000) <= allowance_ns,
                             "extended tick ledger differs beyond original output precision")
    return float(allowance_ns)


def analyze_extended(directory):
    """Read original scale outputs with only their long-total print precision."""
    summary_path = directory / "summary.json"
    if not summary_path.is_file():
        return {"complete": False, "reason": "Supplementary process did not emit a summary", "directory": str(directory)}
    original_text = summary_path.read_text()
    summary = json.loads(original_text)
    precise = json.loads(original_text, parse_float=Decimal)
    rows = list(csv.DictReader(timing.text(directory / "ticks.csv").splitlines()))
    maturity_witness.require([int(row["tick"]) for row in rows] == list(range(1, summary["completed_ticks"] + 1)),
                             "extended tick population differs")
    maturity_witness.require(all(int(row["native_ns"]) >= 0 for row in rows), "negative extended duration")
    total = sum(int(row["native_ns"]) for row in rows)
    allowance = validate_extended_total(total, Decimal(precise["native_seconds"]))
    census = [json.loads(line) for line in timing.text(directory / "snapshots.jsonl").splitlines()]
    events = [json.loads(line) for line in timing.text(directory / "events.jsonl").splitlines()]
    quiet = lambda row: int(row["visited_cells"]) == 0 and int(row["active_blocks_after"]) == 0
    rest = [row for row in rows if quiet(row)]
    active = [row for row in rows if not quiet(row)]
    wrap = lambda row: int(row["tick"]) > 1 and (int(row["tick"]) - 1) % 255 == 0
    quiet_tail = 0
    for row in reversed(rows):
        if not quiet(row):
            break
        quiet_tail += 1
    return {"complete": bool(summary["completed_window"] and len(rows) == summary["planned_ticks"]),
            "directory": str(directory), "summary": summary,
            "recipe_sha256": compare.digest(directory / "seed-recipe.rects"),
            "semantic_census": [{key: value for key, value in row.items() if key not in timing.NONSEMANTIC_CENSUS}
                                for row in census], "events": events,
            "all": timing.window(rows), "active": timing.window(active), "rest": timing.window(rest),
            "rest_epoch_wraps": timing.window([row for row in rest if wrap(row)]),
            "rest_nonwrap": timing.window([row for row in rest if not wrap(row)]),
            "damage": timing.damage_analysis(rows, events), "consecutive_final_rest_ticks": quiet_tail,
            "final_rest_start_tick": len(rows) - quiet_tail + 1 if quiet_tail else None,
            "memory": {key: summary[key] for key in ("pre_growth_owned_storage_estimate_bytes",
                                                     "resident_cell_bytes", "owned_storage_estimate_bytes")},
            "memory_scope": "Native owned/resident storage estimates; not process RSS",
            "reported_total_rounding_allowance_ns": allowance}


def host_observation():
    return {"utc_epoch_seconds": time.time(), "load_average": list(os.getloadavg()) if hasattr(os, "getloadavg") else None,
            "controller_affinity": sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None,
            "shared_host": True, "frequency_or_contention_controlled": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--cpu", type=int, help="Optional Linux taskset CPU for each one-worker native process")
    args = parser.parse_args()
    output = args.output.resolve()
    require = maturity_witness.require
    require(not output.exists(), "extended output must be new")
    output.mkdir(parents=True)
    candidate = compare.git("rev-parse", args.candidate_ref + "^{commit}")
    report = {"schema": "cybersand.material-closure-003.extended-comparison.v1", "status": "running",
              "registration": {"case": CASE, "planned_ticks": 32768, "workers": 1,
                               "order": ["control", "candidate", "candidate", "control"],
                               "original_native_budget_seconds": 600, "supplementary_native_budget_seconds": 3600,
                               "wall_watchdog_seconds": 4200, "native_timer_changed": False,
                               "biological_algorithm_changed": False, "original_admission_changed": False},
              "hardware": timing.cpu(), "requested_process_cpu": args.cpu, "builds": {}, "runs": [],
              "physical_owner_acceptance": False, "original_requirement_disposition": "failed",
              "owner_adjudication_required": True}
    compare.write(output / "report.json", report)
    try:
        sources = compare.stage_sources(output, CONTROL, compare.ROOT, compare.ROOT / APPARATUS,
                                        candidate_ref=candidate, apparatus_path=APPARATUS)
        original = (compare.ROOT / ORIGINAL).read_bytes()
        for source in (CONTROL, candidate):
            pinned = subprocess.check_output(["git", "show", source + ":" + ORIGINAL.as_posix()], cwd=compare.ROOT)
            require(pinned == original, "original largest workload apparatus changed")
        dependency = {ORIGINAL.as_posix(): hashlib.sha256(original).hexdigest()}
        report.update(source_inputs=sources, additional_apparatus_inputs=dependency)
        compiler = shutil.which(args.compiler)
        require(compiler is not None, "extended compiler unavailable")
        binaries = {}
        for role in ("control", "candidate"):
            (output / "sources" / role / ORIGINAL).write_bytes(original)
            binaries[role], receipt = compare.build(output, role, compiler, False, [], sources[role],
                                                    apparatus=APPARATUS, binary_name="extended-window")
            require(compare.digest(output / "sources" / role / ORIGINAL) == dependency[ORIGINAL.as_posix()],
                    "included original apparatus changed during build")
            receipt["additional_apparatus_inputs"] = dependency
            report["builds"][role] = receipt
            compare.write(output / "report.json", report)
        for sequence, role in enumerate(report["registration"]["order"]):
            destination = output / "runs" / f"{sequence}-{role}"
            destination.parent.mkdir(parents=True, exist_ok=True)
            command = [str(binaries[role]), str(destination), sources[role]["commit"]]
            if args.cpu is not None:
                require(shutil.which("taskset") is not None and args.cpu in os.sched_getaffinity(0),
                        "requested native CPU unavailable")
                command = ["taskset", "-c", str(args.cpu), *command]
            before = host_observation()
            process = compare.execute(command, output / f"{sequence}-{role}.log", output,
                                      timeout=4200, measure_memory=True)
            after = host_observation()
            directory = destination / CASE
            result = analyze_extended(directory)
            if directory.exists():
                timing.seal(directory)
            report["runs"].append({"role": role, "sequence": sequence, "process": process,
                                   "result": result, "host_before": before, "host_after": after})
            compare.write(output / "report.json", report)
            print("extended", sequence, role, "complete", result.get("complete"), flush=True)
        report["supplementary_comparison"] = timing.compare_group(report["runs"])
        all_rows = [maturity_witness.semantic_rows(maturity_witness.work_rows(
            output / "runs" / f"{run['sequence']}-{run['role']}" / CASE)) for run in report["runs"]]
        report["complete_semantic_work_equal"] = all(len(rows) == 32768 and rows == all_rows[0] for rows in all_rows)
        require(not report["supplementary_comparison"]["qualified_comparison"] or report["complete_semantic_work_equal"],
                "complete extended comparison changes deterministic work")
        report["status"] = ("supplement-passed-original-failure-retained"
                            if report["supplementary_comparison"]["qualified_comparison"]
                            else "supplement-incomplete-original-failure-retained")
    except BaseException as error:
        report.update(status="supplement-failed-original-failure-retained", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)


if __name__ == "__main__":
    main()
