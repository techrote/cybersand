#!/usr/bin/env python3
"""Compiler-cost diagnostic for a complementary complete-catalogue draw pair.

This does not install an application architecture or replace complete OFF with
one partition. Both programs would have to compile and execute unconditionally.
The pair is ANGLE/bounded-domain only. Native GL must retain one original draw:
each component's native projection is B, so drawing both would blend B twice.
The prospective pair draws to the same final target with complementary pixel
ownership, so each original final colour/blend occurs once and no intermediate
half-float colour transport is introduced. The current displayed material ID
selects building81..131 versus its complete complement; previous-base history,
overlays and the original complete catalogue remain represented across the pair.

Cached pixels belong only to the complement program. Uncached pixels use the
original displayed-ID operation, after the original implicit TEXTURE sample.
The building program owns only inside-view building pixels, permitting only its
building/local-finish predicates and its unreachable Empty ambient region to be
constant. The complement program can only set building=false. Original finish
bodies, eight-ID dispatch, sample expressions and float operations stay literal.

Every component remains nondeployable until a reviewed host draw-pair contract,
all-program readiness, original numerical qualification and actual whole-draw
cost are implemented. Summed same-host compiler wall/CPU is the first decision
gate. Either component alone omits material pixels and is never complete OFF.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

import build_bucket_specimens as common

ARMS = ("draw_building", "draw_complement")
PROVEN_SHADER_SHA256 = {
    "draw_building": "bec4b47275b0089c7d94c32fe059d53ecac2916957d37a2c336f0f29e429746e",
    "draw_complement": "016179b31d0503c710a01f0a5e4aedf31a2a884c9883c0d6c4dbfbd197323f54",
}


def replace_once(text: str, old: str, new: str, label: str) -> str:
    if text.count(old) != 1:
        raise ValueError("Original partition anchor missing or duplicated: " + label)
    return text.replace(old, new, 1)


def guarded(original: str, alternative: str) -> str:
    return "#if defined(CYBER_BOUNDED_CROSSFADE)\n" + alternative + "#else\n" + original + "#endif\n"


def transform(text: str, arm: str, hlsl: bool, *, verify_projection: bool = True) -> tuple[str, dict]:
    if arm not in ARMS:
        raise ValueError("Unregistered draw partition")
    building = arm == "draw_building"
    selected = "true" if building else "false"
    name = "f_m_material_colour_int" if hlsl else "material_colour"
    start, brace, end = common.function(text, name)
    body = text[brace:end]
    old = ("bool _m_building4131 = ((_m_material_id >= 81) && (_m_material_id <= 131));\n"
           if hlsl else "\t\tbool building = material_id >= 81 && material_id <= LAST_MATERIAL_ID;\n")
    new = ("bool _m_building4131 = " + selected + ";\n" if hlsl
           else "\t\tbool building = " + selected + ";\n")
    body = replace_once(body, old, new if hlsl else guarded(old, new), "building predicate")
    if building:
        old = ("bool _m_local_finish_only4128 = ((_m_material_id >= 132) && (_m_material_id <= 197));\n"
               if hlsl else "\tbool local_finish_only = material_id >= 132 && material_id <= 197;\n")
        new = "bool _m_local_finish_only4128 = false;\n" if hlsl else "\tbool local_finish_only = false;\n"
        body = replace_once(body, old, new if hlsl else guarded(old, new), "building local-only predicate")
    result = text[:brace] + body + text[end:]

    if hlsl:
        declaration = ("int _m_material_id4200 = f_m_displayed_material_id_int(_m_stored_material_id4198, "
                       "_m_condition4199, _m_world_pixel4189, _m_cell_fraction4190, false);\n")
        pixel_is_building = "(_m_inside_view4180 && (_m_material_id4200 >= 81) && (_m_material_id4200 <= 131))"
        ownership = "if (" + ("!" if building else "") + pixel_is_building + ") { discard; }\n"
    else:
        match = re.search(r"\tint material_id = displayed_material_id\(\n.*?\n\t\);\n", result, re.S)
        if match is None:
            raise ValueError("Original displayed-ID declaration missing")
        declaration = match[0]
        pixel_is_building = "(inside_view && material_id >= 81 && material_id <= LAST_MATERIAL_ID)"
        ownership = ("#if defined(CYBER_BOUNDED_CROSSFADE)\n\tif (" + ("!" if building else "")
                     + pixel_is_building + ") { discard; }\n#endif\n")
    result = replace_once(result, declaration, declaration + ownership, "current pixel ownership")

    if building:
        old = "if (_m_cached4194)\n" if hlsl else "\tif (cached) {\n"
        check = ("if (_m_cached4194) { discard; }\n" if hlsl else
                 "#if defined(CYBER_BOUNDED_CROSSFADE)\n\tif (cached) { discard; }\n#endif\n")
        result = replace_once(result, old, check + old, "cached pixel ownership")
        old = ("if (((_m_material_id4200 == 0) && _m_inside_view4180))\n" if hlsl else
               "\tif (material_id == 0 && inside_view) {\n")
        new = "if (false)\n" if hlsl else "\tif (false) {\n"
        result = replace_once(result, old, new if hlsl else guarded(old, new), "unreachable Empty ambient region")

    # No helper body changes: only three predicates in the dispatch/fragment and
    # the added disjoint discard masks. Original eight-ID finish bodies survive.
    for helper in ("apply_building_finish", "apply_material_flair", "apply_structured_fill"):
        hname = ({"apply_building_finish": "f_m_apply_building_finish_float4_int__m_BuildGeometry",
                  "apply_material_flair": "f_m_apply_material_flair_float4_int_int",
                  "apply_structured_fill": "f_m_apply_structured_fill_float4_int_int_int4_float4"}[helper]
                 if hlsl else helper)
        a, _, b = common.function(text, hname)
        if text[a:b] not in result:
            raise ValueError("Original finish body changed: " + helper)
    if not hlsl and verify_projection:
        for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
            if common.tokens(common.preprocess(prefix + text, False)) != common.tokens(common.preprocess(prefix + result, False)):
                raise ValueError("Original native projection changed")
        for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
            active = common.preprocess(prefix + text, True)
            if len(re.findall(r"\bmaterial_colour\s*\(", common.masked(active))) != 2:
                raise ValueError("Partition proof requires one complete material-colour caller")
    return result, {
        "arm": arm, "engine_emitted": False, "application_candidate": False,
        "mechanism": "Complementary complete-catalogue draws; compiler-cost diagnostic only",
        "owned_uncached_pixels": "inside_view and displayed ID81..131" if building else "complement of inside_view and displayed ID81..131",
        "owns_cached_pixels": not building,
        "original_finish_bodies_literal": True, "eight_id_dispatch_literal": True,
        "original_previous_base_history_literal": True,
        "native_and_native_full_history_projection_exact": not hlsl and verify_projection,
        "new_floating_point_arithmetic": 0, "new_uniforms": 0,
        "new_discard_sites": 2 if building else 1,
        "required_population": list(ARMS),
        "host_domain_requirement": "ANGLE/bounded pair only; native GL retains exactly one original draw",
        "selection": "Neither component is independently complete; no host architecture or runtime admission supplied",
    }


def generate_hlsl(raw: bytes, arm: str) -> tuple[bytes, dict]:
    text = raw.decode("utf-8")
    if common.digest(text) != common.HLSL_SHA256:
        raise ValueError("Only exact complete Q/B emitted HLSL admitted")
    result, proof = transform(text, arm, True)
    return result.encode("utf-8"), proof


def generate_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    text = raw.decode("utf-8")
    if common.digest(text) != common.SHADER_SHA256:
        raise ValueError("Only exact B palette source admitted")
    result, proof = transform(text, arm, False)
    return result.encode("utf-8"), proof


def generate_runtime_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    """Portable reconstruction of exactly the two already token-proven sources.

    Windows need not provide an unrelated cpp toolchain. This does not accept a
    new shader or weaken generate_shader's preprocessor proof: both the original
    input and the complete reconstructed output must match frozen identities.
    """
    text = raw.decode("utf-8")
    if common.digest(text) != common.SHADER_SHA256 or arm not in PROVEN_SHADER_SHA256:
        raise ValueError("Exact B and a source-proven component required")
    result, proof = transform(text, arm, False, verify_projection=False)
    if common.digest(result) != PROVEN_SHADER_SHA256[arm]:
        raise ValueError("Portable component differs from native-token-proven source")
    proof.update(native_projection_checked_this_execution=False,
                 known_native_token_proven_source_sha256=PROVEN_SHADER_SHA256[arm],
                 portable_source_identity_exact=True)
    return result.encode("utf-8"), proof


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    rows = []
    for arm in ARMS:
        shader, sp = generate_shader(args.shader.read_bytes(), arm)
        hlsl, hp = generate_hlsl(args.hlsl.read_bytes(), arm)
        (args.output / (arm + ".gdshader")).write_bytes(shader)
        (args.output / (arm + ".hlsl")).write_bytes(hlsl)
        rows.append({"arm": arm, "shader_sha256": common.digest(shader.decode()),
                     "hlsl_sha256": common.digest(hlsl.decode()), "shader_proof": sp, "hlsl_proof": hp})
    records = {"schema": "cybersand.006a.draw-partition-diagnostic.v1", "variants": rows,
               "compiler_decision_rule": "Sum both same-host component wall and thread CPU costs, including all program compilations",
               "runtime_qualification": False}
    (args.output / "draw-partition-specimens.json").write_text(json.dumps(records, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps(records))


if __name__ == "__main__":
    main()
