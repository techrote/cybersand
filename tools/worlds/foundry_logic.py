"""Feed-forward byte slices. Every wire and switch is a painted material."""
from kit import AM, CY, EDGE, LA, LG, MATTE, SOOT, SCORED

EAST = 'diode-plate'
XOR = 'odd-gate'
AND = 'coincidence-gate'
MASK = 'fork-relay'
STEP = 136
FIRST = 160
SUB, LOGIC, CARRY = 154, 170, 246


def east(p, x, y, end):
    """Connect the driver at x through end (inclusive)."""
    assert end > x
    p.rect(x+1, y, end-x, 1, EAST)


def south(p, x, y, end):
    """An Odd Gate with an unconnected west port copies its north port."""
    assert end > y
    p.rect(x, y+1, 1, end-y, XOR)


def cross(p, x, y, mix=False):
    """Meet at XOR and undo with two delayed copies. Allow 3 cells each way.

    Inputs and outputs stay on the original axes. mix=True leaves H XOR V
    traveling south, for a broadcast-controlled inverter. For levels only.
    """
    p.rect(x, y, 1, 1, XOR)
    east(p, x, y-2, x+2)
    south(p, x+2, y-2, y)
    if not mix:
        south(p, x-2, y, y+2)
        east(p, x-2, y+2, x-1)
        p.rect(x, y+2, 1, 1, XOR)


def pad(m, x, y, high, label, ink=CY):
    """Replace the 13-cell wet plug (centre x, y-3) with radius 2."""
    p, d = m.P, m.D
    d.rect(x-10, y-12, 21, 18, MATTE).rect(x-7, y-10, 15, 14, ink)
    d.rect(x-6, y-9, 13, 12, SOOT)
    p.rect(x-4, y-7, 9, 9, EDGE)
    for dy, radius in enumerate((0,1,2,1,0)):
        p.rect(x-radius, y-5+dy, 2*radius+1, 1, 'brine' if high else 0)
    p.rect(x-2, y, 5, 1, 'brine-probe').rect(x, y+1, 1, 1, XOR)
    if label:
        d.text(x-6*len(label), y-30, label, ink, 2)


def mark(m, x, y, w, h, stock=LG):
    """Lamp on east face of a vertical/high cell with one-cell baffle."""
    m.D.rect(x+1, y-h//2-2, w+4, h+4, EDGE).rect(x+2, y-h//2-1, w+2, h+2, MATTE)
    m.P.rect(x+1, y, 2, 1, stock).rect(x+3, y-h//2, w, h, stock)


def byte_slice(m, org, bit, a, b):
    p, d = m.P, m.D
    left, right, prop, gen = (org+n for n in (16,54,72,88))
    d.rect(org-3, 100, 131, 304, MATTE).rect(org, 102, 125, 298, SOOT)
    d.rect(org, 145, 125, 33, SCORED)
    d.rect(org, 235, 125, 22, MATTE)
    for i in range(4):
        d.rect(org+4+30*i, 395, 26, 2, CY if bit<4 else AM)
    d.text(org+81, 104, str(1 << bit), CY, 2)
    d.text(org+81, 123, 'BIT '+str(bit), EDGE, 1)
    pad(m, left, 134, a, 'A', CY)
    pad(m, right, 134, b, 'B', AM)
    mark(m, left, 138, 14, 7)
    mark(m, right, 138, 14, 7, LA)
    south(p, left, 134, 211)
    south(p, right, 134, 272)
    for row in (SUB,LOGIC):
        cross(p, left, row)
        cross(p, right, row, mix=row == SUB)
    south(p, org+6, LOGIC, CARRY-1)
    p.rect(org+6, CARRY, 1, 1, MASK)
    # A and B' split twice. G is above P so the eastbound carry can
    # consume P first, followed by G. These terms are mutually exclusive.
    east(p, right, 181, gen)
    south(p, gen, 181, CARRY)
    east(p, left, 192, gen-1)
    cross(p, right, 192)
    p.rect(gen, 192, 1, 1, AND)
    east(p, left, 211, right-1)
    east(p, right, 211, prop)
    south(p, prop, 211, CARRY-1)
    mark(m, gen, 201, 14, 9, LA)
    mark(m, prop, 222, 8, 9)
    d.text(gen+20, 198, 'G', AM, 1)
    d.text(gen+14, 219, 'P', CY, 1)
    # Two copies of P: one for the product, one for the sum.
    cross(p, right, CARRY)
    p.rect(prop, CARRY, 1, 1, AND)
    p.rect(gen, CARRY, 1, 1, XOR)
    south(p, org+38, CARRY, 272)
    east(p, org+38, 272, right-1)
    p.rect(org+99, CARRY+1, 20, 9, LA)
    d.text(org+100, 259, 'C'+str(bit+1), AM, 1)
    d.text(org+5, 276, 'SUM', CY, 2)
    south(p, right, 272, 390)
    # Binary seven-segment. The two right segments share a reference rail,
    # four outer segments light for a zero and the centre stays dark.
    # Keep the right references out of the zero filament's Moore halo.
    east(p, right, 287, gen)
    south(p, gen, 287, 313)
    p.rect(gen-12, 309, 7, 7, EDGE).rect(gen-10, 311, 4, 3, 'brine')
    p.rect(gen-6, 313, 1, 1, 'brine-probe')
    east(p, gen-6, 313, gen-1)
    p.rect(gen, 313, 1, 1, MASK)
    south(p, gen, 313, 329)
    d.rect(org+5, 304, 42, 78, MATTE)
    d.text(org+15, 311, 'Q'+str(bit), CY, 2)
    mark(m, right, 296, 15, 7)
    d.rect(org+64, 321, 56, 65, MATTE).rect(org+67, 324, 50, 59, 'wet-asphalt')
    p.rect(org+111, 312, 7, 7, EDGE).rect(org+113, 314, 3, 3, 'brine')
    p.rect(org+114, 317, 1, 1, 'brine-probe')
    south(p, org+114, 317, 372)
    p.rect(org+72, 330, 33, 5, LA).rect(org+72, 372, 33, 5, LA)
    p.rect(org+72, 335, 5, 37, LA)
    for y in (334,356):
        p.rect(org+108, y, 6, 18, LA)
    d.rect(org+80, 351, 24, 5, SOOT)
    # Independent high lamp. None of the filaments interrupts Q.
    p.rect(right-9, 331, 9, 45, LG)
    for i in range(4):
        p.rect(right-40, 332+i*11, 31, 9, LG)


def arithmetic(m, a=93, b=78, sub=False, logic=False, width=8):
    p, d = m.P, m.D
    end = FIRST + width*STEP
    pad(m, 72, SUB, sub, 'INV', AM)
    pad(m, 116, LOGIC, logic, '', CY)
    d.text(99, 125, 'BIT', CY, 2)
    # Drive out through the east wall at the probe, not from a finish.
    east(p, 72, SUB, end)
    east(p, 116, LOGIC, end)
    south(p, 134, SUB, CARRY)
    cross(p, 134, LOGIC)
    east(p, 134, CARRY, end)
    d.text(49, 191, 'MODE', CY, 2)
    for n, s in enumerate(('00 ADD', '10 SUB', '01 XOR', '11 XNOR')):
        d.text(50, 218+n*28, s, AM if n%2 else CY, 2)
    d.text(50, 344, 'LSB >', CY, 2)
    d.text(50, 373, 'BRUSH 2', AM, 1)
    for bit in range(width):
        byte_slice(m, FIRST+STEP*bit, bit, a & (1<<bit), b & (1<<bit))
    return end
