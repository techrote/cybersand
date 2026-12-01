#!/usr/bin/env python3
"""Run, independently verify and reduce a registered netgraph OFF/ON campaign.

Every arm is a fresh graphical process. Failed attempts remain immutable in
their original output directory; a new run needs a new empty directory.
"""
from __future__ import annotations

import argparse
import hashlib
import itertools
import json
import math
import os
from pathlib import Path
import platform as host_platform
import statistics
import subprocess
import sys
import time

import common

SCHEMA = "wb-netgraph-campaign-v2"
SCRIPT = "godot/tests/measure_workbench_netgraph.gd"
WORKLOADS = ("ordinary", "actors")
SURVEY_WORKLOADS = ("paused_small", "large2048", "active_publication")
SURVEY_PAIRS = 2
PAIRS = 4
DURATION = 12.0
WARMUP = 60.0
HISTORY_ENTRIES = 96
HISTORY_REFRESH_USEC = 200000
OBSERVER_MS_BUDGET = 0.25
MODE_BUDGETS = {"micro": 0.10, "compact": 0.25, "expanded": 0.50, "laboratory": 0.75}
PAIRED_PERCENT_TARGET = 5.0
SOURCE_SUFFIXES = {".gd", ".tscn", ".tres", ".godot", ".gdshader", ".json", ".cfg", ".gdextension", ".svg", ".png"}
BINARY_SUFFIXES = {".png"}


def canonical(value):
    return (json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":")) + "\n").encode()


def read_json(path):
    def reject(value):
        raise ValueError("Nonfinite JSON value: " + value)
    return json.loads(Path(path).read_text(encoding="utf-8"), parse_constant=reject)


def finite(value, label):
    common.need(isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value),
                "Missing/nonfinite numeric " + label)
    return float(value)


def source_inputs(source):
    """Hash executed source bytes and identify provisional local changes honestly."""
    tracked = {}
    for entry in common.git(source, "ls-tree", "-r", "-z", "HEAD").split(b"\0"):
        if not entry:
            continue
        metadata, name = entry.split(b"\t", 1)
        tracked[name.decode()] = metadata.split()[2].decode()
    paths = set()
    for path in (source / "godot").rglob("*"):
        relative = path.relative_to(source).as_posix()
        if path.is_file() and path.suffix in SOURCE_SUFFIXES and "/.godot/" not in relative:
            if not relative.startswith("godot/tests/") or relative == SCRIPT:
                paths.add(relative)
    paths.update((SCRIPT, "tools/wb_ergonomics/common.py", "tools/wb_ergonomics/benchmark.py",
                  "tools/pubpres_mainline/common.py"))
    result, changed = {}, []
    for relative in sorted(paths):
        path = source / relative
        common.need(path.is_file() and not path.is_symlink(), "Missing/nonregular source input: " + relative)
        data = path.read_bytes()
        if path.suffix not in BINARY_SUFFIXES:
            data = data.replace(b"\r\n", b"\n")
        blob = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        result[relative] = hashlib.sha256(data).hexdigest()
        if tracked.get(relative) != blob:
            changed.append(relative)
    return {"sha256": hashlib.sha256(canonical(result)).hexdigest(), "files": result,
            "matches_committed_inputs": not changed, "local_delta_paths": changed}


def schedule(smoke=False, blueprint_pilot=False, mode=None, survey=False):
    if survey:
        common.need(not smoke and not blueprint_pilot and mode in (None, "compact"), "Survey is a separate Compact campaign")
        result = []
        for pair in range(SURVEY_PAIRS):
            for workload_index, workload in enumerate(SURVEY_WORKLOADS):
                order = (False, True) if (pair + workload_index) % 2 == 0 else (True, False)
                for enabled in order:
                    result.append({"id": f"{workload}-pair{pair + 1}-{'on' if enabled else 'off'}",
                        "workload": workload, "pair": pair + 1, "overlay": enabled, "separated": False, "blueprint": False,
                        "presentation_mode": "compact" if enabled else "off"})
        return result
    if mode is not None:
        common.need(mode in MODE_BUDGETS, "Unknown observer presentation mode")
        return [{**arm, "presentation_mode": mode if arm["overlay"] else "off"}
                for arm in schedule(smoke, blueprint_pilot)]
    if blueprint_pilot:
        return [{"id": "blueprint-pilot-off", "workload": "ordinary", "pair": 1, "overlay": False, "separated": False, "blueprint": False},
                {"id": "blueprint-pilot-on", "workload": "ordinary", "pair": 1, "overlay": False, "separated": False, "blueprint": True}]
    if smoke:
        return [{"id": "smoke-ordinary-on", "workload": "ordinary", "pair": None, "overlay": True, "separated": False, "blueprint": False},
                {"id": "smoke-separated-on", "workload": "ordinary", "pair": None, "overlay": True, "separated": True, "blueprint": False}]
    result = []
    for pair in range(PAIRS):
        for workload_index, workload in enumerate(WORKLOADS):
            # Two OFF-first and two ON-first pairs in each workload. Interleave
            # workload families to avoid assigning all late runs to one family.
            order = (False, True) if (pair + workload_index) % 2 == 0 else (True, False)
            for enabled in order:
                result.append({"id": f"{workload}-pair{pair + 1}-{'on' if enabled else 'off'}",
                               "workload": workload, "pair": pair + 1, "overlay": enabled, "separated": False, "blueprint": False})
    result.append({"id": "separated-native2hz-on", "workload": "ordinary", "pair": None,
                   "overlay": True, "separated": True, "blueprint": False})
    return result


def percentile(values, percent):
    common.need(bool(values), "Cannot reduce an empty sample")
    ordered = sorted(values)
    position = (len(ordered) - 1) * percent / 100.0
    low = math.floor(position)
    high = math.ceil(position)
    return ordered[low] + (ordered[high] - ordered[low]) * (position - low)


def describe(values):
    return {"count": len(values), "median": statistics.median(values), "min": min(values), "max": max(values)}


def paired_description(values, count=PAIRS):
    common.need(len(values) == count and count in (PAIRS, SURVEY_PAIRS), "Registered paired observation count differs")
    # Exhaustive n-of-n empirical bootstrap: 4**4 = 256 ordered resamples.
    # This is a small descriptive interval, not a confirmatory equivalence test.
    resampled = [statistics.median(sample) for sample in itertools.product(values, repeat=len(values))]
    result = describe(values)
    result.update(values=values, descriptive_bootstrap95=[percentile(resampled, 2.5), percentile(resampled, 97.5)],
                  method=f"exhaustive paired n-of-n percentile bootstrap of median; {count} pairs, descriptive only")
    return result


def _target(interval):
    low, high = interval
    if low > PAIRED_PERCENT_TARGET:
        return "above_diagnostic_target"
    if high <= PAIRED_PERCENT_TARGET:
        return "within_sample_diagnostic_target"
    return "inconclusive_interval_crosses_target"


def _verify_lifecycle(data, registered):
    """Replay actual owner acknowledgements, never a stale paused boolean."""
    before, paused = data.get("lifecycle_before_pause", {}), data.get("lifecycle_paused", {})
    request = finite(paused.get("pause_request_serial"), "pause_request_serial")
    common.need(before.get("host_paused") is False and request > finite(before.get("pause_request_serial"), "prior pause request"),
                "Pause did not pass through a new ordinary owner command")
    states = [paused]
    if registered["overlay"]:
        stepped = data.get("lifecycle_after_step", {})
        states.append(stepped)
        common.need(stepped.get("tick") == paused.get("tick", -1) + 1,
                    "Single step did not advance exactly one native semantic tick")
        common.need(stepped.get("step_serial") == stepped.get("acknowledged_step_serial") == paused.get("step_serial", -1) + 1,
                    "The requested single-step serial was not acknowledged")
        expected_actor_step = paused.get("physical_actor_step", -1) + (1 if registered["workload"] == "actors" else 0)
        common.need(stepped.get("physical_actor_step") == expected_actor_step,
                    "Single step did not preserve the physical actor owner boundary")
    for state in states:
        common.need(state.get("host_paused") is True and state.get("snapshot_paused") is True
                    and state.get("physical_suspended") is True and state.get("native_failed") is False
                    and state.get("step_pending") is False and state.get("step_requested") is False,
                    "A post-measurement owner was not healthy and paused")
        common.need(state.get("pause_request_serial") == request and state.get("pause_acknowledged_serial", -1) >= request
                    and state.get("world_generation") == data["world_generation_end"]
                    and state.get("physical_epoch") == before.get("physical_epoch"),
                    "Pause/step acknowledgement lost this owner generation")
        common.need(state.get("frame_error") == "" and state.get("refusal") == "", "Pause/step owner refusal was hidden")
        if registered["overlay"]:
            common.need(state.get("netgraph", {}).get("state") == "PAUSE", "Overlay did not report the acknowledged pause")


def _verify_full_history(data, registered):
    """Replay the original full-ring witness; never infer readiness from a timer."""
    started = finite(data.get("warmup_started_monotonic_usec"), "warmup start")
    first = finite(data.get("measurement_started_monotonic_usec"), "measurement start")
    last = finite(data.get("measurement_ended_monotonic_usec"), "measurement end")
    warmup = finite(data.get("warmup_elapsed_seconds"), "actual warmup")
    common.need(0 <= started < first < last and WARMUP <= warmup <= WARMUP + 60.0,
                "Actual warmup did not meet its registered bound")
    common.need(abs((first - started) / 1e6 - warmup) < 0.000002
                and abs((last - first) / 1e6 - finite(data.get("elapsed_seconds"), "elapsed seconds")) < 0.000002,
                "Warmup/measurement clock witness does not replay")
    for label, boundary in (("start", first), ("end", last)):
        observer = data.get("observer_" + label, {})
        times = data.get("observer_history_" + label + "_usec")
        expected = HISTORY_ENTRIES if registered["overlay"] else 0
        common.need(isinstance(times, list) and len(times) == expected
                    and observer.get("history_size") == expected
                    and observer.get("history_capacity") == HISTORY_ENTRIES,
                    "Original observer history was not complete/disabled as registered")
        common.need(all(type(value) is int and 0 <= value <= boundary for value in times),
                    "History contains missing, noninteger or future timestamps")
        common.need(all(b - a >= HISTORY_REFRESH_USEC for a, b in zip(times, times[1:])),
                    "History does not represent actual bounded refresh intervals")
        if times:
            common.need(boundary - times[-1] <= 2e6, "Full history is stale at its measured boundary")
    before, after = data["observer_start"], data["observer_end"]
    if registered["overlay"]:
        first_count, last_count = before.get("sampling_calls"), after.get("sampling_calls")
        common.need(type(first_count) is int and type(last_count) is int
                    and HISTORY_ENTRIES <= first_count < last_count,
                    "Full history has no matching original sampling-call witness")
        common.need(before.get("sample_count") == first_count and after.get("sample_count") == last_count,
                    "Model and observer sampling counters do not agree")
        added = last_count - first_count
        retained = max(0, HISTORY_ENTRIES - added)
        initial, final = data["observer_history_start_usec"], data["observer_history_end_usec"]
        common.need(sum(value > first for value in final) == min(added, HISTORY_ENTRIES)
                    and final[:retained] == (initial[-retained:] if retained else []),
                    "Retained history/sample-call continuity does not replay")
    else:
        keys = ("processing_cpu_usec", "sampling_cpu_usec", "draw_submission_cpu_usec",
                "processing_calls", "sampling_calls", "draw_calls", "sample_count", "frame_observations")
        common.need(all(type(state.get(key)) is int and state[key] == 0
                        for state in (before, after) for key in keys),
                    "Disabled observer has nonzero original work counters")


def _arm_metrics(data, receipt, registered):
    common.need(data.get("schema") == "wb-netgraph-matched-window-v2", "Wrong measurement schema")
    common.need(data.get("failures") == [] and int(data.get("checks", 0)) >= 14, "Workload behavior checks did not pass")
    common.need(data.get("engine") == common.VERSION, "Measurement engine differs from pinned version")
    for key in ("workload", "overlay", "separated", "blueprint") + (("presentation_mode",) if "presentation_mode" in registered else ()):
        common.need(data.get(key) == registered[key], "Measurement arm changed " + key)
    common.need(data.get("display") not in (None, "", "headless") and data.get("renderer") and data.get("adapter"),
                "Actual graphical renderer identity is required")
    seconds = finite(data.get("elapsed_seconds"), "elapsed_seconds")
    frames = [finite(value, "frame interval") for value in data.get("frame_intervals_ms", [])]
    common.need(5 < len(frames) <= 20000 and all(value > 0.0 for value in frames), "Missing/invalid bounded frame intervals")
    common.need(seconds > 0.0 and abs(sum(frames) / 1000.0 - seconds) < 0.1, "Frame intervals do not cover measured wall window")
    settings = data.get("settings", {})
    requested = finite(settings.get("requested_measurement_seconds"), "requested_measurement_seconds")
    common.need(seconds >= requested and seconds <= requested + max(frames) / 1000.0 + 0.1, "Measured duration differs from registered window")
    common.need(settings.get("frame_cap") == 60 and settings.get("native_workers_requested") == 2
                and settings.get("warmup_seconds") == WARMUP, "Fixed matched settings changed")
    common.need(settings.get("native_pixel_target_hz") == (2 if registered["separated"] else 60), "Native cadence target changed")
    common.need(data.get("world_generation_start") == data.get("world_generation_end"), "World changed inside measurement")
    ticks = finite(data.get("native_tick_end"), "native_tick_end") - finite(data.get("native_tick_start"), "native_tick_start")
    publications = finite(data.get("material_serial_end"), "material_serial_end") - finite(data.get("material_serial_start"), "material_serial_start")
    common.need((ticks == 0 if registered["workload"] == "paused_small" else ticks > 0) and publications >= 0,
                "Native/material counters differ from registered active/paused progression")
    if registered["workload"] in SURVEY_WORKLOADS:
        expected_extent = [2048, 2048] if registered["workload"] == "large2048" else [512, 512]
        common.need(data.get("extent") == expected_extent and settings.get("measurement_paused") == (registered["workload"] == "paused_small"),
                    "Survey extent/pause contract differs")
        if registered["workload"] == "active_publication":
            common.need(publications > 0 and settings.get("continuous_source") is True, "Survey did not produce actual continuing material publications")
            before_source, after_source = data.get("source_start", {}), data.get("source_end", {})
            common.need(before_source.get("armed") is True and after_source.get("armed") is True
                        and after_source.get("inserted", 0) > before_source.get("inserted", 0)
                        and before_source.get("max_stream_ticks") == after_source.get("max_stream_ticks") == 600,
                        "Source insertion/capped owner receipt did not advance")
            rearms = data.get("source_rearms_usec", [])
            common.need(isinstance(rearms, list) and 0 < len(rearms) <= 64
                        and all(type(stamp) is int and stamp <= data["measurement_ended_monotonic_usec"] for stamp in rearms)
                        and all(b - a >= 1000000 for a, b in zip(rearms, rearms[1:])),
                        "Source rearm witness is missing or unbounded")
    actors, bodies = int(data.get("actors", -1)), int(data.get("bodies", -1))
    common.need((actors == 0 and bodies == 0) if registered["workload"] != "actors" else (actors == 6 and bodies >= 6),
                "Registered ordinary/mixed-actor workload population differs")
    _verify_lifecycle(data, registered)
    observer_start, observer_end = data.get("observer_start", {}), data.get("observer_end", {})
    _verify_full_history(data, registered)
    deltas = {}
    for key in ("processing_cpu_usec", "sampling_cpu_usec", "draw_submission_cpu_usec", "processing_calls", "sampling_calls", "draw_calls"):
        deltas[key] = finite(observer_end.get(key), key) - finite(observer_start.get(key), key)
        common.need(deltas[key] >= 0, "Observer counters moved backwards")
    if registered["overlay"]:
        common.need(deltas["processing_calls"] > 0 and deltas["sampling_calls"] > 0 and deltas["draw_calls"] > 0,
                    "Enabled observer did not process/sample/draw")
        common.need(observer_end.get("history_size") == observer_end.get("history_capacity") == HISTORY_ENTRIES,
                    "Observer lost the registered full history")
    else:
        common.need(all(value == 0 for value in deltas.values()), "Disabled observer performed measured work")
    blueprint_statistics = data.get("blueprint_statistics", {})
    if registered["blueprint"]:
        common.need(blueprint_statistics.get("effective") is True and blueprint_statistics.get("enabled") is True,
                    "Blueprint pilot did not actually display the backdrop")
    elif blueprint_statistics:
        common.need(blueprint_statistics.get("enabled") is False, "Blueprint contaminated an overlay/control arm")
    first = finite(data.get("measurement_started_unix_seconds"), "measurement_started_unix_seconds")
    last = finite(data.get("measurement_ended_unix_seconds"), "measurement_ended_unix_seconds")
    common.need(abs(last - first - seconds) < 0.25, "System clock moved during measured RSS alignment")
    memory = receipt.get("process", {}).get("memory", {})
    memory_samples = memory.get("samples", [])
    common.need(0 < len(memory_samples) <= 4096, "External memory witness is missing/unbounded")
    measurement_rss = [int(row["rss_bytes"]) for row in memory_samples if first <= finite(row.get("unix_seconds"), "RSS timestamp") <= last]
    common.need(len(measurement_rss) >= 2 and all(value > 0 for value in measurement_rss), "No measurement-window process RSS witness")
    common.need(memory.get("max_bytes") == max(row["rss_bytes"] for row in memory_samples), "External process peak does not replay")
    if registered["separated"]:
        common.need(data.get("single_injected_stall_ms") == 80 and len(frames) > 4.0 * ticks,
                    "Native/render separation and registered stall were not demonstrated")
        common.need(settings.get("native_sample_wake") is False, "Early sample wake defeated 2Hz control")
        observed_peaks = [float(row.get("netgraph", {}).get("frame_peak_ms", -1)) for row in data.get("observations", [])]
        common.need(observed_peaks and max(observed_peaks) >= 75.0, "Actual netgraph did not show the injected stall")
    else:
        common.need(data.get("single_injected_stall_ms") == 0, "A performance arm contained an injected stall")
    observer_ms = (deltas["processing_cpu_usec"] + deltas["draw_submission_cpu_usec"]) / 1000.0 / len(frames)
    extra = {}
    # Historical v2 receipts are immutable and did not have per-callback
    # observer witnesses. The successor registration requires them explicitly.
    if "observer_callback_regions_usec" in data:
        regions = data["observer_callback_regions_usec"]
        common.need(isinstance(regions, list) and len(regions) == len(frames)
                    and all(type(value) is int and value >= 0 for value in regions),
                    "Invalid observer callback-region population")
        common.need(sum(regions) == deltas["processing_cpu_usec"] + deltas["draw_submission_cpu_usec"],
                    "Per-callback observer elapsed regions do not reconcile to totals")
        for key in ("presentation_calls", "acquisition_wall_usec", "model_wall_usec",
                    "scheduled_phase_deferrals", "scheduled_phase_fallbacks"):
            deltas[key] = finite(observer_end.get(key), key) - finite(observer_start.get(key), key)
            common.need(deltas[key] >= 0, "Observer subregion/count moved backwards")
        common.need(registered["overlay"] or all(value == 0 for value in deltas.values()),
                    "Off performed new scheduled observer work")
        common.need(deltas["acquisition_wall_usec"] + deltas["model_wall_usec"] <= deltas["sampling_cpu_usec"],
                    "Acquisition/model subtotals exceed sampling region")
        if registered["overlay"]:
            common.need(deltas["presentation_calls"] > 0, "Enabled observer never presented")
        steps_start, steps_end = data.get("physical_step_start"), data.get("physical_step_end")
        common.need(type(steps_start) is int and type(steps_end) is int
                    and ((steps_start == steps_end == -1 or 0 <= steps_start <= steps_end)
                         if registered["workload"] != "actors"
                         else (steps_start >= 0 and steps_end > steps_start)), "Invalid Main-owned physical step witness")
        region_ms = [value / 1000.0 for value in regions]
        extra = {"observer_region_p50_ms": percentile(region_ms, 50),
                 "observer_region_p95_ms": percentile(region_ms, 95),
                 "observer_region_p99_ms": percentile(region_ms, 99),
                 "observer_region_max_ms": max(region_ms),
                 "rapier_steps_per_second": (steps_end - steps_start) / seconds if steps_start >= 0 else None,
                 "initial_frame_history_size": observer_start["frame_history_size"],
                 "final_frame_history_size": observer_end["frame_history_size"],
                 "initial_owner_history_size": observer_start["history_size"],
                 "final_owner_history_size": observer_end["history_size"],
                 "sampling_calls_per_second": deltas["sampling_calls"] / seconds,
                 "presentation_calls_per_second": deltas["presentation_calls"] / seconds,
                 "observer_region_scope": data["observer_callback_region_scope"]}
    return {**extra,"frame_count": len(frames), "engine_process_callbacks_per_second": len(frames) / seconds,
            "frame_p50_ms": percentile(frames, 50), "frame_p95_ms": percentile(frames, 95), "frame_p99_ms": percentile(frames, 99),
            "frame_max_ms": max(frames), "stalls_over_50ms": sum(value > 50.0 for value in frames), "native_steps_per_second": ticks / seconds,
            "material_publications_per_second": publications / seconds,
            "process_rss_measurement_median_bytes": statistics.median(measurement_rss),
            "process_rss_measurement_max_bytes": max(measurement_rss), "process_rss_measurement_samples": len(measurement_rss),
            "process_rss_whole_process_max_bytes": memory["max_bytes"],
            "godot_static_bytes": int(data["godot_static_bytes"]), "observer_counters_delta": deltas,
            "observer_cpu_mean_ms_per_frame": observer_ms,
            "observer_cpu_percent_wall": (deltas["processing_cpu_usec"] + deltas["draw_submission_cpu_usec"]) / (seconds * 10000.0)}


def _verify_mode_registration(registration):
    # Legacy v2 receipts predate presentation modes and retain their original
    # immutable scope. New registrations bind the exact mode and all budgets.
    if "presentation_mode" not in registration:
        return
    selected = registration["presentation_mode"]
    common.need(selected in MODE_BUDGETS, "Unknown registered presentation mode")
    budgets = registration.get("budgets", {})
    common.need(budgets.get("observer_cpu_mean_ms_per_frame") == MODE_BUDGETS[selected],
                "Registered mode budget differs from prospective policy")
    common.need(budgets.get("paired_median_frame_time_overhead_percent") == PAIRED_PERCENT_TARGET
                and budgets.get("paired_median_native_throughput_loss_percent") == PAIRED_PERCENT_TARGET,
                "Registered paired targets differ from the unchanged prospective policy")


def verify(directory):
    directory = Path(directory).resolve()
    registration = read_json(directory / "registration.json")
    common.need(registration.get("schema") == SCHEMA, "Wrong campaign registration schema")
    smoke = bool(registration.get("development_smoke", False))
    blueprint_pilot = bool(registration.get("blueprint_pilot", False))
    survey = bool(registration.get("breadth_survey", False))
    workloads = SURVEY_WORKLOADS if survey else WORKLOADS
    pair_count = SURVEY_PAIRS if survey else PAIRS
    common.need(not (smoke and blueprint_pilot), "Pilot and development smoke are distinct campaigns")
    common.need(registration.get("schedule") == schedule(smoke, blueprint_pilot, registration.get("presentation_mode"), survey), "Registered schedule differs from fixed balanced schedule")
    _verify_mode_registration(registration)
    common.need(registration.get("measurement_seconds") == (4.0 if smoke else DURATION), "Registered duration differs")
    common.need(registration.get("warmup_seconds") == WARMUP
                and registration.get("required_on_history_entries") == HISTORY_ENTRIES,
                "Registered full-history warmup policy differs")
    common.need(registration.get("pairs_per_workload") == (0 if smoke else (1 if blueprint_pilot else pair_count)), "Registered pair count differs")
    common.need(registration.get("engine", {}).get("version") == common.VERSION, "Unpinned registered engine")
    common.need(smoke or registration.get("source_inputs", {}).get("matches_committed_inputs") is True,
                "Full campaign did not execute committed source inputs")
    inputs = registration["source_inputs"]
    common.need(inputs["sha256"] == hashlib.sha256(canonical(inputs["files"])).hexdigest(), "Source-input manifest digest differs")
    common.need(not inputs["matches_committed_inputs"] or inputs.get("local_delta_paths") == [], "Committed-input claim contains local deltas")
    registration_hash = common.digest(directory / "registration.json")
    campaign = read_json(directory / "campaign.json")
    common.need(campaign.get("registration_sha256") == registration_hash, "Campaign registration bytes changed")
    recorded = campaign.get("arms", [])
    common.need(len(recorded) <= len(registration["schedule"]), "Unexpected additional arm")
    results, errors = [], []
    for index, item in enumerate(recorded):
        arm = registration["schedule"][index]
        common.need(item.get("id") == arm["id"], "Campaign order/arm identity differs from registration")
        arm_path = directory / arm["id"]
        receipt_path = arm_path / "receipt.json"
        common.need(common.digest(receipt_path) == item["receipt_sha256"], "Original arm receipt bytes changed")
        receipt = read_json(receipt_path)
        common.need(receipt.get("registration_sha256") == registration_hash and receipt.get("arm") == arm,
                    "Arm receipt lost registered identity")
        for name, digest in receipt.get("files", {}).items():
            common.need(name in ("process.log", "measurement.json", "workload.png"), "Unexpected arm artifact path")
            common.need(common.digest(arm_path / name) == digest, "Original artifact bytes changed: " + name)
        common.need(receipt.get("files", {}).get("process.log") == receipt["process"]["log_sha256"], "Process log is not bound")
        record = {"id": arm["id"], "registered": arm, "receipt_sha256": item["receipt_sha256"]}
        try:
            common.need(receipt["process"].get("exit_code") == 0 and receipt["process"].get("timed_out") is False,
                        "Original process failed or timed out")
            log = (arm_path / "process.log").read_text(encoding="utf-8", errors="replace")
            common.need("SCRIPT ERROR:" not in log and "\nERROR:" not in log and "Parse Error:" not in log,
                        "Original process log contains an engine/script error")
            common.need("measurement.json" in receipt["files"], "Measurement receipt is absent")
            data = read_json(arm_path / "measurement.json")
            common.need(data.get("source_commit") == registration["source"]["source_commit"], "Measured source commit differs")
            common.need(data.get("settings", {}).get("requested_measurement_seconds") == registration["measurement_seconds"],
                        "Actual duration differs from registration")
            if registration.get("observer_callback_witness") is True:
                common.need("observer_callback_regions_usec" in data, "Registered observer callback witness absent")
            record["metrics"] = _arm_metrics(data, receipt, arm)
            record["matching_identity"] = {key: data[key] for key in ("setup_sha256", "extent", "camera_origin", "camera_size",
                "viewport", "actors", "bodies", "settings", "engine", "platform", "renderer", "adapter")}
            record["matching_identity"]["blueprint"] = data["blueprint"]
            record["status"] = "pass"
        except (ValueError, KeyError, TypeError) as exc:
            record.update(status="failed", error=str(exc))
            errors.append(arm["id"] + ": " + str(exc))
        results.append(record)
    if len(recorded) != len(registration["schedule"]):
        errors.append(f"Campaign incomplete: {len(recorded)}/{len(registration['schedule'])} arms recorded")
    common.need(campaign.get("source_inputs_after_sha256") in (None, registration["source_inputs"]["sha256"]),
                "Source inputs changed while campaign was running")
    if campaign.get("source_inputs_after_sha256") is None:
        errors.append("Final source-input continuity check is absent")
    common.need(campaign.get("runtime_after") in (None, registration["runtime"]), "Retained runtimes changed during the campaign")
    if campaign.get("runtime_after") is None:
        errors.append("Final runtime continuity check is absent")
    common.need(campaign.get("engine_after_sha256") in (None, registration["engine"]["sha256"]), "Engine bytes changed during the campaign")
    if campaign.get("engine_after_sha256") is None:
        errors.append("Final engine continuity check is absent")
    # The standalone verifier checks pairing as well as individual process
    # validity, so package verification cannot admit unlike workload pairs.
    if not smoke:
        by_id = {row["id"]: row for row in results}
        comparisons = [("blueprint-pilot-off", "blueprint-pilot-on", "Blueprint pilot")] if blueprint_pilot else [
            (f"{workload}-pair{pair}-off", f"{workload}-pair{pair}-on", f"{workload} pair {pair}")
            for workload in workloads for pair in range(1, pair_count + 1)]
        for off_id, on_id, label in comparisons:
            off, on = by_id.get(off_id, {}), by_id.get(on_id, {})
            if off.get("status") == "pass" and on.get("status") == "pass":
                off_identity, on_identity = dict(off["matching_identity"]), dict(on["matching_identity"])
                if blueprint_pilot:
                    off_identity.pop("blueprint")
                    on_identity.pop("blueprint")
                if off_identity != on_identity:
                    errors.append(label + ": OFF/ON workload/settings identity differs")
    return {"schema": SCHEMA, "registration": registration, "registration_sha256": registration_hash,
            "arms": results, "errors": errors, "functional_status": "pass" if not errors else "failed_or_incomplete"}


def reduce(directory):
    directory = Path(directory).resolve()
    verified = verify(directory)
    registration = verified["registration"]
    workloads = {}
    survey = bool(registration.get("breadth_survey", False))
    workload_names = SURVEY_WORKLOADS if survey else WORKLOADS
    pair_count = SURVEY_PAIRS if survey else PAIRS
    if not registration["development_smoke"] and not registration["blueprint_pilot"]:
        by_id = {row["id"]: row for row in verified["arms"]}
        for workload in workload_names:
            pairs = []
            for pair in range(1, pair_count + 1):
                off = by_id.get(f"{workload}-pair{pair}-off", {})
                on = by_id.get(f"{workload}-pair{pair}-on", {})
                if off.get("status") != "pass" or on.get("status") != "pass":
                    continue
                if off["matching_identity"] != on["matching_identity"]:
                    continue
                a, b = off["metrics"], on["metrics"]
                pairs.append({"pair": pair,
                              "frame_p50_overhead_percent": 100.0 * (b["frame_p50_ms"] / a["frame_p50_ms"] - 1.0),
                              "frame_p95_overhead_percent": 100.0 * (b["frame_p95_ms"] / a["frame_p95_ms"] - 1.0),
                              "frame_p99_overhead_percent": 100.0 * (b["frame_p99_ms"] / a["frame_p99_ms"] - 1.0),
                              "native_throughput_loss_percent": (100.0 * (1.0 - b["native_steps_per_second"] / a["native_steps_per_second"]) if a["native_steps_per_second"] > 0 else None),
                              "rss_median_delta_mib": (b["process_rss_measurement_median_bytes"] - a["process_rss_measurement_median_bytes"]) / 1048576.0,
                              "off": a, "on": b})
            entry = {"pairs": pairs, "paired_count": len(pairs)}
            if len(pairs) == pair_count:
                for metric in ("frame_p50_overhead_percent", "frame_p95_overhead_percent", "frame_p99_overhead_percent", "native_throughput_loss_percent", "rss_median_delta_mib"):
                    entry[metric] = paired_description([row[metric] for row in pairs], pair_count) if all(row[metric] is not None for row in pairs) else None
                observer = [row["on"]["observer_cpu_mean_ms_per_frame"] for row in pairs]
                entry["observer_cpu_mean_ms_per_frame"] = describe(observer)
                entry["targets"] = {
                    "observer_cpu": "within_budget" if max(observer) <= registration["budgets"]["observer_cpu_mean_ms_per_frame"] else "above_budget",
                    "frame_p50": _target(entry["frame_p50_overhead_percent"]["descriptive_bootstrap95"]),
                    "native_throughput": _target(entry["native_throughput_loss_percent"]["descriptive_bootstrap95"]) if entry["native_throughput_loss_percent"] else "not_applicable_paused_control"}
                if survey:
                    entry["targets"]["acceptance"] = "not_qualified_two_pair_descriptive_survey"
            else:
                entry["targets"] = {"status": "not_qualified_incomplete_pairs"}
            workloads[workload] = entry
    blueprint_result = {}
    if registration["blueprint_pilot"] and len(verified["arms"]) == 2 and all(arm["status"] == "pass" for arm in verified["arms"]):
        off, on = verified["arms"]
        off_identity, on_identity = dict(off["matching_identity"]), dict(on["matching_identity"])
        off_identity.pop("blueprint")
        on_identity.pop("blueprint")
        if off_identity != on_identity:
            blueprint_result = {"status": "unqualified_mismatched_pair"}
        else:
            a, b = off["metrics"], on["metrics"]
            blueprint_result = {"status": "single_pair_descriptive_only", "off": a, "on": b,
                "frame_p50_overhead_percent": 100.0 * (b["frame_p50_ms"] / a["frame_p50_ms"] - 1.0),
                "frame_p95_overhead_percent": 100.0 * (b["frame_p95_ms"] / a["frame_p95_ms"] - 1.0),
                              "frame_p99_overhead_percent": 100.0 * (b["frame_p99_ms"] / a["frame_p99_ms"] - 1.0),
                "native_throughput_loss_percent": (100.0 * (1.0 - b["native_steps_per_second"] / a["native_steps_per_second"]) if a["native_steps_per_second"] > 0 else None),
                "rss_median_delta_mib": (b["process_rss_measurement_median_bytes"] - a["process_rss_measurement_median_bytes"]) / 1048576.0,
                "uncertainty": "One fixed-order OFF/ON pair; no replication or inferred direction, confidence interval, equivalence or target pass"}
    status = "development_smoke_only" if registration["development_smoke"] and not verified["errors"] else (
        "blueprint_pilot_descriptive_only" if registration["blueprint_pilot"] and not verified["errors"] else (
        ("breadth_survey_descriptive_only" if survey else "functional_campaign_complete") if not verified["errors"] else "failed_or_incomplete"))
    result = {"schema": SCHEMA, "status": status, "registration_sha256": verified["registration_sha256"],
              "source": registration["source"], "presentation_mode": registration.get("presentation_mode", "compact"), "source_inputs_sha256": registration["source_inputs"]["sha256"],
              "engine": registration["engine"], "runtime": registration["runtime"], "errors": verified["errors"],
              "workloads": workloads, "blueprint_pilot": blueprint_result, "arms": verified["arms"], "budgets": registration["budgets"],
              "scope": "Matched graphical host observations; not monitor scanout, owner NVIDIA acceptance, or statistical equivalence",
              "observer_timing_scope": "CPU-side elapsed wall time; not OS CPU consumption. Processing includes scheduled sampling; do not add sampling twice.",
              "uncertainty": f"{pair_count} balanced pairs per workload; paired ranges and exhaustive descriptive percentile bootstrap. An interval crossing a target is inconclusive. Two-pair surveys do not qualify acceptance."}
    common.write_json(directory / "summary.json", result)
    lines = ["# Workbench netgraph matched measurement", "", f"Status: **{status}**", "",
             f"Source `{registration['source']['source_commit']}`; tree `{registration['source']['source_tree']}`.", "",
             "These are graphical host measurements. Engine/process cadence is not physical display cadence. "
             f"Observer CPU regions exclude GPU work. {pair_count} paired processes provide descriptive uncertainty only.", "",
             "| Workload | Pairs | Median frame p50 effect | Native throughput loss | Observer CPU ms/frame |",
             "| --- | ---: | ---: | ---: | ---: |"]
    for name, value in workloads.items():
        def effect(key):
            data = value.get(key)
            if data is None and name == "paused_small" and key == "native_throughput_loss_percent":
                return "N/A (paused control)"
            return "unqualified" if not data else f"{data['median']:+.2f}% [{data['descriptive_bootstrap95'][0]:+.2f}, {data['descriptive_bootstrap95'][1]:+.2f}]"
        cpu = value.get("observer_cpu_mean_ms_per_frame", {}).get("median")
        cpu_text = "unqualified" if cpu is None else f"{cpu:.4f}"
        lines.append(f"| {name} | {value['paired_count']} | {effect('frame_p50_overhead_percent')} | {effect('native_throughput_loss_percent')} | {cpu_text} |")
    lines += ["", "Full per-arm p50/p95/p99 intervals, publication cadence, process RSS, Godot allocation counts, "
              "paired ranges, targets and original failures are in summary.json. RSS during the measured window "
              "is separate from the whole-process peak, which also includes startup and teardown.", ""]
    if result["errors"]:
        lines += ["## Retained failures", ""] + ["- " + error for error in result["errors"]] + [""]
    if blueprint_result.get("status") == "single_pair_descriptive_only":
        lines += ["## Blueprint pilot", "", "One separate OFF/ON pair, with netgraph OFF; descriptive only. "
                  f"Frame p50 effect {blueprint_result['frame_p50_overhead_percent']:+.2f}%; "
                  f"native throughput loss {blueprint_result['native_throughput_loss_percent']:+.2f}%. "
                  "No repeatability or directional effect is established.", ""]
    (directory / "summary.md").write_text("\n".join(lines), encoding="utf-8")
    return result


def run(args):
    source, engine, output = args.source.resolve(), args.godot.resolve(), args.output.resolve()
    common.need(source == common.ROOT.resolve(), "Run the measurement driver from the measured checkout; foreign driver/source mixtures are refused")
    common.need(not output.exists() or not any(output.iterdir()), "Use a new empty output directory; original attempts are immutable")
    output.mkdir(parents=True, exist_ok=True)
    version = subprocess.check_output([str(engine), "--version"], timeout=30).decode().strip()
    common.need(version == common.VERSION, "Exact Godot 4.7 runtime is required")
    inputs = source_inputs(source)
    common.need(args.smoke or inputs["matches_committed_inputs"], "Commit the measured source before a full campaign; --smoke explicitly permits local development inputs")
    source_identity = common.identity(source)
    registration = {"schema": SCHEMA, "mission": common.MISSION, "registered_unix_seconds": time.time(),
        "development_smoke": args.smoke, "blueprint_pilot": args.blueprint_pilot, "presentation_mode": args.mode, "breadth_survey": args.survey, "source": source_identity, "source_inputs": inputs,
        "observer_callback_witness": True,
        "runtime": common.runtime(source), "engine": {"version": version, "sha256": common.digest(engine), "bytes": engine.stat().st_size},
        "host": {"platform": common.platform(), "os": host_platform.platform(), "machine": host_platform.machine(),
                 "logical_cpus": os.cpu_count()}, "schedule": schedule(args.smoke, args.blueprint_pilot, args.mode, args.survey),
        "pairs_per_workload": 0 if args.smoke else (1 if args.blueprint_pilot else (SURVEY_PAIRS if args.survey else PAIRS)), "measurement_seconds": 4.0 if args.smoke else DURATION,
        "warmup_seconds": WARMUP, "required_on_history_entries": HISTORY_ENTRIES, "native_worker_request": 2,
        "budgets": {"observer_cpu_mean_ms_per_frame": MODE_BUDGETS[args.mode], "paired_median_frame_time_overhead_percent": PAIRED_PERCENT_TARGET,
                    "paired_median_native_throughput_loss_percent": PAIRED_PERCENT_TARGET,
                    "uncertainty_rule": "Descriptive95 interval crossing target is inconclusive; no physical-owner or equivalence claim"},
        "failure_policy": "Stop after the first failed original arm; retain its process/data/log evidence; never overwrite or silently retry"}
    common.write_json(output / "registration.json", registration)
    registration_hash = common.digest(output / "registration.json")
    campaign = {"schema": SCHEMA, "registration_sha256": registration_hash, "arms": []}
    common.write_json(output / "campaign.json", campaign)
    for arm in registration["schedule"]:
        folder = output / arm["id"]
        folder.mkdir()
        env = common.environment(source, folder / "profile", source_identity=source_identity)
        argv = common.engine_flags(engine, source) + ["--script", "res://tests/measure_workbench_netgraph.gd", "--",
            "--wb-evidence=" + str(folder), "--wb-workload=" + arm["workload"],
            "--wb-overlay=" + ("on" if arm["overlay"] else "off"), "--wb-duration=" + str(registration["measurement_seconds"]),
            "--wb-blueprint=" + ("on" if arm["blueprint"] else "off"),
            "--wb-mode=" + args.mode]
        if arm["separated"]:
            argv.append("--wb-separated")
        print(json.dumps({"starting": arm["id"], "ordinal": len(campaign["arms"]) + 1, "registered_arms": len(registration["schedule"])}), flush=True)
        process = common.execute(argv, folder / "process.log", env, timeout=240, cwd=source)
        files = {name: common.digest(folder / name) for name in ("process.log", "measurement.json", "workload.png") if (folder / name).is_file()}
        receipt = {"schema": SCHEMA, "registration_sha256": registration_hash, "arm": arm, "process": process, "files": files}
        common.write_json(folder / "receipt.json", receipt)
        campaign["arms"].append({"id": arm["id"], "receipt_sha256": common.digest(folder / "receipt.json")})
        common.write_json(output / "campaign.json", campaign)
        print(json.dumps({"finished": arm["id"], "exit_code": process["exit_code"], "seconds": process["seconds"]}), flush=True)
        if process["exit_code"] != 0 or process["timed_out"] or "measurement.json" not in files:
            break
        try:
            data = read_json(folder / "measurement.json")
            common.need("observer_callback_regions_usec" in data, "Registered observer callback witness absent")
            _arm_metrics(data, receipt, arm)
        except (ValueError, KeyError, TypeError) as exc:
            print(json.dumps({"verification_failed": arm["id"], "error": str(exc)}), flush=True)
            break
    campaign["source_inputs_after_sha256"] = source_inputs(source)["sha256"]
    campaign["runtime_after"] = common.runtime(source)
    campaign["engine_after_sha256"] = common.digest(engine)
    common.write_json(output / "campaign.json", campaign)
    return reduce(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    launch = commands.add_parser("run")
    launch.add_argument("--source", type=Path, default=common.ROOT)
    launch.add_argument("--godot", type=Path, required=True)
    launch.add_argument("--output", type=Path, required=True)
    launch.add_argument("--mode", choices=tuple(MODE_BUDGETS), default="compact", help="registered observer mode; each full campaign retains four balanced pairs per workload")
    mode = launch.add_mutually_exclusive_group()
    mode.add_argument("--smoke", action="store_true", help="two ON/control arms with short measured windows and the full-history warmup; not matched performance qualification")
    mode.add_argument("--survey", action="store_true", help="separate two-balanced-pair Compact breadth survey: paused512, active2048, continuing material publication; descriptive only")
    mode.add_argument("--blueprint-pilot", action="store_true", help="separate one-pair blueprint OFF/ON pilot with netgraph OFF; descriptive only")
    for command in ("verify", "reduce"):
        entry = commands.add_parser(command)
        entry.add_argument("directory", type=Path)
    args = parser.parse_args()
    try:
        result = run(args) if args.command == "run" else (verify(args.directory) if args.command == "verify" else reduce(args.directory))
        print(json.dumps({"status": result.get("status", result.get("functional_status")), "errors": result["errors"]}, indent=2))
        return 1 if result["errors"] else 0
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError) as exc:
        print("WB_NETGRAPH_BENCHMARK: " + str(exc), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
