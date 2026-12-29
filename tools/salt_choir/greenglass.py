"""Greenglass Annex · Containment Decks. One facility round an octagonal chartreuse viewport: white laboratories over it, twin
service lifts to its left, inspection decks round the process mains at the west end, a cracked vessel in the hall under it, and four
raked tank bays to the east with the exhaust trunk folded round them.

Bay A and Bay B right of the viewport are a pair with an expansion joint between them from their roofs to the ground (x 1399 to 1401).
Nothing on Play crosses it. The rail, the pipes and the cover strip that do are dressing."""
from ship import *
from lights import light, LIT, save
from loads import settle
W, H, GROUND = 2048, 1024, 1000


def structure(m):
    """Everything that carries, on Play. Four spines run through: the upper gallery (rows 240 to 228), the vessel floor (604 to 660), the
    lower gallery (862 to 860) and the ramp from the ground. The storeys between are partitioned and hang between them by hatches."""
    p = m.P
    p.rect(0, GROUND, W, H-GROUND, SOOT).rect(0, GROUND, W, 2, LIP).rect(0, GROUND+2, W, 1, INK).rect(0, GROUND+3, W, 9, WELD).rect(0, GROUND+12, W, 2, INK)
    # west: inspection decks round the process mains
    for pts in ([(0, 96), (176, 96), (216, 136), (300, 136)], [(0, 206), (150, 206), (186, 236), (384, 236)], [(58, 318), (176, 318), (206, 342), (300, 342)], [(0, 420), (170, 420), (204, 448), (300, 448)],
                [(58, 532), (180, 532), (214, 560), (300, 560)], [(0, 640), (170, 640), (206, 672), (300, 672)], [(40, 770), (150, 770), (186, 742), (300, 742)], [(0, 862), (60, 862), (98, 900), (214, 900), (250, 862), (384, 862)]): deck(m, pts, rail=YEL if pts[-1][0] < 384 else SHEET)
    # upper storeys, the spine among them
    deck(m, [(496, 148), (636, 148), (672, 118), (1290, 118), (1322, 142), (1640, 142), (1676, 112), (1866, 112), (1900, 142), (2048, 142)]); deck(m, [(482, 240), (604, 240), (640, 212), (1330, 212), (1354, 228), (1700, 228), (1734, 250), (1960, 250)], 13)
    deck(m, [(496, 318), (566, 318), (596, 340), (832, 340)], 14); deck(m, [(496, 424), (832, 424)], 14); deck(m, [(496, 512), (832, 512)], 14); deck(m, [(846, 304), (1236, 304)]); deck(m, [(846, 526), (1236, 526)], 14, rail=None)
    # vessel floor, broken over the well, and the lower gallery
    deck(m, [(482, 604), (616, 604), (672, 660), (1108, 660)], 13); deck(m, [(1176, 660), (1250, 660)], 13)
    p.poly([(1104, 662), (1140, 676), (1137, 684), (1104, 673)], WELD).line([(1104, 661), (1141, 676)], LIP, 2); [p.line([(1138, 678+k*2), (1146+k*3, 690+k*5)], SCORED, 1) for k in range(3)]
    p.poly([(1176, 662), (1166, 668), (1170, 674), (1176, 671)], WELD)
    deck(m, [(384, 712), (540, 712), (576, 748), (1010, 748), (1040, 776), (1236, 776)]); deck(m, [(384, 862), (520, 862), (536, 848), (760, 848), (786, 826), (1090, 826), (1126, 860), (1399, 860)], 13)
    # the pair: each bay has its own roof, floors and legs down to the ground
    for a, b in ((1236, 1399), (1402, 1574)):
        for y in ((304, 482, 660, 752), (304, 482, 556, 640, 752))[a > 1300]: deck(m, [(a, y), (b, y)], 21 if y == 482 else 15 if y in (640, 660) else 11, every=40, gaps=((1396, 1406),))
    # the floor under each hung gallery is cast right through: a third of the weight of plate and half as strong again, so it takes the gallery's fall
    for x, w in ((1250, 135), (1416, 144)): p.rect(x, 482, w, 22, CAST).rect(x, 482, w, 2, 'reinforced-concrete@concrete-worn').rect(x, 501, w, 3, 'reinforced-concrete@concrete-oilstain')
    post(p, 1366, 504, 752, 12, CAST); p.poly([(1356, 763), (1385, 763), (1385, 784), (1378, 784)], CAST)          # a second leg beside the first takes that fall down to the pump floor
    # east: raked tank bays
    deck(m, [(1560, 304), (1698, 304)]); deck(m, [(1574, 412), (1652, 412)], 9); deck(m, [(1704, 380), (1960, 380)]); deck(m, [(1624, 500), (1960, 500)]); deck(m, [(1574, 620), (1960, 620)]); deck(m, [(1574, 730), (1776, 730)])
    deck(m, [(1402, 860), (1574, 860), (1602, 884), (1950, 884), (1984, 850), (2048, 850)], 13)
    p.line([(1803, 256), (1560, 608)], WELD, 13).line([(1797, 256), (1554, 608)], LIP, 2).line([(1808, 256), (1565, 608)], INK, 2)
    # Piers: what each lets through and what it closes. Openings form a tree, never a ring: in a side view a ring of passages cuts loose
    # whatever it goes round. The upper gallery (rows 212 to 250) is the trunk, open from end to end; what is above it hangs from the hull.
    # Below it 370, 832, 1108, 1236, 1385 and 1402 are solid to the ground, and every pier with a second opening has one of those for a neighbour.
    # So the heavy block round the viewport stands on both its piers, and the way to the vessel hall is down through the viewport chamber itself.
    pier(m, 300, 0, GROUND, doors=(236, GROUND), shuts=(136, 342, 448, 560, 672, 742, 862)); pier(m, 370, 0, GROUND, doors=(236,), shuts=(672, 862, 966)); pier(m, 482, 0, GROUND, doors=(240, 926), shuts=(148, 318, 424, 512, 604, 712, 862, 1000))
    pier(m, 832, 0, GROUND, doors=(212,), shuts=(118, 340, 424, 512, 660, 748, 826, 938, 1000)); pier(m, 1236, 0, 304, doors=(212,), shuts=(118, 304))
    pier(m, 1402, 142, 304, doors=(228, 304), cap=False); pier(m, 1560, 0, 304, doors=(228, 304), shuts=(142,))
    pier(m, 1236, 315, GROUND, shuts=(482, 660, 752, 776, 860, 1000)); pier(m, 1385, 315, GROUND, shuts=(482, 660, 752, 860, 1000)); pier(m, 1402, 315, GROUND, shuts=(482, 556, 640, 752, 860, 950)); pier(m, 1560, 315, GROUND, doors=(860, GROUND), shuts=(482, 556, 640, 752))
    pier(m, 1960, 142, 820, shuts=(250, 380, 500, 620), cap=False); pier(m, 1690, 741, 884, doors=(884,)); pier(m, 1776, 895, GROUND, doors=(GROUND,)); pier(m, 1108, 837, GROUND, shuts=(GROUND,)); pier(m, 640, 859, GROUND, doors=(926,), shuts=(1000,)); pier(m, 1924, 895, GROUND, doors=(GROUND,))
    for y in (448, 560, 742): p.rect(314, y, 56, 13, CAST).rect(314, y, 56, 1, LIP)                 # struts across the flue, between its two piers
    for x, y, n, s in ((846, 673, 22, 1), (496, 253, 20, 1), (1122, 873, 24, 1), (1790, 897, 22, 1), (1574, 241, 20, 1)): knee(p, x, y, n, s)
    p.rect(1770, 741, 6, 100, SCORED).rect(1770, 741, 1, 100, LIP); [ledge(p, 1776, y, 1) for y in (758, 786, 814, 838)]; ladder(m.D, 1792, 726, 884)         # down from the settling tank
    # the great viewport: its frame stands in two cast saddles, so nothing under it looks like a floor
    bezel(p, 846, 315, 390, 211, 56, 22, RUST); bezel(p, 850, 319, 382, 203, 54, 8, STEEL); p.poly([(846, 526), (904, 526), (846, 468)], CAST).line([(846, 468), (904, 526)], LIP, 2).poly([(1236, 526), (1178, 526), (1236, 468)], CAST).line([(1236, 468), (1178, 526)], LIP, 2)
    for x, y in ((1041, 320), (1041, 509), (853, 420), (1217, 420)): p.rect(x-7, y-3, 14, 14, SCORED).rect(x-7, y-3, 14, 1, LIP).rect(x-3, y+1, 6, 6, SHEET)
    # In by the roof, down a hung mast to the gantry, out by the floor beside the rupture. Each cut is in the middle of its span: half goes to either pier.
    way_down(m, 1040, 1066, 304, 42, 452); p.rect(1068, 340, 5, 146, SCORED).rect(1068, 340, 1, 146, LIP); [ledge(p, 1068, y, -1) for y in (356, 384, 412, 478)]; p.rect(1040, 452, 72, 5, SCORED).rect(1040, 452, 72, 2, CHEQUER)
    way_down(m, 1084, 1112, 504, 40, 640); p.rect(1114, 540, 5, 88, SCORED).rect(1114, 540, 1, 88, LIP); [ledge(p, 1114, y, -1) for y in (538, 566, 594, 622)]
    # ramp from the ground to the west door and the stores behind it
    p.poly([(384, 979), (520, 926), (640, 926), (640, 938), (524, 938), (384, 993)], WELD); p.line([(384, 978), (520, 925), (640, 925)], LIP, 2); [p.line([(q, 1000-(q-330)*74/190+2), (q, 1000-(q-330)*74/190+11)], INK, 1) for q in range(388, 520, 16)]
    for q in range(478, 501): p.a[926:926+round((520-q)*53/136), q] = 0             # the door at 482 is cut down to the ramp
    deck(m, [(640, 926), (656, 926), (668, 938), (832, 938)], 9)
    for x, y, s in ((1698, 304, 1), (1652, 412, 1), (1776, 730, 1)): overlook(m, x, y, s)
    for x, y, to in ((40, 318, 424), (40, 532, 648), (22, 770, 846)): ladder(m.D, x, y-12, to); [ledge(p, 0, q, 1) for q in range(y+22, to-12, 28)]                 # the service stair turns back on itself round the open ends of these three
    # hatches, so that every storey has a way up and a way down
    for x0, x1, y, to, steps, side in ((244, 274, 136, 236, None, 0), (206, 236, 236, 342, None, 0), (206, 236, 448, 560, None, 0), (206, 236, 672, 742, None, 0), (262, 290, 862, 1000, (892, 922, 952), 300),
            (706, 738, 118, 212, None, 0), (1160, 1190, 118, 212, None, 0), (1606, 1636, 142, 228, None, 0), (1640, 1670, 228, 304, None, 0),
            (752, 782, 212, 340, None, 0), (800, 828, 340, 424, (396,), 832), (752, 782, 424, 512, None, 0), (800, 828, 512, 660, (544, 576, 608, 636), 832),                    # the ladderway beside the viewport
            (744, 774, 660, 748, None, 0), (596, 626, 748, 848, None, 0), (980, 1010, 748, 826, None, 0), (1200, 1230, 860, 936, (890, 912), 1236), (850, 880, 826, 1000, (858, 890, 922, 954, 978), 846), (700, 730, 848, 938, None, 0), (770, 800, 938, 1000, None, 0),
            (1926, 1956, 250, 380, (282, 314, 346), 1960), (1926, 1956, 380, 500, (410, 440, 470), 1960), (1926, 1956, 500, 620, (530, 560, 590), 1960), (1926, 1956, 620, 884, (650, 682, 714, 746, 778, 810, 848), 1960),
            (1338, 1368, 304, 392, None, 0), (1254, 1284, 482, 570, (512, 540), 1250), (1256, 1286, 752, 860, (782, 808, 834), 1250), (1292, 1322, 660, 752, None, 0), (1527, 1557, 556, 640, (584, 612), 1560), (1480, 1510, 640, 752, None, 0), (1500, 1530, 752, 860, None, 0), (1426, 1456, 860, 936, None, 0)): way_down(m, x0, x1, y, 22 if y == 482 else 15, to, steps=steps, side=side, hang=not steps)
    p.rect(1172, 673, 6, 70, SCORED).rect(1172, 673, 1, 70, LIP); [ledge(p, 1172, y, -1) for y in (694, 716, 738)]      # the way up through the broken floor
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
    for x, y in ((226, 136), (238, 342), (232, 560), (236, 742)): cabinet(b, x, y, 26, 34, BRASS, 2); bulkhead(d, x+44, y-52)
    for x, y in ((236, 448), (222, 672)): stores(b, x, y, 50, x+y, 2); pendant(d, x+34, y-90, 16)
    room(m, 'lab', 188, 298, 12, 72, tubes=(204, 252)); m.P.rect(188, 72, 112, 5, WELD).rect(188, 72, 112, 1, LIP); fill(m, 196, 72, ('bench', 52), ('hatch', 20, 36), d=d)
    # louvre stack
    b.rect(314, 0, 56, GROUND, INK); tube(b, [(322, 0), (322, 1000)], 9, DARK, collar=40); tube(b, [(362, 0), (362, 1000)], 7, COPPER, collar=52)
    tops = (22, 60, 158, 194, 258, 300, 364, 402, 474, 516, 586, 628, 690, 770, 812)
    for i, y in enumerate(tops): louvre(m, 324, y, 36, 24) if i not in (3, 10) else (bezel(b, 321, y-3, 42, 30, 4, 3, STEEL, INK), [b.rect(325, y+3+j*5, 34, 2, SCORED) for j in range(4)])
    # Twin hoists. The two cars docked at the upper gallery are real: floors on brackets off either pier, a roof hung on its own rope.
    # Cut a rope and that roof comes down. The parked cars lower down are dressing and show no light.
    lift(m, 385, 0, 701, (), 48, seed=2); lift(m, 434, 0, 701, (), 48, seed=3); p = m.P
    for x, y, side, wall in ((386, 236, 1, 384), (435, 240, -1, 482)):
        p.rect(384 if side > 0 else 435, y, 48, 6, SCORED).rect(384 if side > 0 else 435, y, 48, 2, CHEQUER); knee(p, wall, y+6, 26, side, 5); q = x+13; p.rect(q, 186, 32-(side < 0)*2, 5, SCORED).rect(q, 186, 32-(side < 0)*2, 1, LIP).rect(q+15, 0, 3, 186, SCORED).rect(q+15, 0, 1, 186, LIP)
        b.rect(x+2, 188, 42, 50, 'cladding-panel@cladding-sodium').rect(x+2, 214, 42, 1, 'bronze'); d.rect(q+4, 191, 22, 2, AMBER); [d.rect(k, 191, 2, y-191, 'bronze') for k in (x+3, x+41)]
    for x, y in ((388, 420), (437, 584)): bezel(b, x, y-46, 40, 48, 6, 4, DARK, 'red-brick@brick-soaked'); b.rect(x+17, y-54, 7, 9, SCORED).rect(x+3, y-16, 34, 1, SCORED)
    for x in (396, 445): cylinder(d, x+4, 712, 20, 20, STEEL); [pilot(d, x+12, y) for y in (90, 510)]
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
    room(m, 'lab', 690, 826, 452, 512, c=14, tubes=(706, 770)); fill(m, 700, 512, ('hood', 30, 44), 4, ('bench', 50))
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
    b.rect(866, 496, 352, 12, INK); d.rect(880, 502, 204, 5, SCORED).rect(880, 502, 204, 1, LIP).rect(1112, 502, 92, 5, SCORED).rect(1112, 502, 92, 1, LIP)
    domed(m, d, 912, 502, 104, 82); still(d, 1112, 502, 62, 128, ramp=STEEL); still(d, 884, 502, 16, 60); cylinder(d, 1084, 412, 22, 34, GLOW, 8, 8); d.rect(1094, 340, 2, 40, SCORED)
    tube(d, [(964, 416), (964, 384), (1012, 384), (1012, 440), (1036, 466), (1036, 502)], 11, STEEL, 12, collar=34); tube(d, [(1174, 440), (1200, 440), (1200, 500)], 10, STEEL, 12, collar=30); tube(d, [(866, 372), (930, 372), (940, 384), (1012, 384)], 8, VESSEL, collar=30)
    [d.rect(x, 440, 1, 12, YEL) for x in range(1042, 1112, 10)]; d.rect(1040, 440, 72, 1, YEL).rect(1040, 446, 72, 1, 'bronze'); ladder(d, 1050, 456, 502)
    for x in (916, 990, 1064, 1138): sourlight(d, x, 336, 34)
    # hall of the cracked vessel
    panels(b, 846, 540, 390, 120, 'fire-door@door-armour', INK, 44, 40); [tube(b, [(x, 540), (x, 660)], 9, DARK, collar=36) for x in (870, 1100, 1210)]; b.rect(690, 540, 142, 120, WELD); [b.rect(x, 640, 3, 20, HAZ) for x in range(846, 1236, 48)]
    crane(p, 890, 1070, 548, 1012, 24, BRASS, hook=False); [p.rect(x, 540, 10, 9, SCORED).rect(x, 540, 10, 1, LIP) for x in (896, 1006, 1056)]; d.rect(892, 554, 8, 106, 'bronze').rect(892, 554, 2, 106, YEL).rect(892, 652, 8, 8, SCORED).line([(900, 582), (926, 554)], 'bronze', 4)
    vessel(m, 1008, 617, 84, 42)
    for x in (712, 772): tubelight(d, x, 541, 34)
    fill(m, 700, 660, ('stores', 44), ('desk', 44), ('slab', 20, 40)); fill(m, 1186, 660, ('cab', 18, 40, STEEL, 2, AMBER)); bulkhead(d, 930, 541); tubelight(d, 1150, 541, 34)
    ladder(d, 1156, 671, 776); d.ell(1140, 742, 1, 1, 'acid')
    # mess, stores and the seep below the broken floor
    room(m, 'works', 856, 1000, 682, 748, ('vend', 22), ('table', 46), ('table', 46), c=14, wall='industrial-brick@brick-firebox', tubes=(872, 914, 956))
    room(m, 'works', 1050, 1228, 700, 776, ('stores', 50, 2), 26, ('drum', 18, 24, RUST), ('xfmr', 40), tubes=(), c=12); d.poly([(1126, 776), (1132, 768), (1156, 766), (1164, 776)], 'toxic-sludge')
    room(m, 'lab', 854, 962, 766, 826, ('sink', 28), ('cot', 40), ('cab', 16, 34, PALE), c=10); room(m, 'works', 974, 1080, 766, 826, ('rack', 48, 38), ('slab', 18, 34), tubes=(990,)); room(m, 'cell', 1132, 1230, 792, 860, ('dome', 40, 44), ('still', 18, 52), c=12, tubes=(1160,))
    return m


def vessel(m, cx, cy, rx, ry):
    """The containment vessel is a real shell, seven cells thick, slung from the hoist and sat in a cradle. Its manway faces the gallery door
    and the rupture faces the broken floor, so an inspection goes in at one end and out at the other"""
    p, d, b = m.P, m.D, m.B; yy, xx = np.mgrid[0:H, 0:W]; q = ((xx+.5-cx)/rx)**2+((yy+.5-cy)/ry)**2; inner = ((xx+.5-cx)/(rx-8))**2+((yy+.5-cy)/(ry-8))**2
    b.mask(q < .98, INK); b.mask((q < .9) & ((xx % 22 == 0) | (yy % 18 == 0)), SCORED); ball(p, cx, cy, rx, ry, STEEL[1:]); p.mask((q > .86) & (q < 1) & (xx % 27 < 2), INK); p.mask(inner < 1, 0)
    for x in range(int(cx-rx+22), int(cx+rx-20), 16): p.rect(x, cy-ry*np.sqrt(max(0, 1-((x-cx)/rx)**2))+3, 2, 2, LIP)
    # rupture: a torn edge from the shoulder down to the sill, the plates bent out over the floor
    r = rng(5); tear = [(cx+44, cy-ry*.86), (cx+38, cy-20), (cx+47, cy-9), (cx+40, cy+2), (cx+48, cy+12), (cx+44, cy+24)]; edge = np.interp(np.arange(H), [y for _, y in tear], [x for x, _ in tear]); jag = np.round(noise(H, 5, 7, 4)); torn = (xx > (edge+jag)[:, None]) & (yy > cy-ry*.86) & (yy < cy+24) & (q < 1.02); p.mask(torn, 0)
    p.poly([(cx+46, cy-ry*.86), (cx+72, cy-ry*.98), (cx+76, cy-ry*.86), (cx+50, cy-ry*.66)], 'steel-plate@steel-burnt').poly([(cx+44, cy+25), (cx+84, cy+33), (cx+92, cy+43), (cx+52, cy+43)], 'steel-plate@steel-burnt'); p.line([(cx+44, cy+24), (cx+84, cy+32)], LIP, 2)
    for x0, y0, a, n in ((cx+40, cy-24, 2.9, 7), (cx+30, cy-33, 2.6, 6)):
        x, y = x0, y0
        for i in range(n): a += r.normal(0, .3); u, v = x+4*np.cos(a), y+4*np.sin(a); p.line([(x, y), (u, v)], INK, 2); x, y = u, v
    # manway: a framed ring at the gallery end, sill level with the inside
    x = int(cx-rx+22); p.rect(cx-rx-2, cy-21, 26, 44, 0); b.rect(cx-rx+2, cy-21, 22, 44, INK); p.rect(cx-rx+4, cy-30, 22, 9, CAST).rect(cx-rx+4, cy-30, 22, 1, LIP).rect(cx-rx+4, cy-22, 22, 1, INK); d.rect(cx-rx+8, cy-21, 13, 2, SHEET).rect(cx-rx+9, cy-19, 11, 1, WHITE)
    # floor inside, and the cradle whose ends are steps
    p.poly([(cx-rx+2, cy+23), (cx+48, cy+25), (cx+40, cy+36), (cx-rx+26, cy+36)], SCORED).rect(cx-rx+2, cy+23, rx+44, 2, CHEQUER)
    for k in range(5): p.rect(cx-rx-26+k*6, cy+43-k*4, 6*(5-k)+4, 4, CAST).rect(cx-rx-26+k*6, cy+43-k*4, 6, 1, LIP)
    p.poly([(cx-52, cy+43), (cx-40, cy+30), (cx+38, cy+30), (cx+52, cy+43)], SCORED)
    # sling, and what is left of the charge: a stain and a film, both paint
    p.line([(cx+4, 578-31), (cx-30, cy-ry+5)], SCORED, 3).line([(cx+4, 578-31), (cx+34, cy-ry+6)], SCORED, 3).rect(cx-6, 566, 20, 5, SCORED); b.poly([(cx-40, cy+22), (cx-22, cy+14), (cx+10, cy+17), (cx+40, cy+12), (cx+44, cy+23)], 'toxic-sludge'); d.rect(cx-34, cy+21, 70, 2, 'acid'); pendant(d, cx-20, cy-ry+7, 6, AMBER); return m


def bays(m):
    """the two containment bays and what is under them"""
    b, d, p = m.B, m.D, m.P; infill(m, 1250, 143, 310, 717, 14)
    for k, (a, e) in enumerate(((1250, 1386), (1416, 1560))):
        w = e-a; cell(m, a, 315, w, 167, tubes=(), wall=(CHAMBER, 'industrial-brick@brick-glazed')[k]); inset(m, a, 315, w, 167, 16, 5, RUST if k else STEEL); c = (1318, 1488)[k]; g = (392, 376)[k]
        # Gallery: one hanger carries it. It stops short of both legs, and its lamp is bolted underneath.
        p.rect(c-6, 315, 12, g-314, (OXIDE, 'steel-plate@steel-pale')[k]).rect(c-6, 315, 2, g-314, ('copper', SHEET)[k]).rect(c+5, 315, 1, g-314, INK).rect(c-10, 315, 20, 5, SCORED).rect(c-6, 350, 12, 14, HAZ)
        deck(m, [(a+(28, 10)[k], g), (e-(10, 28)[k], g)], 9, every=30, ribs=False); p.rect(a+(28, 10)[k], g+3, 98, 4, CAST).rect(a+(28, 10)[k], g+7, 98, 2, 'reinforced-concrete@concrete-oilstain'); p.rect(c-14, g+9, 28, 3, SCORED); d.rect(c-9, g+12, 18, 2, SHEET).rect(c-8, g+14, 16, 2, WHITE); p.rect(c-10, g+12, 20, 1, INK)
    fill(m, 1284, 392, ('cab', 16, 36, VESSEL, 1)); [sourlight(d, x, 316, 24) for x in (1278, 1500)]; m.bulk += [(1312, 1324, 392), (1482, 1494, 376)]
    domed(m, d, 1290, 482, 56, 58); still(d, 1354, 482, 22, 62); tube(d, [(1318, 422), (1318, 414), (1348, 414), (1348, 470), (1354, 470)], 7, VESSEL, 8, collar=26)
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
    room(m, 'works', 1254, 1330, 236, 304, ('stores', 52, 2), tubes=(1280,), c=10); room(m, 'lab', 1424, 1552, 242, 304, ('rack', 34, 38), ('desk', 46), ('spin', 26), c=10)
    # under them, down to the pump gallery
    # bay A stands on a filter hall two storeys high, bay B on ordinary rooms at levels of its own
    b.rect(1250, 500, 136, 160, 'fire-door@door-armour'); [b.rect(1250, y, 136, 2, INK) for y in (540, 600)]; [cylinder(d, x, 656, 36, 118, VESSEL, 16, bands=(.24, .5, .76)) for x in (1262, 1304, 1346)]
    for x in (1280, 1322, 1364): tube(d, [(x, 541), (x, 526), (x-20, 516), (x-20, 502)], 9, COPPER, 10, collar=26); d.rect(x-3, 584, 7, 34, INK).rect(x-2, 585, 5, 32, 'acid'); d.rect(x-18, 656, 36, 4, INK)
    deck(m, [(1250, 570), (1385, 570)], 8, every=40, ribs=False); way_down(m, 1318, 1348, 570, 8, 660, hang=True); [tubelight(d, x, 504, 30) for x in (1262, 1334)]; bulkhead(d, 1322, 622)
    room(m, 'lab', 1420, 1554, 504, 556, ('sink', 30), ('bench', 52), ('cab', 20, 40, PALE), c=12); room(m, 'cell', 1420, 1490, 570, 640, ('still', 20, 58), ('cab', 16, 38, VESSEL), c=12, tubes=(1436,)); crane(d, 1494, 1558, 568, 1526, 34); ball(d, 1526, 618, 11, 9, COPPER)
    room(m, 'cell', 1254, 1380, 680, 752, ('bench', 50), ('still', 22, 58), c=14, tubes=(1268, 1330)); room(m, 'works', 1420, 1554, 666, 752, ('slab', 22), ('stores', 72), tubes=(1440, 1510), wall='industrial-brick@brick-firebox')
    neutraliser(m); room(m, 'works', 1420, 1554, 784, 860, ('valves', 54, 44), ('pump', 44), tubes=(1440, 1510))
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
    room(m, 'cell', 1582, 1690, 246, 304, ('bench', 38), c=14, tubes=(1596,)); room(m, 'works', 1582, 1650, 354, 412, ('stores', 40, 2), c=14, tubes=(1596,))
    # exhaust trunk
    trunk(d, [(2070, 190), (1986, 236), (1948, 300), (1948, 388), (2006, 456), (2006, 548), (1768, 786), (1622, 786), (1600, 884)], 46)
    b.rect(1984, 560, 64, 290, 'fire-door@door-armour'); b.poly([(1870, 850), (1984, 640), (1984, 850)], 'fire-door@door-armour'); bezel(d, 1984, 690, 54, 74, 14, 9, RUST, 'cladding-panel@cladding-sodium'); d.rect(1996, 704, 30, 2, AMBER).rect(1996, 706, 30, 1, WHITE); bulkhead(d, 2010, 676)
    tube(d, [(2060, 470), (2030, 470), (2030, 660), (2060, 690)], 16, STEEL, 20, collar=50)
    # returns under the bays
    tube(d, [(1670, 884), (1670, 850), (1700, 830), (1960, 830), (2010, 800), (2060, 800)], 22, STEEL, 22, collar=54)
    room(m, 'works', 1796, 1866, 812, 884, ('stores', 44, 2), tubes=(1816,)); d.rect(1806, 640, 80, 4, SCORED); return m


def acid_cell(m):
    """The one live acid installation. Reference: Standard grid A9 and the fire and vapour sheet, where Glazed Lining lost no cell and copper
    went in seconds. An enamelled vessel with a glazed lining hangs on enamel straps over a glazed sump that holds the whole charge.
    Nothing stands in the sump but the prop: legs would dam the spill between them.

    The drain in its underside is Chemical Glass over an orange collar. Broken, it lets the charge into the sump. A copper prop stands in
    that sump and holds the cell's lid open in the room above: the acid eats its foot and the lid comes down on the hatch, so a spill
    shuts itself in. The soda-ash hopper beside the hatch is the way to make it safe again: it turns acid to brine."""
    p, b, d = m.P, m.B, m.D; L, E = 'glazed-lining', 'enamel-steel@enamel-jade'
    panels(b, 1250, 873, 135, 127, 'industrial-brick@brick-glazed', INK, 34, 32); b.rect(1250, 873, 135, 6, INK); [tube(b, [(x, 873), (x, 1000)], w, DARK[1:], collar=50) for x, w in ((1346, 7), (1358, 5))]
    p.rect(1250, 873, 4, 127, L).rect(1381, 873, 4, 127, L).rect(1250, 994, 135, 6, L)
    p.poly(octagon(1258, 897, 68, 44, 9), E).poly(octagon(1261, 900, 62, 38, 8), L).poly(octagon(1265, 904, 54, 30, 6), 0); a = p.a[908:934, 1265:1319]; a[a == 0] = p.ids['acid']
    for x in (1268, 1299): p.rect(x, 871, 12, 28, E).rect(x-3, 873, 18, 5, E)
    p.rect(1287, 934, 11, 7, 'chemical-glass'); d.rect(1282, 942, 21, 5, SIGNAL).rect(1282, 942, 21, 1, 'copper').rect(1288, 947, 9, 3, HAZ); tube(d, [(1271, 897), (1271, 886), (1256, 886)], 7, VESSEL, 6); handwheel(d, 1290, 886, 6, 'bronze'); d.rect(1289, 891, 3, 6, SCORED)
    p.rect(1368, 938, 13, 4, E); ladder(b, 1370, 876, 938); sourlight(d, 1262, 874, 26); tubelight(d, 1352, 874, 22); return m


def neutraliser(m):
    """the room over the acid cell: its hatch, the lid held up on the copper prop, and the soda-ash hopper with a drop tube into the sump"""
    p, b, d = m.P, m.B, m.D; works(m, 1254, 784, 126, 76, 'reinforced-concrete@concrete-oilstain', (1262,)); way_down(m, 1312, 1344, 860, 13, None, ladder_=False); m.ways[-1] = ('propped', *m.ways[-1][1:])          # the prop stands in this one: reopen() must leave it
   
    p.rect(1336, 834, 4, 160, 'copper@copper-roll'); p.rect(1304, 828, 41, 6, "steel-plate@steel-pale").rect(1304, 828, 41, 1, SHEET).rect(1304, 832, 41, 2, "steel-plate@steel-matte")
    # The hopper is hung off the bay leg alone, clear of the floor, so that pulling its plug takes weight off everything and moves nothing else
    p.rect(1351, 784, 34, 9, SCORED).rect(1351, 784, 34, 1, LIP).rect(1351, 793, 3, 39, SCORED).rect(1379, 793, 3, 39, SCORED).poly([(1351, 828), (1354, 828), (1364, 844), (1364, 850), (1360, 850)], SCORED).poly([(1382, 828), (1379, 828), (1373, 844), (1373, 850), (1376, 850)], SCORED)
    p.rect(1361, 860, 15, 14, 0).rect(1347, 793, 4, 67, SCORED).rect(1347, 793, 1, 67, LIP).rect(1347, 784, 6, 9, SCORED); a = p.a[797:844, 1354:1379]; a[a == 0] = p.ids['soda-ash']; p.rect(1364, 844, 9, 6, SIGNAL).rect(1364, 846, 9, 2, HAZ); d.rect(1361, 851, 2, 9, 'bronze').rect(1374, 851, 2, 9, 'bronze')
    fill(m, 1258, 860, ('valves', 34, 40)); return m


def undercroft(m):
    """ground floor: stores, the west ramp, the great door, the pump gallery"""
    b, d, p = m.B, m.D, m.P; infill(m, 0, 860, W, 140, 16)
    room(m, 'works', 6, 94, 916, 1000, ('stores', 70), tubes=(30,)); room(m, 'works', 206, 296, 920, 1000, ('stores', 40), ('hatch', 20, 42), tubes=(236,)); stores(d, 100, 1000, 70, 31, 2)
    lab(m, 530, 859, 108, 67, wall='concrete', tubes=(546, 590)); hatch(d, 556, 926, 44, 48, STEEL, WHITE); [d.rect(q, 1000-(q-330)*74//190-3, 3, 3, YEL) for q in range(398, 520, 18)]; panels(b, 528, 938, 112, 62, 'industrial-brick@brick-grime', INK, 40); bulkhead(d, 570, 940); stores(d, 540, 1000, 60, 17, 2)
    room(m, 'works', 384, 478, 884, 944, tubes=(410,), c=10); fill(m, 392, 944, ('valves', 48, 40)); [cylinder(d, x, 1000, 14, h, VESSEL, 5, bands=(.4,)) for x, h in ((452, 40), (470, 46), (488, 50))]; bulkhead(d, 470, 948); b.rect(314, 822, 56, 178, WELD); fan(d, 342, 905, 24); fan(d, 342, 960, 24)
    room(m, 'works', 658, 826, 876, 1000, tubes=(676, 740, 786), wall=WELD); fill(m, 668, 938, ('stores', 60, 2), ('lockers', 38), ('slab', 20, 38)); fill(m, 664, 1000, ('stores', 76), ('xfmr', 44))
    blastdoor(m, 882, 1000, 180, 122); tubelight(d, 950, 840, 44); stores(d, 1066, 1000, 34, 41, 2)
    room(m, 'lab', 1128, 1232, 876, 936, ('bench', 36), ('hatch', 20, 38), c=10); deck(m, [(1122, 936), (1236, 936)], 8, ribs=False); way_down(m, 1138, 1168, 936, 8, 1000, hang=True); fill(m, 1174, 1000, ('valves', 48, 42)); bulkhead(d, 1180, 944)
    # pump gallery: three tanks stand in a lit sump behind a walkway
    acid_cell(m); panels(b, 1416, 874, 144, 126, 'industrial-brick@brick-grime', INK, 48); deck(m, [(1416, 936), (1560, 936)], 8, ribs=False); way_down(m, 1480, 1510, 936, 8, 1000, hang=True)
    ball(b, 1482, 904, 24, 22, VESSEL); b.rect(1480, 872, 5, 10, SCORED); cylinder(b, 1518, 936, 34, 54, RUST, 10, bands=(.3, .6)); tubelight(d, 1500, 874, 34)
    fill(m, 1424, 1000, ('pump', 44, 30), ('stores', 40, 2)); tubelight(d, 1440, 946, 30, AMBER); pass
    tube(d, [(2060, 934), (1980, 934), (1960, 916), (1600, 916)], 30, STEEL, 30, collar=60, parts=((190, 268, GLOW), (330, 408, GLOW)))
    room(m, 'works', 1590, 1770, 938, 1000, ('stores', 60), ('pump', 40), ('stores', 52), tubes=(1610, 1700), c=0); room(m, 'works', 1794, 1918, 938, 1000, ('hatch', 22, 40), ('stores', 70), tubes=(1830,), c=0); room(m, 'works', 1944, 2046, 956, 1000, ('stores', 84, 2), tubes=(1980,), c=0)
    return m


def draw():
    m = Map('greenglass', 'Greenglass Annex · Containment Decks', W, H, version=2); m.fog, m.par, m.view = .30, .10, [704, 280, 960, 540]
    m.about = 'Blast the orange hanger in the left bay at 1318,357 with radius 8: its gallery and lamp fall, the bay beside it stays lit.'
    m.lighting = LIT | dict(ambient=.40)
    hull(m); structure(m); west(m); centre_west(m); centre(m); bays(m); east(m); undercroft(m); settle(reopen(m))
    m.lights = [light('spot', 1318, 407, 90, spread=140, reach=130, strength=2.6, colour='f2f6ff', name='Bay A work lamp', mounted=True), light('spot', 1488, 391, 90, spread=140, reach=130, strength=2.6, colour='f2f6ff', name='Bay B work lamp', mounted=True),
                light('projector', 1041, 338, 90, spread=110, reach=250, strength=1.0, soft=.4, colour='c8ff3a', pattern='caustic', scale=1.6, drift=.2, name='Viewport process light'),
                light('spot', 1078, 558, 134, spread=100, reach=230, strength=3.4, soft=.2, colour='fff0d0', name='Vessel inspection lamp', mounted=True), light('spot', 912, 652, -28, spread=80, reach=170, strength=1.8, soft=.3, colour='ffc46a', name='Vessel floor flood')]
    return m


if __name__ == '__main__': print(save(draw()))
