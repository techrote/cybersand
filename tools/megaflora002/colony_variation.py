#!/usr/bin/env python3
"""Write equal finite habitats at four locations for native variation captures.

Output is the ordinary normalized rectangle format used by megaflora_gallery.
Every living placement is one seed, with equal substrate and finite food.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path


def recipe(species: int) -> list[list[int]]:
    rows = [[0, 0, 1024, 1, 1], [0, 511, 1024, 1, 1],
            [0, 1, 1, 510, 1], [1023, 1, 1, 510, 1]]
    for x in (128, 384, 640, 896):
        if species in (190, 191):
            rows += [[x - 96, 446, 192, 48, 56], [x - 96, 494, 192, 2, 1],
                     [x, 445, 1, 1, species]]
        elif species == 192:
            rows += [[x - 96, 422, 192, 2, 1], [x - 96, 414, 2, 8, 1],
                     [x + 94, 414, 2, 8, 1], [x - 94, 416, 188, 6, 3],
                     [x, 415, 1, 1, species], [x - 1, 415, 1, 1, 139]]
        elif species == 193:
            # Keep a real Wood ceiling above finite humus. Replacing the full
            # beam thickness was a retained negative support fixture.
            rows += [[x - 80, 74, 160, 6, 7], [x - 16, 76, 33, 4, 56],
                     [x, 80, 1, 1, species]]
        else:
            raise ValueError("unsupported diagnostic species")
    return rows


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("output", type=Path)
    args = ap.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    records = []
    for species, name in ((190, "bracken"), (191, "bamboo"),
                          (192, "lily"), (193, "epiphyte")):
        rows = recipe(species)
        assert len(rows) < 32768
        assert all(x >= 0 and y >= 0 and w > 0 and h > 0 and
                   x + w <= 1024 and y + h <= 512 for x, y, w, h, _ in rows)
        assert all(w == h == 1 for _, _, w, h, m in rows if m >= 167)
        path = args.output / (name + ".rects")
        path.write_text("1024 512 " + str(len(rows)) + "\n" +
                        "".join(" ".join(map(str, row)) + "\n" for row in rows))
        records.append({"recipe": path.name, "material_id": species,
                        "width": 1024, "height": 512, "living_seeds": 4,
                        "seed_x": [128, 384, 640, 896],
                        "semantics": "equal finite habitat and food; different world coordinates"})
    (args.output / "variation-recipes.json").write_text(json.dumps(records, indent=2) + "\n")


if __name__ == "__main__":
    main()
