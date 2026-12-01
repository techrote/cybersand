#!/usr/bin/env python3
"""Stage an isolated actual-Godot palette A/B project with exact source receipts.

This copies renderer inputs only. It is not a substitute CyberSand build and
cannot establish simulation throughput, native state parity or browser feel.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PALETTE = "godot/shaders/material_palette.gdshader"
DEFAULT_BASELINE = "83f68cca90dc3b221eed54a39c63d74be24ebdf4"


def git(*arguments: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(ROOT), *arguments])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--baseline-ref", default=DEFAULT_BASELINE)
    parser.add_argument("--candidate-shader", type=Path, help="Exact optional candidate source file; defaults to the checkout palette")
    parser.add_argument("--apparatus", choices=("render", "upload"), default="render", help="Separate draw or RG8/RGBA8 texture-upload probe; their source hashes remain independent")
    web = parser.add_mutually_exclusive_group()
    web.add_argument("--web-template", type=Path, help="Pinned Godot 4.7 nothreads release template ZIP")
    web.add_argument("--engine-runtime-dir", type=Path, help="Verified compatibility export whose Godot JS/WASM files can be copied for this isolated PCK")
    args = parser.parse_args()
    target = args.output.resolve()
    if target.exists() and any(target.iterdir()):
        parser.error("output directory must be absent or empty; retained evidence is never overwritten")
    runtime_files = ["index.js", "index.wasm", "index.side.wasm", "index.audio.worklet.js", "index.audio.position.worklet.js"]
    if args.engine_runtime_dir:
        runtime = args.engine_runtime_dir.resolve()
        metadata = json.loads((runtime / "build-info.json").read_text())
        if metadata.get("profile") != "compat" or metadata.get("godot") != "4.7.stable.official.5b4e0cb0f":
            parser.error("this apparatus requires the pinned Godot 4.7 compatibility runtime")
        if any(not (runtime / name).is_file() for name in runtime_files):
            parser.error("incomplete retained Godot JS/WASM runtime")
    if args.web_template and not args.web_template.is_file():
        parser.error("web template is missing")
    baseline_sha = git("rev-parse", "--verify", args.baseline_ref + "^{commit}").decode().strip()
    baseline = git("show", baseline_sha + ":" + PALETTE)
    candidate_path = args.candidate_shader.resolve() if args.candidate_shader else ROOT / PALETTE
    candidate = candidate_path.read_bytes()
    files = {
        "baseline.gdshader.txt": baseline,
        "candidate.gdshader.txt": candidate,
        "tests/web_render_lab.gd": (ROOT / "godot/tests/web_render_lab.gd").read_bytes(),
        "scripts/material_appearance_lut.gd": (ROOT / "godot/scripts/material_appearance_lut.gd").read_bytes(),
        "pack_render_lab.gd": (ROOT / "tools/web/pack_render_lab.gd").read_bytes(),
        ".godot/global_script_class_cache.cfg": b'''list=[{
"base": &"RefCounted",
"class": &"CyberMaterialAppearanceLut",
"icon": "",
"is_abstract": false,
"is_tool": false,
"language": &"GDScript",
"path": "res://scripts/material_appearance_lut.gd"
}]
''',
    }
    main_script = "tests/web_render_lab.gd"
    if args.apparatus == "upload":
        main_script = "tests/web_upload_lab.gd"
        files[main_script] = (ROOT / "godot" / main_script).read_bytes()
    manifest = {
        "schema": "cybersand-render-lab-source-v1",
        "baseline_source": baseline_sha,
        "candidate_checkout_head": git("rev-parse", "HEAD").decode().strip(),
        "candidate_source_kind": "explicit_source_file" if args.candidate_shader else "checkout_file",
        "candidate_local_delta_sha256": None if args.candidate_shader else hashlib.sha256(git("diff", "HEAD", "--", PALETTE)).hexdigest(),
        "candidate_palette_changed_from_baseline": baseline != candidate,
        "apparatus": args.apparatus,
        "main_script": main_script,
        "scope": "Exact isolated renderer or RG8/RGBA8 upload apparatus. The upload entry uses only its own script, not the retained palette/LUT inputs. No whole application/native runtime is built by this helper.",
        "inputs": {name: {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()} for name, data in files.items()},
    }
    for name, data in files.items():
        destination = target / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
    (target / "source-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    (target / "main.tscn").write_text('[gd_scene load_steps=2 format=3]\n\n[ext_resource type="Script" path="res://' + main_script + '" id="1"]\n\n[node name="RenderLab" type="Node"]\nscript = ExtResource("1")\n')
    (target / "project.godot").write_text('''config_version=5

[application]
config/name="CyberSand isolated render lab"
run/main_scene="res://main.tscn"

[display]
window/size/viewport_width=960
window/size/viewport_height=540
window/vsync/vsync_mode=0

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/default_filters/use_nearest_mipmap_filter=false
''')
    custom_template = ""
    if args.web_template:
        template = args.web_template.resolve()
        manifest["web_template"] = {"path": str(template), "sha256": hashlib.sha256(template.read_bytes()).hexdigest()}
        custom_template = 'custom_template/release="' + str(template).replace("\\", "/") + '"\n'
    if args.web_template or args.engine_runtime_dir:
        (target / "export_presets.cfg").write_text('''[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.txt"
export_path="web/index.html"

[preset.0.options]
%s
variant/extensions_support=false
variant/thread_support=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
''' % custom_template)
        (target / "web").mkdir()
    if args.engine_runtime_dir:
        manifest["engine_runtime"] = {
            "donor_application_source": metadata["source_commit"],
            "donor_build_info_sha256": hashlib.sha256((runtime / "build-info.json").read_bytes()).hexdigest(),
            "godot": metadata["godot"],
            "scope": "Only the listed unchanged engine files were reused. No CyberSand native module, Rapier module, product PCK or evaluator acceptance is inherited.",
            "files": {},
        }
        for name in runtime_files:
            shutil.copyfile(runtime / name, target / "web" / name)
            manifest["engine_runtime"]["files"][name] = hashlib.sha256((runtime / name).read_bytes()).hexdigest()
        (target / "web/index.html").write_text('''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>CyberSand isolated renderer lab</title></head>
<body><canvas id="canvas" width="960" height="540"></canvas><script src="index.js"></script><script>
const engine = new Engine({executable:"index",canvasResizePolicy:0,gdextensionLibs:[],args:[]});
window.cybersandRenderLabStartup = {scope:"Isolated renderer; no simulation or product evaluator"};
engine.startGame({canvas:document.getElementById("canvas")}).catch(error => {
  console.error(error);
  window.cybersandRenderLabStartup.error = String(error);
});
</script></body></html>
''')
    (target / "source-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps({"project": str(target), "source_manifest": manifest}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
