#!/usr/bin/env python3
"""Reject unmatched regional ABBA or unexecuted reuse; never admission."""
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
          "shader_id", "uploaded_serial", "uploaded_revision", "domain_publications", "domain_classified_bytes", "region_fills", "region_fill_returns")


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
    require(result.get("schema") == "cybersand.static-region.abba.v1", "Unknown diagnostic schema")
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
    require(result.get("population") == "authored_seed_after_one_native_preparation_tick",
            "Measured population must identify the genuine preparation tick")
    require_counters(result, ("preparation_steps", "observed_steps", "native_steps_total"))
    require((result["preparation_steps"], result["observed_steps"], result["native_steps_total"]) == (4, 8, 12),
            "All four preparation and eight observed Steps must be accounted")
    cohorts = result.get("cohorts", [])
    require(result.get("order") == ORDER and len(cohorts) == 4, "Balanced ON/OFF/OFF/ON incomplete")
    require(all(integer(row.get(key), -(1 << 63)) and row[key] != 0
                for row in cohorts for key in ("host_id", "worker_id")),
            "Main/worker identities must be nonzero signed64 integers")
    require(len({row.get("host_id") for row in cohorts}) == len({row.get("worker_id") for row in cohorts}) == 4,
            "Four independent ordinary Main/worker lifetimes required")
    expected_preparation_image = None
    expected_image = None
    expected_final_image = None
    expected_controls = None
    pooled = {"on": [], "off": []}
    summaries = []
    for index, cohort in enumerate(cohorts):
        arm = ORDER[index]
        require(cohort.get("index") == index and cohort.get("arm") == arm and cohort.get("complete") is True
                and cohort.get("natural_host_retirement") is True and cohort.get("pending") == {}
                and cohort.get("missing_guard_refused") is True,
                "Cohort identity, terminal state or natural retirement differs")
        generation = cohort.get("generation")
        require(integer(generation, 1), "Missing actual native generation")
        controls = cohort.get("controls_before", {})
        after = cohort.get("controls_after", {})
        preparation = cohort.get("preparation", {})
        require(preparation.get("kind") == "one_original_step_after_install"
                and preparation.get("complete") is True and preparation.get("acknowledged") is True
                and preparation.get("controls_after") == controls,
                "Missing or unmatched genuine history-preparation Step")
        prep_before = preparation.get("before", {})
        prep_return = preparation.get("after_return", {})
        prep_controls = preparation.get("controls_before", {})
        prep_fields = ("tick", "snapshot_tick", "rendered_frame", "native_generation", "uploaded_generation",
                       "snapshot_render_generation", "upload_record_generation", "uploaded_serial",
                       "upload_record_serial", "upload_record_tick", "upload_completed_usec")
        require_counters(prep_before, prep_fields)
        require_counters(prep_return, prep_fields)
        require_counters(preparation.get("after_ack"), ("tick",))
        require_counters(preparation.get("original_sample"), ("tick",))
        require_counters(preparation.get("publication"), ("submitted_bytes",))
        require(prep_before["tick"] == prep_before["snapshot_tick"] == 0
                and preparation["after_ack"]["tick"] == preparation["original_sample"]["tick"] == 1
                and prep_return["tick"] == prep_return["snapshot_tick"] == prep_return["upload_record_tick"] == 1,
                "Preparation did not perform exactly the authored seed's first native tick")
        for raw_sample in (prep_before, prep_return):
            require(all(raw_sample[key] == generation for key in ("native_generation", "uploaded_generation",
                        "snapshot_render_generation", "upload_record_generation"))
                    and raw_sample["upload_record_serial"] == raw_sample["uploaded_serial"]
                    and raw_sample.get("current_alias_matches") is True and raw_sample.get("previous_alias_matches") is True,
                    "Preparation's native/current/previous/upload identities differ")
        require(prep_return["rendered_frame"] > prep_before["rendered_frame"]
                and prep_return["uploaded_serial"] > prep_before["uploaded_serial"]
                and prep_return["upload_completed_usec"] > prep_before["upload_completed_usec"] > 0
                and preparation["publication"]["submitted_bytes"] == 4194304,
                "Preparation lacks a new full publication on a naturally returned frame")
        require(prep_controls.get("environment") == environment
                and prep_controls.get("world_extent") == prep_controls.get("view_size") == [2048, 1024]
                and prep_controls.get("render_channels") == 2 and prep_controls.get("image_format") == 3,
                "Preparation changed the original fixture or execution environment")
        for control in (controls, after):
            require(control.get("environment") == environment, "Host/render/profile controls changed")
            require(control.get("world_extent") == control.get("view_size") == [2048, 1024]
                    and control.get("render_channels") == 2 and control.get("image_format") == 3,
                    "Original full-size RG8 fixture changed")
            domain = control.get("domain", {})
            require(domain.get("active") is False and domain.get("absent_families") == 0
                    and control.get("domain_requested") is True and control.get("domain_policy") == "startup"
                    and control.get("region_requested") is (arm == "on") and control.get("trace_requested") is False,
                    "Regional arms changed the explicit startup material-domain policy or trace")
            palette = control.get("palette", {})
            require(palette.get("variant") == "angle_bounded_crossfade" and palette.get("program_specialization") == "none"
                    and palette.get("absent_material_families") == 0 and palette.get("source_bound") is True
                    and palette.get("source_file_bound") is True
                    and palette.get("source_sha256") == "f22a24af39254208b7d6d08a71524daf40a22adcfc272b3ff5a77447acfd770f"
                    and palette.get("variant_sha256") == "ae21e666138444f49c50656ea82980f3187f050006b9e2b6145b6bf79c857ba2",
                    "Regional arms did not retain the exact same original generic bounded program")
            region = control.get("region", {})
            require_counters(region, ("halo", "max_storage_texels", "fills", "guarded_fill_returns", "guarded_reuse_returns"))
            require(region.get("active") is (arm == "on") and region.get("pending_draw") is False
                    and region.get("halo") == 8 and region.get("max_storage_texels") == 1048576,
                    "Actual regional activity/capacity differs")
            require(control.get("root_hdr_2d") is True and control.get("main_hdr_2d") is True,
                    "Actual HDR destination required")
            if arm == "on":
                pixels = control.get("content_pixels", [])
                require(len(pixels) == 2 and all(type(v) in (int, float) and math.isfinite(v) and v > 0 for v in pixels),
                        "Actual content area missing")
                budget = math.floor(min(1048576, pixels[0] * pixels[1] * .75 - 1))
                size = [1024, min(512, budget // 2048)]
                require(size[1] >= 8 and region.get("logical_size") == size
                        and region.get("storage_size") == [size[0] * 2, size[1]]
                        and integer(region.get("fills"), 1) and integer(region.get("guarded_fill_returns"), 1)
                        and integer(region.get("guarded_reuse_returns"), 1),
                        "Requested region lacks actual bounded fills and returned reuse")
            else:
                require(all(region.get(key) == 0 for key in ("fills", "guarded_fill_returns", "guarded_reuse_returns")),
                        "OFF arm performed regional work")
            require(type(control.get("root_hdr_2d")) is bool and type(control.get("main_hdr_2d")) is bool
                    and isinstance(control.get("palette_cache"), dict) and control["palette_cache"].get("reason")
                    and isinstance(control.get("palette"), dict), "Actual HDR/cache/provenance observation missing")
        image_keys = ("image_sha256", "current_bytes_sha256", "previous_bytes_sha256")
        preparation_image = tuple(prep_controls.get(key) for key in image_keys)
        image = tuple(controls.get(key) for key in image_keys)
        final_image = tuple(after.get(key) for key in image_keys)
        require(all(isinstance(value, str) and len(value) == 64 and set(value) <= set("0123456789abcdef")
                    for value in preparation_image + image + final_image), "Actual immutable input hashes absent")
        require(preparation_image[0] == preparation_image[1] and image[0] == image[1] and final_image[0] == final_image[1],
                "CPU image and current immutable publication differ")
        if expected_preparation_image is None:
            expected_preparation_image = preparation_image
        require(preparation_image == expected_preparation_image, "ABBA arms began preparation with different current/previous bytes")
        if expected_image is None:
            expected_image = image
            expected_final_image = final_image
        require(image == expected_image, "ABBA arms did not start from identical current/previous bytes")
        require(final_image == expected_final_image, "ABBA arms did not finish two Steps with identical current/previous bytes")
        require(controls.get("material_lut_id") == after.get("material_lut_id")
                and controls.get("material_program_id") == after.get("material_program_id"), "Live appearance resource replaced")
        live_keys = ("root_hdr_2d", "main_hdr_2d", "camera", "palette_cache_requested", "water_presentation_mode",
                     "structured_detail", "publication_mode", "vapour_enabled", "vapour_history_possible",
                     "domain_requested", "domain_policy", "trace_requested", "content_pixels", "palette",
                     "vapour_strength", "particle_sources_absent")
        live = {key: controls[key] for key in live_keys}
        require(live == {key: after[key] for key in live_keys}, "Live presentation controls changed during cohort")
        require(live == {key: prep_controls.get(key) for key in live_keys}, "History preparation changed unrelated presentation controls")
        cache = {key: controls["palette_cache"][key] for key in ("active", "reason", "rendering_contract")}
        allowed_reasons = {"static_region_returned", "static_region_reused"} if arm == "on" else {"direct_path_cheaper_or_capacity"}
        require(cache["active"] is (arm == "on") and cache["reason"] in allowed_reasons
                and cache["rendering_contract"] == "selected_shader", "Actual regional/direct cache path differs")
        require(after["palette_cache"].get("active") is (arm == "on")
                and after["palette_cache"].get("reason") in allowed_reasons
                and after["palette_cache"].get("rendering_contract") == "selected_shader", "Cache path changed during cohort")
        if expected_controls is None:
            expected_controls = live
        require(live == expected_controls, "ON/OFF changed unrelated live appearance/cache controls")
        windows = cohort.get("windows", [])
        require(len(windows) == 4 and len(cohort.get("steps", [])) == 2, "Window or original Step population changed")
        interval_values, guard_per_frame, parameters_per_frame, observer_values = [], [], [], []
        last_returned_reuse = controls["region"]["guarded_reuse_returns"]
        for window, (phase, count, measured) in zip(windows, WINDOWS):
            require((window.get("phase"), window.get("requested"), window.get("measured")) == (phase, count, measured)
                    and window.get("complete") is True and len(window.get("rows", [])) == count,
                    "Missing/altered natural window")
            anchor = previous = window["anchor"]
            identity_fields = ("texture_id", "previous_texture_id", "texture_rid", "previous_texture_rid", "shader_id")
            raw_counters = tuple(dict.fromkeys(tuple(key for key in STABLE if key not in identity_fields) + (
                "time_usec", "process_frame", "rendered_frame", "native_generation", "snapshot_render_generation",
                "uploaded_generation", "upload_record_generation", "snapshot_tick", "upload_record_tick",
                "upload_record_serial", "upload_completed_usec", "main_guard_calls", "main_guard_elapsed_usec",
                "main_parameters_calls", "main_parameters_elapsed_usec", "region_reuse_returns")))
            require_counters(anchor, raw_counters)
            expected_tick = 1 if phase in ("warmup", "paused") else 1 + int(phase[-1])
            require(anchor["tick"] == expected_tick, "Window does not follow the recorded preparation and Steps")
            require(all(integer(anchor.get(key), -(1 << 63)) and anchor[key] != 0 for key in identity_fields),
                    "Anchor resource identities must be nonzero signed64 integers")
            require(anchor.get("domain_requested") is True and anchor.get("domain_policy") == "startup"
                    and anchor.get("region_requested") is (arm == "on")
                    and anchor.get("region_active") is (arm == "on") and anchor.get("region_pending") is False
                    and anchor.get("current_alias_matches") is True and anchor.get("previous_alias_matches") is True
                    and all(anchor.get(key) == generation for key in ("native_generation", "snapshot_render_generation",
                              "uploaded_generation", "upload_record_generation"))
                    and integer(anchor.get("region_reuse_returns")) and anchor["region_reuse_returns"] >= last_returned_reuse,
                    "Window anchor lacks actual constant-policy/source-matched regional state")
            for row_index, row in enumerate(window["rows"]):
                require_counters(row, raw_counters + ("index", "previous_time_usec", "interval_usec", "observation_elapsed_usec"))
                require(all(integer(row.get(key), -(1 << 63)) and row[key] != 0 for key in identity_fields),
                        "Returned resource identities must be nonzero signed64 integers")
                require(row.get("index") == row_index and row.get("domain_requested") is True
                        and row.get("domain_policy") == "startup" and row.get("region_requested") is (arm == "on"), "Frame index/arm differs")
                require(row.get("paused") is True and row.get("step_pending") is False
                        and row.get("worker_failed") is False and row.get("snapshot_failed") is False
                        and row.get("world_visible") is True and row.get("processing") is True, "Unhealthy Main in timed window")
                require(row.get("current_alias_matches") is True and row.get("previous_alias_matches") is True
                        and row.get("domain_reason") == "material_domain_policy_refused",
                        "Actual shader/history binding differs")
                require(row.get("cache_active") is (arm == "on") and row.get("cache_reason") in allowed_reasons,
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
                require(row.get("main_guard_calls") > previous.get("main_guard_calls")
                        and row.get("main_guard_elapsed_usec") >= previous.get("main_guard_elapsed_usec")
                        and integer(row.get("observation_elapsed_usec")), "Missing bounded elapsed-call observation")
                require(integer(row.get("main_parameters_calls")) and integer(row.get("main_parameters_elapsed_usec"))
                        and row["main_parameters_calls"] >= previous.get("main_parameters_calls", 0)
                        and row["main_parameters_elapsed_usec"] >= previous.get("main_parameters_elapsed_usec", 0),
                        "Missing Main parameter-stage elapsed observations")
                require(row.get("region_active") is (arm == "on") and row.get("region_pending") is False,
                        "Actual region became inactive or was refilling in a measured interval")
                if arm == "on":
                    require(integer(row.get("region_fill_returns"), 1)
                            and row.get("region_reuse_returns") == previous.get("region_reuse_returns", -2) + 1,
                            "A returned frame lacks the matching guarded regional reuse")
                else:
                    require(all(row.get(key) == 0 for key in ("region_fills", "region_fill_returns", "region_reuse_returns")),
                            "OFF performed regional reuse")
                if measured:
                    interval_values.append(row["interval_usec"] / 1000.0)
                    guard_per_frame.append((row["main_guard_elapsed_usec"]-previous["main_guard_elapsed_usec"]) / 1000.0)
                    parameters_per_frame.append((row["main_parameters_elapsed_usec"]-previous["main_parameters_elapsed_usec"]) / 1000.0)
                    observer_values.append(row["observation_elapsed_usec"] / 1000.0)
                previous = row
            last_returned_reuse = previous["region_reuse_returns"]
        require(after["region"]["guarded_reuse_returns"] >= last_returned_reuse,
                "Final control predates the raw returned reuse samples")
        for step_index, step in enumerate(cohort["steps"], 1):
            require_counters(step, ("index",))
            require_counters(step.get("before"), ("tick", "uploaded_serial", "upload_record_tick", "upload_completed_usec"))
            require_counters(step.get("after_ack"), ("tick",))
            require_counters(step.get("original_sample"), ("tick",))
            require_counters(step.get("publication"), ("submitted_bytes",))
            require(step.get("index") == step_index and step.get("acknowledged") is True
                    and step.get("new_upload_observed") is True, "Original Step did not reach a new complete upload")
            require(step["before"]["tick"] == step_index and step["after_ack"]["tick"] == step_index + 1
                    and step["after_ack"]["tick"] == step["before"]["tick"] + 1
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
                          "main_guard_elapsed_per_frame_median_ms": statistics.median(guard_per_frame),
                          "main_parameters_elapsed_per_frame_median_ms": statistics.median(parameters_per_frame),
                          "observation_elapsed_median_ms": statistics.median(observer_values),
                          "controls_before": controls, "controls_after": after})
    return {"schema": "cybersand.static-region.abba-readback.v1", "ok": True,
            "source": expected_source, "native_sha256": expected_native, "result_sha256": hashlib.sha256(raw).hexdigest(),
            "environment": environment, "cohorts": summaries,
            "arms": {arm: {"intervals": len(values), "median_ms": statistics.median(values),
                             "p95_ms": percentile(values, .95)} for arm, values in pooled.items()},
            "admission": False, "original_mature_qualified": False,
            "preparation_steps": 4, "observed_steps": 8, "native_steps_total": 12,
            "population": "authored_seed_after_one_native_preparation_tick",
            "scope": "Correlated warm seed-plus-one-tick regional observations from two cohorts per arm with identical explicit startup domain policy. Complete Main guard/parameter-stage and observer elapsed calls include descheduling; no ownCPU/GPU/cold/physical inference."}
