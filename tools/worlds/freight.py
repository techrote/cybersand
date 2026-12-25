"""THE FREIGHT TERMINAL. Elements first; the world is put together only from what has been seen lit and kept."""
from kit import *
CORR = 'corrugated-steel'; PAINT = ('painted-steel', OXIDE, CORR, BAND, 'zinc-sheet', 'rusted-steel')
def container(m, x, y, c=0, w=112, h=44, load='sand', name=None):
    """a ribbed box on row y: steel ribs on Play with real cargo showing between them, corner castings and a name plate"""
    p = m.P; k = PAINT[c % len(PAINT)]; p.rect(x, y-h, w, h, k).rect(x+4, y-h+4, w-8, h-8, load); [p.rect(q, y-h+4, 4, h-8, k) for q in range(x+7, x+w-6, 7)]
    [p.rect(q, yy, 4, 4, 'brass-panel') for q in (x, x+w-4) for yy in (y-h, y-4)]
    if name: n = len(name)*12+6; p.rect(x+w//2-n//2, y-h//2-8, n, 16, k); p.text(x+w//2-n//2+4, y-h//2-5, name, 'led-white', 2)
def stack(m, x, y, cols, seed, w=112, h=44):
    """a yard stack: cols gives the height of each column"""
    r = rng(seed); loads = ('sand', 'packed-earth', 'coal', 'cork', 'cullet', 'stone', 'cardboard', 'insulation')
    for i, n in enumerate(cols):
        for k in range(n): container(m, x+i*(w+5), y-k*h, int(r.integers(6)), w, h, loads[int(r.integers(8))], ('KHY', 'SAND', 'ORE 4', 'BLU', 'TARE', '088')[int(r.integers(6))] if r.random() < .55 else None)
def sling(m, x, y0, y1, what, w=112, h=44):
    """a load on four falls from a hook block: y0 is where the ropes start, y1 the top of the load"""
    p = m.P; cx = x+w//2; [p.rect(q, y0, 2, y1-46-y0, 'wrought-iron') for q in (cx-9, cx-3, cx+2, cx+8)]; p.rect(cx-13, y1-46, 27, 13, 'brass-panel').rect(cx-13, y1-43, 27, 3, 'hazard-stripe').rect(cx-2, y1-33, 5, 9, 'wrought-iron')
    p.line([(cx, y1-26), (x+5, y1-1)], 'wrought-iron', 2).line([(cx, y1-26), (x+w-6, y1-1)], 'wrought-iron', 2); what(m, x, y1+h)
def gantry(m, x, y, h=560, span=230, out=430, back=200, drop=250, load=True):
    """a ship-to-shore crane: portal legs, a boom over the water to the left, a machine house behind, a load halfway out"""
    p, d = m.P, m.D; top = y-h; a, b = x, x+span
    for q in (a, b): p.rect(q, top+70, 20, h-86, BAND).rect(q+6, top+70, 8, h-86, MATTE); p.rect(q-14, y-16, 48, 16, OXIDE); [p.ell(q-6+k*16, y-5, 6, 6, 'wrought-iron') for k in range(4)]
    lattice(p, a+20, y-210, b, y-210, 24, BAND, 4, 6); lattice(p, a+20, top+140, b, top+140, 24, BAND, 4, 6); p.line([(a+18, y-216), (b+2, top+146)], BAND, 7)
    p.rect(a-out, top+70, out+span+back, 8, BAND).rect(a-out, top+96, out+span+back, 6, BAND); [p.line([(q, top+97), (q+26, top+76)], BAND, 3) or p.line([(q+26, top+76), (q+52, top+97)], BAND, 3) for q in range(a-out+4, b+back-50, 52)]
    p.rect(a+30, top-60, 14, 132, BAND).rect(b-30, top+10, 10, 62, BAND); p.line([(a+36, top-56), (a-out+30, top+72)], BAND, 4).line([(a+36, top-56), (a-out//2, top+72)], BAND, 4).line([(a+38, top-56), (b+back-20, top+72)], BAND, 4).line([(a+38, top-56), (b-26, top+12)], BAND, 4)
    p.rect(b+60, top+22, 120, 48, 'painted-steel').rect(b+56, top+16, 128, 7, OXIDE).rect(b+66, top+34, 60, 30, 0); d.rect(b+66, top+34, 60, 30, 'dark-glass'); gear(d, b+96, top+50, 13); p.rect(b+136, top+34, 36, 36, 'lead-sheet')
    t = a-out+110; p.rect(t, top+102, 96, 12, OXIDE).rect(t+100, top+102, 44, 40, 'painted-steel').rect(t+104, top+116, 34, 20, 0); d.rect(t+104, top+116, 34, 20, 'dark-glass@glass-lit'); beacon(d, a+37, top-62); [lampstrip(d, q, top+102, 24) for q in range(a-out+20, b+back-40, 170)]; ladder(d, b+4, top+110, h-130)
    if load: sling(m, t-8, top+114, top+114+drop, lambda m, x, y: container(m, x, y, 1, 112, 44, 'stone', 'HEAVY'))
    return m
def ship(m, x, y, w=820, h=190, seed=3):
    """a container ship: a plated hull over the water line, holds, an accommodation block with a lit bridge"""
    p, b, d = m.P, m.B, m.D; keel = y; dk = y-h; p.poly([(x, dk), (x+w, dk), (x+w-36, keel), (x+70, keel), (x+24, dk+80)], OXIDE); p.poly([(x+16, dk+14), (x+w-14, dk+14), (x+w-46, keel-14), (x+80, keel-14), (x+40, dk+84)], 0); b.poly([(x+16, dk+14), (x+w-14, dk+14), (x+w-46, keel-14), (x+80, keel-14), (x+40, dk+84)], 'steel-plate'); p.rect(x+4, dk-6, w-2, 14, 'painted-steel').rect(x+2, dk+40, w-14, 0, OXIDE)
    for q in range(x+190, x+w-150, 128): p.rect(q, dk+8, 8, h-22, MATTE)
    p.rect(x+66, dk+100, w-120, 6, MATTE); [p.rect(q, dk+100, 40, 6, 0) for q in range(x+130, x+w-160, 128)]; [p.rect(q, dk-6, 60, 14, 0) and grating(p, q, dk-6, 60) for q in range(x+214, x+w-180, 256)]
    q = x+w-140; p.rect(q, dk-116, 112, 110, 'zinc-sheet'); [p.rect(q+6, dk-112+k*36, 100, 28, 0) and b.rect(q+6, dk-112+k*36, 100, 28, 'painted-steel') for k in range(3)]; [d.rect(q+12+j*24, dk-104+k*36, 14, 11, 'glow-plug' if (j+k) % 3 else 'dark-glass@glass-lit') for j in range(4) for k in range(3)]; [p.rect(q+(10 if k % 2 else 76), dk-84+k*36, 26, 8, 0) for k in range(2)]; p.rect(q-22, dk-140, 150, 24, 'zinc-sheet').rect(q-16, dk-136, 138, 16, 0); b.rect(q-16, dk-136, 138, 16, 'painted-steel'); d.rect(q-16, dk-136, 138, 9, 'dark-glass@glass-lit'); p.rect(q+66, dk-200, 34, 60, BAND).rect(q+66, dk-186, 34, 12, OXIDE); beacon(d, q+20, dk-141); p.rect(q-20, dk-34, 20, 6, GRATE)
    p.rect(x+40, dk-66, 6, 60, BAND); beacon(d, x+43, dk-67); return m
def ropeway_pylon(m, x, y, h=420):
    p = m.P; p.line([(x+3, y), (x+25, y-h)], OXIDE, 6).line([(x+71, y), (x+49, y-h)], OXIDE, 6); [p.line([(x+3+k*22/h, y-k), (x+71-(k+50)*22/h, y-k-50)], OXIDE, 3) or p.line([(x+71-k*22/h, y-k), (x+3+(k+50)*22/h, y-k-50)], OXIDE, 3) for k in range(4, h-52, 50)]; p.rect(x-14, y-h-8, 104, 10, BAND); [p.ell(q, y-h-12, 6, 6, 'brass-panel') for q in (x-6, x+82)]; [p.rect(q, y-10, 26, 10, 'reinforced-concrete') for q in (x-10, x+60)]; return m
def bucket(m, x, y, load='coal'):
    """an ore bucket: y is the rope row it hangs from"""
    p = m.P; p.rect(x+22, y-2, 10, 6, 'brass-panel').rect(x+26, y+4, 3, 26, 'wrought-iron').line([(x+27, y+28), (x+4, y+44)], 'wrought-iron', 2).line([(x+27, y+28), (x+50, y+44)], 'wrought-iron', 2); p.poly([(x, y+44), (x+54, y+44), (x+44, y+78), (x+10, y+78)], OXIDE).poly([(x+5, y+44), (x+49, y+44), (x+41, y+74), (x+13, y+74)], load); return m
def wagon(m, x, y, kind=0, load='coal'):
    """a rail wagon on row y"""
    p, d = m.P, m.D; w = 150; p.rect(x, y-22, w, 9, MATTE); [p.ell(q, y-8, 8, 8, 'wrought-iron').ell(q, y-8, 3, 3, 'brass-panel') for q in (x+18, x+40, x+110, x+132)]; p.rect(x-6, y-20, 6, 5, 'wrought-iron').rect(x+w, y-20, 6, 5, 'wrought-iron')
    if kind == 0: p.poly([(x+4, y-66), (x+w-4, y-66), (x+w-14, y-22), (x+14, y-22)], 'rusted-steel').poly([(x+9, y-66), (x+w-9, y-66), (x+w-18, y-26), (x+18, y-26)], load)
    elif kind == 1: p.rect(x+8, y-64, w-16, 42, 'zinc-sheet').ell(x+8, y-43, 8, 21, 'zinc-sheet').ell(x+w-8, y-43, 8, 21, 'zinc-sheet').rect(x+12, y-60, w-24, 34, load); d.rect(x+10, y-46, w-20, 6, LR); p.rect(x+w//2-8, y-72, 16, 8, 'brass-panel')
    else: container(m, x+19, y-22, 3, 112, 44, 'cork', 'KHY')
    return m
def silo(m, x, y, w=110, h=330, load='sand'):
    p, d = m.P, m.D; p.rect(x, y-h, w, h-76, 'reinforced-concrete').ell(x+w/2, y-h, w/2, 20, 'reinforced-concrete').rect(x+7, y-h+6, w-14, h-88, load); p.poly([(x, y-76), (x+w, y-76), (x+w//2+12, y-30), (x+w//2-12, y-30)], 'reinforced-concrete').poly([(x+9, y-76), (x+w-9, y-76), (x+w//2+6, y-36), (x+w//2-6, y-36)], load); p.rect(x+w//2-12, y-34, 24, 6, 'steel-plate'); [p.rect(q, y-78, 9, 78, 'reinforced-concrete') for q in (x, x+w-9)]; [d.rect(x-2, yy, w+4, 2, MATTE) for yy in range(y-h+30, y-90, 48)]; ladder(d, x+w-22, y-h, h-90); return m
def hall_crane(m, x, y, w=520, h=300):
    """the bridge crane inside the shed, with a steel coil on its hook"""
    p, d = m.P, m.D; ibeam(p, x, y-h, w, 22, AM if False else 'hazard-stripe', BAND, 40); p.rect(x+w//3, y-h-14, 88, 14, OXIDE); cx = x+w//3+44; [p.rect(q, y-h+22, 2, 86, 'wrought-iron') for q in (cx-6, cx+5)]; p.rect(cx-12, y-h+108, 25, 13, 'brass-panel').rect(cx-2, y-h+121, 5, 14, 'wrought-iron'); p.ell(cx, y-h+168, 36, 36, 'steel-plate', inner=.4); d.ell(cx, y-h+168, 28, 28, 'zinc-sheet', inner=.85).ell(cx, y-h+168, 21, 21, 'zinc-sheet', inner=.8); return m
def coils(m, x, y, n=5):
    p, d = m.P, m.D
    for k in range(n): q = x+22+k*46; p.ell(q, y-22, 22, 22, 'steel-plate', inner=.38); d.ell(q, y-22, 16, 16, 'zinc-sheet', inner=.8)
    for k in range(n-1): q = x+45+k*46; p.ell(q, y-62, 22, 22, 'steel-plate', inner=.38); d.ell(q, y-62, 16, 16, 'zinc-sheet', inner=.8)
    p.rect(x-4, y-7, 9, 7, 'oak-timber').rect(x+n*46-4, y-7, 9, 7, 'oak-timber'); return m
SHEETS = [('freight-a', 'Freight terminal 1', [('Ship to shore crane', lambda m, x, y: gantry(m, x+300, y, 440, 170, 290, 150, 180), 30, 500, 640, 510), ('Rope pylon', lambda m, x, y: ropeway_pylon(m, x+10, y, 330), 720, 500, 100, 360), ('Silo', silo, 870, 500, 110, 360), ('Yard stack', lambda m, x, y: stack(m, x, y, (3, 2, 3, 1), 5), 40, 740, 465, 140), ('Coil store', coils, 560, 740, 240, 90), ('Coal wagon', wagon, 560, 610, 160, 80), ('Tank wagon', lambda m, x, y: wagon(m, x, y, 1, 'oil'), 760, 610, 160, 80), ('Ore bucket', bucket, 860, 640, 54, 90, True)]),
          ('freight-b', 'Freight terminal 2', [('Container ship', ship, 60, 330, 820, 310), ('Bridge crane and coil', lambda m, x, y: hall_crane(m, x, y, 480, 220), 40, 640, 480, 240), ('Slung container', lambda m, x, y: sling(m, x, y, y+130, lambda m, x, y: container(m, x, y, 4, 112, 44, 'coal', 'BLU')), 640, 400, 112, 190, True), ('Container', lambda m, x, y: container(m, x, y, 5, 112, 44, 'sand', 'SAND'), 820, 640, 112, 50)])]
W, H, G = 3072, 1024, 706
def draw():
    """a mile of moving weight: a ship under the quay crane, the yard, silos over the rail line, a rope of ore buckets crossing the
    whole sky and a shed with a coil on its hook; a rail tunnel under all of it.
    ship > crane > along the boom > yard > ropeway > shed roof > tunnel"""
    from overhang import city
    m = Map('freight', 'The Freight Terminal', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. Fly the lander with W, A and D; Ride has a runner too. Turn Breakable on and click to blast. Everything here hangs from something.'; m.fog, m.par = .3, .35; m.lighting = dict(ambient=.52)
    sky(F, 0, G+20, ('obsidian', 'wrought-iron', 'blue-conifer', 'mangrove-tree', 'broad-oak', 'giant-redwood'), 53, 18); city(F, G-10, 91, 60, 240, SOOT, (40, 120), .1, edge=MATTE); F.ell(1130, 200, 46, 46, 'puffball-colony').rect(0, G-20, W, 40, SOOT)
    for x in (1180, 1520, 2560): r = rng(x); F.rect(x, G-330, 10, 330, SOOT).rect(x-150, G-330, 330, 7, SOOT).line([(x+5, G-390), (x-140, G-328)], SOOT, 3).line([(x+5, G-390), (x+170, G-328)], SOOT, 3).rect(x, G-392, 10, 64, SOOT)
    # ---- ground, sea bed, water
    P.rect(980, G, W-980, H-G, 'packed-earth').rect(0, 880, 980, H-880, 'packed-earth'); strata(P, G+60, H, 61, 'packed-earth', 'cobblestone', .4); P.rect(980, G, W-980, 16, 'reinforced-concrete').rect(980, G, W-980, 3, 'asphalt').rect(960, G-6, 34, 180, 'reinforced-concrete'); [P.rect(944, yy, 16, 26, 'rubber') for yy in range(G+10, G+150, 48)]
    P.rect(0, 870, 960, 12, 'cobblestone'); P.rect(0, H-22, W, 22, DEEP).rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP).rect(0, 0, W, 6, DEEP)
    # ---- the ship, loaded, and the sea around it
    ship(m, 70, 870, 840, 190, 3); dk = 680
    stack(m, 262, 856, (2, 2, 2, 1), 11, 118, 44) if False else None
    for k, (x, n) in enumerate(((272, 3), (400, 3), (528, 2), (656, 3))): [container(m, x, 856-j*44, k+j*2, 112, 44, ('stone', 'sand', 'coal')[(k+j) % 3], 'KHY' if (k+j) % 4 == 0 else None) for j in range(n)]
    for k, x in enumerate((150, 268, 386, 504, 622)): [container(m, x, dk-6-j*44, k*2+j, 112, 44, ('cork', 'sand', 'insulation', 'coal')[(k+j) % 4], ('SAND', 'BLU', 'TARE')[(k+j) % 3] if (k+j) % 2 else None) for j in range((1, 2, 1, 3, 2)[k])]
    a = P.a[738:870, 14:944]; hull = np.zeros(a.shape, bool); hull |= a > 0
    for r_ in range(a.shape[0]):
        row = np.nonzero(hull[r_])[0]; lo, hi = (row[0], row[-1]) if len(row) else (a.shape[1], -1); q = a[r_]; q[:lo][q[:lo] == 0] = ID['water']; q[hi+1:][q[hi+1:] == 0] = ID['water']
    # ---- the quay crane, a load over the hold
    gantry(m, 1040, G, 590, 190, 660, 200, 120); D.text(1056, G-560, 'KHY 1', 'neon-amber', 3) if False else None
    # ---- the yard under a second, lower crane
    stack(m, 1290, G, (3, 4, 2, 4, 1), 21); y2 = G-300; [P.rect(q, y2, 16, 300, OXIDE).rect(q-10, G-12, 36, 12, MATTE) for q in (1262, 1900)]; lattice(P, 1240, y2+20, 1940, y2+20, 24, OXIDE, 3, 6); sling(m, 1760, y2+24, y2+112, lambda m, x, y: container(m, x, y, 0, 112, 44, 'gunpowder', 'NO 1')); [lampstrip(D, q, y2+24, 30, 'neon-amber') for q in range(1300, 1880, 145)]; scaffold_(m, 1950, G, 330)
    # ---- silos straddling the rails
    for k, (x, ld) in enumerate(((2062, 'sand'), (2186, 'coal'), (2310, 'dust'))): silo(m, x, G, 112, 360-k*26, ld)
    P.rect(2062, G-388, 112, 8, MATTE).rect(2174, G-362, 124, 8, MATTE).rect(2298, G-336, 124, 8, MATTE); [rail(D, a, b, c, AM) for a, b, c in ((2062, G-388, 112), (2174, G-362, 124), (2298, G-336, 124))]; wagon(m, 2050, G, 0, 'sand'); wagon(m, 2216, G, 0, 'coal')
    # ---- the shed: portal frames, bridge crane, coils, a loft
    x, w = 2470, 560; P.rect(x, G-330, 14, 330, 'corrugated-steel').rect(x+w-14, G-330, 14, 330, 'corrugated-steel').rect(x, G-60, 14, 60, 0); lattice(P, x-10, G-330, x+w//2, G-404, 18, MATTE, 3, 5); lattice(P, x+w//2, G-404, x+w+10, G-330, 18, MATTE, 3, 5); P.poly([(x-14, G-346), (x+w//2, G-424), (x+w+14, G-346), (x+w+14, G-338), (x+w//2, G-416), (x-14, G-338)], 'corrugated-steel')
    B.rect(x+14, G-330, w-28, 330, 'painted-steel').poly([(x+14, G-330), (x+w//2, G-404), (x+w-14, G-330)], 'painted-steel'); [B.rect(q, G-300, 46, 120, 'dark-glass').rect(q+22, G-300, 3, 120, MATTE) for q in range(x+44, x+w-60, 92)]; P.rect(x+14, G-286, 10, 8, MATTE).rect(x+w-24, G-286, 10, 8, MATTE); hall_crane(m, x+14, G-8, w-28, 278); coils(m, x+40, G, 4); coils(m, x+330, G, 4); [lampstrip(D, q, G-326, 40) for q in range(x+70, x+w-80, 130)]
    ibeam(P, x+350, G-150, 196, 8, OXIDE, MATTE); P.rect(x+350, G-142, 8, 142, OXIDE); rail(D, x+350, G-150, 196, AM); drum = [P.rect(q, G-176, 18, 26, 'rusted-steel').rect(q+4, G-172, 10, 18, 'oil') for q in range(x+400, x+530, 24)]
    # ---- the ropeway: ore from the shed roof to the ship, two pylons, one rope, buckets all along
    ry = 176; [ropeway_pylon(m, q, G, G-ry-14) for q in (1586, 2446-24)]; P.rect(1262, ry, 1520, 2, 'wrought-iron').rect(1262, ry+3, 1520, 1, 'wrought-iron'); lattice(P, 2760, G-400, 2772, ry, 16, OXIDE, 2, 5); P.rect(2740, ry-10, 60, 12, OXIDE); [bucket(m, q, ry+2, ('coal', 'stone', 'sand')[k % 3]) for k, q in enumerate((1330, 1440, 1700, 1830, 1960, 2090, 2220, 2350, 2520, 2640))]
    # ---- the tunnel
    y = 930; P.rect(1010, y-120, 1990, 120, 0); B.rect(1010, y-120, 1990, 120, 'industrial-brick'); P.rect(1002, y-130, 2006, 12, 'reinforced-concrete').rect(1002, y, 2006, 8, 'reinforced-concrete'); [column(P, q, y-118, 118, 18, 'reinforced-concrete') for q in range(1150, 2960, 226)]; P.rect(1010, y-3, 1990, 3, 'steel-plate')
    [wagon(m, q, y-3, k % 3, ('coal', 'oil', 'cork', 'sand')[k % 4]) for k, q in enumerate((1180, 1410, 1640, 2090, 2316, 2540, 2766))]; [lampstrip(D, q, y-116, 34, (LED, 'neon-amber')[(q//226) % 2]) for q in range(1230, 2960, 226)]; [P.rect(q, G, 48, y-128-G+10, 0) for q in (1004, 1990, 2440)]
    backing(m, lambda x: 884 if x < 980 else G+6)
    m.view = [960, G-250, 480, 270]; pilot(m, 1160, G-14)
    m.step('Up the crane', 1050, 180, 190, 60, 'Leg, brace, leg. Then the boom.'); m.step('Over the hold', 480, 180, 160, 60, 'Out along the boom.'); m.step('The yard crane', 1560, y2-50, 200, 50, 'Back over the stacks.'); m.step('Ride the rope', 2400, ry-50, 90, 50, 'Bucket to bucket.'); m.step('The tunnel', 2010, y-70, 120, 70, 'Everything above is still hanging.')
    return m
def scaffold_(m, x, y, h):
    from chemworks import scaffold
    return scaffold(m, x, y, h)
