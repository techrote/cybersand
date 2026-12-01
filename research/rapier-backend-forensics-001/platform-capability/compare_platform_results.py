#!/usr/bin/env python3
"""Compare completed native platform specimens only after checking their identities.

This does not execute physics and does not promote a raw-core trace comparison
to Godot, browser, coupled-simulation or universal determinism qualification.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import math
from pathlib import Path
import struct


PHYSICS_INPUTS = ("Cargo.toml", "Cargo.lock", "src/lib.rs", "src/main.rs")
PROFILE_NAMES = ("deterministic", "parallel_deterministic")


def compiler_identity(report: dict) -> dict:
    lines = report.get("rustc_version", "").splitlines()
    fields = {}
    for line in lines:
        if ": " in line:
            key, value = line.split(": ", 1)
            fields[key] = value
    return {key: fields.get(key) for key in ("release", "commit-hash", "LLVM version")}


def native_prefix(report: dict) -> str | None:
    prefixes = [prefix for prefix in ("linux", "windows")
                if prefix + "_deterministic_threads0_repeat0" in report.get("runs", {})]
    return prefixes[0] if len(prefixes) == 1 else None


def build_identity(report: dict, prefix: str | None, profile: str) -> dict | None:
    label = f"{prefix}_{profile}_build"
    commands = [item for item in report.get("commands", []) if item["label"] == label]
    if not commands:
        return None
    item = commands[-1]
    if item.get("exit_code") != 0:
        return None
    return {key: item.get(key) for key in ("argv", "rustflags", "profile_overrides")}


def native_records(report: dict, prefix: str | None) -> dict:
    result = {}
    for profile, counts in (("deterministic", (0,)), ("parallel_deterministic", (1, 2, 4))):
        for threads in counts:
            for repeat in range(2):
                name = f"{profile}_threads{threads}_repeat{repeat}"
                result[name] = report.get("runs", {}).get(f"{prefix}_{name}")
    return result


def valid_record(record: dict | None, ticks: int) -> bool:
    return bool(record and record.get("dynamic_bodies") == 128
                and record.get("ticks") == ticks
                and record.get("query_hits") == ticks
                and record.get("finite_values") == 1
                and isinstance(record.get("digest"), str)
                and len(record["digest"]) == 16)


def read_trace(directory: Path, record: dict) -> tuple[dict | None, str | None]:
    receipt = record.get("trace_receipt", {})
    name = receipt.get("file", "")
    if not name or Path(name).name != name or "/" in name or "\\" in name:
        return None, "Missing or invalid trace artifact basename"
    try:
        data = (directory / name).read_bytes()
        if hashlib.sha256(data).hexdigest() != receipt.get("sha256"):
            return None, "Trace artifact SHA-256 does not match receipt"
        value = json.loads(data)
        fields, rows = value.get("fields", []), value.get("rows", [])
        if (value.get("schema") != "rapier-platform-step-trace/v1"
                or len(fields) != 16 or len(rows) != record.get("ticks")
                or not all(isinstance(row, list) and len(row) == len(fields) for row in rows)):
            return None, "Trace shape does not match declared schema/tick count"
        return value, None
    except (OSError, ValueError, TypeError) as error:
        return None, str(error)


def compare_trace(left: dict, right: dict) -> dict:
    if left["fields"] != right["fields"] or len(left["rows"]) != len(right["rows"]):
        return {"equal": False, "schema_or_length_mismatch": True}
    for tick, (a, b) in enumerate(zip(left["rows"], right["rows"])):
        if a == b:
            continue
        fields = {name: {"reference_u32": av, "candidate_u32": bv}
                  for name, av, bv in zip(left["fields"], a, b) if av != bv}
        for name, values in fields.items():
            if name.startswith("body0_") or name == "query_toi_bits":
                for side in ("reference", "candidate"):
                    bits = values[side + "_u32"]
                    value = struct.unpack("<f", struct.pack("<I", bits))[0]
                    values[side + "_f32"] = value if math.isfinite(value) else str(value)
        return {"equal": False, "first_differing_tick_zero_based": tick,
                "first_differing_fields": fields}
    return {"equal": True, "ticks_compared": len(left["rows"])}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("results", nargs="+", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--artifact-dirs", nargs="+", type=Path,
                        help="Matching artifact directories, in the same order as result files")
    args = parser.parse_args()
    if len(args.results) < 2:
        raise SystemExit("At least two independently produced result files are required")
    if args.artifact_dirs and len(args.artifact_dirs) != len(args.results):
        raise SystemExit("Provide one artifact directory for each result file")
    reports = [json.loads(path.read_text(encoding="utf-8")) for path in args.results]
    inputs = []
    for path, report in zip(args.results, reports):
        prefix = native_prefix(report)
        inputs.append({
            "path": str(path), "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "schema": report.get("schema"), "host": report.get("host"),
            "campaign_verdict": report.get("verdict"), "ticks": report.get("ticks"),
            "native_prefix": prefix, "compiler": compiler_identity(report),
            "physics_inputs": {name: report.get("source_sha256", {}).get(name)
                               for name in PHYSICS_INPUTS},
            "native_build_profiles": {name: build_identity(report, prefix, name)
                                      for name in PROFILE_NAMES},
        })
    reference = inputs[0]
    identity_checks = {
        "expected_schema": all(item["schema"] == "cybersand-rapier-backend-platform-probe/v1"
                               for item in inputs),
        "different_native_hosts_present": {item["native_prefix"] for item in inputs}
                                          == {"linux", "windows"},
        "complete_identical_physics_inputs": all(
            all(item["physics_inputs"].values())
            and item["physics_inputs"] == reference["physics_inputs"] for item in inputs),
        "complete_identical_compiler": all(
            all(item["compiler"].values()) and item["compiler"] == reference["compiler"]
            for item in inputs),
        "complete_identical_native_profiles": all(
            all(item["native_build_profiles"].values())
            and item["native_build_profiles"] == reference["native_build_profiles"]
            for item in inputs),
        "same_tick_count": bool(reference["ticks"] and all(
            item["ticks"] == reference["ticks"] for item in inputs)),
    }
    all_records = [native_records(report, item["native_prefix"])
                   for report, item in zip(reports, inputs)]
    identity_checks["eight_valid_native_records_per_host"] = all(
        len(records) == 8 and all(valid_record(record, reference["ticks"])
                                 for record in records.values())
        for records in all_records)
    comparable = all(identity_checks.values())
    comparisons = []
    for name in all_records[0]:
        records = [records[name] for records in all_records]
        digests = [record.get("digest") if record else None for record in records]
        comparisons.append({
            "profile": name, "digests_in_input_order": digests,
            "all_present_and_equal": bool(all(digests) and len(set(digests)) == 1),
        })
    within_and_cross_digest_set = sorted({
        record["digest"] for records in all_records for record in records.values()
        if record and "digest" in record
    })
    equal = (all(item["all_present_and_equal"] for item in comparisons)
             and len(within_and_cross_digest_set) == 1)
    wasm = []
    native_reference = (all_records[0].get("deterministic_threads0_repeat0") or {}).get("digest")
    for index, report in enumerate(reports):
        for name, result in report.get("runs", {}).items():
            if not name.startswith("wasm_"):
                continue
            records = result.get("records", [])
            wasm.append({
                "input_index": index, "profile": name,
                "digests": [record.get("digest") for record in records],
                "two_valid_records_match_native": len(records) == 2 and all(
                    valid_record(record, reference["ticks"])
                    and record.get("digest") == native_reference for record in records),
                "imports": result.get("imports"),
                "shared_memory": result.get("shared_memory"),
                "current_rayon_threads": result.get("current_rayon_threads"),
                "explicit_pool_status": result.get("explicit_pool_status"),
            })
    trace_reviews = []
    trace_errors = []
    if args.artifact_dirs:
        reference_record = all_records[0].get("deterministic_threads0_repeat0") or {}
        reference_trace, error = read_trace(args.artifact_dirs[0], reference_record)
        if error:
            trace_errors.append({"input_index": 0, "profile": "reference", "error": error})
        for index, (report, directory, records) in enumerate(zip(reports, args.artifact_dirs, all_records)):
            selected = list(records.items())
            for name, value in report.get("runs", {}).items():
                if name.startswith("wasm_"):
                    selected.extend((f"{name}_repeat{repeat}", record)
                                    for repeat, record in enumerate(value.get("records", [])))
            for name, record in selected:
                trace, error = read_trace(directory, record or {})
                if error:
                    trace_errors.append({"input_index": index, "profile": name, "error": error})
                elif reference_trace:
                    trace_reviews.append({"input_index": index, "profile": name,
                                          **compare_trace(reference_trace, trace)})
        identity_checks["all_available_trace_artifacts_verified"] = not trace_errors
        comparable = all(identity_checks.values())
        equal = equal and all(item["equal"] for item in trace_reviews
                              if not item["profile"].startswith("wasm_"))
    result = {
        "schema": "cybersand-rapier-platform-cross-host-comparison/v1",
        "reviewed_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "inputs": inputs, "identity_checks": identity_checks,
        "native_comparisons": comparisons,
        "distinct_native_trace_digests": within_and_cross_digest_set,
        "wasm_comparisons": wasm,
        "per_step_trace_comparisons": trace_reviews, "trace_artifact_errors": trace_errors,
        "all_input_campaigns_pass": all(report.get("verdict") == "PASS" for report in reports),
        "verdict": "NOT_COMPARABLE" if not comparable else
                   "NATIVE_EQUAL_WITH_IDENTICAL_SOURCE_AND_PROFILE" if equal else
                   "NATIVE_TRACE_DIFFERENCES_WITH_IDENTICAL_SOURCE_AND_PROFILE",
        "limits": [
            "A digest is a finite witness over specified fields, not an injective state encoding.",
            "Native equality does not imply completion of missing WASM or feature-check arms.",
            "Configured pool sizes and ambient Rayon counts do not measure active solver participation.",
            "No Godot, browser, coupled-simulation, physical-owner or universal determinism qualification.",
        ],
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"verdict": result["verdict"], "identity_checks": identity_checks,
                      "distinct_native_trace_digests": within_and_cross_digest_set}))
    if not comparable or not equal:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
