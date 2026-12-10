#!/usr/bin/env python3
"""Exact nonnegative Water subcell membership using one selected bit test.

For a nonnegative mask, truncating division by2^k followed by remainder2
equals testing bit k. Original negative-mask operations are retained literally:
the primary HLSL operators documentation does not promise opposite-sign modulo
semantics. Original subcell0/1/2/else selection is retained for every signed
input. No coverage, gradient, texture, float or history computation is changed.
Native GL retains the original literal helper.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import build_bucket_specimens as common

ARM = "water_mask_bits"
CANONICAL_SHA256 = "8cd9291339bf036af8fdc6cd0850962606ce36fb03d7ba95982cb787a2d012d3"
ORIGINAL = """bool water_mask_contains(int mask, int subcell) {
\tif (subcell == 0) return mask % 2 == 1;
\tif (subcell == 1) return (mask / 2) % 2 == 1;
\tif (subcell == 2) return (mask / 4) % 2 == 1;
\treturn (mask / 8) % 2 == 1;
}"""
ADDITION = """#if defined(CYBER_BOUNDED_CROSSFADE)
\t// Every nonnegative mask has the exact binary membership below. Retain
\t// the original expression for negative masks without assuming modulo rules.
\tif (mask >= 0) {
\t\tint c006a_water_selected_bit = subcell == 0 ? 1
\t\t\t: subcell == 1 ? 2 : subcell == 2 ? 4 : 8;
\t\treturn (mask & c006a_water_selected_bit) != 0;
\t}
#endif
"""
REPLACEMENT = ORIGINAL.replace("\tif (subcell == 0)", ADDITION + "\tif (subcell == 0)", 1)


def require(value, message):
    if not value:
        raise ValueError(message)


def trunc_div(value, denominator):
    return (1 if value >= 0 else -1) * (abs(value) // denominator)


def original_value(mask, subcell):
    denominator = 1 if subcell == 0 else 2 if subcell == 1 else 4 if subcell == 2 else 8
    quotient = trunc_div(mask, denominator)
    return quotient - trunc_div(quotient, 2) * 2 == 1


def candidate_value(mask, subcell):
    bit = 1 if subcell == 0 else 2 if subcell == 1 else 4 if subcell == 2 else 8
    require(mask >= 0, "Fast-path proof requires a nonnegative mask")
    return mask & bit != 0


def proof():
    # Every nonnegative int32 is16q+r. For denominator1/2/4/8,16q/d is
    # an even integer; the selected remainder therefore depends only on r.
    classes = [-(2**31), -1, 0, 1, 2, 3, 2**31-1]
    positive = 0
    for residue in range(16):
        for subcell in classes:
            require(original_value(residue, subcell) == candidate_value(residue, subcell),
                    "Nonnegative residue/subcell partition differs")
            positive += 1
    return {
        "mask_signed_int32_values": 2**32, "subcell_signed_int32_values": 2**32,
        "nonnegative_mask_values_proved": 2**31,
        "negative_mask_values_retaining_original_literal_path": 2**31,
        "nonnegative_proof": "For mask=16q+r and d in1/2/4/8, floor(mask/d)=even_integer+floor(r/d). All16 residues checked against the corresponding selected bit.",
        "negative_proof": "Negative masks execute the complete original literal helper body; no additional language or backend-specific remainder assumption is made.",
        "primary_operator_reference": "https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/dx-graphics-hlsl-operators",
        "subcell_partition": ["all values<0 use8", "0 uses1", "1 uses2", "2 uses4", "all values>=3 use8"],
        "nonnegative_residue_controls": positive,
        "no_signed_overflow_or_shift_added": True,
    }


def construct(raw):
    require(common.digest(raw.decode()) == common.SHADER_SHA256, "Exact published B shader required")
    original = raw.decode()
    require(original.count(ORIGINAL) == 1 and "c006a_water_selected_bit" not in original,
            "Original Water mask helper missing, changed, duplicated or already transformed")
    changed = original.replace(ORIGINAL, REPLACEMENT, 1)
    require(changed.replace(REPLACEMENT, ORIGINAL, 1) == original, "Complete original shader inverse differs")
    return changed.encode(), {"arm": ARM, "integer_proof": proof(),
                              "entire_shader_inverse_exact": True,
                              "all_sample_count_orientation_history_calls_unchanged": True,
                              "floating_point_operations_changed": 0,
                              "application_admission": False, "numerical_acceptance": False, "performance_credit": False}


def generate_shader(raw, arm=ARM):
    require(arm == ARM, "Registered Water bit-membership arm required")
    changed, document = construct(raw)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        require(common.tokens(common.preprocess(prefix + changed.decode(), False))
                == common.tokens(common.preprocess(prefix + raw.decode(), False)),
                "Protected original native token stream changed")
    document["native_ordinary_and_full_history_tokens_equal_B"] = True
    return changed, document


def generate_runtime_shader(raw, arm):
    require(arm == ARM, "Registered Water bit-membership arm required")
    changed, document = construct(raw)
    require(common.digest(changed.decode()) == CANONICAL_SHA256, "Reviewed complete shader bytes differ")
    document.update(exact_reviewed_shader_sha256=CANONICAL_SHA256, native_source_projection_recomputed_here=False)
    return changed, document


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    shader, document = generate_shader(args.baseline.read_bytes())
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "water-mask-bits.gdshader").write_bytes(shader)
    (args.output / "constructor.json").write_text(json.dumps(document, indent=2, sort_keys=True) + "\n")
    print(common.digest(shader.decode()))
