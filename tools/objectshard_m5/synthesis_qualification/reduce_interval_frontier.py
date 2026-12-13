"""Independent reader for optional successful interval serialization.

Validates full default observations, exact bounded success accounting and
complete adverse receipts from actual native/selected-backend execution.
"""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from canonical import require

MARKER = "M5_INTERVAL_FRONTIER_RESULT "
ACCOUNTING = ("generation", "interval_id", "completed_segments",
              "native_completed_segments", "consumed_delta", "native_consumed_delta")
FAILURES = ("unconsumed-cancel", "stale-generation", "consumed-partial",
            "native-only-partial", "invalid-payload", "retired-payload", "completed-boundary")


def close(actual, expected):
    return math.isfinite(actual) and abs(actual - expected) <= 1e-12


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("checks") == 621, "Actual interval-frontier population changed or failed")
    rows = report["records"]
    require(isinstance(rows, list) and len(rows) == 55, "Wrong actual observation population")
    frontiers = [r for r in rows if r["case"] == "native-frontier"]
    segments = [r for r in rows if r["case"] == "segment"]
    failed = [r for r in rows if r["case"] == "failure"]
    complete = [r for r in rows if r["case"] == "completed"]
    require(len(frontiers) == 26 and len(segments) == 21 and len(complete) == 1 and
            [r["label"] for r in failed] == list(FAILURES), "Missing native, completed or adverse frontier")
    for row in frontiers:
        full = row["full"]
        require("readback" in full and full == row["full_after_mutation"],
                "Full native observation missing or mutated")
        expected = copy.deepcopy(full)
        if full["phase"] not in ("held", "partial_retired", "retired"):
            expected.pop("readback")
            expected["observation_scope"] = "native-interval-frontier"
        require(row["bounded"] == expected, "Bounded frontier changed more than readback serialization")
    ordinal = 0
    for interval, count in enumerate((1, 4, 16), 1):
        for segment in range(count):
            row = segments[ordinal]
            ordinal += 1
            status, response, native = row["status"], row["response"], row["native"]
            require(row["full"] is (segment % 2 == 1) and row["step"] == ordinal and
                    row["tick"] == interval and row["census"] == 302,
                    "Wrong full/bounded population, actual clock or complete mixed census")
            require(status == row["status_after_mutation"] and
                    status["interval_id"] == interval and status["completed_segments"] ==
                    status["native_completed_segments"] == segment + 1 and
                    close(status["consumed_delta"], (segment + 1) / (60 * count)) and
                    close(status["native_consumed_delta"], status["consumed_delta"]),
                    "Completed owner/native duration differs or public mutation leaked")
            require(native["readback"]["active_bodies"] == len(native["readback"]["cohort"]) == 16 and
                    native["physics_step"] == ordinal and native["completed_segments"] == segment + 1 and
                    native["native_tick"] == row["tick"], "Actual native completion/cohort differs")
            if row["full"]:
                require("observation" in response and response["status"] == status and
                        response["native_receipt"] == status["last_native_receipt"] and
                        "readback" in response["native_receipt"], "Default complete public response changed")
            else:
                expected = {"accepted": True, "reason": "segment_completed",
                            "observation_scope": "completed-segment-frontier"}
                expected.update((key, status[key]) for key in ACCOUNTING)
                require(response == expected, "Explicit bounded success accounting differs")
    require(complete[0] == {"case": "completed", "bounded_segments": 11, "full_segments": 10,
            "native_intervals": 3, "mechanical_segments": 21, "before_census": 302, "after_census": 302},
            "Wrong complete mixed workload")
    for row in failed:
        label, result, status = row["label"], row["result"], row["status"]
        consumed = 4 if label == "completed-boundary" else 1 if label in ("consumed-partial", "invalid-payload", "retired-payload") else 0
        native_consumed = 4 if label == "completed-boundary" else 1 if label == "consumed-partial" else 0
        require(result["accepted"] is False and result["status"] == status == row["status_after_mutation"] and
                row["step"] == consumed and row["tick"] == (1 if label == "completed-boundary" else 0) and
                close(status["consumed_delta"], consumed / 240) and
                close(status["native_consumed_delta"], native_consumed / 240),
                "Refusal lost complete custody or invented/discarded consumed time")
        require(result["partial"] is (status["phase"] != "idle" and
                (status["consumed_delta"] > 0 or status["native_effects_committed"])),
                "Partial material or mechanical progress not explicit")
        require(result["native_binding_current"] is (label not in ("stale-generation", "retired-payload")),
                "Changed or retired native binding was misrepresented")
        if label == "retired-payload":
            require(result["native_custody_available"] is False and
                    "readback" in status["native_retirement"],
                    "Released binding needs explicit unavailability and retained retirement evidence")
        else:
            require(result["native_custody_available"] is True and
                    result["native_custody"] == row["native"] and "readback" in result["native_custody"],
                    "Live refused request lacks fresh complete native custody")
    return {"result": "PASS", "checks": 621, "native_frontiers": 26,
            "bounded_completed_segments": 11, "default_full_segments": 10,
            "adverse_cases": list(FAILURES), "full_default_and_adverse_custody": "PASS",
            "scalar_frontier_exactness": "PASS", "actual_mixed_material_census": 302,
            "physical_equivalence": "NOT_CLAIMED",
            "runtime_attribution": "REQUIRES_SOURCE_MATCHED_BUILD_AND_EXECUTION"}


def adverse_controls(report):
    mutations = [
        lambda r: r.update(checks=620),
        lambda r: r["records"].pop(),
        lambda r: r["records"][0]["bounded"].update(native_tick=999),
        lambda r: r["records"][0]["full_after_mutation"]["readback"]["cohort"][0].update(x=999),
        lambda r: next(x for x in r["records"] if x["case"] == "segment")["response"].update(consumed_delta=0),
        lambda r: next(x for x in r["records"] if x["case"] == "segment" and x["full"])["response"].pop("native_receipt"),
        lambda r: next(x for x in r["records"] if x["case"] == "completed").update(after_census=293),
        lambda r: next(x for x in r["records"] if x.get("label") == "stale-generation")["result"].update(native_binding_current=True),
        lambda r: next(x for x in r["records"] if x.get("label") == "consumed-partial" and x["case"] == "failure")["result"].update(partial=False),
        lambda r: next(x for x in r["records"] if x.get("label") == "native-only-partial" and x["case"] == "failure")["result"]["native_custody"].pop("readback"),
        lambda r: next(x for x in r["records"] if x.get("label") == "invalid-payload")["status"].update(native_consumed_delta=1/240),
        lambda r: next(x for x in r["records"] if x.get("label") == "retired-payload")["result"].update(native_custody_available=True),
        lambda r: next(x for x in r["records"] if x.get("label") == "completed-boundary")["result"].update(partial=True),
    ]
    for mutation in mutations:
        altered = copy.deepcopy(report)
        mutation(altered)
        try:
            reduce_report(altered)
        except (AssertionError, ValueError, KeyError, TypeError):
            continue
        raise AssertionError("Corrupted interval-frontier evidence was accepted")
    return len(mutations)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    matches = [line[len(MARKER):] for line in args.log.read_text(encoding="utf-8-sig").splitlines()
               if line.startswith(MARKER)]
    require(len(matches) == 1, "Missing or duplicate actual-engine terminal")
    report = json.loads(matches[0])
    result = reduce_report(report)
    result["adverse_controls_refused"] = adverse_controls(report)
    encoded = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.write_text(encoded)
    print(encoded, end="")


if __name__ == "__main__":
    main()
