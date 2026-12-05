#!/usr/bin/env python3
"""Read retained current-source owned/legacy originals without executing Godot."""
from __future__ import annotations
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import run_owned_legacy as campaign

admission, matrix, original, inspect = campaign.admission, campaign.matrix, campaign.original, campaign.inspect


def readback(root, expected_source, expected_apparatus, expected_summary, expected_native, expected_backend):
    summary = root / "summary.json"
    admission.require(admission.digest(summary) == expected_summary, "Original campaign summary digest differs")
    report = admission.strict_json(summary)
    admission.require(report["schema"] == "cybersand.mechanical-005.owned-legacy-comparison.v1"
                      and report["complete"] is True and not report.get("error") and not report["source_drift"],
                      "Campaign incomplete or source changed")
    admission.require(report["source"]["head"] == expected_source
                      and report["apparatus"]["head"] == expected_apparatus,
                      "Campaign source or apparatus differs from requested checkpoint")
    admission.require(report["native"]["runtime_sha256"] == expected_native
                      and report["backend"]["runtime_sha256"] == expected_backend,
                      "Campaign selected runtime differs from requested identity")
    for relative, digest in report["apparatus"]["source_sha256"].items():
        admission.require(admission.digest(campaign.ROOT / relative) == digest, "Readback apparatus changed: " + relative)
    manifest = admission.strict_json(campaign.ROOT / campaign.MANIFEST)
    workers = sorted({case["workers"] for case in report["profiles"]})
    profiles = [dict(dict(manifest["defaults"], **case), workers=worker)
                for worker in workers for case in manifest["cases"]]
    admission.require(profiles == report["profiles"], "Original registered physical population changed")
    repetitions = report["repetitions"]
    expected = {(name, "w%d-%s" % (case["workers"], case["id"]), repeat)
                for name in campaign.NAMES for case in profiles for repeat in range(repetitions)}
    rows = report["rows"]
    actual = [(row["configuration"], row["profile_key"], row["attempt"]) for row in rows]
    admission.require(len(rows) == len(expected) == report["expected_processes"] and set(actual) == expected,
                      "Missing, duplicated or unregistered process")
    checks, measured_ticks, all_ticks, traces = 0, 0, 0, {}
    controls = []
    for row in rows:
        case = row["config"]
        admission.require(bool(re.fullmatch(r"[a-z0-9_]+", case["id"])), "Unsafe or malformed original case path")
        directory = root / ("block-%02d-%s" % (row["block"], row["configuration"])) / ("w%d" % case["workers"])
        path = directory / ("%s-r%02d" % (case["id"], row["attempt"]))
        receipt = admission.strict_json(path / "attempt.json")
        admission.require(all(row.get(key) == value for key, value in receipt.items()), "Original process receipt changed")
        admission.require(admission.strict_json(path / "config.json") == case
                          and case["backend"] == row["configuration"].removeprefix("current-"),
                          "Original route or configuration changed")
        result = original.inspect_attempt(directory, row)
        admission.require(result["failures"] == row["fixture_failures"]
                          and (result["ok"] is True) == (row["status"] == "pass"), "Physical result was relabelled")
        if not controls and row["status"] == "pass":
            controls = campaign.reader_controls(result, row, (path / "stdout.txt").read_text(errors="replace"),
                                                (path / "stderr.txt").read_text(errors="replace"))
        if row["profile_key"] in traces:
            admission.require(traces[row["profile_key"]] == result["observations"], "Original physical observations differ")
        else:
            traces[row["profile_key"]] = result["observations"]
        checks += result["checks"]
        measured_ticks += case["steps"]
        all_ticks += case["warmup"] + case["steps"]
    admission.require(controls == report["reader_controls"], "Reader corruption-control receipt changed")
    pairs = campaign.compare(rows, profiles, repetitions)
    admission.require(pairs == report["pairs"], "Comparison differs from original measurement recomputation")
    ratios = {key: pair["semantic_throughput_ratio"] for key, pair in pairs.items() if pair["timing_comparable"]}
    aggregate = {"admitted_profiles": len(ratios), "profile_ratio_distribution": inspect.distribution(list(ratios.values())),
                 "minimum_profile": min(ratios, key=ratios.get), "minimum_ratio": min(ratios.values()),
                 "profiles_below_0_95": {key: value for key, value in ratios.items() if value < .95}}
    admission.require(aggregate == report["aggregate"], "Aggregate claim differs from original measurements")
    return {"schema": "cybersand.mechanical-005.owned-legacy-readback.v1", "execution_valid": True,
            "source": expected_source, "apparatus_source": expected_apparatus, "summary_sha256": expected_summary,
            "processes": len(rows), "reported_physical_checks": checks, "measured_ticks": measured_ticks,
            "all_native_ticks": all_ticks, "all_mechanical_steps": all_ticks,
            "physical_counts": dict(Counter(row["status"] for row in rows)),
            "all_original_observations_exact": True, "reader_controls": controls, "aggregate": aggregate,
            "physical_owner_acceptance": False, "performance_equivalence_claim": False, "disposition": "Draft/HOLD"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--campaign", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-apparatus", required=True)
    parser.add_argument("--expected-summary-sha256", required=True)
    parser.add_argument("--expected-native-sha256", required=True)
    parser.add_argument("--expected-backend-sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    admission.require(not args.output.exists(), "Choose a fresh readback output")
    result = readback(args.campaign.resolve(), args.expected_source, args.expected_apparatus,
                      args.expected_summary_sha256, args.expected_native_sha256, args.expected_backend_sha256)
    matrix.write(args.output, result)
    print(json.dumps({key: result[key] for key in ("execution_valid", "processes", "reported_physical_checks", "aggregate")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
