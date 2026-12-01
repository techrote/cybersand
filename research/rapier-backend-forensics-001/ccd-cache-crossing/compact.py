#!/usr/bin/env python3
"""Retain the six CCD controls and all measured bit-level trajectory rows."""
import argparse
import hashlib
import json
from pathlib import Path


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--receipt",type=Path,required=True)
    parser.add_argument("--queue-receipt",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--artifact-receipt",type=Path)
    parser.add_argument("--provenance",type=Path)
    args = parser.parse_args()
    raw = json.loads(args.receipt.read_text())
    queue = json.loads(args.queue_receipt.read_text())
    if raw["queue_receipt_sha256"] != sha(args.queue_receipt):
        raise ValueError("Base queue receipt identity mismatch")
    fields = ["schema","mission","date_utc","platform","source_sha256","base_manifest_sha256",
        "queue_receipt_sha256","stock_dependency_lock_sha256","rustc","profile","scope",
        "processes","binaries","all_processes_completed","comparison"]
    result = {key:raw[key] for key in fields}
    result.update(receipt_sha256=sha(args.receipt),compactor_sha256=sha(Path(__file__)),
        queue_candidate_patches_used=False,
        stock_published_core_origins={version:{key:audit[key] for key in
            ("archive_sha256","archive_bytes","published_vcs_metadata","source_files_compared")}
            for version,audit in queue["source_audits"].items()})
    if args.artifact_receipt:
        result["artifact_custody"] = json.loads(args.artifact_receipt.read_text())
    if args.provenance:
        result["hosted_provenance"] = json.loads(args.provenance.read_text())
    result["controls"] = []
    result["row_columns"] = ["core","mode","step","original_position_bits","original_velocity_bits",
        "restored_position_bits","restored_velocity_bits","live_cache_clone_position_bits",
        "live_cache_clone_velocity_bits","restore_observations_equal","restore_serialized_equal",
        "live_cache_clone_observations_equal","live_cache_clone_serialized_equal"]
    result["rows"] = []
    for version,data in raw["observations"].items():
        for case in data["report"]["cases"]:
            result["controls"].append({"core":data["report"]["version"],"mode":case["mode"],
                "report_sha256":data["sha256"],"after_cache_warmup":case["after_cache_warmup"],
                "capture_observation":case["capture_observation"],
                "initial_observations_equal":case["initial_observations_equal"],
                "initial_serialized_equal":case["initial_serialized_equal"],
                "snapshot_bytes":case["snapshot_bytes"],
                "first_step":case["rows"][0],"final_step":case["rows"][-1]})
            for row in case["rows"]:
                a,b,c = (row[key] for key in ("original","restored","restored_with_live_ccd"))
                result["rows"].append([data["report"]["version"],case["mode"],row["step"],
                    a["ball_position_bits"],a["ball_velocity_bits"],b["ball_position_bits"],b["ball_velocity_bits"],
                    c["ball_position_bits"],c["ball_velocity_bits"],row["original_matches_restore_observations"],
                    row["original_matches_restore_serialized"],row["original_matches_live_ccd_restore_observations"],
                    row["original_matches_live_ccd_restore_serialized"]])
    result["hypothesis_matches_recorded_comparisons"] = len(raw["comparison"]) == 6 and all(
        row["first_restore_observation_difference"] == (1 if row["version"]=="035" and
            row["mode"]=="moved_with_ccd_disabled" else None)
        and row["first_restore_serialized_difference"] == (1 if row["version"]=="035" and
            row["mode"]=="moved_with_ccd_disabled" else None)
        and row["live_ccd_clone_observations_always_match"] and row["live_ccd_clone_serialized_always_match"]
        for row in raw["comparison"])
    result["interpretation"] = (
        "The comparison concerns these two-body scenes and six continuation steps. An original/restore "
        "difference can reflect reconstructing a stale old cache into a valid fresh cache; it must not be "
        "called a failure to preserve authoritative body definitions. The live-CCDSolver clone control "
        "isolates this workspace from other state reconstructed by serde. No production capture guarantee, "
        "save format, scheduler fix or performance result is inferred.")
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({"controls":len(result["controls"]),"trajectory_rows":len(result["rows"]),
                      "hypothesis_matches":result["hypothesis_matches_recorded_comparisons"]}))


if __name__ == "__main__":
    main()
