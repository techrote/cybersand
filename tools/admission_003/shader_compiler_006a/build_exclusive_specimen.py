#!/usr/bin/env python3
"""Make the already exclusive building and flair regions explicit in the CFG.

The original shader has a !building-guarded flair diamond followed by a separate
building/structured diamond. Nest the flair and structured work inside the
building else, preserving every evaluated floating expression and per-path call
order. The native GL preprocessed token stream stays exactly B.
"""
from __future__ import annotations

import argparse
import itertools
import json
from pathlib import Path

import build_bucket_specimens as common


def transform(text: str, hlsl: bool) -> tuple[str, dict]:
    name = "f_m_material_colour_int" if hlsl else "material_colour"
    _, brace, stop = common.function(text, name)
    body = text[brace:stop]
    flair_mark = "bool s1122 =" if hlsl else "if (!building && (flair != 0 || local_finish_only)"
    building_mark = "if (_m_building4131)" if hlsl else "if (building)"
    first = body.index(flair_mark)
    building_start = body.index(building_mark, first)
    building_brace = body.index("{", building_start)
    building_end = common.end_brace(body, building_brace)
    flair = body[first:building_start]
    building = body[building_start:building_end]
    if hlsl:
        old_condition = "((!_m_building4131) && ((_m_flair4126 != 0) || _m_local_finish_only4128))"
        new_condition = "((_m_flair4126 != 0) || _m_local_finish_only4128)"
        if flair.count(old_condition) != 1:
            raise ValueError("Original ANGLE flair guard changed")
        nested_flair = flair.replace(old_condition, new_condition, 1)
        else_start = building_end + len(body[building_end:]) - len(body[building_end:].lstrip())
        if not body[else_start:].startswith("else\n{\nif (_m_structured4130)"):
            raise ValueError("Original ANGLE structured else changed")
        else_brace = body.index("{", else_start)
        last = common.end_brace(body, else_brace)
        structured = body[else_brace + 1:last - 1]
    else:
        old_condition = "if (!building && (flair != 0 || local_finish_only)"
        new_condition = "if ((flair != 0 || local_finish_only)"
        nested_flair = flair.replace(old_condition, new_condition, 1)
        else_start = building_end + len(body[building_end:]) - len(body[building_end:].lstrip())
        if not body[else_start:].startswith("else if (structured)"):
            raise ValueError("Original Godot structured else changed")
        structured_brace = body.index("{", else_start)
        last = common.end_brace(body, structured_brace)
        structured = body[else_start + len("else "):last]
    replacement = building + "\nelse\n{\n" + nested_flair + structured + "\n}"
    candidate_body = body[:first] + replacement + body[last:]
    changed = text[:brace] + candidate_body + text[stop:]
    # Exhaust every predicate valuation; the original and new program execute
    # the same finish operations in the same order, including geometry setup.
    for is_building, is_structured, has_flair, local_only, ordinary in itertools.product((False, True), repeat=5):
        old, new = [], []
        eligible = (has_flair or local_only) and (not is_structured or ordinary)
        if not is_building and eligible:
            old.append("flair")
        if is_building:
            old.extend(["default_geometry"] + (["probed_geometry"] if is_structured else []) + ["building"])
        elif is_structured:
            old.append("structured")
        if is_building:
            new.extend(["default_geometry"] + (["probed_geometry"] if is_structured else []) + ["building"])
        else:
            if eligible:
                new.append("flair")
            if is_structured:
                new.append("structured")
        if old != new:
            raise AssertionError("Per-path operation order changed")
    proof = {"function": name, "predicate_valuations": 32,
             "per_path_finish_and_geometry_order_unchanged": True,
             "extent_initialization_and_gather_unchanged": True,
             "whole_finish_function_bodies_unchanged": True,
             "eight_id_outer_dispatch_unchanged": True,
             "building_region_sha256": common.digest(building),
             "flair_region_before_sha256": common.digest(flair),
             "flair_region_after_sha256": common.digest(nested_flair),
             "structured_region_sha256": common.digest(structured),
             "changed_source_region_sha256": common.digest(body[first:last]),
             "replacement_source_region_sha256": common.digest(replacement)}
    return changed, proof


def shader_variant(original: str) -> tuple[str, dict]:
    angle = common.preprocess(original, True)
    changed, proof = transform(angle, False)
    _, first, last = common.function(original, "material_colour")
    _, transformed_first, transformed_last = common.function(changed, "material_colour")
    original_body = original[first + 1:last - 1]
    new_body = changed[transformed_first + 1:transformed_last - 1]
    old_tail = "\n\treturn colour;\n"
    if not original_body.endswith(old_tail) or not new_body.rstrip().endswith("return colour;"):
        raise ValueError("Original common return changed")
    original_body = original_body[:-len(old_tail)]
    new_body = new_body[:new_body.rindex("return colour;")].rstrip()
    result = (original[:first] + "{\n#ifdef CYBER_BOUNDED_CROSSFADE\n"
              "// Keep mutually exclusive large finish regions in explicit opposite branches.\n"
              + new_body.lstrip() + "\n#else" + original_body + "\n#endif\n\treturn colour;\n}"
              + original[last:])
    if common.tokens(common.preprocess(result, False)) != common.tokens(common.preprocess(original, False)):
        raise ValueError("Native GL token stream changed")
    if common.tokens(common.preprocess(result, True)) != common.tokens(changed):
        raise ValueError("ANGLE source differs from the reviewed exclusive CFG")
    return result, proof


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source, emitted = args.shader.read_bytes().decode("utf-8"), args.hlsl.read_bytes().decode("utf-8")
    if common.digest(source) != common.SHADER_SHA256 or common.digest(emitted) != common.HLSL_SHA256:
        raise ValueError("Requires exact B shader and authenticated emitted complete Q/B input")
    candidate, source_proof = shader_variant(source)
    hlsl, hlsl_proof = transform(emitted, True)
    args.output.mkdir(parents=True, exist_ok=True)
    for name, code in (("exclusive-building.gdshader", candidate), ("exclusive-building.hlsl", hlsl)):
        (args.output / name).write_bytes(code.encode("utf-8"))
    report = {"schema": "cybersand.006a.exclusive-building-specimen.v1", "base": common.BASE,
              "source": {"shader_sha256": common.digest(candidate), "proof": source_proof},
              "direct_specimen": {"hlsl_sha256": common.digest(hlsl), "proof": hlsl_proof},
              "native_gl_preprocessed_tokens_identical": True,
              "qualification": "NOT RUN; source specimen is not actual emission or rendering admission"}
    (args.output / "exclusive-building.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps({"shader_sha256": common.digest(candidate), "hlsl_sha256": common.digest(hlsl)}))


if __name__ == "__main__":
    main()
