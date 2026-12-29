"""Stock-only clear/write word stores and pulse instrumentation.

The public memory() draws exclusively on an exemplar Map. The CLI emits
the very same Play cells as a compact diagnostic input for foundry_memory.gd.
"""
from kit import Map, AM, CY, EDGE, LG, LA, MATTE, SOOT, SCORED, rects
from foundry_logic import east, south, cross, pad, mark, XOR, AND, EAST

DELAY = 'delay-cell'
SEAL = 'seal-relay'
BITS = 4
PITCH = 136


def qualify(p, x, y):
    """A short glitch cannot write. W must still be high 14 lane steps later."""
    south(p, x, y, y+10)
    east(p, x, y+6, x+4)
    p.rect(x+5, y+6, 1, 1, DELAY)
    south(p, x+5, y+6, y+9)
    east(p, x, y+10, x+4)
    p.rect(x+5, y+10, 1, 1, AND)


def bank(m, x, y, idx):
    p, d = m.P, m.D
    c, w, q = y+33, y+47, y+78
    for xx, bus, label, ink in ((x+25, c, 'CLR', AM), (x+88, w, 'WR', CY)):
        pad(m, xx, c-5, False, '', ink)
        d.text(xx-6*len(label), y+3, label, ink, 2)
        south(p, xx, c-4, bus)
        east(p, xx, bus, x+665)
    cross(p, x+88, c)
    for bit in range(BITS):
        a = x+174+bit*PITCH
        t, s, r = a+29, a+10, a+43
        east(p, a, y+9, t)
        south(p, t, y+9, q)
        for col in (a, t):
            cross(p, col, c)
            cross(p, col, w)
        south(p, r, c, w+4)
        cross(p, r, w)
        south(p, s, w, w+4)
        for col in (s, r):
            qualify(p, col, w+4)
        south(p, s+5, w+14, q)
        east(p, s+5, q, t-1)
        p.rect(t, q, 1, 1, AND)
        east(p, t, q, r+4)
        south(p, r+5, w+14, q-1)
        p.rect(r+5, q, 1, 1, SEAL)
        east(p, r+5, q, r+20)
        mark(m, r+20, q, 28, 17, LG if idx == 0 else LA)


def once(m, x, y, label):
    """Moist Cell under a pad sends one event per wetting, even when held."""
    pad(m, x, y, False, '', CY)
    m.D.text(x-21 if label=='ZERO' else x-18, y-29, label, CY, 2)
    m.P.rect(x-2, y, 5, 1, EDGE).rect(x, y, 1, 1, 'moist-cell')


def counter(m, x, y):
    p, d = m.P, m.D
    clk, q = y+54, y+87
    # One-shot clear generates a long command. A short command counts.
    once(m, x+25, y+36, 'ZERO')
    south(p, x+25, y+37, clk)
    east(p, x+25, y+42, x+30)
    p.rect(x+31, y+42, 3, 1, DELAY)
    east(p, x+33, y+42, x+38)
    south(p, x+38, y+42, clk-1)
    east(p, x+25, clk, x+37)
    p.rect(x+38, clk, 1, 1, SEAL)
    once(m, x+77, y+36, 'STEP')
    south(p, x+77, y+37, clk)
    east(p, x+38, clk, x+76)
    # Q0 (vertical) AND AUTO (horizontal) clocks a tile with a refractory period.
    pad(m, x+128, y+36, True, '', AM)
    d.text(x+115, y+7, 'AUTO', AM, 2)
    east(p, x+128, y+37, x+173)
    south(p, x+174, y-3, y+36)
    p.rect(x+174, y+37, 1, 1, AND)
    east(p, x+174, y+37, x+179)
    p.rect(x+180, y+37, 1, 1, DELAY)
    east(p, x+180, y+37, x+185)
    south(p, x+185, y+37, clk)
    # An input edge may briefly make Q0 high while A0 and B0 settle.
    # Require the direct permission again when the delayed pulse arrives.
    south(p, x+176, y+37, y+43)
    east(p, x+176, y+43, x+184)
    p.rect(x+185, y+43, 1, 1, AND)
    east(p, x+77, clk, x+184)
    east(p, x+185, clk, x+628)
    # Starter bypasses the previous-stage gate. Each later pulse advances
    # only into a stage whose predecessor was already high on its arrival.
    for i in range(8):
        u = x+211+i*53
        south(p, u, clk, q)
        if i:
            p.rect(u, q, 1, 1, AND)
        east(p, u, q, u+4)
        p.rect(u+5, q, 1, 1, DELAY)
        east(p, u+5, q, u+10)
        south(p, u+11, clk, q-1)
        p.rect(u+11, q, 1, 1, 'fork-relay')
        east(p, u+11, q, u+23)
        qualify(p, u+19, clk)
        south(p, u+24, clk+10, q-1)
        p.rect(u+24, q, 1, 1, SEAL)
        east(p, u+24, q, u+52 if i<7 else u+35)
        # Thermometer -> binary. Plane j toggles every 2**j stages.
        tap = u+32
        south(p, tap, q, y+160)
        for j in range(4):
            row = y+114+j*15
            if i==0:
                east(p, tap-7, row, x+644)
            if (i+1) % (1<<j) == 0:
                p.rect(tap, row, 1, 1, XOR)
                south(p, tap-2, row, row+2)
                east(p, tap-2, row+2, tap-1)
                p.rect(tap, row+2, 1, 1, XOR)
            else:
                cross(p, tap, row)
    for j in range(4):
        mark(m, x+644, y+114+j*15, 24, 8, LA)


def command_tape(m, x, y):
    """Four 8-cell delay sections. A zero or step enters at the west end."""
    p, d = m.P, m.D
    d.rect(x+6, y+65, 179, 103, MATTE).rect(x+8, y+67, 175, 99, SOOT)
    d.text(x+13, y+76, 'CMD', CY, 2)
    d.text(x+13, y+97, 'TAPE', CY, 2)
    d.text(x+13, y+123, 'HAND', EDGE, 2)
    d.text(x+13, y+144, 'ONLY', EDGE, 2)
    south(p, x+77, y+54, y+91)
    for j in range(4):
        col = x+77+j*25
        p.rect(col+1, y+91, 8, 1, DELAY)
        east(p, col+8, y+91, col+25 if j<3 else col+13)
        south(p, col+13, y+91, y+126)
        d.rect(col+3, y+124, 21, 32, EDGE).rect(col+4, y+125, 19, 30, MATTE)
        p.rect(col+6, y+127, 15, 26, LG)
        d.text(col+8, y+71, str(j+1), CY, 2)


def register_frames(m, x, y, idx):
    d = m.D
    ink = CY if idx == 0 else AM
    d.rect(x+4, y, 680, 1, MATTE)
    d.rect(x+7, y+54, 154, 42, MATTE).rect(x+10, y+57, 148, 36, SOOT)
    d.rect(x+13, y+61, 4, 28, ink)
    d.text(x+23, y+64, 'RAM '+('A' if idx==0 else 'B'), CY, 3)
    d.rect(x+122, y+64, 27, 4, ink)
    d.rect(x+122, y+71, 27, 4, ink if idx else MATTE)
    d.rect(x+58, y+4, 1, 28, EDGE)
    for bit in range(BITS):
        a = x+174+bit*PITCH
        d.rect(a+1, y+2, 126, 96, MATTE).rect(a+4, y+4, 120, 92, SOOT)
        d.rect(a+5, y+29, 118, 22, SCORED)
        d.rect(a+5, y+95, 118, 2, ink)
        d.text(a+39, y+9, 'D'+str(bit), EDGE, 2)
        d.text(a+82, y+9, str(1<<bit), CY, 2)
        d.text(a+65, y+54, ('A' if idx==0 else 'B')+str(bit), ink, 2)
        for off in (8, 112):
            d.rect(a+off, y+18, 3, 3, EDGE)


def count_frames(m, x, y):
    p, d = m.P, m.D
    d.rect(x+4, y+1, 681, 2, EDGE)
    for div in (54, 110, 167):
        d.rect(x+div, y+8, 1, 35, EDGE)
    d.text(x+187, y+17, 'Q0', CY, 1)
    d.text(x+223, y+10, '8 STEP', CY, 3)
    d.text(x+350, y+17, 'COUNT', CY, 2)
    d.text(x+446, y+17, 'LSB AT TOP', AM, 2)
    d.text(x+605, y+17, 'CLK', CY, 2)
    p.rect(x+601, y+42, 42, 11, LA)
    for i in range(8):
        u = x+211+i*53
        d.rect(u-2, y+57, 51, 115, MATTE).rect(u, y+59, 47, 115, SOOT)
        d.rect(u+31, y+57, 17, 119, SCORED)
        d.text(u+1, y+164, str(i+1), EDGE, 1)
        # One dark cell between the stage lamps and their unlatched inputs.
        p.rect(u+33, y+94, 2, 1, LG)
        p.rect(u+35, y+91, 11, 14, LG)
        for j in range(4):
            if (i+1) % (1<<j) == 0:
                d.rect(u+31, y+111+j*15, 8, 7, AM)
    for j in range(4):
        d.text(x+676, y+110+j*15, str(1<<j), CY, 1)
    command_tape(m, x, y)


def program(m, x, y, toggles=(2, 5)):
    """Toggle the horizontal output at selected count transitions.

    Each crossing still restores the southbound stage. Replacing only the
    east correction with a Diode passes H XOR V instead of cancelling V.
    """
    p, d = m.P, m.D
    row = y+108
    east(p, x+236, row, x+680)
    for i in range(8):
        tap = x+243+53*i
        cross(p, tap, row)
        d.rect(tap, row-2, 5, 5, CY).rect(tap+1, row-1, 3, 3, MATTE)
        if i+1 in toggles:
            p.rect(tap+2, row, 1, 1, EAST)
    d.text(x+642, y+63, 'PGM', CY, 2)
    d.rect(x+641, y+80, 37, 22, EDGE).rect(x+643, y+82, 33, 18, MATTE)
    p.rect(x+645, y+84, 29, 14, LG).rect(x+659, y+98, 1, 10, LG)


def memory(m, x=40, y=458):
    for bit in range(BITS):
        south(m.P, x+174+bit*PITCH, y-1, y+201)
    for idx in range(2):
        register_frames(m, x, y+idx*103, idx)
        bank(m, x, y+idx*103, idx)
    counter(m, x, y+204)
    count_frames(m, x, y+204)
    program(m, x, y+204)


if __name__ == '__main__':
    import json
    from pathlib import Path
    m = Map('memory', 'Memory bench', 768, 512, version=2)
    memory(m, 40, 48)
    for bit in range(BITS):
        pad(m, 214+PITCH*bit, 23, False, '')
        south(m.P, 214+PITCH*bit, 24, 47)
    path = Path('build/foundry-memory.json')
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(rects(m.P.a & 65535)), encoding='utf-8')
