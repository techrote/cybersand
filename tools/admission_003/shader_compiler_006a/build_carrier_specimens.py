#!/usr/bin/env python3
"""Compare exact inout state transport with the original return-value transport.

This is independent of bucket helper partitioning: the entire original dispatch
stays in one body. The public function remains single-exit; building burn remains
one shared final operation. The change is confined to ANGLE preprocessing.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

import build_bucket_specimens as common


def transform_function(text: str, family: str, hlsl: bool) -> tuple[str, dict]:
    name = ("f_m_apply_building_finish_float4_int__m_BuildGeometry" if family == "building" else "f_m_apply_material_flair_float4_int_int") if hlsl else "apply_" + ("building_finish" if family == "building" else "material_flair")
    start, brace, stop = common.function(text, name)
    signature = text[start:brace].rstrip()
    body = text[brace + 1:stop - 1]
    colour = "_m_colour" if hlsl else "colour"
    return_tail = re.search(r"\breturn\s+" + colour + r"\s*;\s*$", body)
    if return_tail is None:
        raise ValueError("Original terminal return missing")
    body = body[:return_tail.start()]
    params = signature[signature.index("(") + 1:signature.rindex(")")]
    params = params.replace("in float4 _m_colour", "inout float4 _m_colour", 1) if hlsl else params.replace("vec4 colour", "inout vec4 colour", 1)
    args = ("_m_colour, _m_id, _m_pixel, _m_g, _m_condition" if family == "building" else "_m_colour, _m_material_id, _m_flair, _m_pixel, _m_condition") if hlsl else ("colour, id, pixel, g, condition" if family == "building" else "colour, material_id, flair, pixel, condition")
    declaration, burn = "", ""
    if family == "building":
        flag = "_m_burn_finish3380" if hlsl else "burn_finish"
        pattern = r"\bbool\s+" + flag + r"\s*=\s*(?:\{false\}|false)\s*;"
        matches = list(re.finditer(pattern, body))
        if len(matches) != 1:
            raise ValueError("Original false burn declaration changed")
        declaration = matches[0][0]
        body = body[:matches[0].start()] + body[matches[0].end():]
        burn_start = body.rindex("if (" + flag + ")")
        burn = body[burn_start:].strip()
        if burn.count("apply_burn") != 1:
            raise ValueError("Original shared burn tail changed")
        body = body[:burn_start]
        params += ", inout bool " + flag
        args += ", " + flag
    helper = ("f_" if hlsl else "") + "cyber_006a_" + family + "_carrier"
    implementation = "void " + helper + "(" + params + ")\n{" + body + "\n}\n"
    wrapper = signature + "\n{\n" + (declaration + "\n" if declaration else "") + helper + "(" + args + ");\n" + (burn + "\n" if burn else "") + "return " + colour + ";\n}"
    return text[:start] + implementation + wrapper + text[stop:], {"family": family, "body_sha256": common.digest(body), "whole_dispatch_body_preserved": True, "public_single_exit": True, "shared_burn_tail": bool(burn), "result_transport": "inout", "helper": helper}


def shader_variant(original: str, families: tuple[str, ...]) -> tuple[str, list[dict]]:
    angle = common.preprocess(original, True)
    generated = angle
    proofs = []
    for family in families:
        generated, proof = transform_function(generated, family, False)
        proofs.append(proof)
    candidate = original
    for family in families:
        name = "apply_" + ("building_finish" if family == "building" else "material_flair")
        helper = "cyber_006a_" + family + "_carrier"
        old_start, old_brace, old_stop = common.function(candidate, name)
        _, new_brace, new_stop = common.function(generated, name)
        helper_match = re.search(r"\bvoid " + helper + r"\(", generated)
        if helper_match is None:
            raise ValueError("Missing inout implementation")
        helper_brace = generated.index("{", helper_match.end())
        helper_stop = common.end_brace(generated, helper_brace)
        helper_text = generated[helper_match.start():helper_stop]
        old_body = candidate[old_brace + 1:old_stop - 1]
        new_body = generated[new_brace + 1:new_stop - 1]
        old_body = old_body[:old_body.rindex("return colour;")].rstrip()
        new_body = new_body[:new_body.rindex("return colour;")].rstrip()
        declaration, burn = "", ""
        if family == "building":
            declaration = "bool burn_finish = false;"
            old_body = old_body.replace(declaration, "", 1)
            new_body = new_body.replace(declaration, "", 1)
            burn = "if (burn_finish) colour = apply_burn(colour, pixel, condition);"
            if not old_body.endswith(burn) or not new_body.endswith(burn):
                raise ValueError("Original shared burn changed")
            old_body, new_body = old_body[:-len(burn)].rstrip(), new_body[:-len(burn)].rstrip()
        body = "{\n" + ("\t" + declaration + "\n" if declaration else "") + "#ifdef CYBER_BOUNDED_CROSSFADE\n" + new_body.strip() + "\n#else\n" + old_body.strip() + "\n#endif\n" + ("\t" + burn + "\n" if burn else "") + "\treturn colour;\n}"
        helpers = "#ifdef CYBER_BOUNDED_CROSSFADE\n// Experimental exact result transport; original dispatch and expressions remain.\n" + helper_text + "\n#endif\n\n"
        candidate = candidate[:old_start] + helpers + candidate[old_start:old_brace] + body + candidate[old_stop:]
    if common.tokens(common.preprocess(candidate, False)) != common.tokens(common.preprocess(original, False)):
        raise ValueError("Native GL token stream changed")
    if common.tokens(common.preprocess(candidate, True)) != common.tokens(generated):
        raise ValueError("ANGLE source differs from reviewed inout transform")
    return candidate, proofs


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--shader", type=Path, required=True)
    p.add_argument("--hlsl", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    shader, hlsl = a.shader.read_bytes().decode("utf-8"), a.hlsl.read_bytes().decode("utf-8")
    if common.digest(shader) != common.SHADER_SHA256 or common.digest(hlsl) != common.HLSL_SHA256:
        raise ValueError("Exact published B shader and genuine emitted HLSL required")
    a.output.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.006a.inout-carrier-specimens.v1", "base": common.BASE, "shader_sha256": common.digest(shader), "input_hlsl_sha256": common.digest(hlsl), "scope": "source specimens only; no compiler or rendering qualification", "variants": []}
    for label, families in (("flair", ("flair",)), ("building", ("building",)), ("both", ("building", "flair"))):
        generated_shader, proofs = shader_variant(shader, families)
        generated_hlsl = hlsl
        hlsl_proofs = []
        for family in families:
            generated_hlsl, proof = transform_function(generated_hlsl, family, True)
            hlsl_proofs.append(proof)
        (a.output / ("inout-carrier-" + label + ".gdshader")).write_text(generated_shader, encoding="utf-8", newline="\n")
        (a.output / ("inout-carrier-" + label + ".hlsl")).write_text(generated_hlsl, encoding="utf-8", newline="\n")
        report["variants"].append({"label": label, "shader_sha256": common.digest(generated_shader), "hlsl_sha256": common.digest(generated_hlsl), "native_tokens_exact": True, "shader_proofs": proofs, "hlsl_proofs": hlsl_proofs})
    (a.output / "inout-carrier-specimens.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(json.dumps({"status": "specimens generated", "variants": [r["label"] for r in report["variants"]]}))


if __name__ == "__main__":
    main()
