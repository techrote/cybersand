#!/usr/bin/env python3
"""Prove the bounded Empty program-row transport source transform, not GPU parity."""
from __future__ import annotations
import argparse, hashlib, json, re, struct, subprocess
from pathlib import Path
BASE = "4ef3b80abec9ffb29186467ba11258abb538ef3b"
BASE_TREE = "f22108570a1da921814793ddae503590a213b89d"
SHADER = "godot/shaders/material_palette.gdshader"
BASE_SHA = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
ROOT = Path(__file__).resolve().parents[4]
VERTEX_BLOCK = '#ifdef CYBER_BOUNDED_CROSSFADE\n// The four live Empty program samples are uniform over this draw. Preserve\n// their full float values across stages; never retain values between draws.\n// Unknown texture dimensions keep every original per-fragment sample.\nvarying flat float palette_empty_program_available;\nvarying flat vec4 palette_empty_tint;\nvarying flat vec4 palette_empty_curve_value;\nvarying flat vec4 palette_empty_alpha_emission;\nvarying flat vec4 palette_empty_emission_colour;\n\nvoid vertex() {\n\tpalette_empty_program_available = float(all(equal(\n\t\ttextureSize(material_program_lut, 0), ivec2(4, 256))));\n\tfloat empty_program_v = (float(0) + 0.5) / 256.0;\n\tpalette_empty_tint = textureLod(material_program_lut, vec2(0.125, empty_program_v), 0.0);\n\tpalette_empty_curve_value = textureLod(material_program_lut, vec2(0.375, empty_program_v), 0.0);\n\tpalette_empty_alpha_emission = textureLod(material_program_lut, vec2(0.625, empty_program_v), 0.0);\n\tpalette_empty_emission_colour = textureLod(material_program_lut, vec2(0.875, empty_program_v), 0.0);\n}\n#endif\n\n'
ORIGINAL_LOADS = '\tvec4 tint = textureLod(material_program_lut, vec2(0.125, program_v), 0.0);\n\tvec4 curve_value = textureLod(material_program_lut, vec2(0.375, program_v), 0.0);\n\tvec4 alpha_emission = textureLod(material_program_lut, vec2(0.625, program_v), 0.0);\n\tvec4 emission_colour = textureLod(material_program_lut, vec2(0.875, program_v), 0.0);\n'
CANDIDATE_LOADS = '#ifdef CYBER_BOUNDED_CROSSFADE\n\tvec4 tint;\n\tvec4 curve_value;\n\tvec4 alpha_emission;\n\tvec4 emission_colour;\n\tif (material_id == 0 && palette_empty_program_available > 0.5) {\n\t\ttint = palette_empty_tint;\n\t\tcurve_value = palette_empty_curve_value;\n\t\talpha_emission = palette_empty_alpha_emission;\n\t\temission_colour = palette_empty_emission_colour;\n\t} else {\n\t\ttint = textureLod(material_program_lut, vec2(0.125, program_v), 0.0);\n\t\tcurve_value = textureLod(material_program_lut, vec2(0.375, program_v), 0.0);\n\t\talpha_emission = textureLod(material_program_lut, vec2(0.625, program_v), 0.0);\n\t\temission_colour = textureLod(material_program_lut, vec2(0.875, program_v), 0.0);\n\t}\n#else\n\tvec4 tint = textureLod(material_program_lut, vec2(0.125, program_v), 0.0);\n\tvec4 curve_value = textureLod(material_program_lut, vec2(0.375, program_v), 0.0);\n\tvec4 alpha_emission = textureLod(material_program_lut, vec2(0.625, program_v), 0.0);\n\tvec4 emission_colour = textureLod(material_program_lut, vec2(0.875, program_v), 0.0);\n#endif\n'


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def prove(root):
    original = subprocess.check_output(["git", "-C", str(root), "show", BASE + ":" + SHADER])
    assert sha(original) == BASE_SHA
    assert subprocess.check_output(["git", "-C", str(root), "rev-parse", BASE + "^{tree}"], text=True).strip() == BASE_TREE
    old = original.decode()
    current = (root / SHADER).read_bytes()
    new = current.decode()
    assert old.count(ORIGINAL_LOADS) == 1 and "void vertex()" not in old
    expected = old.replace("float presentation_time() {", VERTEX_BLOCK + "float presentation_time() {", 1).replace(ORIGINAL_LOADS, CANDIDATE_LOADS, 1)
    assert new == expected, "Change extends beyond registered stage transport"
    assert new.count(VERTEX_BLOCK) == new.count(CANDIDATE_LOADS) == 1
    restored = new.replace(VERTEX_BLOCK, "", 1).replace(CANDIDATE_LOADS, ORIGINAL_LOADS, 1)
    assert restored.encode() == original
    # Verify the four literal original reads also remain in the nonempty and
    # unsupported-dimension branch with identical sampler/coordinate/LOD.
    samples = re.findall(r"vec4 (\w+) = (textureLod\(material_program_lut, vec2\(([0-9.]+), program_v\), 0.0\));", ORIGINAL_LOADS)
    assert [name for name,_,_ in samples] == ["tint","curve_value","alpha_emission","emission_colour"]
    records = []
    row = (float(0) + 0.5) / 256.0
    assert row == 1.0 / 512.0 and struct.unpack("<f", struct.pack("<f", row))[0] == row
    for name,expression,x in samples:
        assert "\t\t" + name + " = " + expression + ";" in CANDIDATE_LOADS
        assert "palette_empty_" + name + " = " + expression.replace("program_v", "empty_program_v") + ";" in VERTEX_BLOCK
        assert "\t\t" + name + " = palette_empty_" + name + ";" in CANDIDATE_LOADS
        assert "varying flat vec4 palette_empty_" + name + ";" in VERTEX_BLOCK
        x = float(x)
        assert struct.unpack("<f", struct.pack("<f", x))[0] == x
        records.append({"name":name,"u":x,"v":row,"lod":0.0,"u_bits":struct.pack("<f",x).hex(),"v_bits":struct.pack("<f",row).hex()})
    assert "material_id == 0 && palette_empty_program_available > 0.5" in CANDIDATE_LOADS
    assert "textureSize(material_program_lut, 0), ivec2(4, 256))" in VERTEX_BLOCK
    assert "VERTEX" not in VERTEX_BLOCK and "UV" not in VERTEX_BLOCK
    return {"schema":"cybersand.completion004.empty-program-source-proof.v1","status":"PASS",
            "base_source":BASE,"base_tree":BASE_TREE,"original_shader_sha256":BASE_SHA,
            "candidate_shader_sha256":sha(current),"original_shader_fully_reconstructed":True,
            "original_current_previous_and_live_float_arithmetic_unchanged":True,
            "all_nonempty_and_unsupported_dimensions_keep_literal_original_reads":True,
            "eligibility":"ANGLE bounded-crossfade variant, exact material_id0 and actual bound program texture4x256",
            "other_backends_keep_original_four_read_branch":True,
            "transport":"Four full vec4 values through flat varyings, sampled anew at each vertex of each draw",
            "no_vertex_position_uv_or_body_transform_changes":True,
            "no_cpu_state_or_cross_draw_cache":True,"samples":records,
            "requires_actual_stage_sampler_precision_and_live_texture_update_qualification":True,
            "renderer_execution":False,"performance_qualified":False,"admission":False}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root",type=Path,default=ROOT)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    report=prove(args.root.resolve())
    report["proof_reader_sha256"]=sha(Path(__file__).read_bytes())
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps({key:report[key] for key in ["status","candidate_shader_sha256","original_shader_fully_reconstructed"]}))


if __name__ == "__main__":
    main()
