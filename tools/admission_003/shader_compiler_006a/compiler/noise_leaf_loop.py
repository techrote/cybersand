#!/usr/bin/env python3
"""Share the four exact corner hash operations in one small value-noise loop.

This does not bank independent noise callsites, change their arguments, or
rewrite cheap_hash arithmetic. A four-entry shift register holds the corner
results; the first argument remains i, not i+0. The original f interpolation
and nested mix/lerp expression remain literal. Native GL retains the original
preprocessor branch.

The uint loop is uniform and exactly four iterations for every seed bit pattern:
let index=cursor XOR seed. It starts at zero, updates to index+1, and stops at
four. All additions are therefore in [1,4], without uint overflow. Its body has
no implicit texture operation, derivative, break, continue, return or discard.
Pinned ANGLE is consequently not expected to emit its automatic LOOP hint.
The hinted arm is a separately marked nondeployable HLSL discriminator only.

Source operation preservation does not establish GPU numerical equality: FXC
may optimize different constant/call contexts differently. Actual emission,
original strict rendering controls, startup and steady-state cost are required.
"""
from __future__ import annotations

import re

from compare_emission import tokens
from once_specimens import SHADER_SHA256, closing_brace
from specimens import INPUT_SHA256, require, sha

ARMS = ("noise_leaf_loop", "noise_leaf_loop_hint")


def function_bounds(text, name):
    matches = list(re.finditer(r"\bfloat\s+" + re.escape(name) + r"\s*\(", text))
    require(len(matches) == 1, "Original leaf function missing or duplicated: " + name)
    start = matches[0].start()
    brace = text.index("{", matches[0].end())
    return start, brace, closing_brace(text, brace) + 1


def transform(text, hlsl, hint=False):
    require(hlsl or not hint, "Compiler-only loop hint has no deployable shader representation")
    name = "f_m_value_noise" if hlsl else "value_noise"
    hash_name = "f_m_cheap_hash" if hlsl else "cheap_hash"
    start, _, end = function_bounds(text, name)
    old_function = text[start:end]
    declarations = (
        "float _m_a3144 = f_m_cheap_hash(_m_i3142);\n"
        "float _m_b3145 = f_m_cheap_hash((_m_i3142 + float2(1.0, 0.0)));\n"
        "float _m_c3146 = f_m_cheap_hash((_m_i3142 + float2(0.0, 1.0)));\n"
        "float _m_d3147 = f_m_cheap_hash((_m_i3142 + float2(1.0, 1.0)));\n"
    ) if hlsl else (
        "\tfloat a = cheap_hash(i);\n"
        "\tfloat b = cheap_hash(i + vec2(1.0, 0.0));\n"
        "\tfloat c = cheap_hash(i + vec2(0.0, 1.0));\n"
        "\tfloat d = cheap_hash(i + vec2(1.0, 1.0));\n"
    )
    require(old_function.count(declarations) == 1, "Four original corner declarations changed")
    if hlsl:
        p = "_c006a_noise_"
        i, seed_expr, one, four = "_m_i3142", "asuint(_m_world_size_px.x)", "1u", "4u"
        v2, v4, indent = "float2", "float4", ""
        assignments = "\n".join("float " + original + " = " + p + "hashes." + component + ";"
                                  for original, component in zip(("_m_a3144", "_m_b3145", "_m_c3146", "_m_d3147"), "xyzw")) + "\n"
    else:
        p = "c006a_noise_"
        i, seed_expr, one, four = "i", "floatBitsToUint(world_size_px.x)", "uint(1)", "uint(4)"
        v2, v4, indent = "vec2", "vec4", "\t"
        assignments = "\n".join(indent + "float " + original + " = " + p + "hashes." + component + ";"
                                  for original, component in zip("abcd", "xyzw")) + "\n"
    loop = (
        indent + "uint " + p + "seed = " + seed_expr + ";\n" +
        indent + v4 + " " + p + "hashes = " + v4 + "(0.0, 0.0, 0.0, 0.0);\n" +
        indent + ("LOOP " if hint else "") + "for (uint " + p + "cursor = " + p + "seed; " +
        p + "cursor != (" + p + "seed ^ " + four + "); " + p + "cursor = " + p + "seed ^ ((" + p + "cursor ^ " + p + "seed) + " + one + ")) {\n" +
        indent + "\tuint " + p + "index = " + p + "cursor ^ " + p + "seed;\n" +
        indent + "\t" + v2 + " " + p + "corner = " + i + ";\n" +
        indent + "\tif (" + p + "index == " + ("1u" if hlsl else "uint(1)") + ") " + p + "corner = " + i + " + " + v2 + "(1.0, 0.0);\n" +
        indent + "\tif (" + p + "index == " + ("2u" if hlsl else "uint(2)") + ") " + p + "corner = " + i + " + " + v2 + "(0.0, 1.0);\n" +
        indent + "\tif (" + p + "index == " + ("3u" if hlsl else "uint(3)") + ") " + p + "corner = " + i + " + " + v2 + "(1.0, 1.0);\n" +
        indent + "\tfloat " + p + "hash = " + hash_name + "(" + p + "corner);\n" +
        indent + "\t" + p + "hashes = " + v4 + "(" + p + "hashes.y, " + p + "hashes.z, " + p + "hashes.w, " + p + "hash);\n" +
        indent + "}\n" + assignments
    )
    replacement = loop if hlsl else (
        "#if defined(CYBER_BOUNDED_CROSSFADE)\n" +
        "\t// Four exact corner hashes, preserving i and the original corner additions.\n" +
        loop + "#else\n" + declarations + "#endif\n"
    )
    changed_function = old_function.replace(declarations, replacement)
    result = text[:start] + changed_function + text[end:]
    require(result[:start] == text[:start] and result[start + len(changed_function):] == text[end:],
            "Source outside the original value_noise helper changed")
    hstart, _, hend = function_bounds(text, hash_name)
    require(text[hstart:hend] in result, "Original cheap_hash body changed")
    before, after = old_function.split(declarations)
    require(changed_function.startswith(before) and changed_function.endswith(after),
            "Original coordinate/fade arithmetic or interpolation tail changed")
    require(not {"return", "break", "continue", "discard", "texture", "dFdx", "dFdy", "fwidth"}.intersection(
        value for _, value, _, _ in tokens(loop)), "Leaf loop has an unexpected discontinuity or gradient")
    return result, {
        "changed_function": name,
        "original_cheap_hash_bytes_literal": True,
        "original_before_and_after_corner_bytes_literal": True,
        "original_corner_order": ["i", "i + (1,0)", "i + (0,1)", "i + (1,1)"],
        "first_corner_has_no_added_zero_operation": True,
        "original_noise_callsites_unchanged": True,
        "corner_result_storage": "Four-entry shift register; only float copies, no arithmetic",
        "new_float_arithmetic": False,
        "new_uniforms": False,
        "predicted_automatic_angle_loop_hint": False,
        "explicit_diagnostic_loop_hint": hint,
        "loop_termination_proof": "index = cursor XOR seed starts0, increments exactly1 through4; XOR is bijective, so stopping cursor=seed XOR4 is exactly index4",
        "integer_addition_range": [1, 4],
        "new_loop_has_discontinuity_or_gradient": False,
        "qualification": "No actual engine emission, numerical equality, startup or steady-state qualification yet",
    }


def generate_hlsl(raw, arm="noise_leaf_loop"):
    require(sha(raw) == INPUT_SHA256, "Only exact complete Q/B emitted HLSL admitted")
    require(arm in ARMS, "Unregistered noise leaf compiler specimen")
    result, proof = transform(raw.decode("utf-8"), True, arm.endswith("_hint"))
    return result.encode("utf-8"), {"arm": arm, "engine_emitted": False,
        "application_candidate": not arm.endswith("_hint"), "proof": proof}


def generate_shader(raw):
    require(sha(raw) == SHADER_SHA256, "Only exact published B shader admitted")
    result, proof = transform(raw.decode("utf-8"), False)
    return result.encode("utf-8"), proof


def local_controls(raw, shader):
    traces = []
    seeds = sorted(set([*range(256), 0x7FFFFFFC, 0x7FFFFFFF, 0x80000000, 0xFFFFFFFC, 0xFFFFFFFF]))
    for seed in seeds:
        cursor, values, indices = seed, [None]*4, []
        while cursor != seed ^ 4:
            index = cursor ^ seed
            indices.append(index)
            require(len(indices) <= 4, "Four-corner loop repeats")
            values = values[1:] + [index]
            cursor = seed ^ ((cursor ^ seed) + 1)
        require(indices == values == [0, 1, 2, 3], "Corner iteration or shift-register order differs")
        traces.append({"seed": seed, "indices": indices, "result_lanes": values})
    source, source_proof = generate_shader(shader)
    arms = {}
    for arm in ARMS:
        output, proof = generate_hlsl(raw, arm)
        arms[arm] = {"hlsl_sha256": sha(output), "proof": proof}
    refusals = []
    for label, call in (("changed baseline", lambda: generate_hlsl(raw+b"\n")),
                        ("unknown arm", lambda: generate_hlsl(raw, "unknown")),
                        ("duplicate source transform", lambda: generate_shader(source)),
                        ("hint as shader", lambda: transform(shader.decode(), False, True))):
        try:
            call()
        except ValueError:
            refusals.append(label)
        else:
            raise ValueError("Invalid noise leaf control accepted: " + label)
    return {"status": "PASS source/uint trace controls only", "arms": arms, "shader_sha256": sha(source),
            "source_proof": source_proof, "uint_boundary_traces": traces, "refusals": refusals,
            "rendering_parity": False, "application_admission": False}
