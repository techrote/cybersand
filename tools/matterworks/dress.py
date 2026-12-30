"""What the machine is housed in. Everything here is on the dressing, the rear rooms and the far hull: nothing in this file carries load,
stops water or takes part. The one exception is the signal lamps, which sit on Play against the line and answer the pulse."""
from spine import *
from ship import *
G = 954
HOT, SOOTY, DUSK = 'industrial-brick@brick-firebox', 'industrial-brick@brick-soot', 'industrial-brick@brick-bruised'
SLATE, RIV, ARMOUR, OILY, CORR, SPLICE = 'cladding-panel@cladding-slate', RIVET, 'fire-door@door-armour', 'reinforced-concrete@concrete-oilstain', 'corrugated-steel@profile-slate', 'steel-plate@steel-splice'
COLD, FROSTY = 'steel-plate@steel-teal', 'aluminium-panel@aluminium-frost'
IRON = ['steel-plate@steel-matte', 'reinforced-concrete@concrete-soot', 'steel-plate@steel-grease', 'steel-plate@steel-burnt']


def cavern(m):
    """the hold the works stand in: ribs of the hull, a dim far plant, and nothing bright"""
    f, b = m.F, m.B; f.rect(0, 0, W, H, SOOT); r = rng(8); x = 0
    while x < W:
        w = int(r.integers(58, 150)); f.rect(x, 0, 3, G, INK); y = int(r.integers(-80, 0))
        while y < G: h = int(r.integers(90, 210)); f.rect(x+3, y, w-3, 2, INK); (f.rect(x+7, y+6, w-11, h-10, 'steel-plate@steel-matte') if r.random() < .30 else None); y += h
        x += w
    for y in (330, 700): f.rect(0, y, W, 6, INK).rect(0, y+6, W, 1, SEAM)
    for cx in (330, 860, 1390, 1920):                       # ribs, in pairs, bending over at the top
        for s in (-1, 1):
            q = [(cx+s*(170-int(110*(k/12)**2.2)) if False else cx+s*170, 960), (cx+s*170, 260), (cx+s*120, 120), (cx+s*30, 40), (cx, 20)]; tube(f, q, 30, [INK, SOOT, SEAM, 'bloom-steel'], 90, collar=120); tube(f, [(a-s*7, y) for a, y in q], 5, BLACK, 90)
        f.rect(cx-14, 0, 28, 40, SEAM)
    r = rng(5)
    for x0, x1, y0, n in ((560, 1160, 330, 7), (0, 104, 120, 2), (1890, 2048, 200, 3)):
        for k in range(n):
            x = int(r.integers(x0, max(x0+1, x1-70))); w = int(r.integers(26, 66)); y = int(r.integers(y0, 620)); cylinder(f, x, G, w, G-y, ([INK, SOOT, SEAM, SCORED], [SOOT, INK, SEAM, SEAM], BLACK)[k % 3], top=w//3, bands=(.2, .5, .8)); tube(f, [(x+w/2, y), (x+w/2, y-40), (x+w/2+60, y-40), (x+w/2+60, G)], 7, DARK, 10, collar=70)
    infill(m, 0, 0, 100, G, 11, near=1); infill(m, 1900, 60, 148, G-60, 12, near=1); return m


def tower(m):
    b, d, p = m.B, m.D, m.P
    panels(b, 120, 64, 202, 162, SPLICE, INK, 40, 54); panels(b, 120, 238, 202, 262, RIV, INK, 34, 0); b.rect(196, 226, 40, 190, INK)
    for y in (238, 332, 416): b.rect(120, y, 202, 5, INK)
    [tubelight(d, x, 80, 40, AMBER) for x in (140, 262)]; pilot(d, 152, 206, AMBER); pilot(d, 288, 206, AMBER)
    # the release: arms, a wheel and lamps say where the hand goes
    d.rect(170, 206, 14, 26, SCORED).rect(248, 206, 14, 26, SCORED).rect(170, 206, 14, 1, LIP).rect(248, 206, 14, 1, LIP); handwheel(d, 158, 212, 9, OXIDE); handwheel(d, 275, 212, 9, OXIDE); [d.rect(x, 228, 10, 3, WHITE) for x in (171, 251)]
    b.rect(186, 150, 60, 50, 0) if False else None; tube(b, [(130, 64), (130, 226)], 9, COPPER, collar=50); tube(b, [(314, 64), (314, 226)], 7, DARK, collar=60)
    # side rooms round the chute
    for f, c, it, jt in ((320, 238, (('cab', 20, 40, BRASS), ('stores', 30, 2)), (('valves', 50, 44),)), (404, 332, (('lockers', 38), ('drum', 18, 34, RUST)), (('desk', 46, AMBER),))):
        fill(m, 126, f, *it); fill(m, 250, f, *jt); tubelight(d, 134, c+1, 30, AMBER); tubelight(d, 268, c+1, 30, AMBER)
    for y in range(250, 410, 40): d.rect(186, y, 4, 6, SCORED).rect(242, y, 4, 6, SCORED)
    # bunker: black behind the grain, a lamp over the contact
    panels(b, 120, 416, 202, 84, 'steel-plate@steel-matte', SCORED, 50); [b.rect(x, 424, 4, 72, SCORED) for x in (166, 212, 258, 304)]; pendant(d, 170, 416, 20); tubelight(d, 262, 417, 34, WHITE); d.rect(124, 456, 26, 4, 'copper').rect(133, 446, 8, 10, 'copper').rect(128, 470, 18, 24, 'dark-glass@glass-amber'); pilot(d, 153, 466, GREEN)
    # below: a hoist between the two piers that carry the bunker
    infill(m, 120, 538, 202, 416, 21, near=1); lift(m, 198, 538, G, (), 48, 'bronze'); [bezel(d, 202, y-46, 40, 48, 6, 4, STEEL, 'zinc-sheet') and d.rect(207, y-40, 30, 36, INK).rect(208, y-39, 28, 34, SPLICE).rect(210, y-40, 24, 2, WHITE).rect(207, y-14, 30, 1, SHEET).rect(219, y-54, 7, 9, SCORED) for y in (706, 830)]
    for f, c in ((604, 538), (706, 618), (830, 720), (G, 842)): tubelight(d, 124, c+1, 18, AMBER); tubelight(d, 300, c+1, 18, AMBER)
    [bulkhead(d, x, y) for x, y in ((112, 300), (112, 560), (330, 640))]; d.rect(210, 30, 4, 22, SCORED).rect(190, 26, 44, 5, SCORED).rect(190, 26, 44, 1, LIP); pilot(d, 211, 20, OXIDE and AMBER); d.poly([(150, 52), (166, 34), (258, 34), (274, 52)], 'steel-plate@steel-welded').line([(150, 52), (166, 34), (258, 34), (274, 52)], LIP, 1)
    return m


def relay(m):
    b, d, p = m.B, m.D, m.P
    panels(b, 352, 134, 188, 162, COLD, INK, 47, 54); [tubelight(d, x, 134, 50, WHITE) for x in (372, 466)]; [b.rect(x, 140, 8, 156, SCORED).rect(x, 140, 1, 156, LIP) for x in (396, 490)]; d.rect(356, 140, 2, 150, 'gold-leaf'); [d.rect(356, y, 7, 1, 'gold-leaf') for y in range(152, 292, 14)]
    room(m, 'works', 340, 450, 320, 400, c=10, tubes=(356, 412), wall=SPLICE); fill(m, 350, 400, ('rack', 48, 50), ('slab', 20, 42))
    # the link room: a quiet dark wall behind one lit thing
    panels(b, 340, 413, 110, 87, 'steel-plate@steel-matte', SCORED, 36); d.rect(384, 414, 64, 2, INK); tubelight(d, 398, 413, 38, WHITE)
    d.rect(386, 470, 6, 30, 'ceramic-tile').rect(441, 470, 6, 30, 'ceramic-tile'); [d.rect(q, y, 10, 2, 'ceramic-tile@tile-lab') for q in (384, 439) for y in (476, 484, 492)]; d.rect(396, 470, 41, 3, CYAN).rect(396, 476, 41, 3, CYAN); pilot(d, 387, 464, CYAN); pilot(d, 442, 464, CYAN)
    room(m, 'works', 340, 450, 514, 604, c=10, tubes=(356, 412), wall=OILY); fill(m, 348, 604, ('pump', 46), ('cab', 20, 40)); room(m, 'lab', 340, 450, 618, 706, c=12, tubes=(360, 408)); fill(m, 350, 706, ('desk', 48, AMBER), ('slide', 30, 44))
    room(m, 'works', 340, 450, 720, 830, c=12, tubes=(356, 410), wall=CORR); fill(m, 348, 830, ('xfmr', 42), ('xfmr', 38)); room(m, 'works', 340, 450, 842, G, c=12, tubes=(360, 408), wall=RIV); fill(m, 348, G, ('stores', 84, 3))
    b.rect(486, 770, 50, 124, INK).rect(486, 906, 50, 100, INK); tube(b, [(510, 770), (510, 1006)], 16, COPPER, collar=40)
    for y in range(340, 480, 36): b.rect(486, y, 60, 1, 0) if False else None
    trunk(b, [(500, 392), (520, 430), (520, 500)], 22, DARK, 30); return m


def basin(m):
    """open air between the two halves: what is here is at the water's edge, or far behind it"""
    b, d, p = m.B, m.D, m.P
    flood(d, 562, 104); d.rect(552, 96, 14, 3, SCORED)
    # a far gantry and its hook, chains, and a cold lamp on a mast for the fall
    b.rect(620, 330, 540, 10, SCORED).rect(620, 330, 540, 1, 'zinc-sheet'); truss(b, 620, 1160, 340, 18, 26, INK, SCORED); crane(b, 700, 1120, 352, 930, 120, DARK); [b.rect(x, 0, 2, 330, INK) for x in (660, 900, 1130)]
    # the sump hall
    panels(b, 560, 776, 200, 230, 'ceramic-tile@tile-lab' if False else 'brick-glazed' if False else 'industrial-brick@brick-celadon', INK, 200, 24); b.rect(560, 984, 200, 22, INK); tubelight(d, 690, 802, 40, WHITE); [d.rect(561, y+1, 16, 1, 'gold-leaf') for y in range(894, 1000, 24)]; tube(b, [(735, 776), (735, 1006)], 13, DARK, collar=46)
    # rooms under the launder
    room(m, 'works', 786, 872, 690, 834, c=14, tubes=(812,), wall=SPLICE); fill(m, 794, 834, ('pump', 48), ('cab', 16, 40)); room(m, 'works', 896, 996, 708, 834, c=14, tubes=(912, 956), wall=CORR); fill(m, 902, 834, ('valves', 80, 60))
    room(m, 'lab', 786, 872, 846, G, c=14, tubes=(806,)); fill(m, 794, G, ('desk', 46, CYAN), ('lockers', 26, 42)); room(m, 'works', 896, 996, 846, G, c=14, tubes=(912, 956), wall=OILY); fill(m, 902, G, ('drum', 24, 46, COPPER), ('drum', 24, 54, STEEL), ('stores', 34, 3)); infill(m, 772, 700, 14, 254, 31, near=0)
    # rail along the launder, and its lamps
    for x in range(800, 1050, 50): y = 624+(x-742)*50//320; d.rect(x, y-26, 2, 26, SCORED)
    d.line([(772, 600), (1052, 648)], 'zinc-sheet', 1).line([(772, 612), (1052, 660)], SCORED, 1); [bulkhead(d, x, 596+(x-772)*48//280, WHITE) for x in (850, 950)] if False else None
    return m


def foundry(m):
    b, d, p = m.B, m.D, m.P
    # behind the hearth: a wall of old flues and heat stains, stopping short so the void shows
    b.poly([(1070, 392), (1224, 392), (1224, 730), (1050, 730), (1050, 470)], SOOTY); [b.rect(x, 392, 3, 338, INK) for x in range(1086, 1224, 34)]; [b.rect(1050 if y > 470 else 1070, y, 174, 3, SCORED) for y in (470, 560, 650)]
    for x, w_ in ((1096, 20), (1134, 26), (1180, 18)): tube(b, [(x, 640), (x, 330), (x+20, 300), (x+20, 180+x % 60)], w_, IRON, 20, collar=60)
    d.rect(1172, 387, 50, 3, SCORED); tubelight(d, 1180, 388, 34, AMBER)
    # run-off tank and the garden hall
    b.rect(1026, 766, 198, 188, 'industrial-brick@brick-celadon'); [b.rect(1026, y, 198, 1, INK) for y in range(790, 950, 26)]; b.rect(1026, 766, 198, 4, INK); tubelight(d, 1150, 866, 0, GREEN) if False else None
    # slot between the two walls
    infill(m, 1252, 314, 38, 264, 33, near=0); infill(m, 1272, 578, 18, 376, 34, near=0); ladder(d, 1266, 334, 474); bulkhead(d, 1282, 336); bulkhead(d, 1278, 500)
    # casting shaft: black brick, two buttresses, a crane over the mould
    panels(b, 1322, 492, 296, 420, SOOTY, INK, 74, 60); [b.rect(x, 492, 14, 420, DUSK).rect(x, 492, 2, 420, SCORED) for x in (1390, 1540)]; b.poly([(1322, 492), (1618, 492), (1618, 530), (1540, 512), (1400, 512), (1322, 530)], INK)
    for x, w_ in ((1360, 16), (1500, 22), (1590, 14)): tube(b, [(x, 492), (x, 912)], w_, IRON[:3] if x != 1500 else DARK, collar=66)
    flood(d, 1356, 492, AMBER); flood(d, 1520, 492, AMBER); panels(b, 1344, 334, 150, 90, HOT, INK, 50); panels(b, 1512, 334, 106, 132, RIV, INK, 34); tubelight(d, 1530, 336, 40, AMBER); fill(m, 1516, 466, ('desk', 46, AMBER), ('cab', 18, 42, BRASS)); hatch(b, 1590, 466, 20, 40)
    [tubelight(d, x, 494, 34, AMBER) for x in (1524,)]; [bulkhead(d, x, 640, AMBER) for x in (1330, 1610)]
    # ladle rig on the wall, hooks and chain
    d.rect(1322, 556, 40, 6, SCORED).rect(1322, 556, 40, 1, LIP).line([(1324, 590), (1358, 562)], SCORED, 3); d.rect(1352, 562, 1, 70, 'zinc-sheet').rect(1355, 562, 1, 70, 'zinc-sheet').rect(1349, 632, 10, 9, YEL)
    # the stack and what stands on the roof
    for y in range(60, 290, 46): d.rect(1396, y, 1, 6, 0)
    ladder(d, 1450, 40, 294); [bulkhead(d, x, 24, OXIDE and AMBER) for x in (1397, 1441)]
    for x, w_, h_, k in ((1210, 34, 70, DARK), (1262, 26, 96, IRON), (1300, 44, 54, VESSEL), (1560, 60, 62, VESSEL), (1660, 30, 116, DARK), (1704, 30, 104, DARK), (1770, 74, 44, STEEL)): cylinder(b, x, 294, w_, h_, k, top=8 if h_ < 90 else 0, bands=(.2, .7))
    b.rect(1650, 250, 100, 5, SCORED); trunk(b, [(1500, 280), (1620, 280)], 18, COPPER, 26); fan(b, 1842, 262, 24)
    return m


def recovery_hall(m):
    """the cold side: white, frosted, quiet"""
    b, d, p = m.B, m.D, m.P
    panels(b, 1642, 334, 238, 276, BONE, 'zinc-sheet', 48, 92); b.rect(1642, 334, 238, 10, INK).rect(1642, 586, 238, 24, TILE).rect(1642, 585, 238, 1, SHEET); [tubelight(d, x, 336, 44, WHITE) for x in (1664, 1740, 1816)]
    ball(d, 1716, 510, 58, 58, ['zinc-sheet', SHEET, FROSTY, 'gypsum-board']); d.rect(1660, 506, 113, 7, 'zinc-sheet').rect(1660, 506, 113, 1, SHEET); [d.poly([(1716+s*30, 556), (1716+s*36, 556), (1716+s*50, 610), (1716+s*42, 610)], SCORED) for s in (-1, 1)]; d.rect(1712, 440, 9, 14, SCORED); tube(d, [(1716, 440), (1716, 400), (1800, 400), (1800, 560)], 11, STEEL, 14, collar=34); [d.rect(1700+k*9, 505, 3, 9, INK) for k in range(4)]
    cylinder(d, 1786, 610, 34, 96, PALE, top=10, bands=(.3, .75)); cylinder(d, 1826, 610, 34, 78, PALE, top=10, bands=(.4,)); [d.rect(x, 560, 5, 12, INK) for x in (1800, 1840)]; [d.rect(x+1, 562, 3, 4, CYAN) for x in (1800, 1840)]; fill(m, 1646, 610, ('valves', 0, 0)) if False else None
    room(m, 'lab', 1642, 1760, 623, 740, c=16, tubes=(1666, 1714)); fill(m, 1654, 740, ('bench', 46), ('cab', 20, 44)); room(m, 'works', 1772, 1880, 623, 740, c=16, tubes=(1796, 1840), wall=COLD, tint=WHITE); fill(m, 1784, 740, ('rack', 64, 60))
    room(m, 'works', 1642, 1880, 753, 846, c=16, tubes=(1666, 1740, 1820), wall=COLD, tint=WHITE); fill(m, 1656, 846, ('xfmr', 44), ('valves', 64, 46), ('pump', 48), ('cab', 20, 40)); room(m, 'works', 1642, 1880, 859, 928, c=10, tubes=(1666, 1830), wall=OILY); fill(m, 1654, 928, ('stores', 70, 2)); fill(m, 1760, 928, ('slab', 22, 42), ('stores', 60, 2))
    # the silo beside it
    cylinder(b, 1912, G, 110, 520, VESSEL, top=40, bands=(.1, .32, .54, .76)); ladder(d, 1904, 470, G); trunk(b, [(1966, 440), (1966, 400), (1894, 400)], 26, STEEL, 30); [bulkhead(d, 1966, y) for y in (560, 760)]
    return m


def signals(m):
    """lamps on Play against the line: dark until the pulse has gone by, lit for good after it"""
    p = m.P
    for x in (344, 358, 372): lamps(p, [(x, 506)], 8, 4)
    for x in (446, 460, 474): lamps(p, [(x, 506)], 8, 4)
    for x in range(346, 440, 16): lamps(p, [(x, 406)], 8, 4)
    for y in (420, 440, 460, 480): lamps(p, [(334, y)], 4, 8)
    for y in (330, 350, 370): lamps(p, [(477, y)], 4, 8)
    for x in range(362, 470, 18): lamps(p, [(x, 309)], 8, 4)
    for y in range(150, 296, 20): lamps(p, [(342, y)], 4, 8)
    for x in range(1276, 1288, 12): lamps(p, [(x, 792)], 8, 4)
    for y in range(800, 884, 20): lamps(p, [(1311, y)], 4, 8, RED_)
    for y in range(566, 900, 22): lamps(p, [(1620, y)], 4, 8)
    for x in range(350, 446, 16): lamps(p, [(x, 610)], 8, 3, GREEN_)
    for y in range(622, 880, 24): lamps(p, [(472, y)], 4, 8, GREEN_)
    return m


def dress(m):
    cavern(m); tower(m); relay(m); basin(m); foundry(m); recovery_hall(m); growth(m); return trim(m)


def trim(m):
    """weather the bare concrete by its own finishes only: pale worn arrises above and to the left, soot below, board marks in big faces"""
    p = m.P; ids = p.ids; base = p.a & 65535; con = base == (ids['reinforced-concrete'] & 65535); shift = lambda dy, dx: np.roll(con, (dy, dx), (0, 1)); r = rng(17)
    deep = con.copy()
    for k in range(1, 9): deep &= np.roll(con, k, 0) & np.roll(con, -k, 0) & np.roll(con, k, 1) & np.roll(con, -k, 1)
    yy, xx = np.mgrid[0:m.h, 0:m.w]; cells = r.random((m.h//54+2, m.w//72+2)); pick_ = cells[yy//54, xx//72]
    p.a[con & (pick_ < .22)] = ids['reinforced-concrete@concrete-boards']; p.a[con & (pick_ > .84)] = ids['reinforced-concrete@concrete-oilstain']; p.a[deep & (yy > 954)] = ids['reinforced-concrete@concrete-soot']
    top = con & ~(shift(1, 0) & shift(2, 0)); left = con & ~shift(0, 1); low = con & ~(shift(-1, 0) & shift(-2, 0) & shift(-3, 0)); right = con & ~(shift(0, -1) & shift(0, -2))
    p.a[low | right] = ids['reinforced-concrete@concrete-soot']; p.a[top | left] = ids['reinforced-concrete@concrete-worn']; return m


def growth(m):
    """dry roots on the garden's ledges. Kelp and dock moss wake only where the run-off reaches them; the taps beside the moss light their lamps"""
    p, d, b = m.P, m.D, m.B
    for x, y, w in ((1186, 902, 38), (1176, 882, 48)):
        p.rect(x, y, w, 6, 'red-brick').rect(x, y-1, 3, 1, 'dock-moss').rect(x+16, y-1, 1, 1, 'root-tap').rect(x+17, y-3, 14, 3, 'signal-lamp@lamp-frost'); p.poly([(x+18, y+6), (1224, y+6), (1224, y+20)], 'red-brick')
    [p.rect(x, y-1, 1, 1, 'tide-kelp') for x, y in ((1036, 940), (1052, 940), (1070, 940), (1088, 940), (1112, 930), (1130, 930), (1150, 930), (1170, 918), (1206, 918))]
    for x in range(1034, 1220, 23): b.rect(x, 872+x % 17, 1, G-872-x % 17, 'moss-wall@moss-dry'); b.rect(x-3, 872+x % 17, 7, 3, 'moss-wall@moss-dry')
    return m


def flood(d, x, y, m_=WHITE, s=1):
    """a floodlight on a bracket; its beam is a placed light"""
    d.rect(x-1, y-8, 3, 8, SCORED).rect(x-7, y, 15, 7, SCORED).rect(x-7, y, 15, 1, LIP).rect(x-5, y+7, 11, 2, m_); return d


def lit():
    from lights import light
    o = dict(mounted=False)
    return [light('spot', 566, 118, 74, spread=58, reach=640, falloff=.35, soft=.6, strength=1.9, colour='dfeef2', name='Flood on the fall', **o),
            light('spot', 216, 246, 270, spread=150, reach=70, falloff=.3, soft=.5, strength=2.4, colour='fff4e4', name='Release lamp'),
            light('spot', 1190, 392, 100, spread=120, reach=380, falloff=.5, soft=.8, strength=1.0, colour='ffcf96', name='Hearth work light', **o),
            light('spot', 1356, 500, 74, spread=80, reach=430, falloff=.5, soft=.8, strength=1.0, colour='ffd6a4', name='Mould flood, left', **o),
            light('spot', 1520, 500, 106, spread=80, reach=430, falloff=.5, soft=.8, strength=1.0, colour='ffd6a4', name='Mould flood, right', **o),
            light('spot', 1125, 776, 90, spread=150, reach=190, falloff=.5, soft=.7, strength=.9, colour='f2ffe6', name='Garden light', **o)]
