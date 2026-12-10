#!/usr/bin/env python3
"""Remove incoming CanvasItem colour liveness on guaranteed-discard exits.

Actual guarded pair bytecode retained Godot's incoming COLOR texture paths:
only owned paths assigned COLOR, while discarded exits still carried its entry
value to the final output statement. A constant assignment immediately before
each unconditional discard makes that value dead without changing any visible
output or replacing discard with transparent blending. All owned arithmetic and
ownership branches remain literal. This is a separate execution experiment;
actual emitted dead-code elimination and sustained rendering gain are required.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import build_bucket_specimens as common
import build_guarded_draw_partition_specimens as guarded

ARMS = guarded.ARMS
PROVEN_SHADER_SHA256 = {
    "draw_building": "33dbcbf7d8b54510c5b0abb9ca09d9d9985a854515e745a97c547e533bdd0777",
    "draw_complement": "85dfd91f810c760fd3bd99a3e45c1209a7cabed6576df2115b6fca4afc67b26c",
}


def transform(text: str, arm: str, hlsl: bool) -> tuple[str, dict]:
    if arm not in ARMS:
        raise ValueError("Unregistered discarded-value component")
    old = "} else { discard; } // C006A guarded "
    write = "_color4153 = float4(0.0, 0.0, 0.0, 0.0);" if hlsl else "COLOR = vec4(0.0);"
    new = "} else { " + write + " discard; } // C006A guarded "
    count = 2 if arm == "draw_building" else 1
    if text.count(old) != count or new in text:
        raise ValueError("Guaranteed-discard ownership exit population changed")
    result = text.replace(old, new)
    if result.replace(new, old) != text:
        raise ValueError("Suppressed-write inverse changed owned expressions")
    return result, {
        "arm": arm, "representation": "guarded_zero", "discard_exit_count": count,
        "suppressed_output_write": write, "discard_still_unconditional_after_write": True,
        "inverse_guarded_component_exact": True, "owned_pixel_arithmetic_literal": True,
        "new_visible_float_arithmetic": 0, "new_uniforms": 0, "new_samples": 0,
        "rendering_qualification": False, "application_admission": False,
        "sustained_cost_gain": "Unmeasured; eliminating earlier pair overhead alone is not acceptance",
    }


def generate_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    first, old_proof = guarded.generate_shader(raw, arm)
    output, proof = transform(first.decode(), arm, False)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        if common.tokens(common.preprocess(prefix + raw.decode(), False)) != common.tokens(common.preprocess(prefix + output, False)):
            raise ValueError("Native ordinary/full-history projection changed")
    return output.encode(), {"guarded_source": old_proof, "discarded_value": proof,
                             "native_and_native_full_history_exact": True}


def generate_hlsl(raw: bytes, arm: str) -> tuple[bytes, dict]:
    first, old_proof = guarded.generate_hlsl(raw, arm)
    output, proof = transform(first.decode(), arm, True)
    return output.encode(), {"guarded_input": old_proof, "discarded_value": proof, "engine_emitted": False}


def generate_runtime_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    first, old_proof = guarded.generate_runtime_shader(raw, arm)
    output, proof = transform(first.decode(), arm, False)
    if common.digest(output) != PROVEN_SHADER_SHA256.get(arm):
        raise ValueError("Discarded-value component differs from native-token-proven source")
    proof.update(native_projection_checked_this_execution=False,
                 known_native_token_proven_source_sha256=PROVEN_SHADER_SHA256[arm],
                 portable_source_identity_exact=True)
    return output.encode(), {"guarded_source": old_proof, "discarded_value": proof}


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
                     "hlsl_sha256": common.digest(hlsl.decode()), "source_proof": sp, "input_proof": hp})
    report = {"schema": "cybersand.006a.discarded-value-specimens.v1", "variants": rows,
              "application_admission": False, "rendering_qualification": False}
    (args.output / "discarded-value-specimens.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"variants": [{key: row[key] for key in ("arm", "shader_sha256", "hlsl_sha256")} for row in rows]}))


if __name__ == "__main__":
    main()
