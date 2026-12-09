#!/usr/bin/env python3
"""Bounded source reconstruction for the isolated cellular-loop experiment.

This is not a rendering, compiler, timing or application acceptance result.
It proves that reversing the declared traversal-bound rewrite recovers the
complete published P shader byte for byte. Scientific reference files stay
unchanged; shader source registrations are separate input identities.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

BASELINE = "4ef3b80abec9ffb29186467ba11258abb538ef3b"
BASELINE_SHA256 = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
SHADER = "godot/shaders/material_palette.gdshader"
VERTEX = """// The vertex stage supplies an exact, immutable traversal bound. ANGLE keeps
// these nine literal-order cellular samples rolled instead of cloning their
// arithmetic at every call site. No user uniform can reduce the sample count.
#ifdef CYBER_BOUNDED_CROSSFADE
varying flat float palette_cell_last;
void vertex() {
\tpalette_cell_last = 1.0;
}
#endif

"""
NEW_LOOP = """#ifdef CYBER_BOUNDED_CROSSFADE
\tint cell_last = int(palette_cell_last);
#else
\tint cell_last = 1;
#endif
\tfor (int y = -1; y <= cell_last; y++) {
\t\tfor (int x = -1; x <= cell_last; x++) {"""
OLD_LOOP = "\tfor (int y = -1; y <= 1; y++) {\n\t\tfor (int x = -1; x <= 1; x++) {"


def prove(root: Path) -> dict:
    original = subprocess.check_output(["git", "-C", str(root), "show", BASELINE + ":" + SHADER])
    candidate = (root / SHADER).read_bytes()
    if hashlib.sha256(original).hexdigest() != BASELINE_SHA256:
        raise ValueError("Published P shader does not match the frozen source")
    text = candidate.decode("utf-8")
    if text.count(VERTEX) != 1 or text.count(NEW_LOOP) != 1:
        raise ValueError("Traversal rewrite missing, duplicated or changed")
    if text.count("palette_cell_last") != 3 or text.count("void vertex()") != 1:
        raise ValueError("Unexpected mutable or additional bound authority")
    restored = text.replace(VERTEX, "", 1).replace(NEW_LOOP, OLD_LOOP, 1).encode("utf-8")
    if restored != original:
        raise ValueError("Undeclared shader change outside the traversal rewrite")
    visits = [(x, y) for y in range(-1, 2) for x in range(-1, 2)]
    return {
        "schema": "cybersand.completion004.cell-loop-source.v1",
        "baseline": BASELINE,
        "baseline_sha256": BASELINE_SHA256,
        "candidate_shader_sha256": hashlib.sha256(candidate).hexdigest(),
        "complete_reverse_reconstruction": True,
        "exact_bound": 1,
        "vertex_assignments": 1,
        "mutable_shader_uniform": False,
        "ordered_sites": visits,
        "sample_count": len(visits),
        "non_angle_bound": 1,
        "arithmetic_and_tie_order_changed": False,
        "rendering_or_compiler_qualification": False,
        "startup_qualification": False,
        "physical_acceptance": False,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = prove(args.root.resolve())
    encoded = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(encoded, encoding="utf-8")
    print(encoded, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
