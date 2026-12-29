"""THE SMART-MATERIAL LAB. Elements first; the world is put together only from what has been seen lit and kept."""
from kit import *
WHITE, TRIM, POLY, GB = 'aluminium-panel', 'zinc-sheet', 'polymer-panel', 'glass-block'
def cell(m, x, y, inside, w=120, h=104, tint=CY, tag=''):
    """a glazed test cell: a plinth, a lamp, a specimen and a read-out. inside(m, cx, floor) draws the specimen"""
    p, b, d = m.P, m.B, m.D; b.rect(x, y-h, w, h, 'ceramic-tile'); p.rect(x-4, y-h-6, w+8, 6, WHITE).rect(x-4, y-h, 4, h, WHITE).rect(x+w, y-h, 4, h, WHITE); p.rect(x, y-h, 3, h-24, GB).rect(x+w-3, y-h, 3, h-24, GB); lampstrip(d, x+w//2-18, y-h, 36, LED if tint == CY else tint)
    p.rect(x+w//2-26, y-14, 52, 14, WHITE).rect(x+w//2-30, y-17, 60, 3, 'brass-panel'); inside(m, x+w//2, y-17); screen(d, x+8, y-h+14, 28, 18, x+y, tint); d.text(x+w-len(tag)*6-10, y-h+16, tag, tint, 1) if tag else None; return m
def s_mesh(m, cx, f): [m.P.line([(cx-22+k*11, f-1), (cx-22+k*11+22*(1 if s else -1), f-40)], 'memory-mesh', 2) for k in range(5) for s in (0, 1)] and m.P.rect(cx-26, f-3, 52, 3, 'memory-mesh').rect(cx-26, f-42, 52, 3, 'memory-mesh')
def s_gel(m, cx, f): m.P.rect(cx-20, f-3, 40, 3, GB).rect(cx-20, f-26, 3, 26, GB).rect(cx+17, f-26, 3, 26, GB).rect(cx-17, f-20, 34, 17, 'morph-gel')
def s_repair(m, cx, f): m.P.rect(cx-18, f-40, 14, 40, 'reinforced-concrete').rect(cx+4, f-40, 14, 40, 'reinforced-concrete').rect(cx-4, f-36, 8, 36, 'repair-gel')
def s_swell(m, cx, f): m.P.rect(cx-22, f-6, 44, 6, 'swell-board').rect(cx-16, f-26, 32, 20, 'steel-plate').rect(cx-22, f-30, 44, 4, 'swell-board')
def s_branch(m, cx, f): tree(m.P, cx, f, 52, int(cx), 'branchite', ('quartz-crystal', 'branchite', 'edge-weaver'))
def s_foam(m, cx, f): m.P.rect(cx-16, f-34, 32, 34, 'fusible-plate').rect(cx-12, f-30, 24, 26, 'reactive-foam')
def s_pulse(m, cx, f): [m.P.rect(cx-24+k*10, f-8-k*7, 7, 8+k*7, ('pulse-cell', 'inhibitor-cell')[k % 2]) for k in range(5)]
def s_shatter(m, cx, f): m.P.rect(cx-22, f-46, 44, 4, WHITE).rect(cx-22, f-42, 4, 42, WHITE).rect(cx+18, f-42, 4, 42, WHITE).rect(cx-18, f-42, 36, 42, 'shatter-panel')
def arm(m, x, y, reach=120, h=130, load='steel-plate'):
    """a jointed robot arm on a plinth holding a test block out over the floor"""
    p, d = m.P, m.D; p.rect(x-18, y-16, 36, 16, MATTE).rect(x-12, y-26, 24, 10, AM if False else 'hazard-stripe'); a, b, c = (x, y-30), (x+reach*.25, y-h), (x+reach, y-h+22); p.line([a, b], WHITE, 13).line([b, c], WHITE, 10); [p.ell(q[0], q[1], r, r, MATTE).ell(q[0], q[1], r-4, r-4, 'brass-panel') for q, r in ((a, 12), (b, 11), (c, 8))]
    p.rect(c[0]-3, c[1]+6, 7, 14, MATTE).rect(c[0]-13, c[1]+18, 27, 4, MATTE).rect(c[0]-13, c[1]+20, 4, 12, MATTE).rect(c[0]+10, c[1]+20, 4, 12, MATTE).rect(c[0]-9, c[1]+22, 19, 16, load); return m
def orb(m, x, y, r=74, core='grey-goo', shell='inhibitor-cell'):
    """a containment sphere hung in a gimbal: steel, a lining that stops growth, glass, and the thing itself"""
    p, d = m.P, m.D; cx, cy = x+r+22, y-r-30; p.ell(cx, cy, r+16, r+16, MATTE, inner=.93); p.ell(cx, cy, r, r, WHITE).ell(cx, cy, r-7, r-7, shell).ell(cx, cy, r-15, r-15, 0).ell(cx, cy, r-15, r-15, GB, inner=.94).ell(cx, cy+r*.28, r*.42, r*.34, core)
    p.rect(cx-r-17, cy-4, 20, 9, 'brass-panel').rect(cx+r-3, cy-4, 20, 9, 'brass-panel').poly([(cx-40, y), (cx+40, y), (cx+18, cy+r+8), (cx-18, cy+r+8)], MATTE); [d.ell(cx, cy, r+4, r+4, MAG, inner=.985)]; p.rect(cx-4, cy-r-20, 9, 12, 'brass-panel'); return m
def drop_rig(m, x, y, h=230, w=96):
    """a drop tower: a steel weight on a latch over a slab to be tested"""
    p, d = m.P, m.D; [p.rect(q, y-h, 7, h, WHITE).rect(q+3, y-h, 1, h, MATTE) for q in (x, x+w-7)]; ibeam(p, x-8, y-h-12, w+16, 12, WHITE, TRIM); p.rect(x+w//2-2, y-h, 4, 26, 'wrought-iron').rect(x+w//2-8, y-h+22, 16, 5, 'fusible-plate').rect(x+16, y-h+27, w-32, 34, 'lead-sheet').rect(x+22, y-h+61, w-44, 6, 'steel-plate'); d.text(x+w//2-14, y-h+38, '2 T', AM, 2)
    p.rect(x+14, y-26, 10, 26, 'reinforced-concrete').rect(x+w-24, y-26, 10, 26, 'reinforced-concrete').rect(x+10, y-34, w-20, 8, 'memory-mesh'); [d.rect(x+w+2, yy, 5, 1, CY) for yy in range(y-h+10, y, 12)]; return m
def clean_room(m, x, y, w=260, h=104, seed=2):
    """white room: racks, two benches, a wall of samples"""
    p, b, d, r = m.P, m.B, m.D, rng(seed); b.rect(x, y-h, w, h, 'ceramic-tile').rect(x, y-22, w, 22, 'polymer-panel'); [lampstrip(d, q, y-h, 48) for q in range(x+24, x+w-50, 90)]; servers(p, x+10, y, 3, 62); [desk(p, q, y, 60, q) for q in (x+84,)]
    p.rect(x+w-96, y-84, 88, 3, WHITE).rect(x+w-96, y-58, 88, 3, WHITE).rect(x+w-96, y-32, 88, 3, WHITE); [p.rect(q, yy-12, 8, 12, ('stained-glass', 'quartz-crystal', 'memory-mesh', 'brass-panel', 'uranium-glass', 'frosted-glass')[int(r.integers(6))]) for yy in (y-84, y-58, y-32) for q in range(x+w-93, x+w-12, 12)]; p.rect(x+w-96, y-84, 3, 84, WHITE).rect(x+w-11, y-84, 3, 84, WHITE); return m
def stair_hall(m, x, y, h=330, w=150):
    """a floating stair: glass treads cantilevered from a steel mast"""
    p, d = m.P, m.D; cx = x+w//2; p.rect(cx-6, y-h, 12, h, WHITE).rect(cx-2, y-h, 3, h, TRIM)
    for k, yy in enumerate(range(y-26, y-h+8, -26)): s = -1 if k % 2 else 1; a = cx-6-58 if s < 0 else cx+6; p.rect(a, yy, 58, 4, GB).rect(a if s < 0 else a+54, yy-2, 4, 8, 'brass-panel'); d.rect(a+6, yy+4, 46, 1, LED)
    return m
SHEETS = [('smartlab-a', 'Smart-material lab 1', [('Memory mesh', lambda m, x, y: cell(m, x, y, s_mesh, tag='MM-1'), 40, 130, 120, 116), ('Morph gel', lambda m, x, y: cell(m, x, y, s_gel, tint=MAG, tag='MG-4'), 190, 130, 120, 116), ('Repair gel', lambda m, x, y: cell(m, x, y, s_repair, tag='RG-2'), 340, 130, 120, 116), ('Swell board', lambda m, x, y: cell(m, x, y, s_swell, tint=AM, tag='SB-7'), 490, 130, 120, 116), ('Branchite', lambda m, x, y: cell(m, x, y, s_branch, tag='BR'), 640, 130, 120, 116), ('Reactive foam', lambda m, x, y: cell(m, x, y, s_foam, tint=MAG, tag='RF'), 790, 130, 120, 116),
    ('Pulse cells', lambda m, x, y: cell(m, x, y, s_pulse, tag='PC'), 40, 290, 120, 116), ('Shatter panel', lambda m, x, y: cell(m, x, y, s_shatter, tint=AM, tag='SP'), 190, 290, 120, 116), ('Clean room', clean_room, 350, 290, 260, 110), ('Drop tower', drop_rig, 680, 400, 96, 245), ('Floating stair', stair_hall, 830, 500, 150, 335), ('Containment sphere', orb, 40, 520, 194, 210), ('Robot arm', lambda m, x, y: arm(m, x+24, y), 290, 520, 170, 145), ('Sphere, branchite', lambda m, x, y: orb(m, x, y, 56, 'crystal-solution', 'glazed-lining'), 500, 560, 156, 175)])]
W, H, G = 2048, 1536, 1150
def draw():
    """a white research tower that spirals round a glass atrium, with the thing it was built for hung in the middle; test ranges on
    the left, server and clean-room stacks on the right, and four sealed vaults underneath.
    lobby > floating stairs > test cells > the ring > clean rooms > down the shaft to the vaults"""
    from overhang import city
    m = Map('smartlab', 'The Smart-Material Lab', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. Fly the lander with W, A and D; Ride has a runner too. Turn Breakable on and click to blast. Everything here does something when you touch it, heat it or break it.'; m.fog, m.par = .32, .35; m.lighting = dict(ambient=.5)
    sky(F, 0, G+20, ('obsidian', 'wrought-iron', 'painted-steel@paint-deep' if 'painted-steel@paint-deep' in ID else 'wrought-iron', 'blue-conifer', 'nutrient-vein', 'mangrove-tree'), 77, 22); city(F, G-20, 41, 120, 460, 'wrought-iron', (36, 90), .1); city(F, G-4, 42, 40, 230, SOOT, (50, 130), .12, edge=MATTE)
    # ---- ground and the vaults
    P.rect(0, G, W, H-G, 'cobblestone'); strata(P, G+40, H, 91, 'cobblestone', 'packed-earth', .4); P.rect(0, G, W, 14, 'terrazzo').rect(0, G+14, W, 12, 'reinforced-concrete'); P.rect(0, H-24, W, 24, DEEP).rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP).rect(0, 0, W, 6, DEEP)
    y = 1440
    for k, (x, core, shell, nm) in enumerate(((120, 'grey-goo', 'inhibitor-cell', 'GOO'), (560, 'crystal-solution', 'glazed-lining', 'SALT'), (1120, 'morph-gel', 'glazed-lining', 'GEL'), (1560, 'nano-feed', 'inhibitor-cell', 'FEED'))):
        w = 370; P.rect(x-14, y-236, w+28, 250, 'reinforced-concrete').rect(x, y-222, w, 222, 0); B.rect(x, y-222, w, 222, 'ceramic-tile').rect(x, y-40, w, 40, 'polymer-panel'); orb(m, x+w//2-96, y, 74, core, shell); [lampstrip(D, q, y-222, 44, (MAG, CY, AM, LED)[k]) for q in (x+30, x+w-80)]; D.text(x+16, y-200, nm, (MAG, CY, AM, LED)[k], 3); screen(D, x+w-62, y-110, 44, 28, k+5, (MAG, CY, AM, LED)[k]); P.rect(x+w, y-36, 14, 36, 0) if k in (0, 2) else P.rect(x-14, y-36, 14, 36, 0); servers(P, x+12, y, 2, 58)
    for a, b in ((504, 546), (1504, 1546)): P.rect(a, y-36, b-a, 36, 0); P.rect(a, y, b-a, 6, 'reinforced-concrete')
    P.rect(974, G, 100, y-G, 0); B.rect(974, G, 100, y-G, 'steel-plate'); [P.rect(974 if k % 2 else 1030, yy, 44, 5, GRATE) for k, yy in enumerate(range(G+30, y-20, 32))]; P.rect(944, y-36, 162, 36, 0).rect(944, y, 162, 8, 'reinforced-concrete'); P.rect(930, y-36, 14, 36, 0).rect(1106, y-36, 14, 36, 0)
    # ---- the atrium: a glass drum with the ring and the great sphere in it
    cx = 1024; top = 150
    B.rect(cx-190, top+60, 380, G-top-60, 'nutrient-vein').rect(cx-190, top+60, 380, G-top-60, 'glass-block') if False else B.rect(cx-190, top+60, 380, G-top-60, 'wrought-iron'); [B.rect(q, top+60, 3, G-top-60, TRIM) for q in range(cx-190, cx+190, 38)]; [B.rect(cx-190, yy, 380, 3, TRIM) for yy in range(top+80, G, 62)]
    for q in (cx-204, cx+190): P.rect(q, top+40, 14, G-top-40, WHITE); [P.rect(q, G-10-k*124-46, 14, 46, 0) for k in range(8)]
    P.poly([(cx-220, top+44), (cx-150, top-8), (cx+150, top-8), (cx+220, top+44)], WHITE).poly([(cx-190, top+34), (cx-140, top+2), (cx+140, top+2), (cx+190, top+34)], 0); P.rect(cx-190, top+34, 380, 5, GB); P.rect(cx-3, top-90, 7, 84, WHITE); beacon(D, cx, top-90)
    # the sphere, hung from the roof on four rods
    ox, oy, r = cx, 470, 104; [P.line([(ox+s*150, top+2+8), (ox+s*78, oy-88)], 'steel-pipe', 4) for s in (-1, 1)]; P.rect(ox-3, top+38, 7, oy-r-top-50, 'steel-pipe'); P.ell(ox, oy, r+20, r+20, MATTE, inner=.93).ell(ox, oy, r, r, WHITE).ell(ox, oy, r-7, r-7, 'inhibitor-cell').ell(ox, oy, r-16, r-16, 0).ell(ox, oy, r-16, r-16, GB, inner=.95); P.ell(ox, oy+34, 52, 34, 'grey-goo'); D.ell(ox, oy, r+5, r+5, MAG, inner=.985).ell(ox, oy, r+13, r+13, CY, inner=.985); [P.rect(ox+s*(r+8)-10, oy-5, 20, 10, 'brass-panel') for s in (-1, 1)]
    stair_hall(m, cx-75, G, 540, 150)
    # ---- west wing: test ranges, stepped back as they rise. ---- east wing: clean rooms and servers
    fl = 124; tests = (s_mesh, s_gel, s_repair, s_swell, s_branch, s_foam, s_pulse, s_shatter); tag = ('MM-1', 'MG-4', 'RG-2', 'SB-7', 'BR', 'RF', 'PC', 'SP'); j = 0
    for k in range(7):
        yy = G-k*fl; w = 620-k*62; x = cx-204-w; P.rect(x-12, yy-fl, w+12, 10, WHITE); D.rect(x-12, yy-fl+10, w+12, 1, CY); P.rect(x-12, yy-fl+10, 8, fl-10-(36 if k == 0 else 0), GB); B.rect(x-4, yy-fl+10, w+4, fl-10, 'heat-shield-tile' if False else 'painted-steel'); q = x+14
        if k == 0: drop_rig(m, x+30, G, 108, 90) if False else None; arm(m, x+70, G, 90, 92, 'lead-sheet'); arm(m, x+250, G, 90, 92, 'memory-mesh'); servers(P, x+410, G, 4, 62); [lampstrip(D, a, yy-fl+10, 44) for a in range(x+30, x+w-60, 130)]; P.rect(x+w-110, G-8, 60, 8, 'load-cell'); continue
        while q+128 < cx-216: cell(m, q, yy, tests[j % 8], 116, 96, (CY, MAG, CY, AM, CY, MAG, CY, AM)[j % 8], tag[j % 8]); [P.rect(z, yy-32, 7, 32, 0) for z in (q-5, q+112)]; q += 140; j += 1
        P.rect(cx-260, yy-fl, 44, 10, 0) if k < 6 else None; P.rect(cx-262, yy-34, 30, 4, GRATE).rect(cx-240, yy-66, 26, 4, GRATE).rect(cx-262, yy-96, 28, 4, GRATE)
    for k in range(6):
        yy = G-k*fl; w = 640-k*30; x = cx+204; P.rect(x, yy-fl, w+12, 10, WHITE); D.rect(x, yy-fl+10, w+12, 1, MAG if k % 2 else CY); P.rect(x+w+4, yy-fl+10, 8, fl-10, GB); B.rect(x, yy-fl+10, w+4, fl-10, 'ceramic-tile')
        clean_room(m, x+58, yy, 260, 114, k+3); clean_room(m, x+330, yy, w-346, 114, k+13) if w-346 > 200 else servers(P, x+340, yy, 5, 66)
        P.rect(x+6, yy-fl, 44, 10, 0) if k < 5 else None; P.rect(x+18, yy-34, 30, 4, GRATE).rect(x, yy-66, 26, 4, GRATE).rect(x+18, yy-96, 28, 4, GRATE)
    # the drop tower stands free on the west lawn, the prototype arch on the roof of the east wing
    drop_rig(m, 70, G, 420, 110); D.text(74, G-460, 'DROP', AM, 4)
    lattice(P, 1300, G-6*fl, 1420, G-6*fl-150, 16, 'memory-mesh', 2, 4); lattice(P, 1420, G-6*fl-150, 1560, G-6*fl, 16, 'memory-mesh', 2, 4)
    D.text(1300, G-6*fl-206, 'SMART MATERIALS', CY, 3)
    backing(m, G+6)
    m.view = [820, G-250, 480, 270]; pilot(m, 878, G-12)
    m.step('Up the glass stairs', cx-60, G-560, 130, 60, 'They break. Be quick.'); m.step('The ranges', 640, G-4*fl-60, 100, 60, 'Eight materials, eight tempers.'); m.step('Eye level', cx-30, oy-r-70, 60, 50, 'Do not break the ring.'); m.step('Clean rooms', 1400, G-3*fl-50, 120, 50, 'Not for long.'); m.step('The vaults', 940, y-50, 170, 50, 'Four things nobody should let out.')
    return m
