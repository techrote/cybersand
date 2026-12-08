"""Additional regional observations; never substitutes for original admission."""
import json
import math
import re

REGION_CASES = (
    "first_owned_fill", "live_time", "fractional_camera", "fitted_history",
    "fractional_alpha_hdr_0.125", "fractional_alpha_hdr_0.501", "fractional_alpha_hdr_0.875", "fractional_alpha_hdr_1.0",
    "canonical_lut_restored", "outside_region_publication",
    *(name + suffix for name in ("previous_history", "halo", "foreign_same_bytes", "pending_disabled",
      "pending_clone_uniform", "missing_return_observer", "returned_reactivated", "clone_uniform",
      "player_overlay", "program_flair") for suffix in ("_baseline", "_direct_fallback")),
    "R8_reset_reopen", "resize_before_alias_update_direct_fallback", "resize_after_full_alias_update", "ordinary_grid_startup31",
)


def require(value, message):
    if not value:
        raise ValueError(message)


def strict_pairs(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate regional JSON key: " + key)
        result[key] = value
    return result


def rows(raw, marker):
    def invalid_constant(value):
        raise ValueError("Non-finite regional JSON: " + value)
    return [json.loads(line[len(marker):], object_pairs_hook=strict_pairs, parse_constant=invalid_constant)
            for line in raw.splitlines() if line.startswith(marker)]


def validate_render(raw, source, platform, hashes, hdr_control):
    results = rows(raw, "PALETTE_STATIC_REGION_RENDER_RESULT ")
    details = rows(raw, "PALETTE_STATIC_REGION_ROW ")
    require(len(results) == 1, "Missing or duplicate regional terminal result")
    result = results[0]
    require(result.get("schema") == "cybersand.palette-static-region.render.v1" and result.get("expected_rows") == 34
            and result.get("rows") == 34 and result.get("checks") == 101 and result.get("failures") == 0
            and result.get("smoke_only") is False, "Incomplete regional HDR/lifetime population")
    require(result.get("source_revision") == source and all(result.get(key) == value for key, value in hashes.items()),
            "Regional source/fixture/helper/precision identity differs")
    require(result.get("driver") == ("opengl3_angle" if platform == "windows" else "opengl3"),
            "Regional actual graphics driver differs")
    require(hdr_control(raw), "Original lossless HDR self-test missing or failed")
    require(tuple(row.get("case") for row in details) == REGION_CASES,
            "Regional complete ordered raw population differs")
    for row in details:
        metrics, state = row.get("comparison", {}), row.get("region", {})
        require(metrics.get("valid") is True and metrics.get("format") == 11, "Invalid original HDR comparison")
        # Literal original probe_foundation_palette_prepass.admissible bounds.
        for key, limit in (("max_rgba8_code_delta", 1), ("max_relative_rgb", 1 / 512), ("max_alpha", 1 / 1024)):
            value = metrics.get(key)
            require(type(value) in (int, float) and math.isfinite(value) and 0 <= value <= limit,
                    "Original HDR bound failed: " + key)
        require(all(re.fullmatch(r"[0-9a-f]{64}", str(metrics.get(key, ""))) for key in ("direct_sha256", "cached_sha256")),
                "Raw HDR hashes missing")
        expected_active = not row["case"].endswith("_direct_fallback") and row["case"] != "ordinary_grid_startup31"
        require(state.get("active") is expected_active and state.get("pending_draw") is False,
                "Regional actual returned/fallback state differs: " + row["case"])
        require(state.get("max_storage_texels") == 1048576 and state.get("halo") == 8,
                "Regional capacity or neighborhood changed")
    returns = result.get("guarded_return_counts", {})
    require(type(returns.get("fills")) is int and returns["fills"] > 0
            and type(returns.get("reuse")) is int and returns["reuse"] > 0,
            "No actual guarded fill and reused returned frames")
    require(details[-1]["region"].get("guarded_fill_returns") == returns["fills"]
            and details[-1]["region"].get("guarded_reuse_returns") == returns["reuse"],
            "Regional returned counters differ from raw rows")
    return {"summary": result, "rows": details, "oracle": "unchanged original lossless HDR and admissible bounds"}


def validate_trace(raw, source, expected_process_id):
    require(type(expected_process_id) is int and expected_process_id > 0,
            "Regional trace requires the installed-world actual engine PID")
    observations = rows(raw, "PALETTE_STATIC_REGION_TRACE ")
    summaries = rows(raw, "PALETTE_STATIC_REGION_TRACE_SUMMARY ")
    require(observations and summaries, "Regional diagnostic has no sampled and terminal evidence")
    groups = {}
    for row in observations:
        require(row.get("schema") == "cybersand.palette-static-region.trace.v1"
                and row.get("diagnostic") is True and row.get("source") == source,
                "Regional diagnostic source/schema differs")
        key = (row.get("process_id"), row.get("owner_id"))
        require(all(type(value) is int and value > 0 for value in key), "Missing actual process/Main identity")
        require(key[0] == expected_process_id, "Regional trace differs from installed-world engine PID")
        require(all(type(row.get(name)) is int and row[name] >= 0 for name in
                    ("row", "time_usec", "rendered_frame", "process_frame", "dropped", "observer_calls",
                     "observer_elapsed_usec_before_row", "previous_emission_elapsed_usec")),
                "Invalid regional clock/frame/observer counter")
        require(all(type(row.get("region", {}).get(name)) is int and row["region"][name] >= 0
                    for name in ("guarded_fill_returns", "guarded_reuse_returns", "fills", "reuse_updates")),
                "Invalid regional returned counters")
        group = groups.setdefault(key, [])
        require(row.get("row") == len(group) + 1 and row.get("max_rows") == 128
                and row.get("interval_usec") == 10000000 and len(group) < 128,
                "Regional observation capacity/ordinal differs")
        require(row.get("requested") is True, "Regional observation did not request its explicit feature")
        if group:
            require(row["time_usec"] - group[-1]["time_usec"] >= 10000000,
                    "Regional observer exceeded its sampling frequency")
            require(row["rendered_frame"] >= group[-1]["rendered_frame"], "Regional rendered frame regressed")
        group.append(row)
    completed = set()
    for row in summaries:
        key = (row.get("process_id"), row.get("owner_id"))
        require(key in groups and key not in completed and row.get("source") == source
                and row.get("schema") == "cybersand.palette-static-region.trace-summary.v1"
                and row.get("diagnostic") is True and row.get("max_rows") == 128
                and row.get("rows") == len(groups[key]), "Regional terminal owner/row custody differs")
        require(all(type(row.get("region", {}).get(name)) is int and row["region"][name] >= 0
                    for name in ("guarded_fill_returns", "guarded_reuse_returns", "fills", "reuse_updates")),
                "Invalid regional terminal returned counters")
        require(type(row.get("dropped")) is int and row["dropped"] >= 0
                and type(row.get("observer_calls")) is int and row["observer_calls"] >= row["rows"]
                and type(row.get("observer_elapsed_usec_before_summary")) in (int, float)
                and math.isfinite(row["observer_elapsed_usec_before_summary"])
                and row["observer_elapsed_usec_before_summary"] >= 0,
                "Regional drop/observer cost missing")
        completed.add(key)
    require(completed == set(groups), "Regional Main lifetime has no retirement summary")
    active = [row for row in observations if row.get("region", {}).get("active") is True
              and row.get("region", {}).get("guarded_reuse_returns", 0) > 0]
    require(active, "No sampled actual guarded regional reuse returned")
    return {"diagnostic": True, "full_admission": False, "observations": observations, "summaries": summaries,
            "actual_main_lifetimes": len(groups), "sampled_reused_returns": len(active),
            "scope": "bounded elapsed observer cost and actual returned reuse; original Mature verdict remains independent"}
