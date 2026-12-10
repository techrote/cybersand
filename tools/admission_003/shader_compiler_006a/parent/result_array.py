#!/usr/bin/env python3
"""Test an indexed local result store across original material-case joins.

The measured compiler spends almost all sampled CPU time in optimization and
vectorization, including reference/read-write graph analysis. This specimen
keeps every original private case body, but joins its result through a two-cell
local array. The immutable index is one existing uniform's low representation
bit. It is always 0 or 1; only that same initialized element is ever read.

This is a distinct dataflow hypothesis, not a shader cache, texture bank,
integer-sampling substitution, effect deletion or numerical approximation.
The source inverse is exact, but compiler behavior and GPU cost are unknown.
An indexable temporary may cost more than the original register joins. Actual
emitted programs, original pixel controls and runtime costs remain mandatory.
"""
from __future__ import annotations

import re

import build_bucket_specimens as common
import build_case_result_specimens as private_cases


def indexed_result(text: str, family: str, hlsl: bool) -> tuple[str, dict]:
    name = (("f_m_apply_building_finish_float4_int__m_BuildGeometry"
             if family == "building" else "f_m_apply_material_flair_float4_int_int")
            if hlsl else "apply_" + ("building_finish" if family == "building"
                                    else "material_flair"))
    _, begin, end = common.function(text, name)
    original = text[begin:end]
    prefix, colour = ("_c006a_", "_m_colour") if hlsl else ("c006a_", "colour")
    vector = "float4" if hlsl else "vec4"
    incoming, output = prefix + "case_input_" + family, prefix + "case_result_" + family
    index = prefix + "case_index_" + family
    uniform = "_m_world_size_px.x" if hlsl else "world_size_px.x"
    bits = "asuint" if hlsl else "floatBitsToUint"
    old_declaration = vector + " " + output + " = " + incoming + ";\n"
    new_declaration = ("int " + index + " = int(" + bits + "(" + uniform + ") & uint(1));\n"
                       + vector + " " + output + "[2];\n"
                       + output + "[" + index + "] = " + incoming + ";\n")
    old_final = colour + " = " + output + ";\n"
    new_final = colour + " = " + output + "[" + index + "];\n"
    if index in text or original.count(old_declaration) != 1 or original.count(old_final) != 1:
        raise ValueError("Missing, duplicated or already transformed private result carrier")
    pattern = (re.escape(output) + r" = (" + re.escape(prefix + "case_colour_" + family)
               + r"_\d+_(?:\d+|default));\n")
    joins = list(re.finditer(pattern, original))
    if not joins:
        raise ValueError("No original selected-case result joins")
    # Every use is exhaustively classified before transformation. No selected
    # case can mutate the immutable index, alias the array, or read its other
    # uninitialized element.
    recognized = original.replace(old_declaration, "", 1).replace(old_final, "", 1)
    recognized = re.sub(pattern, "", recognized)
    if re.search(r"\b" + re.escape(output) + r"\b", common.masked(recognized)):
        raise ValueError("Unclassified private result use")
    changed = original
    for match in reversed(joins):
        replacement = output + "[" + index + "] = " + match[1] + ";\n"
        changed = changed[:match.start()] + replacement + changed[match.end():]
    changed = changed.replace(old_declaration, new_declaration, 1).replace(old_final, new_final, 1)
    restored = changed.replace(new_declaration, old_declaration, 1).replace(new_final, old_final, 1)
    for old, private in dict((match[0], match[1]) for match in joins).items():
        new = output + "[" + index + "] = " + private + ";\n"
        if restored.count(new) != original.count(old):
            raise ValueError("Selected-case indexed-store inverse count differs")
        restored = restored.replace(new, old)
    if restored != original:
        raise ValueError("Indexed result inverse did not reconstruct the entire original private body")
    return text[:begin] + changed + text[end:], {
        "family": family, "selected_case_store_sites": len(joins),
        "index_expression": bits + "(" + uniform + ") & uint(1)",
        "index_proof": "For every uint32 b, b AND 1 is 0 or 1; the index is written once",
        "initialization_proof": "The same immutable selected element is initialized before every case and the final load",
        "all_result_uses_classified": True, "private_case_body_inverse_exact": True,
        "new_floating_point_arithmetic": 0, "new_uniforms": 0,
        "new_texture_operations": 0, "local_result_vectors": 2,
        "gpu_tradeoff": "Requires actual indexable-temp/register/load-store and steady-state measurement",
    }


def generate_hlsl(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode()) != common.HLSL_SHA256:
        raise ValueError("Only authentic complete Q/B emitted HLSL admitted")
    text, proofs = raw.decode(), []
    for family in ("building", "flair"):
        text, private = private_cases.transform(text, family, True)
        text, result = indexed_result(text, family, True)
        proofs.append({"private_case": private, "indexed_result": result})
    return text.encode(), {"arm": "case_array_both", "engine_emitted": False,
                           "application_candidate": True, "proofs": proofs,
                           "qualification": "No compiler, framebuffer, startup or steady-state credit"}


def generate_shader(raw: bytes) -> tuple[bytes, dict]:
    original = raw.decode()
    if common.digest(original) != common.SHADER_SHA256:
        raise ValueError("Only exact B palette source admitted")
    candidate, private = private_cases.shader_variant(original, ("building", "flair"))
    angle, proofs = common.preprocess(original, True), []
    for family in ("building", "flair"):
        candidate, proof = indexed_result(candidate, family, False)
        angle, _ = private_cases.transform(angle, family, False)
        angle, _ = indexed_result(angle, family, False)
        proofs.append(proof)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        if common.tokens(common.preprocess(prefix + candidate, False)) != common.tokens(common.preprocess(prefix + original, False)):
            raise ValueError("Native ordinary/full-history projection changed")
    if common.tokens(common.preprocess(candidate, True)) != common.tokens(angle):
        raise ValueError("ANGLE projection differs from reviewed indexed-result body")
    return candidate.encode(), {"private_case": private, "indexed_result": proofs,
                                "native_and_native_full_history_exact": True,
                                "rendering_parity": False, "application_admission": False}
