"""THE SHATTERED GREENHOUSE. Elements first; the world is put together only from what has been seen lit and kept."""
from kit import *
PLANTS = [('fern-bracken', 10, 'fan'), ('meadow-grass', 13, 'blade'), ('plant', 9, 'bush'), ('marsh-reed', 15, 'blade'), ('lantern-bloom', 11, 'stalk')]
def crop(p, x0, x1, y, r, kind=None, tall=1., only=('empty',)):
    """a row of plants rooted on row y: fans, blades, bushes and stalks, no two alike, with gaps where some died"""
    m, h0, form = kind or PLANTS[int(r.integers(len(PLANTS)))]; q = x0+2
    while q < x1-4:
        h = max(4, int(h0*tall*(.55+.8*r.random())))
        if r.random() < .12: q += int(r.integers(6, 14)); continue
        if form == 'blade': [p.line([(q+k*2, y-1), (q+k*2+int(r.integers(-3, 4)), y-h+int(r.integers(0, 5)))], m) for k in range(3)]; q += int(r.integers(6, 9))
        elif form == 'fan': [p.line([(q+4, y-1), (q+4+int(h*.8*np.cos(a)), y-int(h*np.sin(a)))], m) for a in (.5, .95, 1.4, 1.75, 2.2, 2.65)]; q += int(r.integers(11, 17))
        elif form == 'bush': p.rect(q+3, y-h//2, 1, h//2, m); [p.ell(q+3+int(r.integers(-3, 4)), y-h+int(r.integers(0, 5)), 2.6, 2.2, m, only=only) for _ in range(4)]; q += int(r.integers(9, 13))
        else: p.rect(q+2, y-h, 1, h, 'plant').ell(q+2, y-h-1, 2.4, 2, m, only=only); q += int(r.integers(8, 14))
def tray_tower(m, x, y, tiers=8, w=170, seed=1, step=30):
    """racks to climb: each tray stops short of one post, left and right by turns, so there is a way up through the gaps"""
    p, d, r = m.P, m.D, rng(seed); top = y-tiers*step-12; gap = 34
    for q in (x, x+w-6): p.rect(q, top, 6, y-top, EDGE).rect(q+2, top, 1, y-top, MATTE); [bolt(p, q+3, yy, OXIDE) for yy in range(top+8, y, step)]
    for k in range(tiers):
        yy = y-k*step; a, b = (x+gap, x+w-6) if k % 2 else (x+6, x+w-gap); a, b = (x+6, x+w-6) if k == 0 else (a, b)
        p.rect(a, yy-5, b-a, 5, 'aluminium-panel').rect(a, yy-11, 3, 6, 'aluminium-panel').rect(b-3, yy-11, 3, 6, 'aluminium-panel').rect(a+3, yy-9, b-a-6, 4, LOAM); d.rect(a+3, yy-9, b-a-6, 1, 'living-lattice'); crop(p, a+4, b-4, yy-9, r)
        if k: p.rect(a+8, yy, b-a-16, 2, MATTE).rect(a+14, yy+2, b-a-28, 2, (LED, MAG, LED, VIO)[k % 4])
    conduit(d, [(x+w//2, y-6), (x+w//2, top+6)], 4); p.rect(x-3, top-4, w+6, 5, EDGE); return m
def light_rig(m, x, y, w=260, n=5):
    """grow lights on a rail, each on two wires"""
    p = m.P; ibeam(p, x, y, w, 9, BAND, MATTE, 32)
    for i in range(n):
        q = x+w*(2*i+1)//(2*n)-20; drop = (30, 52, 38, 60, 34)[i % 5]; hang(p, q+4, y+9, y+drop); hang(p, q+35, y+9, y+drop); p.poly([(q, y+drop+8), (q+8, y+drop), (q+32, y+drop), (q+40, y+drop+8)], 'aluminium-panel').rect(q, y+drop+8, 40, 2, MATTE).rect(q+3, y+drop+10, 34, 3, (MAG, LED, VIO)[i % 3])
def irrigation(m, x, y, w=300):
    """header tank, main, branches and sprinkler heads; one joint is already weeping"""
    p, d = m.P, m.D; tank(p, x, y, 96, 78, 'water', 'verdigris-copper', .8, 5, feet=60); [p.rect(x+2, y-136+k*20, 92, 2, 'bronze') for k in range(4)]; lattice(p, x+8, y-60, x+8, y, 80, MATTE, 2, 5)
    p.rect(x+44, y-60, 8, 22, 'copper-pipe'); conduit(p, [(x+48, y-40), (x+w, y-40)], 9); valve(p, x+110, y-40)
    for k, q in enumerate(range(x+140, x+w-10, 44)): p.rect(q-2, y-36, 5, 14, 'copper-pipe').rect(q-5, y-22, 11, 3, 'brass-panel'); p.rect(q-7, y-3, 15, 3, 'ceramic-tile'); d.rect(q, y-19, 1, 16, 'living-lattice')
    d.rect(x+216, y-36, 1, 34, 'living-lattice')
def glass_rib(m, x, y, w=360, h=300, broken=True, seed=3):
    """one bay of the great roof: a double steel rib with panes between the glazing bars, most of them gone"""
    p, r = m.P, rng(seed); cx = x+w/2; bars = 14; outer = arch(cx, y, w/2, h, n=bars+1); inner = arch(cx, y, w/2, h, n=bars+1, r=20)
    for i in range(bars):
        keep = not broken or r.random() < .46; a, b, c, e = outer[i], outer[i+1], inner[i+1], inner[i]
        if keep: p.poly([a, b, c, e], (FLUTE, PANE, 'frosted-glass')[int(r.integers(3))])
        elif r.random() < .7: t = .25+.3*r.random(); p.poly([a, (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t), (e[0]+(c[0]-e[0])*t*.4, e[1]+(c[1]-e[1])*t*.4), e], 'frosted-glass')
    p.line(arch(cx, y, w/2, h, n=90), BAND, 5); p.line(arch(cx, y, w/2, h, n=90, r=20), BAND, 4); [p.line([outer[i], inner[i]], BAND, 3) for i in range(bars+1)]; [p.rect(q, y-10, 22, 10, OXIDE) for q in (x-4, x+w-18)]
def fallen_rib(m, x, y, w=240, seed=5):
    """a rib that came down, on its own heap of glass"""
    p, r = m.P, rng(seed); hgt = [int(14*np.sin(np.pi*i/w)+3*r.random()) for i in range(w)]; [p.rect(x+i, y-hh, 1, hh, 'cullet') for i, hh in enumerate(hgt)]; lattice(p, x+10, y-12, x+w-30, y-84, 12, BAND, 2, 4)
    for _ in range(9): q = x+int(r.integers(10, w-24)); hh = int(r.integers(10, 30)); p.poly([(q, y-8), (q+int(r.integers(6, 16)), y-8), (q+int(r.integers(-4, 18)), y-8-hh)], ('frosted-glass', FLUTE)[int(r.integers(2))])
def cloche(m, x, y, w=110, h=150, seed=7):
    """a specimen under glass on a tiled plinth, still lit"""
    p, d = m.P, m.D; p.rect(x-6, y-16, w+12, 16, 'ceramic-tile').rect(x-6, y-16, w+12, 3, 'brass-panel'); p.ell(x+w/2, y-h+w/2, w/2, w/2, PANE, inner=.93); p.rect(x, y-h+w//2, 4, h-w//2-16, PANE).rect(x+w-4, y-h+w//2, 4, h-w//2-16, PANE); p.a[y-h+w//2+1:y-16, x+4:x+w-4] = 0
    p.rect(x+4, y-24, w-8, 8, LOAM); tree(d, x+w//2, y-24, h-60, seed); p.rect(x+w//2-9, y-h-6, 18, 7, 'brass-panel'); lampstrip(d, x+w//2-12, y-h+16, 24)
def catwalk(m, x, y, w=280):
    """a hung walkway: gratings, stringers, hangers and a rail"""
    p, d = m.P, m.D; ibeam(p, x, y+90, w, 8, OXIDE, MATTE, 28); p.rect(x, y+88, w, 2, 'steel-grating'); [hang(p, q, y, y+88, 'wrought-iron', 2) for q in range(x+6, x+w, 67)]; rail(d, x, y+88, w, AM)
def pump_house(m, x, y, w=170, h=112):
    """brick, a big flywheel pump and a boiler that keeps the frost out"""
    p, b, d = m.P, m.B, m.D; b.rect(x, y-h, w, h, KILN); p.rect(x, y-h, 8, h, GLAZE).rect(x+w-8, y-h+44, 8, h-44, GLAZE).rect(x-6, y-h-8, w+12, 8, 'slate').rect(x+w-8, y-h, 8, 12, GLAZE); p.ell(x+58, y-38, 30, 30, 'wrought-iron', inner=.8).ell(x+58, y-38, 7, 7, 'brass-panel'); [p.line([(x+58, y-38), (x+58+27*np.cos(a), y-38+27*np.sin(a))], 'wrought-iron', 3) for a in np.arange(0, 6.2, 1.047)]
    p.rect(x+34, y-8, 52, 8, 'red-brick'); p.rect(x+104, y-52, 40, 52, 'copper').ell(x+124, y-52, 20, 12, 'copper').rect(x+110, y-30, 28, 16, 'firebrick').rect(x+113, y-27, 22, 10, 'coal'); conduit(p, [(x+124, y-64), (x+124, y-h)], 7); p.rect(x+108, y-46, 32, 3, 'brass-panel').ell(x+124, y-74, 5, 5, 'brass-panel'); lampstrip(d, x+50, y-h+4, 40)
def root_cellar(m, x, y, w=300, h=120, seed=9):
    """under the beds: roots through the vault, jars, and a black cistern"""
    p, b, d = m.P, m.B, m.D; b.rect(x, y-h, w, h, 'mossy-cobblestone'); p.rect(x, y-h, w, 12, 'cobblestone'); [p.poly([(q, y-h+12), (q+18, y-h+12), (q+12, y-h+30), (q+6, y-h+30)], 'cobblestone') for q in range(x+10, x+w-20, 70)]
    vines(d, x+4, x+w-4, y-h+12, seed, ('walnut-panel', 'mahogany-panel', 'branchite'), 74, 13); p.rect(x+w-120, y-26, 120, 26, 'cobblestone').rect(x+w-114, y-24, 108, 20, 'water'); [p.rect(x+14+k*24, y-18, 14, 18, ('stained-glass', 'dark-glass@glass-amber', 'frosted-glass', 'stained-glass', 'dark-glass@glass-lit')[k]).rect(x+16+k*24, y-22, 10, 4, 'cork') for k in range(5)]; p.rect(x+8, y-42, 130, 4, 'oak-timber'); [p.rect(x+12+k*18, y-54, 10, 12, ('terracotta-tile', 'dark-glass@glass-amber', 'stained-glass')[k % 3]) for k in range(7)]
def header(m, x, y, w=220, legs=170):
    """the great header tank on its own braced tower"""
    p = m.P; [p.rect(q, y-legs, 9, legs, OXIDE) for q in (x+8, x+w//2-4, x+w-17)]; [p.line([(x+12, yy), (x+w-13, yy-56)], OXIDE, 3) or p.line([(x+w-13, yy), (x+12, yy-56)], OXIDE, 3) for yy in range(y-4, y-legs+50, -58)]; ibeam(p, x, y-legs-10, w, 10, OXIDE, MATTE); tank(p, x+4, y-legs-10, w-8, 96, 'water', 'verdigris-copper', .82, 6); [p.rect(x+10, y-legs-100+k*22, w-20, 2, 'bronze') for k in range(4)]; conduit(p, [(x+w-40, y-legs-2), (x+w-40, y-20)], 9)
SHEETS = [('greenhouse-a', 'Greenhouse 1', [('Tray tower', tray_tower, 40, 330, 180, 270), ('Glass rib', glass_rib, 280, 330, 360, 310), ('Fallen rib', fallen_rib, 700, 330, 240, 120), ('Cloche', cloche, 60, 560, 110, 160), ('Pump house', pump_house, 240, 560, 170, 130), ('Irrigation', irrigation, 480, 560, 300, 150), ('Root cellar', root_cellar, 40, 740, 300, 130), ('Crops', lambda m, x, y: [m.P.rect(x+k*92, y-6, 86, 6, LOAM) and crop(m.P, x+k*92, x+k*92+86, y-6, rng(k), PLANTS[k], 1.6) for k in range(5)], 420, 740, 460, 60)]),
          ('greenhouse-b', 'Greenhouse 2', [('Light rig', light_rig, 40, 40, 260, 90, True), ('Catwalk', catwalk, 360, 40, 280, 110, True), ('Header tower', header, 740, 560, 230, 300), ('Whole pane rib', lambda m, x, y: glass_rib(m, x, y, 300, 220, False), 60, 480, 300, 230), ('Truss', lambda m, x, y: lattice(m.P, x, y-20, x+240, y-120, 18, OXIDE, 3, 5), 420, 480, 250, 130)])]
W, H, G = 2048, 1536, 1236
def draw():
    """two glass naves with a brick pier between them: the left one still stands and still grows, the right one has come down.
    pump house > climb the racks > cross the catwalks > over the pier > down through the wreck > the last lit cloche"""
    from overhang import dusk, city
    m = Map('greenhouse', 'The Shattered Greenhouse', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. A/D run, Space jumps twice, Shift slides, Shift+Space bullet-jumps at the mouse, C glides. Breakable is on: everything gives.'; m.fog, m.par = .30, .35
    m.lighting = dict(ambient=.5)
    # ---- far: evening, a dead city, and the park the greenhouse was built for
    sky(F, 0, G+20, ('obsidian', 'wrought-iron', 'nutrient-vein', 'blue-conifer', 'mangrove-tree', 'giant-redwood'), 11); city(F, G-40, 21, 90, 420, 'basalt-columns', (30, 90), .05); city(F, G-6, 22, 40, 210, SOOT, (40, 120), .08, edge=MATTE); F.ell(1500, 250, 74, 74, 'puffball-colony').ell(1474, 236, 66, 66, 'obsidian', only=('puffball-colony',))
    # ---- behind: the far side of both naves, ribs, dark panes, ivy and the old brick
    for x0, w, h, s in ((150, 860, 1010, 31), (1080, 850, 900, 32)):
        cx = x0+w/2; B.poly([*arch(cx, G, w/2-6, h-6, n=60)], 'verdigris-copper'); r = rng(s)
        for a in np.linspace(186, 354, 23): q = (cx+(w/2-6)*np.cos(np.radians(a)), G+(h-6)*np.sin(np.radians(a))); B.line([(q[0], q[1]), (q[0], G)], BAND, 3)
        for k in range(1, 9):
            yy = G-k*h//9; half = (w/2-10)*(1-((G-yy)/h)**2)**.5; B.rect(cx-half, yy, 2*half, 4, BAND)
        a = B.a[:G, x0:x0+w]; hole = np.kron(r.random((G//62+1, w//37+1)) < (.10 if s == 31 else .34), np.ones((62, 37), bool))[:G, :w]; a[hole & (a == ID['verdigris-copper'])] = 0
        B.rect(x0+10, G-130, w-20, 130, 'industrial-brick@brick-sooted' if 'industrial-brick@brick-sooted' in ID else KILN).rect(x0+10, G-134, w-20, 6, 'sandstone-block'); [B.rect(q, G-104, 34, 60, 'dark-glass').rect(q+15, G-104, 3, 60, 'wrought-iron') for q in range(x0+50, x0+w-60, 92)]
    for x, h, s_ in ((262, 250, 1), (372, 330, 2), (596, 290, 3), (838, 350, 4), (930, 240, 5), (1210, 300, 6), (1296, 220, 7), (1540, 360, 8), (1640, 250, 9), (1700, 310, 10), (1860, 200, 11)): tree(B, x, G, h, s_, 'charred-timber', ('moss-wall@moss-deep', 'moss-wall', 'verdigris-copper'))
    vines(D, 170, 990, 330, 41, ('nutrient-vein', 'branchite', 'lattice-tree'), 150, 26); vines(D, 1100, 1900, 470, 42, ('nutrient-vein', 'branchite', 'lattice-tree'), 210, 21)
    # ---- the ground: clay under tiles, and what was dug under it
    P.rect(0, G, W, H-G, 'packed-earth'); strata(P, G+30, H, 51, 'packed-earth', 'raw-clay', .4); strata(P, G+90, H, 52, 'packed-earth', 'cobblestone', .3); P.rect(0, G, W, 6, 'terracotta-tile').rect(0, G+6, W, 14, 'cobblestone'); P.rect(0, H-26, W, 26, DEEP).rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP).rect(0, 0, W, 6, DEEP)
    for x, w, y, h, s in ((90, 420, 1400, 118, 9), (1180, 380, 1410, 124, 13)): P.rect(x, y-h, w, h, 0); root_cellar(m, x, y, w, h, s)
    x, y, w = 580, 1470, 520; P.rect(x, y-170, w, 170, 0); B.rect(x, y-170, w, 170, 'mossy-cobblestone'); P.rect(x-8, y-178, w+16, 10, 'cobblestone').rect(x-10, y-70, 10, 80, 'cobblestone').rect(x+w, y-70, 10, 80, 'cobblestone').rect(x-10, y, w+20, 10, 'cobblestone')       # the cistern hall
    for q in range(x+70, x+w-40, 126): column(P, q, y-168, 168, 20, 'cobblestone'); [B.poly([(q+20, y-60), (q+20, y-118), (q+73, y-160), (q+126, y-118), (q+126, y-60)], DEEP) for _ in (0,)]
    P.rect(x, y-62, w, 62, 0); [P.rect(q, y-62, 20, 62, 'cobblestone') for q in range(x+70, x+w-40, 126)]; a = P.a[y-58:y, x:x+w]; a[a == 0] = ID['water']; [P.rect(q, y-3-h, 2, h, 'giant-kelp') for q, h in ((x+22, 30), (x+40, 44), (x+150, 36), (x+262, 50), (x+300, 28), (x+420, 40), (x+500, 34))]; [lampstrip(D, q, y-160, 30) for q in (x+110, x+360)]
    P.rect(500, 1282, 90, 40, 0).rect(1090, 1290, 100, 40, 0); P.rect(470, G, 46, 58, 0).rect(1540, G, 46, 60, 0)                      # ways down
    # ---- the pier between the naves, carrying the header tank
    P.rect(1010, G-560, 70, 560, GLAZE).rect(1004, G-566, 82, 10, 'sandstone-block'); [P.rect(1022, yy, 46, 44, 0) and P.rect(1022, yy+44, 46, 4, 'sandstone-block') for yy in range(G-540, G-60, 92)]; [D.rect(1040, yy+4, 8, 6, AM) for yy in range(G-540, G-60, 92)]; header(m, 935, G-566, 220, 120)
    # ---- the naves
    glass_rib(m, 130, G, 880, 1050, True, 61); glass_rib(m, 1080, G, 850, 930, True, 74)
    P.poly([(1380, 0), (1720, 0), (1660, 700), (1450, 640)], 0) if False else None
    k = np.zeros(P.a.shape, bool); yy, xx = np.mgrid[0:H, 0:W]; k[(xx > 1560) & (xx < 1850) & (yy < 760) & (yy > 60)] = True; P.a[k & np.isin(P.a, [ID[BAND], ID[FLUTE], ID[PANE], ID['frosted-glass']])] = 0       # where the roof came in
    lattice(P, 1556, 392, 1500, 700, 14, BAND, 2, 5); lattice(P, 1850, 600, 1790, 860, 14, BAND, 2, 5)
    # ---- racks, and the ways between them
    T = ((190, 8, 170, 1), (400, 14, 180, 2), (636, 21, 190, 3), (852, 12, 128, 4), (1122, 13, 170, 5), (1330, 18, 180, 6), (1700, 5, 140, 7)); [tray_tower(m, x, G, n, w, s) for x, n, w, s in T]; top = lambda i: G-T[i][1]*30-16
    def deck(x0, x1, y, rig=True):
        ibeam(P, x0, y+2, x1-x0, 8, OXIDE, MATTE, 28); P.rect(x0, y, x1-x0, 2, 'steel-grating'); rail(D, x0, y, x1-x0, AM)
        if rig and x1-x0 > 90:
            for q in range(x0+14, x1-48, 64): P.rect(q+4, y+10, 1, 22, 'wrought-iron').rect(q+35, y+10, 1, 22, 'wrought-iron').poly([(q, y+38), (q+8, y+31), (q+32, y+31), (q+40, y+38)], 'aluminium-panel').rect(q+3, y+38, 34, 3, (MAG, LED, VIO)[(q//64) % 3])
    deck(357, 402, top(0)+2, False); deck(577, 640, top(1)+2, False); deck(822, 1014, top(2)+2); deck(1086, 1124, top(4)+2, False); deck(1288, 1334, top(4)+2, False); deck(1506, 1560, top(5)+2, False)
    for x0, x1, y, n in ((250, 880, 420, 7), (1190, 1500, 520, 4)): lattice(P, x0, y, x1, y, 16, BAND, 2, 4); light_rig(m, x0+20, y+18, x1-x0-40, n)
    lattice(P, 300, 420, 420, 250, 14, BAND, 2, 4); lattice(P, 840, 420, 730, 240, 14, BAND, 2, 4)
    # ---- the floor: pump house, mains, cloches; and the wreck on the right
    pump_house(m, 20, G, 104, 112) if False else None; conduit(P, [(560, G-34), (636, G-34)], 9); conduit(P, [(370, G-40), (398, G-40)], 9)
    [P.rect(q, G-14, 60, 14, 'red-brick').rect(q+3, G-12, 54, 8, LOAM) and D.rect(q+3, G-12, 54, 1, 'living-lattice') and crop(P, q+3, q+57, G-12, rng(q), None, 1.5) for q in (836, 1560)]; cloche(m, 1846, G, 70, 120, 8)
    fallen_rib(m, 1516, G, 200, 5); fallen_rib(m, 1500, G-0, 120, 15); [P.poly([(q, G-10), (q+14, G-10), (q+hh//4, G-10-hh)], 'frosted-glass') for q, hh in ((1610, 60), (1640, 92), (1690, 48), (1890, 70))]
    # ---- the course
    backing(m, G+6)
    m.view = [40, G-250, 480, 270]; m.actor('acrobat', 150, G-12)
    m.step('Into the racks', 196, G-250, 150, 60, 'Climb the trays: every other one leaves a gap.'); m.step('The tall rack', 640, top(2)-40, 180, 60, 'Two catwalks further up.'); m.step('Over the pier', 1016, top(2)-60, 66, 90, 'Mind the header tank. It is full.'); m.step('The wreck', 1500, G-120, 220, 110, 'Down through what is left of the roof.'); m.step('Last light', 1838, G-130, 90, 130, 'One cloche still has power.')
    m.fx('motes', 'D', 150, 200, 860, 1000, AM, 60, 6., .5) if False else None
    return m
