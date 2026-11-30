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
        if stride == 1:
            for key in ("step", "manual_steps", "native_tick"):
                relevant = [r[key] for r in rows if key in r]
                if relevant:
                    checks[key + "_consecutive"] = all(b == a + 1 for a, b in zip(relevant, relevant[1:]))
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
    report = {"schema": "rr002-application-evidence-audit-v1",
              "observed_at_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
              "runs": records, "passed": bool(records) and all(r["passed"] for r in records)}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"passed": report["passed"], "runs": len(records),
                      "failed": [{"path": r["path"], "checks": r["checks"]} for r in records if not r["passed"]]}))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
