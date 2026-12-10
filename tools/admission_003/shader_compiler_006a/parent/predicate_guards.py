#!/usr/bin/env python3
"""Exact shader execution guards, independent of initial compiler duration.

Each arm starts at frozen B and changes only the existing ANGLE domain. Native
ordinary and native full-history token streams are required to remain exact.
No texture ownership, upload, cache policy, simulation or rendering host changes
are included. Actual framebuffer and sustained-frame qualification are required.
"""
from __future__ import annotations

import build_bucket_specimens as common

ARMS = ("neighbor_consumers", "overlay_override")


def replace_once(text: str, old: str, new: str) -> str:
    if text.count(old) != 1:
        raise ValueError("Missing or ambiguous execution-guard anchor")
    return text.replace(old, new, 1)


def neighbour_guard(original: str) -> tuple[str, dict]:
    _, begin, end = common.function(original, "material_colour")
    body = original[begin:end]
    declaration = "\tivec4 neighbours = ivec4(0);\n"
    guard = """#ifdef CYBER_BOUNDED_CROSSFADE
\t// Every original consumer is enumerated. Unknown IDs retain the original
\t// conservative path; live flair programs retain their own literal reads.
\tbool c006a_needs_neighbours = !local_finish_only && (
\t\tmaterial_id < 0 || material_id > 197 || material_id == 0
\t\t|| is_relief_solid(material_id) || is_liquid_surface(material_id)
\t\t|| uses_structured_fill(material_id) || is_water_like(material_id)
\t\t|| material_id == 2 || material_id == 4 || material_id == 6
\t\t|| material_id == 22 || material_id == 23 || material_id == 37);
#endif
"""
    changed = replace_once(body, declaration, guard + declaration)
    old = "\tif (!local_finish_only) {"
    new = ("#ifdef CYBER_BOUNDED_CROSSFADE\n\tif (c006a_needs_neighbours) {\n"
           "#else\n" + old + "\n#endif")
    if changed.count(old) != 2:
        raise ValueError("Both original gather and relief consumers required")
    changed = changed.replace(old, new)
    volume = "\t\tif (material_id != 0 && !local_finish_only) {"
    guarded_volume = ("#ifdef CYBER_BOUNDED_CROSSFADE\n"
                      "\t\tif (material_id != 0 && c006a_needs_neighbours) {\n"
                      "#else\n" + volume + "\n#endif")
    changed = replace_once(changed, volume, guarded_volume)
    inverse = changed.replace(guard, "", 1).replace(new, old).replace(guarded_volume, volume, 1)
    if inverse != body:
        raise ValueError("Neighbor guard did not invert the complete original function")
    return original[:begin] + changed + original[end:], {
        "mechanism": "Skip four explicit-level neighbor reads and identity-only consumers",
        "known_ineligible_with_structured_detail_on": [10, 11, 14, 15, 17, 18, 19, 25, 26, 27, 34],
        "additional_ineligible_when_structured_detail_off": [5],
        "consumer_predicates": ["is_relief_solid", "is_liquid_surface", "uses_structured_fill",
                                "is_water_like", "Empty", "2/4/6/22/23/37"],
        "unknown_ids_conservative": True,
        "custom_flair_program_and_own_samples_unchanged": True,
        "current_and_previous_use_same_guard": True,
        "whole_original_function_inverse_exact": True,
        "arithmetic_statements_changed": 0,
    }


def overlay_guard(original: str) -> tuple[str, dict]:
    # The original implicit TEXTURE fetch remains before this new varying branch.
    # Original cached output is also outside it. Explicit-LOD material/history
    # evaluation has no side effects, and the final overlay assigns all four
    # channels rather than blending with the underlying colour.
    anchor = "\t} else {\n\tint stored_material_id = int(floor(cell_sample.r * 255.0 + 0.5));"
    open_guard = """#if defined(CYBER_BOUNDED_CROSSFADE) && !defined(CYBER_FULL_HISTORY_TRANSPORT)
\tvec2 c006a_player_max = player_origin_px + player_size_px;
\tbool c006a_inside_player = world_pixel.x >= player_origin_px.x
\t\t&& world_pixel.y >= player_origin_px.y
\t\t&& world_pixel.x < c006a_player_max.x
\t\t&& world_pixel.y < c006a_player_max.y;
\tbool c006a_inside_body = inside_rigid_body(world_pixel, rigid_body_data_0, rigid_body_rotation_0)
\t\t|| inside_rigid_body(world_pixel, rigid_body_data_1, rigid_body_rotation_1)
\t\t|| inside_rigid_body(world_pixel, rigid_body_data_2, rigid_body_rotation_2);
\tif (inside_view && (c006a_inside_player || c006a_inside_body)) {
\t\t// Body assignment is last in B and therefore wins player overlap.
\t\tvec4 c006a_overlay = c006a_inside_body ? rigid_body_colour : player_colour;
\t\tif (palette_cache_write_enabled) {
\t\t\tCOLOR = int(cache_storage_pixel.x) % 2 == 0
\t\t\t\t? vec4(c006a_overlay.rgb, 1.0) : vec4(c006a_overlay.a, 0.0, 0.0, 1.0);
\t\t} else {
\t\t\tCOLOR = c006a_overlay;
\t\t}
\t} else {
#endif
"""
    replacement = "\t} else {\n" + open_guard + "\tint stored_material_id = int(floor(cell_sample.r * 255.0 + 0.5));"
    changed = replace_once(original, anchor, replacement)
    ending = "\t\tCOLOR = colour;\n\t}\n\t}\n}\n"
    close_guard = "#if defined(CYBER_BOUNDED_CROSSFADE) && !defined(CYBER_FULL_HISTORY_TRANSPORT)\n\t}\n#endif\n"
    end_replacement = "\t\tCOLOR = colour;\n\t}\n" + close_guard + "\t}\n}\n"
    changed = replace_once(changed, ending, end_replacement)
    inverse = changed.replace(replacement, anchor, 1).replace(end_replacement, ending, 1)
    if inverse != original:
        raise ValueError("Overlay branch did not invert the entire original shader")
    return changed, {
        "mechanism": "Avoid dead material/history/ambient evaluation beneath final whole-vector overlays",
        "original_underlying_shader_retained_literal": True,
        "body_wins_player_overlap": True,
        "cache_write_payload_preserved": True,
        "full_history_transport_unchanged": True,
        "implicit_texture_fetch_before_new_branch": True,
        "ordinary_uncovered_cost_requires_measurement": True,
        "whole_original_shader_inverse_exact": True,
        "no_alpha_opacity_assumption": "Original assignment overwrites the entire vec4, including authored alpha",
    }


def generate_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    if arm not in ARMS or common.digest(raw.decode()) != common.SHADER_SHA256:
        raise ValueError("Exact B source and registered execution arm required")
    original = raw.decode()
    changed, proof = (neighbour_guard(original) if arm == "neighbor_consumers" else overlay_guard(original))
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        if common.tokens(common.preprocess(prefix + changed, False)) != common.tokens(common.preprocess(prefix + original, False)):
            raise ValueError("Native byte-oracle source domain changed")
    if arm == "overlay_override":
        full = "#define CYBER_FULL_HISTORY_TRANSPORT\n"
        if common.tokens(common.preprocess(full + changed, True)) != common.tokens(common.preprocess(full + original, True)):
            raise ValueError("Overlay guard changed experimental full-history transport")
    return changed.encode(), {"arm": arm, "proof": proof,
                              "native_ordinary_and_full_history_tokens_equal_B": True,
                              "application_admission": False, "rendering_parity": False,
                              "performance_credit": False}


PROVEN_SHADER_SHA256 = {
    "neighbor_consumers": "e6c39e69755cc56865aec1a171999a2f0b8509c1406ad2f02096f6417a92645a",
    "overlay_override": "4eaa450c95cd75437c7c372a2c59cd90a30a26919c2515266e67ec17d2933b40",
}


def generate_runtime_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    """Portable execution staging of the independently reviewed exact source."""
    if arm not in ARMS or common.digest(raw.decode()) != common.SHADER_SHA256:
        raise ValueError("Exact B source and registered execution arm required")
    original = raw.decode()
    changed, proof = (neighbour_guard(original) if arm == "neighbor_consumers" else overlay_guard(original))
    if common.digest(changed) != PROVEN_SHADER_SHA256[arm]:
        raise ValueError("Reviewed execution shader source identity differs")
    return changed.encode(), {"arm": arm, "proof": proof,
                              "exact_reviewed_shader_sha256": PROVEN_SHADER_SHA256[arm],
                              "native_source_projection_recomputed_here": False,
                              "application_admission": False, "rendering_parity": False,
                              "performance_credit": False}
