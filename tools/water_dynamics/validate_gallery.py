#!/usr/bin/env python3
"""Read back the authored stamp plane and the committed native rectangle plane."""
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]

def paint(plane, width, height, rect, *, nonoverlap=False):
    assert len(rect) == 5 and all(type(n) is int for n in rect), rect
    x, y, w, h, mat = rect
    assert 0 <= x < x+w <= width and 0 <= y < y+h <= height and 0 <= mat < 256, rect
    row = bytes([mat]) * w
    for yy in range(y, y+h):
        start = yy*width+x
        if nonoverlap:
            assert mat and not any(plane[start:start+w]), rect
        plane[start:start+w] = row

def main():
    source = (ROOT / "godot/scripts/workbench_water_renaissance_scenes.gd").read_text(encoding="utf-8")
    block = source.split("const STARTS := {\n", 1)[1].split("\n}", 1)[0]
    starts = json.loads("{" + re.sub(r",\s*$", "", block) + "}")
    data = ROOT / "native/bench/data/water_dynamics"
    assert len(starts) == 11
    assert {p.stem for p in data.glob("*.txt")} == {k+"-canvas" for k in starts}
    for key, start in sorted(starts.items()):
        w, h = start["extent"]
        assert 512 <= w <= 2048 and 512 <= h <= 2048 and w%64 == h%64 == 0
        a, b = bytearray(w*h), bytearray(w*h)
        assert len(start["edits"]) <= 32768
        for rect in start["edits"]:
            paint(a, w, h, rect)
        rows = (data / (key+"-canvas.txt")).read_text().splitlines()
        assert list(map(int, rows[0].split())) == [w,h]
        assert 0 < len(rows)-1 <= 32768
        for line in rows[1:]:
            paint(b, w, h, list(map(int,line.split())), nonoverlap=True)
        assert a == b and a.count(3) > 0, key
        print(key, w, h, "rectangles", len(rows)-1, "Water cells", a.count(3))
    print("WATER_DYNAMICS_GALLERY 11/11 exact material planes")

if __name__ == "__main__":
    main()
