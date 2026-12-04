#!/usr/bin/env python3
"""Independently re-read hosted native evidence, including every work ledger.

Original campaign failures remain failures. This tool authenticates recorded
source/build inputs against Git and recomputes complete matched comparisons;
it does not execute a native binary or establish owner physical acceptance.
"""
from __future__ import annotations
import argparse
from collections import Counter
import csv
import functools
import hashlib
import json
from pathlib import Path

import atlas
import compare
import delivery_contract as custody
import timing


@functools.lru_cache(maxsize=8)
def committed_inputs(repository, source):
    return custody.committed_inputs(repository, source)


def native_custody(report, repository, candidate):
    sources, builds = report["source_inputs"], report["builds"]
    apparatus = "native/bench/megaflora_scale.cpp"
    original = custody.git(repository, "show", custody.BASE + ":" + apparatus)
    candidate_apparatus = custody.git(repository, "show", candidate + ":" + apparatus)
    if original != candidate_apparatus:
        raise ValueError("Hosted workload differs from fixed original control")
    apparatus_sha256 = hashlib.sha256(original).hexdigest()
    if sources["apparatus_path"] != apparatus or sources["apparatus_sha256"] != apparatus_sha256:
        raise ValueError("Hosted apparatus source receipt differs")
    for role, source in (("control", custody.BASE), ("candidate", candidate)):
        row, build = sources[role], builds[role]
        inventory = committed_inputs(repository, source)
        if (row["commit"] != source or row["dirty"] is not False or row["inputs"] != inventory or
                row["native_inputs_sha256"] != hashlib.sha256(json.dumps(inventory, sort_keys=True).encode()).hexdigest() or
                row["tree"] != custody.git(repository, "rev-parse", source + "^{tree}").decode().strip()):
            raise ValueError("Hosted native source custody differs: " + role)
        if (build["source"] != row or build["apparatus"] != apparatus or
                build["apparatus_sha256"] != apparatus_sha256 or build["sanitizers"] is not False or
                len(build["processes"]) != len(compare.CORE) + 1 or
                not all(custody.successful(process) for process in build["processes"])):
            raise ValueError("Hosted native build custody differs: " + role)
    for field in ("compiler", "flags", "sanitizers", "static_msvc_runtime"):
        if builds["control"][field] != builds["candidate"][field]:
            raise ValueError("Hosted comparison changes build configuration: " + field)
    flags = builds["candidate"]["flags"]
    if any("-D" in flag or flag.startswith("/D") for flag in flags):
        raise ValueError("Production timing includes compile-time instrumentation or another unregistered definition")


def work_ledger(directory):
    rows = csv.DictReader(timing.text(directory / "ticks.csv").splitlines())
    # Dynamic worker participation depends on task stealing and host scheduling.
    # It is measured separately below, never treated as biological work parity.
    return [{key: value for key, value in row.items() if key not in ("native_ns", "observed_workers")} for row in rows]


def worker_participation(directory):
    rows = list(csv.DictReader(timing.text(directory / "ticks.csv").splitlines()))
    active = [row for row in rows if int(row["visited_cells"]) or int(row["active_blocks_after"])]
    return {"all_ticks": dict(sorted(Counter(int(row["observed_workers"]) for row in rows).items())),
            "active_ticks": dict(sorted(Counter(int(row["observed_workers"]) for row in active).items())),
            "scope": "Actual workers participating per tick, retained separately from deterministic job/work counts"}


def review(path, repository, candidate):
    report, groups = atlas.matched_report(path)
    native_custody(report, repository, candidate)
    if report["native_budget_seconds"] != 600 or report["abba_blocks"] < 1:
        raise ValueError("Registered native budget or matched observation policy changed")
    expected = {(case, worker) for case in report["cases"] for worker in report["workers"]}
    if len(groups) != len(expected) or {(row["case"], row["workers"]) for row in groups} != expected:
        raise ValueError("Declared hosted comparison coverage is incomplete or duplicated")
    reference_census = {}
    worker_parity = []
    for group in groups:
        case, workers = group["case"], group["workers"]
        expected_order = [role for block in range(report["abba_blocks"])
                          for role in (("control", "candidate", "candidate", "control") if block % 2 == 0
                                       else ("candidate", "control", "control", "candidate"))]
        if [row["role"] for row in group["runs"]] != expected_order or [row["sequence"] for row in group["runs"]] != list(range(len(expected_order))):
            raise ValueError("Retained process order differs from declared ABBA/BAAB")
        ledgers = []
        for run in group["runs"]:
            role, sequence = run["role"], run["sequence"]
            process = run["process"]
            log = path.parent / f"{case}-w{workers}-{sequence}-{role}.log"
            if compare.digest(log) != process["log_sha256"]:
                raise ValueError("Original execution log identity differs")
            expected_arguments = ["--case", case, "--workers", str(workers), "--seconds", "600",
                                  "--source-label", report["source_inputs"][role]["commit"], "--profile", "botanical"]
            arguments = process["command"][2:]
            if arguments not in (expected_arguments, expected_arguments + ["--no-captures"]):
                raise ValueError("Executed native workload arguments differ")
            directory = path.parent / "runs" / f"{case}-w{workers}" / f"{sequence}-{role}" / case
            if directory.is_dir():
                ledgers.append(work_ledger(directory))
                run["observed_worker_distribution"] = worker_participation(directory)
            if run["result"].get("complete"):
                key = case, role
                reference = reference_census.setdefault(key, run["result"]["semantic_census"])
                worker_parity.append({"case": case, "role": role, "workers": workers, "sequence": sequence,
                                      "equal_intermediate_census": run["result"]["semantic_census"] == reference})
        group["all_tick_biological_scheduling_work_equal"] = bool(ledgers) and len(ledgers) == len(group["runs"]) and all(row == ledgers[0] for row in ledgers[1:])
        if group["qualified_comparison"] and not group["all_tick_biological_scheduling_work_equal"]:
            raise ValueError("A complete comparison changes per-tick biological or scheduling work")
    if not all(row["equal_intermediate_census"] for row in worker_parity):
        raise ValueError("Complete workloads change botanical state across workers")
    return {"input": str(path), "report_sha256": compare.digest(path), "original_status": report["status"],
            "source_inputs": report["source_inputs"], "builds": report["builds"], "hardware": report["hardware"],
            "groups": groups, "worker_parity": worker_parity,
            "native_source_custody_verified": True, "raw_and_work_ledgers_verified": True,
            "execution_repeated": False, "physical_owner_acceptance": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timing", type=Path, action="append", required=True)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--candidate", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError("Choose a new immutable review output")
    reports = [review(path.resolve(), args.repository.resolve(), args.candidate) for path in args.timing]
    compare.write(args.output, {"schema": "cybersand.megaflora-performance.independent-review.v1",
                               "status": "reviewed", "reports": reports})
    print("Re-read", len(reports), "source-bound hosted reports; original statuses retained")


if __name__ == "__main__":
    main()
