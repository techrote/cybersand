#!/usr/bin/env python3
"""Retain actual native fungal landscapes and their reproducible inputs.

This tool converts source-bound native P6 captures without editing their cells.
An overview and time-lapses are labelled derivatives; full pixels remain beside
them. It verifies that repaired Workbench setup wrappers have exactly the same
rectangle geometry used by the native run.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil

from PIL import Image, ImageDraw

SCENES = {
    "fungal-undercity": "Fungal undercity",
    "alien-biosphere": "Alien biosphere",
    "lantern-grotto": "Lantern grotto",
}


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--campaign", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    manifest_path = args.campaign / "megaflora_gallery.inputs.json"
    manifest = json.loads(manifest_path.read_text())
    if sha(args.campaign / "megaflora_gallery") != manifest["binary_sha256"]:
        raise SystemExit("native executable differs from its input manifest")
    args.output.mkdir(parents=True, exist_ok=True)
    overview = Image.new("RGB", (2048, 3 * 1080), (14, 18, 26))
    draw = ImageDraw.Draw(overview)
    receipt = {
        "kind": "actual native World diagnostic renders; separate from application screenshots",
        "source_build": manifest,
        "assembler_sha256": sha(Path(__file__)),
        "native_ticks": 8192,
        "workers": 1,
        "timing_scope": "visual campaigns ran concurrently; recorded timing is not isolated performance",
        "scenes": [],
    }
    for index, (slug, title) in enumerate(SCENES.items()):
        scene_id = "megaflora002-" + slug
        original = args.campaign / "starts" / (scene_id + ".rects")
        repaired = args.campaign / "starts-valid" / (scene_id + ".rects")
        if original.read_bytes() != repaired.read_bytes():
            raise SystemExit(f"setup repair changed native geometry: {scene_id}")
        folder = args.output / slug
        folder.mkdir(exist_ok=True)
        shutil.copy2(repaired, folder / "start.rects")
        shutil.copy2(args.campaign / "starts-valid" / (scene_id + ".json"), folder / "authored-start.json")
        log = args.campaign / (slug + "-8192.txt")
        shutil.copy2(log, folder / "native.txt")
        censuses = [json.loads(line.split(" ", 1)[1]) for line in log.read_text().splitlines()
                    if line.startswith("MEGAFLORA_GALLERY_CENSUS ")]
        result = next(json.loads(line.split(" ", 1)[1]) for line in log.read_text().splitlines()
                      if line.startswith("MEGAFLORA_GALLERY_RESULT "))
        assert censuses[-1]["tick"] == result["ticks"] == 8192
        assert not result["failed"]
        capture_records = []
        frames = []
        for tick in (0, 64, 256, 1024, 8192):
            source = args.campaign / slug / ("tick-000000.ppm" if tick == 0 else f"tick-{tick}.ppm")
            with Image.open(source) as native:
                native.load()
                destination = folder / f"native-tick-{tick}.png"
                native.save(destination, optimize=True)
                with Image.open(destination) as saved:
                    assert saved.mode == native.mode and saved.size == native.size
                    assert saved.tobytes() == native.tobytes()
                capture_records.append({"tick": tick, "input_format": "PPM", "input_sha256": sha(source),
                    "output": destination.name, "png_sha256": sha(destination), "size": list(native.size),
                    "pixels_verified": True})
                frame = Image.new("RGB", (native.width, native.height + 32), (14, 18, 26))
                frame.paste(native, (0, 32))
                ImageDraw.Draw(frame).text((12, 10), f"{title} | actual native growth | tick {tick}", fill="white")
                frames.append(frame)
                if tick == 8192:
                    x = (2048 - native.width) // 2
                    overview.paste(native, (x, index * 1080 + 40))
                    draw.text((12, index * 1080 + 12),
                        f"{title} | {native.width} x {native.height} cells | 8192 native ticks | 1 worker", fill="white")
        animation = folder / "native-growth.gif"
        frames[0].save(animation, save_all=True, append_images=frames[1:],
                       duration=[650, 650, 650, 650, 1800], loop=0)
        receipt["scenes"].append({"id": scene_id, "rectangle_replay_sha256": sha(original),
            "repaired_wrapper_geometry_equal": True, "authored_start_sha256": sha(folder / "authored-start.json"),
            "captures": capture_records, "censuses": censuses, "native_result": result,
            "native_log_sha256": sha(log), "animation": animation.relative_to(args.output).as_posix(),
            "animation_sha256": sha(animation), "animation_note": "actual captured stages; GIF palette quantization"})
    contact = args.output / "fungal-native-landscapes.png"
    overview.save(contact, optimize=True)
    receipt["overview"] = {"output": contact.name, "sha256": sha(contact),
        "sampling": "native 1x; 1024-cell grotto centered; labels outside native image"}
    shutil.copy2(manifest_path, args.output / "native-gallery-inputs.json")
    (args.output / "landscape-provenance.json").write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps({"scenes": len(SCENES), "output": str(args.output)}))


if __name__ == "__main__":
    main()
