#!/usr/bin/env python3
"""Carry exact Water coverage neighbour IDs into the existing material gather.

Only a completed original four-texel oriented-coverage read sets the carrier
valid. The current material finish then uses those same decoded IDs instead of
sampling the same immutable explicit-LOD texels again. Other paths retain the
complete original gather. No texture, uniform, upload, history predicate or
floating arithmetic is introduced. Both native domains preprocess to B.

This is an execution specimen. Actual FXC branch retention, raw framebuffer
identity and sustained cost remain mandatory; longer live ranges may regress.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import build_bucket_specimens as common

ARM = "water_neighbour_reuse"
CANONICAL_SHA256 = "93194f3295545a718a388636c09044c3ce2061b188d8f28f0a11f1dde1cb2b0c"
OPEN = "#if defined(CYBER_BOUNDED_CROSSFADE)\n"
CLOSE = "#endif\n"


def require(value, message):
    if not value:
        raise ValueError(message)


def function(text, name):
    matches = list(re.finditer(r"^(?:int|vec4|void) " + re.escape(name) + r"\(", text, re.M))
    require(len(matches) == 1, "Missing/duplicate original function: " + name)
    begin = matches[0].start()
    brace = text.index("{", matches[0].end())
    depth = 1
    end = brace + 1
    while depth:
        require(end < len(text), "Unclosed original function")
        depth += (text[end] == "{") - (text[end] == "}")
        end += 1
    return begin, end, text[begin:end]


def exact(text, old, new):
    require(text.count(old) == 1, "Original source anchor missing or duplicated: " + old[:90])
    return text.replace(old, new, 1)


def carrier_signature(text):
    old = "\tbool previous_snapshot\n)"
    new = "\tbool previous_snapshot\n" + OPEN + (
        "\t, out bool c006a_neighbours_ready, out ivec4 c006a_neighbours\n"
    ) + CLOSE + ")"
    return exact(text, old, new)


def carrier_initialization(text):
    brace = text.index("{") + 1
    return text[:brace] + "\n" + OPEN + (
        "\tc006a_neighbours_ready = false;\n"
        "\tc006a_neighbours = ivec4(0);\n"
    ) + CLOSE + text[brace:]


def construct(raw):
    require(common.digest(raw.decode()) == common.SHADER_SHA256, "Exact published B shader required")
    original = raw.decode()
    require("c006a_neighbours" not in original, "Repeated carrier transform")
    result = original
    changes = []

    def update(name, change):
        nonlocal result
        start, end, before = function(result, name)
        after = change(before)
        require(before != after, "Empty function transformation")
        result = result[:start] + after + result[end:]
        changes.append((name, before, after))

    def sample(text):
        text = exact(text,
            "int sampled_water_condition_byte(vec2 pixel, bool previous_snapshot) {",
            "int sampled_water_condition_byte(vec2 pixel, bool previous_snapshot\n" + OPEN +
            "\t, out int c006a_neighbour_id\n" + CLOSE + ") {")
        old = "\tint material_id = int(floor(cell_sample.r * 255.0 + 0.5));\n"
        return exact(text, old, old + OPEN + "\tc006a_neighbour_id = material_id;\n" + CLOSE)
    update("sampled_water_condition_byte", sample)

    def oriented(text):
        text = carrier_initialization(carrier_signature(text))
        for coordinate, lane in (("1.0, 0.0", "w"), ("-1.0, 0.0", "z"),
                                 ("0.0, 1.0", "y"), ("0.0, -1.0", "x")):
            old = "\t\tworld_pixel + vec2(" + coordinate + "), previous_snapshot\n"
            text = exact(text, old, old + OPEN + "\t\t, c006a_neighbours." + lane + "\n" + CLOSE)
        old = "\tint magnitude_x = abs(gradient_x);"
        return exact(text, old, OPEN + (
            "\t// All four original explicit-LOD samples and ID decodes completed.\n"
            "\tc006a_neighbours_ready = true;\n"
        ) + CLOSE + old)
    update("water_oriented_mask", oriented)

    def displayed(text):
        text = carrier_initialization(carrier_signature(text))
        old = "\t\tmask = water_oriented_mask(condition_byte, world_pixel, previous_snapshot);"
        new = "\t\tmask = water_oriented_mask(condition_byte, world_pixel, previous_snapshot\n" + OPEN + (
            "\t\t\t, c006a_neighbours_ready, c006a_neighbours\n"
        ) + CLOSE + "\t\t);"
        return exact(text, old, new)
    update("displayed_material_id", displayed)

    def material(text):
        old = "\tbool previous_snapshot\n)"
        new = "\tbool previous_snapshot\n" + OPEN + (
            "\t, bool c006a_neighbours_ready, ivec4 c006a_neighbours\n"
        ) + CLOSE + ")"
        text = exact(text, old, new)
        old = "\t\t// One gather from the snapshot being shaded feeds all neighbour users.\n"
        text = exact(text, old, OPEN + (
            "\t\tif (c006a_neighbours_ready) {\n"
            "\t\t\tneighbours = c006a_neighbours;\n"
            "\t\t} else {\n"
        ) + CLOSE + old)
        old = "\t\t\tsampled_material_id(world_pixel + vec2(1.0, 0.0), previous_snapshot)\n\t\t);\n"
        return exact(text, old, old + OPEN + "\t\t}\n" + CLOSE)
    update("material_colour", material)

    def fragment(text):
        old = "\tint material_id = displayed_material_id(\n"
        text = exact(text, old, OPEN + (
            "\tbool c006a_current_neighbours_ready;\n"
            "\tivec4 c006a_current_neighbours;\n"
        ) + CLOSE + old)
        old = "\t\tcell_fraction,\n\t\tfalse\n\t);"
        text = exact(text, old, "\t\tcell_fraction,\n\t\tfalse\n" + OPEN + (
            "\t\t, c006a_current_neighbours_ready, c006a_current_neighbours\n"
        ) + CLOSE + "\t);")
        old = "\t\tinside_view ? condition : 0.0, world_pixel, false);"
        text = exact(text, old, "\t\tinside_view ? condition : 0.0, world_pixel, false\n" + OPEN + (
            "\t\t, c006a_current_neighbours_ready, c006a_current_neighbours\n"
        ) + CLOSE + "\t);")
        old = "\t\tint previous_material_id = displayed_material_id(\n"
        text = exact(text, old, OPEN + (
            "\t\t// The previous bounded finish does not consume neighbour IDs.\n"
            "\t\tbool c006a_previous_neighbours_ready;\n"
            "\t\tivec4 c006a_previous_neighbours;\n"
        ) + CLOSE + old)
        old = "\t\t\tcell_fraction,\n\t\t\ttrue\n\t\t);"
        return exact(text, old, "\t\t\tcell_fraction,\n\t\t\ttrue\n" + OPEN + (
            "\t\t\t, c006a_previous_neighbours_ready, c006a_previous_neighbours\n"
        ) + CLOSE + "\t\t);")
    update("fragment", fragment)

    inverse = result
    for name, before, after in reversed(changes):
        inverse = exact(inverse, after, before)
    require(inverse == original, "Entire shader inverse differs")
    require(result.count("textureLod(") == original.count("textureLod(")
            and result.count("texture(") == original.count("texture(")
            and result.count("texelFetch(") == original.count("texelFetch("),
            "Original texture expression population changed")
    # These literal coordinate and decode expressions are identical in both
    # producers. Only the condition helper additionally observes the green lane.
    _, _, old_sample = function(original, "sampled_water_condition_byte")
    _, _, old_material_sample = function(original, "sampled_material_id")
    coordinate = ("\tvec2 clamped_pixel = clamp(floor(pixel), vec2(0.0), world_size_px - vec2(1.0));\n"
                  "\tvec2 world_uv = (clamped_pixel + vec2(0.5)) / world_size_px;\n")
    require(coordinate in old_sample and coordinate in old_material_sample,
            "Original producer coordinate arithmetic differs")
    require("int(floor(cell_sample.r * 255.0 + 0.5))" in old_sample
            and "int(floor(stored * 255.0 + 0.5))" in old_material_sample,
            "Original producer material decode differs")
    return result.encode(), {
        "arm": ARM,
        "changed_functions": [name for name, _, _ in changes],
        "entire_shader_inverse_exact": True,
        "native_original_signature_and_arithmetic_retained": True,
        "same_literal_coordinate_and_id_decode_expressions": True,
        "carrier_valid_only_after_all_four_original_reads": True,
        "carrier_order": {"x": "above", "y": "below", "z": "left", "w": "right"},
        "current_finish_sampler_join": "Both projection and material_colour use previous_snapshot=false at unchanged world_pixel",
        "previous_projection": "Original previous snapshot reads retained; its separate carrier is not used by the bounded base-colour finish",
        "fallback": "Original four-read gather retained whenever coverage did not evaluate all four neighbours",
        "unchanged_texture_expression_count": True,
        "new_textures_uniforms_uploads_or_resources": False,
        "floating_operations_changed": False,
        "performance_credit": False,
        "numerical_acceptance": False,
        "required_actual_evidence": "Original actual engine emission: live cached IDs bypass four repeated reads; complete strict pixels and sustained scene frames; inspect added live-register pressure",
    }


def generate_runtime_shader(raw, arm):
    require(arm == ARM, "Unregistered Water neighbour-reuse arm")
    changed, proof = construct(raw)
    require(common.digest(changed.decode()) == CANONICAL_SHA256, "Reviewed candidate bytes differ")
    return changed, proof


def generate_shader(raw):
    changed, proof = construct(raw)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        require(common.tokens(common.preprocess(prefix + changed.decode(), False))
                == common.tokens(common.preprocess(prefix + raw.decode(), False)),
                "Protected native preprocessor projection differs")
    proof["both_native_preprocessor_domains_exact_B"] = True
    return changed, proof


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    changed, proof = generate_shader(args.baseline.read_bytes())
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "water-neighbour-reuse.gdshader").write_bytes(changed)
    (args.output / "constructor.json").write_text(json.dumps(proof, indent=2, sort_keys=True) + "\n")
    print(common.digest(changed.decode()))
