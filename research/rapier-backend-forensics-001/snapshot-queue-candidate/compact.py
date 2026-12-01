#!/usr/bin/env python3
"""Retain every causal pair and boundary outcome without copying full probe logs."""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--receipt", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--artifact-receipt", type=Path)
    parser.add_argument("--provenance", type=Path)
    args = parser.parse_args()
    raw = json.loads(args.receipt.read_text())
    if raw["state"] != "complete":
        raise ValueError("Use a completed runtime receipt; preparation is not execution evidence")
    fields = ["schema", "mission", "date_utc", "platform", "rustc", "scope", "profile",
        "fixture_source_commit", "fixture_source_sha256", "supplementary_source_sha256",
        "candidate_manifest_sha256", "runner_sha256", "source_audits", "candidate_lock_changes",
        "all_processes_completed", "all_required_preconditions_pass",
        "all_original_observations_unchanged", "all_candidate_continuations_match", "zero_dt_crossing"]
    result = {key:raw[key] for key in fields}
    result.update(receipt_sha256=sha(args.receipt), receipt_bytes=args.receipt.stat().st_size,
                  compactor_sha256=sha(Path(__file__)), process_count=len(raw["processes"]),
                  failed_processes={k:v for k,v in raw["processes"].items() if v["returncode"] != 0})
    if args.artifact_receipt:
        result["artifact_custody"] = json.loads(args.artifact_receipt.read_text())
    if args.provenance:
        result["hosted_provenance"] = json.loads(args.provenance.read_text())
    result["variants"] = {label:{"lock_sha256":data["lock_sha256"], "binaries":data["binaries"]}
                          for label,data in raw["variants"].items()}
    result["case_columns"] = ["variant", "rapier", "case", "capture_boundary", "preconditions_pass",
        "initial_observations_equal", "initial_serialized_bytes_equal", "snapshot_bytes", "steps",
        "raw_first_body_difference", "raw_first_serialized_difference", "raw_first_partition_difference",
        "raw_first_query_difference", "raw_first_different_components", "report_sha256"]
    rows = []
    old_limitations = []
    counts = Counter()
    for label,data in raw["variants"].items():
        for case in data["cases"]:
            diff = case["raw_restore"]
            rows.append([label,case["rapier"],case["case"],case["capture_boundary"],
                case["required_preconditions_pass"],case["initial_observations_equal"],
                case["initial_serialized_bytes_equal"],case["snapshot_bytes"],diff["steps"],
                diff["first_body_difference_step"],diff["first_serialized_difference_step"],
                diff["first_island_partition_difference_step"],diff["first_query_difference_step"],
                diff["first_different_components"],case["report_sha256"]])
            key = (label,case["rapier"],case["capture_boundary"])
            counts[key+("cases",)] += 1
            if diff["first_body_difference_step"] is not None:
                counts[key+("body_divergences",)] += 1
            if diff["first_serialized_difference_step"] is not None:
                counts[key+("serialized_divergences",)] += 1
            expected = case["final_partition_expectations"]["original"]
            if expected["a_b_matches"] is False or expected["a_c_matches"] is False:
                old_limitations.append({"variant":label,"rapier":case["rapier"],"case":case["case"],
                    "boundary":case["capture_boundary"],"original_partition_expectations":expected})
    result["case_rows"] = rows
    result["case_count"] = len(rows)
    result["counts"] = [{"variant":variant,"rapier":version,"boundary":boundary,
        **{kind:counts[(variant,version,boundary,kind)] for kind in
           ("cases","body_divergences","serialized_divergences")}}
        for variant,version,boundary in sorted({key[:3] for key in counts})]
    result["paired_cases"] = raw["paired_cases"]
    result["original_partition_expectation_mismatches"] = old_limitations
    result["interpretation"] = (
        "Null difference means equality within 120 recorded continuation steps, not a universal guarantee. "
        "Stock/candidate original-world equality compares the exported before-edit and final observations, "
        "not every intermediate cross-variant frame. Preserving the old core's existing enabled-joint "
        "limitation is exact continuation of that limitation, not a connectivity repair. "
        "The queue candidate changes opaque snapshot layout. The two stock zero-time controls use fixed "
        "bodies only and are separate from the queue candidate.")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({"case_count":len(rows), "counts":result["counts"],
                      "all_candidate_continuations_match":result["all_candidate_continuations_match"]}))


if __name__ == "__main__":
    main()
