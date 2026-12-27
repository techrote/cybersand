"""Stockworks. An editable, four-plane sorting plant and materials workshop.

Build from the repository root with python tools/worlds/stockworks.py.
All motion comes from placed stock. None of the instruments uses a script.
"""
from kit import (Map, Path, AM, CY, LED, OXIDE, EDGE, MATTE, KILN, SOOT, HAZ,
                 PALE, TAR, SCORED, LG, LA, WH, bolt, ibeam, conduit, lattice, write)

ROLL = 'steel-plate@steel-rolled'
SHEET = 'aluminium-panel@aluminium-sheet'
PROBE = 'brine-probe@probe-band'
DROP = 'drop-glass@drop-carmine'
VENT = 'boiler-scale@boiler-flute'
SALT = 'salt-screen@salt-violet'
CHUTE = 'cullet-chute@chute-jade'
GRATE = 'filings-grate@alloy-grill'


def title(d, x, y, text, ink=LED, k=2):
    d.text(x - k * 3 * len(text), y, text, ink, k)


def rivet(b, x, y):
    b.rect(x - 3, y - 3, 7, 7, MATTE)
    bolt(b, x, y)


def rulers(d, x, y, h, direction=1):
    for i in range(0, h, 8):
        w = 9 if i % 32 == 0 else 4
        d.rect(x if direction == 1 else x - w, y + i, w, 1, EDGE)


def legend(d, x, y, w, text, ink=AM):
    d.rect(x, y, w, 28, MATTE).rect(x, y, 4, 28, ink)
    title(d, x + w // 2, y + 7, text, ink)
    rivet(d, x + 12, y + 14)
    rivet(d, x + w - 12, y + 14)


def building(m):
    f, b, d = m.F, m.B, m.D
    f.rect(0, 0, m.w, m.h, SOOT)
    for x in range(34, m.w, 96):
        f.rect(x, 56, 79, 792, KILN)
        for y in (80, 440, 797):
            lattice(f, x, y, x, y + 48, 18, MATTE, 2, 4)
    for x, w in ((37, 447), (524, 477), (1042, 457)):
        b.rect(x, 822, w, 29, MATTE)
    for x in (0, 756, 1518):
        b.rect(x, 0, 18, m.h if x != 756 else 451, SCORED)
        for y in range(15, m.h if x != 756 else 451, 28):
            rivet(b, x + 9, y)
    b.rect(20, 7, 1496, 54, MATTE)
    d.rect(30, 16, 7, 34, AM).rect(42, 16, 7, 34, AM)
    d.text(62, 16, 'STOCKWORKS', LED, 5)
    d.text(390, 24, 'MATERIAL RECOVERY   /   LINE 04', CY, 3)
    d.text(1054, 26, 'P   RUN     RESTORE START', AM, 3)
    for y in (61, 435, 864):
        ibeam(b, 15, y, 1506, 17, MATTE, ROLL, 46)
    for x in (23, 509, 1008):
        d.rect(x, 871, 134, 4, HAZ)
    for x in (22, 750, 782, 1508):
        d.rect(x, 88, 3, 332, ROLL)
    m.keep_walls = [[0, 0, m.w, m.h]]


def sorter(m, x, name, face, feed, gauge, ink):
    p, b, d = m.P, m.B, m.D
    b.rect(x - 116, 82, 232, 348, MATTE).rect(x - 110, 90, 220, 334, SOOT)
    for side in (-1, 1):
        t = x + side * 94
        conduit(b, [(t, 121), (t, 216), (x + side * 72, 237), (x + side * 72, 361)], 10)
        d.rect(t - 6, 174, 12, 6, SHEET)
        d.rect(t - 6, 184, 12, 3, SHEET)
    legend(d, x - 107, 91, 214, name, ink)
    # Double lips: unpowered sorting only happens at the single-cell throat.
    b.rect(x - 80, 126, 160, 80, SCORED)
    p.rect(x - 78, 132, 156, 83, ROLL).rect(x - 73, 132, 146, 78, 0)
    p.rect(x - 78, 198, 156, 21, 0)
    for side in (-1, 1):
        p.line([(x + side * 76, 192), (x + side * 76, 214),
                (x + side * 44, 246), (x + side * 44, 256)], SHEET, 6)
    p.rect(x - 70, 177, 140, 30, feed)
    p.rect(x - 70, 164, 140, 12, 'sand')
    for i in range(7):
        p.rect(x - 69 + 20 * i, 148 + i % 3 * 4, 18, 15 - i % 3 * 4, feed)
    p.rect(x - 41, 256, 83, 1, face)
    for a in (x - 99, x + 42):
        p.rect(a, 249, 58, 15, face)
        d.rect(a, 265, 58, 2, ink)
        rivet(d, a + 15, 245)
        rivet(d, a + 40, 245)
    for y in (280, 301, 322):
        d.line([(x - 10, y), (x, y + 6), (x + 10, y)], EDGE, 1)
    # Independent lower pan. The glass and metal detectors drive their lamps
    # only after enough grains reach the bottom.
    p.rect(x - 86, 378, 172, 13, ROLL)
    for a in (x - 86, x + 80):
        p.rect(a, 308, 6, 72, SHEET)
        rulers(d, a - 4, 315, 58, -1)
    if gauge:
        p.rect(x - 35, 377, 70, 1, gauge)
        p.rect(x - 18, 378, 36, 5, LG if gauge == 'glass-counter' else LA)
    else:
        p.rect(x - 35, 378, 70, 8, face)
    title(d, x, 401, 'SAND STAYS', PALE)
    for a in (x - 73, x + 73):
        rivet(d, a, 411)


def release(m, y, brine):
    p, b, d = m.P, m.B, m.D
    b.rect(790, y - 78, 707, 154, MATTE).rect(796, y - 72, 695, 142, SOOT)
    inlet = 'brine' if brine else 'water'
    title(d, 877, y - 64, 'BRINE' if brine else 'WATER', CY if brine else PALE, 3)
    title(d, 1130, y - 61, 'PROBE  >  DIODE  >  DROP GLASS', CY if brine else PALE)
    title(d, 1410, y - 64, 'PULSE', AM)
    # A broad pressure head over an isolated probe. The same gear in both
    # installations makes fresh water a useful negative control.
    p.rect(807, y - 28, 7, 78, ROLL).rect(807, y + 44, 152, 8, ROLL)
    p.rect(952, y - 28, 7, 72, PROBE)
    p.rect(814, y - 19, 138, 63, inlet)
    rulers(d, 802, y - 28, 74)
    # The long line is powered from its left side only. A single switched
    # floor sheds one identifiable glass grain per cell into the tray.
    p.rect(953, y - 4, 370, 4, 'diode-plate')
    p.rect(959, y, 360, 1, DROP)
    for a in range(979, 1310, 48):
        p.rect(a, y - 15, 32, 11, LG)
        d.rect(a, y - 18, 32, 2, SHEET)
        d.rect(a, y + 1, 32, 2, OXIDE)
    b.rect(970, y + 6, 344, 30, MATTE)
    for a in (954, 1319):
        p.rect(a, y + 1, 5, 53, SHEET)
    p.rect(954, y + 54, 370, 5, SHEET)
    p.rect(959, y + 45, 360, 1, 'glass-counter')
    p.rect(959, y + 46, 360, 8, LA)
    p.rect(1323, y - 4, 5, 4, 'tick-relay')
    p.rect(1328, y - 4, 139, 4, 'diode-plate')
    for a in (1332, 1368, 1404, 1440):
        p.rect(a, y - 23, 24, 19, LA)
    title(d, 1401, y + 21, 'RELEASE' if brine else 'HELD', AM if brine else PALE)
    for a in (1325, 1480):
        rivet(d, a, y + 46)
    for a in (965, 1319, 1470):
        d.rect(a, y + 9, 2, 27, ROLL)


def cement(m):
    p, b, d = m.P, m.B, m.D
    legend(d, 37, 469, 447, 'SEA CEMENT   /   JOINT TEST')
    for i, fluid in enumerate(('brine', 'water')):
        x = 146 + 229 * i
        b.rect(x - 106, 508, 212, 309, MATTE).rect(x - 100, 514, 200, 296, SOOT)
        title(d, x, 525, fluid, CY if i == 0 else PALE, 3)
        # A single layer of sea cement holds the entire sand charge. Brine
        # seals the floor, fresh water slakes it and drops the weighted charge.
        p.rect(x - 83, 569, 7, 215, VENT).rect(x + 76, 569, 7, 215, VENT)
        p.rect(x - 83, 779, 166, 8, MATTE)
        p.rect(x - 76, 695, 152, 84, fluid)
        p.rect(x - 76, 694, 152, 1, 'sea-cement')
        p.rect(x - 72, 631, 144, 61, 'sand')
        p.poly([(x - 72, 631), (x - 18, 588), (x + 72, 631)], 'sand')
        for side in (-1, 1):
            j = x + side * 91
            rulers(d, j, 588, 188, side)
            d.rect(j - 7, 693, 14, 3, AM)
        d.rect(x - 62, 567, 124, 2, CY if not i else WH)
        title(d, x, 793, 'SETS' if i == 0 else 'FALLS', AM)
    title(d, 260, 830, 'ONE LOAD   /   TWO OUTCOMES', PALE)


def gardens(m):
    p, b, d = m.P, m.B, m.D
    legend(d, 524, 469, 477, 'NURSERY   /   WET AND DRY', CY)
    b.rect(526, 509, 472, 300, MATTE).rect(533, 516, 458, 286, SOOT)
    for i, kind in enumerate(('reed-knot', 'brick-ivy', 'ash-mat')):
        x = 546 + 150 * i
        title(d, x + 66, 527, ('REED', 'IVY', 'ASH MAT')[i], PALE)
        for row in range(4):
            y = 593 + row * 55
            wet = row != 3
            p.rect(x, y, 130, 7, TAR)
            p.rect(x, y - 24, 4, 24, SHEET).rect(x + 126, y - 24, 4, 24, SHEET)
            p.rect(x + 4, y - 2, 122, 2, ('rich-loam', 'red-brick', 'fire-char')[i])
            for k in range(x + 6, x + (114 if i == 2 else 125), (7, 8, 17)[i]):
                if i == 1:
                    p.rect(k - 1, y - 14, 1, 12, 'red-brick')
                p.rect(k, y - 3, 1, 1, kind)
                # A submerged shoot has nowhere to go. Supply water from
                # beside the stem, keeping the tip and next socket clear.
                side = -1 if i == 2 else 1
                p.rect(k + 2 * side, y - 4, 1, 2, 'ceramic-tile')
                if wet:
                    p.rect(k + side, y - 3, 1, 1, 'water')
                if i != 2:
                    # Fixed trellis behind the shoot marks its height.
                    d.rect(k, y - 16, 1, 12, SCORED)
            # Dock moss grows beside the same water supply in a tiny
            # ceramic well. The tap reads the live moss, never the liquid.
            for tap in range(x + 8, x + 119, 29):
                p.rect(tap, y - 24, 26, 7, 'ceramic-tile')
                p.rect(tap + 1, y - 23, 1, 5, 'water' if wet else 0)
                p.rect(tap + 2, y - 19, 1, 1, 'dock-moss')
                p.rect(tap + 2, y - 18, 1, 1, 'red-brick')
                p.rect(tap + 3, y - 19, 1, 1, 'root-tap@root-ceramic')
                p.rect(tap + 4, y - 23, 21, 5, LG)
            for a in (x + 4, x + 123):
                rivet(d, a, y + 11)
            d.rect(x + 12, y + 10, 108, 2, CY if wet else AM)
        title(d, x + 65, 785, 'DRY', AM)
    title(d, 762, 830, 'WET MOSS LIGHTS EACH ROOT TAP', PALE)


def chimneys(m):
    p, b, d = m.P, m.B, m.D
    legend(d, 1042, 469, 457, 'FLUE HOUSE   /   RISING GAS')
    for i, (label, mesh, feed) in enumerate((
        ('PASS', 'smoke-baffle', 'smoke'),
        ('TRAP', 'steam-trap', 'steam'),
        ('COAL', 'soot-bed', 'smoke'),
    )):
        x = 1118 + 151 * i
        b.rect(x - 69, 510, 138, 299, MATTE).rect(x - 62, 517, 124, 285, SOOT)
        title(d, x, 528, label, CY if i == 1 else AM)
        p.rect(x - 48, 559, 96, 6, VENT).rect(x - 48, 766, 96, 7, VENT)
        for a in (x - 48, x + 42):
            p.rect(a, 564, 6, 202, ROLL)
            for y in (571, 616, 710, 754):
                d.rect(a - 4, y, 14, 4, SHEET)
        p.rect(x - 42, 655, 84, 1, mesh)
        for a in (x - 58, x + 42):
            p.rect(a, 650, 16, 11, mesh)
        # A finite charge. There is deliberately no source refilling the bed.
        p.rect(x - 38, 698, 76, 48, feed)
        for y in (580, 606, 632):
            d.line([(x - 8, y + 5), (x, y), (x + 8, y + 5)], EDGE, 1)
        title(d, x, 783, feed, PALE)
    title(d, 1270, 830, 'STEAM TRAP RETURNS WATER', PALE)


def build():
    m = Map('stockworks', 'Stockworks', 1536, 896, version=2)
    m.view = [0, 0, 1536, 896]
    m.fog = m.par = 0.
    m.about = 'P runs the sorting and recovery lines. Compare the fresh and brine releases. Restore start resets all five rigs.'
    m.lighting = dict(ambient=.74, relief=1., shadow=.7, light=.84, surface=1.)
    building(m)
    sorter(m, 148, '01  SALT SCREEN', SALT, 'salt', None, AM)
    sorter(m, 392, '02  CULLET CHUTE', CHUTE, 'cullet', 'glass-counter', CY)
    sorter(m, 636, '03  FILINGS GRATE', GRATE, 'alloy-filings', 'ore-pickup', AM)
    m.B.rect(790, 81, 707, 27, MATTE)
    title(m.D, 1140, 86, 'SALTWATER INTERLOCK   /   MATCHED HEAD', AM)
    release(m, 192, True)
    release(m, 358, False)
    cement(m)
    gardens(m)
    chimneys(m)
    return m


if __name__ == '__main__':
    print(write(build(), Path(__file__).resolve().parents[2] / 'godot/data/exemplar_maps'))
