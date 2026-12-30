"""Oil-set operands and four native, event-driven, registered additions.

Input is an eastbound Diode signal at (x-1,y+14). The arithmetic flow
runs east for carry and south for registered state. No callback or state
precharge is needed. Run this file to export a bench for the native test.
"""
from kit import Map, AM, CY, EDGE, LG, LA, MATTE, SOOT, SCORED, rects
from foundry_logic import east, south, cross, mark, XOR, AND, MASK
from foundry_memory import DELAY, SEAL, qualify

WIDTH, HEIGHT = 720, 300
BITS = 8
PITCH = 58
RISE = 70
FIRST = 132
SHIFT = 28
START = 9
FEEDS = (7, 21, 64, 69)
PRICE = (41, 59, 58, 67)


def oil(m, x, y, high, pulse=False):
    """Wet the radius-two socket centred on (x,y-3)."""
    p = m.P
    m.D.rect(x-6, y-7, 13, 11, AM if pulse else CY).rect(x-5, y-6, 11, 9, SOOT)
    p.rect(x-4, y-7, 9, 9, EDGE)
    for dy, r in enumerate((0, 1, 2, 1, 0)):
        p.rect(x-r, y-5+dy, r*2+1, 1, 'oil' if high else 0)
    p.rect(x, y, 1, 1, 'moist-cell' if pulse else 'oil-float')
    p.rect(x, y+1, 1, 1, XOR)


def stretch(p, x, y):
    """Turn one short pulse into a bounded command via a delayed reset."""
    east(p, x, y, x+3)
    p.rect(x+4, y, 3, 1, DELAY)
    east(p, x+6, y, x+11)
    south(p, x+11, y, y+4)
    south(p, x, y, y+5)
    east(p, x, y+5, x+10)
    p.rect(x+11, y+5, 1, 1, SEAL)


def stage(m, x, y, n):
    """Select the next unspent row. A long pulse clears the queue."""
    p = m.P
    c = x+34
    t = c+26+16*n
    south(p, c, y, y+(RISE if n<3 else 21))
    # Compare the original level and a delayed copy for a long command.
    east(p, c, y, c+3)
    p.rect(c+4, y, 1, 1, DELAY)
    east(p, c+4, y, c+9)
    south(p, c+9, y, y+4)
    east(p, c, y+5, c+8)
    p.rect(c+9, y+5, 1, 1, AND)
    east(p, c+9, y+5, c+12)
    stretch(p, c+12, y+5)
    east(p, c+23, y+10, t+41)
    if n:
        south(p, t, y-3, y+17)
        cross(p, t, y+10)
    # Only a short command can advance. It must see the previous Seal high.
    east(p, c, y+13, c+12)
    south(p, c+12, y+13, y+17)
    east(p, c, y+18, c+3)
    p.rect(c+4, y+18, 1, 1, DELAY)
    east(p, c+4, y+18, c+11)
    p.rect(c+12, y+18, 1, 1, MASK)
    east(p, c+12, y+18, t+4)
    if n:
        p.rect(t, y+18, 1, 1, AND)
    # Set the stage-complete flag after admitting the pulse to WRITE.
    p.rect(t+5, y+18, 1, 1, DELAY)
    east(p, t+5, y+18, t+10)
    south(p, t+11, y+10, y+17)
    p.rect(t+11, y+18, 1, 1, SEAL)
    east(p, t+11, y+18, t+16)
    south(p, t+2, y+18, y+23)
    east(p, t+2, y+23, t+10)
    south(p, t+11, y+18, y+22)
    p.rect(t+11, y+23, 1, 1, MASK)
    east(p, t+11, y+23, t+23)
    south(p, t+16, y+18, y+RISE-3)
    cross(p, t+16, y+23)
    stretch(p, t+23, y+23)
    # Separate rising command paths reach every data and reset gate.
    south(p, t+41, y+10, y+34)
    east(p, t+41, y+34, x+672)
    south(p, t+34, y+28, y+41)
    east(p, t+34, y+41, x+672)
    mark(m, t+16, y+50, 13, 9, LA)


def add_bit(m, a, y, bit, n, initial, ingredient, lamp):
    """A single full adder, followed by a qualified reset and sample."""
    p = m.P
    b, prop, gen = a+14, a+21, a+28
    if n:
        south(p, a, y-RISE+61, y+18)
    else:
        oil(m, a, y+2, initial & (1<<bit))
        south(p, a, y+3, y+18)
    oil(m, b, y+2, ingredient & (1<<bit))
    south(p, b, y+3, y+61)
    east(p, b, y+6, gen)
    south(p, gen, y+6, y+25)
    east(p, a, y+11, gen-1)
    cross(p, b, y+11)
    p.rect(gen, y+11, 1, 1, AND)
    east(p, a, y+18, prop)
    p.rect(b, y+18, 1, 1, XOR)
    south(p, prop, y+18, y+24)
    cross(p, b, y+25)
    p.rect(prop, y+25, 1, 1, AND)
    p.rect(gen, y+25, 1, 1, XOR)
    south(p, a+7, y+25, y+30)
    east(p, a+7, y+30, b-1)
    # The Q wire drops through both rows. The north port of the Seal
    # receives RESET while its west port receives qualified DATA AND WRITE.
    cross(p, b, y+34)
    cross(p, b, y+41)
    s, r = b-10, b+9
    south(p, s, y+41, y+45)
    south(p, r, y+34, y+45)
    cross(p, r, y+41)
    for col in (s, r):
        qualify(p, col, y+45)
        south(p, col+5, y+55, y+60)
    south(p, s+5, y+60, y+61)
    east(p, s+5, y+61, b-1)
    p.rect(b, y+61, 1, 1, AND)
    east(p, b, y+61, a+SHIFT-1)
    p.rect(a+SHIFT, y+61, 1, 1, SEAL)
    east(p, a+SHIFT, y+61, a+SHIFT+4)
    mark(m, a+SHIFT+4, y+61, 17, 7, lamp)


def frame(m, x, y, label):
    """Keep the dress behind Play. The small brass tags denote bit weights."""
    b, d = m.B, m.D
    cool = label == 'PRICE'
    metal = 'steel-plate@steel-teal' if cool else 'steel-plate@steel-burnt'
    ink = CY if cool else AM
    dark = 'wet-asphalt'
    b.rect(x, y, WIDTH, HEIGHT, MATTE).rect(x+2, y+2, WIDTH-4, HEIGHT-4, dark)
    d.rect(x+1, y+1, 6, 10, ink)
    d.text(x+42, y, label, ink, 2)
    d.text(x+106, y+2, 'A + B', EDGE, 1)
    d.text(x+6, y+19, 'ZERO', AM, 1)
    for i in range(4):
        row = y+14+i*RISE
        a = x+FIRST+i*SHIFT
        b.rect(x+2, row+14, 26, 49, metal)
        d.text(x+7, row+24, str(i+1), ink, 3)
        d.rect(x+5, row+55, 18, 3, EDGE)
        b.rect(x+36, row+32, 39+i*16, 36, MATTE)
        d.text(x+39, row+37, 'LOAD', ink, 1)
        d.text(x+39, row+52, 'HOLD', EDGE, 1)
        for bit in range(BITS):
            j = a+bit*PITCH
            d.rect(j-6, row-6, 56, 69, metal)
            d.rect(j-4, row-4, 52, 65, dark)
            d.rect(j-4, row+23, 52, 5, MATTE)
            d.rect(j-4, row+33, 52, 10, SCORED)
            d.text(j+33, row-2, str(1<<bit), ink, 1)
            d.text(j+35, row+10, 'B'+str(bit), EDGE, 1)
            d.rect(j+31, row+53, 20, 1, ink)
        d.text(x+683, row+10, 'C8', ink, 2)
        mark(m, x+672, row+25, 26, 8, LA if cool else LG)
        d.rect(x+681, row+38, 21, 15, metal)
        d.text(x+686, row+42, 'S'+str(i+1), EDGE, 1)
    d.rect(x+3, y+293, 714, 3, metal)


def accumulator(m, x, y, initial=START, feeds=FEEDS, label='HEAT'):
    """Clock from the west. Oil ZERO on top adds a long clear command."""
    if len(feeds)!=4 or any(not 0 <= v < 256 for v in (initial, *feeds)):
        raise ValueError('The accumulator takes one initial byte and four ingredient bytes')
    if m.version!=2 or x<0 or y<0 or x+WIDTH>m.w or y+HEIGHT>m.h:
        raise ValueError('The accumulator needs 720 by 300 cells in a version-2 map')
    frame(m, x, y, label)
    p = m.P
    oil(m, x+20, y+7, False, pulse=True)
    # The short path from the Moist Cell sets the reset one-shot.
    stretch(p, x+20, y+8)
    east(p, x-1, y+14, x+34)
    p.rect(x+31, y+14, 1, 1, XOR)
    for n, number in enumerate(feeds):
        row = y+14+RISE*n
        stage(m, x, row, n)
        a = x+FIRST+SHIFT*n
        east(p, a-2, row+25, x+672)
        for bit in range(BITS):
            add_bit(m, a+PITCH*bit, row, bit, n, initial, number, LG if label=='PRICE' else LA)


if __name__ == '__main__':
    import json
    from pathlib import Path
    path = Path('build/acc-v2')
    path.mkdir(exist_ok=True, parents=True)
    for label, initial, feeds in (('HEAT', START, FEEDS), ('PRICE', 5, PRICE)):
        bench = Map('acc-v2', 'Delivery additions', 800, 352, version=2)
        accumulator(bench, 40, 24, initial, feeds, label)
        oil(bench, 16, 31, False, pulse=True)
        south(bench.P, 16, 32, 38)
        east(bench.P, 16, 38, 39)
        (path / (label+'.json')).write_text(json.dumps(rects(bench.P.a & 65535)), encoding='utf8')
