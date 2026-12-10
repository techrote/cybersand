#!/usr/bin/env python3
"""Separate RGB and alpha storage inside the original material case bodies.

The sampled original compiler spends most of its time in Optimize/Vectorize,
including reference/read-write analysis. This specimen tests a distinct
representation: whole float3 RGB writes and scalar alpha writes instead of
partial writes to a float4 local. The previous private-float4 representation is
an explicit comparison control, not an accepted optimization.

Every original arithmetic expression, component, predicate and call remains
in place. Changes are initial component copies, a bijective component-name
mapping, split self-copies, and one final vector constructor containing only
copies. Both original eight-ID switches remain. Native GL keeps B literally.
This is a compiler hypothesis; actual emission, numeric and cost gates decide.
"""
from __future__ import annotations

import re

import build_bucket_specimens as common
import build_case_result_specimens as private_cases


def split_private(text: str, family: str, hlsl: bool) -> tuple[str, dict]:
    function = (("f_m_apply_building_finish_float4_int__m_BuildGeometry" if family == "building"
                 else "f_m_apply_material_flair_float4_int_int") if hlsl
                else "apply_" + ("building_finish" if family == "building" else "material_flair"))
    _, begin, end = common.function(text, function)
    original = text[begin:end]
    prefix = "_c006a_" if hlsl else "c006a_"
    vector, rgb_type = ("float4", "float3") if hlsl else ("vec4", "vec3")
    rgb_swizzle, alpha_swizzle = ("xyz", "w") if hlsl else ("rgb", "a")
    incoming, output = prefix + "case_input_" + family, prefix + "case_result_" + family
    pattern = (re.escape(vector) + r" (" + re.escape(prefix + "case_colour_" + family)
               + r"_\d+_(?:\d+|default)) = " + re.escape(incoming) + r";\n")
    declarations = list(re.finditer(pattern, original))
    if not declarations:
        raise ValueError("Original private-case declarations missing")
    names = sorted(set(match[1] for match in declarations), key=len, reverse=True)
    body = original
    component_changes, storage_changes, records = [], [], []
    for name in names:
        rgb, alpha = name + "_rgb", name + "_alpha"
        if re.search(r"\b(?:" + re.escape(rgb) + "|" + re.escape(alpha) + r")\b", common.masked(body)):
            raise ValueError("Split carrier already exists")
        accesses = list(re.finditer(r"\b" + re.escape(name) + r"\.([A-Za-z]+)\b", common.masked(body)))
        mapping = {}
        for match in accesses:
            swizzle = match[1]
            if swizzle == rgb_swizzle:
                replacement = rgb
            elif swizzle == alpha_swizzle:
                replacement = alpha
            elif len(swizzle) == 1 and swizzle in rgb_swizzle:
                replacement = rgb + "." + swizzle
            else:
                raise ValueError("Unregistered original private colour component: " + swizzle)
            old = name + "." + swizzle
            if replacement in mapping.values() and mapping.get(old) != replacement:
                raise ValueError("Component mapping is not bijective")
            mapping[old] = replacement
        for old, new in sorted(mapping.items(), key=lambda item: len(item[0]), reverse=True):
            count = len(re.findall(r"\b" + re.escape(old) + r"\b", common.masked(body)))
            body = re.sub(r"\b" + re.escape(old) + r"\b", new, body)
            component_changes.append((old, new, count))

        old_declaration = vector + " " + name + " = " + incoming + ";\n"
        new_declaration = (rgb_type + " " + rgb + " = " + incoming + "." + rgb_swizzle + ";\n"
                           + "float " + alpha + " = " + incoming + "." + alpha_swizzle + ";\n")
        old_join = output + " = " + name + ";\n"
        new_join = output + " = " + vector + "(" + rgb + ", " + alpha + ");\n"
        for old, new in ((old_declaration, new_declaration), (old_join, new_join)):
            count = body.count(old)
            if not count:
                raise ValueError("Original private carrier declaration/join missing")
            body = body.replace(old, new)
            storage_changes.append((old, new, count))
        identity_pattern = r"(?:\(\s*)?\b" + re.escape(name) + r"\s*=\s*" + re.escape(name) + r"\b\s*\)?\s*;"
        identities = sorted(set(match[0] for match in re.finditer(identity_pattern, common.masked(body))), key=len, reverse=True)
        for old in identities:
            new = "{ " + rgb + " = " + rgb + "; " + alpha + " = " + alpha + "; }"
            count = body.count(old)
            body = body.replace(old, new)
            storage_changes.append((old, new, count))
        if re.search(r"\b" + re.escape(name) + r"\b", common.masked(body)):
            raise ValueError("Original whole-vector use remains outside registered copy sites: " + name)
        records.append({"logical_case_local": name, "component_operations": len(accesses),
                        "original_swizzles": sorted(set(match[1] for match in accesses)),
                        "whole_vector_uses_exhaustively_classified": True})

    # Undo added storage first, then component names. This avoids interpreting
    # the new declarations and constructors as original arithmetic accesses.
    restored = body
    for old, new, count in reversed(storage_changes):
        if restored.count(new) != count:
            raise ValueError("Storage-copy inverse count differs")
        restored = restored.replace(new, old)
    for old, new, count in sorted(component_changes, key=lambda item: len(item[1]), reverse=True):
        found = len(re.findall(r"\b" + re.escape(new) + r"\b", common.masked(restored)))
        if found != count:
            raise ValueError("Component inverse count differs")
        restored = re.sub(r"\b" + re.escape(new) + r"\b", old, restored)
    if restored != original:
        raise ValueError("Inverse RGB/alpha mapping did not reconstruct the entire private-case body")
    return text[:begin] + body + text[end:], {
        "family": family, "logical_case_locals": len(names), "declarations_including_angle_duplicates": len(declarations),
        "cases": records, "private_case_body_reconstructed_exactly": True,
        "new_float_arithmetic": 0, "new_uniforms": 0, "new_samples": 0,
        "new_helper_functions": 0, "switches_and_predicates_unchanged": True,
        "mechanism": "whole float3 RGB and scalar alpha local writes instead of float4 component writes",
    }


def generate_hlsl(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode()) != common.HLSL_SHA256:
        raise ValueError("Exact complete Q/B emitted input required")
    text, proofs = raw.decode(), []
    for family in ("building", "flair"):
        text, private = private_cases.transform(text, family, True)
        text, split = split_private(text, family, True)
        proofs.append({"private_case": private, "rgb_alpha": split})
    return text.encode(), {"arm": "rgb_alpha_both", "application_candidate": True, "engine_emitted": False,
                            "proofs": proofs, "qualification": "No numerical, emission, startup or steady-state credit"}


def generate_shader(raw: bytes) -> tuple[bytes, dict]:
    original = raw.decode()
    if common.digest(original) != common.SHADER_SHA256:
        raise ValueError("Exact B palette source required")
    candidate, private = private_cases.shader_variant(original, ("building", "flair"))
    angle, proofs = common.preprocess(original, True), []
    for family in ("building", "flair"):
        candidate, proof = split_private(candidate, family, False)
        angle, _ = private_cases.transform(angle, family, False)
        angle, _ = split_private(angle, family, False)
        proofs.append(proof)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        if common.tokens(common.preprocess(prefix + candidate, False)) != common.tokens(common.preprocess(prefix + original, False)):
            raise ValueError("Native ordinary/full-history projection changed")
    if common.tokens(common.preprocess(candidate, True)) != common.tokens(angle):
        raise ValueError("ANGLE projection differs from reviewed split-carrier body")
    return candidate.encode(), {"private_case": private, "rgb_alpha": proofs,
                                "native_and_native_full_history_exact": True, "rendering_parity": False}
