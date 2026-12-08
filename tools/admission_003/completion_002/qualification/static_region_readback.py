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
DOMAIN_REGION_CASES = (
    "mask7_first_owned_fill", "mask7_live_time", "mask7_fractional_camera_history",
    "mask7_fractional_alpha_hdr", "mask7_canonical_lut_restored", "mask7_outside_current_publication",
    "mask7_previous_history_direct_fallback", "mask7_history_restored", "mask7_foreign_same_bytes_direct_fallback",
    "mask7_R8_reset_reopen", "mask7_live_program_flair_direct_fallback", "mask7_program_recreated",
)
PREFIX_REGION_CASES = (
    "prefix_full_static", "prefix_current_row493", "prefix_previous_row257",
    "prefix_both_row252", "prefix_live_time_reuse", "prefix_rg8_previous_condition200",
    "prefix_minimum_row16", "prefix_insufficient_row15", "prefix_zero_row",
    "prefix_fractional_alpha_restored", "prefix_foreign_same_bytes_fallback", "prefix_republish",
    "prefix_R8_reopen", "prefix_grow_after_republication", "prefix_pending_fill_shrink", "prefix_program_flair_fallback",
)
PREFIX_HEIGHTS = (512, 485, 249, 244, 244, 192, 8, None, None, 244, None, 244, 244, 512, 244, None)
PREFIX_PROOF_ROWS = (520, 493, 257, 252, 252, 200, 16, 15, 0, 252, 0, 252, 252, 520, 252, 252)
MASK7_VARIANT_SHA256 = "7c9afaf8603464eb886c937a60b1e3d368d99206c7b5f01d1e07b83257ba5a47"
GENERIC_VARIANT_SHA256 = "9c52bb8f36ebde1875d500f48ace457935e5c51e88c48043aa48a76b30503363"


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


def validate_domain_render(raw, source, platform, hashes, hdr_control):
    """Additive joint fixture; the original34 population remains independent."""
    results = rows(raw, "PALETTE_STATIC_REGION_DOMAIN_RENDER_RESULT ")
    details = rows(raw, "PALETTE_STATIC_REGION_DOMAIN_ROW ")
    require(len(results) == 1, "Missing or duplicate joint regional result")
    result = results[0]
    require(result.get("schema") == "cybersand.palette-static-region.render-domain.v1"
            and result.get("smoke_only") is False, "Joint regional schema/population differs")
    require(all(type(result.get(key)) is int and result[key] == value for key, value in
                (("expected_rows", 12), ("rows", 12), ("checks", 74), ("failures", 0))),
            "Incomplete additive12-row/74-check joint population")
    require(tuple(result.get("expected_cases", ())) == DOMAIN_REGION_CASES
            and tuple(row.get("case") for row in details) == DOMAIN_REGION_CASES,
            "Joint complete ordered raw population differs")
    require(result.get("source_revision") == source and len(hashes) == 8
            and all(result.get(key) == value for key, value in hashes.items()),
            "Joint source/fixture/helper/precision identity differs")
    require(result.get("driver") == ("opengl3_angle" if platform == "windows" else "opengl3")
            and hdr_control(raw), "Actual joint driver or original HDR self-test failed")
    for row in details:
        name = row["case"]
        metrics, state, domain = row.get("comparison", {}), row.get("region", {}), row.get("domain", {})
        require(metrics.get("valid") is True and metrics.get("format") == 11,
                "Invalid original joint HDR comparison")
        for key, limit in (("max_rgba8_code_delta", 1), ("max_relative_rgb", 1 / 512), ("max_alpha", 1 / 1024)):
            value = metrics.get(key)
            require(type(value) in (int, float) and math.isfinite(value) and 0 <= value <= limit,
                    "Original joint HDR bound failed: " + key)
        require(all(re.fullmatch(r"[0-9a-f]{64}", str(metrics.get(key, "")))
                    for key in ("direct_sha256", "cached_sha256")), "Joint raw HDR hashes missing")
        active = not name.endswith("_direct_fallback")
        require(state.get("active") is active and state.get("pending_draw") is False
                and state.get("max_storage_texels") == 1048576 and state.get("halo") == 8,
                "Joint returned/fallback/capacity/neighbor state differs: " + name)
        specialized = name != "mask7_foreign_same_bytes_direct_fallback"
        require(domain.get("active") is specialized and domain.get("absent_families") == (7 if specialized else 0),
                "Joint complete owned material domain differs: " + name)
        for key, chosen in (("candidate_palette", specialized), ("reference_palette", False)):
            palette = row.get(key, {})
            require(palette.get("variant") == "angle_bounded_crossfade"
                    and palette.get("program_specialization") == ("material_domain" if chosen else "none")
                    and palette.get("absent_material_families") == (7 if chosen else 0)
                    and palette.get("variant_sha256") == (MASK7_VARIANT_SHA256 if chosen else GENERIC_VARIANT_SHA256)
                    and palette.get("source_bound") is True and palette.get("source_file_bound") is True
                    and palette.get("source_sha256") == palette.get("source_file_sha256") == hashes["shader_sha256"]
                    and palette.get("full_history_transport") is False,
                    "Joint actual program/reference precision identity differs: " + name + "/" + key)
    returns = result.get("guarded_return_counts", {})
    require(type(returns.get("fills")) is int and returns["fills"] > 0
            and type(returns.get("reuse")) is int and returns["reuse"] > 0
            and details[-1]["region"].get("guarded_fill_returns") == returns["fills"]
            and details[-1]["region"].get("guarded_reuse_returns") == returns["reuse"],
            "Joint actual guarded returns missing or mismatched")
    return {"summary": result, "rows": details,
            "oracle": "unchanged original lossless HDR and admissible bounds; additive joint mask7 controls"}


def validate_prefix_render(raw, source, platform, hashes, hdr_control):
    """Additive prefix population; neither the old34 nor joint12 is replaced."""
    results = rows(raw, "PALETTE_STATIC_REGION_PREFIX_RENDER_RESULT ")
    details = rows(raw, "PALETTE_STATIC_REGION_PREFIX_ROW ")
    require(len(results) == 1, "Missing or duplicate prefix result")
    result = results[0]
    require(result.get("schema") == "cybersand.palette-static-region.render-prefix.v1"
            and result.get("smoke_only") is False, "Prefix schema/population differs")
    require(all(type(result.get(key)) is int and result[key] == value for key, value in
                (("expected_rows", 16), ("rows", 16), ("checks", 121), ("failures", 0))),
            "Incomplete additive16-row/121-check prefix population")
    require(tuple(result.get("expected_cases", ())) == PREFIX_REGION_CASES
            and tuple(row.get("case") for row in details) == PREFIX_REGION_CASES,
            "Prefix complete ordered raw population differs")
    require(result.get("source_revision") == source and len(hashes) == 9
            and all(result.get(key) == value for key, value in hashes.items()),
            "Prefix source/fixture/helper/precision identity differs")
    require(result.get("driver") == ("opengl3_angle" if platform == "windows" else "opengl3")
            and hdr_control(raw), "Actual prefix driver or original HDR self-test failed")
    previous_counts = (0, 0, 0)
    for row, height, proof_rows in zip(details, PREFIX_HEIGHTS, PREFIX_PROOF_ROWS):
        name = row["case"]
        metrics, state, domain, cache = (row.get(key, {}) for key in ("comparison", "region", "domain", "cache"))
        require(metrics.get("valid") is True and type(metrics.get("format")) is int and metrics["format"] == 11,
                "Invalid original prefix HDR comparison")
        for key, limit in (("max_rgba8_code_delta", 1), ("max_relative_rgb", 1 / 512), ("max_alpha", 1 / 1024)):
            value = metrics.get(key)
            require(type(value) in (int, float) and math.isfinite(value) and 0 <= value <= limit,
                    "Original prefix HDR bound failed: " + key)
        require(all(re.fullmatch(r"[0-9a-f]{64}", str(metrics.get(key, "")))
                    for key in ("direct_sha256", "cached_sha256")), "Prefix raw HDR hashes missing")
        active = height is not None
        require(state.get("active") is active and state.get("pending_draw") is False
                and state.get("max_storage_texels") == 1048576 and state.get("halo") == 8
                and state.get("logical_size") == (f"(1024, {height})" if active else "(0, 0)"),
                "Prefix returned/fallback/capacity/neighbor geometry differs: " + name)
        require(cache.get("active") is active and cache.get("experimental_full_history") is False
                and cache.get("side_active") is False and cache.get("side_raster") is False,
                "Prefix actual target/fallback transport differs: " + name)
        if active:
            require(cache.get("logical_size") == state["logical_size"]
                    and cache.get("size") == f"(2048, {height})" and cache.get("shader_shared") is True,
                    "Prefix actual two-texel target geometry differs: " + name)
        specialized = name != "prefix_foreign_same_bytes_fallback"
        require(domain.get("active") is specialized and domain.get("absent_families") == (7 if specialized else 0)
                and domain.get("region_exact_prefix") is True
                and domain.get("captured_region") == "[P: (0, 0), S: (1032, 520)]"
                and domain.get("proved_prefix_region") == f"[P: (0, 0), S: ({1032 if proof_rows else 0}, {proof_rows})]"
                and type(domain.get("region_prefix_predicates")) is int and 0 <= domain["region_prefix_predicates"] <= 10,
                "Prefix complete history/domain/bounded predicate proof differs: " + name)
        for key, chosen in (("candidate_palette", specialized), ("reference_palette", False)):
            palette = row.get(key, {})
            require(palette.get("variant") == "angle_bounded_crossfade"
                    and palette.get("program_specialization") == ("material_domain" if chosen else "none")
                    and palette.get("absent_material_families") == (7 if chosen else 0)
                    and palette.get("variant_sha256") == (MASK7_VARIANT_SHA256 if chosen else GENERIC_VARIANT_SHA256)
                    and palette.get("source_bound") is True and palette.get("source_file_bound") is True
                    and palette.get("source_sha256") == palette.get("source_file_sha256") == hashes["shader_sha256"]
                    and palette.get("full_history_transport") is False,
                    "Prefix actual program/reference precision identity differs: " + name + "/" + key)
        counts = tuple(state.get(key) for key in ("fills", "guarded_fill_returns", "guarded_reuse_returns"))
        require(all(type(value) is int and value >= before for value, before in zip(counts, previous_counts))
                and counts[0] >= counts[1], "Prefix returned counters regressed or are invalid")
        if name == "prefix_live_time_reuse":
            require(counts[:2] == previous_counts[:2] and counts[2] > previous_counts[2],
                    "Prefix unchanged pair did not actually reuse a returned target")
        elif name == "prefix_pending_fill_shrink":
            require(counts[0] == previous_counts[0] + 2 and counts[1] == previous_counts[1] + 1,
                    "Prefix invalidated pending target was counted as a returned fill")
        elif active:
            require(counts[0] == previous_counts[0] + 1 and counts[1] == previous_counts[1] + 1,
                    "Prefix active row has no new naturally returned fill: " + name)
        else:
            require(counts[:2] == previous_counts[:2], "Prefix direct fallback invented a fill: " + name)
        previous_counts = counts
    returns = result.get("guarded_return_counts", {})
    require(type(returns.get("fills")) is int and returns["fills"] == 11 and previous_counts[0] == 12
            and type(returns.get("reuse")) is int and returns["reuse"] > 0
            and previous_counts[1:] == (returns["fills"], returns["reuse"]),
            "Prefix actual guarded returns missing or mismatched")
    return {"summary": result, "rows": details,
            "oracle": "unchanged original lossless HDR and admissible bounds; additive actual-history prefix controls"}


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
