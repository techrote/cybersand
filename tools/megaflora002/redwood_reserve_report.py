#!/usr/bin/env python3
"""Retain actual finite-reserve native evidence; no simulation pixels are invented."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[2]
ROLES = ["anchor", "root", "stem", "branch", "twig", "foliage", "dead", "dormant"]


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def font(size: int) -> ImageFont.ImageFont:
    path = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf")
    return ImageFont.truetype(str(path), size) if path.exists() else ImageFont.load_default()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source, output = args.input.resolve(), args.output.resolve()
    authoring = json.loads((source / "authoring.json").read_text())
    inputs = json.loads((source / "experiment-inputs.json").read_text())
    compact = json.loads((source / "lossless-compaction.json").read_text())
    require(authoring["ok"] and authoring["checks"] == 19, "actual native-policy authoring gate")
    require(authoring["nano_feed_cells"] == 4660 and authoring["additional_initial_potential"] == 633760,
            "exact deliberately unequal resource budget")
    require(len(authoring["redwood_seeds"]) == 8 and authoring["extent"] == [2048, 1024],
            "exact original seed geometry and extent")
    require(not authoring["terrain_geometry_changed"] and not authoring["free_emitters"],
            "no free emitters or changed occupied terrain geometry")
    require(digest(source / "probe") == inputs["probe_sha256"], "captured executable identity")
    require(digest(ROOT / inputs["build_inputs"]["target"]) == inputs["build_inputs"]["target_sha256"],
            "captured probe source identity")
    for arm in ("control", "enriched"):
        require(digest(source / f"{arm}.rects") == inputs[f"{arm}_sha256"], "recipe identity")
    published = ROOT / "docs/operations/megaflora/images/megaflora002-woody/landscapes/redwood-forest/authored.rects"
    require((source / "control.rects").read_bytes() == published.read_bytes(), "published control byte identity")
    require(len(compact) == 10, "all ten exact native stages")
    for row in compact:
        path = source / row["png"]
        require(digest(path) == row["png_sha256"], "lossless PNG identity")
        pixels = Image.open(path).convert("RGB")
        require(pixels.size == (2048, 1024), "full native frame extent")
        require(hashlib.sha256(pixels.tobytes()).hexdigest() == row["rgb_sha256"], "decoded native RGB identity")

    arms = {}
    for arm in ("control", "enriched"):
        text = (source / f"{arm}.log").read_text()
        require("REDWOOD_RESERVE_FAIL" not in text, "native run has no failure marker")
        records = [json.loads(line.split(" ", 1)[1]) for line in text.splitlines()
                   if line.startswith("REDWOOD_RESERVE ")]
        results = [json.loads(line.split(" ", 1)[1]) for line in text.splitlines()
                   if line.startswith("REDWOOD_RESERVE_RESULT ")]
        require(len(results) == 1 and [row["tick"] for row in records] == [0, 4096, 8192, 16384, 32768, 33024],
                "complete native campaign and exact stages")
        result = results[0]
        require(result["ticks"] == 32768 and result["rest_ticks"] == 256 and result["rest_visits"] == 0,
                "complete growth and measured zero-visit rest")
        require(result["configured_workers"] == 4 and result["observed_workers"] == 4, "same observed workers")
        require(all(row["remaining_potential"] <= row["initial_potential"] for row in records),
                "finite reported resource budget")
        require(sum(records[0]["species"]) == 28, "all 28 original seeds")
        final, rest = records[-2:]
        require(final["content_hash"] == rest["content_hash"] and rest["active_blocks"] == rest["visited_last"] == 0,
                "mature rest remains unchanged")
        arms[arm] = {"records": records, "result": result,
                     "total_flora": sum(final["species"]),
                     "redwood_total": sum(final["redwood_roles"]),
                     "redwood_upper_foliage": sum(final["upper_foliage_by_x_region"]),
                     "redwood_wood": sum(final["redwood_roles"][2:5]),
                     "redwood_stored_credit": sum(final["redwood_energy_by_role"])}
    require(arms["control"]["records"][-1]["content_hash"] == "aedc3ce7b5f7695b",
            "published control final content hash reproduced")
    require(arms["enriched"]["records"][0]["initial_potential"]
            - arms["control"]["records"][0]["initial_potential"] == 633760, "native initial budget delta")

    output.mkdir(parents=True, exist_ok=True)
    copied = ["authoring.json", "authoring.log", "experiment-inputs.json", "probe.inputs.json",
              "lossless-compaction.json", "control.log", "enriched.log", "control.rects", "enriched.rects",
              "setup-redwood-reserve-control.json", "setup-redwood-reserve-enriched.json"]
    copied.extend(row["png"] for row in compact)
    for name in copied:
        target = output / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / name, target)
        require(digest(target) == digest(source / name), "retained source copy identity")
    (output / "results.json").write_text(json.dumps(arms, indent=2) + "\n")

    # Presentation derivatives only: unchanged full RGB frames remain alongside.
    contact = Image.new("RGB", (1024, 1136), (15, 21, 27))
    draw = ImageDraw.Draw(contact)
    draw.text((16, 10), "Redwood finite-reserve experiment | actual native tick 32,768", font=font(21), fill=(230, 239, 236))
    for index, (arm, label) in enumerate([
        ("control", "Published control: 12,797,340 initial finite potential"),
        ("enriched", "Optional reserve: +633,760 finite potential; mixed crown outcome"),
    ]):
        y = 48 + index * 544
        draw.text((16, y), label, font=font(17), fill=(206, 219, 213))
        frame = Image.open(output / arm / "tick-32768.png").convert("RGB")
        contact.paste(frame.resize((1024, 512), Image.Resampling.NEAREST), (0, y + 28))
    contact.save(output / "reserve-comparison.png", optimize=True)
    stages = Image.new("RGB", (1536, 620), (15, 21, 27))
    draw = ImageDraw.Draw(stages)
    for row, arm in enumerate(("control", "enriched")):
        draw.text((12, row * 310 + 5), arm.capitalize() + " | actual native stages at 0.25x nearest-neighbor scale",
                  font=font(17), fill=(225, 235, 230))
        for column, tick in enumerate((4096, 16384, 32768)):
            draw.text((column * 512 + 12, row * 310 + 28), f"{tick:,} ticks", font=font(15), fill=(206, 219, 213))
            frame = Image.open(output / arm / f"tick-{tick}.png").convert("RGB")
            stages.paste(frame.resize((512, 256), Image.Resampling.NEAREST), (column * 512, row * 310 + 52))
    stages.save(output / "reserve-stages.png", optimize=True)
    files = [{"path": str(path.relative_to(output)), "bytes": path.stat().st_size, "sha256": digest(path)}
             for path in sorted(output.rglob("*")) if path.is_file() and path.name != "provenance.json"]
    receipt = {
        "schema": "cybersand.megaflora002.redwood-reserve-gallery.v1",
        "disposition": "Draft/HOLD; optional mixed-result research, not a replacement catalogue scene",
        "scope": "Native finite-resource comparison plus actual-policy authored-start save/reopen; not a graphical replay of these optional starts",
        "source_input_key": inputs["build_inputs"]["input_key"],
        "source_manifest": "experiment-inputs.json", "native_roles": ROLES,
        "species_index": "species array index 0 is material 167; index 30 is material 197",
        "upper_crown_definition": "Redwood cells more than 400 cells above the original seed in each x partition; boundaries are midpoints between original seed x positions. This is spatial attribution, not organism identity.",
        "timing_scope": "Concurrent local development runs; elapsed times are not a controlled performance comparison",
        "interpretation": "Extra finite food redistributed crown development. Four upper-crown regions improved and four worsened; whole-Redwood tissue and foliage decreased despite larger summed upper-crown foliage. The published recipe remains unchanged.",
        "rendering": "All ten 2048x1024 PNGs preserve native RGB exactly. Contact sheets use only labeled nearest-neighbor resizing.",
        "authoring_checks": 19, "additional_initial_potential": 633760,
        "control_final_hash_reproduced": "aedc3ce7b5f7695b",
        "scripts": {str(path.relative_to(ROOT)): digest(path) for path in [Path(__file__).resolve(), ROOT / "tools/megaflora002/redwood_reserve_export.gd", ROOT / "native/bench/megaflora002_woody_reserve.cpp"]},
        "files": files,
    }
    (output / "provenance.json").write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps({"files": len(files) + 1, "bytes": sum(row["bytes"] for row in files),
                      "output": str(output), "outcome": receipt["interpretation"]}, indent=2))


if __name__ == "__main__":
    main()
