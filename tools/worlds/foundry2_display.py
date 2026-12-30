"""Delivery counter display. The 360 contacts are the only frame storage.

matrix(m,x,y) fits in 668 by 300. Eight thermometer bits enter at
(x+12+53*i,y-1). Each pair decodes one count. Its vertical line joins
one horizontal line per pixel at a replaceable Diode Plate or Odd Gate.
"""
from kit import AM, CY, EDGE, LA, LG, MATTE, SCORED, SOOT
from foundry_logic import EAST, MASK, XOR, cross, east, south

# The high bit is on the left of each field. The right field shows a
# crucible being charged. Its full state changes to a check on delivery 8.
DIGITS = (
    (7, 5, 5, 5, 7), (2, 6, 2, 2, 7), (7, 1, 7, 4, 7),
    (7, 1, 7, 1, 7), (5, 5, 7, 1, 1), (7, 4, 7, 1, 7),
    (7, 4, 7, 5, 7), (7, 1, 2, 2, 2), (7, 5, 7, 5, 7),
)
CHARGE = (
    (0, 0, 17, 17, 14), (4, 0, 17, 17, 14), (0, 4, 17, 17, 14),
    (0, 0, 21, 17, 14), (0, 0, 17, 21, 14), (4, 0, 17, 31, 14),
    (0, 4, 17, 31, 14), (0, 0, 31, 31, 14), (0, 1, 2, 20, 8),
)
FRAMES = tuple(tuple((digit << 5) | image for digit, image in zip(d, c))
               for d, c in zip(DIGITS, CHARGE))


def _decode(m, x, y):
    """T[n] AND NOT T[n+1]. The end points use constant one and zero."""
    p, d = m.P, m.D
    p.rect(x+2, y+13, 5, 5, EDGE).rect(x+3, y+14, 3, 3, 'brine')
    p.rect(x+6, y+15, 1, 1, 'brine-probe')
    east(p, x+6, y+15, x+11)
    for n in range(9):
        rail = x+12+53*n
        if n < 8:
            south(p, rail, y-1, y+14)
            east(p, rail, y+4, rail+47)
            south(p, rail+47, y+4, y+15)
            east(p, rail+47, y+15, rail+52)
        p.rect(rail, y+15, 1, 1, MASK)
        south(p, rail, y+15, y+236)
        # One lamp per selected frame. Keep this well below the bypass.
        d.rect(rail+2, y+19, 34, 21, SOOT)
        d.rect(rail+2, y+19, 17, 21, SCORED)
        p.rect(rail+1, y+28, 3, 1, LG)
        p.rect(rail+4, y+21, 13, 17, LG)
        d.text(rail+23, y+22, str(n), CY, 2)


def _row(m, x, top, words):
    p, d = m.P, m.D
    # Fold eight 4-pitch outputs into a flat ribbon. Diode Plates only
    # read west, so all eight can touch. The longest wire leaves first,
    # keeping every vertical turn clear of its neighbour's west port.
    for lane in range(8):
        line, head = top+4*lane, x+470+26*(7-lane)
        bend, flat = x+454-2*lane, top+21+lane
        east(p, x+6, line, bend)
        if flat > line:
            south(p, bend, line, flat)
        east(p, bend, flat, head)
        south(p, head, flat, top+31)
        for n, word in enumerate(words):
            rail = x+12+53*n
            cross(p, rail, line)
            # Change only the east correction. The south correction keeps
            # the original frame bit for every lower pixel.
            if word & (1 << lane):
                p.rect(rail+2, line, 1, 1, EAST)
            d.rect(rail+1, line-1, 3, 3, CY if lane < 5 else AM)
        d.rect(head-12, top+31, 25, 28, SCORED)
        p.rect(head-11, top+32, 23, 26, LA if lane >= 5 else LG)


def matrix(m, x, y, frames=FRAMES):
    """Paint nine 8×5 bitmaps. Supply five row bytes per frame, MSB west."""
    assert len(frames) == 9 and all(len(f) == 5 and all(0 <= b <= 255 for b in f) for f in frames)
    d = m.D
    d.rect(x, y, 668, 300, MATTE).rect(x+3, y+2, 662, 295, SOOT)
    d.rect(x+457, y+42, 208, 252, 'carbon-fibre')
    d.rect(x+534, y+42, 2, 252, EDGE)
    d.text(x+481, y+9, 'CHARGE', AM, 3)
    d.text(x+600, y+10, '8X5', CY, 3)
    d.rect(x+481, y+35, 174, 2, SCORED)
    _decode(m, x, y)
    for row in range(5):
        top = y+46+40*row
        d.rect(x+5, top-3, 437, 35, MATTE)
        _row(m, x, top, [f[row] for f in frames])
        d.rect(x+445, top+30, 10, 10, MATTE)
        d.text(x+448, top+32, str(row), EDGE, 1)
    d.rect(x+7, y+244, 439, 48, 'carbon-fibre')
    d.text(x+15, y+250, 'PATCH ROM', CY, 2)
    d.text(x+144, y+250, 'RADIUS 0', EDGE, 2)
    d.text(x+259, y+250, '294 ON', AM, 2)
    d.text(x+347, y+250, '297 OFF', EDGE, 2)
    d.rect(x+15, y+269, 419, 1, SCORED)
    d.text(x+15, y+274, '9 X 40', EDGE, 2)
    d.text(x+144, y+274, 'TOP WIRE', CY, 2)
    d.text(x+259, y+274, 'RIGHTMOST PIXEL', EDGE, 2)
    d.text(x+466, y+274, 'COUNT', AM, 2)
    d.text(x+563, y+274, 'BATCH', CY, 2)


if __name__ == '__main__':
    import json
    from pathlib import Path
    from kit import Map, rects
    from foundry_logic import pad

    # The test fixture adds eight independent retained inputs. Only these
    # brine pads and ordinary one-cell wiring edits drive the test.
    bench = Map('matrix', 'Delivery matrix', 896, 512, version=2)
    x, y = 132, 184
    for bit in range(8):
        pin = x+12+53*bit
        pad(bench, pin-16, y-22, False, '')
        pad(bench, pin, y-42, False, '')
        east(bench.P, pin-16, y-22, pin-1)
        south(bench.P, pin, y-41, y-23)
        bench.P.rect(pin, y-22, 1, 1, 'seal-relay')
        south(bench.P, pin, y-22, y-1)
    matrix(bench, x, y)
    path = Path('build/matrix-v2/cells.json')
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(rects(bench.P.a)), encoding='utf-8')
