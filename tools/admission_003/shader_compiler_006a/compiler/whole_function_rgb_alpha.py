#!/usr/bin/env python3
"""Represent original finish-function colour as RGB plus alpha until its tail.

Unlike the rejected private-case float4 graph, this starts directly from B and
keeps one shared carrier through each original eight-ID switch. It tests whole
float3/scalar writes in place of float4 partial writes. The existing shared burn
tail and sole return stay literal and occur once. No new arithmetic, selector,
helper, uniform, texture operation or history path is introduced.

The original compiler profile motivates this representation experiment; only
actual compiler and rendering measurements can qualify it. Native GL retains
the literal original body region under the existing explicit backend guard.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import build_bucket_specimens as common
from compare_emission import tokens

FAMILIES = ("building", "flair")


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def apply_edits(text, edits):
    """Apply nonoverlapping literal edits and prove their exact byte inverse."""
    result, cursor, inverse = [], 0, []
    length = 0
    for start, end, replacement, kind in sorted(edits):
        require(cursor <= start < end <= len(text), "Overlapping or invalid carrier edit")
        result.append(text[cursor:start])
        length += start - cursor
        inverse.append((length, length + len(replacement), text[start:end], kind))
        result.append(replacement)
        length += len(replacement)
        cursor = end
    result.append(text[cursor:])
    changed = "".join(result)
    restored = changed
    for start, end, original, _ in reversed(inverse):
        restored = restored[:start] + original + restored[end:]
    require(restored == text, "Carrier edit inverse did not restore the complete original region")
    return changed


def transform(text, family, hlsl):
    require(family in FAMILIES, "Unknown original finish family")
    name = (("f_m_apply_building_finish_float4_int__m_BuildGeometry" if family == "building"
             else "f_m_apply_material_flair_float4_int_int") if hlsl
            else ("apply_building_finish" if family == "building" else "apply_material_flair"))
    _, begin, end = common.function(text, name)
    body = text[begin:end]
    colour = "_m_colour" if hlsl else "colour"
    rgb_swizzle, alpha_swizzle = ("xyz", "w") if hlsl else ("rgb", "a")
    vector, rgb_type = ("float4", "float3") if hlsl else ("vec4", "vec3")
    prefix = "_c006a_" if hlsl else "c006a_"
    rgb, alpha = prefix + "function_rgb_" + family, prefix + "function_alpha_" + family
    require(rgb not in text and alpha not in text, "Function carrier already present")
    tail_pattern = (r"\bif\s*\(\s*_m_burn_finish[0-9]+\s*\)" if hlsl else r"\bif\s*\(\s*burn_finish\s*\)") if family == "building" else r"\breturn\s+" + colour + r"\s*;"
    tails = list(re.finditer(tail_pattern, common.masked(body)))
    require(len(tails) == 1, "Original shared finish tail absent or ambiguous")
    split = tails[0].start()
    original, tail = body[:split], body[split:]
    require(original.startswith("{") and tail.endswith("}"), "Original finish scope differs")
    require(len(re.findall(r"\breturn\b", common.masked(tail))) == 1
            and not re.search(r"\breturn\b", common.masked(original)), "Original single-exit contract differs")
    if family == "building":
        burn = "f_m_apply_burn_float4" if hlsl else "apply_burn"
        require(len(re.findall(r"\b" + burn + r"\s*\(", common.masked(tail))) == 1, "Original shared burn call differs")
    rows = tokens(original)
    edits, accesses = [], []
    for index, row in enumerate(rows):
        if row[0] != "identifier" or row[1] != colour or index + 2 >= len(rows) or rows[index + 1][1] != ".":
            continue
        swizzle = rows[index + 2][1]
        if swizzle == rgb_swizzle:
            replacement = rgb
        elif swizzle == alpha_swizzle:
            replacement = alpha
        elif len(swizzle) == 1 and swizzle in rgb_swizzle:
            replacement = rgb + "." + swizzle
        else:
            raise ValueError("Unregistered original colour swizzle: " + swizzle)
        edits.append((row[2], rows[index + 2][3], replacement, "component"))
        accesses.append(swizzle)
    require(accesses, "Original colour component operations absent")
    identity_pattern = r"(?:\(\s*)?\b" + colour + r"\s*=\s*" + colour + r"\b\s*\)?\s*;"
    identities = list(re.finditer(identity_pattern, common.masked(original)))
    for identity in identities:
        replacement = "{ " + rgb + " = " + rgb + "; " + alpha + " = " + alpha + "; }"
        edits.append((identity.start(), identity.end(), replacement, "neutral whole-vector self-copy"))
    # Flair first delegates four later catalogues before its legacy eight-ID
    # switch. Retain each actual original call literally, adding only copies at
    # that existing whole-vector interface. Unknown whole-vector uses refuse.
    delegated = []
    if family == "flair":
        for stem in ("megaflora", "laboratory", "exotic_material", "living_material"):
            helper = ("f_m_apply_" + stem + "_finish_float4_int") if hlsl else ("apply_" + stem + "_finish")
            material, pixel, condition = (("_m_material_id", "_m_pixel", "_m_condition") if hlsl
                                          else ("material_id", "pixel", "condition"))
            statement = [colour, "=", helper, "(", colour, ",", material, ",", pixel, ",", condition, ")"]
            statement = (["("] + statement + [")", ";"]) if hlsl else statement + [";"]
            matches = [index for index in range(len(rows) - len(statement) + 1)
                       if [row[1] for row in rows[index:index + len(statement)]] == statement]
            require(len(matches) == 1, "Original delegated finish call absent or changed: " + helper)
            index = matches[0]
            start, finish = rows[index][2], rows[index + len(statement) - 1][3]
            literal = original[start:finish]
            replacement = ("{\n" + colour + " = " + vector + "(" + rgb + ", " + alpha + ");\n"
                           + literal + "\n" + rgb + " = " + colour + "." + rgb_swizzle + ";\n"
                           + alpha + " = " + colour + "." + alpha_swizzle + ";\n}")
            edits.append((start, finish, replacement, "literal delegated call with component-copy interface"))
            delegated.append({"helper": helper, "original_statement_sha256": sha(literal.encode()),
                              "literal_call_retained": True, "new_arithmetic": 0})
    require(all(any(start <= row[2] < row[3] <= finish for start, finish, _, _ in edits)
                for row in rows if row[0] == "identifier" and row[1] == colour),
            "Whole-vector colour use remains outside original self-copies/delegates/shared tail")
    changed = apply_edits(original, edits)
    entry = ("\n" + rgb_type + " " + rgb + " = " + colour + "." + rgb_swizzle + ";\n"
             + "float " + alpha + " = " + colour + "." + alpha_swizzle + ";\n")
    join = "\n" + colour + " = " + vector + "(" + rgb + ", " + alpha + ");\n"
    if hlsl:
        replacement = "{" + entry + changed[1:] + join + tail
    else:
        # The sole original return and shared burn remain after the conditional.
        # Original single-exit/source assertions therefore retain their meaning.
        replacement = ("{\n#if defined(CYBER_BOUNDED_CROSSFADE)\n" + entry + changed[1:] + join
                       + "#else\n" + original[1:] + "\n#endif\n" + tail)
    result = text[:begin] + replacement + text[end:]
    require(result[:begin] == text[:begin] and result[begin + len(replacement):] == text[end:],
            "Source outside the original finish body changed")
    return result, {"family": family, "original_region_sha256": sha(original.encode()),
                    "transformed_region_sha256": sha(changed.encode()), "literal_tail_sha256": sha(tail.encode()),
                    "component_accesses": len(accesses), "swizzles": sorted(set(accesses)),
                    "neutral_self_copies": len(identities), "complete_region_inverse_exact": True,
                    "original_shared_burn_and_single_return_literal": True,
                    "original_case_selectors_predicates_calls_and_arithmetic_preserved": True,
                    "new_entry_component_copies": 2, "new_result_constructors": 1,
                    "original_delegated_calls": delegated, "delegated_copy_boundaries": len(delegated),
                    "new_float_arithmetic": 0, "new_uniforms": 0, "new_samples": 0, "new_helpers": 0,
                    "mechanism": "one shared float3 RGB/scalar alpha carrier per original finish, no private-case copies"}


def generate_hlsl(raw):
    require(sha(raw) == common.HLSL_SHA256, "Exact original complete Q/B HLSL required")
    text, proofs = raw.decode(), []
    for family in FAMILIES:
        text, proof = transform(text, family, True)
        proofs.append(proof)
    return text.encode(), {"arm": "function_rgb_alpha", "engine_emitted": False,
                          "application_candidate": True, "proofs": proofs,
                          "qualification": "No actual compiler, rendering, startup or steady-state credit"}


def generate_shader(raw):
    require(sha(raw) == common.SHADER_SHA256, "Exact published B palette shader required")
    text, proofs = raw.decode(), []
    for family in FAMILIES:
        text, proof = transform(text, family, False)
        proofs.append(proof)
    for prefix in ("", "#define CYBER_FULL_HISTORY_TRANSPORT\n"):
        require(common.tokens(common.preprocess(prefix + text, False))
                == common.tokens(common.preprocess(prefix + raw.decode(), False)),
                "Native ordinary/full-history token projection changed")
    # Check active source against an independently constructed preprocessed B
    # path; the inactive duplicate must not leak into the emitted domain.
    direct = common.preprocess(raw.decode(), True)
    for family in FAMILIES:
        direct, _ = transform(direct, family, False)
    require(common.tokens(common.preprocess(text, True)) == common.tokens(common.preprocess(direct, True)),
            "Bounded source differs from the reviewed whole-function transformation")
    return text.encode(), {"proofs": proofs, "native_ordinary_and_full_history_exact": True,
                           "bounded_projection_verified": True, "rendering_parity": False}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--hlsl", type=Path, required=True)
    parser.add_argument("--shader", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    hlsl, hp = generate_hlsl(args.hlsl.read_bytes())
    shader, sp = generate_shader(args.shader.read_bytes())
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "function-rgb-alpha.hlsl").write_bytes(hlsl)
    (args.output / "function-rgb-alpha.gdshader").write_bytes(shader)
    report = {"schema": "cybersand.006a.whole-function-rgb-alpha.v1", "hlsl_sha256": sha(hlsl),
              "shader_sha256": sha(shader), "compiler_specimen": hp, "source_proof": sp,
              "application_admission": False, "rendering_parity": False}
    (args.output / "source-controls.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    print(json.dumps({key: report[key] for key in ("hlsl_sha256", "shader_sha256")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
