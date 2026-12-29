"""Metering press. Vertical command, east stock and live flow signals."""
from kit import (Map, Path, rects, preview, fan, bolt, ibeam, conduit,
                 MATTE, SCORED, EDGE, HAZ, CY, AM, LG, LA)
from foundry_plant import BLACK, SLATE, BRASS, TEAL, BURN, housing, gauge, stencilled
from foundry_logic import south, east

W, H = 300, 240
PROBES = {'oil': 'oil-float', 'brine': 'brine-probe'}


def delivery(p, recipe):
    probe = PROBES[recipe]
    # A vertical command reaches the head from the west. A separate copy
    # takes three Delay stages to the north face, beyond the 30-step lockout.
    south(p, 102, -1, 96)
    east(p, 102, 96, 180)
    east(p, 102, 84, 181)
    for x in [114, 126, 138]:
        p.rect(x, 84, 1, 1, 'delay-cell')
    south(p, 181, 84, 95)
    p.rect(181, 96, 1, 1, 'shutter-cell').rect(181, 97, 1, 1, 'shutter-slat')
    p.rect(181, 32, 4, 52, MATTE).rect(182, 84, 3, 13, MATTE)
    p.rect(185, 44, 97, 54, recipe).rect(182, 97, 3, 1, recipe)
    p.rect(282, 32, 5, 70, MATTE).rect(181, 98, 106, 4, MATTE)
    p.rect(282, 91, 1, 1, probe)
    east(p, 282, 91, 299)
    p.rect(176, 97, 4, 89, EDGE).rect(181, 102, 4, 84, EDGE)
    # Droplets at the wall give many short contacts. Remember the first ID
    # through a local Seal whose output excites its own delayed reset.
    p.rect(181, 140, 1, 1, probe).rect(182, 140, 1, 1, 'seal-relay')
    p.rect(182, 139, 1, 1, 'delay-cell')
    east(p, 182, 140, 190)
    south(p, 190, 140, 143)
    # Only the first wet contact after rearm can qualify. The AND, then
    # Delay, issues one clean receipt. A lower probe exposes raw chatter.
    p.rect(181, 144, 1, 1, 'moist-cell')
    east(p, 181, 144, 299)
    p.rect(190, 144, 1, 1, 'coincidence-gate').rect(194, 144, 1, 1, 'delay-cell')
    p.rect(181, 180, 1, 1, probe)
    east(p, 181, 180, 299)
    # Three overflow beds retain the fluid and transform the reactive mats.
    p.rect(65, 187, 4, 41, MATTE).rect(282, 187, 4, 41, MATTE)
    p.rect(65, 228, 221, 4, MATTE)
    bed = 'oilcloth' if recipe == 'oil' else 'copper-laminate'
    for left, right, y in ((69, 281, 227), (149, 211, 217), (175, 185, 208)):
        p.rect(left, y, right-left+1, 4, MATTE).rect(left, y, right-left+1, 1, bed)
        if y != 227:
            p.rect(left-3, y-4, 3, 8, EDGE).rect(right+1, y-4, 3, 8, EDGE)
    for x, y in ((180, 208), (160, 217), (200, 217), (120, 227), (240, 227)):
        p.rect(x, y, 1, 1, probe).rect(x-5, y+1, 11, 3, LG)


def dress(p, d, b, recipe):
    oil = recipe == 'oil'
    metal, paint = (BURN, AM) if oil else (TEAL, CY)
    ibeam(b, 5, 3, 288, 25, MATTE, metal, 25)
    stencilled(d, 12, 9, 'OIL 16' if oil else 'BRINE', paint)
    stencilled(d, 115, 9, 'TAR PRESS' if oil else 'COPPER BATH', EDGE)
    d.rect(255, 9, 34, 13, HAZ).rect(95, 0, 15, 101, BLACK)
    for i in (10, 63, 152, 245, 288):
        bolt(b, i, 7, BRASS)

    # Service gallery and paired pilot rails. Animated bars are Play lamps.
    housing(b, 12, 39, 78, 60, metal)
    stencilled(d, 20, 47, 'STROKE', paint, 1)
    stencilled(d, 20, 82, '8 TICKS', EDGE, 1)
    p.rect(26, 62, 76, 8, LA)
    p.rect(111, 85, 55, 4, LG).rect(111, 97, 55, 4, LA)
    d.rect(110, 35, 58, 41, SLATE).rect(113, 38, 52, 35, BLACK)
    d.text(120, 43, '3X', paint, 2)
    d.text(120, 61, 'DELAY', EDGE, 1)
    for x in (114, 126, 138):
        d.rect(x-2, 78, 5, 5, paint)
    for x in (20, 76):
        b.rect(x, 103, 8, 84, SLATE)
    conduit(b, [(22, 108), (22, 141), (135, 141), (135, 122), (173, 122)], 8)
    conduit(b, [(80, 99), (80, 158), (31, 158), (31, 218), (67, 218)], 6)
    fan(d, 52, 143, 31)
    d.rect(10, 178, 46, 8, HAZ)
    for i in range(3):
        d.line([(107, 155+i*9), (120, 161+i*9), (133, 155+i*9)], metal, 3)

    # Feed sight glass, vertically lit detector throat and separate live
    # lenses for the qualified arrival and the downstream droplet monitor.
    housing(b, 181, 35, 106, 67, metal)
    gauge(d, 170, 39, 43)
    d.rect(187, 36, 91, 5, HAZ)
    p.rect(284, 92, 12, 7, LG)
    b.rect(168, 102, 23, 85, metal).rect(173, 102, 15, 85, BLACK)
    d.rect(180, 102, 1, 84, paint)
    stencilled(d, 106, 112, 'ID', paint, 2)
    d.line([(139, 119), (155, 119), (166, 137), (178, 137)], paint, 2)
    housing(b, 202, 115, 86, 66, metal)
    stencilled(d, 210, 123, 'ARRIVED', paint, 1)
    stencilled(d, 210, 164, 'FLOW', EDGE, 1)
    p.rect(209, 145, 71, 11, LG)
    p.rect(209, 181, 71, 5, LA)
    housing(b, 65, 193, 221, 39, metal)
    for x in (76, 270):
        gauge(d, x, 197, 26)
    for x in (109, 145, 215, 251):
        d.rect(x, 199, 2, 12, metal).rect(x-2, 210, 6, 2, metal)
    d.rect(40, 218, 15, 12, HAZ)


def press(m, x, y, recipe='oil'):
    """Stamp a press on an empty 300 x 240 patch in a wide-material map.

    Send an eight-tick command down x=102. East ports are stock at y=91,
    arrival at y=144 and unqualified stream contact at y=180. Allow at
    least 400 ticks between commands in the witnessed installations.
    """
    if m.version != 2 or x < 0 or y < 0 or x+W > m.w or y+H > m.h:
        raise ValueError('Metering press requires a 300 x 240 wide-material region')
    unit = Map('press', 'Metering press', W, H, version=2)
    delivery(unit.P, recipe)
    dress(unit.P, unit.D, unit.B, recipe)
    for dest, source in ((m.P, unit.P), (m.D, unit.D), (m.B, unit.B)):
        view = dest.a[y:y+H, x:x+W]
        mask = source.a != 0
        view[mask] = source.a[mask]


if __name__ == '__main__':
    import json
    out = Path(__file__).resolve().parents[2] / 'build' / 'press-v2'
    out.mkdir(exist_ok=True, parents=True)
    for name in PROBES:
        m = Map('press', name, W, H, version=2)
        press(m, 0, 0, name)
        (out / (name+'.json')).write_text(json.dumps(rects(m.P.a)), encoding='utf8')
        preview(m, out / (name+'.png'), k=2)
        print(name, [len(rects(q.a)) for q in (m.P, m.D, m.B)])
