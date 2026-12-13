#!/usr/bin/env python3
"""Re-read the registered epoch-veto development comparison without admission.

This experiment compares the selected 003 implementation, not the historical
M2 control. It consequently does not call or change the production reviewer's
fixed-control admission contract. No execution is created by this observer.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import statistics
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import atlas
import compare
import delivery_contract as custody
import review
import timing

CONTROL = "58186571629d0eba0cd9616b14b04b60921c77a5"
CASES = ["botanical-forest-512x512", "botanical-fungal-512x512"]
FOLLOWUP_CASES = ["botanical-fungal-512x512", "botanical-fungal-1024x1024"]


def require(value, reason):
    if not value:
        raise ValueError(reason)


def inspect(path, bundle, repository, candidate, population):
    report, groups = atlas.matched_report(path)
    cases, blocks = (CASES, 2) if population == "initial" else (FOLLOWUP_CASES, 4)
    require(report["cases"] == cases and report["workers"] == [1] and
            report["abba_blocks"] == blocks and report["native_budget_seconds"] == 600,
            "Comparison differs from the registered developmental population")
    require(report["hardware"]["affinity"] == [4], "Registered CPU affinity changed")
    binaries, manifest = timing.load_bundle(bundle)
    require(manifest["source_inputs"] == report["source_inputs"] and
            manifest["builds"] == report["builds"] and
            compare.digest(bundle / "manifest.json") == report["bundle_manifest_sha256"],
            "Portable native bundle differs from the execution receipt")
    apparatus = "native/bench/megaflora_scale.cpp"
    original = custody.git(repository, "show", CONTROL + ":" + apparatus)
    require(original == custody.git(repository, "show", candidate + ":" + apparatus),
            "Original scale fixture changed")
    apparatus_digest = hashlib.sha256(original).hexdigest()
    for role, source in (("control", CONTROL), ("candidate", candidate)):
        recorded, build = report["source_inputs"][role], report["builds"][role]
        inventory = custody.committed_inputs(repository, source)
        require(recorded["commit"] == source and recorded["dirty"] is False and
                recorded["tree"] == custody.git(repository, "rev-parse", source + "^{tree}").decode().strip() and
                recorded["inputs"] == inventory and recorded["native_inputs_sha256"] ==
                hashlib.sha256(json.dumps(inventory, sort_keys=True).encode()).hexdigest(),
                "Exact committed native inputs differ: " + role)
        require(build["source"] == recorded and build["apparatus"] == apparatus and
                build["apparatus_sha256"] == apparatus_digest and build["sanitizers"] is False and
                len(build["processes"]) == len(compare.CORE) + 1 and
                all(custody.successful(process) for process in build["processes"]),
                "Native build custody differs: " + role)
        require(compare.digest(binaries[role]) == build["binary_sha256"], "Executed native bytes differ")
        for process in build["processes"]:
            require(compare.digest(Path(process["log"])) == process["log_sha256"],
                    "Original local compile/link log changed")
    for key in ("compiler", "flags", "sanitizers", "static_msvc_runtime"):
        require(report["builds"]["control"][key] == report["builds"]["candidate"][key],
                "Asymmetric native build configuration: " + key)
    require(not any(flag.startswith(("-D", "/D")) for flag in report["builds"]["candidate"]["flags"]),
            "Instrumented build cannot establish this performance result")
    result_groups = []
    for group in groups:
        case, workers = group["case"], group["workers"]
        order = [role for block in range(blocks) for role in
                 (("control", "candidate", "candidate", "control") if block % 2 == 0 else
                  ("candidate", "control", "control", "candidate"))]
        require([row["role"] for row in group["runs"]] == order and
                [row["sequence"] for row in group["runs"]] == list(range(blocks * 4)),
                "Executed order differs from registered ABBA/BAAB")
        ledgers, participants = [], []
        for run in group["runs"]:
            role, sequence, process = run["role"], run["sequence"], run["process"]
            require(custody.successful(process), "A timing execution did not complete naturally")
            log = path.parent / f"{case}-w{workers}-{sequence}-{role}.log"
            require(compare.digest(log) == process["log_sha256"], "Original timing log changed")
            expected = ["--case", case, "--workers", str(workers), "--seconds", "600",
                        "--source-label", report["source_inputs"][role]["commit"], "--profile", "botanical",
                        "--no-captures"]
            require(process["command"][2:] == expected and
                    Path(process["command"][0]).resolve() == binaries[role].resolve(),
                    "Executed binary or original timing arguments differ")
            directory = path.parent / "runs" / f"{case}-w{workers}" / f"{sequence}-{role}" / case
            ledgers.append(review.work_ledger(directory))
            participants.append(dict(role=role, sequence=sequence, **review.worker_participation(directory)))
        require(all(ledger == ledgers[0] for ledger in ledgers[1:]), "Per-tick biological/scheduling work changed")
        require(group["qualified_comparison"], "Original fixture comparison remains unqualified")
        p99 = {}
        for phase, values in group["speedups"].items():
            if values.get("comparable"):
                p99[phase] = statistics.median(values["candidate_p99_ms"]) / statistics.median(values["control_p99_ms"])
        block_results = [timing.compare_group(group["runs"][offset:offset + 4]) for offset in range(0, blocks * 4, 4)]
        result_groups.append(dict(case=case, workers=workers, speedups=group["speedups"],
                                  median_p99_candidate_over_control=p99,
                                  all_tick_work_equal=True, exact_tick_rows_per_run=len(ledgers[0]),
                                  final_rest_start_tick=group["runs"][0]["result"]["final_rest_start_tick"],
                                  balanced_block_speedups=[row["speedups"] for row in block_results],
                                  observed_worker_distributions=participants,
                                  semantic_census_equal=True, runs=group["runs"]))
    return dict(schema="cybersand.botanical-epoch-veto.local-review.v1", status="reviewed",
                registered_population=population,
                report_sha256=compare.digest(path), source_inputs=report["source_inputs"],
                binary_sha256={role: compare.digest(binary) for role, binary in binaries.items()},
                hardware=report["hardware"], groups=result_groups,
                performance_scope="Same-host registered development experiment; shared host frequency/contention not controlled",
                literal_state_scope="Timing census/work witnesses; full state byte qualification is separately recorded",
                original_admission_requirements_replaced=False, final_source_qualification=False,
                physical_owner_acceptance=False, execution_repeated=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timing", type=Path, required=True)
    parser.add_argument("--bundle", type=Path, required=True)
    parser.add_argument("--repository", type=Path, required=True)
    parser.add_argument("--candidate", required=True)
    parser.add_argument("--population", choices=("initial", "fungal-followup"), default="initial")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "Review output must be new")
    result = inspect(args.timing.resolve(), args.bundle.resolve(), args.repository.resolve(), args.candidate, args.population)
    compare.write(args.output, result)
    print(json.dumps({"status": result["status"], "groups": [dict(case=row["case"],
                     speedups=row["speedups"], p99=row["median_p99_candidate_over_control"])
                     for row in result["groups"]]}, indent=2))


if __name__ == "__main__":
    main()
