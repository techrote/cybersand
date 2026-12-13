#!/usr/bin/env python3
"""Independently reduce complete supplemental gameplay populations."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics


def require(condition, message):
    if not condition:
        raise ValueError(message)


def stats(values):
    if not values:
        return None
    values = sorted(values)
    return {"count": len(values), "mean": statistics.mean(values),
            "p50": statistics.median(values), "p95": values[math.ceil(len(values) * .95) - 1],
            "p99": values[math.ceil(len(values) * .99) - 1], "worst": values[-1]}


def reduce(data, package=None):
    require(data.get("schema") == "cybersand.performance-purge007.gameplay.v1", "Wrong observation schema")
    require(data.get("ok") is True and data.get("failures") == [], "The actual application reported failure")
    if data.get("unsupported"):
        return {"status": "unsupported", "reason": data["unsupported"], "fixture": data["fixture"]}
    require(data.get("engine") == "4.7-stable (official)", "Engine version changed")
    version = data.get("engine_details", {})
    require(version.get("hash") == "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88", "Engine source pin changed")
    require(data.get("window_size") == [1920, 1080], "Actual output size changed")
    require(data.get("physics_hz") == 60 and data.get("rectangle_cap") == 32768, "Cadence or capacity changed")
    require(data.get("workers") in (1, 4, 6) and data.get("max_fps") == 0, "Worker count or frame cap changed")
    if "effective_workers" in data:
        require(data["effective_workers"] == data["workers"], "Effective native worker capacity differs from request")
    require(data.get("display") != "headless" and bool(data.get("adapter")), "No actual graphical renderer")
    if package:
        require(data.get("engine_file_sha256") == package["engine"]["Godot_v4.7-stable_win64.exe"]["sha256"], "Engine file differs")
        require(data.get("source") == package["source_commit"], "Source identity differs from package")
        require(data.get("native_sha256") == package["runtime"]["native"]["sha256"], "Actual native file differs")
        require(data.get("main_sha256") == package["files_sha256"]["godot/scripts/main.gd"], "Main source differs")
        require(data.get("observer_sha256") == package["files_sha256"]["godot/mission007/gameplay_probe.gd"], "Observer differs")
    frames = data.get("frames", [])
    require(len(frames) >= 2, "Incomplete frame population")
    for index, row in enumerate(frames):
        interval = row.get("interval_usec")
        require(type(interval) is int and interval > 0, "Invalid frame interval")
        if index:
            previous = frames[index - 1]
            require(row["timestamp_usec"] - previous["timestamp_usec"] == interval, "Raw interval timestamp mismatch")
            require(row["drawn_frame"] - previous["drawn_frame"] == 1, "A drawn frame is absent from the population")
            require(row["native_tick"] >= previous["native_tick"], "Native tick regressed inside one world")
        require(row["uploaded_generation"] == data["initial"]["generation"], "Timed frame belongs to another world")
    first, final = data["initial"], data["final"]
    require(first["generation"] == final["generation"] and not first["worker_failed"] and not final["worker_failed"], "Invalid native world lifetime")
    active = data["fixture"] in ("water", "sandwater", "ocean", "botanical", "mechanical")
    ticks = final["tick"] - first["tick"]
    require(ticks > 0 if active else ticks == 0, "Native work does not match the requested play state")
    unique_native = {}
    for row in frames:
        unique_native[row["native_tick"]] = row
    native = list(unique_native.values())
    intervals = [row["interval_usec"] / 1000 for row in frames]
    elapsed = sum(intervals) / 1000
    require(elapsed >= max(0.1, data["requested_seconds"] * .8), "Timed population ended prematurely")
    uploads = data.get("timed_upload_calls", [])
    for row in uploads:
        require(row["end_usec"] - row["start_usec"] == row["elapsed_usec"] and row["elapsed_usec"] >= 0 and row["accepted"], "Invalid or refused texture publication")
    return {"status": "observed", "source": data["source"], "fixture": data["fixture"], "arm": data["arm"],
            "requested_workers": data["workers"], "effective_workers": data.get("effective_workers", "unrecorded by earlier observer"),
            "profile": data["profile"], "adapter": data["adapter"], "driver": data["driver"],
            "recipe_sha256": hashlib.sha256(json.dumps(data["recipe"], sort_keys=True).encode()).hexdigest(),
            "frame_ms": stats(intervals), "mean_fps": len(frames) / elapsed,
            "native_ticks": ticks, "native_ticks_per_observed_second": ticks / (data["native_observation_window_usec"] / 1e6),
            "native_observation_window_seconds": data["native_observation_window_usec"] / 1e6,
            "observed_distinct_native_ticks": len(native),
            "native_ticks_without_a_distinct_draw_sample": max(0, ticks - len(native)),
            "observed_native_sample_ms": stats([row["native_sample_usec"] / 1000 for row in native]),
            "observed_native_lateness_ms": stats([row["native_lateness_usec"] / 1000 for row in native if row["native_lateness_usec"] >= 0]),
            "observed_native_scanned_cells": stats([row["scanned_cells"] for row in native]),
            "observed_workbench_moves": stats([row["workbench_moves"] for row in native if row.get("workbench_moves", -1) >= 0]),
            "generic_snapshot_scanned_counter_scope": "The ordinary Workbench can leave this generic counter at zero; do not infer inactivity from it.",
            "upload_call_ms": stats([row["elapsed_usec"] / 1000 for row in uploads]),
            "main_callback_ms": stats([row["main_elapsed_usec"] / 1000 for row in frames]),
            "shader_callback_ms": stats([row["shader_elapsed_usec"] / 1000 for row in frames]),
            "observer_usec": stats([row["observer_usec"] for row in frames]),
            "max_static_memory_bytes": max(row["static_memory_bytes"] for row in frames),
            "focused_frame_fraction": sum(row["window_focused"] for row in frames) / len(frames),
            "editing_response_ms": stats([row["inject_to_draw_usec"] / 1000 for row in data["events"] if "inject_to_draw_usec" in row]),
            "unfinished_edits": sum("unfinished_edit" in row for row in data["events"]),
            "scope": {"frames": "post-draw callbacks, not scanout", "call_times": "elapsed calls, not CPU/GPU execution",
                      "native": "latest published native work sampled at draw; not a complete tick-cost ledger",
                      "physical_acceptance": False, "original_gate_acceptance": False}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path, nargs="+")
    parser.add_argument("--package", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    package = json.loads(args.package.read_text(encoding="utf-8-sig")) if args.package else None
    records = []
    for path in args.inputs:
        try:
            result = reduce(json.loads(path.read_text(encoding="utf-8-sig")), package)
        except (KeyError, ValueError, TypeError, OSError) as error:
            result = {"status": "failed", "error": str(error)}
        result["file"] = str(path)
        result["file_sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
        records.append(result)
    args.output.write_text(json.dumps(records, indent=2) + "\n")
    print(json.dumps(records, indent=2))
    return int(any(row["status"] == "failed" for row in records))


if __name__ == "__main__":
    raise SystemExit(main())
