#!/usr/bin/env python3
"""Read original owner-only workload and correctness receipts independently."""
import argparse
from collections import Counter
import json
from pathlib import Path
import statistics
import run_owned_source_workloads as campaign

admission, matrix, original = campaign.admission, campaign.matrix, campaign.original


def readback(root, expected_summary):
    admission.require(admission.digest(root / "summary.json") == expected_summary, "Original summary digest differs")
    report = admission.strict_json(root / "summary.json")
    admission.require(report["schema"] == "cybersand.mechanical-005.owned-source-workloads.v1"
                      and report["complete"] and not report.get("error") and not any(report["source_drift"].values()),
                      "Incomplete source comparison")
    expected = {(name, "w%d-%s" % (case["workers"], case["id"]), repeat)
                for name in original.NAMES for case in report["profiles"] for repeat in range(report["repetitions"])}
    actual = [(row["configuration"], row["profile_key"], row["attempt"]) for row in report["rows"]]
    admission.require(len(actual) == len(expected) == report["expected_processes"] and set(actual) == expected,
                      "Missing, duplicated or unregistered process")
    checks, measured, elapsed_steps, traces, residuals = 0, 0, 0, {}, {}
    for row in report["rows"]:
        case = row["config"]
        directory = root / ("block-%02d-%s" % (row["block"], row["configuration"])) / ("w%d" % case["workers"])
        path = directory / ("%s-r%02d" % (case["id"], row["attempt"]))
        process = admission.strict_json(path / "attempt.json")
        admission.require(all(row.get(key) == value for key, value in process.items()), "Original process receipt changed")
        admission.require(admission.strict_json(path / "config.json") == case and case["backend"] == "owned", "Original configuration differs")
        result = original.inspect_attempt(directory, row)
        admission.require(result["failures"] == row["fixture_failures"]
                          and result["ok"] == (row["status"] == "pass"), "Original physical disposition changed")
        key = row["profile_key"]
        if key in traces:
            admission.require(result["observations"] == traces[key], "Original observation arrays differ")
        else:
            traces[key] = result["observations"]
        residuals.setdefault(key, {}).setdefault(row["configuration"], []).append(
            statistics.median(sample[1] - sample[7] for sample in result["timings"]))
        checks += result["checks"]
        measured += case["steps"]
        elapsed_steps += case["steps"] + case["warmup"]
    admission.require(original.compare(report["rows"], report["profiles"], report["repetitions"]) == report["pairs"],
                      "Original comparison metrics do not reproduce")
    correctness_checks, counters = 0, Counter()
    plan = {label: (entry, marker, owned) for label, entry, marker, owned in report.get("regression_plan", [])}
    expected_regressions = {(name, label) for name in original.NAMES for label in plan}
    regressions = report.get("regression_rows", [])
    admission.require(len(regressions) == len(expected_regressions)
                      and {(row["configuration"], row["label"]) for row in regressions} == expected_regressions,
                      "Correctness population incomplete")
    for row in regressions:
        entry, marker, owned = plan[row["label"]]
        path = root / ("regression-" + row["configuration"]) / (row["label"] + ".log")
        admission.require(admission.digest(path) == row["log_sha256"] and row["status"] == "pass"
                          and row["returncode"] == 0 and row["joined"] and not row["diagnostics"],
                          "Correctness process log or natural outcome differs")
        admission.require(campaign.application_cases.matches(row["command"], entry, owned), "Correctness entry or route changed")
        if marker:
            terminal = campaign.application.qualify.terminal_report(path.read_text(errors="replace"), marker)
            admission.require(terminal == row["terminal_report"] and not terminal.get("failures"), "Correctness terminal changed")
            counter = "checks" if "checks" in terminal else "assertions" if "assertions" in terminal else "unreported"
            counters[counter] += 1
            correctness_checks += terminal.get(counter, 0)
        else:
            counters["unreported"] += 1
    cost = {key: {"repeat_p50_us": groups,
                 "median_p50_us": {name: statistics.median(values) for name, values in groups.items()},
                 "candidate_reference_ratio": statistics.median(groups[original.NAMES[1]]) / statistics.median(groups[original.NAMES[0]])}
            for key, groups in residuals.items()}
    return {"schema": "cybersand.mechanical-005.owned-source-readback.v1", "execution_valid": True,
            "summary_sha256": expected_summary, "sources": report["sources"], "apparatus": report["apparatus"]["head"],
            "processes": len(actual), "physical_checks": checks, "measured_ticks": measured, "total_native_mechanical_steps": elapsed_steps,
            "correctness_processes": len(regressions), "correctness_reported_checks_and_assertions": correctness_checks,
            "correctness_counter_kinds": dict(counters), "literal_observation_arrays_exact": True,
            "bridge_minus_solver_scope": "Per-frame bridge_physics_us minus nested space_step_us; includes flush, host assertions and owner work",
            "bridge_minus_solver_cost": cost, "physical_owner_acceptance": False, "performance_equivalence_claim": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--campaign", type=Path, required=True)
    parser.add_argument("--expected-summary-sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    admission.require(not args.output.exists(), "Choose a fresh readback output")
    result = readback(args.campaign.resolve(), args.expected_summary_sha256)
    matrix.write(args.output, result)
    print(json.dumps({key: value for key, value in result.items() if key not in ("bridge_minus_solver_cost", "sources")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
