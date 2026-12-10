#!/usr/bin/env python3
"""Tabulate corrected, fully replayed Step boundaries; this adds no admission."""
import argparse
import csv
import hashlib
import json
from pathlib import Path


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--headless", type=Path, required=True)
    parser.add_argument("--angle", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    rows, cohorts = [], []
    for display, path in (("headless", args.headless), ("angle", args.angle)):
        document = json.loads(path.read_bytes())
        if document["status"] != "CORRECTED_REPLAY_PASSED" or document["original_status"] != "failed":
            raise ValueError("This summary requires the explicit known-refusal replay addendum")
        comparison = document["corrected_comparison"]
        if document["graphical"] is not (display == "angle") or comparison["actual_steps"] != 512:
            raise ValueError("Unexpected actual Step population/display")
        cohort = {"display": display, "addendum_sha256": sha(path), "artifact": document["artifact"],
            "actual_steps": comparison["actual_steps"], "actual_work_identity_sha256": comparison["actual_work_identity_sha256"],
            "process_class_and_boost": comparison["process_class_and_boost"], "executions": []}
        for order, execution in enumerate(comparison["executions"]):
            readback = execution["readback"]
            assignment = "reference" if order in (0, 3) else "candidate"
            cohort["executions"].append({"order": order, "assignment": assignment,
                "execution_id": readback["execution_id"], "shutdown_usec": readback["shutdown_usec"]})
            for phase in readback["phases"]:
                row = {"display": display, "order": order, "assignment": assignment,
                    "fixture": phase["fixture"], "steps": phase["actual_steps"],
                    "phase_ms": phase["measured_phase_ms"],
                    "outside_request_windows_ms": phase["phase_outside_request_windows_ms"],
                    "summed_request_to_ack_upper_ms": phase["summed_request_to_ack_upper_ms"],
                    "owner_cpu_ms_between_hashes": phase["owner_cpu_accounting"]["milliseconds"],
                    "candidate_wait_calls": phase["candidate_inner_wait_calls"]}
                for name, distribution in phase["timing"].items():
                    for quantile, value in distribution.items():
                        row[name + "_" + quantile] = value
                for quantile, value in phase["frame_time_ms"].items():
                    row["frame_ms_" + quantile] = value
                rows.append(row)
        cohorts.append(cohort)
    result = {"schema": "cybersand.006b.step-policy-boundary-summary.v1", "cohorts": cohorts,
        "actual_steps": sum(c["actual_steps"] for c in cohorts), "rows": rows,
        "original_collectors_failed_due_to_known_boolean_refusal": True,
        "per_request_ack_values_are_observed_upper_bounds": True,
        "phase_and_frame_intervals_include_image_hash_observer_work": True,
        "upload_values_bracket_original_main_upload_texture_patches": True,
        "gpu_execution_or_kernel_timer_attribution": False, "production_selection": False,
        "summary_script_sha256": sha(Path(__file__))}
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "step-policy-boundaries.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    keys = list(dict.fromkeys(key for row in rows for key in row))
    with (args.output / "step-policy-boundaries.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=keys, lineterminator="\n")
        writer.writeheader(); writer.writerows(rows)
    print(json.dumps({"actual_steps": result["actual_steps"], "rows": len(rows), "output": str(args.output)}))


if __name__ == "__main__":
    main()
