#!/usr/bin/env python3
"""Exact byte-domain Water coverage count without a hot-path integer divide.

The original actual DXBC uses unsigned divide-by-255 in both history paths.
Only positive normalized-byte inputs receive an exact integer-threshold result.
The original nonpositive return and every out-of-byte-range operation remain
literal. No texture read, coverage orientation, solver, Water parameter, float
operation, history predicate or rendering host is changed.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import build_bucket_specimens as common

ARM = "water_byte_count"
CANONICAL_SHA256 = "3f076356a34c4afdf76adc5d2e92383314092f5c60c444d97d80f31d42790178"
ORIGINAL = """int water_coverage_samples(int condition_byte) {
\tif (condition_byte <= 0) return 0;
\treturn min(4, (condition_byte * 4 + 254) / 255);
}"""
ADDITION = """#if defined(CYBER_BOUNDED_CROSSFADE)
\t// Exact normalized-byte intervals. Keep the original arithmetic for every
\t// other signed input; no assumption about overflow or future sources.
\tif (condition_byte <= 255) {
\t\treturn condition_byte <= 63 ? 1
\t\t\t: condition_byte <= 127 ? 2 : condition_byte <= 191 ? 3 : 4;
\t}
#endif
"""


def require(value, message):
    if not value:
        raise ValueError(message)


def construct(raw):
    require(common.digest(raw.decode()) == common.SHADER_SHA256, "Exact published B source required")
    original = raw.decode()
    require(original.count(ORIGINAL) == 1 and ADDITION not in original,
            "Original Water count helper missing, changed, duplicated or already transformed")
    anchor = "\treturn min(4, (condition_byte * 4 + 254) / 255);"
    changed_function = ORIGINAL.replace(anchor, ADDITION + anchor)
    changed = original.replace(ORIGINAL, changed_function, 1)
    require(changed.replace(ADDITION, "", 1) == original, "Entire original shader inverse differs")
    for value in range(1, 256):
        baseline = min(4, (value * 4 + 254) // 255)
        candidate = 1 if value <= 63 else 2 if value <= 127 else 3 if value <= 191 else 4
        require(baseline == candidate, "Normalized-byte coverage count changed")
    return changed.encode(), {
        "arm": ARM, "all_positive_byte_values_checked": 255,
        "signed_integer_partition": [
            {"low": -(2**31), "high": 0, "operation": "original literal early return0"},
            {"low": 1, "high": 63, "result": 1},
            {"low": 64, "high": 127, "result": 2},
            {"low": 128, "high": 191, "result": 3},
            {"low": 192, "high": 255, "result": 4},
            {"low": 256, "high": 2**31-1, "operation": "original literal expression, including original overflow behaviour"},
        ],
        "entire_shader_inverse_exact": True,
        "current_and_previous_calls_unchanged": True,
        "floating_point_operations_changed": 0,
        "all_samples_orientation_and_membership_unchanged": True,
        "application_admission": False, "numerical_acceptance": False, "performance_credit": False,
        "required_actual_evidence": "Original engine raw pixels and sustained frames; actual DXBC must avoid executing divide-by255 in positive byte domain. Flattening rejects the intended execution mechanism.",
    }


def generate_shader(raw, arm=ARM):
    require(arm == ARM, "Registered Water byte-count arm required")
    changed, proof = construct(raw)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        require(common.tokens(common.preprocess(prefix + changed.decode(), False))
                == common.tokens(common.preprocess(prefix + raw.decode(), False)),
                "Protected original native token stream changed")
    proof["native_ordinary_and_full_history_tokens_equal_B"] = True
    return changed, proof


def generate_runtime_shader(raw, arm):
    require(arm == ARM, "Registered Water byte-count arm required")
    changed, proof = construct(raw)
    require(common.digest(changed.decode()) == CANONICAL_SHA256, "Reviewed exact complete shader differs")
    proof.update(exact_reviewed_shader_sha256=CANONICAL_SHA256, native_source_projection_recomputed_here=False)
    return changed, proof


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    shader, proof = generate_shader(args.baseline.read_bytes())
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "water-byte-count.gdshader").write_bytes(shader)
    (args.output / "constructor.json").write_text(json.dumps(proof, indent=2, sort_keys=True) + "\n")
    print(common.digest(shader.decode()))
