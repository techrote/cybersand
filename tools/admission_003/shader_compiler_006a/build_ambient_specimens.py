#!/usr/bin/env python3
"""Remove ambient early returns without changing the evaluated effect sequence.

One return leaves the spark search loop; two later returns suppress remaining
effects. A private completed flag plus loop break and guarded subsequent regions
express that same finite execution path with one final return. Native GL keeps
its original source. Explicit HLSL-only ablations separately probe ambient and
growth compiler costs; nonlinear optimizer effects prevent treating them as
strict additive cost bounds. They omit effects and cannot be application candidates.
"""
from __future__ import annotations

import argparse
import itertools
import json
from pathlib import Path

import build_bucket_specimens as common


def transform(text: str, hlsl: bool) -> tuple[str, dict]:
    name = "f_m_apply_ambient_particles_float4" if hlsl else "apply_ambient_particles"
    _, brace, stop = common.function(text, name)
    body = text[brace + 1:stop - 1]
    colour = "_m_colour" if hlsl else "colour"
    flag = "_c006a_ambient_complete" if hlsl else "c006a_ambient_complete"
    anchors = (["float2 _m_ember_p3189 =", "float2 _m_leak3194 =", "float2 _m_fume3197 ="] if hlsl
               else ["vec2 ember_p =", "vec2 leak =", "vec2 fume ="])
    offsets = [body.index(anchor) for anchor in anchors]
    final = body.rindex("return " + colour + ";")
    sections = [body[a:b] for a, b in zip([0] + offsets, offsets + [final])]
    statement = "return " + colour + ";"
    if [section.count(statement) for section in sections] != [1, 1, 1, 0]:
        raise ValueError("Original ambient return/control population changed")
    if body[final:].strip() != statement:
        raise ValueError("Original final ambient return changed")
    if flag in text:
        raise ValueError("Repeated ambient transform")
    rewritten = []
    for index, section in enumerate(sections):
        replacement = flag + " = true;" + ("\nbreak;" if index == 0 else "")
        rewritten.append(section.replace(statement, replacement))
    new_body = "\nbool " + flag + " = false;\n" + rewritten[0]
    for section in rewritten[1:]:
        new_body += "\nif (!" + flag + ") {\n" + section + "\n}\n"
    new_body += "return " + colour + ";\n"
    # All original floating expressions, samples, helper calls, per-region
    # ordering and spark-loop bounds remain literal sections. Only return
    # statements and the equivalent surrounding integer/boolean control differ.
    for index, (original, changed) in enumerate(zip(sections, rewritten)):
        replacement = flag + " = true;" + ("\nbreak;" if index == 0 else "")
        restored = changed.replace(replacement, statement) if index < 3 else changed
        if restored != original:
            raise AssertionError("Original effect section did not reconstruct")
    for spark_hit, ember, leak, fume in itertools.product(range(-1, 4), (False, True), (False, True), (False, True)):
        old = ["growth", "vapour", "spark-search-" + str(spark_hit)]
        if spark_hit < 0:
            old += ["ember-evaluation"]
            if not ember:
                old += ["leak-evaluation"]
                if not leak:
                    old += ["fume-evaluation-" + str(fume)]
        new = ["growth", "vapour", "spark-search-" + str(spark_hit)]
        complete = spark_hit >= 0
        if not complete:
            new += ["ember-evaluation"]
            complete = ember
        if not complete:
            new += ["leak-evaluation"]
            complete = leak
        if not complete:
            new += ["fume-evaluation-" + str(fume)]
        if old != new:
            raise AssertionError("Original ambient execution sequence changed")
    candidate = text[:brace + 1] + new_body + text[stop - 1:]
    return candidate, {"function": name, "original_return_count": 4, "selected_return_count": 1,
                       "original_spark_loop_bound_unchanged": True, "new_spark_loop_exit": "break after exact original colour assignment",
                       "effect_regions_preserved_except_return_control": True,
                       "original_region_sha256": [common.digest(section) for section in sections],
                       "finite_execution_paths": 40, "new_float_arithmetic_or_texture_operations": False}


def ablate(text: str, arm: str) -> tuple[str, dict]:
    names = {"ablate_ambient": "f_m_apply_ambient_particles_float4",
             "ablate_growth": "f_m_apply_growth_decor_float4"}
    if arm not in names:
        raise ValueError("Unknown compiler-only ablation")
    _, brace, stop = common.function(text, names[arm])
    body = text[brace:stop]
    return text[:brace] + "{\nreturn _m_colour;\n}" + text[stop:], {
        "function": names[arm], "omitted_body_sha256": common.digest(body),
        "application_candidate": False, "preserves_rendering": False,
        "scope": "Compiler-cost attribution only; original authored effects deliberately omitted"}


def shader_variant(original: str) -> tuple[str, dict]:
    angle = common.preprocess(original, True)
    changed, proof = transform(angle, False)
    _, brace, stop = common.function(original, "apply_ambient_particles")
    _, new_brace, new_stop = common.function(changed, "apply_ambient_particles")
    native_body = original[brace + 1:stop - 1]
    angle_body = changed[new_brace + 1:new_stop - 1]
    tail = "\n\treturn colour;\n"
    if not native_body.endswith(tail) or not angle_body.rstrip().endswith("return colour;"):
        raise ValueError("Original ambient final return changed")
    candidate = (original[:brace] + "{\n#if defined(CYBER_BOUNDED_CROSSFADE)\n"
                 "// Preserve first-hit effects with one exit; each later region keeps its original predicate.\n"
                 + angle_body[:angle_body.rindex("return colour;")].lstrip() + "\n#else"
                 + native_body[:-len(tail)] + "\n#endif\n\treturn colour;\n}" + original[stop:])
    if common.tokens(common.preprocess(candidate, False)) != common.tokens(common.preprocess(original, False)):
        raise ValueError("Native GL effective tokens changed")
    if common.tokens(common.preprocess(candidate, True)) != common.tokens(changed):
        raise ValueError("ANGLE output differs from reviewed ambient rewrite")
    return candidate, proof


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    shader, emitted = args.shader.read_bytes().decode("utf-8"), args.hlsl.read_bytes().decode("utf-8")
    if common.digest(shader) != common.SHADER_SHA256 or common.digest(emitted) != common.HLSL_SHA256:
        raise ValueError("Requires exact B shader and authenticated emitted complete Q/B input")
    candidate, source_proof = shader_variant(shader)
    hlsl, hlsl_proof = transform(emitted, True)
    args.output.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.006a.ambient-single-exit-specimens.v1", "base": common.BASE,
              "source": {"sha256": common.digest(candidate), "proof": source_proof},
              "direct_specimens": {"ambient_single_exit": {"sha256": common.digest(hlsl), "proof": hlsl_proof}},
              "scope": "Compiler hypotheses and source controls only; actual emission and numerical/application qualification required"}
    (args.output / "ambient-single-exit.gdshader").write_bytes(candidate.encode("utf-8"))
    (args.output / "ambient-single-exit.hlsl").write_bytes(hlsl.encode("utf-8"))
    for arm in ("ablate_ambient", "ablate_growth"):
        source, proof = ablate(emitted, arm)
        (args.output / (arm + ".hlsl")).write_bytes(source.encode("utf-8"))
        report["direct_specimens"][arm] = {"sha256": common.digest(source), "proof": proof}
    (args.output / "ambient-single-exit.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps({"source_sha256": common.digest(candidate), "hlsl_sha256": common.digest(hlsl)}))


if __name__ == "__main__":
    main()
