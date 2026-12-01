#!/usr/bin/env python3
"""Reduce a full runner receipt to a matrix while preserving its source identity."""
import argparse
import hashlib
import json
from pathlib import Path


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--receipt", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--source-commit")
    args = parser.parse_args()
    data = json.loads(args.receipt.read_text())
    columns = ["rapier", "case", "capture_boundary", "required_preconditions_pass",
        "initial_serialized_bytes_equal", "raw_first_body_step", "raw_first_island_step",
        "raw_first_query_step", "raw_first_serialized_step", "remarked_first_body_step",
        "remarked_first_island_step", "remarked_first_serialized_step"]
    rows, components, original_mismatches = [], [], []
    for case in data["cases"]:
        raw = case["raw_restore"]
        marked = case["restore_then_mark_existing_joints"]
        rows.append([case[k] for k in columns[:5]] + [raw[k] for k in
            ["first_body_difference_step", "first_island_partition_difference_step",
             "first_query_difference_step", "first_serialized_difference_step"]] + [marked[k] for k in
            ["first_body_difference_step", "first_island_partition_difference_step", "first_serialized_difference_step"]])
        if raw["first_serialized_difference_step"] is not None:
            components.append([case["rapier"], case["case"], case["capture_boundary"], raw["first_different_components"]])
        expected = case["final_partition_expectations"]["original"]
        if expected["a_b_matches"] is False or expected["a_c_matches"] is False:
            original_mismatches.append({"rapier":case["rapier"], "case":case["case"],
                "capture_boundary":case["capture_boundary"], "expectations":expected})
    result = {k:data[k] for k in ["schema", "mission", "date_utc", "platform", "rustc", "scope",
        "profile", "source_sha256", "packages", "dispatcher", "api", "all_processes_completed",
        "all_required_preconditions_pass", "interpretation"]}
    result.update({"receipt_sha256":sha(args.receipt), "receipt_bytes":args.receipt.stat().st_size,
        "source_commit":args.source_commit, "compactor_sha256":sha(Path(__file__)),
        "counts":{"processes":len(data["processes"]), "case_rows":len(rows),
            "pending_rows":sum(r[2]=="pending_edit" for r in rows),
            "completed_step_rows":sum(r[2]=="completed_step" for r in rows),
            "pending_raw_serialized_divergences":sum(r[2]=="pending_edit" and r[8] is not None for r in rows),
            "completed_step_raw_serialized_divergences":sum(r[2]=="completed_step" and r[8] is not None for r in rows)},
        "failed_processes":{name:p for name,p in data["processes"].items() if p["returncode"]!=0},
        "negative_component_columns":["rapier","case","capture_boundary","first_different_components"],
        "negative_components":components, "original_partition_expectation_mismatches":original_mismatches,
        "case_columns":columns})
    # Keep one complete matrix row per line rather than spreading each scalar over a line.
    prefix = json.dumps(result, indent=2).rstrip()[:-1].rstrip()
    text = prefix + ',\n  "case_rows": [\n' + ',\n'.join('    '+json.dumps(r) for r in rows) + '\n  ]\n}\n'
    json.loads(text)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(text)


if __name__ == "__main__":
    main()
