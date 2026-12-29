"""THE ARSENAL: a techno-weapons laboratory and the plant that builds what it dreams up. Elements first; the world is put
together only from what has been seen lit and kept. Fantasy machines: coils, beams, foundry and rockets, for a pixel game."""
from kit import *
HOT, IRON, COIL, POW = 'neon-amber', 'steel-plate', 'copper', 'gunpowder'
def rail_gun(m, x, y, w=520, tilt=0):
    """a rail cannon on its test bed: two long rails, coils along them, a glowing breech, a recoil sledge"""
    p, d = m.P, m.D; [p.poly([(x+q, y), (x+q+46, y), (x+q+36, y-44), (x+q+10, y-44)], MATTE) for q in (60, 220, 370)]; p.rect(x+30, y-52, w-60, 9, BAND)
    p.rect(x+90, y-84, w-90, 9, IRON).rect(x+90, y-65, w-90, 9, IRON); [p.rect(q, y-90, 15, 40, COIL).rect(q+3, y-93, 9, 46, 'bronze') for q in range(x+120, x+w-30, 46)]; [d.rect(q+20, y-74, 20, 8, CY) for q in range(x+120, x+w-60, 46)]
    p.rect(x+20, y-98, 84, 56, 'painted-steel').rect(x+26, y-92, 60, 30, 0).rect(x+12, y-88, 9, 36, 'brass-panel'); d.rect(x+26, y-92, 60, 30, 'dark-glass').ell(x+56, y-77, 11, 11, CY).ell(x+56, y-77, 6, 6, LED); p.rect(x+w-6, y-92, 10, 44, 'hazard-stripe'); return m
def coil_tower(m, x, y, h=300, w=120):
    """a discharge tower: a fat primary, a tall secondary, a torus on top, arcs frozen on their way down"""
    p, d = m.P, m.D; cx = x+w//2; p.rect(x, y-16, w, 16, 'reinforced-concrete'); [p.rect(x+8, y-24-k*9, w-16, 6, COIL) for k in range(6)]; p.rect(cx-13, y-h+40, 26, h-56, 'ceramic-tile'); [p.rect(cx-16, yy, 32, 3, 'copper') for yy in range(y-h+46, y-76, 7)]; p.ell(cx, y-h+26, 58, 18, 'aluminium-panel').ell(cx, y-h+26, 40, 8, MATTE); p.rect(cx-4, y-h-10, 8, 20, 'brass-panel')
    for s, dx, dy in ((1, 54, 150), (-1, 58, 118), (1, 38, 210)): pts = [(cx+s*56, y-h+30)]; r = rng(int(dx+dy)); [pts.append((cx+s*(56+dx*k/7*.7)+int(r.integers(-9, 10)), y-h+30+dy*k/7)) for k in range(1, 8)]; d.line(pts, LED, 1).line([(a+1, b) for a, b in pts], VIO, 1)
    return m
def laser_bench(m, x, y, w=300):
    """a beam line on an optical table: a tube, three mirrors, a prism, a scorched target"""
    p, d = m.P, m.D; p.rect(x, y-34, w, 10, IRON); [p.rect(q, y-24, 10, 24, MATTE) for q in (x+12, x+w//2-5, x+w-22)]; p.rect(x+10, y-62, 92, 28, 'painted-steel').rect(x+16, y-54, 78, 12, 0).rect(x+102, y-52, 8, 8, 'brass-panel'); d.rect(x+16, y-54, 78, 12, MAG).rect(x+110, y-49, 78, 2, MAG); p.poly([(x+188, y-34), (x+212, y-34), (x+200, y-60)], GB_)
    d.line([(x+202, y-48), (x+w-20, y-72)], CY, 1).line([(x+202, y-48), (x+w-20, y-56)], AM, 1).line([(x+202, y-48), (x+w-20, y-40)], MAG, 1); p.rect(x+w-20, y-84, 8, 50, 'firebrick').rect(x+w-12, y-84, 4, 50, 'fire-char'); return m
GB_ = 'glass-block'
def cupola(m, x, y, w=130, h=230):
    """the foundry furnace: brick over steel, a belly of molten metal, a tap hole over a channel"""
    p, d = m.P, m.D; p.rect(x, y-h, w, h-24, 'rusted-steel').poly([(x, y-h), (x+w, y-h), (x+w-30, y-h-40), (x+30, y-h-40)], 'rusted-steel').rect(x+38, y-h-74, w-76, 40, 'red-brick'); [p.rect(q, y-24, 14, 24, 'reinforced-concrete') for q in (x+4, x+w-18)]; p.rect(x+8, y-h+4, w-16, h-36, 'firebrick').rect(x+20, y-h+14, w-40, h-58, 0).rect(x+20, y-110, w-40, 66, 'lava')
    [p.rect(x-3, yy, w+6, 6, MATTE) for yy in ()]; [d.rect(x-3, yy, w+6, 5, MATTE) for yy in (y-h+30, y-h+90, y-60)]; d.rect(x+w//2-12, y-h+40, 24, 24, HOT); p.rect(x+w, y-52, 60, 6, 'firebrick').rect(x+w, y-60, 4, 8, 'firebrick').rect(x+w+56, y-62, 4, 16, 'firebrick'); return m
def ladle(m, x, y, drop=90):
    """a crane ladle of melt on its hooks; y is the rail it hangs from"""
    p = m.P; p.rect(x+4, y, 72, 10, OXIDE); [p.rect(q, y+10, 2, drop, 'wrought-iron') for q in (x+12, x+66)]; b = y+drop+10; p.rect(x+6, b, 68, 5, MATTE).poly([(x+4, b+4), (x+76, b+4), (x+66, b+62), (x+14, b+62)], 'rusted-steel').poly([(x+10, b+4), (x+70, b+4), (x+61, b+57), (x+19, b+57)], 'firebrick').poly([(x+16, b+12), (x+64, b+12), (x+57, b+52), (x+23, b+52)], 'lava'); return m
def assembly(m, x, y, w=460, seed=3):
    """the line: a roller conveyor carrying casings under two gantry arms"""
    p, d, r = m.P, m.D, rng(seed); p.rect(x, y-28, w, 5, IRON); [p.ell(q, y-20, 4, 4, 'zinc-sheet') for q in range(x+8, x+w-4, 12)]; p.rect(x, y-15, w, 4, MATTE); [p.rect(q, y-11, 6, 11, MATTE) for q in range(x+6, x+w-6, 74)]
    for k, q in enumerate(range(x+16, x+w-60, 66)): c = ('painted-steel', OXIDE, BAND)[k % 3]; p.rect(q, y-50, 44, 22, c).poly([(q+44, y-50), (q+58, y-39), (q+44, y-28)], 'brass-panel').rect(q+4, y-46, 34, 14, (POW, 'steel-plate', 'copper')[k % 3]); d.rect(q+12, y-50, 4, 22, HOT)
    ibeam(p, x-6, y-124, w+12, 10, BAND, MATTE); [p.rect(q, y-124, 7, 124, BAND) for q in (x-6, x+w-1)]
    for q in (x+90, x+290): p.rect(q, y-114, 30, 12, OXIDE).rect(q+12, y-102, 7, 22, 'zinc-sheet').line([(q+15, y-80), (q+4, y-60)], 'zinc-sheet', 4).line([(q+15, y-80), (q+28, y-60)], 'zinc-sheet', 4); d.rect(q+14, y-58, 3, 6, LED)
    return m
def silo_rocket(m, x, y, h=300, w=84):
    """a rocket in its silo: a finned body on a flame bucket, gantry ledges either side"""
    p, b, d = m.P, m.B, m.D; cx = x+w//2; b.rect(x-20, y-h, w+40, h, 'steel-plate'); p.rect(cx-34, y-14, 68, 14, 'reinforced-concrete').poly([(cx-12, y-14), (cx+12, y-14), (cx+20, y-30), (cx-20, y-30)], MATTE); t = y-h+70; p.rect(cx-21, t, 42, h-100, 'aluminium-panel').poly([(cx-21, t), (cx+21, t), (cx+8, t-44), (cx, t-54), (cx-8, t-44)], OXIDE); p.rect(cx-17, t+8, 34, 60, 'steel-plate').rect(cx-17, t+74, 34, h-184, 'rocket' if False else 'oil'); [p.poly([(cx+s*21, y-34), (cx+s*42, y-24), (cx+s*42, y-60), (cx+s*21, y-96)], OXIDE) for s in (-1, 1)]; [d.rect(cx-21, yy, 42, 5, 'hazard-stripe') for yy in (t+68, t+124)]
    d.text(cx-5, t+20, '9', HOT, 3); [p.rect(cx-62 if k % 2 else cx+30, yy, 32, 4, GRATE) for k, yy in enumerate(range(y-60, y-h+30, -34))]; return m
def magazine(m, x, y, w=240, h=96):
    """the magazine: racked shells, powder kegs, a blast wall that is not thick enough"""
    p, d = m.P, m.D; [p.rect(x, y-k*30-4, w-70, 4, 'oak-timber') for k in range(3)]; [p.rect(q, y-88, 4, 88, 'oak-timber') for q in (x, x+(w-74)//2, x+w-74)]
    for k in range(3):
        for q in range(x+8, x+w-92, 17):
            if abs(q-x-(w-74)//2) > 13: yy = y-k*30-4; p.rect(q, yy-17, 11, 17, 'brass-panel').poly([(q, yy-17), (q+11, yy-17), (q+6, yy-25)], OXIDE).rect(q+3, yy-14, 5, 11, POW)
    [p.rect(x+w-62+i*22+j*11, y-22-j*22, 20, 22, 'walnut-panel').rect(x+w-58+i*22+j*11, y-19-j*22, 12, 17, POW) for j in range(2) for i in range(2-j)]; placard(d, x+w-34, y-72, LR, s=25); return m
from chemworks import placard, scaffold, bay, control
def shield(m, x, y, r_=70):
    """a field projector: three nested rings of light round a crystal, on a ring of emitters"""
    p, d = m.P, m.D; cx = x+r_; p.rect(cx-r_, y-14, 2*r_, 14, IRON); [p.rect(q, y-26, 10, 12, COIL) for q in range(cx-r_+6, cx+r_-12, 24)]; p.poly([(cx-9, y-44), (cx+9, y-44), (cx+14, y-64), (cx, y-92), (cx-14, y-64)], 'quartz-crystal').rect(cx-5, y-44, 10, 18, 'brass-panel'); [d.line(arch(cx, y-16, k, k*1.25, 180, 360, 60), c, 1) for k, c in ((r_, CY), (r_-9, VIO), (r_-22, CY))]; return m
SHEETS = [('arsenal-a', 'Arsenal 1', [('Rail cannon', rail_gun, 40, 160, 520, 110), ('Discharge tower', coil_tower, 640, 340, 120, 325), ('Rocket silo', silo_rocket, 860, 340, 84, 320), ('Beam line', laser_bench, 40, 330, 300, 95), ('Field projector', shield, 400, 330, 140, 110), ('Furnace', cupola, 60, 700, 200, 310), ('Assembly line', assembly, 320, 520, 460, 135), ('Magazine', magazine, 320, 700, 240, 100), ('Ladle', ladle, 620, 560, 80, 180, True), ('Control room', control, 740, 700, 230, 108)])]
W, H, G = 2560, 1408, 1010
def draw():
    """a mountain with a factory inside it. Left: the foundry, melt on hooks over the moulds. Middle: the assembly hall and the
    magazine under it. Right: the laboratory tower with its discharge towers on the roof, the rail range across the top of the
    ridge, and three rockets standing in the rock. foundry > line > lab tower > the ridge > down a silo"""
    from overhang import city
    m = Map('arsenal', 'The Arsenal', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. Fly the lander with W, A and D; Ride has a runner too. Turn Breakable on and click to blast. The magazine is under the assembly line. Whose idea was that?'; m.fog, m.par = .32, .35; m.lighting = dict(ambient=.48)
    sky(F, 0, 900, ('obsidian', 'wrought-iron', 'inhibitor-cell' if False else 'blue-conifer', 'mangrove-tree', 'broad-oak', 'giant-redwood'), 23, 24); r = rng(5)
    for k, (c, hh) in enumerate((('basalt-columns', 420), (SOOT, 300))):          # far ranges
        for x in range(0, W, 2): F.rect(x, int(860-hh*(.55+.28*np.sin(x*.0023+k*2)+.12*np.sin(x*.0071+k)+.05*np.sin(x*.023))), 2, 700, c)
    # ---- the ridge
    ridge = lambda x: int(np.interp(x, [0, 180, 420, 760, 1050, 1480, 1700, 1980, 2300, 2560], [760, 640, 470, 400, 372, 380, 520, 560, 610, 700])+9*np.sin(x*.021)+5*np.sin(x*.057))
    for x in range(W): h = ridge(x); P.rect(x, h, 1, H-h, 'basalt-columns'); P.rect(x, h, 1, 4+int(3*np.sin(x*.05)**2), 'packed-snow' if h < 440 else 'cobblestone')
    strata(P, 470, H, 31, 'basalt-columns', 'granite-block', .4); veins(P, 32, 26, (60, 560, W-120, H-640), 'basalt-columns', 'copper', 6) if False else None; P.rect(0, H-24, W, 24, DEEP).rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP).rect(0, 0, W, 6, DEEP)
    def hall(x, y, w, h, back, lining='reinforced-concrete', t=14): P.rect(x-t, y-h-t, w+2*t, h+2*t, lining).rect(x, y-h, w, h, 0); B.rect(x-30, y-h-30, w+60, h+60, back)
    # ---- the foundry: a tall cavern, two furnaces, ladles on a rail, moulds in the floor
    x, y, w, h = 70, G, 720, 330; hall(x, y, w, h, KILN); cupola(m, x+24, y, 130, 210); cupola(m, x+250, y, 118, 180); ibeam(P, x, y-h+20, w, 12, BAND, MATTE); [P.rect(q, y-h, 8, 20, BAND) for q in range(x+40, x+w, 130)]; [ladle(m, q, y-h+32, dr) for q, dr in ((x+170, 40), (x+430, 96), (x+570, 60))]
    [P.rect(q, y-26, 62, 26, 'firebrick').rect(q+6, y-24, 50, 18, 0).rect(q+6, y-16, 50, 10, c) for q, c in ((x+410, 'steel-plate'), (x+490, 'lava'), (x+570, 'steel-plate'), (x+640, 'lava'))]; [lampstrip(D, q, y-h, 44, 'neon-amber') for q in range(x+60, x+w-60, 150)]; [B.rect(q, y-h, 16, h, SOOT) for q in range(x+90, x+w, 150)]
    P.poly([(x+88, y-h-10), (x+128, y-h-10), (x+128, ridge(x+100)-40), (x+88, ridge(x+100)-40)], 'red-brick').rect(x+94, ridge(x+100)-40, 28, y-h-ridge(x+100)+42, 0)
    # ---- the assembly hall, and the magazine directly under it
    x2, w2, h2 = 850, 620, 200; hall(x2, G, w2, h2, 'painted-steel'); assembly(m, x2+60, G, 500, 4); [lampstrip(D, q, G-h2, 50) for q in range(x2+40, x2+w2-60, 110)]; P.rect(x2+14, G-60, 40, 5, GRATE); [B.rect(q, G-h2, 12, h2, MATTE) for q in range(x2+40, x2+w2, 100)]
    x3, y3, w3, h3 = 850, G+210, 620, 124; hall(x3, y3, w3, h3, 'industrial-brick', 'reinforced-concrete', 16); magazine(m, x3+16, y3, 270); magazine(m, x3+330, y3, 270); [lampstrip(D, q, y3-h3, 34, 'neon-amber') for q in (x3+110, x3+290, x3+480)]
    # ---- the field and beam laboratories over the hall
    y4 = G-h2-50; hall(x2, y4, 300, 130, 'ceramic-tile'); laser_bench(m, x2+10, y4, 282); hall(x2+330, y4, 290, 130, 'ceramic-tile'); shield(m, x2+350, y4, 62); shield(m, x2+490, y4, 52); [lampstrip(D, q, y4-130, 44) for q in (x2+40, x2+200, x2+380, x2+540)]
    # ---- the laboratory tower through the crest, discharge towers on its roof
    x5, w5 = 1530, 300; fl = 124; n = 6; P.rect(x5-12, G-n*fl-10, w5+24, n*fl+24, 'reinforced-concrete')
    for k in range(n):
        yy = G-k*fl; P.rect(x5, yy-fl+10, w5, fl-10, 0); B.rect(x5-24, yy-fl-10, w5+48, fl+30, ('painted-steel', 'ceramic-tile')[k % 2]); q = x5+(20 if k % 2 else w5-64); P.rect(q, yy-fl, 44, 10, 0) if k < n-1 else P.rect(q, yy-fl, 44, 10, 0); P.rect(q-(-46 if k % 2 else 32), yy-34, 32, 4, GRATE).rect(q, yy-66, 28, 4, GRATE).rect(q-(-46 if k % 2 else 32), yy-96, 32, 4, GRATE); P.rect(x5+w5, yy-70, 12, 36, 'glass-block') if yy-70 < ridge(x5+w5) else None
        if k in (0, 3): servers(P, x5+(110 if k % 2 else 20), yy, 5, 64)
        if k in (1, 4): laser_bench(m, x5+(6 if k == 4 else 88), yy, 200)
        if k in (2, 5): [desk(P, q2, yy, 58, q2) for q2 in ((x5+20, x5+100) if k == 2 else (x5+120, x5+200))]; screen(D, x5+w5//2-40, yy-92, 88, 40, k)
        lampstrip(D, x5+w5//2-24, yy-fl+10, 48, (LED, CY, LED, MAG, LED, CY)[k])
    top = G-n*fl-10; coil_tower(m, x5+6, top, 200, 110); coil_tower(m, x5+170, top, 170, 110); D.text(x5+34, top+26, 'ARSENAL', LR, 5) if False else None
    # ---- the rail range along the crest, aimed at the far wall
    yr = ridge(900)-2; P.rect(640, yr, 800, 20, 'reinforced-concrete'); P.rect(640, yr-3, 800, 3, 'asphalt'); a = P.a[yr-110:yr-3, 640:1440]; a[np.isin(a & 255, [ID['basalt-columns']&255, ID['packed-snow']&255, ID['granite-block']&255, ID['cobblestone']&255])] = 0; rail_gun(m, 690, yr-3, 560); P.rect(1376, yr-128, 40, 125, 'reinforced-concrete').rect(1372, yr-120, 6, 110, 'firebrick'); control(m, 0, 0, 0, 0) if False else None
    # ---- three rockets in the rock, joined by a gallery
    for k, x in enumerate((1950, 2130, 2310)): yb = G+190; hh = yb-ridge(x+60); hall(x, yb, 124, hh-34, 'steel-plate'); silo_rocket(m, x+20, yb, min(hh-40, 420), 84); P.rect(x-14, yb-hh+6, 152, 28, 0).rect(x-22, ridge(x+60)-6, 74, 16, 'hazard-stripe').rect(x+72, ridge(x+60)-6, 74, 16, 'hazard-stripe').rect(x+46, ridge(x+60)-24, 32, 60, 0); lampstrip(D, x+46, yb-60, 30, LR)
    yg = G+190; [(P.rect(a, yg-46, b-a, 46, 0), B.rect(a-10, yg-70, b-a+20, 100, 'concrete'), P.rect(a, yg, b-a, 8, 'reinforced-concrete'), lampstrip(D, (a+b)//2-10, yg-46, 20, 'neon-amber')) for a, b in ((2070, 2134), (2250, 2314))]
    # ---- ways through: foundry > hall > tower > silos, and down to the magazine
    for a, b, yy in ((x+w if False else 786, 854, G), (1466, 1534, G)): P.rect(a, yy-50, b-a, 50, 0); B.rect(a-10, yy-80, b-a+20, 110, 'concrete'); P.rect(a, yy, b-a, 10, 'reinforced-concrete')
    P.rect(1828, G-50, 60, 50, 0).rect(1840, G-50, 48, yg-G+50, 0).rect(1840, yg-46, 116, 46, 0); B.rect(1810, G-80, 170, yg-G+110, 'concrete'); P.rect(1828, G, 12, 10, 'reinforced-concrete'); [P.rect(1840 if k % 2 else 1866, yy, 22, 4, GRATE) for k, yy in enumerate(range(G+20, yg-20, 30))]
    P.rect(1410, G, 48, y3-h3-G+2, 0); B.rect(1390, G-10, 90, 120, 'concrete'); [P.rect(1410 if k % 2 else 1434, yy, 24, 4, GRATE) for k, yy in enumerate(range(G+22, y3-20, 30))]
    [P.rect(q, y4, 46, G-h2-y4+2, 0) for q in (x2+20, x2+560)]; P.rect(x2+300, y4-46, 30, 46, 0); [P.rect(q, yy, 26, 4, GRATE) for q, yy in ((x2+20, G-38), (x2+44, G-70), (x2+20, G-102), (x2+44, G-134), (x2+20, G-166), (x2+560, G-150), (x2+584, G-180))]
    backing(m, lambda x: ridge(x)+10, 'basalt-columns')
    m.view = [90, G-250, 480, 270]; pilot(m, 230, G-12)
    m.step('Along the foundry', 640, G-60, 90, 60, 'Keep out from under the ladles.'); m.step('The line', 1330, G-60, 90, 60, 'Everything on it is live.'); m.step('Up the tower', x5+90, G-5*fl-50, 120, 50, 'Six floors.'); m.step('The range', 1260, yr-60, 90, 56, 'Out over the ridge.'); m.step('Number nine', 2140, yg-50, 100, 50, 'Down the last silo.')
    return m
