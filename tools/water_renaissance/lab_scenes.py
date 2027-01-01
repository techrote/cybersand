"""The Water Lab's character scenes, written once for the Workbench and the native benches.

    python tools/water_renaissance/lab_scenes.py          write both
    python tools/water_renaissance/lab_scenes.py --check   fail if either is out of date

Each scene is a list of rectangles [x, y, width, height, material] in the order they
are stamped, and sometimes barrels. Ordinary authored starts: paint over them, save
them, run them under any Water law.
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "godot/scripts/workbench_water_character_scenes.gd"
DATA = ROOT / "native/bench/data/water_dynamics"
WATER, WALL, EMPTY = 3, 58, 0


def frame(w, h):
    return [[0, h - 8, w, 8, WALL], [0, 0, 8, h - 8, WALL], [w - 8, 0, 8, h - 8, WALL]]


def glug():
    """Vessels that differ only in the width of the neck, then low head and a chain of drains."""
    e = frame(1536, 1024)
    for k, neck in enumerate((3, 5, 7, 9, 12, 16)):
        x = 24 + k * 250
        e += [[x, 60, 8, 300, WALL], [x + 222, 60, 8, 300, WALL], [x, 352, 230, 8, WALL], [x + 8, 110, 214, 242, WATER]]
        e += [[x + 115 - neck // 2, 352, neck, 8, EMPTY]]
        e += [[x, 560, 8, 110, WALL], [x + 222, 560, 8, 110, WALL], [x, 662, 230, 8, WALL], [x + 60 + 20 * (k % 3), 662, 8, 8, EMPTY]]
    e += [[8, 940, 1520, 76, WATER]]
    return (1536, 1024), e, []


def stacked():
    """A tank that fills pools, each spilling into the next from alternate sides."""
    e = frame(1280, 1280)
    e += [[200, 120, 620, 10, WALL], [200, 30, 10, 90, WALL], [210, 40, 600, 80, WATER]]
    for k in range(5):
        y, left = 300 + k * 170, k % 2 == 0
        x = 330 if left else 130
        e += [[x, y, 820, 10, WALL], [x, y - 46, 10, 46, WALL], [x + 810, y - 46, 10, 46, WALL]]
        e += [[x + 10, y - 30, 800, 30, WATER]]
        e += [[x + 810 if left else x, y - 46, 10, 18, EMPTY]]
    e += [[8, 1180, 1264, 92, WATER]]
    return (1280, 1280), e, []


def flooding():
    """A building that floods: a tank on the roof, rooms, doors, stairwells and a cellar."""
    e = frame(1536, 1152)
    e += [[120, 60, 700, 10, WALL], [120, 20, 10, 50, WALL], [1040, 20, 10, 190, WALL], [120, 200, 930, 10, WALL], [120, 70, 10, 130, WALL]]
    e += [[130, 72, 910, 128, WATER]]
    for floor in range(5):
        y = 200 + floor * 170
        e += [[120, y + 170, 1300, 10, WALL]]
        for room in range(6):
            x = 120 + room * 216
            e += [[x, y + 10, 10, 160, WALL]]
            if room:  # a door, or a hole high in the wall
                e += [[x, y + (110 if (room + floor) % 3 else 40), 10, 60 if (room + floor) % 3 else 30, EMPTY]]
        e += [[1410, y + 10, 10, 160, WALL]]
        hole = 180 + (floor * 431) % 1000
        e += [[hole, y + 170, 26, 10, EMPTY]]
        if floor in (1, 3):
            e += [[150 + (floor * 577) % 900, y + 170, 9, 10, EMPTY]]
    e += [[300, 200, 30, 10, EMPTY]]
    return (1536, 1152), e, []


def shower():
    """Broad and narrow falls side by side over shallow and deep Water."""
    e = frame(1536, 1024)
    e += [[8, 300, 420, 12, WALL], [8, 120, 400, 180, WATER]]
    e += [[620, 220, 330, 12, WALL], [620, 120, 12, 100, WALL], [938, 120, 12, 100, WALL], [632, 130, 306, 90, WATER]]
    for k in range(15):
        e += [[650 + k * 19, 220, 3, 12, EMPTY]]
    e += [[1130, 300, 398, 12, WALL], [1130, 190, 12, 88, WALL], [1142, 120, 386, 180, WATER]]
    e += [[8, 860, 560, 156, WATER], [568, 820, 10, 196, WALL], [578, 1000, 420, 16, WATER], [998, 820, 10, 196, WALL], [1008, 900, 520, 116, WATER]]
    return (1536, 1024), e, []


def obstacles():
    """Water on its way past barrels, posts and gaps."""
    e = frame(1536, 768)
    e += [[8, 520, 360, 240, WALL], [8, 250, 320, 270, WATER]]
    for k, (x, h) in enumerate(((520, 90), (640, 50), (770, 130), (910, 60), (1040, 100), (1180, 40), (1310, 140))):
        e += [[x, 760 - h, 14, h, WALL]]
        if k % 2:
            e += [[x - 8, 760 - h - 60, 30, 10, WALL]]
    e += [[380, 730, 1148, 30, WATER]]
    # Eight is what a Workbench admits before its Sandbox Capacity is raised.
    barrels = [[430, 690], [470, 660], [590, 690], [700, 690], [840, 690], [860, 640], [1110, 690], [1250, 690]]
    return (1536, 768), e, barrels


def vast():
    """Everything at once and far apart: for distance detail and for the worker count."""
    w, h = 4096, 1536
    e = frame(w, h)
    for k in range(4):
        x, y = 40 + k * 1010, 330 + (k % 2) * 260
        e += [[x, y, 760, 12, WALL], [x, y - 220, 10, 220, WALL], [x + 750, y - 220, 10, 220, WALL], [x + 10, y - 190, 740, 190, WATER]]
        if k % 2 == 0:
            e += [[x + 750, y - 220, 10, 190, EMPTY]]
        else:
            for n in range(6):
                e += [[x + 90 + n * 110, y, 4 + n, 12, EMPTY]]
        e += [[x + 120, y + 190, 420, 10, WALL], [x + 120, y + 160, 10, 30, WALL], [x + 530, y + 160, 10, 30, WALL], [x + 130, y + 165, 400, 25, WATER]]
    e += [[8, 1180, w - 16, h - 1188, WATER]]
    for k in range(5):
        e += [[500 + k * 740, 1020, 14, 380, WALL]]
    e += [[8, 1060, 492, 120, WATER], [2734, 1090, 726, 90, WATER]]
    return (w, h), e, []


SCENES = [
    ("glug-007", "Glugging necks · 1536×1024", "Six equal vessels with necks 3 to 16 cells wide, each draining into a second vessel with a hole of its own. Watch packets form as the level drops, and compare the Glug and Spray directions.", glug),
    ("stacked-007", "Stacked pools · 1280²", "One tank feeds five pools that spill from alternate sides. Compare thin spills, settling between levels and the surface of a pool that is fed and drained at once.", stacked),
    ("flooding-007", "Flooding building · 1536×1152", "A roof tank breaks into thirty rooms through holes, doors and gaps. Dig another hole anywhere. Many shallow broken pools: the costliest Water for its volume.", flooding),
    ("shower-007", "Falls and showers · 1536×1024", "A broad free fall, a sieve and a slot, over deep, ankle-deep and middling Water. Compare coherence against spray, and how each landing settles.", shower),
    ("obstacles-007", "Dam break past barrels · 1536×768", "A released block of Water runs through posts and eight loose barrels. Select a barrel and press R to drop it again.", obstacles),
    ("vast-007", "Far and near · 4096×1536", "Lakes, falls, sieves and terraces in one map of 1.6 million cells of Water. Turn on distance detail, show its tiers, and pan: what you look at stays exact.", vast),
]


def rows(values):
    return ",".join("[" + ",".join(str(v) for v in row) + "]" for row in values)


def script():
    out = ["extends RefCounted", "", "# Generated by tools/water_renaissance/lab_scenes.py; edit the scenes there.",
           "# Ordered rectangle stamps and barrels: ordinary authored starts, no private runner.",
           'const Setup = preload("res://scripts/workbench_setup.gd")', "const SCENES := ["]
    for name, label, text, _ in SCENES:
        out.append('\t{"id":"%s","label":"%s","help":"%s"},' % (name, label, text))
    out += ["]", "const STARTS := {"]
    for name, _, _, make in SCENES:
        size, edits, barrels = make()
        out.append('\t"%s": {"extent":[%d,%d],"barrels":[%s],"edits":[%s]},' % (name, *size, rows(barrels), rows(edits)))
    out += ["}", "", "static func create(id: String, policy: PackedInt32Array) -> Dictionary:", "\tif not STARTS.has(id): return {}",
            "\tvar start: Dictionary = STARTS[id]", "\tvar data := Setup.fresh(policy,Vector2i(start.extent[0],start.extent[1]))",
            "\tdata.material = Setup.WATER", "\tdata.edits = start.edits.duplicate(true)", "\tfor spot: Array in start.barrels:",
            "\t\tdata.actors.append(Setup.instance(Setup.BARREL,data.actors.size()+1,Vector2(spot[0],spot[1])))",
            "\tif not data.actors.is_empty():", "\t\tdata.next_id = data.actors.size()+1", "\t\tdata.selected = 1", "\treturn data", ""]
    return "\n".join(out)


def main():
    files = {SCRIPT: script()}
    for name, _, _, make in SCENES:
        (w, h), edits, _ = make()
        for x, y, rw, rh, _ in edits:
            assert 0 <= x and 0 <= y and rw > 0 and rh > 0 and x + rw <= w and y + rh <= h, (name, x, y, rw, rh)
        files[DATA / f"{name}-canvas.txt"] = f"{w} {h}\n" + "".join("%d %d %d %d %d\n" % tuple(row) for row in edits)
    stale = [str(path.relative_to(ROOT)) for path, text in files.items() if not path.exists() or path.read_text("utf8") != text]
    if "--check" in sys.argv:
        print("out of date: " + ", ".join(stale) if stale else "lab scenes are current")
        sys.exit(1 if stale else 0)
    for path, text in files.items():
        path.write_text(text, "utf8", newline="\n")
    print(f"wrote {len(files)} files, {len(stale)} changed")


if __name__ == "__main__":
    main()
