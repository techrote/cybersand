#!/usr/bin/env python3
"""Render deterministic individual variation through the actual native World.

Each 2048x1024 experiment contains eight ordinary seeds in identical finite
soil. Only their spatial coordinates differ. This script authors no finished
tissue and uses the source-bound native gallery executable for every tick.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from PIL import Image, ImageDraw

FAMILIES = {181: "Tower Fungus", 183: "Prism Flora", 185: "Lantern Bloom", 195: "Puffball Colony"}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--probe", type=Path, required=True)
    ap.add_argument("--manifest", type=Path, required=True)
    ap.add_argument("--output", type=Path, required=True)
    ap.add_argument("--ticks", type=int, default=4096)
    args = ap.parse_args()
    if not 1 <= args.ticks <= 100000:
        ap.error("ticks must be within the native probe's finite campaign bound")
    manifest = json.loads(args.manifest.read_text())
    if digest(args.probe) != manifest["binary_sha256"]:
        raise SystemExit("native probe does not match its source manifest")
    args.output.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGB", (2048, 4*512), (14,18,26))
    draw = ImageDraw.Draw(atlas)
    provenance = {"kind":"actual native World growth; no evolved tissue authored",
        "source_build":manifest,"world":[2048,1024],"ticks":args.ticks,
        "workers":1,"soil":[1,880,2046,64],"seed_positions":[[128+256*i,879] for i in range(8)],
        "atlas_crop":[0,424,2048,904],"experiments":[]}
    for index,(mid,name) in enumerate(FAMILIES.items()):
        folder = args.output/str(mid)
        folder.mkdir(exist_ok=True)
        rows = [[0,0,2048,1,1],[0,1023,2048,1,1],[0,0,1,1024,1],
            [2047,0,1,1024,1],[1,880,2046,64,56],[1,944,2046,1,1]]
        rows += [[128+256*i,879,1,1,mid] for i in range(8)]
        recipe = folder/"start.rects"
        recipe.write_text(f"2048 1024 {len(rows)}\n"+
            "".join(" ".join(map(str,row))+"\n" for row in rows))
        log = folder/"native.log"
        with log.open("w") as output:
            subprocess.run([str(args.probe.resolve()),str(recipe.resolve()),str(args.ticks),
                str((folder/"captures").resolve()),"1"],stdout=output,stderr=subprocess.STDOUT,check=True)
        source = folder/"captures"/f"tick-{args.ticks}.ppm"
        native = Image.open(source).convert("RGB")
        destination = args.output/f"fungal-variation-{mid}-tick{args.ticks}.png"
        native.save(destination,optimize=True)
        atlas.paste(native.crop((0,424,2048,904)),(0,index*512+32))
        draw.text((12,index*512+10),f"{name} | eight ordinary seeds | {args.ticks} native ticks | same finite habitat",fill="white")
        census = [json.loads(line.split(" ",1)[1]) for line in log.read_text().splitlines()
            if line.startswith("MEGAFLORA_GALLERY_CENSUS ")]
        result = next(json.loads(line.split(" ",1)[1]) for line in log.read_text().splitlines()
            if line.startswith("MEGAFLORA_GALLERY_RESULT "))
        provenance["experiments"].append({"id":mid,"name":name,"recipe_sha256":digest(recipe),
            "capture_sha256":digest(source),"image":destination.name,"png_sha256":digest(destination),
            "final_census":census[-1],"native_result":result})
        print(f"{name}: {census[-1]['species'][mid-167]} living cells; last tick visits {census[-1]['last_tick_visits']}",flush=True)
    contact = args.output/"fungal-individual-variation.png"
    atlas.save(contact,optimize=True)
    provenance["atlas_sha256"] = digest(contact)
    (args.output/"variation-provenance.json").write_text(json.dumps(provenance,indent=2)+"\n")


if __name__ == "__main__":
    main()
