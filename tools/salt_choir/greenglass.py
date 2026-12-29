"""Greenglass Annex · Containment Decks. One facility round an octagonal chartreuse viewport: white laboratories over it, twin
service lifts to its left, inspection decks round the process mains at the west end, a cracked vessel in the hall under it, and four
raked tank bays to the east with the exhaust trunk folded round them.

Bay A and Bay B right of the viewport are a pair with an expansion joint between them from their roofs to the ground (x 1399 to 1401).
Nothing on Play crosses it. The rail, the pipes and the cover strip that do are dressing."""
from ship import *
from lights import light, LIT
W, H, GROUND = 2048, 1024, 1000


def room(m, kind, x0, x1, ceil, floor, *items, c=10, frame=STEEL, at=8, **o):
    w, h = x1-x0, floor-ceil; dict(lab=lab, works=works, cell=cell)[kind](m, x0, ceil, w, h, **o)
    if c: inset(m, x0, ceil, w, h, c, 4, frame)
    return fill(m, x0+at, floor, *items)


def structure(m):
    """everything that carries, on Play"""
    p = m.P
    p.rect(0, GROUND, W, H-GROUND, SOOT).rect(0, GROUND, W, 2, LIP).rect(0, GROUND+2, W, 1, INK).rect(0, GROUND+3, W, 9, WELD).rect(0, GROUND+12, W, 2, INK)
    # west: inspection decks round the process mains
    for pts in ([(0, 96), (176, 96), (216, 136), (300, 136)], [(0, 206), (150, 206), (186, 236), (300, 236)], [(58, 318), (176, 318), (206, 342), (300, 342)], [(0, 420), (170, 420), (204, 448), (300, 448)],
                [(58, 532), (180, 532), (214, 560), (300, 560)], [(0, 640), (170, 640), (206, 672), (300, 672)], [(40, 770), (150, 770), (186, 742), (300, 742)], [(0, 862), (60, 862), (98, 900), (214, 900), (250, 862), (384, 862)]): deck(m, pts)
    for x, y in ((58, 318), (58, 532)): p.rect(x, y+3, 5, 14, SCORED).rect(x, y+3, 1, 14, LIP)
    for y in (136, 236, 342, 448, 560, 672, 742): p.rect(314, y, 56, 8, WELD).rect(314, y, 56, 2, LIP).rect(314, y+7, 56, 1, INK)
    # centre west
    deck(m, [(496, 148), (636, 148), (672, 118), (1290, 118), (1322, 142), (1560, 142)]); deck(m, [(496, 240), (604, 240), (640, 212), (1330, 212), (1354, 228), (1700, 228), (1734, 250), (1890, 250)])
    deck(m, [(496, 318), (566, 318), (596, 340), (832, 340)]); deck(m, [(496, 424), (832, 424)]); deck(m, [(496, 512), (724, 512), (742, 526), (846, 526)])
    deck(m, [(832, 304), (1250, 304)]); deck(m, [(832, 526), (1250, 526)], 14)
    # the hall of the cracked vessel: its floor breaks off over the well
    deck(m, [(496, 604), (616, 604), (672, 660), (1108, 660)]); deck(m, [(1176, 660), (1250, 660)])
    p.poly([(1104, 662), (1140, 676), (1137, 684), (1104, 671)], WELD).line([(1104, 661), (1141, 676)], LIP, 2); [p.line([(1138, 678+k*2), (1146+k*3, 690+k*5)], SCORED, 1) for k in range(3)]
    p.poly([(1176, 662), (1166, 668), (1170, 674), (1176, 671)], WELD)
    deck(m, [(384, 712), (540, 712), (576, 748), (1010, 748), (1040, 776), (1250, 776)]); deck(m, [(384, 812), (470, 812), (508, 848), (760, 848), (786, 826), (1090, 826), (1126, 860), (1399, 860)])
    # the pair: each bay has its own roof, floors and legs down to the ground
    for a, b in ((1236, 1399), (1402, 1574)):
        for y in ((304, 482, 660, 752), (304, 482, 556, 640, 752))[a > 1300]: deck(m, [(a, y), (b, y)], 21 if y == 482 else 15 if y in (640, 660) else 11, every=40, gaps=((1396, 1406),))
        for x in (a, b-14): post(p, x, 315, GROUND)
    # east: raked tank bays
    deck(m, [(1560, 142), (1640, 142), (1676, 112), (1866, 112), (1900, 142), (2048, 142)]); deck(m, [(1704, 380), (1924, 380)]); deck(m, [(1624, 500), (1990, 500)]); deck(m, [(1574, 620), (1902, 620)]); deck(m, [(1574, 730), (1776, 730)])
    deck(m, [(1402, 860), (1574, 860), (1602, 884), (1950, 884), (1984, 850), (2048, 850)])
    p.line([(1803, 256), (1560, 608)], WELD, 13).line([(1797, 256), (1554, 608)], LIP, 2).line([(1808, 256), (1565, 608)], INK, 2)
    for x, y0, y1 in ((300, 0, GROUND), (370, 0, GROUND), (482, 0, GROUND), (832, 118, GROUND), (1236, 118, 304), (1402, 142, 304), (1560, 0, 304), (1924, 142, 260), (1776, 730, GROUND), (1690, 500, 620), (1690, 741, 884), (672, 340, 604), (1000, 0, 118), (1690, 142, 228), (660, 748, 848), (1108, 860, GROUND), (640, 848, GROUND), (1924, 884, GROUND), (1960, 500, 850)): post(p, x, y0, y1, 12 if x in (1000, 660, 672, 1690, 1650) else 14)
    for x, y, n, s in ((314, 873, 24, 1), (846, 671, 26, 1), (1236, 671, 24, -1), (832, 351, 20, -1), (846, 315, 0, 1), (496, 251, 22, 1), (1122, 871, 26, 1), (1776, 895, 24, -1), (482, 251, 0, 1)):
        if n: knee(p, x, y, n, s)
    # the frame of the great viewport stands between the hall roof and the specimen floors
    bezel(p, 846, 315, 390, 211, 56, 22, RUST); bezel(p, 850, 319, 382, 203, 54, 8, STEEL)
    for x, y in ((1041, 320), (1041, 509), (853, 420), (1217, 420)): p.rect(x-7, y-3, 14, 14, SCORED).rect(x-7, y-3, 14, 1, LIP).rect(x-3, y+1, 6, 6, YEL)
    # ramp to the west door
    p.poly([(330, 1000), (520, 926), (640, 926), (640, 938), (524, 938), (372, 1000)], WELD); p.line([(330, 999), (520, 925), (640, 925)], LIP, 2); [p.line([(q, 1000-(q-330)*74/190+2), (q, 1000-(q-330)*74/190+11)], INK, 1) for q in range(372, 520, 16)]
    [p.rect(q, 938, 6, 62, SCORED) for q in (528, 600)]
    return m


def west(m):
    """process mains with sight glasses, the lit louvre stack and the twin hoists"""
    b, d = m.B, m.D; infill(m, 0, 0, 300, GROUND, 11)
    for x, w, r, col in ((262, 16, DARK, 60), (232, 11, COPPER, 74)): tube(b, [(x, -10), (x, 1010)], w, r, collar=col)
    tube(d, [(196, -10), (196, 60), (152, 104), (152, 700), (120, 740), (120, 1010)], 24, VESSEL, 30, collar=66, parts=((520, 600, GLOW),))
    tube(d, [(118, -10), (118, 40), (100, 66), (100, 700), (176, 780), (176, 1010)], 27, STEEL, 34, collar=78, parts=((190, 268, GLOW), (440, 610, GLOW)))
    tube(d, [(66, -10), (66, 690), (28, 740), (28, 1010)], 27, STEEL, 34, collar=78, parts=((150, 232, GLOW), (400, 612, GLOW)))
    tube(d, [(24, -10), (24, 660), (-20, 700)], 25, VESSEL, 30, collar=78, parts=((232, 300, GLOW), (460, 640, GLOW)))
    for y in (206, 420, 640): d.poly([(0, y+11), (170, y+11), (150, y+20), (0, y+24)], SCORED).line([(0, y+24), (150, y+20), (170, y+11)], INK, 1)
    for x, y in ((232, 136), (238, 342), (232, 560), (236, 742)): cabinet(d, x, y, 26, 34, BRASS, 2, AMBER); bulkhead(d, x+44, y-52)
    for x, y in ((222, 236), (226, 448), (222, 672)): stores(d, x, y, 60, x+y, 2); pendant(d, x+34, y-90, 16)
    room(m, 'lab', 188, 298, 12, 72, tubes=(204, 252)); m.P.rect(188, 72, 112, 5, WELD).rect(188, 72, 112, 1, LIP); fill(m, 196, 72, ('bench', 52), ('hatch', 20, 36), d=d)
    # louvre stack
    b.rect(314, 0, 56, GROUND, INK); tube(b, [(322, 0), (322, 1000)], 9, DARK, collar=40); tube(b, [(362, 0), (362, 1000)], 7, COPPER, collar=52)
    tops = (22, 60, 158, 194, 258, 300, 364, 402, 474, 516, 586, 628, 690, 770, 812)
    for i, y in enumerate(tops): louvre(m, 324, y, 36, 24) if i not in (3, 10) else (bezel(b, 321, y-3, 42, 30, 4, 3, STEEL, INK), [b.rect(325, y+3+j*5, 34, 2, SCORED) for j in range(4)])
    # twin hoists
    lift(m, 385, 0, 701, (392, 150), 48, seed=2); lift(m, 434, 0, 701, (392, 610), 48, seed=3)
    for x in (396, 445): cylinder(d, x+4, 712, 20, 20, STEEL); [pilot(d, x+12, y) for y in (90, 250, 510)]
    return m


def centre_west(m):
    b, d = m.B, m.D; infill(m, 496, 0, 336, 860, 12); bez = dict(c=12)
    room(m, 'lab', 506, 632, 70, 148, ('bench', 44), ('spin', 26), ('slide', 26, 40), **bez)
    fan(d, 560, 34, 22); fan(d, 612, 34, 22); [b.rect(530, 8+j*52, 112, 4, SCORED) for j in (0, 1)]
    room(m, 'works', 684, 824, 48, 118, ('lockers', 38), ('stores', 36), ('slab', 20, 36), tubes=(712, 786)); cables(d, [(690, 20), (824, 20)], 5)
    room(m, 'works', 500, 596, 172, 240, ('rack', 34), ('desk', 44, AMBER), tubes=(520,), tint=AMBER)
    room(m, 'cell', 656, 826, 134, 212, ('hood', 34, 44), ('still', 24, 64), ('bench', 40), ('cab', 20, 40, VESSEL), c=14, tubes=(672, 760))
    # retorts hang through two storeys beside the shaft
    for i, x in enumerate((506, 548, 590)):
        tube(d, [(x+14, 251), (x+14, 268), (x+22+i*3, 280)], 11, STEEL, collar=20); cylinder(d, x+4, 318+(i > 1)*18, 32, 42, VESSEL, 14, 8, bands=(.45, .72)); d.rect(x+17, 296+(i > 1)*18, 5, 14, INK).rect(x+18, 297+(i > 1)*18, 3, 12, 'acid')
    room(m, 'cell', 690, 826, 256, 340, ('cab', 18, 46, VESSEL), ('dome', 56, 56), ('still', 22, 62), c=16, tubes=(716,))
    room(m, 'works', 502, 600, 356, 424, ('vend', 22), ('stores', 50), tubes=(530,)); ladder(d, 622, 351, 424); slab(d, 642, 424, 20, 38, OXIDE, AMBER)
    room(m, 'works', 690, 758, 370, 424, ('desk', 48, AMBER), tubes=(706,), c=8); slide(d, 780, 424, 36, 44)
    room(m, 'cell', 500, 560, 446, 512, ('hood', 36, 44), c=10, tubes=(514,)); room(m, 'lab', 572, 668, 446, 512, ('scopes', 40), ('sink', 28), c=12)
    room(m, 'lab', 690, 826, 452, 512, c=14, tubes=(706, 770)); fill(m, 700, 512, ('hood', 30, 44)); fill(m, 750, 526, ('bench', 62))
    room(m, 'lab', 500, 664, 538, 604, ('rack', 34), ('scopes', 46), ('spin', 28), ('slide', 24, 38), c=12)
    cylinder(d, 500, 712, 52, 26, STEEL, bands=(.3, .7)); tube(d, [(552, 700), (590, 700), (590, 634), (560, 634), (560, 615)], 9, STEEL, collar=26); manifold(d, 504, 660, 48, 34)
    room(m, 'cell', 594, 720, 684, 748, ('cab', 16, 38, VESSEL), ('bench', 44), ('still', 18, 52), c=12, tubes=(620, 670)); hatch(d, 740, 748, 24, 42); bottles(d, 776, 748, 5)
    room(m, 'works', 392, 476, 742, 812, ('stores', 58), tubes=(420,)); room(m, 'works', 520, 650, 772, 848, ('bunk', 46), ('table', 44), tubes=(540, 600)); stores(d, 684, 848, 60, 8); xf = transformer(d, 762, 848-14, 44, 34); pendant(d, 716, 759, 18)
    return m


def centre(m):
    """domes, specimen stacks, the viewport, the hall with the cracked vessel and the mess"""
    b, d, p = m.B, m.D, m.P; infill(m, 846, 0, 390, 860, 13)
    cell(m, 880, 12, 116, 106, tubes=()); cell(m, 1012, 12, 190, 106, tubes=(1120,)); inset(m, 880, 12, 322, 106, 22, 5)
    still(d, 896, 118, 26, 60); domed(m, d, 934, 118, 62, 84); domed(m, d, 1026, 118, 74, 88); still(d, 1112, 118, 16, 52); hood(d, 1140, 118, 40, 48, seed=8); tube(d, [(966, 34), (966, 14), (1064, 14), (1064, 28)], 9, VESSEL, collar=22); tube(d, [(1212, 0), (1212, 118)], 12, COPPER, collar=36)
    fill(m, 850, 118, ('hatch', 18, 36))
    # specimen stacks, two floors
    for y0, y1, seed in ((129, 212, 21), (223, 304, 22)):
        b.rect(850, y0, 384, y1-y0, INK); x = 854
        for k, w in enumerate((88, 104, 74, 92) if seed == 21 else (70, 92, 104, 92)):
            if (seed, k) == (22, 3): lab(m, x, y0+4, w, y1-y0-4, tubes=(x+28,)); fill(m, x+8, y1, ('scopes', 42), ('slide', 24, 42))
            elif (seed, k) == (22, 0): lab(m, x, y0+4, w, y1-y0-4, tubes=(x+16,)); fill(m, x+8, y1, ('bench', 30), ('spin', 18))
            else: jars(m, x, y1, w, 3, 24, seed*10+k); b.rect(x, y0, w, 5, SCORED)
            inset(m, x, y0+1, w, y1-y0-1, 7, 3, STEEL); x += w+7
    # behind the glass
    panels(b, 866, 335, 352, 171, CHAMBER, INK, 44, 43); [tube(b, [(x, 330), (x, 510)], w, DARK[1:], collar=60) for x, w in ((900, 9), (962, 6), (1086, 12), (1180, 8))]
    b.rect(866, 496, 352, 12, INK); d.rect(880, 502, 324, 5, SCORED).rect(880, 502, 324, 1, LIP)
    domed(m, d, 912, 502, 104, 82); still(d, 1112, 502, 62, 128, ramp=STEEL); still(d, 884, 502, 16, 60); cylinder(d, 1060, 424, 22, 34, GLOW, 8, 8); d.rect(1070, 340, 2, 52, SCORED)
    tube(d, [(964, 416), (964, 384), (1012, 384), (1012, 440), (1036, 466), (1036, 502)], 11, STEEL, 12, collar=34); tube(d, [(1174, 440), (1200, 440), (1200, 500)], 10, STEEL, 12, collar=30); tube(d, [(866, 372), (930, 372), (940, 384), (1012, 384)], 8, VESSEL, collar=30)
    d.rect(1040, 452, 72, 4, SCORED).rect(1040, 452, 72, 1, LIP); [d.rect(x, 440, 1, 12, YEL) for x in range(1042, 1112, 10)]; d.rect(1040, 440, 72, 1, YEL).rect(1040, 446, 72, 1, 'bronze'); ladder(d, 1050, 456, 502)
    for x in (916, 990, 1064, 1138): sourlight(d, x, 336, 34)
    # hall of the cracked vessel
    panels(b, 846, 540, 390, 120, 'fire-door@door-armour', INK, 44, 40); [tube(b, [(x, 540), (x, 660)], 9, DARK, collar=36) for x in (870, 1100, 1210)]; b.rect(690, 540, 142, 120, WELD); [b.rect(x, 640, 3, 20, HAZ) for x in range(846, 1236, 48)]
    crane(p, 890, 1100, 548, 1012, 31, BRASS, hook=False); p.rect(892, 554, 8, 106, 'bronze').rect(892, 554, 2, 106, YEL).rect(892, 652, 8, 8, SCORED).line([(900, 582), (926, 554)], 'bronze', 4)
    p.rect(1096, 540, 5, 14, SCORED).rect(886, 540, 8, 9, SCORED)
    vessel(m, 1012, 618, 66, 39); p.rect(1070, 554, 17, 3, SCORED); d.rect(1072, 557, 13, 2, WHITE).rect(904, 652, 12, 8, SCORED).rect(905, 650, 9, 2, AMBER)
    for x, s in ((956, 1), (1068, -1)): p.poly([(x-s*14, 660), (x-s*10, 640), (x-s*2, 634), (x+s*10, 645), (x+s*20, 653), (x+s*24, 660)], OXIDE).rect(x-20, 656, 42, 4, SCORED).rect(x-20, 656, 42, 1, LIP)
    p.line([(1009, 576), (968, 596)], SCORED, 2).line([(1015, 576), (1056, 596)], SCORED, 2)
    for x in (712, 772): tubelight(d, x, 541, 34)
    fill(m, 700, 660, ('stores', 44), ('desk', 44), ('slab', 20, 40)); fill(m, 1186, 660, ('cab', 18, 40, STEEL, 2, AMBER)); bulkhead(d, 930, 541); bulkhead(d, 1070, 541, WHITE); tubelight(d, 1150, 541, 34)
    ladder(d, 1156, 671, 776); d.ell(1140, 742, 1, 1, 'acid')
    # mess, stores and the seep below the broken floor
    room(m, 'works', 856, 1000, 682, 748, ('vend', 22), ('table', 46), ('table', 46), c=14, wall='industrial-brick@brick-firebox', tubes=(872, 914, 956))
    room(m, 'works', 1050, 1228, 700, 776, ('stores', 50, 2), 26, ('drum', 18, 24, RUST), ('xfmr', 40), tubes=(), c=12); d.poly([(1126, 776), (1132, 768), (1156, 766), (1164, 776)], 'toxic-sludge')
    room(m, 'lab', 854, 962, 766, 826, ('sink', 28), ('cot', 40), ('cab', 16, 34, PALE), c=10); room(m, 'works', 974, 1080, 766, 826, ('rack', 48, 38), ('slab', 18, 34), tubes=(990,)); room(m, 'cell', 1132, 1230, 792, 860, ('dome', 40, 44), ('still', 18, 52), c=12, tubes=(1160,))
    return m


def vessel(m, cx, cy, rx, ry):
    """a containment vessel, split from crown to foot: shell and seams on Play, what is left inside behind it"""
    p, d = m.P, m.D; d.ell(cx, cy, rx-6, ry-6, INK); yy = int(cy+ry*.45); d.mask(np.fromfunction(lambda y, x: (((x-cx)/(rx-7))**2+((y-cy)/(ry-7))**2 <= 1) & (y > yy), d.a.shape), 'acid')
    ball(p, cx, cy, rx, ry, STEEL[1:])
    for f in (-.52, 0, .52): pts = [(cx+rx*f*np.cos(t)+rx*.10*f, cy+ry*np.sin(t)*.99) for t in np.linspace(-1.5, 1.5, 24)]; p.line(pts, INK, 1)
    p.line([(cx-rx+2, cy), (cx+rx-2, cy)], SCORED, 3).line([(cx-rx+2, cy-2), (cx+rx-2, cy-2)], LIP, 1); [p.rect(x, cy, 1, 1, LIP) for x in range(int(cx-rx+6), int(cx+rx-5), 7)]
    r = rng(5)
    def crack(x, y, a, n, t):
        for i in range(n):
            a += r.normal(0, .35); q, z = x+4*np.cos(a), y+4*np.sin(a); p.line([(x, y), (q, z)], 0, max(1, round(t*(1-i/n)))); x, y = q, z
            if t > 2 and r.random() < .3: crack(x, y, a+r.choice([-1, 1])*r.uniform(.7, 1.2), n//3, t*.5)
    crack(cx+10, cy-ry+3, 1.75, 17, 6); crack(cx+4, cy+2, 2.6, 11, 4); crack(cx+8, cy+4, .5, 10, 3); p.poly([(cx+2, cy+3), (cx+18, cy-2), (cx+22, cy+14), (cx+8, cy+18), (cx-3, cy+12)], 0)
    p.rect(cx-9, cy-ry-4, 19, 8, SCORED).rect(cx-9, cy-ry-4, 19, 1, LIP); return m


def bays(m):
    """the two containment bays and what is under them"""
    b, d, p = m.B, m.D, m.P; infill(m, 1250, 143, 310, 717, 14)
    for k, (a, e) in enumerate(((1250, 1386), (1416, 1560))):
        w = e-a; cell(m, a, 315, w, 167, tubes=(), wall=(CHAMBER, 'industrial-brick@brick-glazed')[k]); inset(m, a, 315, w, 167, 16, 5, RUST if k else STEEL); c = (1318, 1488)[k]; g = (392, 376)[k]
        # Gallery: one hanger carries it. It stops short of both legs, and its lamp is bolted underneath.
        p.rect(c-6, 315, 12, g-314, (OXIDE, 'steel-plate@steel-pale')[k]).rect(c-6, 315, 2, g-314, ('copper', SHEET)[k]).rect(c+5, 315, 1, g-314, INK).rect(c-10, 315, 20, 5, SCORED).rect(c-6, 350, 12, 14, HAZ)
        deck(m, [(a+(28, 10)[k], g), (e-(10, 28)[k], g)], 9, every=30, ribs=False); p.rect(c-14, g+9, 28, 3, SCORED); d.rect(c-9, g+12, 18, 2, SHEET).rect(c-8, g+14, 16, 2, WHITE); p.rect(c-10, g+12, 20, 1, INK)
    fill(m, 1284, 392, ('cab', 16, 36, VESSEL, 1, AMBER)); fill(m, 1346, 392, ('hood', 26, 42)); [sourlight(d, x, 316, 24) for x in (1266, 1344, 1500)]
    domed(m, d, 1264, 482, 62, 60); still(d, 1342, 482, 24, 62); tube(d, [(1295, 420), (1295, 412), (1330, 412), (1330, 470), (1342, 470)], 7, VESSEL, 8, collar=26)
    fill(m, 1430, 376, ('bottles', 36), 26, ('cab', 20, 34, RUST, 2, AMBER)); [still(d, x, 482, w, h) for x, w, h in ((1428, 14, 50), (1450, 14, 72), (1520, 26, 78))]; tube(d, [(1435, 432), (1435, 404), (1457, 404), (1457, 410)], 6, STEEL, 6); tube(d, [(1533, 404), (1533, 396), (1546, 396), (1546, 482)], 7, STEEL, 8, collar=30); cylinder(d, 1474, 482, 38, 30, RUST, 8, bands=(.5,)); manifold(d, 1474, 446, 34, 24)
    # cladding: a sheet hung from the roof plate, clear of the gallery and of the leg's cap plate: one touching cell there would make it carry
    for q in (1259, 1538): p.rect(q, 315, 14, 52, 'cladding-panel@cladding-slate').rect(q, 315, 14, 2, LIP).rect(q, 341, 14, 1, INK); [p.rect(q+i, 320, 1, 1, LIP) for i in (2, 11)]
    # across the joint, dressing only: a cover strip, two pipes and the hand rail
    for y in (304, 482, 752): d.rect(1396, y, 10, 3, SHEET).rect(1396, y-12, 10, 1, YEL).rect(1396, y-6, 10, 1, 'bronze')
    for y, r, t in ((330, COPPER, 9), (342, VESSEL, 6)): tube(d, [(1374, y), (1428, y)], t, r, collar=20)
    # over them
    tube(b, [(1250, 22), (1400, 22), (1430, 44), (1560, 44)], 20, VESSEL, 20, collar=52); tube(b, [(1300, -5), (1300, 36)], 12, COPPER, collar=20); tube(d, [(1448, -5), (1448, 66)], 14, STEEL, collar=30); bulkhead(d, 1500, 4); fan(d, 1520, 22, 17)
    room(m, 'works', 1254, 1390, 40, 118, ('pump', 40), ('valves', 48, 42), c=12, tubes=(1280, 1340)); room(m, 'lab', 1420, 1554, 66, 142, ('hood', 34), ('bench', 40), ('slide', 28, 42), c=12)
    room(m, 'cell', 1254, 1392, 142, 212, ('still', 20, 56), ('bench', 40), ('still', 20, 50), ('cab', 16, 38, VESSEL), c=14, tubes=(1290,)); room(m, 'cell', 1424, 1480, 160, 228, ('still', 26, 56), c=10, tubes=(1438,)); hatch(d, 1500, 228, 24, 42, VESSEL, WHITE); rack(d, 1536, 228, 1)
    room(m, 'works', 1254, 1330, 236, 304, ('stores', 52, 2), tubes=(1280,), c=10); slab(d, 1350, 304, 22, 40, 'painted-steel@paint-oxide', AMBER); room(m, 'lab', 1424, 1552, 242, 304, ('rack', 34, 38), ('desk', 46), ('spin', 26), c=10)
    # under them, down to the pump gallery
    # bay A stands on a filter hall two storeys high, bay B on ordinary rooms at levels of its own
    b.rect(1250, 500, 136, 160, 'fire-door@door-armour'); [b.rect(1250, y, 136, 2, INK) for y in (540, 600)]; [cylinder(d, x, 656, 36, 118, VESSEL, 16, bands=(.24, .5, .76)) for x in (1262, 1304, 1346)]
    for x in (1280, 1322, 1364): tube(d, [(x, 541), (x, 526), (x-20, 516), (x-20, 502)], 9, COPPER, 10, collar=26); d.rect(x-3, 584, 7, 34, INK).rect(x-2, 585, 5, 32, 'acid'); d.rect(x-18, 656, 36, 4, INK)
    d.rect(1254, 570, 130, 3, SCORED).rect(1254, 570, 130, 1, LIP); rail_(d, 1254, 570, 130); [tubelight(d, x, 504, 30) for x in (1262, 1334)]; bulkhead(d, 1322, 622)
    room(m, 'lab', 1420, 1554, 504, 556, ('sink', 30), ('bench', 52), ('cab', 20, 40, PALE), c=12); room(m, 'cell', 1420, 1490, 570, 640, ('still', 20, 58), ('cab', 16, 38, VESSEL), c=12, tubes=(1436,)); crane(d, 1494, 1558, 568, 1526, 34); ball(d, 1526, 618, 11, 9, COPPER)
    room(m, 'cell', 1254, 1380, 680, 752, ('bench', 50), ('still', 22, 58), c=14, tubes=(1268, 1330)); room(m, 'works', 1420, 1554, 666, 752, ('slab', 22), ('stores', 72), tubes=(1440, 1510), wall='industrial-brick@brick-firebox')
    room(m, 'works', 1254, 1380, 784, 860, ('rack', 48), ('table', 40), tubes=(1270, 1330)); room(m, 'works', 1420, 1554, 784, 860, ('valves', 54, 44), ('pump', 44), tubes=(1440, 1510))
    return m


def east(m):
    """raked tank bays, the exhaust trunk, and rooms over them"""
    b, d, p = m.B, m.D, m.P; infill(m, 1574, 0, 474, 884, 15)
    room(m, 'works', 1580, 1670, 66, 142, ('stores', 34, 2), ('slab', 20, 38), tubes=(1600,)); room(m, 'lab', 1690, 1860, 30, 112, ('bench', 56), ('desk', 46), ('slide', 32, 44), c=14, tubes=(1706, 1764, 1816)); room(m, 'works', 1880, 1976, 66, 142, ('cab', 22, 40, BRASS), ('valves', 40, 40), tubes=(1900,)); hatch(d, 2000, 142, 26, 46, VESSEL)
    for x in (1590, 1636): cylinder(d, x, 228, 40, 52, VESSEL, 24, bands=(.5, .75)); d.rect(x+17, 168, 6, 10, SCORED)
    room(m, 'lab', 1708, 1890, 164, 239, ('scopes', 50), ('rack', 34), ('sink', 30), ('hatch', 20, 40), c=12, tubes=(1722, 1790, 1836)); m.P.rect(1700, 228, 12, 11, WELD)
    rake = lambda y: 1810-243*(y-256)/352
    for i, (y0, y1, x1) in enumerate(((261, 380, 1914), (391, 500, 1914), (511, 620, 1884), (631, 730, 1762))):
        a, z = (rake(y0)+8, rake(y1)+8) if i < 3 else (1586, 1586); poly = [(a, y0), (x1, y0), (x1, y1), (z, y1)]; b.poly(poly, ('industrial-brick@brick-glazed', CHAMBER)[i % 2])
        for x in range(int(z), x1, 26 if i % 2 else 78): t = max(y0, int(256+(1818-x)*352/243)) if i < 3 else y0; b.rect(x, t, 1, max(0, y1-t), INK)
        for y in range(y0+24, y1, 26): b.rect(int((rake(y) if i < 3 else a)+8), y, x1-int((rake(y) if i < 3 else a)+8), 1, INK) if i % 2 else None
        b.rect(x1-4, y0, 4, y1-y0, SCORED).rect(int(z), y1-4, x1-int(z), 4, INK).rect(int(a), y0, x1-int(a), 5, INK)
        for x in range(int(a)+14, x1-34, 58): sourlight(d, x, y0+1, 28)
    domed(m, d, 1802, 380, 64, 84); still(d, 1880, 380, 18, 60); fill(m, 1744, 380, ('cab', 18, 38, VESSEL)); tube(d, [(1834, 292), (1834, 276), (1889, 276), (1889, 318)], 8, VESSEL, 10, collar=20)
    domed(m, d, 1728, 500, 108, 84); still(d, 1862, 500, 26, 76); tube(d, [(1782, 414), (1782, 404), (1875, 404), (1875, 420)], 9, STEEL, 8, collar=26); fill(m, 1662, 500, ('cab', 20, 40, VESSEL))
    tube(d, [(1600, 560), (1600, 548), (1716, 548), (1716, 532), (1846, 532)], 9, STEEL, 10, collar=30); domed(m, d, 1716, 620, 112, 78); still(d, 1846, 620, 24, 70); still(d, 1622, 620, 16, 44)
    cylinder(d, 1598, 726, 146, 56, GLOW, 0); d.rect(1594, 666, 154, 6, SCORED).rect(1594, 666, 154, 1, LIP).rect(1594, 724, 154, 6, SCORED); [d.rect(x, 672, 5, 54, 'lead-sheet').rect(x, 672, 1, 54, LIP) for x in (1596, 1632, 1668, 1704, 1740)]; tube(d, [(1620, 666), (1620, 646), (1720, 646), (1720, 666)], 8, VESSEL, 8, collar=26)
    # the triangle left of the rake: small pods on brackets
    for x, y, w in ((1582, 330, 116), (1582, 412, 70)): room(m, 'cell' if y < 400 else 'works', x, x+w, y-58, y, ('bench', 38) if w > 100 else ('stores', 40, 2), c=14, tubes=(x+14,)); p.rect(1574, y, w+12, 7, WELD).rect(1574, y, w+12, 2, LIP); rail_(d, 1574, y, w+12)
    # exhaust trunk
    trunk(d, [(2070, 190), (1986, 236), (1948, 300), (1948, 388), (2006, 456), (2006, 548), (1768, 786), (1622, 786), (1600, 884)], 46)
    b.rect(1984, 560, 64, 290, 'fire-door@door-armour'); b.poly([(1870, 850), (1984, 640), (1984, 850)], 'fire-door@door-armour'); bezel(d, 1984, 690, 54, 74, 14, 9, RUST, 'cladding-panel@cladding-sodium'); d.rect(1996, 704, 30, 2, AMBER).rect(1996, 706, 30, 1, WHITE); bulkhead(d, 2010, 676)
    tube(d, [(2060, 470), (2030, 470), (2030, 660), (2060, 690)], 16, STEEL, 20, collar=50)
    # returns under the bays
    tube(d, [(1670, 884), (1670, 850), (1700, 830), (1960, 830), (2010, 800), (2060, 800)], 22, STEEL, 22, collar=54)
    room(m, 'works', 1796, 1866, 812, 884, ('stores', 44, 2), tubes=(1816,)); d.rect(1806, 640, 80, 4, SCORED); return m


def rail_(d, x, y, w):
    d.rect(x, y-12, w, 1, YEL).rect(x, y-6, w, 1, 'bronze'); [d.rect(q, y-12, 1, 12, 'bronze') for q in range(x+3, x+w, 19)]


def undercroft(m):
    """ground floor: stores, the west ramp, the great door, the pump gallery"""
    b, d, p = m.B, m.D, m.P; infill(m, 0, 860, W, 140, 16)
    room(m, 'works', 6, 94, 916, 1000, ('stores', 70), tubes=(30,)); room(m, 'works', 206, 296, 920, 1000, ('stores', 40), ('hatch', 20, 42), tubes=(236,)); stores(d, 100, 1000, 70, 31, 2)
    lab(m, 530, 859, 108, 67, wall='concrete', tubes=(546, 590)); hatch(d, 556, 926, 44, 48, STEEL, WHITE); [p.rect(q, 1000-(q-330)*74//190-3, 3, 3, YEL) for q in range(344, 520, 18)]; panels(b, 528, 938, 112, 62, 'industrial-brick@brick-grime', INK, 40); bulkhead(d, 570, 940); stores(d, 540, 1000, 60, 17, 2)
    room(m, 'works', 384, 478, 884, 944, tubes=(410,), c=10); fill(m, 392, 944, ('valves', 48, 40)); [cylinder(d, x, 1000, 14, h, VESSEL, 5, bands=(.4,)) for x, h in ((452, 40), (470, 46), (488, 50))]; bulkhead(d, 470, 948); b.rect(314, 822, 56, 178, WELD); fan(d, 342, 905, 24); fan(d, 342, 960, 24)
    room(m, 'works', 658, 826, 876, 1000, tubes=(676, 740, 786), wall=WELD); m.P.rect(654, 938, 178, 6, WELD).rect(654, 938, 178, 2, LIP); rail_(d, 654, 938, 178); fill(m, 668, 938, ('stores', 60, 2), ('lockers', 38), ('slab', 20, 38)); fill(m, 664, 1000, ('stores', 76), ('xfmr', 44))
    blastdoor(m, 882, 1000, 180, 122); tubelight(d, 950, 840, 44); stores(d, 1066, 1000, 34, 41, 2)
    room(m, 'lab', 1128, 1232, 876, 936, ('bench', 36), ('hatch', 20, 38), c=10); p.rect(1122, 936, 114, 7, WELD).rect(1122, 936, 114, 2, LIP); rail_(d, 1122, 936, 114); fill(m, 1130, 1000, ('bottles', 40), ('valves', 48, 42)); bulkhead(d, 1180, 944)
    # pump gallery: three tanks stand in a lit sump behind a walkway
    cell(m, 1250, 874, 136, 126, tubes=()); panels(b, 1416, 874, 144, 126, 'industrial-brick@brick-grime', INK, 48)
    for a, e in ((1250, 1386), (1416, 1560)): p.rect(a, 950, e-a, 7, WELD).rect(a, 950, e-a, 2, LIP); rail_(d, a, 950, e-a)
    d.rect(1254, 978, 128, 20, 'acid').rect(1254, 976, 128, 2, 'uranium-glass'); [cylinder(d, 1260+i*42, 978, 28, 74, VESSEL, 12, bands=(.4, .7)) for i in range(3)]; [tube(d, [(1274+i*42, 906), (1274+i*42, 890), (1298+i*42, 890), (1298+i*42, 871)], 7, STEEL, 8, collar=18) for i in range(3)]
    ball(d, 1460, 912, 34, 32, VESSEL); d.rect(1458, 872, 5, 10, SCORED).rect(1426, 911, 69, 3, STEEL[4]).rect(1426, 914, 69, 1, INK); [d.rect(x, 926, 4, 24, SCORED) for x in (1434, 1482)]; ball(d, 1460, 908, 9, 9, GLOW); cylinder(d, 1510, 950, 34, 62, RUST, 10, bands=(.3, .6)); tubelight(d, 1500, 872, 34)
    fill(m, 1424, 1000, ('pump', 44, 30), ('stores', 40, 2), ('ladder', 9, 43)); tubelight(d, 1440, 958, 30, AMBER); d.poly([(1510, 1000), (1516, 996), (1548, 995), (1556, 1000)], 'toxic-sludge')
    tube(d, [(2060, 934), (1980, 934), (1960, 916), (1600, 916)], 30, STEEL, 30, collar=60, parts=((190, 268, GLOW), (330, 408, GLOW)))
    room(m, 'works', 1590, 1770, 938, 1000, ('stores', 60), ('pump', 40), ('stores', 52), tubes=(1610, 1700), c=0); room(m, 'works', 1794, 1918, 938, 1000, ('hatch', 22, 40), ('stores', 70), tubes=(1830,), c=0); room(m, 'works', 1944, 2046, 956, 1000, ('stores', 84, 2), tubes=(1980,), c=0)
    return m


def draw():
    m = Map('greenglass', 'Greenglass Annex · Containment Decks', W, H, version=2); m.fog, m.par, m.view = .30, .10, [704, 280, 960, 540]
    m.about = 'Blast the orange hanger in the left bay at 1318,357 with radius 8: its gallery and lamp fall, the bay beside it stays lit.'
    m.lighting = LIT | dict(ambient=.40)
    hull(m); structure(m); west(m); centre_west(m); centre(m); bays(m); east(m); undercroft(m)
    m.lights = [light('spot', 1318, 410, 90, spread=140, reach=130, strength=2.6, colour='f2f6ff', name='Bay A work lamp', mounted=True), light('spot', 1488, 394, 90, spread=140, reach=130, strength=2.6, colour='f2f6ff', name='Bay B work lamp', mounted=True),
                light('projector', 1041, 338, 90, spread=110, reach=250, strength=1.0, soft=.4, colour='c8ff3a', pattern='caustic', scale=1.6, drift=.2, name='Viewport process light'),
                light('spot', 1078, 558, 134, spread=100, reach=230, strength=3.4, soft=.2, colour='fff0d0', name='Vessel inspection lamp', mounted=True), light('spot', 912, 652, -28, spread=80, reach=170, strength=1.8, soft=.3, colour='ffc46a', name='Vessel floor flood')]
    return m


if __name__ == '__main__': print(write(draw(), REPO/'godot/data/exemplar_maps'))
