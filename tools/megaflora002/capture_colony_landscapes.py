#!/usr/bin/env python3
"""Capture actual native seed habitats with source, Water and pixel provenance.

Concurrent development timings do not replace controlled performance gates.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from PIL import Image

HABITATS = [("understory", "megaflora002-prehistoric-understory", 16384),
            ("cloister", "megaflora002-overgrown-cloister", 8192),
            ("wetland", "megaflora002-wetland-mosaic", 8192),
            ("shoreline", "megaflora002-shoreline-kelp", 8192)]
VARIANTS = [(n, n, 8192 if n == "epiphyte" else 4096)
            for n in ("bracken", "bamboo", "lily", "epiphyte")]

def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    for name in ("gallery", "inputs", "recipes", "output"):
        ap.add_argument("--" + name, type=Path, required=True)
    ap.add_argument("--kind", choices=("habitats", "variants"), default="habitats")
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--only", help="capture one named diagnostic or habitat without changing its recipe")
    args = ap.parse_args()
    manifest = json.loads(args.inputs.read_text())
    if digest(args.gallery) != manifest["binary_sha256"]:
        raise SystemExit("native binary does not match source manifest")
    args.output.mkdir(parents=True, exist_ok=True)
    frozen = (args.output / "probe").resolve()
    shutil.copy2(args.gallery, frozen)
    shutil.copy2(args.inputs, args.output / "source-inputs.json")
    ledger = {"scope": "actual native World; not Workbench or physical Windows acceptance",
              "source_input_key": manifest["input_key"], "binary_sha256": manifest["binary_sha256"],
              "timing_scope": "concurrent development run; not controlled performance qualification", "cases": []}
    cases = HABITATS if args.kind == "habitats" else VARIANTS
    if args.only:
        cases = [case for case in cases if case[0] == args.only]
        if not cases:
            raise SystemExit("unknown capture identity: " + args.only)
    for slug, scene, ticks in cases:
        out = args.output / slug
        out.mkdir(parents=True, exist_ok=True)
        recipe = out / "authored.rects"
        shutil.copy2(args.recipes / (scene + ".rects"), recipe)
        log = out / "native-capture.txt"
        with log.open("w") as stream:
            subprocess.run([str(frozen), str(recipe), str(ticks), str(out), str(args.workers)],
                           stdout=stream, stderr=subprocess.STDOUT, check=True)
        census, execution = [], None
        for line in log.read_text().splitlines():
            if line.startswith("MEGAFLORA_GALLERY_CENSUS "):
                census.append(json.loads(line.split(" ", 1)[1]))
            elif line.startswith("MEGAFLORA_GALLERY_RESULT "):
                execution = json.loads(line.split(" ", 1)[1])
        if not census or not execution or execution["failed"]:
            raise SystemExit("incomplete native evidence: " + str(log))
        if census[0]["water_quantity"] != census[-1]["water_quantity"]:
            raise SystemExit("finite Water mismatch: " + str(log))
        captures = []
        for ppm in sorted(out.glob("tick-*.ppm")):
            original_hash = digest(ppm)
            rgb = Image.open(ppm).convert("RGB")
            png = ppm.with_suffix(".png")
            rgb.save(png, optimize=True)
            restored = Image.open(png).convert("RGB")
            if restored.size != rgb.size or restored.tobytes() != rgb.tobytes():
                raise SystemExit("native pixel conversion mismatch: " + str(ppm))
            captures.append({"image": str(png.relative_to(args.output)), "tick": int(ppm.stem.split("-")[1]),
                             "original_ppm_sha256": original_hash, "png_sha256": digest(png),
                             "rgb_sha256": hashlib.sha256(rgb.tobytes()).hexdigest()})
            ppm.unlink()
        extent = list(map(int, recipe.read_text().splitlines()[0].split()))
        ledger["cases"].append({"id": scene, "slug": slug, "canvas": extent[:2], "rectangles": extent[2],
            "recipe_sha256": digest(recipe), "ticks": ticks, "water_conserved": True,
            "census": census, "execution": execution, "captures": captures})
        (args.output / "ledger.json").write_text(json.dumps(ledger, indent=2) + "\n")
        print(slug, "captured; cells", sum(census[-1]["species"]),
              "final visits", census[-1]["last_tick_visits"], flush=True)

if __name__ == "__main__":
    main()
