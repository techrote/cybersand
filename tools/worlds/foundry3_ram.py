"""The Foundry III 4 x 4 shared-address RAM, authored entirely on Play.

North accepts pulse pairs (ONE, ZERO). The selected four-bit word leaves
south. Address and master CLEAR enter from the west as held levels.
"""
from kit import Map, AM, CY, EDGE, LG, LA, MATTE, SOOT, SCORED, rects
from foundry_logic import AND, MASK, XOR, east, south, cross, mark
from foundry_memory import SEAL, qualify
from foundry2_accumulator import oil, stretch
from foundry2_control import ref

WIDTH, HEIGHT = 640, 432
PITCH = 136
ONE = 132
ZERO = 156
OUT = 204
A0, A1, CLEAR = 20, 36, 52
FIRST, RISE = 76, 80


def decoder(m, x, y, n):
    """One shared word select, high for exactly one settled binary address."""
    p = m.P
    ref(p, x+12, y)
    east(p, x+12, y, x+628)
    for bit, pin in enumerate((x+25, x+52)):
        east(p, pin, y-9, pin+10)
        south(p, pin+10, y-9, y-1)
        cross(p, pin, y)
        p.rect(pin+10, y, 1, 1, AND if n & (1<<bit) else MASK)
    cross(p, x+84, y)
    east(p, x+84, y+9, x+628)
    south(p, x+70, y, y+44)
    p.rect(x+58, y+24, 12, 19, LG)


def bit_cell(m, r, y):
    """One retained cell. The read tap is isolated from the storage gates."""
    p = m.P
    s, q = r-24, r+37
    for pin in (s, r, q):
        cross(p, pin, y)
        cross(p, pin, y+9)
    for dx, stop in ((5,31), (13,19), (29,52)):
        south(p, r+dx, y, y+stop-1)
        cross(p, r+dx, y+9)
    # A tagged ZERO pulse opens the reset leg. Master CLEAR bypasses
    # the address using the same long-pulse qualifier.
    east(p, r, y+19, r+12)
    cross(p, r+5, y+19)
    p.rect(r+13, y+19, 1, 1, AND)
    south(p, r+13, y+19, y+28)
    east(p, r+13, y+28, r+19)
    south(p, r+20, y+9, y+27)
    p.rect(r+20, y+28, 1, 1, XOR)
    # ONE crosses the unbroken ZERO rail before pulse qualification.
    east(p, s, y+31, r+4)
    cross(p, r, y+31)
    p.rect(r+5, y+31, 1, 1, AND)
    for col, start in ((r+5,31), (r+20,28)):
        south(p, col, y+start, y+36)
        qualify(p, col, y+36)
        south(p, col+5, y+46, y+51)
    south(p, r+10, y+51, y+52)
    east(p, r+10, y+52, r+24)
    p.rect(r+25, y+52, 1, 1, SEAL)
    south(p, r+25, y+52, y+69)
    p.rect(r+4, y+57, 21, 13, LA)
    # Read only the selected Seal. XOR sums the four mutually exclusive
    # selected contributions into one southbound bit.
    east(p, r+25, y+52, r+28)
    p.rect(r+29, y+52, 1, 1, AND)
    east(p, r+29, y+52, q-1)


def dress(m, x, y):
    """Teal input stencils, numbered row doors and isolated amber stores."""
    b, d = m.B, m.D
    cold, warm = "steel-plate@steel-teal", "steel-plate@steel-burnt"
    dark = "carbon-fibre"
    b.rect(x, y, WIDTH, HEIGHT, MATTE).rect(x+3, y+3, WIDTH-6, HEIGHT-6, SOOT)
    d.rect(x+4, y+4, WIDTH-8, 55, dark).rect(x+4, y+392, WIDTH-8, 36, dark)
    for label, dy in (("A0", A0), ("A1", A1), ("CLR", CLEAR)):
        d.text(x+4, y+dy-10, label, AM if dy == CLEAR else CY, 1)
    d.text(x+88, y+13, "RAM", EDGE, 2)
    d.text(x+88, y+35, "4X4", CY, 2)
    d.text(x+12, y+404, "READ", CY, 2)
    for n in range(4):
        line = y+FIRST+n*RISE
        metal = warm if n%2 else cold
        b.rect(x+5, line-4, 630, 77, metal)
        d.rect(x+3, line+13, 76, 58, dark)
        d.text(x+5, line+23, str(n), EDGE, 3)
        d.text(x+7, line+52, f"{n:02b}", CY, 1)
        d.rect(x+55, line+21, 18, 25, MATTE)
        d.text(x+56, line+51, "SEL", CY, 1)
        for bit in range(4):
            tile = x+97+PITCH*bit
            d.rect(tile, line+13, 126, 58, SOOT)
            d.rect(tile+4, line+17, 32, 50, MATTE)
            d.text(tile+11, line+24, str(1<<bit), AM, 3)
            d.rect(tile+8, line+54, 23, 3, metal)
            d.rect(tile+71, line+54, 27, 18, EDGE)
            d.rect(tile+73, line+56, 23, 14, dark)
    for bit in range(4):
        at = x+bit*PITCH
        d.rect(at+187, y+10, 43, 37, cold)
        d.text(at+193, y+20, "D"+str(bit), CY, 2)
        for pin, lamp, label in ((ONE, LG, "1"), (ZERO, LA, "0")):
            mark(m, at+pin+11, y+29, 12, 11, lamp)
            d.text(at+pin+17, y+40, label, CY if pin == ONE else AM, 1)
        d.text(at+165, y+404, "Q"+str(bit), EDGE, 2)


def ram(m, x, y):
    """Place a relocatable 640 by 432 rack. External pins are one cell away."""
    if m.version != 2 or x < 0 or y < 0 or x+WIDTH > m.w or y+HEIGHT > m.h:
        raise ValueError("RAM needs 640 by 432 cells in a version-2 map")
    p = m.P
    dress(m, x, y)
    last = y+FIRST+3*RISE
    for pin, dy in ((25,A0), (52,A1), (84,CLEAR)):
        east(p, x-1, y+dy, x+pin)
        south(p, x+pin, y+dy, last+9)
    cross(p, x+25, y+A1)
    for pin in (25,52):
        cross(p, x+pin, y+CLEAR)
    for bit in range(4):
        at = x+bit*PITCH
        for pin in (at+ONE, at+ZERO):
            south(p, pin, y-1, y+5)
            stretch(p, pin, y+5)
            south(p, pin+11, y+10, last+34)
        south(p, at+OUT, y+FIRST-5, y+HEIGHT-1)
        mark(m, at+OUT, y+411, 18, 15, LG)
    for n in range(4):
        top = y+FIRST+n*RISE
        decoder(m, x, top, n)
        for bit in range(4):
            bit_cell(m, x+ZERO+11+PITCH*bit, top)


if __name__ == "__main__":
    import json
    from pathlib import Path
    bench = Map("ram3", "Four words", 704, 480, version=2)
    x, y = 40, 32
    ram(bench, x, y)
    for dy in (A0, A1, CLEAR):
        oil(bench, 16, y+dy, False)
        east(bench.P, 16, y+dy, x-1)
    for bit in range(4):
        for pin in (ONE,ZERO):
            col = x+pin+bit*PITCH
            oil(bench, col, 11, False, pulse=True)
            bench.P.rect(col, 12, 1, y-12, "synaptech")
    folder = Path("build/ram3")
    folder.mkdir(exist_ok=True,parents=True)
    (folder/"fixture.json").write_text(json.dumps(rects(bench.P.a & 65535)),encoding="utf8")
