#!/usr/bin/env python3
"""Reduce retained performance receipts without rerunning or relabelling them.

All per-tick quantiles use nearest rank on the complete retained samples. Pool
elapsed spans overlap World phases and are never added to them. Failed rows stay
visible and prohibit a campaign-wide performance conclusion.
"""
from __future__ import annotations

import argparse
from collections import defaultdict
import hashlib
import json
import math
from pathlib import Path
import statistics


def finite(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def distribution(values):
    values = list(values)
    if any(not finite(value) or value < 0 for value in values):
        raise ValueError("invalid nonnegative finite observation")
    values.sort()
    if not values:
        return {"count": 0, "mean": None, "p50": None, "p95": None, "p99": None, "max": None}
    return {"count": len(values), "mean": statistics.fmean(values),
            **{name: values[math.ceil(len(values) * fraction) - 1]
               for name, fraction in (("p50", .5), ("p95", .95), ("p99", .99))},
            "max": values[-1]}


def numeric_tree(value):
    if isinstance(value, float) and not math.isfinite(value):
        raise ValueError("nonfinite value in receipt")
    if isinstance(value, dict):
        for child in value.values():
            numeric_tree(child)
    if isinstance(value, list):
        for child in value:
            numeric_tree(child)


def row_errors(receipt):
    errors = []
    if receipt.get("ok") is not True or receipt.get("errors"):
        errors.append("original runner rejected this row")
    row = receipt.get("native")
    if not isinstance(row, dict):
        return errors + ["complete native JSON absent"]
    try:
        numeric_tree(row)
        samples = row["samples"]
        expected = 1 + receipt["warmup"] + receipt["ticks"]
        if len(samples) != expected or [s["tick"] for s in samples] != list(range(1, expected + 1)):
            errors.append("sample/tick coverage incomplete")
        if row["fixture"] != receipt["fixture"] or row["workers"] != receipt["requested_workers"]:
            errors.append("requested workload identity differs")
        measured = [s for s in samples if s["phase"] == "measured"]
        if len(measured) != receipt["ticks"]:
            errors.append("measured horizon differs")
        for sample in samples:
            for name in ("native_ns", "command_admission_ns", "observation_ns"):
                if not finite(sample[name]) or sample[name] < 0:
                    errors.append("invalid phase clock")
            phase = sample.get("world_phase_ns")
            if phase:
                distribution(phase.values())
                if sum(value for key, value in phase.items() if key != "total") > phase["total"] + 1000:
                    errors.append("disjoint phases exceed World")
                if phase["total"] > sample["native_ns"] + 1000:
                    errors.append("World exceeds enclosing clock")
        for name in ("physical_state_hash", "state_hash", "content_hash"):
            value = row[name]
            if not isinstance(value, str) or len(value) != 16 or any(c not in "0123456789abcdef" for c in value):
                errors.append("invalid terminal hash")
    except (KeyError, TypeError, ValueError) as error:
        errors.append("malformed row: " + str(error))
    return sorted(set(errors))


def reduce_campaign(campaign):
    errors = []
    if campaign.get("schema") != "cybersand-web-performance-campaign-v1":
        errors.append("unknown campaign schema")
    if campaign.get("status") != "complete" or campaign.get("source_unchanged") is not True:
        errors.append("campaign incomplete, failed, or changed source")
    source = campaign.get("source", {})
    build = campaign.get("build_receipt", {})
    if (build.get("status") != "complete" or build.get("source_unchanged") is not True
            or not source.get("inputs_sha256")
            or build.get("source", {}).get("inputs_sha256") != source.get("inputs_sha256")
            or build.get("binaries") != campaign.get("binaries")):
        errors.append("build/source/binary join is not complete")
    if campaign.get("parity_failures"):
        errors.append("original runner reported terminal parity failure")
    groups, rejected = defaultdict(list), []
    for receipt in campaign.get("rows", []):
        invalid = row_errors(receipt)
        if invalid:
            rejected.append({"id": receipt.get("id"), "errors": invalid,
                             "original_errors": receipt.get("errors"),
                             "returncode": receipt.get("returncode")})
            continue
        key = (receipt["fixture"], receipt["requested_workers"], receipt["warmup"], receipt["ticks"])
        groups[key].append(receipt)
    if rejected:
        errors.append("failed rows retained; no campaign-wide performance conclusion")
    if not groups:
        errors.append("no complete validated rows")
    terminal_groups = defaultdict(set)
    for key, receipts in groups.items():
        for receipt in receipts:
            row = receipt["native"]
            terminal_groups[(key[0], key[2], key[3])].add(tuple(row[k] for k in
                ("physical_state_hash_version", "physical_state_hash", "state_hash", "content_hash")))
    for key, hashes in terminal_groups.items():
        if len(hashes) != 1:
            errors.append("terminal hashes differ across repeat/worker: " + str(key))
    result = []
    for (fixture, workers, warmup, ticks), receipts in sorted(groups.items()):
        natives = [receipt["native"] for receipt in receipts]
        samples = [sample for row in natives for sample in row["samples"]]
        measured = [sample for sample in samples if sample["phase"] == "measured"]
        phases = {}
        for stage in ("cold", "warmup", "measured"):
            selected = [sample for sample in samples if sample["phase"] == stage]
            values = {}
            for name in ("native_ns", "command_admission_ns", "observation_ns"):
                values[name] = distribution(sample[name] for sample in selected)
            for section in ("world_phase_ns", "wave_phase_ns", "pool"):
                names = sorted({name for sample in selected for name in sample.get(section, {})})
                values[section] = {name: distribution(sample[section][name] for sample in selected if name in sample.get(section, {}))
                                   for name in names}
            phases[stage] = values
        sums = defaultdict(float)
        for sample in measured:
            for name, value in sample.get("world_phase_ns", {}).items():
                sums[name] += value
        total = sums.get("total", 0)
        shares = {name: value / total for name, value in sums.items() if name != "total"} if total else {}
        peaks = sorted(measured, key=lambda sample: sample["native_ns"], reverse=True)[:5]
        activity = {name: distribution(sample[name] for sample in measured) for name in
                    ("visited_cells", "moved_cells", "active_chunks_before", "active_chunks_after",
                     "active_blocks_after", "scheduled_cores", "wave_solved_chunks", "wave_tasks_per_pass")}
        memory = {name: distribution(row[name] for row in natives if finite(row.get(name))) for name in
                  ("cell_and_activity_capacity_bytes", "current_owned_storage_estimate_bytes",
                   "wave_owned_storage_capacity_bytes", "wasm_linear_capacity_bytes", "process_peak_rss_bytes")}
        result.append({
            "fixture": fixture, "workers": workers, "warmup": warmup, "measured_ticks_per_repeat": ticks,
            "repeats": len(receipts), "runtime": sorted({row["runtime"] for row in natives}),
            "instrumentation": sorted({row["instrumentation"] for row in natives}),
            "side": natives[0]["side"], "total_cells": natives[0]["total_cells"],
            "terminal_hashes": [list(value) for value in sorted(terminal_groups[(fixture, warmup, ticks)])],
            "semantic_native_ticks_per_second": distribution(row["semantic_native_ticks_per_second"] for row in natives),
            "nominal_game_seconds_per_wall_second": distribution(row["nominal_game_seconds_per_wall_second"] for row in natives),
            "setup_ns": distribution(row["setup_ns"] for row in natives),
            "terminal_hash_ns": distribution(row["terminal_hash_ns"] for row in natives),
            "phases": phases, "world_phase_wall_fraction": shares,
            "dominant_world_phase": max(shares, key=shares.get) if shares else None,
            "activity": activity, "memory": memory,
            "largest_measured_ticks": [{key: sample[key] for key in
                ("tick", "native_ns", "world_phase_ns", "active_chunks_after", "visited_cells")
                if key in sample} for sample in peaks],
        })
    return {"schema": "cybersand-web-performance-summary-v1", "ok": not errors,
            "errors": errors, "rejected_rows": rejected, "original_status": campaign.get("status"),
            "original_label": campaign.get("label"), "source": source,
            "build_profile": build.get("profile"), "build_instrumented": build.get("instrumented"),
            "runtime_scope": campaign.get("runtime"), "binaries": campaign.get("binaries"),
            "original_row_count": len(campaign.get("rows", [])), "groups": result,
            "scopes": [
                "Native and Node WASM corpus; no browser scheduling, Godot rendering or Rapier.",
                "Setup, cold first tick, warmup and measured operation remain separate.",
                "Quantiles pool complete per-tick observations across equal-work repeats; rates are per-repeat distributions.",
                "World phases are disjoint; Wave phases are nested; pool wait/task spans overlap and are not CPU utilization.",
                "Visited cells are work visits, not a count of unique active cells.",
                "WASM linear capacity is not live used memory, committed physical pages or a leak proof.",
                "Nanosecond units do not imply nanosecond resolution; Emscripten clocks may be quantized.",
                "Nominal game progression assumes fixed 1/60 quantum; corpus runs unpaced and cannot demonstrate actual browser game speed.",
                "Hosted cloud evidence is not owner Windows/Firefox/TITAN RTX performance."]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path, nargs="+")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("use a fresh output directory")
    args.output.mkdir(parents=True)
    paths = []
    for path in args.inputs:
        paths.extend(sorted(path.rglob("campaign.json")) if path.is_dir() else [path])
    if not paths:
        parser.error("no campaign receipts found")
    index = []
    for number, path in enumerate(paths, 1):
        raw = path.read_bytes()
        summary = reduce_campaign(json.loads(raw))
        summary["input_sha256"] = hashlib.sha256(raw).hexdigest()
        summary["input_path"] = str(path)
        summary["reducer_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
        target = args.output / f"campaign-{number:02d}.json"
        target.write_text(json.dumps(summary, indent=2, allow_nan=False) + "\n")
        index.append({"path": str(target), "input": str(path), "ok": summary["ok"],
                      "groups": len(summary["groups"]), "rejected_rows": len(summary["rejected_rows"])})
        print(json.dumps({"summary": str(target), "original_status": summary["original_status"],
                          "source": summary["source"].get("commit"), "ok": summary["ok"],
                          "errors": summary["errors"], "rejected_rows": len(summary["rejected_rows"])}))
        for row in summary["groups"]:
            measured = row["phases"]["measured"]
            print(json.dumps({"fixture": row["fixture"], "workers": row["workers"], "repeats": row["repeats"],
                "runtime": row["runtime"], "instrumentation": row["instrumentation"],
                "ticks_s_p50": row["semantic_native_ticks_per_second"]["p50"],
                "tick_ms": {key: value / 1e6 for key, value in measured["native_ns"].items()
                            if key in ("p50", "p95", "p99", "max")},
                "dominant": row["dominant_world_phase"], "phase_share": row["world_phase_wall_fraction"],
                "active_chunks_p50": row["activity"]["active_chunks_after"]["p50"],
                "visited_cells_p50": row["activity"]["visited_cells"]["p50"],
                "wasm_capacity_bytes": row["memory"]["wasm_linear_capacity_bytes"]["p50"],
                "largest_tick_indices": [sample["tick"] for sample in row["largest_measured_ticks"]]}))
    (args.output / "index.json").write_text(json.dumps(index, indent=2) + "\n")
    # This command preserves and describes failed runs; summary.ok is the gate.
    # A failed original campaign is not turned into a passing benchmark.
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
