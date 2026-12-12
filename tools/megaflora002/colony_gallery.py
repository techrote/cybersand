#!/usr/bin/env python3
"""Retain exact native colony pixels, labelled comparisons and provenance.

This converts existing World::copy_rgba PPM captures. It never draws vegetation,
simulates substitute plants, recolors tissue, or claims Godot screenshots.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


BASELINE = "19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d"
COMPARISONS = [
    ("grass", "Meadow Grass", "ground-173", 1280),
    ("bramble", "Bramble Shrub", "ground-175", 1280),
    ("moss", "Carpet Moss", "ground-177", 1280),
    ("reed", "Marsh Reed", "wet-reed", 1024),
    ("vine", "Climbing Vine", "vine-before-cut", 1024),
    ("floating-fern", "Floating Fern", "wet-fern", 512),
    ("kelp", "Giant Kelp / finite streams", "kelp-waterfall-mature", 2048),
]
NEW_FORMS = [
    ("bracken", "Fern Bracken", "fern-bracken-3072", 3072),
    ("bamboo", "Bamboo Reed", "bamboo-reed-3072", 3072),
    ("lily", "Water Lily", "water-lily-2048", 2048),
    ("epiphyte", "Hanging Epiphyte / finite humus", "epiphyte-humus-3072", 3072),
]


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def font(size: int):
    for name in ("DejaVuSans.ttf", "LiberationSans-Regular.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--predecessor", type=Path, required=True)
    ap.add_argument("--successor", type=Path, required=True)
    ap.add_argument("--output", type=Path, required=True)
    ap.add_argument("--compaction-receipt", type=Path, action="append", default=[],
                    help="verified lossless PPM-to-PNG receipt; repeat for multiple source folders")
    args = ap.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    manifest_path = args.successor / "source-inputs.json"
    manifest = json.loads(manifest_path.read_text())
    binary = args.successor / "probe"
    if digest(binary) != manifest["binary_sha256"]:
        raise SystemExit("successor binary does not match its recorded source manifest")
    records = []
    receipt_rows = []
    receipt_records = []
    for path in args.compaction_receipt:
        body = json.loads(path.read_text())
        rows = body if isinstance(body, list) else body.get("verified_lossless", [])
        receipt_hash = digest(path)
        name = "compaction-" + receipt_hash[:12] + ".json"
        (args.output / name).write_bytes(path.read_bytes())
        receipt_records.append({"file": name, "sha256": receipt_hash})
        receipt_rows.extend((row, name) for row in rows)

    def load_capture(folder: Path, name: str):
        source = folder / (name + ".ppm")
        if source.is_file():
            return Image.open(source).convert("RGB"), {
                "capture": source.name, "capture_format": "PPM",
                "capture_sha256": digest(source), "original_ppm_sha256": digest(source),
                "pixel_transform": "lossless RGB PPM to PNG"}
        source = folder / (name + ".png")
        if not source.is_file():
            raise SystemExit("missing native capture: " + str(source))
        image = Image.open(source).convert("RGB")
        png_hash = digest(source)
        rgb_hash = hashlib.sha256(image.tobytes()).hexdigest()
        for row, receipt in receipt_rows:
            retained = row.get("retained", row.get("png", ""))
            original = row.get("original_sha256", row.get("ppm_sha256"))
            pixels = row.get("pixel_sha256", row.get("rgb_sha256"))
            if Path(retained).name != source.name or row.get("png_sha256") != png_hash:
                continue
            if not original or pixels != rgb_hash:
                raise SystemExit("invalid native pixel receipt: " + str(source))
            return image, {"capture": source.name, "capture_format": "PNG",
                "capture_sha256": png_hash, "original_ppm_sha256": original,
                "lossless_compaction_receipt": receipt,
                "pixel_transform": "verified lossless PNG retained; original PPM hash preserved"}
        raise SystemExit("PNG fallback requires a matching --compaction-receipt: " + str(source))

    def retain(folder: Path, source_name: str, output_name: str, ticks: int,
               authority: str) -> Image.Image:
        image, origin = load_capture(folder, source_name)
        destination = args.output / (output_name + ".png")
        image.save(destination, optimize=True)
        records.append({**origin, "image": destination.name, "png_sha256": digest(destination),
                        "width": image.width, "height": image.height, "ticks": ticks,
                        "source": authority, "projection": "native World::copy_rgba"})
        return image

    contact = Image.new("RGB", (1536, 1048), (16, 20, 25))
    draw = ImageDraw.Draw(contact)
    draw.text((12, 10), "MEGAFLORA colonies | native predecessor comparisons and separate maturity / regrowth controls",
              font=font(20), fill="white")
    for index, (slug, title, source, ticks) in enumerate(COMPARISONS):
        column, row = index % 3, index // 3
        x, y = column * 512, 52 + row * 332
        draw.text((x + 8, y), title, font=font(17), fill=(218, 235, 218))
        for side, folder, label, authority in (
            (0, args.predecessor, "Predecessor", BASELINE),
            (1, args.successor, "Successor", manifest["input_key"]),
        ):
            native = retain(folder, source, label.lower() + "-" + slug, ticks, authority)
            draw.text((x + side * 256 + 8, y + 25), f"{label} / {ticks} ticks",
                      font=font(12), fill=(184, 194, 204))
            fitted = native.resize((256, 256), Image.Resampling.NEAREST)
            contact.paste(fitted, (x + side * 256, y + 47))
    extras = [
        ("Vine maturation / successor only", [
            ("vine-before-cut", "vine-early", "Early canopy / 1024 ticks", 1024),
            ("vine-mature-8192", "vine-mature", "Mature canopy / 8192 ticks", 8192),
        ]),
        ("Clipped grass / equal finite food", [
            ("grass-recovered", "grass-recovered", "Roots retained / +512 ticks", 1024),
            ("grass-roots-erased", "grass-erased", "All roots erased / +512 ticks", 1024),
        ]),
    ]
    for column, (title, panes) in enumerate(extras, start=1):
        x, y = column * 512, 52 + 2 * 332
        draw.text((x + 8, y), title, font=font(16), fill=(218, 235, 218))
        for side, (source, slug, label, ticks) in enumerate(panes):
            native = retain(args.successor, source, "successor-" + slug, ticks,
                            manifest["input_key"])
            draw.text((x + side * 256 + 8, y + 25), label,
                      font=font(12), fill=(184, 194, 204))
            contact.paste(native, (x + side * 256, y + 47))
    contact.save(args.output / "native-colony-comparison.png", optimize=True)

    atlas = Image.new("RGB", (1024, 1152), (16, 20, 25))
    draw = ImageDraw.Draw(atlas)
    draw.text((12, 10), "New landscape families | full native frames | seed-grown, finite resources",
              font=font(19), fill="white")
    for index, (slug, title, source, ticks) in enumerate(NEW_FORMS):
        native = retain(args.successor, source, "successor-" + slug, ticks, manifest["input_key"])
        x, y = (index % 2) * 512, 52 + (index // 2) * 550
        draw.text((x + 8, y), f"{title} / {ticks} ticks", font=font(15), fill=(218, 235, 218))
        atlas.paste(native, (x, y + 28))
    atlas.save(args.output / "native-new-colonies.png", optimize=True)

    for slug, source in (("bracken", "fern-bracken"), ("bamboo", "bamboo-reed")):
        frames = []
        for tick in (0, 128, 512, 3072):
            frame = retain(args.successor, f"{source}-{'start' if tick == 0 else tick}",
                           f"successor-{slug}-tick-{tick}", tick, manifest["input_key"])
            annotated = Image.new("RGB", (frame.width, frame.height + 30), (16, 20, 25))
            ImageDraw.Draw(annotated).text((8, 7), f"{source} | native tick {tick}",
                                          font=font(14), fill="white")
            annotated.paste(frame, (0, 30))
            frames.append(annotated)
        frames[0].save(args.output / f"native-{slug}-growth.gif", save_all=True,
                       append_images=frames[1:], duration=[450, 650, 800, 1800], loop=0,
                       optimize=False, disposal=2)

    for source_name, destination_name in (("full.log", "native-qualification.txt"),
                                          ("source-inputs.json", "source-inputs.json")):
        (args.output / destination_name).write_bytes((args.successor / source_name).read_bytes())
    provenance = {"scope": "development capture; source-keyed native evidence, not final clean-source acceptance",
                  "predecessor_commit": BASELINE,
                  "successor_input_key": manifest["input_key"],
                  "successor_binary_sha256": manifest["binary_sha256"],
                  "comparison": "unchanged original seven fixture geometries and seed/resource placements",
                  "contact_sheet_transform": "nearest-neighbor preview; all full native RGB frames retained separately",
                  "animations": "four actual captured stages with tick labels; GIF palette is a display derivative",
                  "lossless_compaction_receipts": receipt_records,
                  "derived_artifacts": [{"file": name, "sha256": digest(args.output / name)}
                    for name in ("native-colony-comparison.png", "native-new-colonies.png",
                                 "native-bracken-growth.gif", "native-bamboo-growth.gif")],
                  "records": records}
    (args.output / "provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")
    print(args.output / "native-colony-comparison.png")


if __name__ == "__main__":
    main()
