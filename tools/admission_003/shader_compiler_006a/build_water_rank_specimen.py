#!/usr/bin/env python3
"""Test exact oriented-Water rank membership without constructing a bit mask.

This is a separate bounded-backend execution experiment. The original sample
count, four neighbor samples, gradients, weak/equal rule and world parity are
literal. Only the integer representation of the requested coverage decision
changes. Original helpers remain intact and native GL retains its complete
original displayed-material body. No rendering or performance admission follows
from the constructor or its finite integer proof.
"""
from __future__ import annotations

import argparse
import itertools
import json
from pathlib import Path

import build_bucket_specimens as common
from build_cell_owner_specimen import span

ARM = "water_oriented_rank"
PROVEN_SHADER_SHA256 = "8fe3836eb572ec9d62c74199e75796ab369ae98e1c0cfcc16a66c8c169807db8"


def rank_proof() -> dict:
    """All original branch-predicate combinations, including impossible ones.

    Keeping the original predicate expressions makes this proof independent of
    gradient range and integer-overflow details. water_coverage_samples stays
    literal and its result is <=4. Every negative sample count suppresses all
    original additions and also fails rank<samples for ranks in 0..3.
    """
    def sub(x: int, y: int) -> int:
        return (3 if x == 1 else 2) if y == 0 else (1 if x == 1 else 0)

    checks = 0
    samples = (-(2**31), -1, 0, 1, 2, 3, 4)
    for weak, diagonal, x_major, fuller_x, fuller_y, odd in itertools.product((False, True), repeat=6):
        fx, fy = int(fuller_x), int(fuller_y)
        if diagonal:
            order = [sub(fx, fy)]
            order += [sub(fx, 1-fy), sub(1-fx, fy)] if x_major else [sub(1-fx, fy), sub(fx, 1-fy)]
            order += [sub(1-fx, 1-fy)]
        elif x_major:
            order = [sub(fx, int(not odd)), sub(fx, int(odd)), sub(1-fx, int(not odd)), sub(1-fx, int(odd))]
        else:
            order = [sub(int(odd), fy), sub(int(not odd), fy), sub(int(odd), 1-fy), sub(int(not odd), 1-fy)]
        if sorted(order) != [0, 1, 2, 3]:
            raise ValueError("Original coverage order is not a permutation")
        for count, sx, sy in itertools.product(samples, (0, 1), (0, 1)):
            index = sub(sx, sy)
            if count <= 0:
                mask = 0
            elif weak:
                mask = (1 << count) - 1
            else:
                mask = sum(1 << cell for place, cell in enumerate(order) if place < count)
            same_x, same_y = sx == fx, sy == fy
            if weak:
                rank = index
            elif diagonal:
                rank = 0 if same_x and same_y else 3 if not same_x and not same_y else 1 if (same_x if x_major else same_y) else 2
            elif x_major:
                rank = (0 if same_x else 2) + (0 if sy == int(not odd) else 1)
            else:
                rank = (0 if same_y else 2) + (0 if sx == int(odd) else 1)
            if not (0 <= rank <= 3) or (((mask // (1 << index)) % 2 == 1) != (rank < count)):
                raise ValueError("Oriented rank differs from original mask membership")
            checks += 1
    return {"abstract_comparisons": checks, "predicate_boolean_combinations": 64,
            "sample_representatives": list(samples), "all_exact": True,
            "negative_sample_class": "All original additions suppressed; every rank>=0 fails rank<negative",
            "gradient_scope": "All outcomes of unchanged original predicates, without a new gradient-range assumption"}


def transform(text: str, hlsl: bool) -> tuple[str, dict]:
    oriented = "f_m_water_oriented_mask_int" if hlsl else "water_oriented_mask"
    displayed = "f_m_displayed_material_id_int" if hlsl else "displayed_material_id"
    helper = "f_c006a_water_oriented_contains" if hlsl else "c006a_water_oriented_contains"
    if helper in text:
        raise ValueError("Water-rank helper already present")
    oa, ob, oe = span(text, oriented, "int")
    da, db, de = span(text, displayed, "int")
    original = text[ob + 1:oe - 1]
    original_display = text[db + 1:de - 1]
    if hlsl:
        stop = "int _m_first3237 = {0};\n"
        weak_old = "return f_m_water_coverage_mask_int(_m_samples3229);"
        weak_new = "return f_m_water_subcell_index_int_int(_c006a_x, _c006a_y) < _m_samples3229;"
        signature = "bool " + helper + "(in int _m_condition_byte, in float2 _m_world_pixel, in bool _m_previous_snapshot, in int _c006a_x, in int _c006a_y)\n{"
        diagonal = "(min(_m_magnitude_x3232, _m_magnitude_y3233) > 2)"
        major = "(_m_magnitude_x3232 > _m_magnitude_y3233)"
        parity = "bool _m_odd_cell3241 = (int_ctor(mod_emu(abs((_m_world_pixel.x + _m_world_pixel.y)), 2.0)) == 1);"
        fx, fy, odd, count = "_m_fuller_x3235", "_m_fuller_y3236", "_m_odd_cell3241", "_m_samples3229"
        condition_line = "int _m_condition_byte3257 = int_ctor(floor(((_m_condition * 255.0) + 0.5)));\n"
        classify_start = "int s1097 = {0};\n"
        classify_end = "int _m_subcell_y3261 = s1098;\n"
        samples = "int _m_samples3258 = f_m_water_coverage_samples_int(_m_condition_byte3257);\nint _m_mask3259 = f_m_water_coverage_mask_int(_m_samples3258);\n"
        tail_start = "int _m_subcell3262 = f_m_water_subcell_index_int_int(_m_subcell_x3260, _m_subcell_y3261);\n"
        call = "if ((_m_water_presentation_mode >= 1.5))\n{\nreturn " + helper + "(_m_condition_byte3257, _m_world_pixel, _m_previous_snapshot, _m_subcell_x3260, _m_subcell_y3261) ? _m_material_id : 0;\n}\n"
    else:
        stop = "\tint first;\n"
        weak_old = "return water_coverage_mask(samples);"
        weak_new = "return water_subcell_index(c006a_x, c006a_y) < samples;"
        signature = "bool " + helper + "(int condition_byte, vec2 world_pixel, bool previous_snapshot, int c006a_x, int c006a_y) {"
        diagonal = "min(magnitude_x, magnitude_y) > 2"
        major = "magnitude_x > magnitude_y"
        parity = "bool odd_cell = int(mod(abs(world_pixel.x + world_pixel.y), 2.0)) == 1;"
        fx, fy, odd, count = "fuller_x", "fuller_y", "odd_cell", "samples"
        condition_line = "\tint condition_byte = int(floor(condition * 255.0 + 0.5));\n"
        classify_start = "\tint subcell_x = cell_fraction.x >= 0.5 ? 1 : 0;\n"
        classify_end = "\tint subcell_y = cell_fraction.y >= 0.5 ? 1 : 0;\n"
        samples = "\tint samples = water_coverage_samples(condition_byte);\n\tint mask = water_coverage_mask(samples);\n"
        tail_start = "\tint subcell = water_subcell_index(subcell_x, subcell_y);\n"
        call = "\tif (water_presentation_mode >= 1.5) {\n\t\treturn " + helper + "(condition_byte, world_pixel, previous_snapshot, subcell_x, subcell_y) ? material_id : 0;\n\t}\n"
    if (original.count(stop) != 1 or original.count(weak_old) != 1
            or original_display.count(condition_line) != 1
            or original_display.count(classify_start) != 1 or original_display.count(classify_end) != 1
            or original_display.count(tail_start) != 1 or original_display.count(samples) != 1
            or original.count(parity) != 1):
        raise ValueError("Original Water structure changed")
    prefix = original.split(stop, 1)[0]
    if prefix.count("return 0;") != 1 or prefix.count("return 15;") != 1:
        raise ValueError("Original empty/full early-return population changed")
    changed_prefix = prefix.replace("return 0;", "return false;", 1).replace("return 15;", "return true;", 1).replace(weak_old, weak_new, 1)
    if changed_prefix.replace("return false;", "return 0;", 1).replace("return true;", "return 15;", 1).replace(weak_new, weak_old, 1) != prefix:
        raise ValueError("Sample/gradient/weak-prefix inverse failed")
    sx, sy = ("_c006a_x", "_c006a_y") if hlsl else ("c006a_x", "c006a_y")
    added = f"""
bool c006a_same_x = {sx} == {fx};
bool c006a_same_y = {sy} == {fy};
int c006a_rank;
if ({diagonal}) {{
    if (c006a_same_x && c006a_same_y) {{
        c006a_rank = 0;
    }} else if (!c006a_same_x && !c006a_same_y) {{
        c006a_rank = 3;
    }} else if ({major}) {{
        c006a_rank = c006a_same_x ? 1 : 2;
    }} else {{
        c006a_rank = c006a_same_y ? 1 : 2;
    }}
}} else {{
    {parity}
    if ({major}) {{
        c006a_rank = (c006a_same_x ? 0 : 2) + ({sy} == ({odd} ? 0 : 1) ? 0 : 1);
    }} else {{
        c006a_rank = (c006a_same_y ? 0 : 2) + ({sx} == ({odd} ? 1 : 0) ? 0 : 1);
    }}
}}
return c006a_rank < {count};
}}
"""
    new_helper = signature + changed_prefix + added
    begin = original_display.index(condition_line) + len(condition_line)
    cs = original_display.index(classify_start)
    ce = original_display.index(classify_end) + len(classify_end)
    tail = original_display[original_display.index(tail_start):]
    suffix = original_display[cs:ce] + call + samples + tail
    if hlsl:
        replacement = original_display[:begin] + suffix
        insertion = new_helper + "\n"
    else:
        replacement = (original_display[:begin] + "#if defined(CYBER_BOUNDED_CROSSFADE)\n" + suffix
                       + "#else\n" + original_display[begin:] + "#endif\n")
        insertion = "#if defined(CYBER_BOUNDED_CROSSFADE)\n" + new_helper + "#endif\n\n"
    result = text[:da] + insertion + text[da:db + 1] + replacement + text[de - 1:]
    # Undo the only two edits. This proves every original helper and all shader
    # code outside the displayed-material body are retained literally.
    restored = result.replace(insertion, "", 1)
    ra, rb, re = span(restored, displayed, "int")
    restored = restored[:rb + 1] + original_display + restored[re - 1:]
    if restored != text or text[oa:oe] not in result:
        raise ValueError("Full shader inverse failed")
    return result, {"arm": ARM, "original_helpers_literal": True, "entire_shader_inverse_exact": True,
                    "sample_gradient_weak_prefix_inverse_exact": True,
                    "original_four_neighbor_samples_literal": True,
                    "original_integer_gradients_predicates_literal": True,
                    "original_floating_world_parity_literal": True,
                    "displayed_subcell_comparisons": "Original two pure comparisons moved before explicit-LOD neighbor work",
                    "original_fixed_and_hash_modes_preserved": True,
                    "sample_count_overflow": "Original helper unchanged; all negative counts proven to remain empty",
                    "rank_proof": rank_proof(), "new_float_arithmetic": 0,
                    "new_samples": 0, "new_uniforms": 0,
                    "rendering_qualification": False, "execution_performance_qualification": False}


def generate_shader(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode()) != common.SHADER_SHA256:
        raise ValueError("Only exact B shader admitted")
    result, proof = transform(raw.decode(), False)
    return result.encode(), proof


def generate_hlsl(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode()) != common.HLSL_SHA256:
        raise ValueError("Only exact complete Q/B HLSL admitted")
    result, proof = transform(raw.decode(), True)
    return result.encode(), proof


def generate_runtime_shader(raw: bytes, arm: str = ARM) -> tuple[bytes, dict]:
    if arm != ARM:
        raise ValueError("Unregistered Water-rank execution arm")
    result, proof = generate_shader(raw)
    if common.digest(result.decode()) != PROVEN_SHADER_SHA256:
        raise ValueError("Runtime Water-rank source differs from native-token-proven bytes")
    return result, proof | {"canonical_output_sha256": PROVEN_SHADER_SHA256,
                           "native_projection_checked_this_execution": False}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    original = args.shader.read_bytes()
    shader, sp = generate_shader(original)
    hlsl, hp = generate_hlsl(args.hlsl.read_bytes())
    native = []
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        a = common.tokens(common.preprocess(prefix + original.decode(), False))
        b = common.tokens(common.preprocess(prefix + shader.decode(), False))
        if a != b:
            raise ValueError("Native ordinary/full-history tokens changed")
        native.append({"full_history": bool(prefix), "tokens": len(a), "exact": True})
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "water-rank.gdshader").write_bytes(shader)
    (args.output / "water-rank.hlsl").write_bytes(hlsl)
    report = {"schema": "cybersand.006a.water-oriented-rank.v1", "arm": ARM,
              "shader_sha256": common.digest(shader.decode()), "hlsl_sha256": common.digest(hlsl.decode()),
              "native_projections": native, "shader_proof": sp, "hlsl_proof": hp,
              "application_admission": False}
    (args.output / "constructor.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({key: report[key] for key in ("arm", "shader_sha256", "hlsl_sha256")}))


if __name__ == "__main__":
    main()
