#!/usr/bin/env python3
"""Audit retained application observations without rewriting original results."""
from __future__ import annotations
import argparse
import datetime as dt
import gzip
import hashlib
import json
import math
from pathlib import Path


def inspect(path: Path) -> dict:
    raw = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
    result = json.loads(raw)
    metadata_path = path.with_name("metadata.json")
    if not metadata_path.exists():
        metadata_path = path.with_name("launch.json")
    metadata = json.loads(metadata_path.read_text())
    checks = {}
    digest = hashlib.sha256(raw).hexdigest()
    checks["original_result_sha256"] = digest == metadata.get("result_sha256")
    checks["recorded_assertions_passed"] = not result.get("failures", [])
    checks["native_owner_joined"] = result.get("worker_joined") is True
    diagnostic_paths = [path.with_name(name) for name in
                        ("process.log", "process.log.gz", "research-stdout.txt", "research-stderr.txt")]
    diagnostics = ""
    for log in diagnostic_paths:
        if log.exists():
            data = gzip.decompress(log.read_bytes()) if log.suffix == ".gz" else log.read_bytes()
            diagnostics += data.decode("utf-8", errors="replace")
    error_lines = [line for line in diagnostics.splitlines() if "SCRIPT ERROR:" in line or "ERROR:" in line]
    checks["no_runtime_error_diagnostics"] = not error_lines
    if result.get("config", {}).get("terrain_edit"):
        terrain = result.get("terrain_edit", {})
        checks["requested_terrain_procedure_complete"] = all(key in terrain for key in
            ("loaded_body", "reload_spawn_error_pixels", "new_epoch", "post_edit_steps"))
    rows = result.get("steps", [])
    physical = result.get("measurement_clock") == "physical_steps"
    if physical:
        stride = int(result.get("config", {}).get("trace_stride", 1))
        actual = int(result.get("actual_physical_steps", len(rows)))
        checks["requested_completed_steps"] = actual == int(result.get("config", {}).get("measurement_steps", actual))
        checks["retained_row_count"] = len(rows) == math.ceil(actual / stride)
        if stride == 1:
            for key in ("step", "manual_steps", "native_tick"):
                relevant = [r[key] for r in rows if key in r]
                if relevant:
                    checks[key + "_consecutive"] = all(b == a + 1 for a, b in zip(relevant, relevant[1:]))
        elif rows:
            end = int(result.get("pause_receipt", {}).get("window_end_step", rows[-1]["step"]))
            expected = list(range(end - actual + stride, end + 1, stride))
            if not expected or expected[-1] != end: expected.append(end)
            checks["sparse_step_offsets_and_terminal"] = [r["step"] for r in rows] == expected
            for key in ("manual_steps", "native_tick"):
                if all(key in r for r in rows):
                    checks[key + "_matches_observed_step_deltas"] = all(
                        b[key]-a[key] == b["step"]-a["step"] for a,b in zip(rows, rows[1:]))
        values = [v for row in rows for b in row.get("body_states", []) for v in b.get("state", [])]
        if values:
            checks["observed_body_state_finite"] = all(math.isfinite(v) for v in values)
        lifecycle = result.get("lifecycle", {})
        for before, after in (("manual_before", "manual_after_step"),
                              ("physical_tick_before", "physical_tick_after")):
            if before in lifecycle:
                checks[after + "_exactly_one"] = lifecycle[after] == lifecycle[before] + 1
        if "native_before" in lifecycle:
            before, after = lifecycle["native_before"], lifecycle["native_after"]
            checks["acknowledged_native_step_exactly_one"] = after["native_tick"] == before["native_tick"] + 1
            checks["native_step_serial_exactly_one"] = after["workbench_step_serial"] == before["workbench_step_serial"] + 1
            if "requested_step_serial" in lifecycle:
                checks["exact_requested_native_step_serial"] = after["workbench_step_serial"] == lifecycle["requested_step_serial"]
            if "epoch" in before and "epoch" in after:
                checks["public_step_same_owner_epoch"] = before["epoch"] == after["epoch"]
    if "response_totals" in result and result.get("config", {}).get("detailed", True):
        totals = result["response_totals"]
        checks["all_completed_batches_associated"] = totals.get("associated_batches") == result.get("actual_physical_steps") \
            and totals.get("unassociated_batches") == 0
        if totals.get("refusals") == 0:
            checks["all_matched_body_action_ages_accounted"] = sum(totals.get("age_histogram", {}).values()) == totals.get("body_actions")
    if result.get("config", {}).get("longitudinal_cycles", 0):
        long = result.get("longitudinal", {})
        cycles = long.get("cycles", [])
        checks["requested_reset_cycles_complete"] = long.get("completed") is True \
            and len(cycles) == result["config"]["longitudinal_cycles"]
        checks["cycle_step_counts"] = bool(cycles) and all(c.get("actual_physical_steps") == result["config"]["cycle_measurement_steps"] for c in cycles)
        checks["fresh_reset_epochs"] = bool(cycles) and all(c["after_world"]["native"]["epoch"] > c["before_world"]["native"]["epoch"] for c in cycles)
        checks["cycle_exact_public_steps"] = bool(cycles) and all(
            c["lifecycle"]["manual_after_step"] == c["lifecycle"]["manual_before"]+1 \
            and c["lifecycle"]["native_after"]["native_tick"] == c["lifecycle"]["native_before"]["native_tick"]+1 \
            and c["lifecycle"]["native_after"]["epoch"] == c["lifecycle"]["native_before"]["epoch"] \
            and c["lifecycle"]["native_after"]["workbench_step_serial"] == c["lifecycle"]["requested_step_serial"] for c in cycles)
    for name in ("step-journal.jsonl", "process-monitor.jsonl", "progress.json"):
        if name+"_sha256" in metadata:
            file = path.with_name(name)
            data = file.read_bytes() if file.exists() else gzip.decompress(path.with_name(name+".gz").read_bytes())
            checks[name+"_original_sha256"] = hashlib.sha256(data).hexdigest() == metadata[name+"_sha256"]
    associations = [r["native_response"].get("associated_with_observed_snapshot")
                    for r in rows if "native_response" in r]
    if any(x is not None for x in associations):
        checks["observed_response_identity_association"] = all(x is True for x in associations)
    return {"path": str(path), "fixture_id": result.get("config", {}).get("fixture_id"),
            "original_sha256": digest, "metadata_path": str(metadata_path),
            "checks": checks, "passed": all(checks.values()), "runtime_error_lines": error_lines,
            "response_association_scope": "explicitly observed" if any(x is not None for x in associations)
            else "not present in this apparatus revision; no inferred association",
            "scope": "Post-hoc audit of original recorded fields, not a rerun or a stronger original instrument."}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, action="append", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    files = sorted({p for root in args.root for pattern in ("result.json", "result.json.gz")
                    for p in root.rglob(pattern)})
    records = [inspect(p) for p in files]
    # A killed process can leave a valid journal and metadata but no final result.
    # Do not silently omit that attempted experiment from a directory-level audit.
    incomplete = []
    for root in args.root:
        for pattern in ("metadata.json", "launch.json"):
            for path in sorted(root.rglob(pattern)):
                metadata = json.loads(path.read_text())
                if metadata.get("schema") not in ("rr002-process-v2", "rr002-windows-owner-run-v1"):
                    continue
                if any(path.with_name(name).exists() for name in ("result.json", "result.json.gz")):
                    continue
                incomplete.append({"path": str(path), "schema": metadata["schema"],
                                   "exit_code": metadata.get("exit_code"),
                                   "timed_out": metadata.get("timed_out"),
                                   "reason": "Attempted process has no final result; partial evidence is not completion."})
    report = {"schema": "rr002-application-evidence-audit-v1",
              "observed_at_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
              "runs": records, "incomplete_process_records": incomplete,
              "passed": bool(records) and not incomplete and all(r["passed"] for r in records)}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"passed": report["passed"], "runs": len(records), "incomplete_processes": len(incomplete),
                      "failed": [{"path": r["path"], "checks": r["checks"]} for r in records if not r["passed"]]}))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
