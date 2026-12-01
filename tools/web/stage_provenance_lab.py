#!/usr/bin/env python3
"""Stage a source-bound selector provenance microbenchmark without a World.

The measured operation is the real GDScript provenance method. An unchanged
engine may come from a retained compatibility export; no product PCK or native
module is inherited. Class declarations alone are removed from the two staged
selector copies so both exact algorithms can execute in one process.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SELECTOR = "godot/scripts/palette_shader_selector.gd"
SHADER = "godot/shaders/material_palette.gdshader"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--baseline-ref", default="83f68cca90dc3b221eed54a39c63d74be24ebdf4")
    parser.add_argument("--candidate-selector", type=Path, default=ROOT / SELECTOR)
    parser.add_argument("--engine-runtime-dir", type=Path)
    args = parser.parse_args()
    target = args.output.resolve()
    if target.exists() and any(target.iterdir()):
        parser.error("output must be absent or empty; evidence cannot be overwritten")
    source = git("rev-parse", "--verify", args.baseline_ref + "^{commit}").decode().strip()
    baseline = git("show", source + ":" + SELECTOR)
    candidate = args.candidate_selector.resolve().read_bytes()
    declaration = b"class_name CyberPaletteShader\n"
    if not all(data.startswith(declaration) and data.count(declaration) == 1 for data in [baseline, candidate]):
        parser.error("selectors must have their expected single class declaration")
    files = {
        "baseline_selector.gd": baseline.removeprefix(declaration),
        "candidate_selector.gd": candidate.removeprefix(declaration),
        "shaders/material_palette.gdshader": (ROOT / SHADER).read_bytes(),
        "probe.gd": (ROOT / "godot/tests/web_provenance_lab.gd").read_bytes(),
        "pack.gd": (ROOT / "tools/web/pack_provenance_lab.gd").read_bytes(),
        # Godot's packed runtime requests this file even with no global classes.
        ".godot/global_script_class_cache.cfg": b"list=[]\n",
        "project.godot": b'''config_version=5
[application]
config/name="CyberSand isolated provenance lab"
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=128
window/size/viewport_height=128
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
''',
        "main.tscn": b'''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://probe.gd" id="1"]
[node name="ProvenanceLab" type="Node"]
script=ExtResource("1")
''',
    }
    manifest = {
        "schema": "cybersand-provenance-lab-source-v1",
        "baseline_commit": source,
        "candidate_checkout_head": git("rev-parse", "HEAD").decode().strip(),
        "original_selector_inputs": {
            "baseline": {"sha256": digest(baseline), "bytes": len(baseline)},
            "candidate": {"sha256": digest(candidate), "bytes": len(candidate)},
        },
        "selector_adaptation": "Remove exactly the first class_name declaration; no algorithm edit in staging",
        "scope": "Isolated GDScript provenance API cost and exact dictionary equality. No World, Rapier, rendering throughput or whole-application result.",
        "inputs": {name: {"sha256": digest(data), "bytes": len(data)} for name, data in files.items()},
    }
    for name, data in files.items():
        destination = target / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
    if args.engine_runtime_dir:
        runtime = args.engine_runtime_dir.resolve()
        metadata = json.loads((runtime / "build-info.json").read_text())
        if metadata.get("profile") != "compat" or metadata.get("godot") != "4.7.stable.official.5b4e0cb0f":
            parser.error("requires the pinned Godot 4.7 compatibility engine")
        engine_files = ["index.js", "index.wasm", "index.side.wasm", "index.audio.worklet.js", "index.audio.position.worklet.js"]
        if any(not (runtime / name).is_file() for name in engine_files):
            parser.error("incomplete retained engine")
        web = target / "web"
        web.mkdir()
        engine = {"donor_application_source": metadata["source_commit"], "godot": metadata["godot"],
                  "build_info_sha256": digest((runtime / "build-info.json").read_bytes()), "files": {}}
        for name in engine_files:
            shutil.copyfile(runtime / name, web / name)
            engine["files"][name] = digest((web / name).read_bytes())
        manifest["engine_runtime"] = engine
        (web / "index.html").write_text('''<!doctype html><meta charset="utf-8">
<title>CyberSand isolated provenance lab</title><canvas id="canvas" width="128" height="128"></canvas>
<script src="index.js"></script><script>
const engine=new Engine({executable:"index",canvasResizePolicy:0,gdextensionLibs:[],args:[]});
window.cybersandProvenanceLabStartup={scope:"Isolated provenance API; no product simulation"};
engine.startGame({canvas:document.getElementById("canvas")}).catch(error=>{
  console.error(error);window.cybersandProvenanceLabStartup.error=String(error);
});
</script>
''')
    (target / "source-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps({"project": str(target), "baseline_commit": source,
                      "inputs": manifest["original_selector_inputs"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
