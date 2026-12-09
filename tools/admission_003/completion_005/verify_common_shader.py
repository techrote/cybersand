#!/usr/bin/env python3
"""Generate only the measured identical-expression ANGLE shader candidate.

The native GL token stream is unchanged. Every original material-case body is
reconstructable, with only eight literal call expressions replaced by guarded
shared values. No generalized FBM argument selection is included.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess

BASE = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
BASE_TREE = "20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0"
BASE_SHA = "02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf"
SHADER = "godot/shaders/material_palette.gdshader"
TERMS = (
    ("NOISE_3", "value_noise(pixel / 3.0)", (87, 93, 102, 118, 124, 131), 6),
    ("NOISE_5", "value_noise(pixel / 5.0)", (88, 94, 103, 124), 4),
    ("NOISE_2", "value_noise(pixel / 2.0)", (102, 107, 109, 118), 4),
    ("NOISE_7", "value_noise(pixel / 7.0)", (82, 87, 111), 3),
    ("NOISE_6", "value_noise(pixel / 6.0)", (98, 108, 125), 3),
    ("NOISE_4", "value_noise(pixel / 4.0)", (99, 123, 126), 3),
    ("NOISE_1_5", "value_noise(pixel / 1.5)", (83, 116), 2),
    # Source114/119 share a case; only the119 condition evaluates this FBM.
    # ANGLE duplicates that conditional site, hence four emitted versus three
    # original GLSL sites in the already authenticated compiler experiment.
    ("FBM_6", "fbm3(pixel / 6.0)", (103, 117, 119), 3),
)


def require(value, message):
    if not value:
        raise ValueError(message)


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def without_comments(text):
    return re.sub(r"//[^\n]*|/\*.*?\*/", lambda m: "".join("\n" if c == "\n" else " " for c in m[0]), text, flags=re.S)


def tokens(text):
    return re.findall(r"[A-Za-z_]\w*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?|[^\s]", without_comments(text))


def body_range(text):
    signature = "vec4 apply_building_finish("
    require(text.count(signature) == 1, "Missing or duplicate building function")
    start = text.index(signature)
    begin = text.index("{", start)
    masked = without_comments(text)
    depth = 1
    end = begin + 1
    while depth and end < len(text):
        depth += (masked[end] == "{") - (masked[end] == "}")
        end += 1
    require(depth == 0, "Unclosed building function")
    return start, begin, end


def transform(original):
    require(digest(original) == BASE_SHA, "Only exact Q canonical shader is admitted")
    start, begin, end = body_range(original)
    body = original[begin:end]
    altered = body
    definitions = []
    prelude = ["\n#ifdef CYBER_BOUNDED_CROSSFADE",
               "\t// Share only literal pure coordinate terms under their original ID guards."]
    proof = []
    names = []
    for label, expression, ids, count in TERMS:
        require(altered.count(expression) == count, "Exact literal term inventory differs: " + label)
        macro = "CYBER_BUILDING_" + label
        variable = "shared_building_" + label.lower()
        require(macro not in original and variable not in original, "Shared term name already exists")
        names.append(macro)
        definitions.extend(["#ifdef CYBER_BOUNDED_CROSSFADE", "#define " + macro + " " + variable,
                            "#else", "#define " + macro + " " + expression, "#endif"])
        guard = " || ".join("id == " + str(i) for i in ids)
        prelude.extend(["\tfloat " + variable + " = 0.0;",
                        "\tif (" + guard + ") " + variable + " = " + expression + ";"])
        altered = altered.replace(expression, macro)
        proof.append({"macro":macro, "variable":variable, "literal_expression":expression,
                      "ids":list(ids), "original_glsl_sites":count, "shared_sites":1})
    prelude.extend(["#endif", ""])
    prelude_text = "\n".join(prelude)
    definition_text = "\n".join(definitions) + "\n"
    undef_text = "\n" + "\n".join("#undef " + name for name in names) + "\n"
    new_body = altered[:1] + prelude_text + altered[1:]
    candidate = original[:start] + definition_text + original[start:begin] + new_body + undef_text + original[end:]
    # Reverse every added token and term replacement, recovering the whole Q
    # program byte-for-byte, not just an approximate source comparison.
    restored = new_body.replace(prelude_text, "", 1)
    for item in proof:
        restored = restored.replace(item["macro"], item["literal_expression"])
    require(restored == body, "Original entire case body did not reconstruct")
    require(original[:begin] + restored + original[end:] == original,
            "Original whole source did not reconstruct")
    return candidate, proof


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[3])
    p.add_argument("--apply", action="store_true")
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    root = a.root.resolve(strict=True)
    original = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + SHADER]).decode()
    candidate, terms = transform(original)
    helper = root / "tools/admission_003/completion_004/performance/verify_bucketed_switches.py"
    spec = importlib.util.spec_from_file_location("original_switch_proof", helper)
    guard = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(guard)
    before, after = guard.hashes(original), guard.hashes(candidate)
    if a.apply:
        (root / SHADER).write_text(candidate)
    require((root / SHADER).read_text() == candidate, "Shader differs from proved candidate")
    for name in guard.REGISTRIES:
        value = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + name]).decode()
        for key in before:
            value = value.replace(before[key], after[key])
        if a.apply:
            (root / name).write_text(value)
        require((root / name).read_text() == value, "Source-bound variant registry differs")
    result = {"schema":"cybersand.completion005.common-shader-source.v1", "status":"PASS",
              "base_source":BASE, "base_tree":BASE_TREE, "source_hashes":after, "terms":terms,
              "whole_original_source_reconstructable":True, "native_gl_original_literal_macro_expansion":True,
              "selected_eight_ID_dispatch_preserved":True, "floating_arithmetic_expressions":"unchanged",
              "actual_engine_emitted_compiler_evidence":"NOT RUN", "rendering_parity":"NOT RUN",
              "Main60":"NOT RUN", "application_admission":False}
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status":result["status"],"hashes":after,"terms":len(terms)}))


if __name__ == "__main__":
    main()
