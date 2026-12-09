#!/usr/bin/env python3
"""Exact-source proof for bounded integer addressing of neighbour texels."""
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
VERTEX_BLOCK = """#ifdef CYBER_BOUNDED_CROSSFADE
// Eligibility uses each actual LOD0 sampler in this submitted draw.
// Exact flat integer flags never retain resource identity across draws.
varying flat ivec2 palette_neighbour_ready;
void vertex() {
\tivec2 current_size = textureSize(current_world_texture, 0);
\tivec2 previous_size = textureSize(previous_world_texture, 0);
\tbool finite_world_size = !any(isnan(world_size_px)) && !any(isinf(world_size_px));
\tbool current_ready = finite_world_size
\t\t&& all(greaterThan(current_size, ivec2(0)))
\t\t&& all(lessThanEqual(current_size, ivec2(16384)))
\t\t&& all(equal(world_size_px, vec2(current_size)));
\tbool previous_ready = finite_world_size
\t\t&& all(greaterThan(previous_size, ivec2(0)))
\t\t&& all(lessThanEqual(previous_size, ivec2(16384)))
\t\t&& all(equal(world_size_px, vec2(previous_size)));
\tpalette_neighbour_ready = ivec2(current_ready ? 1 : 0, previous_ready ? 1 : 0);
}
#endif

"""
INTEGER_BLOCK = """#ifdef CYBER_BOUNDED_CROSSFADE
\tint neighbour_ready = previous_snapshot ? palette_neighbour_ready.y : palette_neighbour_ready.x;
\t// For highp binary32, a centre (p+0.5)/n with n<=16384 stays strictly
\t// inside texel p. Unknown dimensions and nonfinite coordinates retain
\t// the literal normalized-nearest path below, for each history separately.
\tbool integer_neighbour = neighbour_ready != 0
\t\t&& !any(isnan(pixel)) && !any(isinf(pixel));
\tif (integer_neighbour) {
\t\tfloat addressed = previous_snapshot
\t\t\t? texelFetch(previous_world_texture, ivec2(clamped_pixel), 0).r
\t\t\t: texelFetch(current_world_texture, ivec2(clamped_pixel), 0).r;
\t\treturn int(floor(addressed * 255.0 + 0.5));
\t}
#endif
"""

def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def function_range(code: str, name: str) -> tuple[int, int, int]:
    found = re.search(r"^(?:vec[234]|float|int|void) " + re.escape(name) + r"\(", code, re.M)
    assert found, name
    start = found.start()
    body = code.index("{", start)
    depth, end = 1, body + 1
    while depth:
        depth += (code[end] == "{") - (code[end] == "}")
        end += 1
    return start, body, end

def hashes(code: str) -> dict:
    pruned = code
    for name in reversed(("apply_building_finish", "apply_exotic_material_finish", "apply_living_material_finish")):
        _, body, end = function_range(pruned, name)
        pruned = pruned[:body] + REPLACEMENT + pruned[end:]
    return {"canonical": sha(code.encode()), "bounded": sha((PREFIX + code).encode()),
            "full_history": sha((FULL_PREFIX + code).encode()), "mask7": sha((PREFIX + pruned).encode())}

def transform(original: str) -> str:
    start, _, _ = function_range(original, "sampled_material_id")
    candidate = original[:start] + VERTEX_BLOCK + original[start:]
    start, body, end = function_range(candidate, "sampled_material_id")
    function = candidate[start:end]
    anchor = "\tvec2 clamped_pixel = clamp(floor(pixel), vec2(0.0), world_size_px - vec2(1.0));\n"
    assert function.count(anchor) == 1
    function = function.replace(anchor, anchor + INTEGER_BLOCK, 1)
    return candidate[:start] + function + candidate[end:]

def prove(root: Path, apply: bool = False) -> dict:
    def git(path: str) -> str:
        return subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + path]).decode()
    original = git(SHADER)
    assert sha(original.encode()) == BASE_SHA
    candidate = transform(original)
    assert candidate.replace(VERTEX_BLOCK, "", 1).replace(INTEGER_BLOCK, "", 1) == original
    old_hashes, new_hashes = hashes(original), hashes(candidate)
    assert old_hashes["mask7"] == "015ef35343196e4f6dab35d0659ddadd659b925dcead0c60dd8f3aa1f968d482"
    if apply:
        (root / SHADER).write_text(candidate)
    assert (root / SHADER).read_text() == candidate
    for path in REGISTRIES:
        expected = git(path)
        for key, digest in old_hashes.items():
            expected = expected.replace(digest, new_hashes[key])
        if apply:
            (root / path).write_text(expected)
        assert (root / path).read_text() == expected
    return {"schema": "cybersand.completion004.integer-neighbour-source.v2", "status": "PASS_SOURCE_ONLY",
            "base_source": BASE, "base_tree": BASE_TREE, "hashes": new_hashes,
            "whole_original_shader_reconstructed": True,
            "original_clamp_floor_decode_and_literal_fallback_unchanged": True,
            "non_ANGLE_source_unchanged_after_preprocessing": True,
            "eligibility": "Each actual selected sampler size equals finite world_size_px, dimensions1..16384, finite input pixel. Separate exact integer predicates refreshed in the vertex stage of each draw; finite pixel check remains per call.",
            "precision_requirement": "Actual highp binary32 must be verified in emitted HLSL; no medium-precision assumption is accepted.",
            "original_numerical_application_and_physical_qualification": "NOT RUN"}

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
