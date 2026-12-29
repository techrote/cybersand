"""Grow Ladder · Terraces. Old ship machinery that a farm has grown into: the orchard hung under awnings, the wet ladder, the lemon
tree on its yellow bracket, a tree fern up the light well, the vaulted orchid house, the wing whose water failed, and the hollows.

The wet ladder is real. A header tank stands plugged at (262,262) above four trays of still water that step down to the pond. Break
the sluice and the head runs tray by tray over each right-hand lip into the pond, which has room for all of it. Risen three rows, the
pond finds the rim of a standpipe and wakes a sealed propagation case under it. Every other fall in the district has long been dry.

Each bay is a shaft of its own let down from the orchard deck. The piers at 480 and 1572 are whole from there to the ground, so
whatever is opened between them has somewhere to put its load."""
from flora import *
from lights import light, LIT, save
from loads import settle
W, H, GROUND = 2048, 1024, 1006
OLD, SEEP, IRON = 'steel-plate@steel-splice', 'reinforced-concrete@concrete-seep', 'painted-steel@paint-oxide'
GOLD = 'painted-steel@paint-hazard'
WARM = 'dark-glass@glass-lit'
TRAYS = [(276, 330), (336, 372), (396, 414), (456, 456)]                # left edge and floor row of each step


_infill = infill
def infill(*a, near=1, **o): return _infill(*a, near=near, **o)          # the plants need the room on B


def walk(m, pts, seed=0, t=11, cover=.45, hang=16, **o):
    """a deck with thirty years of growth on it"""
    deck(m, pts, t, plate=OLD, every=o.pop('every', 58), **o)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if y0 == y1 and cover and x1-x0 > 20: moss(m, int(x0), int(x1), int(y0), seed+int(x0), cover, hang)
    return m


def basin(p, x0, x1, y, depth, level, wall=5, left=None, m=SEEP, floor=9):
    """a watertight trough on Play: floor row y, still water to `level` rows deep, right lip one row above it"""
    p.rect(x0, y, x1-x0, floor, m).rect(x0, y, x1-x0, 1, SCORED).rect(x0, y-(left or depth), wall, left or depth, m).rect(x1-wall, y-depth, wall, depth, m).rect(x0, y-(left or depth), wall, 2, LIP).rect(x1-wall, y-depth, wall, 1, LIP)
    p.rect(x0+wall, y-level, x1-x0-2*wall, level, 'water'); return p


def mast(m, x, y0, y1, side, first=22):
    """a hung climbing mast from the underside of a deck, with ledges out to one side"""
    p = m.P; p.rect(x, y0, 4, y1-y0, SCORED).rect(x, y0, 1, y1-y0, LIP).rect(x-1, y1-3, 6, 3, SCORED); [ledge(p, x+(4 if side > 0 else 0), y, side) for y in range(y0+first, y1, 28)]; return m


def rake(p, x0, y0, x1, y1, t=14):
    """a cast girder at a slope, its upper edge from (x0, y0) to (x1, y1)"""
    p.poly([(x0, y0), (x1, y1), (x1, y1+t), (x0, y0+t)], CAST).line([(x0, y0), (x1, y1)], LIP, 2).line([(x0, y0+t-1), (x1, y1+t-1)], INK, 1)
    for u in np.linspace(.06, .94, max(2, int((x1-x0)/44))): x, y = x0+(x1-x0)*u, y0+(y1-y0)*u; p.rect(x, y+3, 2, t-5, SCORED)
    return p


def dryfall(b, x, y, w, h, seed):
    """where a fall used to be: lime crust and moss down the wall. The only bright water left in the district is water"""
    r = rng(seed); b.rect(x, y, w, h, 'granite-block@granite-dark')
    for q in range(x, x+w, 2): n = int(h*r.uniform(.45, 1)); b.rect(q, y, 2, n, ('salt-plaster', 'moss-wall@moss-deep', 'lime-plaster', 'moss-wall', 'chalk-block')[int(r.integers(5))])
    b.rect(x-2, y+h-4, w+4, 3, 'chalk-block'); return b


def structure(m):
    p = m.P; p.rect(0, GROUND, W, H-GROUND, SOOT).rect(0, GROUND, W, 2, LIP).rect(0, GROUND+3, W, 9, OLD)
    walk(m, [(0, 150), (96, 150), (146, 206), (480, 206)], 1); walk(m, [(480, 112), (566, 112), (638, 188), (1210, 188), (1236, 168), (1572, 168)], 2, cover=.3); walk(m, [(1572, 168), (1640, 196), (1866, 196), (1926, 140), (2048, 140)], 3, cover=.7)
    deck(m, [(380, 206), (480, 112)], 8, plate=OLD, ribs=False)
    for y in (300, 410, 520): walk(m, [(0, y), (190, y)], y, cover=.35)
    walk(m, [(0, 690), (190, 690)], 5, cover=.8, hang=26); walk(m, [(190, 590), (500, 590)], 6); walk(m, [(190, 690), (300, 690), (330, 712), (500, 712)], 7)
    walk(m, [(562, 336), (686, 336)], 8, 9, .3, rail=YEL); walk(m, [(640, 440), (900, 440)], 9, 13, .3)
    walk(m, [(490, 646), (1110, 646)], 10, 14, cover=.6, gaps=((480, 906),)); walk(m, [(490, 740), (906, 740), (942, 756), (1580, 756)], 11, cover=.8, hang=26)
    walk(m, [(490, 905), (752, 905), (796, 872), (1004, 872), (1048, 905), (1322, 905), (1360, 878), (1580, 878)], 12, cover=.7, hang=22)
    walk(m, [(1104, 440), (1580, 440)], 13, 13, cover=.3); walk(m, [(1572, 330), (1650, 330), (1704, 384), (2048, 384)], 14, 13, cover=.15, hang=8); walk(m, [(1572, 480), (2048, 480)], 15, 13, cover=.3)
    walk(m, [(1572, 604), (1636, 604), (1660, 622), (2048, 622)], 16, cover=.1, hang=8); walk(m, [(1572, 700), (1690, 700), (1732, 742), (2048, 742)], 17, cover=.4)
    walk(m, [(1572, 806), (1640, 806), (1684, 850), (1716, 850)], 18, cover=.8)
    o = dict(w=12, body=OLD)
    pier(m, 188, 206, 834, doors=(690,), shuts=(300, 410, 520, 590), cap=False, **o); pier(m, 480, 112, GROUND, shuts=(206, 590, 712, 905, GROUND), **o)
    pier(m, 894, 188, GROUND, doors=(740, 872), shuts=(440, 646, GROUND), **o); pier(m, 1104, 188, GROUND, doors=(905,), shuts=(440, 646, 756, GROUND), **o); pier(m, 1572, 0, GROUND, doors=(168,), shuts=(440, 640, 756, 878, GROUND), **o)
    pier(m, 1000, 756, 872, doors=(872,), **o); pier(m, 1290, 756, 905, doors=(905,), **o); pier(m, 1290, 905, GROUND, shuts=(GROUND,), **o); pier(m, 700, 905, GROUND, doors=(GROUND,), **o); pier(m, 1900, 742, GROUND, shuts=(930, GROUND), **o)
    # The archive's column at 1820 is gone: its load crosses to either side in a deeper beam, as the wet ladder's does at 480
    p.rect(1752, 397, 148, 11, WELD).rect(1752, 397, 148, 1, LIP).rect(1752, 405, 148, 3, SCORED); [p.rect(x, 399, 2, 6, SCORED) for x in range(1762, 1896, 18)]; [p.poly([(x, 397), (x+s*20, 397), (x, 408)], SCORED) for x, s in ((1752, -1), (1900, 1))]
    for x, y, n, s in ((480, 217, 22, -1), (492, 660, 46, 1), (894, 660, 26, -1), (1116, 199, 26, 1), (1584, 493, 20, 1), (1584, 753, 22, 1), (188, 311, 20, -1), (188, 421, 20, -1)): knee(p, x, y, n, s)
    # Ways down. West: the propagation rooms, then by the cisterns to the lily steps, or on down the hull to the ground under them.
    for x0, x1, y, t, to, x, s in ((28, 54, 150, 11, 300, 0, 1), (28, 54, 410, 11, 520, 0, 1), (16, 42, 690, 11, GROUND, 0, 1), (152, 178, 300, 11, 410, 188, -1), (152, 178, 520, 11, 690, 188, -1),
            (1076, 1102, 188, 11, 646, 1104, -1), (1076, 1102, 646, 14, 756, 1104, -1), (908, 934, 646, 14, 748, 906, 1), (1118, 1144, 905, 11, GROUND, 1116, 1), (908, 934, 872, 11, GROUND, 906, 1),
            (1542, 1568, 168, 11, 296, 1572, -1), (1542, 1568, 878, 11, GROUND, 1572, -1), (2020, 2046, 140, 11, 384, 2048, -1), (2020, 2046, 480, 13, 622, 2048, -1), (1588, 1614, 700, 11, 806, 1584, 1), (1914, 1940, 742, 11, 930, 1912, 1), (2020, 2046, 930, 11, GROUND, 2048, -1)):
        way_down(m, x0, x1, y, t, to, steps=range(y+t+20, to-14, 28), side=x)
    for x0, x1, y, t, to in ((282, 308, 206, 11, 258), (398, 424, 712, 11, 872), (950, 976, 756, 11, 872), (846, 872, 872, 11, GROUND), (1812, 1838, 384, 24, 480), (1690, 1716, 622, 11, 716)): way_down(m, x0, x1, y, t, to)
    mast(m, 428, 723, 840, -1); mast(m, 682, 345, 420, 1, 14); ladder(m.D, 696, 326, 440); mast(m, 980, 767, 836, -1, 18); mast(m, 876, 883, 980, -1); mast(m, 1842, 408, 458, -1, 14); mast(m, 1720, 633, 690, -1, 18)
    # West of 480 the water garden and the lemon bay are one place: the last tray passes under the transfer beam and so can anyone else.
    # the lemon tree's bracket: yellow, riveted, off one post
    for x, y, n in ((574, 345, 1), (894, 453, -1)):
        far = 112 if n > 0 else 180
        for t in np.linspace(0, 1, 60): q = x+n*far*t; h = 74*(1-t)**2.2; p.rect(q, y, 3, max(7, h*.34), GOLD).rect(q, y+h, 3, 6, GOLD)
        for t in (.12, .26, .42): q = x+n*far*t; p.rect(q, y, 4, 74*(1-t)**2.2+3, GOLD)
    p.rect(562, 336, 12, 104, GOLD).rect(556, 440, 24, 7, SCORED).rect(556, 447, 12, 200, OLD).rect(556, 447, 2, 200, LIP)
    return m


def orchard(m):
    """top deck: magenta strands and pitchers at the west end, the hung orchard under its awnings, the wisteria terrace"""
    b, d, p = m.B, m.D, m.P; infill(m, 0, 0, 480, 206, 21); infill(m, 480, 0, 1092, 188, 22); infill(m, 1572, 0, 476, 200, 23)
    room(m, 'works', 6, 100, 60, 150, ('stores', 50, 2), tubes=(24,), c=10); drape(b, 88, 334, 30, 3, 84, LEAF, ('cloner', 'tower-fungus', 'cloner')); drape(d, 96, 200, 32, 4, 52, LUSH, ('tower-fungus', 'cloner')); drape(d, 236, 330, 32, 14, 46, LUSH, ('tower-fungus', 'cloner')); truss(p, 84, 336, 18, 14); [p.rect(x, 0, 3, 18, SCORED) for x in (96, 206, 322)]; tubelight(d, 116, 33, 34, AMBER); tubelight(d, 262, 33, 34, AMBER)
    pitcher(d, 252, 206, 92, 4, 1); pitcher(d, 318, 206, 66, -3, 2); pitcher(d, 206, 206, 50, 3, 3); bush(b, 214, 206, 140, 34, 5, LUSH); bed(m, 214, 274, 206, 7); bed(m, 316, 376, 206, 7); bush(b, 350, 206, 60, 62, 6, WET); pendant(d, 372, 0, 104); fill(m, 440, 206, ('stores', 34, 1)); bush(b, 8, 150, 70, 34, 7, LUSH, 'fan-coral')
    room(m, 'works', 492, 560, 40, 112, ('stores', 44, 2), c=10, tubes=(512,)); drape(b, 484, 566, 123, 8, 52)
    # awnings slung between masts; behind the vines a wall of warm glass
    masts = (642, 806, 974, 1140, 1206)
    b.rect(640, 60, 566, 128, INK)
    for x in range(646, 1200, 35): b.rect(x, 78, 31, 74, WARM).rect(x, 114, 31, 2, SCORED); b.rect(x, 156, 31, 28, OLD)
    for k, (x0, x1, m0, hi, s) in enumerate(((642, 806, 'cardboard', 'straw-bale', 32), (806, 974, 'painted-steel@paint-enamel', 'quench-tile@quench-wave', 26), (974, 1140, 'cardboard', 'straw-bale', 28), (1140, 1206, 'oilcloth', 'copper', 14))):
        for x in range(x0, x1, 2): u = (x-x0)/(x1-x0); y = 8+4*s*u*(1-u); d.rect(x, y, 2, 20+3*np.sin(u*8), m0).rect(x, y, 2, 3, hi).rect(x, y+13+3*np.sin(u*8), 2, 2, hi)
    for x in masts: p.rect(x, 0, 6, 66, SCORED).rect(x, 0, 1, 66, LIP).rect(x-3, 61, 12, 5, SCORED); d.rect(x+2, 66, 1, 114, 'thatch')          # hung, so that the floor between the beds is one floor
    p.rect(640, 56, 572, 5, SCORED).rect(640, 56, 572, 1, LIP); [tubelight(d, x, 61, 40, AMBER) for x in range(668, 1180, 84)]
    for x0, x1, seed, fr in ((654, 800, 1, ('fan-coral', 'shelf-fungus', 'quick-match')), (818, 966, 2, ('climbing-vine', 'fan-coral', 'sulfur-block')), (986, 1134, 3, ('fan-coral', 'quick-match', 'shelf-fungus')), (1150, 1204, 4, ('shelf-fungus', 'sulfur-block', 'fan-coral'))): crop(b, x0, x1, 62, 96, seed, fr, 18); tufts(d, x0, x1, 180, seed); bed(m, x0, x1, 188, 8)
    # racks and a hatch between orchard and terrace
    room(m, 'works', 1232, 1330, 86, 168, ('lockers', 38), ('slab', 20, 40), c=12, tubes=(1250, 1290)); trays(m, 1346, 168, 96, 5, 27, 3); tubelight(d, 1360, 8, 50, AMBER); fan(d, 1480, 60, 30); drape(b, 1446, 1566, 0, 9, 70, LUSH); bush(b, 1452, 168, 104, 66, 9, WET);  pilot(d, 1530, 120)
    # wisteria on a rock terrace, water running down from the high deck
    b.rect(1584, 20, 464, 176, 'granite-block@granite-dark'); None
    r = rng(12)
    for x in range(1588, 1870, 13): h = int(r.integers(8, 24)); p.poly([(x-3, 196), (x+2, 196-h), (x+11, 196-h-3), (x+17, 196-h*.4), (x+18, 196)], ('granite-block@granite-faceted', 'granite-block@granite-dark')[int(r.integers(2))])
    tips = gnarl(p, 1668, 180, 150, 9, 17, spread=1.5, ramp=OAK, roots=False); [clumps(b, x, y-6, 21, 9, i, LILAC[1:], 9) for i, (x, y) in enumerate(tips)]; wisteria(d, tips, 3, 46); wisteria(d, [(x+14, y+4) for x, y in tips[::2]], 5, 34)
    bush(b, 1590, 178, 54, 22, 11, LUSH, 'mycelium'); bush(b, 1730, 182, 70, 24, 13, LUSH, 'mycelium'); moss(m, 1590, 1860, 176, 14, .8, 0)
    basin(p, 1800, 1868, 187, 14, 11); dryfall(b, 1816, 116, 24, 60, 4); p.rect(1806, 104, 122, 12, 'granite-block@granite-faceted').rect(1806, 104, 122, 2, LIP);  p.poly([(1868, 106), (1870, 42), (1882, 42), (1878, 80), (1884, 106)], 'granite-block@granite-dark'); dryfall(b, 1888, 44, 18, 58, 5); p.rect(1870, 34, 178, 10, 'granite-block@granite-dark').rect(1870, 34, 178, 1, LIP)
    fronds(b, 1990, 92, 46, 4, ('fern-bracken', 'meadow-grass', 'climbing-vine', 'shore-creeper'), 9); tube(p, [(1990, 140), (1986, 94)], 8, OAK); bush(b, 1932, 140, 40, 30, 15, WET); clumps(b, 1920, 96, 24, 14, 16, LILAC[1:], 9); drape(d, 1936, 2048, 44, 17, 44, LUSH); tubelight(d, 1700, 20, 50, WHITE); tubelight(d, 1960, 45, 34, AMBER); tubelight(d, 1600, 20, 34, AMBER)
    return m


def wet_ladder(m):
    """header, four steps and the pond they feed. All the water here is Play"""
    b, d, p = m.B, m.D, m.P; infill(m, 200, 217, 300, 373, 24); b.rect(200, 217, 280, 373, 'slate@slate-sawn'); [b.rect(200, y, 280, 2, INK) for y in (300, 500)]
    p.rect(204, 230, 8, 66, CAST).rect(262, 230, 6, 32, CAST).rect(204, 288, 64, 8, CAST).rect(210, 296, 46, 5, CAST).rect(204, 222, 64, 9, CAST).rect(204, 222, 64, 1, 'reinforced-concrete@concrete-worn').rect(204, 230, 2, 58, SEEP).rect(212, 240, 50, 48, 'water')
    # The release. A guillotine sluice in its own frame, the one orange thing in the bay, reached from a hung stage with a hatch over it
    p.rect(262, 262, 6, 26, SIGNAL).rect(268, 288, 18, 4, SCORED).rect(268, 288, 18, 1, LIP); d.rect(259, 257, 13, 4, SCORED).rect(259, 257, 13, 1, LIP).rect(262, 262, 12, 26, SIGNAL).rect(262, 262, 12, 5, HAZ).rect(262, 282, 12, 6, HAZ).rect(268, 236, 3, 26, SHEET).rect(264, 231, 11, 5, SIGNAL).rect(273, 262, 1, 26, 'copper'); bulkhead(d, 270, 222, AMBER)
    p.rect(276, 258, 62, 5, SCORED).rect(276, 258, 62, 2, CHEQUER).rect(334, 217, 4, 41, SCORED).rect(312, 217, 4, 41, SCORED); rail_(d, 310, 258, 26); tubelight(d, 312, 217, 16, WHITE)
    for x in (210, 256): p.rect(x, 296, 7, 294, SCORED).rect(x, 296, 1, 294, LIP)
    m.bulk += [(206, 263, 590)]
    [d.line([(214, y+40), (258, y)], SCORED, 2).line([(214, y), (258, y+40)], SCORED, 2) for y in (310, 380, 450, 520)]
    rake(p, 288, 350, 486, 489)                  # one girder under all four, off the pier below the last of them: the floor beneath is clear
    for i, (x, y) in enumerate(TRAYS):
        basin(p, x, x+68, y, 9, 8, left=32); p.rect(x+26, y+9, 14, 34, SEEP).rect(x+26, y+9, 2, 34, SCORED)
        reeds(d, x+4, x+62, y-6, (62, 84, 58, 72)[i], 30+i, head=(None, 'straw-bale', None, 'thatch')[i], tones=((('fern-bracken', 'meadow-grass', 'climbing-vine')), ('reed-knot', 'marsh-reed', 'ash-fern'), ('meadow-grass', 'shore-creeper', 'fern-bracken'), ('marsh-reed', 'reed-knot', 'fern-bracken'))[i], gap=2)
        moss(m, x, x+68, y, 40+i, .6, 22)
    tube(d, [(230, 580), (230, 604), (204, 604), (204, 224), (232, 224), (232, 238)], 9, COPPER, 8, collar=48); pump(d, 214, 590, 44, 26); fill(m, 300, 590, ('valves', 48, 40)); bush(b, 356, 590, 36, 24, 18, WET); fill(m, 410, 590, ('stores', 40, 2)); [tubelight(d, x, 217, 40, WHITE) for x in (380, 430)]; bush(b, 270, 590, 30, 16, 19, LUSH, 'mycelium')
    # The last step passes under the ship's own column: that load goes round it, over a transfer beam to the yellow bracket's post
    p.rect(476, 389, 20, 59, 0); d.rect(476, 389, 20, 59, 0); p.rect(478, 372, 96, 17, WELD).rect(478, 372, 96, 2, LIP).rect(478, 386, 96, 3, SCORED); [p.rect(x, 376, 2, 9, SCORED) for x in range(488, 566, 18)]; p.rect(461, 448, 58, 8, 'water')
    # the pond
    infill(m, 500, 451, 394, 195, 25, near=2); b.rect(500, 480, 394, 80, 'slate@slate-sawn'); basin(p, 500, 892, 556, 36, 20, wall=8, floor=12)
    for x in (512, 712, 868): p.rect(x, 568, 12, 78, SEEP)
    [p.rect(q-20, 536, 40, 20, SEEP).rect(q-17, 532, 34, 5, 'moss-wall@moss-deep') for q in (606, 800)]
    for x0, x1, h, s, hd in ((512, 560, 70, 1, None), (560, 592, 44, 2, 'mycelium'), (640, 690, 58, 3, 'straw-bale'), (744, 786, 48, 4, None), (822, 880, 66, 5, 'straw-bale')): reeds(d, x0, x1, 538, h, s, head=hd)
    lilies(d, 540, 600, 536, 6); lilies(d, 640, 790, 536, 7); lilies(d, 816, 880, 536, 8); bush(b, 588, 534, 36, 26, 20, LUSH, 'mycelium'); bush(b, 782, 534, 40, 20, 21, WET)
    # Under the pond is no room but the space between its legs, and the one thing kept there
    b.rect(500, 568, 394, 78, OLD); [b.rect(x, 568, 3, 78, INK) for x in range(540, 890, 58)]; tube(d, [(740, 610), (860, 610)], 9, COPPER, 8, collar=30); fill(m, 790, 646, ('valves', 48, 40)); fill(m, 528, 646, ('drum', 18, 30, COPPER)); [bulkhead(d, x, 572, AMBER) for x in (560, 840)]
    case(m); return m


def case(m):
    """The propagation case, dark until the pond spills into it. Reference: the nursery in Stockworks, where water beside Dock Moss on
    red brick wakes a Root Tap and the lamp strip wired to it. There a valve is opened; here a standpipe in the pond has its rim three
    rows over the still level, so only the header's release can spill down it.

    A tile wall keeps the water on the left. Three roots are set in it like corks: wetted, each creeps ten cells along its own brick
    shelf on the dry side and stops at the tap that lights the lamps. The case is closed for good and taller than all the water that
    could ever reach it, so nothing gets out, and the moss has nowhere to go but its shelf."""
    p, d, b = m.P, m.D, m.B; T = 'ceramic-tile'; x0, x1, top, y, q = 598, 700, 580, 636, 646
    b.rect(x0, top, x1-x0, y-top, INK); reeds(b, 604, 642, y, 26, 9, ('thatch', 'spent-loam', 'peat-block'), gap=4); b.rect(604, 588, 88, 1, SCORED)
    p.rect(x0, top, x1-x0, y+10-top, T).rect(x0+4, top+4, x1-x0-8, y-top-4, 0).rect(x0, top, x1-x0, 1, SHEET).rect(x0-3, 568, 6, 78, SCORED).rect(x1-3, 568, 6, 78, SCORED).rect(x0+4, y, q-x0-4, 4, 'rich-loam')
    p.rect(q, 602, x1-q-4, y-602, T).rect(q, top+4, 3, 22, T).rect(616, 580, 22, 1, SHEET).rect(622, 533, 10, 51, T).rect(622, 533, 10, 1, SHEET).rect(625, 533, 4, 51, 0)
    for r in (633, 621, 609):            # each shelf is a recess in solid tile
        p.rect(q+3, r-6, 45, 7, 0).rect(q+1, r, 2, 1, 0).rect(q, r+1, 12, 2, 'red-brick').rect(q, r, 1, 1, 'dock-moss').rect(q+11, r, 1, 1, 'root-tap').rect(q+12, r, 36, 1, 'signal-lamp@lamp-frost').rect(q+3, r-6, 45, 1, SCORED)
    p.rect(q+5, top+7, 43, 3, 'signal-lamp@lamp-frost').rect(692, top+7, 2, y-top-9, 'signal-lamp@lamp-frost'); return m


def west(m):
    b, d, p = m.B, m.D, m.P; infill(m, 0, 160, 190, 846, 26)
    trays(m, 22, 300, 150, 3, 26, 9); bush(b, 6, 300, 20, 30, 23)
    room(m, 'works', 14, 180, 316, 410, c=12, tubes=(40, 118)); trays(m, 24, 410, 92, 3, 25, 11, lamp=WHITE); fill(m, 126, 410, ('sink', 30)); pot(d, 168, 410, 14)
    trays(m, 20, 520, 112, 3, 27, 12, crops=[('moss-wall@moss-canopy', 'mycelium', 'myco-network'), ('fern-bracken', 'climbing-vine', 'plant')]); fill(m, 140, 520, ('cab', 22, 40, BRASS, 2, AMBER)); pendant(d, 168, 421, 16)
    # mangroves standing on their own roots
    b.rect(0, 531, 188, 159, 'granite-block@granite-dark'); [roots(b, x0, x1, 596, 690, s, 5) for x0, x1, s in ((8, 96, 1), (88, 184, 2))]; [clumps(b, x, y, 44, 28, s, LEAF) for x, y, s in ((38, 572, 1), (86, 562, 2), (138, 570, 3), (166, 584, 4))]; tubelight(d, 40, 532, 40, WHITE); tubelight(d, 116, 532, 40, AMBER); drape(b, 6, 186, 531, 24, 30)
    # cisterns behind the ladder's foot
    b.rect(200, 601, 280, 111, OLD); [cylinder(d, x, 690 if x < 290 else 712, 40, h, VESSEL, 12, bands=(.3, .6), gauge=(30, 26, 4, 34, 'water')) for x, h in ((214, 70), (258, 70), (338, 84), (384, 84))]; tube(d, [(234, 622), (234, 610), (404, 610), (404, 630)], 9, COPPER, 8, collar=40); handwheel(d, 320, 640, 8, OXIDE); fill(m, 432, 712, ('cab', 20, 40)); [bulkhead(d, x, 602) for x in (300, 440)]; bush(b, 304, 690, 26, 30, 25, WET)
    # lily steps: four still pools, dressed falls between them
    b.rect(0, 701, 480, 229, 'granite-block@granite-dark'); [b.rect(0, y, 480, 2, INK) for y in (780, 860)]
    rake(p, 60, 768, 486, 966, 18)
    for i, (x, y) in enumerate(((72, 770), (150, 808), (232, 846), (314, 884))): basin(p, x, x+104, y, 13, 11, floor=10); lilies(d, x+6, x+98, y-11, 50+i, ('tower-fungus', 'puffball-colony', 'cloner')); dryfall(b, x+104, y-12, 14, 38, 20+i); moss(m, x, x+104, y, 60+i, .8, 26)
    post(p, 188, 701, 836, 12, OLD, False)              # the cistern deck's column comes down through the second pool onto the girder
    dryfall(b, 84, 701, 16, 58, 9); basin(p, 396, 480, 940, 24, 20, floor=10); lilies(d, 402, 474, 920, 55); dryfall(b, 418, 872, 14, 48, 24)
    drape(b, 0, 188, 701, 41, 60); drape(b, 200, 330, 723, 42, 44, LUSH); [(bush(b, x, y, w, h, 80+i, t), b.poly([(x+4, y-3), (x+w-6, y-2), (x+w-16, y+7), (x+w//2, y+11), (x+14, y+6)], 'granite-block@granite-faceted')) for i, (x, y, w, h, t) in enumerate(((60, 930, 90, 60, WET), (176, 940, 70, 50, LUSH), (250, 940, 70, 44, LEAF), (330, 1000, 70, 46, WET), (200, 800, 70, 40, LEAF), (300, 838, 60, 36, LUSH)))]; fronds(b, 34, 726, 44, 8, n=9); tube(b, [(34, GROUND), (30, 860), (36, 728)], 9, OAK); clumps(b, 390, 760, 30, 34, 26, ['charred-timber', 'ember-bloom', 'smoke-eye', 'cloner', 'tower-fungus'], 16); limb(d, [(396, 884), (390, 820), (392, 770)], 6, 3); bush(b, 420, 866, 50, 40, 27, LUSH); spikes(b, 60, 930, 34, 2, ('ember-bloom', 'fan-coral', 'quick-match')); spikes(b, 448, 912, 30, 2, ('ember-bloom', 'fan-coral', 'quick-match')); [tubelight(d, x, 713 if x > 330 else 702, 40, AMBER) for x in (130, 250, 420)]
    return m


def well(m):
    """the lemon tree on its bracket and the tree fern up the middle of the light well"""
    b, d, p = m.B, m.D, m.P; infill(m, 492, 199, 402, 252, 27); infill(m, 906, 199, 198, 447, 28)
    b.rect(498, 210, 390, 226, 'industrial-brick@brick-grime'); fan(d, 528, 262, 24); fan(d, 612, 402, 28); tube(d, [(560, 200), (560, 226), (512, 226), (512, 470)], 12, STEEL, 12, collar=50); tube(b, [(860, 199), (860, 440)], 16, VESSEL, collar=60)
    tips = gnarl(p, 770, 440, 196, 21, 19, spread=1.1); [clumps(b, x, y, 34, 22, 70+i, LEAF+['bloom-climber', 'meadow-grass']) for i, (x, y) in enumerate(tips)]; r = rng(3)
    for x, y in tips: [d.rect(x+int(r.uniform(-24, 24)), y+int(r.uniform(-8, 18)), 5, 5, 'sulfur-block') for _ in range(5)]
    bed(m, 724, 824, 440, 9); bush(b, 690, 436, 76, 34, 28, LUSH, 'mycelium'); bush(b, 796, 436, 92, 44, 29, WET, 'mycelium'); fill(m, 572, 336, ('table', 50)); pot(d, 648, 336, 22); pot(d, 672, 336, 16); bush(b, 604, 336, 26, 22, 30)
    for x, y, n in ((588, 345, 28), (660, 345, 22), (846, 453, 24)): d.rect(x, y, 1, n, 'thatch'); ball(d, x, y+n+5, 8, 6, BRASS); bush(b, x-9, y+n+3, 18, 10, x)
    drape(d, 498, 556, 199, 31, 110); drape(b, 556, 660, 199, 33, 60, LUSH); drape(d, 852, 894, 199, 32, 150, LEAF, ('gypsum-board', 'puffball-colony')); [tubelight(d, x, 200, 40, AMBER) for x in (660, 820)]; tubelight(d, 590, 346, 34, AMBER)

    p.rect(532, 440, 66, 8, OLD).rect(532, 440, 66, 2, LIP); overlook(m, 598, 440, 1, 8); overlook(m, 640, 440, -1, 13); pot(d, 542, 440, 22); bush(b, 498, 446, 40, 30, 33, LUSH)
    # light well
    b.rect(912, 204, 186, 436, OLD); [b.rect(912, y, 186, 3, INK) for y in range(260, 640, 62)]; [b.rect(x, 210, 20, 46, WARM).rect(x+9, 210, 2, 46, SCORED).rect(x, 232, 20, 2, SCORED) for x in (930, 960, 1040, 1070)]
    limb(p, [(1004, 648), (1018, 560), (986, 470), (1004, 392), (996, 336)], 34, 20); [limb(p, [(1004+s*6, 600), (1004+s*q*.5, 626), (1004+s*q, 648)], 13, 4) for s, q in ((-1, 84), (1, 78), (-1, 52), (1, 46), (1, 22))]; [limb(d, [(1010+s*8, 470+k), (1004+s*24, 540+k), (1004+s*w, 646)], 5, 2) for s, k, w in ((-1, 0, 70), (1, 10, 62), (1, -30, 34), (-1, 30, 30))]
    fronds(d, 996, 334, 118, 6, n=11, droop=.62, leaf=.19); fronds(b, 998, 340, 92, 7, n=4, a0=.3, a1=2.8, droop=.5, tones=('glazed-lining', 'tide-kelp', 'quench-tile', 'branchite')); bush(b, 908, 646, 84, 58, 34, LUSH, 'fan-coral'); bush(b, 1030, 646, 72, 66, 35, WET); spikes(b, 1076, 646, 24, 3, ('ember-bloom', 'fan-coral', 'quick-match')); drape(d, 1060, 1104, 199, 36, 110); drape(d, 906, 934, 199, 37, 130, LUSH); drape(d, 934, 1062, 199, 38, 26, LUSH); tubelight(d, 960, 657, 40, AMBER)
    return m


def orchids(m):
    """a glass vault on iron ribs. Ribs and glazing are Play and break; the lattice and the light wall behind them are not"""
    b, d, p = m.B, m.D, m.P; infill(m, 1116, 179, 456, 261, 37); cx, base, rx, ry = 1306, 440, 176, 218; yy, xx = np.mgrid[0:H, 0:W]; q = ((xx+.5-cx)/rx)**2+((yy+.5-base)/ry)**2; low = yy < base
    b.mask((q < 1) & low, WARM); b.mask((q < 1) & (yy >= 340) & low, 'industrial-brick@brick-limewash'); [b.mask((q < 1) & (yy >= j) & (yy < j+2) & low, SCORED) for j in range(248, 340, 30)]
    for f in np.linspace(-.80, .80, 7): b.line([(cx+rx*f*np.sin(t), base-ry*np.cos(t)*np.sqrt(1-f*f*0)*1.0) for t in np.linspace(.0, 1.57, 24)], SCORED, 2)
    b.mask((q >= 1) & (q < 1.5) & low & (xx > 1116) & (xx < 1566) & (b.a == b.ids[SCORED]), 0)
    glass = (q >= .95) & (q < 1.0) & low; ribs_ = np.zeros_like(glass)
    ang = np.arctan2((base-yy)/ry, (xx-cx)/rx)
    for a in np.linspace(0, np.pi, 9): ribs_ |= np.abs(ang-a) < .022
    p.mask(glass, 'tempered-pane@tempered-clear'); p.mask((q >= .915) & (q < 1.035) & low & ribs_, SCORED); p.mask((q >= 1.0) & (q < 1.025) & low, LIP)
    for x in (cx-rx-4, cx+rx-10): p.rect(x, 404, 14, 36, SCORED).rect(x, 404, 14, 2, LIP)
    # the vault's east foot is a door frame: the rib lands on its lintel
    p.rect(1460, 394, 34, 46, 0).rect(1456, 385, 40, 9, CAST).rect(1456, 385, 40, 1, LIP).rect(1456, 393, 40, 1, INK).rect(1460, 440, 34, 2, CHEQUER); d.rect(1469, 394, 14, 2, SHEET).rect(1470, 396, 12, 1, WHITE)
    p.rect(cx-9, base-ry-10, 18, 16, SCORED).rect(cx-9, base-ry-10, 18, 2, LIP).rect(cx-5, 179, 10, 34, SCORED)
    for y, w in ((300, 116),): p.rect(cx-w, y, 2*w, 4, SCORED).rect(cx-w, y, 2*w, 1, LIP); [p.rect(cx+s*w*.62, 238, 2, 62, SCORED) for s in (-1, 1)]
    drape(d, cx-114, cx+114, 302, 40, 62, ['charred-timber', 'ember-bloom', 'ember-bloom', 'quick-match', 'fan-coral', 'fan-coral'], ('fan-coral', 'quick-match', 'ember-bloom'), 4, 17); [bush(b, x, 300, 44, 16, x, ['ember-bloom', 'ember-bloom', 'fan-coral', 'quick-match', 'fan-coral']) for x in range(cx-112, cx+80, 46)]
    bed(m, cx-150, cx-20, 440, 12); bed(m, cx+20, cx+146, 440, 12); way_down(m, cx-13, cx+13, 440, 13, 640); mast(m, cx+18, 453, 606, -1); [orchid(d, x, 430, h, c, x) for x, h, c in ((1172, 46, 'tower-fungus'), (1196, 60, 'tower-fungus'), (1222, 54, 'cloner'), (1250, 62, 'tower-fungus'), (1336, 58, 'shelf-fungus'), (1356, 50, 'ember-screen'), (1384, 62, 'shelf-fungus'), (1412, 48, 'ember-screen'))]; bush(b, 1160, 428, 130, 20, 41, LUSH); bush(b, 1320, 428, 130, 20, 42, LUSH)
    [pendant(d, x, 304, 6, AMBER) for x in (1236, 1306, 1376)]
    # leaning against it: the propagation frames and a glazed lean-to
    bush(b, 1118, 440, 26, 44, 43, WET); room(m, 'works', 1490, 1568, 210, 296, ('stores', 40, 2), c=14, tubes=(1510,)); deck(m, [(1486, 296), (1572, 296)], 8, plate=OLD, ribs=False); overlook(m, 1486, 296, -1, 8); way_down(m, 1500, 1526, 296, 8, 440); mast(m, 1530, 304, 404, -1); bush(b, 1506, 296, 50, 30, 44, LUSH, 'fan-coral'); pot(d, 1546, 440, 20); clumps(b, 1512, 400, 22, 18, 45, ['ember-bloom', 'ember-bloom', 'fan-coral', 'cloner', 'quick-match'], 12); drape(d, 1486, 1530, 303, 46, 40); tubelight(d, 1500, 304, 34, AMBER); drape(b, 1118, 1180, 179, 47, 90); tubelight(d, 1140, 180, 34, AMBER); drape(b, 1430, 1486, 179, 48, 80, LUSH)
    return m


def dry_wing(m):
    """the bay whose water failed. Its red iron came down across the beds and nobody relit it"""
    b, d, p = m.B, m.D, m.P; infill(m, 1116, 451, 456, 305, 49); b.rect(1116, 451, 456, 195, 'reinforced-concrete@concrete-oilstain'); [b.rect(x, 451, 4, 195, INK) for x in range(1160, 1570, 70)]
    # floor: standing at both ends, torn between
    for a, z in ((1104, 1236), (1430, 1584)): p.rect(a, 640, z-a, 11, 'rusted-steel').rect(a, 640, z-a, 2, 'steel-plate@steel-burnt')
    p.poly([(1236, 641), (1284, 668), (1280, 680), (1232, 651)], 'rusted-steel').poly([(1430, 641), (1396, 656), (1402, 666), (1432, 651)], 'rusted-steel')
    def rib(pts, w=13): p.line(pts, IRON, w); p.line([(x-1, y-w//2) for x, y in pts], 'copper', 2); [p.rect(x-1, y-1, 2, 2, 'copper') for x, y in pts[2:-2:3]]
    rib([(1128+34*(1-np.cos(t)), 640-172*np.sin(t)) for t in np.linspace(0, 1.45, 16)]); rib([(1558-34*(1-np.cos(t)), 640-172*np.sin(t)) for t in np.linspace(0, 1.45, 16)]); p.rect(1148, 462, 60, 11, IRON).rect(1148, 462, 60, 2, 'copper').rect(1474, 462, 60, 11, IRON).rect(1474, 462, 60, 2, 'copper')
    for x in (1170, 1190, 1490, 1512): p.rect(x, 451, 6, 12, SCORED)
    # the fallen ribs, lying where they stopped
    rib([(1190+q*2.0, 650-q*1.30) for q in np.linspace(0, 118, 12)], 12); rib([(1330+q*.62, 470+q*1.0) for q in np.linspace(0, 178, 12)], 11); p.line([(1240, 520), (1328, 566)], 'rusted-steel', 7)
    for x0, y0, x1, y1, h, s in ((1206, 474, 1300, 470, 26, 1), (1290, 478, 1370, 500, 30, 2), (1380, 474, 1470, 470, 22, 3)):
        r = rng(s); [d.rect(x, y0+(y1-y0)*(x-x0)/(x1-x0)+3*np.sin(x*.07), 1, h*(.55+.45*abs(np.sin(x*.11+s)))+(16 if r.random() < .12 else 0), ('felt-board@felt-flax', 'silk', 'wax-block', 'felt-board@felt-flax')[int(x*.09) % 4]) for x in range(x0, x1)]
    bed(m, 1128, 1226, 640, 10, 'spent-loam'); bed(m, 1440, 1556, 640, 10, 'spent-loam'); reeds(d, 1130, 1226, 632, 58, 1, ('thatch', 'spent-loam', 'straw-bale', 'thatch')); reeds(d, 1440, 1500, 632, 34, 2, ('thatch', 'spent-loam', 'straw-bale')); reeds(d, 1520, 1556, 632, 46, 3, ('thatch', 'peat-block', 'straw-bale')); limb(d, [(1510, 632), (1500, 590), (1518, 560)], 5, 2, GREY); limb(d, [(1504, 596), (1484, 574)], 3, 1, GREY); clumps(b, 1246, 636, 20, 6, 3, DEAD)
    room(m, 'lab', 1424, 1476, 500, 568, c=8, wall='concrete', tubes=(1432,), tint=AMBER); slab(d, 1440, 568, 20, 40, 'painted-steel@paint-chipped'); p.rect(1418, 568, 66, 7, 'rusted-steel').rect(1478, 473, 5, 95, 'rusted-steel')
    # below the tear: rubble, a puddle, and what has come to eat it
    r = rng(8)
    for x in range(1226, 1448, 9): h = int(8+34*np.exp(-((x-1330)/64)**2)*r.uniform(.5, 1)); p.poly([(x-5, 756), (x-1, 756-h), (x+7, 756-h+int(r.integers(5))), (x+13, 756)], ('concrete', 'reinforced-concrete@aggregate-chip', 'cobblestone', 'rusted-steel')[int(r.integers(4))])
    [cap(d, x, y, h, w, ('ember-bloom', 'ember-screen', 'shelf-fungus', 'shelf-fungus'), ('cast-wax', 'cast-wax'), 'straw-bale') for x, y, h, w in ((1142, 756, 40, 20), (1172, 756, 26, 14), (1200, 756, 34, 17), (1300, 726, 18, 10))]; [cap(d, x, y, h, w, ('smoke-eye', 'memory-mesh', 'myco-network', 'mycelium'), ('smoke-baffle', 'mycelium'), 'mycelium') for x, y, h, w in ((1470, 756, 44, 22), (1504, 756, 28, 15), (1538, 756, 36, 18), (1420, 744, 20, 11))]; d.rect(1240, 752, 60, 4, 'water'); curtain(d, 1120, 1230, 651, 50, 40, 12, ['charred-timber', 'peat-block', 'thatch', 'spent-loam']); [pendant(d, x, 651, 10, AMBER) for x in (1160, 1510)]
    return m


def dryhouse(m):
    """east side: the herbarium, the archive, the dry garden and the succulent shelf"""
    b, d, p = m.B, m.D, m.P; infill(m, 1584, 207, 464, 723, 51)
    room(m, 'works', 1590, 1700, 246, 330, c=16, tubes=(1610, 1656), wall='industrial-brick@brick-limewash'); bed(m, 1604, 1688, 330, 8); [clumps(b, x, y, 13, 14, x, ['spent-loam', 'thatch', 'cardboard', 'straw-bale', 'puffball-colony'], 9, 4) for x, y in ((1624, 294), (1648, 286), (1670, 298))]; [d.line([(x, 322), (x+s, 296)], 'thatch', 1) for x, s in ((1640, -14), (1646, 2), (1652, 16))]
    # pressed specimens behind glass, lit from above
    b.rect(1712, 207, 336, 177, OLD)
    for x, w, kind in ((1722, 74, 0), (1804, 118, 1), (1930, 108, 2)):
        b.rect(x, 262, w, 104, WARM).rect(x, 262, w, 104, 'paper-screen').rect(x, 262, w, 3, SHEET).rect(x, 363, w, 3, SCORED); b.rect(x+3, 266, w-6, 94, 'enamel-steel@enamel-cream'); tubelight(d, x+w//2-18, 254, 36, AMBER)
        for i, q in enumerate(range(x+16, x+w-10, 26)):
            r = rng(q); n = int(r.integers(48, 74)); d.line([(q, 356), (q+int(r.integers(-4, 5)), 356-n)], 'spent-loam', 1); [d.line([(q, 356-j), (q+s*(6+j % 5), 356-j-7)], ('spent-loam', 'moss-wall@moss-dry')[i % 2], 1) for j in range(10, n-8, 8) for s in (-1, 1)]; clumps(b, q, 356-n, 7, 5, q, ('peat-block', 'spent-loam', 'ember-bloom', 'thatch', 'shelf-fungus'), 5, 3)
    fill(m, 1716, 384, ('bench', 40)); drape(d, 1960, 2048, 207, 52, 34)
    room(m, 'works', 1590, 1810, 400, 480, c=10, wall='industrial-brick@brick-limewash', tubes=(1606, 1670, 1736))
    for x, w in ((1600, 46), (1652, 46), (1704, 46), (1756, 46)):
        d.rect(x, 424, w, 56, 'walnut-panel').rect(x, 424, w, 1, 'umbrella-acacia'); [d.rect(x+2+i*(w-3)//3, 427+j*9, (w-3)//3-2, 7, 'cardboard').rect(x+2+i*(w-3)//3+(w-3)//6-2, 430+j*9, 3, 1, 'charred-timber') for i in range(3) for j in range(6)]
    b.rect(1836, 396, 212, 84, OLD); jars(m, 1842, 480, 84, 3, 25, 4, ('cured-resin', 'thatch', 'fan-coral', 'moss-wall@moss-dry', 'sulfur-block'), AMBER); jars(m, 1934, 480, 104, 3, 25, 5, ('cured-resin', 'mycelium', 'moss-wall@moss-dry', 'spent-loam', 'nano-seed'), AMBER)
    # dry garden
    b.rect(1584, 491, 464, 131, 'granite-block@granite-dressed'); r = rng(4); bed(m, 1590, 1690, 604, 10, 'sandstone-block'); p.rect(1700, 610, 330, 12, 'sandstone-block')
    cactus(d, 1622, 594, 82, 13, 2); cactus(d, 1648, 594, 60, 11, 1, 'quick-match'); cactus(d, 1600, 594, 44, 10, 0, None); barrel(d, 1672, 594, 11, 'fan-coral'); barrel(d, 1610, 594, 8)
    [ball(p, x, y, a, c, ['steel-plate@steel-matte', 'granite-block@granite-faceted', 'granite-block@granite-dressed', 'driftwood', 'gypsum-board']) for x, y, a, c in ((1800, 604, 40, 24), (1862, 596, 52, 34), (1930, 606, 34, 20), (1766, 612, 20, 12))]
    antler(d, 1724, 610, 62, 7, 'spent-loam', 'cardboard', 4, 5); [clumps(b, x, y, a, c, x, SILVER, 14, 5) for x, y, a, c in ((1850, 552, 34, 18), (1960, 582, 34, 24), (1790, 572, 18, 12))]; spikes(b, 1908, 582, 28, 1); spikes(b, 1768, 610, 26, 1); spikes(b, 2012, 610, 34, 1, ('sulfur-block', 'thatch', 'straw-bale')); [tubelight(d, x, 492, 40, WHITE if x > 1750 else AMBER) for x in (1610, 1760, 1880, 1980)]
    # succulent shelf
    b.rect(1584, 633, 464, 109, OLD); bed(m, 1590, 1680, 700, 9, 'sandstone-block'); [spikes(b, x, 691, h, x, t) for x, h, t in ((1606, 24, ('fan-coral', 'shelf-fungus', 'quick-match')), (1636, 30, ('shelf-fungus', 'fan-coral', 'cloner')), (1664, 22, ('thatch', 'shelf-fungus', 'straw-bale')))]
    bed(m, 1744, 1884, 742, 9, 'sandstone-block'); spikes(b, 1766, 733, 40, 2, ('ember-bloom', 'fan-coral', 'quick-match'), 11); spikes(b, 1838, 733, 56, 3, n=13); room(m, 'works', 1914, 2040, 654, 742, ('valves', 48, 42), ('stores', 44, 2), c=14, tubes=(1930, 1990)); [tubelight(d, x, 634, 36, AMBER) for x in (1612, 1748, 1830)]; drape(b, 1690, 1744, 633, 55, 44)
    return m


def hollows(m):
    """the lowest decks, where the roots came through the plating"""
    b, d, p = m.B, m.D, m.P; infill(m, 492, 657, 402, 83, 56); infill(m, 492, 751, 1080, 255, 57); infill(m, 0, 940, 492, 66, 58); infill(m, 1584, 753, 464, 253, 59)
    # seed bank and bench rooms over them
    room(m, 'works', 512, 640, 664, 740, c=10, tubes=(530, 590)); trays(m, 524, 740, 60, 3, 21, 6, lamp=AMBER); fill(m, 592, 740, ('sink', 30)); room(m, 'lab', 716, 884, 664, 740, c=12, wall='industrial-brick@brick-limewash', tubes=(736, 820), tint=AMBER)
    d.rect(724, 700, 74, 40, 'steel-plate@steel-teal'); [d.rect(726+i*18, 703+j*9, 16, 7, SCORED).rect(732+i*18, 706+j*9, 4, 1, SHEET) for i in range(4) for j in range(4)]; bush(b, 806, 740, 70, 38, 60, WET); fill(m, 654, 740, ('cab', 20, 40, BRASS)); b.rect(906, 657, 198, 99, 'industrial-brick@brick-grime'); fill(m, 930, 756, ('stores', 60, 2)); [d.line([(1036, 734), (1036+dx, 734-dy)], 'fern-bracken', 1).rect(1034+dx, 731-dy, 5, 5, c) for dx, dy, c in ((-16, 20, 'sulfur-block'), (-8, 32, 'shelf-fungus'), (0, 24, 'sulfur-block'), (9, 34, 'sulfur-block'), (17, 19, 'shelf-fungus'))]; pot(d, 1036, 756, 24); bulkhead(d, 1000, 660)
    wall = 'granite-block@granite-dark'; b.rect(492, 767, 1080, 138, wall); [rootring(b, x, y, a, c, s) for x, y, a, c, s in ((640, 862, 92, 84, 1), (953, 858, 40, 62, 2), (1203, 880, 80, 98, 3), (1432, 862, 116, 82, 4))]
    CYAN_ = ('salt-vine', 'tide-kelp', 'spiral-coral', 'lumen-coral'); [cap(d, x, 905, h, w, CYAN_, ('tide-kelp', 'lumen-coral'), 'lumen-coral') for x, h, w in ((612, 46, 24), (648, 66, 34), (690, 40, 20), (584, 24, 12), (668, 22, 12))]; cylinder(d, 516, 905, 30, 50, STEEL, 12, bands=(.4,), gauge=(12, 16, 6, 26, 'water')); pot(d, 730, 905, 20)
    antler(d, 1196, 905, 104, 5, 'fan-coral', 'ember-screen', 10, 6); antler(d, 1264, 905, 44, 8, 'fan-coral', 'ember-screen', 6, 4); antler(d, 1134, 905, 36, 11, 'fan-coral', 'ember-screen', 5, 4); [d.ell(x, y, 3, 3, 'lantern-bloom') for x, y in ((1170, 826), (1222, 812), (1244, 862), (1150, 868))]
    antler(d, 930, 872, 44, 6, 'myco-network', 'mycelium', 4, 6); antler(d, 974, 872, 34, 7, 'myco-network', 'mycelium', 4, 5); trays(m, 812, 872, 70, 2, 24, 21, lamp=AMBER); [cap(d, x, 872, h, w, ('ember-bloom', 'ember-screen', 'shelf-fungus', 'shelf-fungus'), ('cast-wax', 'cast-wax'), 'straw-bale') for x, h, w in ((1032, 34, 17), (1062, 22, 11), (1084, 40, 15))]; pendant(d, 952, 767, 12, AMBER); pendant(d, 1048, 767, 30, AMBER)
    [cap(d, x, y, h, w, gill='cast-wax', lean=l) for x, y, h, w, l in ((1400, 878, 84, 38, -8), (1442, 878, 62, 34, 6), (1476, 878, 40, 24, 10), (1374, 878, 44, 24, -6), (1510, 878, 26, 15, 0))]; [cap(d, x, 878, h, w, ('ember-bloom', 'fan-coral', 'tower-fungus', 'tower-fungus'), ('cast-wax', 'cast-wax'), 'puffball-colony') for x, h, w in ((1540, 40, 18), (1558, 24, 12))]; pendant(d, 1480, 767, 10, WHITE)
    # cellars
    for x0, x1, k in ((512, 690, 0), (720, 990, 1), (1010, 1280, 2), (1310, 1564, 3)):
        ceil = 916 if k in (0, 2) else 889; b.rect(x0, ceil, x1-x0, GROUND-ceil, ('industrial-brick@brick-grime', 'granite-block@granite-dark')[k % 2])
        if k == 0: jars(m, 524, 1000, 70, 3, 22, 7, ('cured-resin', 'thatch', 'sulfur-block', 'moss-wall@moss-dry'), AMBER); fill(m, 604, GROUND, ('stores', 70, 2)); bulkhead(d, 640, 920)
        if k == 1: antler(d, 760, GROUND, 56, 9, 'myco-network', 'mycelium', 5, 6); antler(d, 812, GROUND, 40, 10, 'myco-network', 'mycelium', 4, 5); [cap(d, x, GROUND, h, w, ('ember-bloom', 'ember-screen', 'shelf-fungus', 'shelf-fungus'), ('cast-wax', 'cast-wax'), 'straw-bale') for x, h, w in ((852, 40, 20), (880, 26, 13))]; room(m, 'works', 902, 986, 912, GROUND, ('stores', 60, 3), c=20, tubes=(920,)); pendant(d, 800, 884, 14)
        if k == 2: roots(b, 1060, 1180, 916, GROUND, 9, 12); fill(m, 1190, GROUND, ('stores', 70, 2)); jars(m, 1016, 1000, 40, 3, 22, 8, ('cured-resin', 'thatch', 'sulfur-block'), AMBER); bulkhead(d, 1220, 920)
        if k == 3: room(m, 'works', 1320, 1404, 912, GROUND, ('stores', 60, 3), c=18, tubes=(1338,)); [cap(d, x, GROUND, h, w, ('smoke-eye', 'memory-mesh', 'myco-network', 'mycelium'), ('smoke-baffle', 'mycelium'), 'mycelium') for x, h, w in ((1440, 46, 26), (1476, 30, 17), (1424, 22, 12))]; slab(d, 1520, GROUND, 24, 44, OXIDE, AMBER); bulkhead(d, 1480, 892)
    fill(m, 200, GROUND, ('stores', 60, 2)); tufts(d, 10, 60, GROUND, 62, h=9); [bulkhead(d, x, 958) for x in (30, 240)]; fill(m, 276, GROUND, ('hatch', 24, 42)); d.rect(424, 960, 50, 1, INK)
    # silver garden round the lowest pool, east
    b.rect(1584, 753, 464, 177, 'granite-block@granite-faceted'); b.rect(1584, 753, 464, 10, INK); basin(p, 1700, 1902, 940, 26, 22, floor=12); p.rect(1736, 952, 14, GROUND-952, SEEP).rect(1840, 952, 14, GROUND-952, SEEP); dryfall(b, 1752, 838, 34, 80, 12); p.rect(1716, 826, 100, 12, 'granite-block@granite-faceted').rect(1716, 826, 100, 2, LIP);  p.poly([(1708, 852), (1716, 836), (1734, 836), (1722, 852)], 'granite-block@granite-faceted'); lilies(d, 1800, 1890, 918, 63)
    [clumps(b, x, y, a, c, x, SILVER, 20, 7) for x, y, a, c in ((1850, 830, 42, 26), (1826, 866, 22, 14), (1990, 860, 34, 40))]; limb(d, [(1852, 918), (1846, 870), (1852, 836)], 7, 3, GREY); limb(d, [(1992, 930), (1986, 890), (1990, 860)], 6, 3, GREY); bush(b, 1880, 918, 60, 40, 64, LUSH); spikes(b, 1690, 912, 26, 4); bush(b, 1590, 806, 80, 30, 65, LUSH, 'sulfur-block'); drape(b, 1690, 1900, 753, 66, 50); drape(d, 1914, 2048, 753, 67, 60, LUSH); [tubelight(d, x, 753, 44, WHITE) for x in (1770, 1960)]; tubelight(d, 1610, 754, 34, AMBER)
    walk(m, [(1902, 930), (2048, 930)], 67, cover=.7); room(m, 'works', 1920, 2040, 946, GROUND, ('stores', 80, 2), c=8, tubes=(1950,)); room(m, 'works', 1590, 1690, 910, GROUND, ('stores', 40), ('slab', 20, 42), c=14, tubes=(1620,)); bed(m, 1914, 2040, 930, 8); bush(b, 1960, 922, 80, 26, 68, WET); [bulkhead(d, x, 954) for x in (1790, 1870)]; stores(d, 1760, GROUND, 70, 3, 2)
    return m


def draw():
    m = Map('growladder', 'Grow Ladder · Terraces', W, H, version=2); m.fog, m.par, m.view = .22, .10, [180, 180, 960, 540]
    m.about = 'Blast the orange sluice at 266,274 with radius 8: the header runs down four trays, the pond rises, and the dark case under it wakes.'
    m.lighting = LIT | dict(ambient=.56, foliage=1., haze=.25)
    hull(m); structure(m); orchard(m); west(m); wet_ladder(m); well(m); orchids(m); dry_wing(m); dryhouse(m); hollows(m)
    settle(m)
    m.lights = [light('strip', 1004, 203, 90, spread=70, reach=470, length=150, strength=2.2, soft=.35, falloff=.3, colour='ffe2a6', name='Light well'),
                light('spot', 1306, 312, 90, spread=150, reach=160, strength=1.5, soft=.5, colour='ffe9c4', name='Orchid house'),
                light('spot', 1352, 456, 108, spread=38, reach=300, strength=1.7, soft=.35, falloff=.5, colour='b9cdf2', name='Torn roof'),
                light('projector', 700, 552, 270, spread=150, reach=150, strength=1.0, soft=.5, colour='7fd8d0', pattern='caustic', scale=1.4, drift=.3, name='Pond light'),
                light('spot', 1196, 898, 270, spread=150, reach=140, strength=2.0, soft=.6, colour='ff7a3c', name='Horn fungus glow'),
                light('spot', 1690, 26, 100, spread=80, reach=200, strength=1.2, soft=.4, colour='efe2ff', name='Wisteria lamp'),
                light('spot', 364, 219, 76, spread=110, reach=380, strength=2.4, soft=.4, colour='fff2d2', name='Wet ladder lamp', mounted=True)]
    return m


if __name__ == '__main__': print(save(draw()))
