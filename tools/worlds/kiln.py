"""Kiln Annex, the thermal side of Stockworks. No map-local simulation scripts.

Each furnace uses the Workbench firing bay cross-section. A two-cell repair
on the centre shelf is sufficient. Regenerate with python tools/worlds/kiln.py.
"""
from kit import (Map, Path, AM, CY, LED, OXIDE, EDGE, MATTE, SOOT, HAZ, PALE,
                 SCORED, WH, KILN, bolt, ibeam, conduit, lattice, write)
from stockworks import title, rivet, rulers, ROLL, SHEET

CLAY = 'fireclay'
LINK = 'kiln-shelf'
COAT = 'tempered-pane'
PINE = 'pitch-pine'


def foundry(m):
    b, f, d = m.B, m.F, m.D
    f.rect(0, 0, m.w, m.h, SOOT)
    for x in range(19, m.w, 59):
        f.rect(x, 26, 47, 510, KILN)
        lattice(f, x, 59, x, 515, 28, MATTE, 2, 4)
    for x in (0, 314, 634, 948):
        b.rect(x, 0, 12, m.h, SCORED)
        for y in range(10, m.h, 32):
            rivet(d, x+6, y)
    for y in (0, 52, 304, 544):
        ibeam(b, 2, y, 956, 12, MATTE, ROLL, 29)
    b.rect(12, 10, 936, 42, MATTE)
    d.text(23, 17, 'KILN ANNEX', AM, 4)
    d.text(305, 24, 'STOCKWORKS  /  HEAT RECOVERY', CY, 2)
    d.text(734, 24, 'P RUN   RESTORE', LED, 2)
    b.rect(12, 556, 936, 20, MATTE)
    title(d, 480, 558, 'REPAIR 02   /   PAINT KILN SHELF 303 IN THE AMBER SLOT   /   THEN RUN', AM)
    m.keep_walls = [[0, 0, m.w, m.h]]


def bay(m, cx, kind):
    p, b, d = m.P, m.B, m.D
    top = 128
    bottom = 255
    x = cx - 4
    y = 220
    left, right = cx - 122, cx + 122
    # Twin flues and the service balcony are behind the working plant.
    b.rect(left-16, 65, 276, 237, SOOT)
    for a in (left+20, right-37):
        b.rect(a, 82, 17, 48, ROLL)
        for h in (90, 101, 114):
            b.rect(a-4, h, 25, 3, EDGE)
    for a in (left+4, left+74, right-35):
        b.rect(a, bottom, 29, 21, ROLL)
        b.rect(a-4, bottom+13, 37, 6, MATTE)
    b.rect(left-10, 68, 264, 23, MATTE)
    title(d, cx, 73, ['01   OPEN FEED','02   SPLIT FEED','03   DRENCHED'][kind], AM if kind < 2 else CY)
    ibeam(b, left-8, 273, 260, 5, MATTE, HAZ, 27)
    b.rect(left-9, 279, 262, 24, MATTE)
    title(d, cx, 283, ['FIRE TO OIL','COLD RESERVOIR','SOAKED WICK'][kind], AM if kind < 2 else CY)
    b.rect(left-6, top-4, 256, bottom-top+4, ROLL)
    b.rect(left, top, 244, bottom-top, SOOT)
    for a in range(left+10, right-6, 26):
        b.rect(a, top+5, 19, 114, MATTE)
    # Refractory enclosure. The left bath is fully enclosed, including its lid.
    p.rect(left, top, 5, bottom-top, ROLL).rect(left, bottom-6, 244, 6, ROLL)
    p.rect(right-5, top, 5, bottom-top, ROLL).rect(left+5, top, x-left+2, 5, ROLL)
    p.rect(left+5, top+5, x-left-5, 5, CLAY).rect(left+5, top+10, 5, bottom-top-16, CLAY)
    p.rect(left+10, bottom-11, x-left-10, 5, CLAY)
    p.rect(x, top+5, 7, bottom-top-11, 'firebrick').rect(x, top+5, 1, bottom-top-11, CLAY)
    p.rect(left+10, 199, x-left-10, bottom-11-199, 'lava')
    p.rect(x, y, 7, 2, LINK)
    tile = x+3
    if kind == 1:
        p.rect(tile, y, 1, 2, 0)
    rulers(d, right-8, 143, 91, -1)
    # Arrowheads bracket the two repair cells on the live Play plane.
    for side in (-1, 1):
        d.line([(cx+side*15, y-13), (cx+side*5, y-3)], AM, 2)
        d.line([(cx+side*15, y+14), (cx+side*5, y+4)], AM, 2)
    if kind == 2:
        p.rect(x+7, y-3, 2, bottom-6-y+3, 'drench-pad')
        p.rect(x+9, y, right-5-x-9, bottom-6-y, 'water')
        p.rect(x+7, y-6, right-5-x-7, 3, PINE)
    else:
        p.rect(x+7, y-3, right-5-x-7, bottom-6-y+3, 'oil')
        p.rect(x+7, y-6, right-5-x-7, 3, PINE)
    for start, words, colour in [(left+59, 'FIRECLAY', AM), (cx+60, 'WATER' if kind == 2 else 'OIL', CY)]:
        title(d, start, top+23, words, colour)
    # Suspended fuel lights from below, far enough from the lava to isolate leakage.
    p.rect(cx+25, top+56, 7, 30, PINE).rect(cx+85, top+56, 7, 30, PINE)
    p.rect(cx+18, top+50, 83, 6, 'felt-board')
    title(d, cx, 104, '303   LINK' if kind != 1 else '479  220', AM)


def burn_line(m, cx, face, caption, wet):
    p, b, d = m.P, m.B, m.D
    left = cx-132
    b.rect(left-8, 320, 280, 220, SOOT)
    b.rect(left, 326, 264, 26, MATTE)
    title(d, cx, 331, caption, CY if wet else AM)
    for x in (cx-126, cx+117):
        conduit(b, [(x, 358), (x, 468)], 6)
        for y in (362, 435):
            rivet(d, x+1, y)
    for x in (cx-68,cx+52):
        b.rect(x, 369, 18, 94, SCORED)
        for y in range(380, 455, 14):
            b.rect(x+4, y, 10, 2, MATTE)
    # Equal fuel, distance and igniter. Only the interruption and wet feed differ.
    p.rect(left+11, 441, 242, 6, PINE)
    p.rect(left+11, 435, 242, 6, 'felt-board')
    # The flame hits a common wick just before each break. A fire which
    # crosses the break reaches the oil in the attached catch pot.
    p.rect(cx-41, 420, 27, 15, 'fire')
    p.rect(cx-29, 435, 17, 12, PINE)
    p.rect(cx+10, 411, 4, 24, 'felt-board')
    p.rect(cx+14, 425, 86, 10, 'oil')
    p.rect(cx+100, 419, 4, 16, 'firebrick')
    p.rect(cx+14, 435, 90, 2, 'firebrick')
    title(d, cx+33, 391, 'OIL', AM)
    p.rect(cx-6, 435, 12, 12, face)
    p.rect(left+7, 447, 250, 6, 'firebrick')
    p.rect(left+7, 453, 250, 5, ROLL)
    if wet:
        p.rect(cx-9, 401, 3, 34, COAT).rect(cx+6, 401, 3, 34, COAT)
        p.rect(cx-6, 404, 12, 31, 'water')
    else:
        for side in (-1,1):
            d.line([(cx+side*13, 408), (cx, 426)], CY, 2)
    ibeam(b, left+1, 464, 262, 7, MATTE, ROLL, 23)
    b.rect(left, 476, 264, 56, MATTE)
    title(d, cx, 486, 'PINE  /  FELT  /  OIL', LED)
    title(d, cx, 508, 'WATER CHARGE' if wet else 'SACRIFICIAL' if face == 'char-board' else 'UNINTERRUPTED', CY if wet else AM)


def build():
    m = Map('kiln', 'Kiln Annex', 960, 576, version=2)
    m.view = [0, 0, m.w, m.h]
    m.fog = m.par = 0.
    m.about = 'P runs all three kilns. Restore, bridge the split with Kiln Shelf 303 at x 479, y 220 and 221, then run again.'
    m.lighting = dict(ambient=.74, relief=1., shadow=.78, light=.88, surface=1.)
    foundry(m)
    for i, x in enumerate((164, 480, 796)):
        bay(m, x, i)
    burn_line(m, 164, PINE, '04   DRY SPAN', False)
    burn_line(m, 480, 'char-board', '05   CHAR BOARD', False)
    burn_line(m, 796, 'drench-pad', '06   DRENCH PAD', True)
    return m


if __name__ == '__main__':
    print(write(build(), Path(__file__).resolve().parents[2] / 'godot/data/exemplar_maps'))

