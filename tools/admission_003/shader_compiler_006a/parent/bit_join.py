#!/usr/bin/env python3
"""Carry exact result bits across existing eight-ID material-case joins.

The original private-case constructor preserves every case arithmetic body by
an invertible identifier rename. This additional representation encodes only
its result copies as uint bit patterns, XORs an existing uniform seed, joins
the integer values, and reverses the XOR once after the original switch.
For every uint32 value and seed, (bits XOR seed) XOR seed == bits. There is no
new floating-point arithmetic, sample, material predicate, or uniform.

Hypothesis: integer-valued joins may bound cross-branch float-expression
analysis differently from the already measured private float copies. FXC can
also remove this representation entirely. Only actual compiler observations
can distinguish those possibilities. Native GL remains the literal B branch.
Source bit preservation does not certify compiler or framebuffer equivalence.
"""
from __future__ import annotations

import re

import build_bucket_specimens as common
import build_case_result_specimens as private_cases


def encode_private_results(text: str, family: str, hlsl: bool) -> tuple[str, dict]:
    name = (("f_m_apply_building_finish_float4_int__m_BuildGeometry" if family == "building"
             else "f_m_apply_material_flair_float4_int_int") if hlsl
            else "apply_" + ("building_finish" if family == "building" else "material_flair"))
    _, brace, end = common.function(text, name)
    body = text[brace:end]
    prefix, colour = ("_c006a_", "_m_colour") if hlsl else ("c006a_", "colour")
    incoming = prefix + "case_input_" + family
    output = prefix + "case_result_" + family
    seed = prefix + "case_seed_" + family
    fvec, uvec = ("float4", "uint4") if hlsl else ("vec4", "uvec4")
    to_bits, from_bits = ("asuint", "asfloat") if hlsl else ("floatBitsToUint", "uintBitsToFloat")
    uniform = "_m_world_size_px.x" if hlsl else "world_size_px.x"
    mask = uvec + "(" + ", ".join([seed] * 4) + ")"
    old_declaration = fvec + " " + output + " = " + incoming + ";\n"
    new_declaration = ("uint " + seed + " = " + to_bits + "(" + uniform + ");\n"
                       + uvec + " " + output + " = " + to_bits + "(" + incoming + ") ^ " + mask + ";\n")
    old_final = colour + " = " + output + ";\n"
    new_final = colour + " = " + from_bits + "(" + output + " ^ " + mask + ");\n"
    if seed in body or body.count(old_declaration) != 1 or body.count(old_final) != 1:
        raise ValueError("Private result declaration/final copy missing, duplicate or already transformed")
    pattern = (re.escape(output) + r" = (" + re.escape(prefix + "case_colour_" + family)
               + r"_\d+_(?:\d+|default));\n")
    matches = list(re.finditer(pattern, body))
    if not matches:
        raise ValueError("No original private-case joins")
    changed = body
    for match in reversed(matches):
        replacement = output + " = " + to_bits + "(" + match[1] + ") ^ " + mask + ";\n"
        changed = changed[:match.start()] + replacement + changed[match.end():]
    changed = changed.replace(old_declaration, new_declaration, 1).replace(old_final, new_final, 1)
    restored = changed.replace(new_declaration, old_declaration, 1).replace(new_final, old_final, 1)
    for original_join, private in dict((match[0], match[1]) for match in matches).items():
        encoded = output + " = " + to_bits + "(" + private + ") ^ " + mask + ";\n"
        if restored.count(encoded) != body.count(original_join):
            raise ValueError("Encoded case result count differs from the original")
        restored = restored.replace(encoded, original_join)
    if restored != body:
        raise ValueError("Inverse bit transport did not reconstruct the complete private-case body")
    return text[:brace] + changed + text[end:], {
        "family": family, "result_copies_encoded": len(matches),
        "bit_identity": "For all uint32 b,s: (b XOR s) XOR s == b",
        "seed_source": uniform, "original_private_case_body_inverse_exact": True,
        "new_floating_point_operations": 0, "new_uniforms": 0, "new_texture_operations": 0,
        "all_original_switches_and_cases_retained": True,
    }


def generate_hlsl(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode("utf-8")) != common.HLSL_SHA256:
        raise ValueError("Only authentic complete Q/B emitted HLSL admitted")
    text, proofs = raw.decode("utf-8"), []
    for family in ("building", "flair"):
        text, case_proof = private_cases.transform(text, family, True)
        text, bit_proof = encode_private_results(text, family, True)
        proofs.append({"private_case": case_proof, "bit_transport": bit_proof})
    return text.encode("utf-8"), {
        "arm": "case_bits_both", "engine_emitted": False, "application_candidate": True,
        "mechanism": "integer bit transport across the retained eight-ID case joins", "families": proofs,
        "qualification": "NOT RUN: actual emission, compiler, original rendering and application controls required",
    }


def generate_shader(raw: bytes) -> tuple[bytes, dict]:
    original = raw.decode("utf-8")
    if common.digest(original) != common.SHADER_SHA256:
        raise ValueError("Only exact B palette source admitted")
    candidate, private_proofs = private_cases.shader_variant(original, ("building", "flair"))
    angle = common.preprocess(original, True)
    proofs = []
    for family in ("building", "flair"):
        candidate, proof = encode_private_results(candidate, family, False)
        angle, _ = private_cases.transform(angle, family, False)
        angle, _ = encode_private_results(angle, family, False)
        proofs.append(proof)
    if common.tokens(common.preprocess(candidate, False)) != common.tokens(common.preprocess(original, False)):
        raise ValueError("Original native GL projection differs")
    if common.tokens(common.preprocess(candidate, True)) != common.tokens(angle):
        raise ValueError("Candidate ANGLE projection differs from the reviewed transformation")
    return candidate.encode("utf-8"), {
        "private_case_proofs": private_proofs, "bit_transport_proofs": proofs,
        "original_native_projection_exact": True, "reviewed_angle_projection_exact": True,
        "rendering_parity": False, "application_admission": False,
    }
