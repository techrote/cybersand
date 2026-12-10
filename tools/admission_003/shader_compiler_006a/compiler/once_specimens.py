#!/usr/bin/env python3
"""Exact one-iteration source specimens informed by pinned ANGLE loop emission.

For every uint32 seed x, x != (x ^ 1) initially and equality holds after the
single update x ^= 1. The original body therefore executes once, without an
overflow, extra float operation, uniform, early exit or changed texture call.
The fragment arm contains the original implicit texture sample; pinned ANGLE
OutputHLSL uses hasGradientInCallGraph to emit LOOP there. The region arm has
only explicit non-shadow LOD0 samples and predicts no automatic LOOP.

These are source-derived predictions. Actual engine emission, compiler timing,
numerical and application qualification remain required before selection.
"""
from __future__ import annotations

import hashlib
import re

from compare_emission import tokens
from specimens import INPUT_SHA256, region, require, sha

SHADER_SHA256 = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
ANGLE = "aaebda1c5a40c15340d7a01a935a7c5398443272"
ARMS = ("fragment_once", "region_once")


def closing_brace(text, opening):
    require(text[opening] == "{", "Expected original opening brace")
    depth = 0
    for _, value, begin, _ in tokens(text[opening:]):
        depth += (value == "{") - (value == "}")
        if depth == 0:
            return opening + begin
    raise ValueError("Original fragment body is truncated")


def loop_prefix(hlsl, gradient):
    if hlsl:
        return ("\nuint _c006a_once_seed = asuint(_m_world_size_px.x);\n" +
                ("LOOP " if gradient else "") +
                "for (uint _c006a_once_phase = _c006a_once_seed; "
                "_c006a_once_phase != (_c006a_once_seed ^ 1u); "
                "_c006a_once_phase = (_c006a_once_phase ^ 1u))\n{\n")
    return ("#if defined(CYBER_BOUNDED_CROSSFADE)\n"
            "\t// Exact once-only loop: uint XOR1 changes the seed, then reaches its bound.\n"
            "\t// Keep the original body and its texture operations in their original order.\n"
            "\tuint c006a_once_seed = floatBitsToUint(world_size_px.x);\n"
            "\tfor (uint c006a_once_phase = c006a_once_seed; "
            "c006a_once_phase != (c006a_once_seed ^ uint(1)); "
            "c006a_once_phase = c006a_once_phase ^ uint(1)) {\n"
            "#endif\n")


def prove_body(body, gradient):
    values = [row[1] for row in tokens(body)]
    require(not {"return", "break", "continue", "discard"}.intersection(values),
            "Original selected body contains an enclosing-loop discontinuity")
    if gradient:
        require(body.count("gl_texture2D(") == 1,
                "Original fragment implicit texture call population changed")


def generate_hlsl(raw, arm):
    require(sha(raw) == INPUT_SHA256, "Only exact authenticated complete Q/B HLSL is admitted")
    require(arm in ARMS, "Unregistered exact-once compiler specimen")
    text = raw.decode("utf-8")
    gradient = arm == "fragment_once"
    if gradient:
        anchor = "bool _m_inside_view4180 = {0};"
        require(text.count(anchor) == 1, "Original complete fragment entry changed")
        opening = text.rfind("{", 0, text.index(anchor))
        require(not text[opening+1:text.index(anchor)].strip(), "Unexpected fragment entry prefix")
        a, b = opening+1, closing_brace(text, opening)
        body = text[a:b]
    else:
        a, b, body = region(text,
            "bool s1122 = ((!_m_building4131) && ((_m_flair4126 != 0) || _m_local_finish_only4128));",
            "if (((_m_material_id != 0) && (!_m_local_finish_only4128)))")
    prove_body(body, gradient)
    inserted = loop_prefix(True, gradient) + body + "\n}\n"
    changed = (text[:a] + inserted + text[b:]).encode("utf-8")
    require(changed[:a] == raw[:a] and changed[a+len(inserted.encode()):] == raw[b:],
            "Bytes outside original once-only body changed")
    return changed, {"arm": arm, "engine_emitted": False, "application_candidate": True,
        "mechanism": "exact uint XOR single iteration around original " + ("fragment" if gradient else "finish region"),
        "original_body_sha256": sha(body.encode()), "original_body_bytes": len(body.encode()),
        "body_bytes_preserved": True, "additional_float_arithmetic": False,
        "additional_uniforms": False, "original_texture_calls_preserved": True,
        "predicted_automatic_angle_loop_hint": gradient, "prediction_source_angle_commit": ANGLE,
        "new_loop_has_break_continue_return_discard": False,
        "proof": "For every uint32 x: x != x^1; after one update phase=x^1, condition is false",
        "qualification": "NOT RUN: actual engine emission, complete compiler and original numerical/application gates required"}


def generate_shader(raw, arm):
    require(sha(raw) == SHADER_SHA256, "Only exact published B shader is admitted")
    require(arm in ARMS, "Unregistered exact-once application specimen")
    text = raw.decode("utf-8")
    if arm == "fragment_once":
        anchor = "void fragment() {\n"
        require(text.count(anchor) == 1, "Original fragment entry changed")
        a = text.index(anchor) + len(anchor)
        b = text.rfind("\n}")
        require(b > a and not text[b+2:].strip(), "Original fragment is not final source definition")
        # Preserve its final line break as part of the literal original body.
        b += 1
        body = text[a:b]
    else:
        a, b, body = region(text, "\t\tif (!building && (flair != 0 || local_finish_only)\n",
                            "\t\tif (material_id != 0 && !local_finish_only) {\n")
    require(not {"return", "break", "continue", "discard"}.intersection(row[1] for row in tokens(body)),
            "Original source body has a loop discontinuity")
    inserted = loop_prefix(False, arm == "fragment_once") + body + "#if defined(CYBER_BOUNDED_CROSSFADE)\n\t}\n#endif\n"
    return (text[:a] + inserted + text[b:]).encode("utf-8")


def local_controls(raw, shader):
    seeds = sorted(set([*range(256), 0x7FFFFFFE, 0x7FFFFFFF, 0x80000000, 0xFFFFFFFE, 0xFFFFFFFF]))
    for seed in seeds:
        phase, count = seed, 0
        while phase != (seed ^ 1):
            count += 1
            require(count <= 1, "XOR once-only body repeated")
            phase ^= 1
        require(count == 1, "XOR once-only body skipped")
    rows = {}
    for arm in ARMS:
        hlsl, proof = generate_hlsl(raw, arm)
        source = generate_shader(shader, arm)
        rows[arm] = {"hlsl_sha256": sha(hlsl), "shader_sha256": sha(source), "proof": proof}
    refusals = []
    for label, call in (("changed baseline", lambda: generate_hlsl(raw+b"\n", "fragment_once")),
                        ("unknown arm", lambda: generate_hlsl(raw, "missing")),
                        ("duplicate source transformation", lambda: generate_shader(generate_shader(shader, "fragment_once"), "fragment_once"))):
        try:
            call()
        except ValueError:
            refusals.append(label)
        else:
            raise ValueError("Malformed source control accepted: " + label)
    return {"status": "PASS exact-once source controls only", "integer_rows": len(seeds),
            "all_uint32_proof": "XOR1 toggles exactly one bit and is its own inverse",
            "variants": rows, "refusals": refusals, "actual_engine_emission": False,
            "rendering_parity": False, "application_admission": False}
