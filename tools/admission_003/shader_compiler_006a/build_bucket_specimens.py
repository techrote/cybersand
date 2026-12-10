#!/usr/bin/env python3
"""Exact eight-ID helper-boundary specimens; experimental, not admission.

Keep the existing outer selectors and each inner switch. Move each inner switch
unchanged into one single-exit function. This measures function-boundary effects
separately from bucket size, arithmetic factoring, noise banks or loop changes.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
SHADER_SHA256 = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
HLSL_SHA256 = "8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342"


def digest(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()


def masked(text: str) -> str:
    return re.sub(r"//[^\n]*|/\*.*?\*/", lambda m: "".join("\n" if c == "\n" else " " for c in m[0]), text, flags=re.S)


def end_brace(text: str, start: int) -> int:
    clean = masked(text)
    if clean[start] != "{":
        raise ValueError("Not an opening brace")
    depth = 0
    for pos in range(start, len(text)):
        depth += (clean[pos] == "{") - (clean[pos] == "}")
        if depth == 0:
            return pos + 1
    raise ValueError("Unclosed brace")


def function(text: str, name: str) -> tuple[int, int, int]:
    matches = list(re.finditer(r"\b(?:vec4|float4)\s+" + re.escape(name) + r"\s*\(", masked(text)))
    if len(matches) != 1:
        raise ValueError(f"Expected one function {name}: {len(matches)}")
    start = matches[0].start()
    brace = text.index("{", matches[0].end())
    return start, brace, end_brace(text, brace)


def preprocess(text: str, angle: bool) -> str:
    command = ["cpp", "-P", "-x", "c", "-"]
    if angle:
        command.insert(1, "-DCYBER_BOUNDED_CROSSFADE")
    return subprocess.check_output(command, input=text.encode()).decode()


def tokens(text: str) -> list[str]:
    return re.findall(r"[A-Za-z_]\w*|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?|\S", masked(text))


def split_buckets(body: str, selector: str) -> list[dict]:
    clean = masked(body)
    expression = r"\bswitch\s*\(\s*\(?\s*" + re.escape(selector) + r"\s*/\s*8\s*\)?\s*\)\s*\{"
    matches = list(re.finditer(expression, clean))
    if len(matches) != 1:
        raise ValueError(f"Expected one eight-ID selector for {selector}")
    first = matches[0].end() - 1
    end = end_brace(body, first)
    depth, levels = 0, {}
    for pos in range(first, end):
        levels[pos] = depth
        depth += (clean[pos] == "{") - (clean[pos] == "}")
    cases = [m for m in re.finditer(r"\bcase\s*\(?\s*(\d+)\s*\)?\s*:", clean[first:end]) if levels[first + m.start()] == 1]
    result = []
    for match in cases:
        case_start = first + match.end()
        candidate = re.search(r"\bswitch\s*\(\s*" + re.escape(selector) + r"\s*\)\s*\{", clean[case_start:end])
        if candidate is None:
            raise ValueError("Missing original inner switch")
        start = case_start + candidate.start()
        stop = end_brace(body, case_start + candidate.end() - 1)
        result.append({"bucket": int(match.group(1)), "start": start, "end": stop, "text": body[start:stop]})
    if len(result) != 7 or len({r["bucket"] for r in result}) != 7:
        raise ValueError("Original seven bucket population changed")
    return result


def extract(text: str, family: str, hlsl: bool) -> tuple[str, dict]:
    name = ("f_m_apply_building_finish_float4_int__m_BuildGeometry" if family == "building" else "f_m_apply_material_flair_float4_int_int") if hlsl else "apply_" + ("building_finish" if family == "building" else "material_flair")
    selector = ("_m_id" if family == "building" else "_m_flair") if hlsl else ("id" if family == "building" else "flair")
    start, brace, stop = function(text, name)
    body = text[brace:stop]
    rows = split_buckets(body, selector)
    signature = text[start:brace].rstrip()
    params = signature[signature.index("(") + 1:signature.rindex(")")]
    colour = "_m_colour" if hlsl else "colour"
    if hlsl:
        args = "_m_colour, _m_id, _m_pixel, _m_g, _m_condition" if family == "building" else "_m_colour, _m_material_id, _m_flair, _m_pixel, _m_condition"
        if family == "building":
            params += ", inout bool _m_burn_finish3380, in float _m_t3381, in float _m_along3382, in float _m_across3383, in float _m_cylinder3384, in float3 _m_shared_building_cell3390"
            args += ", _m_burn_finish3380, _m_t3381, _m_along3382, _m_across3383, _m_cylinder3384, _m_shared_building_cell3390"
    else:
        args = "colour, id, pixel, g, condition" if family == "building" else "colour, material_id, flair, pixel, condition"
        if family == "building":
            params += ", inout bool burn_finish, float t, float along, float across, float cylinder, bool exposed, vec3 shared_building_cell"
            args += ", burn_finish, t, along, across, cylinder, exposed, shared_building_cell"
    helpers = []
    replacements = []
    for row in rows:
        helper = ("f_" if hlsl else "") + "cyber_006a_" + family + "_bucket_" + str(row["bucket"])
        helpers.append(("float4 " if hlsl else "vec4 ") + helper + "(" + params + ")\n{\n" + row["text"] + "\nreturn " + colour + ";\n}\n")
        call = colour + " = " + helper + "(" + args + ");"
        replacements.append((row["start"], row["end"], call))
    transformed = body
    for a, b, value in reversed(replacements):
        transformed = transformed[:a] + value + transformed[b:]
    out = text[:start] + "\n".join(helpers) + text[start:brace] + transformed + text[stop:]
    return out, {"family": family, "function": name, "bucket_count": len(rows), "buckets": [{"id": r["bucket"], "body_sha256": digest(r["text"]), "body_bytes": len(r["text"].encode())} for r in rows], "same_outer_selector": True, "inner_switch_bytes_preserved": True, "new_helper_count": len(helpers), "single_exit_helpers": True}


def shader_variant(original: str, families: tuple[str, ...]) -> tuple[str, list[dict]]:
    angle = preprocess(original, True)
    native = preprocess(original, False)
    transformed = angle
    proofs = []
    for family in families:
        transformed, proof = extract(transformed, family, False)
        proofs.append(proof)
    candidate = original
    for family in families:
        name = "apply_" + ("building_finish" if family == "building" else "material_flair")
        old_start, old_brace, old_stop = function(candidate, name)
        _, new_brace, new_stop = function(transformed, name)
        old_body = candidate[old_brace + 1:old_stop - 1]
        new_body = transformed[new_brace + 1:new_stop - 1]
        tail = "\n\treturn colour;\n"
        if not old_body.endswith(tail) or not new_body.rstrip().endswith("return colour;"):
            raise ValueError("Original single return tail changed")
        old_body = old_body[:-len(tail)]
        new_body = new_body[:new_body.rindex("return colour;")].rstrip()
        # Preserve a unique shared burn tail in the public building wrapper.
        shared_tail = ""
        if family == "building":
            old_burn = "\n\tif (burn_finish) colour = apply_burn(colour, pixel, condition);"
            new_burn = "if (burn_finish) colour = apply_burn(colour, pixel, condition);"
            if not old_body.endswith(old_burn) or not new_body.endswith(new_burn):
                raise ValueError("Original shared burn tail changed")
            old_body = old_body[:-len(old_burn)]
            new_body = new_body[:-len(new_burn)].rstrip()
            shared_tail = old_burn + "\n"
        helper_blocks = []
        for bucket in range(10, 17) if family == "building" else range(7):
            helper = "cyber_006a_" + family + "_bucket_" + str(bucket)
            hs, _, he = function(transformed, helper)
            helper_blocks.append(transformed[hs:he])
        helper_source = "#ifdef CYBER_BOUNDED_CROSSFADE\n// Experimental exact helper boundaries; no arithmetic or bucket-size change.\n" + "\n\n".join(helper_blocks) + "\n#endif\n\n"
        body = "{\n#ifdef CYBER_BOUNDED_CROSSFADE\n" + new_body.lstrip() + "\n#else" + old_body + "\n#endif\n" + shared_tail + "\treturn colour;\n}"
        candidate = candidate[:old_start] + helper_source + candidate[old_start:old_brace] + body + candidate[old_stop:]
    if tokens(preprocess(candidate, False)) != tokens(native):
        raise ValueError("Native OpenGL token stream changed")
    if tokens(preprocess(candidate, True)) != tokens(transformed):
        raise ValueError("ANGLE output differs from reviewed helper transform")
    return candidate, proofs


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--shader", type=Path, required=True)
    p.add_argument("--hlsl", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    shader, hlsl = a.shader.read_bytes().decode("utf-8"), a.hlsl.read_bytes().decode("utf-8")
    if digest(shader) != SHADER_SHA256:
        raise ValueError("Specimens require exact published B shader")
    if digest(hlsl) != HLSL_SHA256:
        raise ValueError("Specimens require the authenticated complete Q/B emitted input")
    a.output.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.006a.bucket-helper-specimens.v1", "base": BASE, "baseline_shader_sha256": digest(shader), "input_hlsl_sha256": digest(hlsl), "scope": "source specimens only; no compiler or rendering qualification", "variants": []}
    for label, families in (("flair", ("flair",)), ("building", ("building",)), ("both", ("building", "flair"))):
        generated_shader, shader_proofs = shader_variant(shader, families)
        generated_hlsl = hlsl
        hlsl_proofs = []
        for family in families:
            generated_hlsl, proof = extract(generated_hlsl, family, True)
            hlsl_proofs.append(proof)
        (a.output / ("bucket-helpers-" + label + ".gdshader")).write_text(generated_shader, encoding="utf-8", newline="\n")
        (a.output / ("bucket-helpers-" + label + ".hlsl")).write_text(generated_hlsl, encoding="utf-8", newline="\n")
        report["variants"].append({"label": label, "shader_sha256": digest(generated_shader), "hlsl_sha256": digest(generated_hlsl), "shader_proofs": shader_proofs, "hlsl_proofs": hlsl_proofs, "native_tokens_exact": True})
    (a.output / "bucket-helper-specimens.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps({"status": "specimens generated", "variants": [r["label"] for r in report["variants"]]}))


if __name__ == "__main__":
    main()
