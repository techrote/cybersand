#!/usr/bin/env python3
"""Exact-input compiler specimens; transformed HLSL is never engine evidence.

The staged specimen partitions only the call-site control-flow regions. It
retains every finish body, call argument, eligibility predicate and floating
expression. Its loop executes flair at stage zero, building/structured at
stage one, and exits at stage two. The upper bound is three or four for every
signed material ID. Thus no ID, including negative/future IDs, removes a stage.
The optional HLSL [loop] arm discriminates optimizer representation only; Godot
does not author that attribute, so it is explicitly not an application candidate.
"""
from __future__ import annotations

import hashlib
from pathlib import Path
import re

INPUT_SHA256 = "8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342"
DXBC_SHA256 = "fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f"
COMPILER_SHA256 = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
B = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
Q = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
ARMS = ("baseline", "staged", "staged_loop_hint")


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def require(value, message):
    if not value:
        raise ValueError(message)


def region(text, start, end):
    require(text.count(start) == text.count(end) == 1,
            "Exact control-region anchors are missing or duplicated")
    a, b = text.index(start), text.index(end)
    require(a < b, "Control-region ordering differs")
    return a, b, text[a:b]


def generate_hlsl(raw, arm):
    require(sha(raw) == INPUT_SHA256, "Only exact authenticated Q/B HLSL is admitted")
    require(arm in ARMS, "Unregistered compiler specimen")
    if arm == "baseline":
        return raw, {"arm": arm, "transformation": "identity", "engine_emitted": True}
    text = raw.decode("utf-8")
    start = "bool s1122 = ((!_m_building4131) && ((_m_flair4126 != 0) || _m_local_finish_only4128));"
    end = "if (((_m_material_id != 0) && (!_m_local_finish_only4128)))"
    a, b, original = region(text, start, end)
    split = "if (_m_building4131)\n"
    require(original.count(split) == 1, "Building stage boundary differs")
    ordinary, finish = original.split(split, 1)
    finish = split + finish
    hint = "[loop] " if arm == "staged_loop_hint" else ""
    replacement = (
        "{\n" + hint + "for (int _c006a_stage = 0; "
        "_c006a_stage < (3 + (_m_material_id & 1)); _c006a_stage++)\n{\n"
        "if (_c006a_stage == 0)\n{\n" + ordinary + "}\n"
        "else if (_c006a_stage == 1)\n{\n" + finish + "}\n"
        "else\n{\nbreak;\n}\n}\n}\n"
    )
    changed = (text[:a] + replacement + text[b:]).encode()
    require(changed[:a] == raw[:a] and changed[a+len(replacement.encode()):] == raw[b:],
            "Bytes outside the selected material-colour call region changed")
    require(ordinary + finish == original, "Original ordered stages were not retained")
    return changed, {
        "arm": arm, "transformation": "ordered complete finish call-site stages",
        "engine_emitted": False, "application_candidate": arm == "staged",
        "original_region_sha256": sha(original.encode()),
        "original_region_bytes": len(original.encode()),
        "stage0_sha256": sha(ordinary.encode()), "stage1_sha256": sha(finish.encode()),
        "floating_expressions_changed": False, "finish_bodies_changed": False,
        "outer_eight_id_dispatch_changed": False,
        "loop_bound": "3 + (material_id & 1); stage 2 exits before work",
        "hint": "[loop] compiler discriminator only" if hint else None,
        "qualification": "NOT RUN: requires actual engine emission and original backend/application gates",
    }


def generate_shader(raw):
    """Produce prospective actual shader with literal native preprocessor tokens.

    Caller authenticates raw against B's Git blob. This helper refuses already
    transformed input and rewrites only the exact original two-stage region.
    It supplies an experiment file; it does not install or promote it.
    """
    text = raw.decode("utf-8")
    start = "\t\tif (!building && (flair != 0 || local_finish_only)\n"
    end = "\t\tif (material_id != 0 && !local_finish_only) {\n"
    a, b, original = region(text, start, end)
    require("c006a_stage" not in text, "Staged specimen already present")
    split = "\t\tif (building) {\n"
    require(original.count(split) == 1, "Exact building source boundary differs")
    ordinary, finish = original.split(split, 1)
    finish = split + finish
    replacement = (
        "#ifdef CYBER_BOUNDED_CROSSFADE\n"
        "\t\t// Exact staged finish experiment: stages 0/1 execute once in original order.\n"
        "\t\t// The integer bound is always 3 or 4; stage 2 exits before any work.\n"
        "\t\tfor (int c006a_stage = 0; c006a_stage < 3 + (material_id & 1); c006a_stage++) {\n"
        "\t\t\tif (c006a_stage == 0) {\n" + ordinary + "\t\t\t} else if (c006a_stage == 1) {\n" +
        finish + "\t\t\t} else {\n\t\t\t\tbreak;\n\t\t\t}\n\t\t}\n"
        "#else\n" + original + "#endif\n"
    )
    result = (text[:a] + replacement + text[b:]).encode()
    require(result[:a] == raw[:a] and result[a+len(replacement.encode()):] == raw[b:],
            "Source outside exact material-colour stages changed")
    require(original in replacement, "Literal native control region missing")
    return result


def stage_trace(material_id):
    visited = []
    for stage in range(3 + (material_id & 1)):
        if stage == 2:
            break
        visited.append(stage)
    return visited


def local_controls(raw, shader):
    """Finite genuine-input and malformed-input controls, no rendering claim."""
    traces = {i: stage_trace(i) for i in [-(2**31), -197, -1, *range(256), 2**31-1]}
    require(all(trace == [0, 1] for trace in traces.values()), "Stage order or bounded work changed")
    result = {arm: {"sha256": sha(generate_hlsl(raw, arm)[0]),
                    "bytes": len(generate_hlsl(raw, arm)[0])} for arm in ARMS}
    refused = []
    for name, input_raw, arm in [("changed source", raw+b"\n", "staged"),
                                  ("truncated source", raw[:-1], "staged"),
                                  ("unknown arm", raw, "missing")]:
        try:
            generate_hlsl(input_raw, arm)
        except ValueError:
            refused.append(name)
        else:
            raise ValueError("Malformed compiler specimen was accepted: " + name)
    changed = generate_shader(shader)
    try:
        generate_shader(changed)
    except ValueError:
        refused.append("duplicate application transform")
    else:
        raise ValueError("Duplicate application transform was accepted")
    return {"status": "PASS source transformation controls only", "integer_stage_rows": len(traces),
            "refusals": refused, "hlsl": result, "prospective_shader_sha256": sha(changed),
            "rendering_parity": False, "application_admission": False}
