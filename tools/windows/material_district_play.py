"""Replay a focused Workbench scene with the portable release executable.

Godot release templates ignore --script. Verify the packaged files and use
an extra bootstrap scene in a disposable copy. Keep the shipping project,
its Profile and the supplied executable unchanged.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

SCENE = """[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://witness.gd" id="1"]
[node name="Witness" type="Node"]
script = ExtResource("1")
"""
DRIVER = """extends Node
func _ready() -> void:
	var test := OS.get_environment("MATERIAL_DISTRICT_WITNESS")
	get_tree().set_script(load("res://tests/test_workbench_"+test+".gd"))
	get_tree().call("_initialize")
	queue_free()
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evaluator", type=Path)
    parser.add_argument("output", type=Path)
    places = {"caldera", "bunker", "tower"}
    editions = {f"{key}-{size}" for key in places for size in ("l", "xl")}
    parser.add_argument("--trial", choices=("edit", "skin", "release", "bypass", "sky"), default="release")
    parser.add_argument("--timing", action="store_true", help="Measure without framebuffer readback during the event")
    parser.add_argument("scenes", nargs="+", choices=["surface_review", "service_district", "assay_hall", "tide_mill", "stock", "stockworks", "kiln", "art_provider", "generated_camera", "gen_adoption", "plant_starts", "local_batch", "gen_authoring", "joint_session", "queue_authoring", "art_layers", *sorted(places | editions)])
    parser.add_argument("--spillway", action="store_true", help="Drive both Saltline spans to the nursery and back")
    parser.add_argument("--kiln-motion", action="store_true", help="Capture regularly spaced frames during kiln firing")
    args = parser.parse_args()
    if args.trial == "sky" and not set(args.scenes) <= editions:
        parser.error("sky requires L or XL starts")
    if args.trial == "bypass" and args.scenes != ["caldera-xl"]:
        parser.error("bypass compares the two relief circuits in caldera-xl")
    if args.timing and not all(scene.startswith(("tower-", "bunker-")) and args.trial in {"skin", "release"} for scene in args.scenes):
        parser.error("timing requires a tower or bunker edition cut")
    manifest = json.loads((args.evaluator/"binding.json").read_text("utf8"))
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        for name, expected in manifest["files"].items():
            if not name.startswith("player/godot/"):
                continue
            file = (root/name).resolve()
            if not file.is_relative_to(root):
                raise ValueError(name)
            file.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(args.evaluator/name, file)
            if hashlib.sha256(file.read_bytes()).hexdigest() != expected:
                raise ValueError(f"File changed since packaging: {name}")
        game = root/"player/godot"
        for filename, data in {"witness.tscn": SCENE, "witness.gd": DRIVER,
                               "override.cfg": '[application]\nrun/main_scene="res://witness.tscn"\n'}.items():
            with (game/filename).open("x", encoding="utf8") as stream:
                stream.write(data)
        for scene in args.scenes:
            target = output/scene
            target.mkdir()
            env = {k: v for k, v in os.environ.items() if not k.startswith("CYBERSAND_")}
            profile = root/scene
            profile.mkdir()
            env.update(APPDATA=str(profile), LOCALAPPDATA=str(profile), MATERIAL_DISTRICT_WITNESS=scene,
                       CYBERSAND_MATERIAL_PUBLICATION="blit", CYBERSAND_SOURCE_REVISION=manifest["source"],
                       CYBERSAND_PIXELBOATS_OUTPUT=str(target))
            flags = ["--panorama"] if scene in {"tide_mill", "stockworks", "kiln"} else []
            if scene in editions:
                env.update(MATERIAL_DISTRICT_WITNESS="far_bitmap" if args.trial == "sky" else "site_editions", CYBERSAND_FLAGSHIP=scene,
                           CYBERSAND_PRODUCTION_CAPTURE=str(target), EDITION_TRIAL=args.trial,
                           EDITION_TIMING="1" if args.timing else "0")
            if scene in places:
                env.update(MATERIAL_DISTRICT_WITNESS="flagship_events", CYBERSAND_FLAGSHIP=scene,
                           CYBERSAND_PRODUCTION_CAPTURE=str(target))
            if scene in {"gen_adoption", "art_provider", "generated_camera", "joint_session", "queue_authoring", "art_layers"}:
                flags.append("--desk")
            if scene == "kiln" and args.kiln_motion:
                env["CYBERSAND_KILN_MOTION"] = "1"
            if scene == "service_district" and args.spillway:
                flags.append("--spillway")
            run = subprocess.run([game/"Workbench.exe", "--log-file", target/"run.log", "--windowed",
                                  "--resolution", "1440x900", "--audio-driver", "Dummy", "--",
                                  "--pilot-by-instance", "--lighting", *flags], cwd=game, env=env, timeout=600)
            run.check_returncode()
            report = json.loads((target/"lifetime.json").read_text("utf8"))
            if (report["revision"] != manifest["source"] or report["native"] != manifest["native"]
                    or report["failures"] or "Forward+" not in (target/"run.log").read_text("utf8")):
                raise ValueError(f"Inspect {target}")
            print(scene, report["checks"], report["revision"], flush=True)


if __name__ == "__main__":
    main()
