#!/usr/bin/env python3
"""Validate actual material-campaign completeness without a latency threshold.

The caller must supply the actual process exit code, independently of the log.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import re
from typing import Any

ROW_PREFIX = "OBJECT_SHARD_OWNED_PERFORMANCE_ROW "
FINAL_PREFIX = "OBJECT_SHARD_OWNED_PERFORMANCE "
TIMING_KEYS = {
    "native_preparation_usec", "segment_delivery_observation_native_commit_usec",
    "solver_usec", "query_flush_usec", "completed_observation_flattening_usec",
    "population_synchronization_usec", "native_tick_completion_readback_usec",
    "total_interval_usec", "native_occupancy_usec", "native_contact_usec",
    "native_chemistry_usec", "native_terrain_usec", "native_discovery_usec",
}
MUTATION_KEYS = {
    "native_witnessed_edit_usec", "population_synchronization_usec",
    "mechanical_geometry_install_usec", "last_terrain_reconciliation_usec",
}


def verify(text: str, exit_code: int, *, quick: bool = False) -> dict[str, Any]:
    errors: list[str] = []
    checks = 0

    def require(condition: bool, label: str) -> None:
        nonlocal checks
        checks += 1
        if not condition:
            errors.append(label)

    def number(value: Any) -> bool:
        return (isinstance(value, (int, float)) and not isinstance(value, bool)
                and math.isfinite(value) and value >= 0)

    def finite_tree(value: Any, label: str) -> None:
        if isinstance(value, dict):
            for key, child in value.items():
                finite_tree(child, f"{label}.{key}")
        elif isinstance(value, list):
            for index, child in enumerate(value):
                finite_tree(child, f"{label}[{index}]")
        elif isinstance(value, float):
            require(math.isfinite(value), f"{label}: nonfinite number")

    def population(value: dict, total: int, wood: int, label: str) -> None:
        require(value.get("total") == total, f"{label}: roster count")
        require(value.get("wood_cells") == wood, f"{label}: exact Wood accounting")
        require(number(value.get("active")) and number(value.get("sleeping"))
                and value.get("active", 0) + value.get("sleeping", 0) == total,
                f"{label}: active/sleeping accounting")

    def sample(value: dict, required: set[str], label: str) -> None:
        require(set(value) == required, f"{label}: timing scope inventory")
        for key, timing in value.items():
            require(number(timing), f"{label}.{key}: finite nonnegative timing")
        if "total_interval_usec" in value:
            require(value["total_interval_usec"] > 0, f"{label}: positive elapsed time")

    def statistics(value: dict, samples: list[dict], label: str) -> None:
        columns = set(samples[0]) if samples else set()
        require(set(value) == columns, f"{label}: summary scope inventory")
        for key in columns:
            ordered = sorted(float(row[key]) for row in samples)
            actual = value[key]
            require(actual.get("samples") == len(ordered), f"{label}.{key}: sample count")
            for name, fraction in [("p50", 0.5), ("p95", 0.95), ("p99", 0.99), ("worst", 1.0)]:
                expected = ordered[max(0, math.ceil(len(ordered) * fraction) - 1)]
                require(number(actual.get(name)) and math.isclose(actual[name], expected, rel_tol=1e-12, abs_tol=1e-9),
                        f"{label}.{key}.{name}: empirical quantile")

    def phase(value: dict, name: str, size: int, total: int, wood: int, segments: int, label: str) -> None:
        require(value.get("accepted") is True and value.get("phase") == name, f"{label}: accepted phase")
        samples = value["timing_samples_usec"]
        populations = value["population_samples"]
        require(value.get("sample_count") == size and len(samples) == size and len(populations) == size,
                f"{label}: complete measured sample population")
        for index, timing in enumerate(samples):
            sample(timing, TIMING_KEYS, f"{label}.sample[{index}]")
        for index, current in enumerate(populations):
            population(current, total, wood, f"{label}.population[{index}]")
        require(value.get("population_first") == populations[0] and value.get("population_last") == populations[-1],
                f"{label}: detached endpoint population")
        statistics(value["durations_usec"], samples, label)
        median = value["durations_usec"]["total_interval_usec"]["p50"]
        expected = 1_000_000.0 / max(1.0, median)
        require(math.isclose(value["median_interval_semantic_ticks_per_second"], expected, rel_tol=1e-12),
                f"{label}: semantic throughput arithmetic")
        require(math.isclose(value["median_interval_solver_segments_per_second"], expected * segments, rel_tol=1e-12),
                f"{label}: segment throughput arithmetic")

    rows: list[dict] = []
    finals: list[dict] = []
    require(exit_code == 0, "actual process exit code must be zero")
    require(not any(marker in text for marker in ["SCRIPT ERROR:", "ERROR:", "Segmentation fault", "Aborted (core dumped)"]),
            "runtime error diagnostics must be absent")
    for line_number, line in enumerate(text.splitlines(), 1):
        try:
            if line.startswith(ROW_PREFIX):
                rows.append(json.loads(line[len(ROW_PREFIX):]))
            elif line.startswith(FINAL_PREFIX):
                finals.append(json.loads(line[len(FINAL_PREFIX):]))
        except (ValueError, TypeError) as error:
            require(False, f"line {line_number}: invalid evidence JSON: {error}")
    expected = {(0, 1, 4), (4, 1, 4)} if quick else (
        {(count, workers, 4) for workers in (1, 2, 4, 6) for count in (0, 1, 2, 4, 6, 8, 12)}
        | {(4, 1, segments) for segments in (1, 2, 8, 16)})
    identities = Counter((row.get("body_count"), row.get("native_workers"), row.get("segments")) for row in rows)
    require(identities == Counter(expected), "exact expected profile matrix, once each")
    require(len(finals) == 1, "exactly one terminal process record")
    terminal = finals[0] if len(finals) == 1 else {}
    require(terminal.get("ok") is True and terminal.get("failures") == [], "terminal correctness result")
    require(terminal.get("profiles") == len(expected) and isinstance(terminal.get("checks"), int)
            and terminal.get("checks", 0) > 0, "terminal complete profile/check inventory")
    for key in ("native", "backend", "owner", "interval", "material_owner", "benchmark"):
        require(bool(re.fullmatch(r"[0-9a-f]{64}", str(terminal.get(key + "_sha256", "")))), f"{key}: exact identity hash")
    finite_tree(terminal, "terminal")
    for row in rows:
        label = str((row.get("body_count"), row.get("native_workers"), row.get("segments")))
        finite_tree(row, label)
        try:
            count, segments = row["body_count"], row["segments"]
            require(row.get("accepted") is True and row.get("settling_completed") is True, f"{label}: physical sequence completed")
            require(math.isclose(row["interval_delta"], 1.0 / 60.0, abs_tol=1e-15), f"{label}: supported interval duration")
            require(row["cells_per_authored_body"] == 90 and row["native_extent"] == "256x256", f"{label}: unchanged workload")
            phase(row["cold_falling"], "cold_falling", 48, count, count * 90, segments, label + ".cold")
            phase(row["settled"], "settled", 48, count, count * 90, segments, label + ".settled")
            mutation = row["mutation"]
            require(mutation.get("accepted") is True, f"{label}: mutation disposition")
            if count:
                require(mutation.get("operation_count") == 6 and len(mutation["timing_samples_usec"]) == 6, f"{label}: original six material cuts")
                for index, timing in enumerate(mutation["timing_samples_usec"]):
                    sample(timing, MUTATION_KEYS, f"{label}.mutation[{index}]")
                statistics(mutation["durations_usec"], mutation["timing_samples_usec"], label + ".mutation")
                population(mutation["population_before"], count, count * 90, label + ".before_cut")
                population(mutation["population_after"], count + 1, count * 90 - 6, label + ".after_cut")
                wake = mutation["wake_command_interval"]
                require(wake.get("accepted") is True, f"{label}: finite wake command consumed")
                sample(wake["sample"], TIMING_KEYS | {"command_construction_usec", "command_submission_usec"}, label + ".wake")
                population(wake["population"], count + 1, count * 90 - 6, label + ".wake_population")
                phase(mutation["continuation"], "post_mutation", 32, count + 1, count * 90 - 6, segments, label + ".continuation")
            else:
                require(mutation.get("operation_count") == 0 and mutation.get("reason") == "empty_cohort", f"{label}: valid empty population")
            intervals = 261 if count else 228
            require(row["actual_native_ticks"] == intervals + 1, f"{label}: actual native tick count")
            require(row["actual_solver_segments"] == intervals * segments, f"{label}: actual leased solver segment count")
            population(row["final_population"], count + (1 if count else 0), count * 90 - (6 if count else 0), label + ".final")
        except (KeyError, IndexError, TypeError, ValueError, OverflowError) as error:
            require(False, f"{label}: malformed or incomplete profile: {type(error).__name__}: {error}")
    return {"schema": "cybersand-object-shard-performance-readback-v1", "ok": not errors,
            "reader_checks": checks, "errors": errors, "actual_exit_code": exit_code,
            "expected_profiles": len(expected), "observed_profiles": len(rows),
            "application_checks": terminal.get("checks"), "stdout_sha256": hashlib.sha256(text.encode()).hexdigest(),
            "scope": "Evidence completeness and arithmetic; no latency threshold or host/owner-machine equivalence claim."}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    outcome = parser.add_mutually_exclusive_group(required=True)
    outcome.add_argument("--exit-code", type=int, help="actual captured child process exit code")
    outcome.add_argument("--process-receipt", type=Path, help="JSON containing actual exit_code and stdout_sha256")
    parser.add_argument("--quick", action="store_true", help="expect the explicit two-profile apparatus control")
    args = parser.parse_args()
    text = args.log.read_text(encoding="utf-8", errors="replace")
    process = json.loads(args.process_receipt.read_text()) if args.process_receipt else None
    result = verify(text, process["exit_code"] if process else args.exit_code, quick=args.quick)
    if process and process.get("stdout_sha256") != hashlib.sha256(args.log.read_bytes()).hexdigest():
        result["ok"] = False
        result["errors"].append("process receipt/log SHA-256 mismatch")
    print(json.dumps(result, sort_keys=True))
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
