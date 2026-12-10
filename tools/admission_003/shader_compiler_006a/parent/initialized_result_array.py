#!/usr/bin/env python3
"""Discriminate indexed-result lowering with fully initialized local storage.

The first indexed specimen compiled faster but its DXBC lost every flair switch.
That is adverse evidence, not an accepted optimization. This successor writes
both array elements before dispatch, although the original immutable-index proof
only reads the selected initialized element. Separate family arms distinguish
building and flair lowering. No original arithmetic or selected-case statement
is removed. Actual engine output and framebuffer qualification are mandatory.
"""
from __future__ import annotations

import build_bucket_specimens as common
import build_case_result_specimens as private_cases
import result_array as predecessor

ARMS = {
    "array_initialized_both": ("building", "flair"),
    "array_initialized_building": ("building",),
    "array_initialized_flair": ("flair",),
}


def transform(text: str, family: str, hlsl: bool) -> tuple[str, dict]:
    private, case_proof = private_cases.transform(text, family, hlsl)
    indexed, index_proof = predecessor.indexed_result(private, family, hlsl)
    prefix = "_c006a_" if hlsl else "c006a_"
    incoming = prefix + "case_input_" + family
    output = prefix + "case_result_" + family
    index = prefix + "case_index_" + family
    vector = "float4" if hlsl else "vec4"
    selected = vector + " " + output + "[2];\n" + output + "[" + index + "] = " + incoming + ";\n"
    initialized = (vector + " " + output + "[2];\n"
                   + output + "[0] = " + incoming + ";\n"
                   + output + "[1] = " + incoming + ";\n")
    if indexed.count(selected) != 1 or initialized in indexed:
        raise ValueError("Expected one fresh selected-element initialization")
    changed = indexed.replace(selected, initialized, 1)
    if changed.replace(initialized, selected, 1) != indexed:
        raise ValueError("Fully initialized carrier inverse differs")
    return changed, {
        "family": family, "private_cases": case_proof, "indexed_result": index_proof,
        "fully_initialized_elements": [0, 1],
        "initial_value": incoming,
        "additional_store_has_no_readers": True,
        "initialization_inverse_exact": True,
        "source_numerical_operations_changed": 0,
        "compiler_equivalence": "unqualified; predecessor lost flair in emitted DXBC",
    }


def generate_hlsl(raw: bytes, arm: str) -> tuple[bytes, dict]:
    if arm not in ARMS or common.digest(raw.decode()) != common.HLSL_SHA256:
        raise ValueError("Exact complete B HLSL and registered initialized arm required")
    text, proofs = raw.decode(), []
    for family in ARMS[arm]:
        text, proof = transform(text, family, True)
        proofs.append(proof)
    return text.encode(), {"arm": arm, "engine_emitted": False,
                           "application_candidate": True, "proofs": proofs,
                           "qualification": "No compiler, numerical, startup or runtime credit"}


def generate_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    if arm not in ARMS or common.digest(raw.decode()) != common.SHADER_SHA256:
        raise ValueError("Exact B palette and registered initialized arm required")
    original = raw.decode()
    # The existing constructor retains the entire original native branch and
    # source-specific ANGLE representations, including explicit full history.
    candidate, private = private_cases.shader_variant(original, ARMS[arm])
    expected, proofs = common.preprocess(original, True), []
    for family in ARMS[arm]:
        candidate, index_proof = predecessor.indexed_result(candidate, family, False)
        prefix = "c006a_"
        incoming = prefix + "case_input_" + family
        output = prefix + "case_result_" + family
        index = prefix + "case_index_" + family
        selected = "vec4 " + output + "[2];\n" + output + "[" + index + "] = " + incoming + ";\n"
        initialized = ("vec4 " + output + "[2];\n"
                       + output + "[0] = " + incoming + ";\n"
                       + output + "[1] = " + incoming + ";\n")
        if candidate.count(selected) != 1:
            raise ValueError("Unique shader initialization missing")
        previous = candidate
        candidate = candidate.replace(selected, initialized, 1)
        if candidate.replace(initialized, selected, 1) != previous:
            raise ValueError("Shader initialization inverse differs")
        expected, proof = transform(expected, family, False)
        proofs.append({"indexed_result": index_proof, "fully_initialized": proof})
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        if common.tokens(common.preprocess(prefix + candidate, False)) != common.tokens(common.preprocess(prefix + original, False)):
            raise ValueError("Native ordinary/full-history projection changed")
    if common.tokens(common.preprocess(candidate, True)) != common.tokens(expected):
        raise ValueError("ANGLE projection differs from independently transformed body")
    return candidate.encode(), {"arm": arm, "private_cases": private, "proofs": proofs,
                               "native_and_native_full_history_exact": True,
                               "rendering_parity": False, "application_admission": False}
