#!/usr/bin/env python3
"""Evaluate the observable cellular-owner hash once after the original search.

The original search overwrites owner whenever a closer site appears; no search
decision reads owner. This variant captures the exact hash argument at those
same updates and hashes only the final winner. Nearest/second distances, all
nine length operations, candidate order and strict-less tie rules stay literal.
It is not the rejected linearized search, squared-distance approximation or a
noise bank. Native GL keeps the literal original helper. Actual compiler output,
finite pixels and sustained full-HD timings remain required.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

import build_bucket_specimens as common

ARM = "cell_owner_final"
PROVEN_SHADER_SHA256 = "18fc720fffa38f8b460b09c5cee6563910eecaaae7a166deacc2bc7096dc2456"


def span(text: str, name: str, vector: str) -> tuple[int, int, int]:
    matches = list(re.finditer(r"\b" + vector + r"\s+" + name + r"\s*\(", common.masked(text)))
    if len(matches) != 1:
        raise ValueError("Original cellular helper missing or duplicated")
    start = matches[0].start()
    brace = text.index("{", matches[0].end())
    return start, brace, common.end_brace(text, brace)


def transform(text: str, hlsl: bool) -> tuple[str, dict]:
    name = "f_m_cell_field" if hlsl else "cell_field"
    start, brace, end = span(text, name, "float3" if hlsl else "vec3")
    original = text[brace + 1:end - 1]
    if hlsl:
        declaration = "float _m_owner3326 = {0.0};\n"
        argument = "(_m_candidate3329 + vec2_ctor((_m_seed + 3.0)))"
        assignment = "(_m_owner3326 = (f_m_cheap_hash(" + argument + ") + 0.0));"
        saved, found = "_c006a_owner_input", "_c006a_owner_found"
        additions = "float2 " + saved + " = float2(0.0, 0.0);\nbool " + found + " = false;\n"
        replacement = "(" + saved + " = " + argument + "); (" + found + " = true);"
        final = "if (" + found + ") { (_m_owner3326 = (f_m_cheap_hash(" + saved + ") + 0.0)); }\n"
        tail = "return vec3_ctor(_m_nearest3324, (_m_second3325 - _m_nearest3324), _m_owner3326);\n"
    else:
        declaration = "\tfloat owner = 0.0;\n"
        argument = "candidate + vec2(seed + 3.0)"
        assignment = "owner = cheap_hash(" + argument + ");"
        saved, found = "c006a_owner_input", "c006a_owner_found"
        additions = "\tvec2 " + saved + " = vec2(0.0);\n\tbool " + found + " = false;\n"
        replacement = saved + " = " + argument + "; " + found + " = true;"
        final = "\tif (" + found + ") { owner = cheap_hash(" + saved + "); }\n"
        tail = "\treturn vec3(nearest, second - nearest, owner);\n"
    if (saved in text or found in text or original.count(declaration) != 1
            or original.count(assignment) != 1 or not original.endswith(tail)):
        raise ValueError("Original cellular owner declarations or final return changed")
    region = original[:-len(tail)]
    changed = region.replace(declaration, declaration + additions, 1).replace(assignment, replacement, 1) + final
    restored = changed.removesuffix(final).replace(declaration + additions, declaration, 1).replace(replacement, assignment, 1)
    if restored != region:
        raise ValueError("Cell-owner inverse did not restore every search operation")
    # owner must remain unobserved until the original return. Only its initial
    # value and the single nearest-update assignment may occur in this region.
    without_owner = region.replace(declaration, "", 1).replace(assignment, "", 1)
    owner = "_m_owner3326" if hlsl else "owner"
    if re.search(r"\b" + owner + r"\b", common.masked(without_owner)):
        raise ValueError("An intermediate owner value is consumed by the original search")
    if hlsl:
        replacement_region = changed
    else:
        replacement_region = ("\n#if defined(CYBER_BOUNDED_CROSSFADE)\n" + changed.lstrip("\n")
                              + "#else\n" + region.lstrip("\n") + "#endif\n")
    result = text[:brace + 1] + replacement_region + tail + text[end - 1:]
    if result[:brace + 1] != text[:brace + 1] or not result.endswith(text[end - 1:]):
        raise ValueError("Source outside cellular helper changed")
    return result, {
        "arm": ARM, "function": name, "original_search_inverse_exact": True,
        "original_distances_and_order_literal": True, "original_strict_less_ties_literal": True,
        "original_nearest_and_second_operations_literal": True,
        "original_owner_hash_argument_literal": argument,
        "hash_evaluations": "Exactly one if any nearest update occurred, otherwise original owner zero",
        "proof": "Initially both results use owner zero. Each closer-site update captures the original hash argument. No search decision reads owner. The final captured argument is exactly the last original owner's argument; hashing that pure value once returns the same owner.",
        "new_floating_arithmetic": 0, "new_samples": 0, "new_uniforms": 0,
        "scope": "Pure-hash dead-store elimination, not noise argument or distance reassociation",
        "compiler_register_tradeoff": "Two coordinates and a found bit replace the loop-carried hash value; actual cost unmeasured",
        "rendering_qualification": False, "execution_performance_qualification": False,
    }


def generate_shader(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode()) != common.SHADER_SHA256:
        raise ValueError("Only exact B shader admitted")
    output, proof = transform(raw.decode(), False)
    return output.encode(), proof


def generate_hlsl(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode()) != common.HLSL_SHA256:
        raise ValueError("Only exact complete Q/B input admitted")
    output, proof = transform(raw.decode(), True)
    return output.encode(), proof


def generate_runtime_shader(raw: bytes, arm: str = ARM) -> tuple[bytes, dict]:
    if arm != ARM:
        raise ValueError("Unregistered cellular execution arm")
    output, proof = generate_shader(raw)
    if common.digest(output.decode()) != PROVEN_SHADER_SHA256:
        raise ValueError("Runtime cellular source differs from native-token-proven bytes")
    return output, proof | {"canonical_output_sha256": PROVEN_SHADER_SHA256,
                            "native_projection_checked_this_execution": False}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source = args.shader.read_bytes()
    shader, sp = generate_shader(source)
    hlsl, hp = generate_hlsl(args.hlsl.read_bytes())
    projections = []
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        a = common.tokens(common.preprocess(prefix + source.decode(), False))
        b = common.tokens(common.preprocess(prefix + shader.decode(), False))
        if a != b:
            raise ValueError("Native ordinary/full-history tokens changed")
        projections.append({"full_history": bool(prefix), "tokens": len(a), "exact": True})
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "cell-owner.gdshader").write_bytes(shader)
    (args.output / "cell-owner.hlsl").write_bytes(hlsl)
    report = {"schema": "cybersand.006a.cell-owner-execution.v1", "arm": ARM,
              "shader_sha256": common.digest(shader.decode()), "hlsl_sha256": common.digest(hlsl.decode()),
              "native_projections": projections, "shader_proof": sp, "hlsl_proof": hp,
              "application_admission": False}
    (args.output / "constructor.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({key: report[key] for key in ("arm", "shader_sha256", "hlsl_sha256")}))


if __name__ == "__main__":
    main()
