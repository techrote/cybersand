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
PRINCIPAL = [("megatransect", "megaflora002-megatransect", 16384),
             ("recovery", "megaflora002-recovery-nursery", 8192)]

def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def consolidate(out: Path, root: Path, captures: list, *, complete: bool) -> None:
    """Retain exact native RGB pixels before removing a complete P6 intermediate."""
    for ppm in sorted(out.glob("tick-*.ppm")):
        if not complete:
            with ppm.open("rb") as stream:
                magic, dimensions, maximum = stream.readline(), stream.readline(), stream.readline()
                header_size = stream.tell()
            if magic != b"P6\n" or maximum != b"255\n":
                continue
            width, height = map(int, dimensions.split())
            if ppm.stat().st_size != header_size + width * height * 3:
                continue
        original_hash = digest(ppm)
        with Image.open(ppm) as source:
            rgb = source.convert("RGB")
        png = ppm.with_suffix(".png")
        rgb.save(png, optimize=True)
        with Image.open(png) as source:
            restored = source.convert("RGB")
        if restored.size != rgb.size or restored.tobytes() != rgb.tobytes():
            raise SystemExit("native pixel conversion mismatch: " + str(ppm))
        record = {"image": str(png.relative_to(root)), "tick": int(ppm.stem.split("-")[1]),
                  "original_ppm_sha256": original_hash, "png_sha256": digest(png),
                  "rgb_sha256": hashlib.sha256(rgb.tobytes()).hexdigest()}
        if not any(row["image"] == record["image"] for row in captures):
            captures.append(record)
        # Preserve the original hash even if a later runtime check refuses the run.
        (out / "pixel-consolidation.json").write_text(json.dumps(captures, indent=2) + "\n")
        try:
            ppm.unlink()
        except PermissionError:
            if complete:
                raise
            # A Windows writer may still own its completed output handle.

def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    for name in ("gallery", "inputs", "recipes", "output"):
        ap.add_argument("--" + name, type=Path, required=True)
    ap.add_argument("--kind", choices=("habitats", "variants", "principal"), default="habitats")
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
    cases = {"habitats": HABITATS, "variants": VARIANTS, "principal": PRINCIPAL}[args.kind]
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
        captures = []
        with log.open("w") as stream:
            command = [str(frozen), str(recipe), str(ticks), str(out), str(args.workers)]
            if args.kind == "principal":
                with subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT) as process:
                    while True:
                        try:
                            code = process.wait(timeout=1)
                            break
                        except subprocess.TimeoutExpired:
                            consolidate(out, args.output, captures, complete=False)
                    consolidate(out, args.output, captures, complete=True)
                    if code:
                        raise subprocess.CalledProcessError(code, command)
            else:
                subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, check=True)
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
        consolidate(out, args.output, captures, complete=True)
        captures.sort(key=lambda row: row["tick"])
        extent = list(map(int, recipe.read_text().splitlines()[0].split()))
        ledger["cases"].append({"id": scene, "slug": slug, "canvas": extent[:2], "rectangles": extent[2],
            "recipe_sha256": digest(recipe), "ticks": ticks, "water_conserved": True,
            "census": census, "execution": execution, "captures": captures})
        (args.output / "ledger.json").write_text(json.dumps(ledger, indent=2) + "\n")
        print(slug, "captured; cells", sum(census[-1]["species"]),
              "final visits", census[-1]["last_tick_visits"], flush=True)

if __name__ == "__main__":
    main()
