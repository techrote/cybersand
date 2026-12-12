#!/usr/bin/env python3
"""Reject incomplete or unmatched domain ABBA observations; never admission."""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path
import statistics

ORDER = ["on", "off", "off", "on"]
WINDOWS = [("warmup", 8, False), ("paused", 32, True),
           ("post_step_1", 8, True), ("post_step_2", 8, True)]
STABLE = ("tick", "texture_id", "previous_texture_id", "texture_rid", "previous_texture_rid",
          "shader_id", "uploaded_serial", "uploaded_revision", "domain_publications", "domain_classified_bytes")


def require(value, message):
    if not value:
        raise ValueError(message)


def integer(value, minimum=0):
    return type(value) is int and minimum <= value <= (1 << 63) - 1


def strict_json(raw):
    def unique_object(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result

    def finite_float(token):
        value = float(token)
        require(math.isfinite(value), "Non-finite JSON number")
        return value

    def reject_constant(token):
        raise ValueError("Non-finite JSON constant: " + token)

    result = json.loads(raw, object_pairs_hook=unique_object, parse_float=finite_float,
                        parse_constant=reject_constant)
    require(isinstance(result, dict), "Diagnostic JSON must be an object")
    return result


def require_counters(record, fields):
    require(isinstance(record, dict) and all(integer(record.get(key)) for key in fields),
            "Missing, non-integer or negative raw counter: " + ", ".join(fields))


def percentile(values, fraction):
    return sorted(values)[math.ceil(len(values) * fraction) - 1]


def readback(path: Path, *, expected_source: str, expected_native: str, expected_observer: str):
    with Path(path).open("rb") as handle:
        raw = handle.read(16 * 1024 * 1024 + 1)
    require(len(raw) <= 16 * 1024 * 1024, "Diagnostic result exceeded16MiB bound")
    result = strict_json(raw)
    require(result.get("schema") == "cybersand.material-domain.abba.v1", "Unknown diagnostic schema")
    require(result.get("complete") is True and result.get("ok") is True and result.get("failures") == [],
            "Diagnostic did not complete all controls")
    require(result.get("admission") is False and result.get("original_mature_qualified") is False,
            "Diagnostic cannot claim original admission")
    require(result.get("source") == expected_source and result.get("observer_sha256") == expected_observer,
            "Diagnostic source identity differs")
    source = result.get("source_identity", {})
    require(source.get("source_sha") == expected_source and source.get("native_sha256") == expected_native
            and source.get("expected_native_sha256") == expected_native, "Source/runtime producer differs")
    environment = result.get("environment", {})
    require(environment.get("platform") == environment.get("display") == "Windows"
            and environment.get("driver") == "opengl3_angle" and environment.get("adapter")
            and environment.get("cpu") and integer(environment.get("logical_cpus"), 1),
            "Actual Windows ANGLE/CPU context missing")
    require(environment.get("window_size") == [1600, 900] and environment.get("physics_ticks") == 60
            and environment.get("native_workers") == 1, "Original window/native/pacing controls changed")
    profiles = environment.get("profiles", {})
    require(set(profiles) == {"APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME",
                              "XDG_CONFIG_HOME", "XDG_CACHE_HOME"} and all(profiles.values()),
            "Seven owned profile roots missing")
    cohorts = result.get("cohorts", [])
    require(result.get("order") == ORDER and len(cohorts) == 4, "Balanced ON/OFF/OFF/ON incomplete")
    require(all(integer(row.get(key), -(1 << 63)) and row[key] != 0
                for row in cohorts for key in ("host_id", "worker_id")),
            "Main/worker identities must be nonzero signed64 integers")
    require(len({row.get("host_id") for row in cohorts}) == len({row.get("worker_id") for row in cohorts}) == 4,
            "Four independent ordinary Main/worker lifetimes required")
    expected_image = None
    expected_final_image = None
    expected_controls = None
    pooled = {"on": [], "off": []}
    summaries = []
    for index, cohort in enumerate(cohorts):
        arm = ORDER[index]
        require(cohort.get("index") == index and cohort.get("arm") == arm and cohort.get("complete") is True
                and cohort.get("natural_host_retirement") is True and cohort.get("pending") == {},
                "Cohort identity, terminal state or natural retirement differs")
        generation = cohort.get("generation")
        require(integer(generation, 1), "Missing actual native generation")
        controls = cohort.get("controls_before", {})
        after = cohort.get("controls_after", {})
        for control in (controls, after):
            require(control.get("environment") == environment, "Host/render/profile controls changed")
            require(control.get("world_extent") == control.get("view_size") == [2048, 1024]
                    and control.get("render_channels") == 2 and control.get("image_format") == 3,
                    "Original full-size RG8 fixture changed")
            domain = control.get("domain", {})
            require(domain.get("active") is (arm == "on")
                    and domain.get("absent_families") == (7 if arm == "on" else 0), "Actual mask7/original program mismatch")
            require(type(control.get("root_hdr_2d")) is bool and type(control.get("main_hdr_2d")) is bool
                    and isinstance(control.get("palette_cache"), dict) and control["palette_cache"].get("reason")
                    and isinstance(control.get("palette"), dict), "Actual HDR/cache/provenance observation missing")
        image_keys = ("image_sha256", "current_bytes_sha256", "previous_bytes_sha256")
        image = tuple(controls.get(key) for key in image_keys)
        final_image = tuple(after.get(key) for key in image_keys)
        require(all(isinstance(value, str) and len(value) == 64 and set(value) <= set("0123456789abcdef")
                    for value in image + final_image), "Actual immutable input hashes absent")
        require(image[0] == image[1] and final_image[0] == final_image[1],
                "CPU image and current immutable publication differ")
        if expected_image is None:
            expected_image = image
            expected_final_image = final_image
        require(image == expected_image, "ABBA arms did not start from identical current/previous bytes")
        require(final_image == expected_final_image, "ABBA arms did not finish two Steps with identical current/previous bytes")
        require(controls.get("material_lut_id") == after.get("material_lut_id")
                and controls.get("material_program_id") == after.get("material_program_id"), "Live appearance resource replaced")
        live_keys = ("root_hdr_2d", "main_hdr_2d", "camera", "palette_cache_requested", "water_presentation_mode",
                     "structured_detail", "publication_mode", "vapour_enabled", "vapour_history_possible",
                     "vapour_strength", "particle_sources_absent")
        live = {key: controls[key] for key in live_keys}
        require(live == {key: after[key] for key in live_keys}, "Live presentation controls changed during cohort")
        live["cache"] = {key: controls["palette_cache"][key] for key in ("active", "reason", "rendering_contract")}
        require(live["cache"] == {key: after["palette_cache"][key] for key in live["cache"]}, "Cache path changed during cohort")
        if expected_controls is None:
            expected_controls = live
        require(live == expected_controls, "ON/OFF changed unrelated live appearance/cache controls")
        windows = cohort.get("windows", [])
        require(len(windows) == 4 and len(cohort.get("steps", [])) == 2, "Window or original Step population changed")
        interval_values, guard_per_frame, observer_values = [], [], []
        for window, (phase, count, measured) in zip(windows, WINDOWS):
            require((window.get("phase"), window.get("requested"), window.get("measured")) == (phase, count, measured)
                    and window.get("complete") is True and len(window.get("rows", [])) == count,
                    "Missing/altered natural window")
            anchor = previous = window["anchor"]
            identity_fields = ("texture_id", "previous_texture_id", "texture_rid", "previous_texture_rid", "shader_id")
            raw_counters = tuple(dict.fromkeys(tuple(key for key in STABLE if key not in identity_fields) + (
                "time_usec", "process_frame", "rendered_frame", "native_generation", "snapshot_render_generation",
                "uploaded_generation", "upload_record_generation", "snapshot_tick", "upload_record_tick",
                "upload_record_serial", "upload_completed_usec", "domain_calls", "domain_elapsed_usec")))
            require_counters(anchor, raw_counters)
            require(all(integer(anchor.get(key), -(1 << 63)) and anchor[key] != 0 for key in identity_fields),
                    "Anchor resource identities must be nonzero signed64 integers")
            for row_index, row in enumerate(window["rows"]):
                require_counters(row, raw_counters + ("index", "previous_time_usec", "interval_usec", "observation_elapsed_usec"))
                require(all(integer(row.get(key), -(1 << 63)) and row[key] != 0 for key in identity_fields),
                        "Returned resource identities must be nonzero signed64 integers")
                require(row.get("index") == row_index and row.get("domain_requested") is (arm == "on"), "Frame index/arm differs")
                require(row.get("paused") is True and row.get("step_pending") is False
                        and row.get("worker_failed") is False and row.get("snapshot_failed") is False
                        and row.get("world_visible") is True and row.get("processing") is True, "Unhealthy Main in timed window")
                require(row.get("current_alias_matches") is True and row.get("previous_alias_matches") is True
                        and (arm != "on" or row.get("domain_reason") == "exact_current_previous_domain"),
                        "Actual shader/history binding differs")
                require(row.get("cache_active") == live["cache"]["active"] and row.get("cache_reason") == live["cache"]["reason"],
                        "Cache path changed in timed window")
                require(all(row.get(key) == generation for key in ("native_generation", "snapshot_render_generation",
                            "uploaded_generation", "upload_record_generation")), "Current/native/upload generation mismatch")
                require(row.get("tick") == row.get("snapshot_tick") and row.get("upload_record_tick", -1) <= row["tick"]
                        and row.get("upload_record_serial") == row.get("uploaded_serial")
                        and row.get("upload_event") == "texture_upload" and integer(row.get("upload_completed_usec"), 1),
                        "Actual returned publication identity mismatch")
                require(all(row.get(key) == anchor.get(key) for key in STABLE), "Timed paused window changed input/publication")
                require(row.get("rendered_frame") == previous.get("rendered_frame") + 1
                        and row.get("process_frame") > previous.get("process_frame"), "Non-natural or skipped returned frame")
                require(integer(row.get("interval_usec"), 1) and row["time_usec"] - row["previous_time_usec"] == row["interval_usec"],
                        "Invalid raw monotonic interval")
                require(row["previous_time_usec"] == previous["time_usec"], "Unmatched adjacent timestamps")
                require(row.get("domain_calls") > previous.get("domain_calls")
                        and row.get("domain_elapsed_usec") >= previous.get("domain_elapsed_usec")
                        and integer(row.get("observation_elapsed_usec")), "Missing bounded elapsed-call observation")
                if measured:
                    interval_values.append(row["interval_usec"] / 1000.0)
                    guard_per_frame.append((row["domain_elapsed_usec"]-previous["domain_elapsed_usec"]) / 1000.0)
                    observer_values.append(row["observation_elapsed_usec"] / 1000.0)
                previous = row
        for step_index, step in enumerate(cohort["steps"], 1):
            require_counters(step, ("index",))
            require_counters(step.get("before"), ("tick", "uploaded_serial", "upload_record_tick", "upload_completed_usec"))
            require_counters(step.get("after_ack"), ("tick",))
            require_counters(step.get("original_sample"), ("tick",))
            require_counters(step.get("publication"), ("submitted_bytes",))
            require(step.get("index") == step_index and step.get("acknowledged") is True
                    and step.get("new_upload_observed") is True, "Original Step did not reach a new complete upload")
            require(step["after_ack"]["tick"] == step["before"]["tick"] + 1
                    and step["original_sample"]["tick"] == step["after_ack"]["tick"], "Step dropped or duplicated native work")
            last = windows[step_index+1]["rows"][-1]
            require(last["tick"] == step["after_ack"]["tick"]
                    and last["uploaded_serial"] > step["before"]["uploaded_serial"]
                    and last["upload_record_tick"] > step["before"]["upload_record_tick"]
                    and last["upload_completed_usec"] > step["before"]["upload_completed_usec"],
                    "Step's new-upload claim lacks matching raw returned identities")
            require(step.get("publication", {}).get("submitted_bytes") == 4194304, "Full4MiB publication not observed")
        pooled[arm].extend(interval_values)
        summaries.append({"index": index, "arm": arm, "intervals": len(interval_values),
                          "median_ms": statistics.median(interval_values), "p95_ms": percentile(interval_values, .95),
                          "guard_elapsed_per_frame_median_ms": statistics.median(guard_per_frame),
                          "observation_elapsed_median_ms": statistics.median(observer_values),
                          "controls_before": controls, "controls_after": after})
    return {"schema": "cybersand.material-domain.abba-readback.v1", "ok": True,
            "source": expected_source, "native_sha256": expected_native, "result_sha256": hashlib.sha256(raw).hexdigest(),
            "environment": environment, "cohorts": summaries,
            "arms": {arm: {"intervals": len(values), "median_ms": statistics.median(values),
                             "p95_ms": percentile(values, .95)} for arm, values in pooled.items()},
            "admission": False, "original_mature_qualified": False,
            "scope": "Correlated warm seed-frame observations from two cohorts per arm. Guard/observer elapsed calls include descheduling; no ownCPU/GPU/cold/physical inference."}
