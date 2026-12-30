"""External four-bit mill for the Foundry III read/modify/write cycle.

The caller supplies eight data levels, two mode levels and one write key.
Only the authored Play cells perform arithmetic, make flags and form pulses.
"""
from kit import AM, CY, EDGE, LA, LG, MATTE, SCORED, SOOT
from foundry_logic import AND, MASK, XOR, cross, east, south, mark

W, H, PITCH = 608, 320, 136
IMM = (16, 24, 32, 40)
OP0, OP1 = 64, 80
SUB, LOAD = 88, 96
CARRY, ODD, ZERO = 156, 192, 206
WR, ARM = 236, 258
DELAY = 'delay-cell'


def _ref(p, x, y):
    p.rect(x-4, y-2, 5, 5, EDGE).rect(x-3, y-1, 3, 3, 'brine')
    p.rect(x, y, 1, 1, 'brine-probe')


def _mode(p):
    # S inverts B only in SUB mode. L masks every incoming carry.
    east(p, -1, OP0, 8)
    east(p, -1, OP1, 545)
    south(p, 8, OP0, LOAD)
    cross(p, 8, OP1)
    south(p, 20, OP1, SUB-1)
    east(p, 8, SUB, 19)
    p.rect(20, SUB, 1, 1, MASK)
    east(p, 20, SUB, 530)
    south(p, 29, OP1, LOAD-1)
    cross(p, 29, SUB)
    east(p, 8, LOAD, 28)
    p.rect(29, LOAD, 1, 1, AND)
    east(p, 29, LOAD, 530)
    south(p, 42, SUB, CARRY)
    cross(p, 42, LOAD)
    east(p, 42, CARRY, W-1)
    south(p, 545, OP1, CARRY-1)
    p.rect(545, CARRY, 1, 1, MASK)
    east(p, 80, ODD, W-1)
    _ref(p, 12, ZERO)
    east(p, 12, ZERO, W-1)


def _slice(p, i):
    j = i*PITCH
    a, b, prop, gen = j+60, j+80, j+95, j+110
    south(p, a, -1, 108)
    south(p, b, IMM[i], H-1)
    for k in range(i, 4):
        cross(p, a, IMM[k])
        if k != i:
            cross(p, b, IMM[k])
    # LOAD replaces A by zero. B XOR SUB + C0 implements subtraction.
    south(p, j+50, OP1, CARRY-1)
    for y in (OP1, SUB, LOAD):
        cross(p, a, y)
        cross(p, b, y, mix=y == SUB)
        if y != OP1:
            cross(p, j+50, y)
    south(p, a+8, LOAD, 107)
    east(p, a, 108, a+7)
    p.rect(a+8, 108, 1, 1, MASK)
    south(p, a+8, 108, 128)
    # P and G are mutually exclusive, so their carry terms combine by XOR.
    east(p, b, 109, gen)
    south(p, gen, 109, CARRY)
    east(p, a+8, 117, gen-1)
    cross(p, b, 117)
    p.rect(gen, 117, 1, 1, AND)
    east(p, a+8, 128, prop)
    p.rect(b, 128, 1, 1, XOR)
    south(p, prop, 128, CARRY-1)
    p.rect(j+50, CARRY, 1, 1, MASK)
    cross(p, b, CARRY)
    p.rect(prop, CARRY, 1, 1, AND)
    p.rect(gen, CARRY, 1, 1, XOR)
    south(p, a+8, CARRY, 174)
    east(p, a+8, 174, b-1)
    # Unstrobed branch flags. Preserve Q on the way down through each bus.
    if i:
        cross(p, b, ODD)
    east(p, b, 198, prop)
    south(p, prop, 198, ZERO-1)
    cross(p, b, ZERO)
    p.rect(prop, ZERO, 1, 1, MASK)


def _window(p):
    # A delayed Seal clips a held command. The inverted input clears
    # the Seal on release. Nothing about the data path clocks this latch.
    east(p, -1, WR, 30)
    south(p, 5, WR, ARM)
    south(p, 12, WR, 244)
    east(p, 12, 244, 29)
    p.rect(16, 244, 2, 1, DELAY)
    _ref(p, 24, 240)
    east(p, 24, 240, 29)
    south(p, 30, WR, 239)
    p.rect(30, 240, 1, 1, MASK)
    south(p, 30, 240, 243)
    p.rect(30, 244, 1, 1, 'seal-relay')
    south(p, 30, 244, ARM-1)
    east(p, 5, ARM, 29)
    p.rect(30, ARM, 1, 1, MASK)
    east(p, 30, ARM, 533)


def _write(p, i):
    q = 80+i*PITCH
    east(p, q, 220, q+56)
    cross(p, q, ARM)
    for head, gate in ((q+32, AND), (q+56, MASK)):
        # Qualify after crossing the data, not before it. One short
        # crossover spike cannot start a Synaptech return wave.
        south(p, head, 220, 279)
        if head < 533:
            cross(p, head, ARM)
        key = head-17
        south(p, key, ARM, 280)
        east(p, key, 271, key+9)
        p.rect(key+4, 271, 1, 1, DELAY)
        south(p, key+9, 271, 279)
        east(p, key, 280, head-1)
        p.rect(key+9, 280, 1, 1, AND)
        p.rect(head, 280, 1, 1, gate)
        south(p, head, 280, H-2)
        p.rect(head, H-1, 1, 1, DELAY)


def _dress(m):
    p, d = m.P, m.D
    panel, cold, warm = 'carbon-fibre', 'steel-plate@steel-teal', 'steel-plate@steel-burnt'
    d.rect(0, 0, W, 265, panel).rect(80, 265, W-80, H-265, panel)
    d.rect(0, 48, W, 13, MATTE)
    d.rect(0, 76, W, 24, SOOT)
    d.rect(0, 190, W, 20, SOOT)
    d.rect(0, ARM-3, 552, 7, warm)
    for n, row in enumerate(IMM):
        d.text(7, row-7, 'B'+str(n), AM, 1)
    d.text(4, 52, 'S', CY, 1)
    d.text(4, 69, 'L', AM, 1)
    d.text(5, 111, '00 ADD', CY, 1)
    d.text(5, 122, '10 SUB', AM, 1)
    d.text(5, 133, '01 XOR', CY, 1)
    d.text(5, 144, '11 LDB', AM, 1)
    d.text(5, 164, 'S L', EDGE, 2)
    d.text(4, 215, 'WR', CY, 2)
    for i in range(4):
        j = i*PITCH
        d.rect(j+46, 2, 97, 43, cold)
        d.rect(j+48, 3, 93, 11, panel)
        d.text(j+69, 5, 'RAM A'+str(i), CY, 1)
        d.text(j+95, 51, 'IMM '+str(1<<i), AM, 1)
        d.rect(j+45, 103, 96, 50, cold)
        d.rect(j+47, 105, 66, 46, 'wet-asphalt')
        d.rect(j+116, 105, 23, 46, panel)
        d.text(j+120, 115, 'GEN', EDGE, 1)
        d.text(j+120, 136, 'P', CY, 1)
        d.rect(j+46, 162, 95, 26, warm)
        d.rect(j+84, 164, 55, 22, panel)
        d.text(j+90, 168, 'Q'+str(i), CY, 2)
        d.text(j+119, 171, str(1<<i), AM, 1)
        d.rect(j+45, 212, 96, 41, MATTE)
        d.rect(j+77, 221, 33, 31, 'steel-plate@steel-corner')
        d.text(j+53, 230, 'OUT', CY, 1)
        d.rect(j+81, 264, 64, 52, SOOT)
        for offset, ink in ((91, CY), (119, AM)):
            d.rect(j+offset-2, 286, 16, 27, panel)
            d.text(j+offset, 293, '1' if offset==91 else '0', ink, 2)
            d.rect(j+offset-1, 266, 12, 2, ink)
        if i < 3:
            d.rect(j+152, 2, 16, 314, 'steel-pipe@duct-slat')
            for y in (9, 70, 148, 217, 299):
                d.rect(j+152, y, 16, 7, SCORED).rect(j+155, y+2, 3, 3, EDGE)
        mark(m, j+60, 53, 10, 7, LG)
        mark(m, j+80, 55, 8, 7, LA)
        p.rect(j+81, 224, 26, 25, LG)
        p.rect(j+113, 287, 5, 24, LG)
        p.rect(j+137, 287, 5, 24, LA)
    d.rect(553, 5, 51, 45, cold)
    d.rect(553, 146, 51, 74, MATTE)
    d.rect(553, 254, 51, 47, warm)
    for y, name, lamp in ((CARRY, 'C', LA), (ODD, 'Q0', LG), (ZERO, 'Z', LA)):
        d.rect(563, y, 22, 10, panel)
        p.rect(565, y+1, 18, 7, lamp)
        d.text(588, y+2, name, CY, 1)
    d.text(558, 13, 'ALU', CY, 2)
    d.text(558, 34, '4 BIT', AM, 1)
    d.text(555, 90, 'C SUB', AM, 1)
    d.text(555, 102, 'A >= B', CY, 1)
    d.text(555, 224, 'FLAGS', EDGE, 1)
    d.text(561, 261, 'WRITE', CY, 1)
    d.text(561, 273, '1 SET', CY, 1)
    d.text(561, 285, '0 CLR', AM, 1)


def alu(m, x, y):
    """Place a 608 × 320 module. Leave a free cell on all non-port edges."""
    from kit import Map
    if m.version != 2 or x < 0 or y < 0 or x+W > m.w or y+H > m.h:
        raise ValueError('ALU needs a 608 by 320 wide-material patch')
    unit = Map('alu3', 'ALU', W, H, version=2)
    for i, row in enumerate(IMM):
        east(unit.P, -1, row, 80+i*PITCH)
    _mode(unit.P)
    _window(unit.P)
    for i in range(4):
        _slice(unit.P, i)
        _write(unit.P, i)
    _dress(unit)
    for dst, src in ((m.P, unit.P), (m.D, unit.D)):
        area = dst.a[y:y+H, x:x+W]
        occupied = src.a != 0
        area[occupied] = src.a[occupied]


if __name__ == '__main__':
    from pathlib import Path
    import json
    from kit import Map, rects
    from foundry_logic import pad

    bench = Map('alu3', 'External ALU', 768, 448, version=2)
    x, y = 64, 64
    alu(bench, x, y)
    for i in range(4):
        ax = x+60+i*PITCH
        pad(bench, ax, y-14, False, '')
        south(bench.P, ax, y-13, y-1)
        for pin in (ax+52, ax+76):
            bench.P.rect(pin, y+H, 1, 32, 'synaptech')
    for i, row in enumerate((*IMM, OP0, OP1, WR)):
        bx = x-16-24*(i%2)
        pad(bench, bx, y+row, False, '')
        east(bench.P, bx, y+row, x-1)
    path = Path('build/alu3/cells.json')
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(rects(bench.P.a)), encoding='utf-8')
