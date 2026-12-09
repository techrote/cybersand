#!/usr/bin/env python3
"""Exact source reconstruction for an isolated compiler-control-flow experiment."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

BASE = "4ef3b80abec9ffb29186467ba11258abb538ef3b"
BASE_TREE = "f22108570a1da921814793ddae503590a213b89d"
SHADER = "godot/shaders/material_palette.gdshader"
BASE_SHA = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
FAMILIES = ("apply_building_finish", "apply_material_flair", "apply_structured_fill")
VERTEX = """#ifdef CYBER_BOUNDED_CROSSFADE
// Internal exact-one execution boundary. Every vertex writes the same full
// precision value on every draw; no position, UV, colour or body state changes.
varying flat float palette_family_execution_count;
void vertex() {
\tpalette_family_execution_count = 1.0;
}
#endif

"""
OPEN = """
#ifdef CYBER_BOUNDED_CROSSFADE
\tfor (int palette_family_pass = 0; palette_family_pass < int(palette_family_execution_count); palette_family_pass++) {
#endif
"""
CLOSE = """#ifdef CYBER_BOUNDED_CROSSFADE
\t}
#endif
"""
PREFIX = "#define CYBER_BOUNDED_CROSSFADE\n"
FULL_PREFIX = PREFIX + "#define CYBER_FULL_HISTORY_TRANSPORT\n"
REPLACEMENT = "{\n\t// Complete current/previous material-domain proof excludes this call.\n\treturn colour;\n}"
REGISTRIES = (
    "godot/scripts/palette_material_domain_variant.gd",
    "godot/scripts/vapour_source_certificate.gd",
    "tools/admission_003/completion_002/presentation/readback_region.py",
    "tools/admission_003/completion_002/presentation/test_readback_region.py",
    "tools/admission_003/completion_002/qualification/static_region_readback.py",
)


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def body_range(code: str, name: str) -> tuple[int, int]:
    signature = "vec4 " + name + "("
    assert code.count(signature) == 1
    first = code.index("{", code.index(signature))
    depth = 0
    line = block = False
    i = first
    while i < len(code):
        c = code[i]
        following = code[i + 1:i + 2]
        if line:
            if c == "\n":
                line = False
        elif block:
            if c == "*" and following == "/":
                block = False
                i += 1
        elif c == "/" and following == "/":
            line = True
            i += 1
        elif c == "/" and following == "*":
            block = True
            i += 1
        elif c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return first, i + 1
        i += 1
    raise AssertionError("unclosed function")


def transform(original: str) -> str:
    assert "void vertex()" not in original
    result = original
    for name in reversed(FAMILIES):
        first, last = body_range(result, name)
        body = result[first + 1:last - 1]
        assert re.findall(r"\breturn\b", body) == ["return"]
        assert body.endswith("\treturn colour;\n")
        core = body[:-len("\treturn colour;\n")]
        result = result[:first + 1] + OPEN + core + CLOSE + "\treturn colour;\n" + result[last - 1:]
    return result.replace("float presentation_time() {", VERTEX + "float presentation_time() {", 1)


def hashes(code: str) -> dict[str, str]:
    pruned = code
    for name in reversed(("apply_building_finish", "apply_exotic_material_finish", "apply_living_material_finish")):
        first, last = body_range(pruned, name)
        pruned = pruned[:first] + REPLACEMENT + pruned[last:]
    return {
        "canonical": sha(code.encode()),
        "bounded": sha((PREFIX + code).encode()),
        "full_history": sha((FULL_PREFIX + code).encode()),
        "mask7": sha((PREFIX + pruned).encode()),
    }


def prove(root: Path, apply: bool = False) -> dict:
    old = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + SHADER]).decode()
    assert sha(old.encode()) == BASE_SHA
    expected = transform(old)
    old_hashes, new_hashes = hashes(old), hashes(expected)
    assert old_hashes["mask7"] == "015ef35343196e4f6dab35d0659ddadd659b925dcead0c60dd8f3aa1f968d482"
    if apply:
        (root / SHADER).write_text(expected)
        for path in REGISTRIES:
            literal = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + path]).decode()
            for key, old_hash in old_hashes.items():
                literal = literal.replace(old_hash, new_hashes[key])
            (root / path).write_text(literal)
    assert (root / SHADER).read_text() == expected
    restored = expected.replace(VERTEX, "", 1).replace(OPEN, "").replace(CLOSE, "")
    assert restored == old
    rows = []
    for name in FAMILIES:
        a, b = body_range(old, name)
        c, d = body_range(expected, name)
        original_body = old[a:b]
        observed_body = expected[c:d].replace(OPEN, "").replace(CLOSE, "")
        assert original_body == observed_body
        rows.append({"function": name, "original_body_bytes": len(original_body.encode()), "original_body_sha256": sha(original_body.encode()), "exact_body_reconstructed": True})
    for path in REGISTRIES:
        literal = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + path]).decode()
        for key, old_hash in old_hashes.items():
            literal = literal.replace(old_hash, new_hashes[key])
        assert (root / path).read_text() == literal
    return {"schema": "cybersand.completion004.family-loop-source.v1", "status": "PASS", "base_source": BASE, "base_tree": BASE_TREE, "hashes": new_hashes, "families": rows, "whole_original_shader_reconstructed": True, "all_float_body_arithmetic_and_order_unchanged": True, "vertex_assignment": "flat full-precision literal1.0 on every vertex of every draw", "loop": "integer0 inclusive to int(exact1.0) exclusive, once", "other_backends": "literal original bodies after preprocessing", "no_uniform_or_effect_or_native_or_fixture_changes": True, "actual_compiler_benefit_or_renderer_equivalence_claimed": False}


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--apply", action="store_true")
    args = p.parse_args()
    report = prove(args.root.resolve(), args.apply)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"status": report["status"], "hashes": report["hashes"]}))


if __name__ == "__main__":
    main()
