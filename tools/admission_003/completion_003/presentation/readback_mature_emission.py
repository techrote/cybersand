#!/usr/bin/env python3
"""Authenticate one same-world mature-rest ABBA; never original application admission."""
from __future__ import annotations

import hashlib
import math
from pathlib import Path
import statistics
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[2] / "completion_002/presentation"))

from readback_region import require, strict_json, integer, percentile

ORDER = ["on", "off", "off", "on"]
ORIGINAL_FIXTURE_SHA256 = "3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864"
STABLE = ("tick", "snapshot_tick", "texture_id", "previous_texture_id", "texture_rid",
          "previous_texture_rid", "shader_id", "image_id", "uploaded_serial", "uploaded_revision",
          "upload_completed_usec", "domain_publications", "domain_classified_bytes", "domain_retained_publications")
CONTROL_INPUTS = ("root_hdr_2d", "main_hdr_2d", "palette_cache_requested", "palette", "domain", "domain_requested",
                  "domain_policy", "region_requested", "trace_requested", "content_pixels", "world_extent", "view_size",
                  "camera", "image_format", "render_channels", "image_sha256", "current_bytes_sha256",
                  "previous_bytes_sha256", "material_lut_id", "material_program_id", "water_presentation_mode",
                  "structured_detail", "emission_inputs", "emission_material_id", "glow_enabled", "glow_visible",
                  "glow_update_mode", "glow_target_size", "glow_target_id", "appearance_changes", "emission_shader_changes", "publication_mode", "vapour_enabled", "vapour_history_possible",
                  "vapour_strength", "particle_sources_absent", "environment")
COUNTERS = ("process_frame", "rendered_frame", "time_usec", "main_guard_calls", "main_guard_elapsed_usec",
            "main_parameters_calls", "main_parameters_elapsed_usec", "region_fills", "region_fill_returns",
            "region_reuse_returns", "domain_publications", "domain_classified_bytes", "domain_retained_publications",
            "observation_elapsed_usec")


def readback(path: Path, *, expected_source: str, expected_native: str, expected_observer: str,
             expected_shared_observer: str, expected_emission: str):
    with Path(path).open("rb") as handle:
        raw = handle.read(16 * 1024 * 1024 + 1)
    require(len(raw) <= 16 * 1024 * 1024, "Mature observation exceeds16MiB bound")
    result = strict_json(raw)
    require(result.get("schema") == "cybersand.mature-rest-emission.abba.v1", "Wrong mature diagnostic schema")
    require(result.get("complete") is True and result.get("ok") is True and result.get("failures") == []
            and result.get("natural_host_retirement") is True, "Incomplete observation or unnatural shutdown")
    require(all(result.get(key) is False for key in ("admission", "original_mature_qualified", "physical_acceptance")),
            "Supplemental observer cannot admit original Mature or owner hardware")
    require(result.get("source") == expected_source and result.get("observer_sha256") == expected_observer
            and result.get("shared_observer_sha256") == expected_shared_observer, "Observer source custody differs")
    reference_emission = "35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d"
    require(result.get("reference_emission_sha256") == reference_emission
            and result.get("candidate_emission_sha256") == expected_emission and expected_emission != reference_emission
            and result.get("arm_sources") == {"on":"candidate","off":"baselineB"}, "Actual emission source pair differs")
    identity = result.get("source_identity", {})
    require(identity.get("source_sha") == expected_source and identity.get("native_sha256") == expected_native
            and identity.get("expected_native_sha256") == expected_native
            and identity.get("performance_fixture_sha256") == ORIGINAL_FIXTURE_SHA256, "Native/source/original fixture differs")
    require(integer(result.get("process_id"), 1) and type(result.get("host_id")) is int and result["host_id"] != 0,
            "Actual process or one Main lifetime missing")
    environment = result.get("environment", {})
    require(environment.get("platform") == environment.get("display") == "Windows"
            and environment.get("driver") == "opengl3_angle" and environment.get("adapter") and environment.get("cpu")
            and integer(environment.get("logical_cpus"), 1), "Actual Windows ANGLE context missing")
    require(environment.get("window_size") == [1600, 900] and environment.get("physics_ticks") == 60
            and environment.get("native_workers") == 1, "Original window/native/cadence controls changed")
    profiles = environment.get("profiles", {})
    require(set(profiles) == {"APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"}
            and all(isinstance(value, str) and value for value in profiles.values()), "Seven owned profile roots missing")
    require(result.get("population") == "original32768_growth_then257_literal_rest_same_live_world", "Wrong matured population")
    preparation = result.get("preparation", {})
    growth = preparation.get("growth", {})
    rest = preparation.get("rest", [])
    require(preparation.get("complete") is True and growth.get("requested_ticks") == 32768
            and integer(growth.get("completed_ticks"), 32768)
            and growth.get("last_tick", -1) - growth.get("first_tick", -1) == growth["completed_ticks"]
            and growth.get("first_tick") == 0 and len(rest) == 257, "Original growth or257 literal Steps incomplete")
    generation = preparation.get("performance", {}).get("generation")
    require(integer(generation, 1), "Native mature generation missing")
    before = preparation.get("performance", {}).get("seed_census", {})
    after = preparation.get("performance", {}).get("mature_census", {})
    require(integer(before.get("megaflora_cells"), 1) and integer(after.get("megaflora_cells"), before["megaflora_cells"] + 1),
            "No genuine native forest maturation")
    for index, step in enumerate(rest):
        require(step.get("phase") == "mature-before-cut" and step.get("tick") == growth["last_tick"] + index + 1
                and step.get("world_generation") == generation
                and all(step.get(key) == 0 for key in ("visited_cells", "scheduled_jobs", "eligible_cores", "moves")),
                "Literal rest step missing, advanced incorrectly or did native work")
    matured_tick = rest[-1]["tick"]
    require(preparation.get("after_rest", {}).get("tick") == matured_tick, "Preparation/rest frontier differs")
    cohorts = result.get("cohorts", [])
    require(result.get("order") == ORDER and len(cohorts) == 4, "Balanced ON/OFF/OFF/ON incomplete")
    frozen = None
    canonical_controls = None
    last_returned = None
    emission_shader_ids = {}
    summary = []
    for index, (cohort, arm) in enumerate(zip(cohorts, ORDER)):
        require(cohort.get("index") == index and cohort.get("arm") == arm and cohort.get("complete") is True,
                "Mature arm missing or reordered")
        controls = cohort.get("controls_before", {})
        final_controls = cohort.get("controls_after", {})
        require(all(key in controls and controls[key] == final_controls.get(key) for key in CONTROL_INPUTS), "Live controls changed within arm")
        shared = {key: controls[key] for key in CONTROL_INPUTS}
        if canonical_controls is None:
            canonical_controls = shared
        require(shared == canonical_controls and controls["environment"] == environment,
                "Arms do not share exact images/histories/program/runtime/environment")
        require(controls["region_requested"] is False and controls["domain_policy"] == "measured"
                and controls["domain_requested"] is True and controls["trace_requested"] is False
                and controls["world_extent"] == controls["view_size"] == [2048, 1024] and controls["render_channels"] == 2
                and controls["image_format"] == 3 and controls["root_hdr_2d"] is True and controls["main_hdr_2d"] is True
                and controls["publication_mode"] == "full"
                and controls["palette"].get("absent_material_families") == 7
                and controls["palette"].get("program_specialization") == "material_domain"
                and controls["domain"].get("absent_families") == 7 and controls["domain"].get("active") is True,
                "Different default domain policy or mature presentation")
        require(controls["palette"].get("source_bound") is True and controls["palette"].get("source_file_bound") is True
                and controls["palette"].get("source_sha256") == "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
                and controls["palette"].get("variant") == "angle_bounded_crossfade"
                and controls["palette"].get("variant_sha256") == "015ef35343196e4f6dab35d0659ddadd659b925dcead0c60dd8f3aa1f968d482",
                "Canonical selected program custody differs")
        expected_shader = expected_emission if arm == "on" else reference_emission
        require(controls.get("emission_shader_sha256") == final_controls.get("emission_shader_sha256") == expected_shader
                and cohort.get("emission_shader_sha256") == expected_shader
                and type(controls.get("emission_shader_id")) is int and controls["emission_shader_id"] != 0
                and final_controls.get("emission_shader_id") == controls["emission_shader_id"], "Emission program/source resource changed")
        if arm in emission_shader_ids:
            require(emission_shader_ids[arm] == controls["emission_shader_id"], "Same emission arm recreated its resource")
        emission_shader_ids[arm] = controls["emission_shader_id"]
        require(controls["glow_enabled"] is True and controls["glow_visible"] is True and controls["glow_update_mode"] == 4
                and controls["appearance_changes"] == controls["emission_shader_changes"] == 0
                and type(controls["glow_target_id"]) is int and controls["glow_target_id"] != 0
                and len(controls["glow_target_size"]) == 2 and all(integer(v,1) for v in controls["glow_target_size"]),
                "Glow effect was disabled, edited or replaced")
        inputs = controls["emission_inputs"]
        require(set(inputs) == {"world_texture","material_program_lut","world_size_px","view_size_px","camera_origin_px",
                "condition_projection_enabled","ambient_sources_absent","ambient_bounds_valid","ambient_source_bounds",
                "sample_radius_px","presentation_time_override"}
                and inputs["material_program_lut"].get("id") == controls["material_program_id"]
                and inputs["material_program_lut"].get("size") == [4,256]
                and inputs["world_size_px"] == [2048,1024] and inputs["condition_projection_enabled"] == 1.0
                and inputs["sample_radius_px"] == 4.0, "Original emission inputs missing or changed")
        windows = cohort.get("windows", [])
        require(len(windows) == 2, "Mature warmup/measurement missing")
        intervals = []
        observer_usec = 0
        guard_usec = 0
        parameters_usec = 0
        for window, (phase, count, measured) in zip(windows, (("warmup", 8, False), ("paused", 32, True))):
            require(window.get("phase") == phase and window.get("requested") == count and window.get("measured") is measured
                    and window.get("complete") is True and len(window.get("rows", [])) == count, "Changed observation population")
            anchor = window.get("anchor", {})
            if last_returned is not None:
                require(anchor.get("time_usec", -1) > last_returned["time_usec"]
                        and anchor.get("rendered_frame", -1) > last_returned["rendered_frame"],
                        "Windows do not belong to one increasing actual process lifetime")
            require(all(key in anchor and type(anchor[key]) is int for key in STABLE), "Missing actual immutable identities")
            if frozen is None:
                frozen = {key: anchor[key] for key in STABLE}
            previous = anchor
            for ordinal, row in enumerate([anchor, *window["rows"]]):
                require(all(integer(row.get(key)) for key in COUNTERS), "Missing or invalid actual counter")
                require({key: row.get(key) for key in STABLE} == frozen and row.get("tick") == matured_tick,
                        "Image/history/native/publication changed during same-world comparison")
                require(row.get("native_generation") == row.get("uploaded_generation") == row.get("snapshot_render_generation")
                        == row.get("upload_record_generation") == generation and row.get("snapshot_tick") == matured_tick
                        and row.get("upload_record_serial") == row.get("uploaded_serial") and row.get("upload_event") == "texture_upload"
                        and 0 <= row.get("upload_record_tick", -1) <= matured_tick, "Stale or unmatched native publication")
                require(all(row.get(key) is True for key in ("paused", "world_visible", "processing", "current_alias_matches", "previous_alias_matches"))
                        and all(row.get(key) is False for key in ("step_pending", "worker_failed", "snapshot_failed", "region_pending"))
                        and all(row.get(key) == 0 for key in ("native_visited", "native_jobs", "native_eligible", "native_moves")),
                        "Mature world is not paused quiescent and actually visible")
                require(row.get("domain_reason") == "exact_current_previous_domain" and row.get("domain_policy") == "measured"
                        and row.get("domain_requested") is True and all(row.get(key) is False
                        for key in ("region_requested", "region_active", "cache_active")), "Regional default or original domain contract differs")
                require(row.get("emission_shader_id") == controls["emission_shader_id"]
                        and all(row.get(key) is True for key in ("emission_current_alias","emission_program_alias","glow_enabled","glow_visible"))
                        and row.get("glow_update_mode") == 4 and row.get("appearance_changes") == row.get("emission_shader_changes") == 0
                        and inputs["world_texture"].get("id") == row.get("texture_id")
                        and inputs["world_texture"].get("rid") == row.get("texture_rid"), "Live emission aliases, glow or program changed")
                require(row["region_fills"] == anchor["region_fills"] and row["region_fill_returns"] == anchor["region_fill_returns"],
                        "Cache refilled during rest interval")
                if ordinal:
                    require(row.get("index") == ordinal - 1 and row.get("previous_time_usec") == previous["time_usec"]
                            and integer(row.get("interval_usec"), 1) and row["interval_usec"] == row["time_usec"] - previous["time_usec"]
                            and row["rendered_frame"] == previous["rendered_frame"] + 1
                            and row["process_frame"] > previous["process_frame"], "Invented/dropped natural returned frame")
                    require(row["region_reuse_returns"] == previous["region_reuse_returns"], "Regional reuse must remain OFF")
                    require(row["main_guard_calls"] > previous["main_guard_calls"]
                            and all(row[key] >= previous[key] for key in ("main_guard_elapsed_usec", "main_parameters_calls", "main_parameters_elapsed_usec")),
                            "Actual Main stage observation missing")
                    if measured:
                        intervals.append(row["interval_usec"])
                        observer_usec += row.get("observation_elapsed_usec", 0)
                        guard_usec += row["main_guard_elapsed_usec"] - previous["main_guard_elapsed_usec"]
                        parameters_usec += row["main_parameters_elapsed_usec"] - previous["main_parameters_elapsed_usec"]
                previous = row
            last_returned = previous
        summary.append({"index": index, "arm": arm, "intervals": len(intervals), "total_usec": sum(intervals),
                        "p50_usec": statistics.median(intervals), "p95_usec": percentile(intervals, .95),
                        "max_usec": max(intervals), "main_guard_elapsed_usec": guard_usec,
                        "main_parameters_elapsed_usec": parameters_usec, "observation_elapsed_usec": observer_usec,
                        "emission_shader_sha256": expected_shader})
    require(len(set(emission_shader_ids.values())) == 2, "Both arms used the same shader resource")
    totals = {arm: sum(row["total_usec"] for row in summary if row["arm"] == arm) for arm in ("on", "off")}
    ratio = totals["on"] / totals["off"]
    require(math.isfinite(ratio), "Nonfinite same-host ratio")
    return {"schema": "cybersand.mature-rest-emission.readback.v1", "status": "passed", "source": expected_source,
            "raw_sha256": hashlib.sha256(raw).hexdigest(), "raw_bytes": len(raw), "summary": summary,
            "candidate_over_baseline_total_interval_ratio": ratio, "measured_intervals": 128, "original_growth_ticks": 32768,
            "literal_rest_steps": 257, "actual_growth_ticks": growth["completed_ticks"], "matured_tick": matured_tick,
            "retained_publications_before_windows": frozen["domain_retained_publications"],
            "admission": False, "original_mature_qualified": False, "physical_acceptance": False,
            "scope": "Same-world warm actual-Main candidate/B/B/candidate emission comparison after original growth/rest; all glow controls enabled. Not original damage/recovery/reopen or reliable60FPS"}
