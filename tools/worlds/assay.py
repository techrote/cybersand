"""The Assay Hall. Authoring source for the editable, four-plane material comparisons."""
from kit import (Map, Path, AM, CY, LED, OXIDE, EDGE, MATTE, KILN, SOOT, HAZ, PALE,
                 PANE, LIME, BONE, TAR, ID, np, ibeam, bolt, write)
from lab_core import Canvas
import grid_react

SHEET = "aluminium-panel@aluminium-sheet"
ROLL = "steel-plate@steel-rolled"
FLOAT = "dark-glass@glass-float"
TEMPER = "steel-plate@steel-temper"
BARK = "oak-timber@oak-bark"
SPUN = "brass-panel@brass-spun"
SUMP = "reinforced-concrete@concrete-seep"
FIRED = "industrial-brick@brick-firebox"
BAYS = [
    ("STEEL", ROLL, TEMPER), ("TIMBER", BARK, "oak-timber@oak-painted"),
    ("GLASS", FLOAT, "dark-glass@glass-jade"), ("BRICK", FIRED, LIME),
    ("CAST", SUMP, EDGE), ("SHEET", SHEET, "aluminium-panel"),
    ("BRASS", SPUN, "brass-panel"), ("COPPER", "copper", "verdigris-copper"),
    ("GOLD", "gold-leaf", "bronze"), ("IRON", "bare-iron", "rusted-steel")]


def label(d, x, y, name, ink, k=2):
    d.text(x-3*k*len(name), y, name, ink, k)


def gallery(m):
    p, b, d = m.P, m.B, m.D
    m.keep_walls = [[0, 0, m.w, 425]]
    m.F.rect(0, 0, m.w, m.h, MATTE)
    b.rect(0, 0, m.w, m.h, SOOT)
    for y in [12, 69, 405, 614, 866]:
        ibeam(b, 0, y, m.w, 14, MATTE, ROLL, 52)
    for x in (16, 1270):
        b.rect(x, 35, 250, 12, HAZ)
    label(d, 768, 27, "ASSAY HALL   /   CUT THE AMBER PINS", AM, 4)
    for i, (name, face, other) in enumerate(BAYS):
        x = 84 + i*152
        b.rect(x-71, 86, 142, 316, MATTE).rect(x-66, 90, 132, 303, SUMP)
        # Each aperture has the same diagonal, backlight and depth.
        b.rect(x-63, 123, 126, 252, SOOT)
        b.line([(x-62, 237), (x+60, 133)], ROLL, 9)
        b.line([(x-62, 244), (x+60, 140)], PALE, 1)
        b.rect(x-58, 129, 116, 2, LED)
        label(d, x, 95, name, LED, 3)
        for q in (x-61, x+59):
            bolt(d, q, 105)
        for y in range(276, 368, 10):
            b.rect(x-61, y, 8 if y % 20 == 16 else 4, 1, PALE)
        # A through-coloured face, a pair of applied skins and a scored lip.
        p.rect(x-43, 150, 40, 80, face)
        p.rect(x-3, 150, 46, 80, face.split('@')[0])
        p.rect(x-3, 150, 46, 8, other).rect(x+34, 158, 9, 72, other)
        p.rect(x+3, 164, 25, 60, other)
        p.rect(x+18, 178, 3, 12, 0).rect(x+15, 187, 3, 9, 0)
        # Cut the neck of a cantilever. A central post would catch the
        # falling sample immediately and conceal the newly exposed face.
        p.rect(x-42, 230, 8, 22, HAZ).rect(x-60, 249, 26, 4, HAZ)
        p.rect(x-61, 253, 7, 128, MATTE)
        d.rect(x-50, 237, 7, 3, AM).rect(x-33, 237, 7, 3, AM)
        p.rect(x-65, 381, 130, 11, EDGE)
        # Loose chips have an actual receiving tray, separated from their neighbour.
        for side in [-64, 61]:
            p.rect(x+side, 341, 4, 42, MATTE)
        for q in range(4):
            p.rect(x-49+q*10, 377, 3, 4, face)
            p.rect(x+15+q*10, 377, 3, 4, other)
    p.rect(0, 392, m.w, 13, "wall")


def bench(m, i, y, name, ink=CY):
    x = 16+i*188
    b, p = m.B, m.P
    b.rect(x, y, 182, 163, MATTE).rect(x+4, y+4, 174, 154, SUMP)
    b.rect(x+8, y+27, 166, 127, SOOT)
    for q in (x+9, x+169):
        bolt(b, q, y+12)
    label(m.D, x+91, y+7, name, ink)
    p.rect(x+7, y+145, 168, 9, "wall")
    for q in (x+7, x+171):
        p.rect(q, y+27, 4, 121, "wall")
    return x+11, y+145


def reactions(m):
    p, d = m.P, m.D
    # Equal fuel, same ignition. The third is a cold control.
    for i, name in enumerate(("DRY", "DRENCHED", "NO FIRE")):
        x, y = bench(m, i, 435, name, AM)
        p.rect(x+12, y-38, 136, 6, "wood")
        for h in (12, 140):
            p.rect(x+h, y-32, 8, 32, FIRED)
        if i != 2:
            p.rect(x+13, y-44, 4, 6, "fire")
        if i == 1:
            p.rect(x+10, y-60, 120, 16, "water")
    for i, name in enumerate(("LINED", "BAD SEAM", "BARE CORE")):
        x, y = bench(m, i+3, 435, name, AM)
        p.rect(x+22, y-40, 116, 7, "concrete")
        p.rect(x+22, y-112, 6, 72, "chemical-glass").rect(x+132, y-112, 6, 72, "chemical-glass")
        if i != 2:
            p.rect(x+28, y-43, 104, 3, "glazed-lining")
        if i == 1:
            p.rect(x+78, y-43, 4, 10, "wood")
        p.rect(x+28, y-70, 104, 27, "acid")
        for q in (x+22, x+132):
            p.rect(q, y-33, 6, 33, "chemical-glass")
    for i, name in enumerate(("HOT DROP", "WET DROP")):
        x, y = bench(m, i+6, 435, name, AM)
        p.rect(x+1, y-7, 158, 7, "stone")
        if i:
            p.rect(x, y-29, 160, 22, "water")
        p.rect(x+72, y-96, 16, 11, "lava")
    p.rect(0, 589, m.w, 24, "wall")
    atlas = {e.key: e for e in grid_react.build().exps}
    for i, (row, variant, title) in enumerate([("R33", 2, "R33C"), ("R33", 3, "NO VISITOR"),
                                                ("R41", 3, "R41D"), ("R41", 3, "NO GOO")]):
        x, y = bench(m, i, 662, title)
        pocket = atlas[row].pockets[variant]
        x += 44
        y -= 24+pocket.h
        p.rect(x-4, y-4, pocket.w+8, pocket.h+8, pocket.shell)
        plane = p.a[y:y+pocket.h, x:x+pocket.w]
        plane.fill(0)
        pocket.draw(Canvas(plane))
        if i == 3:
            plane[plane == ID["grey-goo"]] = 0
        d.rect(x-4, y+pocket.h+7, pocket.w+8, 1, CY)
    for i, label_text in enumerate(("ROOTED", "DRY BUD")):
        x, y = bench(m, i+4, 662, label_text)
        for h in range(4):
            height = 18+h*16
            p.rect(x+12+35*h, y-height, 28, height, "rammed-earth@earth-crumb")
            p.rect(x+12+35*h, y-height-3, 28, 3, "rich-loam" if h < 3 else "red-brick")
            for a in (18, 25, 32):
                q, r = x+a+35*h, y-height-4
                p.rect(q-2, r, 1, 1, "wall").rect(q, r, 1, 1, "trellis-bud")
                if not i:
                    p.rect(q-1, r, 1, 1, "water")
    for i, label_text in enumerate(("ARM THEN WET", "CUT WIRE")):
        x, y = bench(m, i+6, 662, label_text)
        for h in range(5):
            a, t = x+42+18*h, y-74
            p.rect(a, t, 1, 1, "spark").rect(a+1, t, 8, 1, "metal")
            if i:
                p.rect(a+5, t, 1, 1, "glass")
            p.rect(a+9, t, 1, 1, "latch-relay").rect(a+10, t, 1, 1, "signal-lamp")
            p.rect(a+8, t+1, 4, 2, "wall").rect(a+10, t+1, 1, 1, 0)
            d.rect(a+10, t+6, 1, 5, AM)
        label(d, x+80, y-32, "DAB WATER", PALE)
    # Equal loads. The narrow pan keeps its lower course covered.
    p.rect(0, 816, m.w, 4, "wall").rect(0, 884, m.w, 12, "wall")
    pans = [("STONE", "stone"), ("CONCRETE", "concrete"),
            ("BRICK", "red-brick"), ("COVERED", "concrete")]
    for i, (name, floor) in enumerate(pans):
        x = 192+384*i
        w = 160 if i == 3 else 320
        m.B.rect(x-179, 822, 358, 60, MATTE).rect(x-175, 825, 350, 55, SOOT)
        label(d, x, 830, name, AM)
        p.rect(x-w//2, 875, w, 9, floor)
        for side in (x-w//2-5, x+w//2):
            p.rect(side, 850, 5, 34, "wall")
        p.rect(x-w//2, 875-320//w, w, 320//w, "lava")


def build():
    m = Map("assay", "Assay Hall", 1536, 896)
    m.fog, m.par = 0., 0.
    m.view = [0, 0, 1536, 896]
    m.about = "P runs the lower controls. Blast the amber pins on the upper rack in Test with Breakable. Again resets."
    m.lighting = dict(ambient=.72, relief=1., shadow=.74, light=.86, surface=1.)
    gallery(m)
    reactions(m)
    # A sheltered observer bay beyond the last catch tray. The pilot
    # cannot prop up a falling panel or change the landing in the first tray.
    m.P.rect(1513, 333, 23, 5, "wall").rect(1513, 333, 4, 59, "wall")
    m.P.rect(1533, 333, 3, 59, "wall")
    m.actor("arcadelander", 1525, 370)
    return m


if __name__ == "__main__":
    print(write(build(), Path(__file__).resolve().parents[2]/"godot/data/exemplar_maps"))
