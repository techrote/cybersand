"""Regulated press. A dry or mismatched header leaves its requested stroke pending."""
from kit import (Map, Path, rects, preview, ibeam, bolt, conduit, fan,
                 MATTE, EDGE, HAZ, CY, AM, OXIDE, LG, LA, LR)
from foundry_plant import BLACK, BURN, TEAL, BRASS, SLATE, gauge, stencilled, housing
from foundry_logic import south, east
from foundry2_press import PROBES

W, H = 360, 280
FEED = ((50, 55, 69, 67), (119, 64, 4, 22), (123, 55, 45, 67),
        (168, 116, 66, 6))


def regulator(p, recipe):
    # The order can outlive its eight-tick sender. A dry header cannot
    # enter either the opening or the closing leg.
    south(p, 102, -1, 24)
    east(p, 102, 24, 174)
    south(p, 174, 24, 107)
    east(p, 174, 107, 181)
    p.rect(182, 107, 1, 1, 'seal-relay')
    p.rect(168, 108, 1, 1, PROBES[recipe])
    east(p, 168, 108, 234)
    p.rect(182, 108, 1, 1, 'coincidence-gate')
    p.rect(189, 108, 1, 1, 'delay-cell')
    p.rect(168, 109, 18, 5, LG)
    p.rect(183, 105, 11, 2, LA)
    p.rect(176, 81, 5, 26, LA).rect(181, 106, 1, 1, LA)
    # A single launch pulse, shaped at x=189, also excites an isolated
    # Synaptech return. A downward pickup clears the pending Seal.
    p.rect(195, 103, 1, 5, 'synaptech').rect(182, 103, 14, 1, 'synaptech')
    south(p, 182, 103, 106)
    # Merge the two non-overlapping edges with XOR. The second arrives
    # after Shutter Cell 228 has recovered from toggling the first time.
    south(p, 198, 108, 115)
    east(p, 198, 115, 233)
    for x in (205, 215, 225):
        p.rect(x, 108, 1, 1, 'delay-cell')
    south(p, 234, 108, 119)
    p.rect(234, 120, 1, 1, 'shutter-cell').rect(234, 121, 1, 1, 'shutter-slat')


def cistern(p, recipe):
    p.rect(46, 46, 4, 80, MATTE)
    p.rect(46, 122, 189, 4, MATTE)
    p.rect(168, 46, 4, 70, MATTE).rect(172, 115, 26, 1, MATTE)
    # Raised transfer bore. The two independent level probes read the
    # reserve and staging sides. A blocked reserve alone cannot fire.
    p.rect(119, 45, 4, 19, MATTE).rect(119, 86, 4, 36, MATTE).rect(119, 91, 1, 1, PROBES[recipe])
    p.rect(120, 86, 3, 12, LG)
    # Companion gauge at the other wall. Its low lamp inverts the local
    # stock reading against a sealed Brine reference, outside the feed.
    p.rect(122, 108, 1, 1, PROBES[recipe])
    south(p, 122, 108, 136)
    p.rect(101, 134, 7, 7, MATTE).rect(103, 136, 4, 3, 'brine')
    p.rect(107, 137, 1, 1, 'brine-probe')
    east(p, 107, 137, 156)
    p.rect(122, 137, 1, 1, 'fork-relay').rect(124, 138, 33, 8, LR)
    for box in FEED:
        p.rect(*box, recipe)


def assay(p, recipe):
    probe = PROBES[recipe]
    p.rect(231, 126, 4, 84, EDGE).rect(236, 120, 4, 90, EDGE)
    p.rect(235, 120, 1, 1, EDGE)
    # V2 throat: one short identity memory and a dry-rearmed pulse. The
    # independent raw monitor below is intentionally outside the ACK path.
    p.rect(236, 164, 1, 1, probe).rect(237, 164, 1, 1, 'seal-relay')
    p.rect(237, 163, 1, 1, 'delay-cell')
    east(p, 237, 164, 245)
    south(p, 245, 164, 167)
    p.rect(236, 168, 1, 1, 'moist-cell')
    east(p, 236, 168, 359)
    p.rect(245, 168, 1, 1, 'coincidence-gate').rect(249, 168, 1, 1, 'delay-cell')
    p.rect(236, 204, 1, 1, probe)
    east(p, 236, 204, 359)
    p.rect(97, 209, 4, 55, MATTE).rect(337, 209, 4, 55, MATTE)
    p.rect(97, 264, 244, 5, MATTE)
    bed = 'oilcloth' if recipe=='oil' else 'copper-laminate'
    for left, right, y in ((101, 336, 263), (204, 266, 249), (230, 240, 236)):
        p.rect(left, y, right-left+1, 4, MATTE).rect(left, y, right-left+1, 1, bed)
        if y != 263:
            p.rect(left-3, y-4, 3, 8, EDGE).rect(right+1, y-4, 3, 8, EDGE)
    # Corrosion releases real Rust grains and opens a passage to the
    # lower copper bed. The oil version keeps its solid upper lips.
    if recipe == 'brine':
        for x in (204, 256):
            p.rect(x, 249, 11, 1, 'bare-mesh').rect(x, 250, 11, 3, 0)
    for x, y in ((235, 236), (215, 249), (255, 249), (175, 263), (295, 263)):
        p.rect(x, y, 1, 1, probe).rect(x-5, y+1, 11, 3, LG)


def dress(p, d, b, recipe):
    oil = recipe=='oil'
    ink, metal = (AM, BURN) if oil else (CY, TEAL)
    ibeam(b, 6, 3, 346, 27, MATTE, metal, 25)
    stencilled(d, 12, 9, 'OIL 16' if oil else 'BRINE', ink)
    stencilled(d, 118, 8, 'TAR PRESS' if oil else 'RUST BATH', EDGE)
    d.rect(266, 8, 74, 14, HAZ)
    for x in (8, 93, 245, 349):
        bolt(b, x, 17, BRASS)
    housing(b, 46, 44, 126, 82, metal)
    d.rect(51, 46, 63, 6, HAZ).rect(127, 46, 36, 6, HAZ)
    gauge(d, 38, 55, 68)
    d.rect(119, 64, 4, 22, ink)
    for x in (28, 181):
        b.rect(x, 34, 7, 96, SLATE)
    # The left gauge is low when the staging side lacks matching stock.
    housing(b, 100, 134, 66, 31, metal)
    stencilled(d, 118, 152, 'LOW', EDGE, 1)
    d.rect(180, 33, 161, 68, metal).rect(184, 36, 153, 63, BLACK)
    stencilled(d, 199, 44, 'PENDING', AM)
    p.rect(181, 81, 44, 7, LA).rect(225, 70, 33, 18, LA)
    d.rect(267, 73, 55, 12, HAZ)
    d.text(176, 133, 'PRIME', EDGE, 1)
    p.rect(205, 104, 29, 4, LG)
    for x in (205,215,225):
        d.rect(x-2, 100, 5, 3, ink)
    d.text(263, 104, '3X DELAY', EDGE, 1)
    housing(b, 253, 130, 92, 73, metal)
    stencilled(d, 263, 141, 'ACK', ink)
    stencilled(d, 263, 190, 'FLOW', EDGE, 1)
    p.rect(261, 169, 73, 12, LG).rect(261, 205, 73, 5, LA)
    b.rect(222, 126, 24, 86, metal).rect(227, 126, 15, 86, BLACK)
    d.rect(235, 126, 1, 84, ink)
    housing(b, 97, 215, 244, 54, metal)
    for x in (108, 325):
        gauge(d, x, 221, 37)
    for y in (148,158,168):
        d.line([(188, y), (200, y+5), (212, y)], metal, 3)
    stencilled(d, 138, 186, 'DRIP', EDGE)
    conduit(b, [(18, 56), (18, 196), (71, 196), (71, 116), (43, 116)], 7)
    conduit(b, [(127, 209), (127, 188), (53, 188), (53, 163), (17, 163)], 8)
    fan(d, 54, 206, 31)
    d.rect(22, 246, 61, 12, HAZ)
    ibeam(b, 19, 264, 70, 10, MATTE, SLATE)


def press(m, x, y, recipe='oil'):
    """Stamp on an empty rectangle. Deliver eight ticks from N at x=102.
    East at y=168 reports qualified passage. East at y=204 is raw.
    One pending order is retained, regardless of further attempted writes.
    """
    if m.version != 2 or x < 0 or y < 0 or x+W > m.w or y+H > m.h:
        raise ValueError('Regulated press requires a 360 x 280 wide-material region')
    unit = Map('regulated', 'Regulated press', W, H, version=2)
    cistern(unit.P, recipe)
    regulator(unit.P, recipe)
    assay(unit.P, recipe)
    dress(unit.P, unit.D, unit.B, recipe)
    for dest, source in ((m.P, unit.P), (m.D, unit.D), (m.B, unit.B)):
        view = dest.a[y:y+H,x:x+W]
        mask = source.a != 0
        view[mask] = source.a[mask]


if __name__ == '__main__':
    import json
    out = Path(__file__).resolve().parents[2] / 'build' / 'press-v3'
    out.mkdir(exist_ok=True, parents=True)
    for name in PROBES:
        m = Map('regulated', name, W, H, version=2)
        press(m, 0, 0, name)
        (out/(name+'.json')).write_text(json.dumps(dict(rects=rects(m.P.a), feed=FEED)), encoding='utf8')
        preview(m,out/(name+'.png'),k=2)
        print(name, [len(rects(q.a)) for q in (m.P, m.D, m.B)])
