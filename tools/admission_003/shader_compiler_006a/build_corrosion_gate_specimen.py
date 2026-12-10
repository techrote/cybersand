#!/usr/bin/env python3
"""Skip corrosion noise whose original finite contribution is zero or saturated.

Keep the original blotch, accepted run/deep expressions, coverage expression and
return literal. Only exact-zero smoothstep multipliers or already-one coverage
permit dropping their unobservable noise. A conservative finite argument guard
falls back to all original work for large/nonfinite inputs, so this does not
replace a possible NaN contribution with zero. Native GL retains the original
helper. This execution candidate still requires independent actual measurements;
it does not bank noise or change authored fields, thresholds, octave sums or precision.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import build_bucket_specimens as common
from build_cell_owner_specimen import span

ARM = "corrosion_contribution_guard"
PROVEN_SHADER_SHA256 = "3d38e55cc058bc35d17cd78a62bbdbc323a2a568f9b861b4e8f3c87e526a084e"


def transform(text: str, hlsl: bool) -> tuple[str, dict]:
    name = "f_m_corrosion_field" if hlsl else "corrosion_field"
    start, brace, end = span(text, name, "float2" if hlsl else "vec2")
    original = text[brace + 1:end - 1]
    if hlsl:
        run_start = "float _m_run_warp3336 = "
        spill_decl, spill = "float _m_spill3338 = ", "_m_spill3338"
        coverage_start = "float _m_coverage3339 = "
        deep_decl, deep = "float _m_deep3340 = ", "_m_deep3340"
        base = "smoothstep(0.419999987, 0.660000026, _m_blotch3335)"
        gate = "smoothstep(0.300000012, 0.550000012, (_m_blotch3335 + _m_up_bias))"
        deep_gate = "smoothstep(0.620000005, 0.819999993, _m_blotch3335)"
        safe = "all(abs(_m_pixel) <= float2(1.0e30, 1.0e30)) && (abs(_m_up_bias) <= 1.0e30)"
        safe_name, indent = "_c006a_corrosion_finite", ""
        tail = "return vec2_ctor(_m_coverage3339, _m_deep3340);\n"
    else:
        run_start = "\tfloat run_warp = "
        spill_decl, spill = "\tfloat spill = ", "spill"
        coverage_start = "\tfloat coverage = "
        deep_decl, deep = "\tfloat deep = ", "deep"
        base = "smoothstep(0.42, 0.66, blotch)"
        gate = "smoothstep(0.30, 0.55, blotch + up_bias)"
        deep_gate = "smoothstep(0.62, 0.82, blotch)"
        safe = "all(lessThanEqual(abs(pixel), vec2(1.0e30))) && abs(up_bias) <= 1.0e30"
        safe_name, indent = "c006a_corrosion_finite", "\t"
        tail = "\treturn vec2(coverage, deep);\n"
    if (safe_name in text or not original.endswith(tail)
            or any(original.count(value) != 1 for value in (run_start, spill_decl, coverage_start, deep_decl))):
        raise ValueError("Original corrosion declaration/control population changed")
    run_pos, coverage_pos, deep_pos = (original.index(value) for value in (run_start, coverage_start, deep_decl))
    prefix = original[:run_pos]
    run_region = original[run_pos:coverage_pos]
    coverage = original[coverage_pos:deep_pos]
    deep_region = original[deep_pos:-len(tail)]
    if run_region.count(gate) != 1 or coverage.count(base) != 1 or deep_region.count(deep_gate) != 1:
        raise ValueError("Original exact contribution predicates changed")
    live_run = run_region.replace(spill_decl, indent + spill + " = ", 1)
    live_deep = deep_region.replace(deep_decl, indent + deep + " = ", 1)
    run_guard = (indent + "float " + spill + " = 0.0;\n"
                 + indent + "if (!" + safe_name + " || (" + base + " != 1.0 && " + gate + " != 0.0)) {\n"
                 + live_run + indent + "}\n")
    deep_guard = (indent + "float " + deep + " = 0.0;\n"
                  + indent + "if (!" + safe_name + " || " + deep_gate + " != 0.0) {\n"
                  + live_deep + indent + "}\n")
    added = indent + "bool " + safe_name + " = " + safe + ";\n"
    changed = prefix + added + run_guard + coverage + deep_guard
    if (live_run.replace(indent + spill + " = ", spill_decl, 1) != run_region
            or live_deep.replace(indent + deep + " = ", deep_decl, 1) != deep_region):
        raise ValueError("Live corrosion arithmetic changed")
    restored = changed.replace(added, "", 1).replace(run_guard, run_region, 1).replace(deep_guard, deep_region, 1) + tail
    if restored != original:
        raise ValueError("Complete corrosion inverse did not restore original bytes")
    replacement = changed if hlsl else ("\n#if defined(CYBER_BOUNDED_CROSSFADE)\n" + changed.lstrip("\n")
                                        + "#else\n" + original[:-len(tail)].lstrip("\n") + "#endif\n")
    output = text[:brace + 1] + replacement + tail + text[end - 1:]
    return output, {
        "arm": ARM, "function": name, "complete_inverse_bytes_exact": True,
        "original_blotch_and_coverage_and_return_literal": True,
        "accepted_run_and_deep_arithmetic_literal": True,
        "finite_argument_guard": "abs(pixel.x/y) <= 1e30 and abs(up_bias) <= 1e30; other inputs evaluate all original work",
        "finite_bound_proof": "Within the guard the largest original coordinate expansion is below1.7e30, far below float32 overflow. Hash fract terms are bounded, their dot/product stays finite, and noise/octave/smoothstep outputs stay finite. Outside the guard no contribution is skipped.",
        "zero_proof": "Each smoothstep multiplier is nonnegative and finite. Multiplication by its exact+0 gives+0, matching the initialized result.",
        "saturation_proof": "When original coverage smoothstep is exactly1, original nonnegative spill adds at most0.8 before clamp(0,1); both original and skipped-run coverage are exactly1.",
        "skipped_noise_calls": {"run_when_zero_or_saturated": 4, "deep_when_zero": 1},
        "new_uniforms": 0, "new_samples": 0,
        "float_arithmetic_change": "Repeat the original smoothstep expressions only as liveness predicates; preserve all accepted expressions and original final coverage computation",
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
        raise ValueError("Unregistered corrosion execution arm")
    output, proof = generate_shader(raw)
    if common.digest(output.decode()) != PROVEN_SHADER_SHA256:
        raise ValueError("Runtime corrosion source differs from native-token-proven bytes")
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
    (args.output / "corrosion-gate.gdshader").write_bytes(shader)
    (args.output / "corrosion-gate.hlsl").write_bytes(hlsl)
    report = {"schema": "cybersand.006a.corrosion-execution.v1", "arm": ARM,
              "shader_sha256": common.digest(shader.decode()), "hlsl_sha256": common.digest(hlsl.decode()),
              "native_projections": projections, "shader_proof": sp, "hlsl_proof": hp,
              "application_admission": False}
    (args.output / "constructor.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({key: report[key] for key in ("arm", "shader_sha256", "hlsl_sha256")}))


if __name__ == "__main__":
    main()
