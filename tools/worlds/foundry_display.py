"""A physical two-to-four decoder and 100-link character ROM.

Each of 25 pixels receives four horizontal one-hot buses. Pull the cancellation
diode from a crossing to admit that bus to the descending pixel lead. The
geometry is the entire program. The display has no runtime script.
"""
from kit import AM, CY, EDGE, LA, LG, MATTE, SCORED, SOOT
from foundry_logic import SUB, LOGIC, CARRY, AND, MASK, east, south, cross

LEFT = 1262
RAILS = (1279, 1295, 1311, 1327)
NAMES = ('XNOR', 'XOR', 'SUB', 'ADD')
GLYPHS = (
    ('.....', '#####', '.....', '#####', '.....'),
    ('#...#', '.#.#.', '..#..', '.#.#.', '#...#'),
    ('.....', '.....', '#####', '.....', '.....'),
    ('..#..', '..#..', '#####', '..#..', '..#..'),
)


def _decoder(m):
    p, d = m.P, m.D
    east(p, LEFT-1, SUB, 1380)
    east(p, LEFT-1, LOGIC, 1448)
    for i, x in enumerate(RAILS):
        south(p, x, SUB, 376)
        cross(p, x, LOGIC)
        south(p, x-5, LOGIC, 183)
        if i >= 2:
            # Both arithmetic modes require !BIT. Each reference has a
            # single sealed three-by-three brine charge and a live probe.
            p.rect(x-13, 181, 5, 5, EDGE).rect(x-12, 182, 3, 3, 'brine')
            p.rect(x-9, 183, 1, 1, 'brine-probe')
            east(p, x-9, 183, x-6)
            p.rect(x-5, 183, 1, 1, MASK)
        east(p, x-5, 183, x-1)
        p.rect(x, 183, 1, 1, AND if i % 2 == 0 else MASK)
        d.text(x-4, 136, str(3-i), EDGE, 1)
    for y, label, lens, ink in ((SUB, 'INV', LA, AM), (LOGIC, 'BIT', LG, CY)):
        p.rect(1356, y+1, 24, 8, lens)
        d.text(1390, y+1, label, ink, 1)
    # The farthest tap leaves first. This keeps the lower lamp faces away
    # from all but their own vertical feed.
    for i, x in enumerate(RAILS):
        y, out = 191 + 8*i, 1466 - 35*i
        east(p, x, y, out)
        for other in RAILS[i+1:]:
            cross(p, other, y)
        south(p, out, y, 219)
        d.rect(out-14, 218, 29, 17, SCORED).rect(out-13, 219, 27, 15, MATTE)
        p.rect(out-12, 220, 25, 13, LG if i < 2 else LA)
        d.text(out-3*len(NAMES[i]), 236, NAMES[i], CY if i < 2 else AM, 1)


def _carry(m):
    p, d = m.P, m.D
    east(p, LEFT-1, CARRY, 1461)
    for x in RAILS:
        cross(p, x, CARRY)
    # G from the last bit can be high during XOR/XNOR. Suppress it when
    # BIT is high so C8 unambiguously means carry or unsigned no-borrow.
    south(p, 1448, LOGIC, CARRY-1)
    cross(p, 1448, 191)
    p.rect(1448, CARRY, 1, 1, MASK)
    south(p, 1461, CARRY, 268)
    d.rect(1438, 266, 45, 45, SCORED).rect(1440, 268, 41, 41, MATTE)
    p.rect(1442, 269, 37, 38, LA)
    d.text(1449, 316, 'C8', AM, 2)
    d.text(1452, 338, 'ADD', EDGE, 1)
    d.text(1446, 348, 'CARRY', AM, 1)
    d.text(1452, 364, 'SUB', EDGE, 1)
    d.text(1443, 374, 'A >= B', AM, 1)


def _matrix(m, glyphs):
    p, d = m.P, m.D
    for row in range(5):
        top = 253 + 27*row
        for col in range(5):
            x = 1345 + 19*col
            south(p, x, top-1, top+18)
            d.rect(x-8, top+18, 17, 8, SCORED)
            p.rect(x-7, top+19, 15, 6, LG)
        for i, rail in enumerate(RAILS):
            y = top + 5*i
            east(p, rail, y, 1423)
            for other in RAILS[i+1:]:
                cross(p, other, y)
            for col in range(5):
                x = 1345 + 19*col
                cross(p, x, y)
                if glyphs[i][row][col] == '#':
                    p.rect(x-1, y+2, 1, 1, 0)
            d.rect(1266, y, 5, 2, CY if i < 2 else AM)
        d.text(1281, top+19, f'R{row}', EDGE, 1)


def display(m, glyphs=GLYPHS):
    """Take INV, BIT and carry east from x=1261 at rows 154, 170 and 246."""
    d = m.D
    d.rect(LEFT, 106, 225, 285, MATTE).rect(LEFT+3, 109, 219, 279, SOOT)
    d.rect(LEFT+3, 110, 219, 21, 'carbon-fibre')
    d.text(1274, 113, 'GLYPH ROM', CY, 2)
    d.text(1418, 113, '5X5', AM, 2)
    _decoder(m)
    _carry(m)
    _matrix(m, glyphs)


if __name__ == '__main__':
    import json
    from pathlib import Path
    from kit import Map, rects
    from foundry_logic import pad

    bench = Map('display', 'Decoder and ROM', 1536, 512, version=2)
    for y in (SUB, LOGIC, CARRY):
        pad(bench, 1244, y, False, '')
        east(bench.P, 1244, y, LEFT-1)
    display(bench)
    path = Path('build/foundry-display.json')
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(rects(bench.P.a)), encoding='utf-8')
