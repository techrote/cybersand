#!/usr/bin/env python3
"""Exact positive-byte Water quotient as one shift and one integer addition.

This is separate from the threshold and oriented-rank specimens. It retains
B's nonpositive early return and literal arithmetic for every input above255.
Only the proven positive normalized-byte domain takes the integer fast path.
Native GL's original helper is unchanged by preprocessing. Actual FXC liveness,
raw pixels and sustained frames remain required; source proofs grant no speed.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import build_bucket_specimens as common

ARM = "water_byte_shift"
CANONICAL_SHA256 = "ebaae2068a80a640700ed70c54c4b3a3bc8efade7d16ac61ae7f554b241cce91"
ORIGINAL = """int water_coverage_samples(int condition_byte) {
\tif (condition_byte <= 0) return 0;
\treturn min(4, (condition_byte * 4 + 254) / 255);
}"""
ADDITION = """#if defined(CYBER_BOUNDED_CROSSFADE)
	// The unchanged early return proves this byte-domain argument is positive.
	// Its exact quotient intervals are 1..63, 64..127, 128..191 and 192..255.
	if (condition_byte <= 255) return 1 + (condition_byte >> 6);
#endif
"""


def construct(raw: bytes) -> tuple[bytes, dict]:
    if common.digest(raw.decode()) != common.SHADER_SHA256:
        raise ValueError("Exact published B shader required")
    original = raw.decode()
    if original.count(ORIGINAL) != 1 or ADDITION in original:
        raise ValueError("Original integer count helper changed or duplicated")
    anchor = "\treturn min(4, (condition_byte * 4 + 254) / 255);"
    output = original.replace(anchor, ADDITION + anchor, 1)
    if output.replace(ADDITION, "", 1) != original:
        raise ValueError("Entire source inverse differs")
    partitions = []
    for low, high, value in ((1,63,1),(64,127,2),(128,191,3),(192,255,4)):
        observed = {min(4, (c * 4 + 254) // 255) for c in range(low, high + 1)}
        shifted = {1 + (c >> 6) for c in range(low, high + 1)}
        if observed != shifted or observed != {value}:
            raise ValueError("Exact positive byte quotient proof failed")
        partitions.append({"low":low,"high":high,"result":value})
    result = output.encode()
    if common.digest(result.decode()) != CANONICAL_SHA256:
        raise ValueError("Reviewed exact candidate source differs")
    return result, {"arm":ARM,"exact_positive_byte_values":255,
        "positive_byte_partition":partitions,
        "nonpositive_ints":"Original literal early return0",
        "positive_ints_above255":"Original literal multiply/add/divide/min, including original overflow behavior",
        "right_shift_domain":"Only strictly positive signed integers1..255; arithmetic/logical shift coincide",
        "entire_shader_inverse_exact":True,"changed_float_operations":0,
        "new_samples":0,"new_uniforms":0,"both_history_calls_unchanged":True,
        "numerical_acceptance":False,"performance_credit":False,
        "required_actual_evidence":"Original engine pixels; prove udiv255 not executed in valid-byte branch; natural same-host frames"}


def generate_runtime_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    if arm != ARM: raise ValueError("Unregistered Water shift arm")
    return construct(raw)


def generate_shader(raw: bytes) -> tuple[bytes, dict]:
    output, proof = construct(raw)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        if common.tokens(common.preprocess(prefix + output.decode(), False)) != common.tokens(common.preprocess(prefix + raw.decode(), False)):
            raise ValueError("Protected native source projection differs")
    proof["native_ordinary_and_full_tokens_exact_B"] = True
    return output, proof


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    shader,proof=generate_shader(args.baseline.read_bytes())
    args.output.mkdir(parents=True,exist_ok=False)
    (args.output/"water-byte-shift.gdshader").write_bytes(shader)
    (args.output/"proof.json").write_text(json.dumps(proof,indent=2)+"\n")
    print(CANONICAL_SHA256)
