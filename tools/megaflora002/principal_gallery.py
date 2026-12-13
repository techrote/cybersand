#!/usr/bin/env python3
"""Retain verified native principal habitats and declared contact-sheet views."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil

from PIL import Image, ImageDraw, ImageFont


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def font(size: int):
    try:
        return ImageFont.truetype("DejaVuSans.ttf", size)
    except OSError:
        return ImageFont.load_default()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("captures", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--recipes", type=Path, required=True)
    args = ap.parse_args()
    ledger = json.loads((args.captures / "ledger.json").read_text())
    source = json.loads((args.captures / "source-inputs.json").read_text())
    if source["input_key"] != ledger["source_input_key"]:
        raise SystemExit("capture source key mismatch")
    if source["binary_sha256"] != ledger["binary_sha256"]:
        raise SystemExit("capture binary identity mismatch")
    expected = {"megatransect": ([8192, 1024], 16384), "recovery": ([1024, 512], 8192)}
    if {r["slug"] for r in ledger["cases"]} != set(expected):
        raise SystemExit("incomplete principal capture pair")
    retained, finals, checks = {}, {}, 0
    args.output.mkdir(parents=True, exist_ok=True)

    def retain(src: Path, rel: Path | str) -> None:
        target = args.output / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, target)
        if digest(src) != digest(target):
            raise SystemExit("retention byte mismatch: " + str(rel))
        retained[str(rel)] = digest(target)

    retain(args.captures / "ledger.json", "ledger.json")
    retain(args.captures / "source-inputs.json", "source-inputs.json")
    for row in ledger["cases"]:
        slug = row["slug"]
        canvas, ticks = expected[slug]
        assert row["canvas"] == canvas and row["ticks"] == ticks
        assert row["execution"]["ticks"] == ticks and not row["execution"]["failed"]
        assert row["execution"]["configured_workers"] == 4
        assert row["execution"]["observed_workers"] == 4
        assert row["census"][0]["tick"] == 0 and row["census"][-1]["tick"] == ticks
        assert all(c["water_quantity"] == row["census"][0]["water_quantity"] for c in row["census"])
        checks += 6 + len(row["census"])
        recipe = args.captures / slug / "authored.rects"
        assert digest(recipe) == row["recipe_sha256"]
        assert recipe.read_bytes() == (args.recipes / (row["id"] + ".rects")).read_bytes()
        checks += 2
        authored_path = args.recipes / (row["id"] + ".json")
        authored = json.loads(authored_path.read_text())
        normalized = [list(map(int, line.split())) for line in recipe.read_text().splitlines()]
        assert authored["extent"] == canvas
        assert normalized[0] == canvas + [len(authored["edits"])]
        assert normalized[1:] == authored["edits"]
        checks += 3
        pixel_receipt = json.loads((args.captures / slug / "pixel-consolidation.json").read_text())
        assert {r["image"]: r for r in pixel_receipt} == {r["image"]: r for r in row["captures"]}
        checks += 1
        retain(recipe, Path(slug) / "authored.rects")
        retain(authored_path, Path(slug) / "authored-start.json")
        for name in ("native-capture.txt", "pixel-consolidation.json"):
            retain(args.captures / slug / name, Path(slug) / name)
        for capture in row["captures"]:
            image = args.captures / capture["image"]
            assert digest(image) == capture["png_sha256"]
            with Image.open(image) as frame:
                assert list(frame.size) == canvas
                assert hashlib.sha256(frame.convert("RGB").tobytes()).hexdigest() == capture["rgb_sha256"]
            assert len(capture["original_ppm_sha256"]) == 64
            checks += 4
            retain(image, capture["image"])
            if capture["tick"] == ticks:
                finals[slug] = args.output / capture["image"]

    title, small = font(24), font(16)
    ink, muted, background = (233, 241, 248), (170, 187, 202), (16, 22, 29)
    transforms = []

    def place(canvas: Image.Image, source_path: Path, crop: tuple, destination: tuple) -> None:
        with Image.open(source_path) as source_image:
            frame = source_image.convert("RGB").crop(crop)
        x, y, width, height = destination
        canvas.paste(frame.resize((width, height), Image.Resampling.NEAREST), (x, y))
        transforms.append({"sheet": current_sheet, "source": str(source_path.relative_to(args.output)),
                           "source_sha256": digest(source_path), "crop_xyxy": list(crop),
                           "destination_xywh": list(destination), "resampling": "nearest-neighbor"})

    current_sheet = "overview.png"
    canvas = Image.new("RGB", (2080, 1008), background)
    draw = ImageDraw.Draw(canvas)
    draw.text((16, 12), "MEGAFLORA-002 | Principal seed habitats | actual native World", font=title, fill=ink)
    draw.text((16, 48), "Megatransect: full 8192 x 1024 frame at 25%; recovery nursery: full 1024 x 512 frame at 100%.", font=small, fill=muted)
    draw.text((16, 84), "Botanical megatransect | 16,384 semantic ticks | eight authored habitat regions", font=small, fill=ink)
    place(canvas, finals["megatransect"], (0, 0, 8192, 1024), (16, 112, 2048, 256))
    draw.text((16, 396), "Recovery nursery | 8,192 semantic ticks | baseline establishment; no damage was injected during this capture", font=small, fill=ink)
    place(canvas, finals["recovery"], (0, 0, 1024, 512), (16, 424, 1024, 512))
    for index, row in enumerate(ledger["cases"]):
        first, last = row["census"][0], row["census"][-1]
        y = 444 + index * 224
        draw.text((1080, y), "Megatransect" if row["slug"] == "megatransect" else "Recovery nursery", font=title, fill=ink)
        lines = [f"Botanical cells: {sum(first['species']):,} seeds to {sum(last['species']):,}",
                 f"Water quantity: {first['water_quantity']:,} at every captured checkpoint",
                 f"Final native visits / active blocks: {last['last_tick_visits']:,} / {last['active_blocks']:,}",
                 f"Final-quarter visited cells: {row['execution']['late_visited_cells']:,}",
                 f"Owned storage estimate: {last['owned_storage_estimate_bytes']:,} bytes (not RSS)"]
        for line_index, line in enumerate(lines):
            draw.text((1080, y + 40 + line_index * 26), line, font=small, fill=muted)
    draw.text((16, 958), "Four native workers. Exact original frames, finite Water census, recipes and source hashes accompany this sheet.", font=small, fill=muted)
    canvas.save(args.output / current_sheet, optimize=True)

    current_sheet = "megatransect-regions.png"
    canvas = Image.new("RGB", (2080, 1192), background)
    draw = ImageDraw.Draw(canvas)
    draw.text((16, 12), "Botanical megatransect | eight contiguous 1024-cell views", font=title, fill=ink)
    draw.text((16, 48), "16,384 ticks; each complete 1024 x 1024 region is shown at 50% with nearest-neighbor reduction. No painted mature vegetation.", font=small, fill=muted)
    labels = ("Giant trees", "Spreading and pendant crowns", "Temperate trees", "Prehistoric understory",
              "Wetland", "Fungal ledges", "Exotic garden", "Overgrown conservatory")
    for index, label in enumerate(labels):
        x, y = 16 + (index % 4) * 516, 86 + (index // 4) * 548
        draw.text((x, y), f"{index + 1}. {label}", font=small, fill=ink)
        place(canvas, finals["megatransect"], (index * 1024, 0, (index + 1) * 1024, 1024), (x, y + 24, 512, 512))
    canvas.save(args.output / current_sheet, optimize=True)
    receipt = {"scope": ledger["scope"], "timing_scope": ledger["timing_scope"],
               "source_input_key": source["input_key"], "binary_sha256": source["binary_sha256"],
               "status": "passed", "checks": checks, "retained_sha256": retained,
               "contact_sheets": {name: digest(args.output / name) for name in ("overview.png", "megatransect-regions.png")},
               "transforms": transforms}
    (args.output / "retention.json").write_text(json.dumps(receipt, indent=2) + "\n")
    print(f"principal gallery retained: {checks} checks, {len(retained)} byte-identical evidence files")


if __name__ == "__main__":
    main()
