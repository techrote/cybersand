#!/usr/bin/env python3
"""Avoid unconsumed particle-position work after the exact density test rejects.

This is a shader-execution experiment, not a compiler-time correction. The
original lattice hash h and returned h are always evaluated. The two position
hashes, floor/local calculations and original hit expression execute only when
the original first step factor is nonzero. Both factors of the original hit
product are step results (0 or 1), so a zero first factor yields exactly +0.
Accepted particles retain the literal original arithmetic and one public return.

Native GL retains the complete original helper. No material callsite, sampler,
history predicate, resource, uniform, noise arithmetic or presentation effect is
changed. Actual ANGLE emission, strict pixels and sustained workload timings are
required: FXC can flatten the guard or change arithmetic lowering.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import subprocess

from compare_emission import tokens
from once_specimens import SHADER_SHA256, closing_brace
from specimens import INPUT_SHA256, require, sha

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
RUNTIME_ARM = "particle_density_guard"
RUNTIME_SHADER_SHA256 = "bf83aa4d03246ac22bfefeb08b3c0910a700ba1380925c4e0fa09d332a339970"


def transform(text: str, hlsl: bool) -> tuple[str, dict]:
    name = "f_m_lattice_particle" if hlsl else "lattice_particle"
    vector = "float2" if hlsl else "vec2"
    matches = list(re.finditer(r"\b" + vector + r"\s+" + name + r"\s*\(", text))
    require(len(matches) == 1, "Original particle helper missing or duplicated")
    start = matches[0].start()
    brace = text.index("{", matches[0].end())
    end = closing_brace(text, brace) + 1
    original = text[start:end]
    if hlsl:
        begin = "float2 _m_position3173 = "
        hit = "float _m_hit3175 = "
        returned = "return vec2_ctor(_m_hit3175, _m_h3172);"
        hit_name = "_m_hit3175"
        factor = "step((1.0 - _m_density), _m_h3172)"
        local_guard = "_c006a_particle_density"
        indent = ""
    else:
        begin = "\tvec2 position = "
        hit = "\tfloat hit = "
        returned = "\treturn vec2(hit, h);"
        hit_name = "hit"
        factor = "step(1.0 - density, h)"
        local_guard = "c006a_particle_density"
        indent = "\t"
    require(local_guard not in text and original.count(begin) == 1
            and original.count(hit) == 1 and original.count(returned) == 1,
            "Particle helper statements changed or transform repeated")
    region_start = original.index(begin)
    region_end = original.index(returned)
    region = original[region_start:region_end]
    require(region.count(factor) == 1, "Original particle density factor differs")
    require(not re.search(r"\b(?:return|break|continue|discard|texture|textureLod|texelFetch|dFdx|dFdy|fwidth)\b", region),
            "Particle-position region has effects or control discontinuity")
    require(region.count("f_m_cheap_hash" if hlsl else "cheap_hash") == 2,
            "Original two position hashes changed")
    conditional_body = region.replace(hit, indent + hit_name + " = ", 1)
    guarded = (
        indent + "float " + local_guard + " = " + factor + ";\n" +
        indent + "float " + hit_name + " = 0.0;\n" +
        indent + "if (" + local_guard + " != 0.0) {\n" +
        conditional_body + indent + "}\n"
    )
    # Inverting only the copied declaration change restores every original
    # operation token and literal in the conditionally evaluated region.
    require(conditional_body.replace(indent + hit_name + " = ", hit, 1) == region,
            "Original position/local/hit arithmetic was not retained literally")
    replacement = guarded if hlsl else (
        "#if defined(CYBER_BOUNDED_CROSSFADE)\n" +
        "\t// Density rejects cannot consume either position hash; retain h exactly.\n" +
        guarded + "#else\n" + region + "#endif\n"
    )
    changed_function = original[:region_start] + replacement + original[region_end:]
    changed = text[:start] + changed_function + text[end:]
    require(changed[:start] == text[:start]
            and changed[start + len(changed_function):] == text[end:],
            "Source outside lattice_particle changed")
    require(changed_function.count(returned) == 1,
            "Original particle single-return contract changed")
    restored = changed_function[:region_start] + region + changed_function[region_start + len(replacement):]
    require(restored == original, "Exact complete helper inverse failed")
    return changed, {
        "function": name,
        "outside_function_bytes_exact": True,
        "complete_inverse_bytes_exact": True,
        "original_initial_hash_and_return_bytes_exact": True,
        "accepted_position_and_hit_arithmetic_bytes_exact": True,
        "skipped_position_hash_calls_per_rejected_particle": 2,
        "density_factor": factor,
        "zero_proof": "Original hit is step(1-density,h)*step(distance,0.5); both factors are 0 or 1. First factor 0 gives +0 regardless of the second, and h is unchanged.",
        "float_arithmetic_change": "Repeat original density step only for guard; accepted original hit expression retained",
        "new_uniforms": False,
        "new_texture_operations": False,
        "original_callsites_and_history_bytes_exact": True,
        "native_original_preprocessor_branch_retained": not hlsl,
        "engine_emitted": False,
        "numerical_qualification": False,
        "execution_performance_qualification": False,
    }


def generate_shader(raw: bytes) -> tuple[bytes, dict]:
    require(sha(raw) == SHADER_SHA256, "Only exact published B shader admitted")
    changed, proof = transform(raw.decode("utf-8"), False)
    return changed.encode("utf-8"), proof


def generate_hlsl(raw: bytes) -> tuple[bytes, dict]:
    require(sha(raw) == INPUT_SHA256, "Only exact complete Q/B emitted HLSL admitted")
    changed, proof = transform(raw.decode("utf-8"), True)
    return changed.encode("utf-8"), proof


def generate_runtime_shader(raw: bytes, arm: str = RUNTIME_ARM) -> tuple[bytes, dict]:
    """Portable exact-source constructor; cpp proof is retained separately."""
    require(arm == RUNTIME_ARM, "Unregistered particle execution arm")
    changed, proof = generate_shader(raw)
    require(sha(changed) == RUNTIME_SHADER_SHA256,
            "Runtime particle shader differs from reviewed canonical bytes")
    return changed, proof | {
        "arm": arm,
        "canonical_output_sha256": RUNTIME_SHADER_SHA256,
        "native_projection_check": "Not rerun at runtime; exact reviewed source and complete output bytes are pinned",
    }


def native_tokens(raw: bytes, full_history: bool) -> list[str]:
    command = ["cpp", "-P", "-undef", "-nostdinc"]
    if full_history:
        command.append("-DCYBER_FULL_HISTORY_TRANSPORT=1")
    data = subprocess.check_output(command, input=raw)
    return [value for _, value, _, _ in tokens(data.decode("utf-8"))]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    raw_shader, raw_hlsl = args.shader.read_bytes(), args.hlsl.read_bytes()
    shader, sp = generate_shader(raw_shader)
    hlsl, hp = generate_hlsl(raw_hlsl)
    projections = {}
    for full in (False, True):
        before, after = native_tokens(raw_shader, full), native_tokens(shader, full)
        require(before == after, "Original native GL token projection changed")
        projections["full_history" if full else "ordinary"] = len(before)
    refused = []
    for label, operation in (("altered baseline shader", lambda: generate_shader(raw_shader+b"\n")),
                             ("altered baseline HLSL", lambda: generate_hlsl(raw_hlsl+b"\n")),
                             ("repeated shader transformation", lambda: transform(shader.decode(), False)),
                             ("repeated HLSL transformation", lambda: transform(hlsl.decode(), True))):
        try:
            operation()
        except ValueError:
            refused.append(label)
        else:
            raise ValueError("Invalid source control accepted: " + label)
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "particle-density-guard.gdshader").write_bytes(shader)
    (args.output / "particle-density-guard.hlsl").write_bytes(hlsl)
    report = {"schema": "cybersand.006a.particle-density-execution-specimen.v1", "base": BASE,
              "source_shader_sha256": sha(raw_shader), "source_hlsl_sha256": sha(raw_hlsl),
              "shader_sha256": sha(shader), "hlsl_sha256": sha(hlsl),
              "shader_proof": sp, "hlsl_proof": hp, "native_projection_tokens": projections,
              "source_refusals": refused, "performance_objective": "sustained shader execution",
              "qualified": False}
    (args.output / "constructor.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
