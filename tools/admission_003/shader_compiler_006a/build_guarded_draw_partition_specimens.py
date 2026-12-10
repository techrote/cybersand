#!/usr/bin/env python3
"""Explicit ownership control flow for the complementary draw-pair experiment.

The first actual pair emitted discard instructions followed by unconditional
material work. A discard suppresses output but does not itself terminate shader
execution. This separate representation encloses the original remaining body
inside ownership control flow. The original implicit TEXTURE sample stays before
every new varying branch. Every owned pixel executes the same literal arithmetic;
nonowners reach discard without entering that material region.

This preserves the earlier discard-only constructor and evidence. Actual ANGLE
emission, complete compiler cost and strict finite framebuffer/steady-state
measurements remain mandatory; an HLSL if need not become a GPU branch.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

import build_bucket_specimens as common
import build_draw_partition_specimens as original_pair

ARMS = original_pair.ARMS
PROVEN_SHADER_SHA256 = {
    "draw_building": "fa1e2c362e8594769c1976c54c93a94ac476edeaa2deef5d772fd4f7659b7b40",
    "draw_complement": "e7fbe83f14e95b5124277593a01caffa873c10b2dfc2c16dbed2d118471f7ebb",
}


def only(text: str, value: str, label: str) -> int:
    if text.count(value) != 1:
        raise ValueError("Missing or duplicated guarded-partition anchor: " + label)
    return text.index(value)


def enclosing_close(text: str, offset: int) -> int:
    """Closing brace of the lexical HLSL block containing the ownership test."""
    clean = common.masked(text)
    stack = []
    for index, char in enumerate(clean[:offset]):
        if char == "{": stack.append(index)
        elif char == "}":
            if not stack: raise ValueError("Unbalanced original HLSL")
            stack.pop()
    if not stack:
        raise ValueError("Ownership test has no enclosing HLSL block")
    return common.end_brace(text, stack[-1]) - 1


def transform(text: str, arm: str, hlsl: bool) -> tuple[str, dict]:
    if arm not in ARMS:
        raise ValueError("Unregistered guarded draw partition")
    building = arm == "draw_building"
    predicate = ("(_m_inside_view4180 && (_m_material_id4200 >= 81) && (_m_material_id4200 <= 131))"
                 if hlsl else "(inside_view && material_id >= 81 && material_id <= LAST_MATERIAL_ID)")
    negative = ("!" if building else "") + predicate
    positive = ("" if building else "!") + predicate
    if hlsl:
        old_owner = "if (" + negative + ") { discard; }\n"
        owner_open = "if (" + positive + ") { // C006A guarded material ownership\n"
        owner_close = "} else { discard; } // C006A guarded material ownership end\n"
    else:
        old_owner = ("#if defined(CYBER_BOUNDED_CROSSFADE)\n\tif (" + negative
                     + ") { discard; }\n#endif\n")
        owner_open = ("#if defined(CYBER_BOUNDED_CROSSFADE)\n\tif (" + positive
                      + ") { // C006A guarded material ownership\n#endif\n")
        owner_close = ("#if defined(CYBER_BOUNDED_CROSSFADE)\n\t} else { discard; } "
                       "// C006A guarded material ownership end\n#endif\n")
    begin = only(text, old_owner, "original material discard")
    if hlsl:
        close = enclosing_close(text, begin)
    else:
        # The canonical fragment is the final function. Its last inner closing
        # brace is the original uncached branch in both preprocessor domains.
        if not text.endswith("\n\t}\n}\n"):
            raise ValueError("Original uncached/fragment tail changed")
        close = len(text) - len("\t}\n}\n")
    remainder = text[begin + len(old_owner):close]
    result = text[:begin] + owner_open + remainder + owner_close + text[close:]
    changes = [(old_owner, owner_open, owner_close)]
    if building:
        if hlsl:
            old_cache = "if (_m_cached4194) { discard; }\n"
            cache_open = "if (!_m_cached4194) { // C006A guarded cache ownership\n"
            cache_close = "} else { discard; } // C006A guarded cache ownership end\n"
            begin = only(result, old_cache, "original cached discard")
            # The original if(cached)/else statement follows the discard. Its
            # entire body is guarded; its cached arm is unreachable here.
            actual_if = begin + len(old_cache)
            if not result[actual_if:].startswith("if (_m_cached4194)\n{"):
                raise ValueError("Original cached statement changed")
            first_brace = result.index("{", actual_if)
            first_end = common.end_brace(result, first_brace)
            match = re.match(r"\s*else\s*\{", result[first_end:])
            if match is None:
                raise ValueError("Original uncached branch missing")
            second_brace = first_end + match.end() - 1
            close = common.end_brace(result, second_brace)
        else:
            old_cache = "#if defined(CYBER_BOUNDED_CROSSFADE)\n\tif (cached) { discard; }\n#endif\n"
            cache_open = ("#if defined(CYBER_BOUNDED_CROSSFADE)\n\tif (!cached) { "
                          "// C006A guarded cache ownership\n#endif\n")
            cache_close = ("#if defined(CYBER_BOUNDED_CROSSFADE)\n\t} else { discard; } "
                           "// C006A guarded cache ownership end\n#endif\n")
            begin = only(result, old_cache, "original cached discard")
            if not result.endswith("\t}\n}\n"):
                raise ValueError("Original fragment final brace changed")
            close = len(result) - len("}\n")
        result = result[:begin] + cache_open + result[begin + len(old_cache):close] + cache_close + result[close:]
        changes.append((old_cache, cache_open, cache_close))
    restored = result
    for old, opening, closing in reversed(changes):
        only(restored, opening, "inverse opening")
        only(restored, closing, "inverse closing")
        restored = restored.replace(opening, old, 1).replace(closing, "", 1)
    if restored != text:
        raise ValueError("Guard inverse did not restore the complete discard-only component")
    # No implicit/derivative sample enters the varying material region. This is
    # checked against exact active projections separately in generate_shader.
    sample = "gl_texture2D(_color_texture, _m_world_uv4192)" if hlsl else "texture(TEXTURE, world_uv)"
    sample_offset = only(result, sample, "original implicit texture")
    if sample_offset >= result.index(owner_open):
        raise ValueError("Implicit texture moved into ownership branch")
    if building and sample_offset >= result.index(cache_open):
        raise ValueError("Implicit texture moved into cached ownership branch")
    if sample in remainder:
        raise ValueError("Implicit sample appears in guarded remainder")
    return result, {
        "arm": arm, "representation": "guarded", "inverse_discard_source_exact": True,
        "owned_material_remainder_sha256": common.digest(remainder),
        "owned_material_remainder_bytes": len(remainder.encode()),
        "original_implicit_texture_before_new_branches": True,
        "owned_arithmetic_literal": True, "new_floating_point_arithmetic": 0,
        "new_samples": 0, "new_uniforms": 0,
        "guard_regions": 2 if building else 1,
        "gpu_branch_preservation": "unverified until actual complete DXBC inspection",
        "application_admission": False, "rendering_qualification": False,
    }


def generate_hlsl(raw: bytes, arm: str) -> tuple[bytes, dict]:
    first, old_proof = original_pair.generate_hlsl(raw, arm)
    output, proof = transform(first.decode(), arm, True)
    return output.encode(), {"original_partition": old_proof, "ownership_control_flow": proof,
                             "engine_emitted": False}


def generate_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    first, old_proof = original_pair.generate_shader(raw, arm)
    output, proof = transform(first.decode(), arm, False)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        original = common.preprocess(prefix + raw.decode(), False)
        candidate = common.preprocess(prefix + output, False)
        if common.tokens(original) != common.tokens(candidate):
            raise ValueError("Native ordinary/full-history token stream changed")
        active = common.preprocess(prefix + output, True)
        if len(re.findall(r"\btexture\s*\(", common.masked(active))) != 1:
            raise ValueError("Unexpected implicit sampling population")
    proof["native_and_native_full_history_exact"] = True
    return output.encode(), {"original_partition": old_proof, "ownership_control_flow": proof}


def generate_runtime_shader(raw: bytes, arm: str) -> tuple[bytes, dict]:
    first, old_proof = original_pair.generate_runtime_shader(raw, arm)
    output, proof = transform(first.decode(), arm, False)
    if common.digest(output) != PROVEN_SHADER_SHA256.get(arm):
        raise ValueError("Guarded component differs from native-token-proven source")
    proof.update(native_projection_checked_this_execution=False,
                 known_native_token_proven_source_sha256=PROVEN_SHADER_SHA256[arm],
                 portable_source_identity_exact=True)
    return output.encode(), {"original_partition": old_proof, "ownership_control_flow": proof}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    rows = []
    for arm in ARMS:
        shader, source_proof = generate_shader(args.shader.read_bytes(), arm)
        hlsl, input_proof = generate_hlsl(args.hlsl.read_bytes(), arm)
        (args.output / (arm + ".gdshader")).write_bytes(shader)
        (args.output / (arm + ".hlsl")).write_bytes(hlsl)
        rows.append({"arm": arm, "shader_sha256": common.digest(shader.decode()),
                     "hlsl_sha256": common.digest(hlsl.decode()), "shader_proof": source_proof,
                     "hlsl_proof": input_proof})
    record = {"schema": "cybersand.006a.guarded-partition-specimens.v1", "variants": rows,
              "application_admission": False, "rendering_qualification": False}
    (args.output / "guarded-partition-specimens.json").write_text(json.dumps(record, indent=2) + "\n")
    print(json.dumps({"variants": [{key: row[key] for key in ("arm", "shader_sha256", "hlsl_sha256")} for row in rows]}))


if __name__ == "__main__":
    main()
