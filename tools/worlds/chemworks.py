"""THE CHEMICAL WORKS. Elements first; the world is put together only from what has been seen lit and kept."""
from kit import *
GAS, VAP, ACID, OIL, SLUDGE, BRINE = 'fuel-gas', 'flammable-vapour', 'acid', 'oil', 'toxic-sludge', 'brine'
def placard(d, x, y, m=AM, mark='obsidian', s=13):
    """a warning diamond that still reads across a room"""
    h = s//2; d.poly([(x, y-h), (x+h, y), (x, y+h), (x-h, y)], m); d.rect(x-1, y-3, 2, 4, mark).rect(x-1, y+2, 2, 1, mark)
def sphere(m, x, y, w=170, gas=GAS, name='GAS'):
    """a pressure sphere on six legs: thin steel round a great deal of gas"""
    p, d = m.P, m.D; r = w/2; cx, cy = x+r, y-r-34; p.ell(cx, cy, r, r, EDGE); p.ell(cx, cy, r-6, r-6, gas)
    for q in range(6): a = x+14+q*(w-34)//5; top = cy+(r*r-(a+3-cx)**2)**.5-3; p.rect(a, top, 7, y-top, MATTE)
    p.line([(x+16, y-4), (x+w//2, y-44)], MATTE, 3).line([(x+w-16, y-4), (x+w//2, y-44)], MATTE, 3); p.rect(cx-9, cy-r-9, 18, 10, 'brass-panel').rect(cx-3, cy-r-20, 6, 12, 'copper-pipe'); d.rect(x+5, cy-1, w-10, 2, MATTE); [d.line(arch(cx, cy, k*r, r-3, 180, 360, 60), MATTE, 1) or d.line(arch(cx, cy, k*r, r-3, 0, 180, 60), MATTE, 1) for k in (.4, .8)]
    d.text(cx-len(name)*9+2, cy-26, name, AM, 3); placard(d, cx, cy+28, AM, s=21); return m
def vessel(m, x, y, w=96, h=210, fluid=ACID, tint=AM, full=.7):
    """a lined storage tank with a sight glass, ladder and bund wall"""
    p, d = m.P, m.D; p.rect(x-22, y-26, 6, 26, 'reinforced-concrete').rect(x+w+16, y-26, 6, 26, 'reinforced-concrete'); p.rect(x, y-h, w, h, EDGE).ell(x+w/2, y-h, w/2, 16, EDGE); p.rect(x+6, y-h+2, w-12, h-8, 'glazed-lining'); lv = int((h-14)*full); p.a[y-h+4:y-9, x+9:x+w-9] = 0; p.rect(x+9, y-9-lv, w-18, lv, fluid)
    [d.rect(x-2, y-h+k, w+4, 3, MATTE) for k in range(14, h-10, 44)]; d.rect(x+w-24, y-h+18, 8, h-40, 'dark-glass').rect(x+w-23, y-9-lv, 6, max(1, lv-22), fluid); [d.rect(x+w-16, yy, 4, 1, 'led-white') for yy in range(y-h+22, y-30, 14)]
    ladder(d, x+10, y-h-14, h+14); placard(d, x+w//2-4, y-h//2, tint, s=25); p.rect(x+w//2-5, y-h-24, 10, 12, 'brass-panel'); return m
def column_still(m, x, y, h=430, w=46):
    """a distillation column: trays inside, platforms outside, a condenser drum at the top"""
    p, d = m.P, m.D; p.rect(x-10, y-14, w+20, 14, 'reinforced-concrete').rect(x, y-h, w, h-14, EDGE).ell(x+w/2, y-h, w/2, 12, EDGE); p.a[y-h+4:y-20, x+5:x+w-5] = 0
    for k, yy in enumerate(range(y-24, y-h+16, -24)): p.rect(x+5 if k % 2 else x+15, yy, w-20, 3, 'copper'); p.rect(x+6 if k % 2 else x+16, yy-4, w-22, 4, (OIL, OIL, BRINE)[k % 3])
    for k, yy in enumerate(range(y-90, y-h+20, -88)): a = x-34 if k % 2 else x+w; p.rect(a, yy, 34, 4, GRATE); p.line([(a if k % 2 else a+33, yy+3), (x if k % 2 else x+w-1, yy+26)], MATTE, 3); rail(d, a, yy, 34, AM)
    p.rect(x+w, y-h+18, 34, 8, 'copper-pipe').rect(x+w+26, y-h+18, 8, 40, 'copper-pipe'); p.rect(x+w+4, y-h+58, 60, 30, 'copper').rect(x+w+9, y-h+63, 50, 20, OIL); p.line([(x+w-1, y-h+124), (x+w+34, y-h+88)], MATTE, 4); d.rect(x+w//2-1, y-h+10, 2, h-34, MATTE); beacon(d, x+w//2, y-h-12); return m
def reactor_vessel(m, x, y, w=130, h=170, fluid='nano-feed', hot=True):
    """a stirred reactor hung in a frame, with a jacket that keeps it cold"""
    p, d = m.P, m.D; [p.rect(q, y-h, 9, h, OXIDE) for q in (x, x+w-9)]; ibeam(p, x-8, y-h+26, w+16, 10, OXIDE, MATTE); cx = x+w//2; a = 38
    p.rect(cx-a, y-h+12, 2*a, h-70, EDGE).ell(cx, y-h+12, a, 18, EDGE).ell(cx, y-58, a, 26, EDGE); p.rect(cx-a+4, y-h+14, 2*a-8, h-72, 'salt').ell(cx, y-58, a-4, 22, 'salt'); p.rect(cx-a+8, y-h+12, 2*a-16, h-70, EDGE).ell(cx, y-58, a-8, 18, EDGE) if False else None
    p.rect(cx-a+9, y-h+14, 2*a-18, h-72, 'glazed-lining').ell(cx, y-58, a-9, 17, 'glazed-lining'); p.rect(cx-a+12, y-h+16, 2*a-24, h-74, 0).ell(cx, y-58, a-12, 14, 0); p.rect(cx-a+12, y-h+44, 2*a-24, h-102, fluid).ell(cx, y-58, a-12, 14, fluid)
    p.rect(cx-1, y-h-22, 3, h-46, 'steel-pipe').rect(cx-16, y-72, 33, 3, 'steel-pipe').rect(cx-13, y-104, 27, 3, 'steel-pipe'); p.rect(cx-14, y-h-34, 28, 18, 'brass-panel'); p.rect(cx-5, y-36, 10, 20, 'copper-pipe'); valve(p, cx, y-20); d.rect(cx-a-2, y-h//2-8, 2*a+4, 3, LR if hot else CY); placard(d, cx, y-h//2-26, LR if hot else CY, s=21); return m
def pipe_rack(m, x, y, w=330, h=92, n=4):
    """bents carrying four services on two decks"""
    p = m.P; kinds = ('copper-pipe', 'steel-pipe', 'verdigris-copper', 'copper'); [p.rect(q, y-h, 8, h, OXIDE) for q in range(x, x+w-7, (w-8)//3)]; [ibeam(p, x-6, yy, w+12, 7, OXIDE, MATTE) for yy in (y-h, y-h+40)]
    for k in range(n): yy = y-h-9-(k % 2)*13 if k < 2 else y-h+31-(k % 2)*13; pipe(p, [(x-6, yy), (x+w+6, yy)], kinds[k], 8, 'aluminium-panel' if k % 2 else 'brass-panel', 'bronze')
    valve(p, x+96, y-h-9); valve(p, x+230, y-h+31, CY); return m
def fume_lab(m, x, y, w=300, h=112, seed=4):
    """a wet lab: two hoods, benches of glassware, a shelf of reagents, a shower"""
    p, b, d, r = m.P, m.B, m.D, rng(seed); b.rect(x, y-h, w, h, 'ceramic-tile').rect(x, y-46, w, 2, 'zinc-sheet'); p.rect(x, y-h-8, w, 8, 'reinforced-concrete'); lampstrip(d, x+30, y-h, 60); lampstrip(d, x+190, y-h, 60)
    for q in (x+12, x+112): p.rect(q, y-h+14, 78, 5, EDGE).rect(q, y-h+14, 4, 70, EDGE).rect(q+74, y-h+14, 4, 70, EDGE).rect(q+30, y-h, 18, 14, 'zinc-sheet'); d.rect(q+4, y-h+19, 70, 34, 'dark-glass').rect(q+4, y-h+19, 70, 2, LED); p.rect(q, y-30, 78, 5, 'slate').rect(q+3, y-25, 72, 25, 'painted-steel')
    for q, f in ((x+22, 'nano-feed'), (x+44, BRINE), (x+64, 'nano-feed'), (x+122, 'crystal-solution'), (x+146, 'nano-feed'), (x+168, SLUDGE)): flask(p, q, y-30, f)
    p.rect(x+206, y-30, 84, 5, 'slate').rect(x+210, y-25, 6, 25, MATTE).rect(x+280, y-25, 6, 25, MATTE); screen(d, x+216, y-58, 30, 20, 3); [p.rect(x+206, yy, 84, 3, 'oak-timber') for yy in (y-84, y-66)]; [p.rect(q, yy-10, 6, 10, ('stained-glass', 'dark-glass', 'frosted-glass', 'dark-glass@glass-amber')[int(r.integers(4))]) for yy in (y-84, y-66) for q in range(x+209, x+286, 9)]; return m
def flask(p, x, y, fluid, s=14):
    """a glass vessel standing on row y"""
    p.poly([(x, y), (x+s, y), (x+s//2+2, y-s), (x+s//2+2, y-s-5), (x+s//2-2, y-s-5), (x+s//2-2, y-s)], 'chemical-glass'); p.poly([(x+2, y-2), (x+s-2, y-2), (x+s-5, y-s//2-1), (x+5, y-s//2-1)], fluid)
def cryo_farm(m, x, y, n=5, h=120):
    """liquid gas bottles in a caged bay"""
    p, d = m.P, m.D
    for k in range(n): q = x+8+k*34; p.rect(q, y-h, 26, h, 'aluminium-panel').ell(q+13, y-h, 13, 9, 'aluminium-panel').rect(q+4, y-h+4, 18, h-8, GAS); p.rect(q+10, y-h-14, 6, 8, 'brass-panel'); d.rect(q, y-h+20, 26, 7, (LR, CY, AM)[k % 3]).rect(q+2, y-12, 22, 3, 'frosted-glass')
    pipe(p, [(x, y-h-16), (x+n*34+8, y-h-16)], 'copper-pipe', 6, 'brass-panel', 'bronze'); d.rect(x, y-h+40, n*34+10, 1, 'chainlink'); return m
def flare(m, x, y, h=420):
    """the flare stack, guyed, always burning"""
    p, d = m.P, m.D; p.rect(x+16, y-h, 14, h, OXIDE); [p.rect(x+13, yy, 20, 4, MATTE) for yy in range(y-h+20, y, 60)]; [d.rect(x+16, yy, 14, 16, 'hazard-stripe') for yy in range(y-h+40, y-60, 120)]; p.rect(x+10, y-10, 26, 10, 'reinforced-concrete').rect(x+12, y-h-8, 22, 8, 'firebrick'); d.poly([(x+15, y-h-8), (x+31, y-h-8), (x+36, y-h-30), (x+24, y-h-62), (x+16, y-h-28)], 'neon-amber').poly([(x+19, y-h-8), (x+28, y-h-8), (x+27, y-h-34)], 'led-white'); return m
def control(m, x, y, w=230, h=96):
    """the control room: mimic wall, desks, blast window"""
    p, b, d = m.P, m.B, m.D; b.rect(x, y-h, w, h, 'painted-steel').rect(x, y-34, w, 34, SOOT); p.rect(x-8, y-h-10, w+16, 10, 'reinforced-concrete').rect(x-8, y-h, 8, h-40, 'reinforced-concrete').rect(x+w, y-h, 8, 24, 'reinforced-concrete').rect(x+w+2, y-h+24, 4, 34, 'glass-block').rect(x+w, y-38, 8, 38, 'reinforced-concrete')
    [screen(d, x+14+k*52, y-h+14, 44, 26, k+1, (CY, AM, 'phosphor-panel', LR)[k]) for k in range(4)]; lampstrip(d, x+90, y-h, 50); [d.line([(x+16, y-46), (x+60, y-46), (x+60, y-40), (x+150, y-40), (x+150, y-48), (x+210, y-48)], CY, 1)]; [desk(p, q, y, 58, q) for q in (x+18, x+92, x+160)]; return m
def drum_store(m, x, y, seed=3, n=9):
    """drums, two rows and a third where someone stopped caring"""
    p, r = m.P, rng(seed)
    for row in range(3):
        for k in range(n-row*2): q = x+k*21+row*21+(int(r.integers(0, 4)) if row else 0); yy = y-row*28; c = ('painted-steel', OXIDE, 'zinc-sheet', BAND)[int(r.integers(4))]; p.rect(q, yy-28, 19, 28, c).rect(q+3, yy-25, 13, 22, 'glazed-lining').rect(q+5, yy-23, 9, 18, (OIL, SLUDGE, ACID, GAS, OIL)[int(r.integers(5))]); [m.D.rect(q, yy-k, 19, 2, c).rect(q, yy-k, 19, 1, 'aluminium-panel') for k in (28, 19, 10)]
    return m
def scaffold(m, x, y, h, w=96, step=28, paint=OXIDE):
    """the way up: a stair tower of short landings, left and right by turns, each a jump from the last"""
    p, d = m.P, m.D; [p.rect(q, y-h, 5, h, paint) for q in (x, x+w-5)]; k = 0
    for yy in range(y-step, y-h, -step): a = x+5 if k % 2 else x+w-5-52; p.rect(a, yy, 52, 3, GRATE).rect(a, yy+3, 52, 2, MATTE); d.line([(x+2, yy), (x+w-3, yy+step)] if k % 2 else [(x+w-3, yy), (x+2, yy+step)], MATTE, 1); k += 1
    p.rect(x-4, y-h, w+8, 4, MATTE) if False else None; [d.rect(x+w//2-6, yy, 12, 2, LED) for yy in range(y-step*2+6, y-h, -step*3)]; return m
def bay(m, x, y, w=300, h=120, floors=3, braced=True):
    """open process steel: columns, girders and grated floors to stand machines on. Returns the floor rows"""
    p, d = m.P, m.D; n = max(1, round(w/150)); rows = [y-k*h for k in range(1, floors+1)]; cols = [x+k*(w-14)//n for k in range(n+1)]
    for q in cols: p.rect(q, y-h*floors, 14, h*floors, OXIDE).rect(q+5, y-h*floors, 4, h*floors, MATTE); p.rect(q-4, y-8, 22, 8, 'reinforced-concrete')
    for yy in rows: ibeam(p, x-10, yy, w+20, 14, OXIDE, MATTE, 30); p.rect(x-10, yy-2, w+20, 2, GRATE); rail(d, x-10, yy-2, w+20, AM)
    if braced: [m.B.line([(cols[k]+7, yy+h), (cols[k+1]+7, yy)], MATTE, 5) for j, yy in enumerate(rows) for k in range(n) if (j+k) % 2]
    return rows
def vat_line(m, x, y, n=4):
    """open pickling vats under a hoist rail"""
    p, d = m.P, m.D; ibeam(p, x-6, y-104, n*78+6, 9, BAND, MATTE); [p.rect(q, y-104, 6, 104, BAND) for q in (x-6, x+n*78-6)]
    for k in range(n): q = x+6+k*78; tank(p, q, y, 62, 40, (ACID, BRINE, SLUDGE, 'crystal-solution')[k % 4], 'lead-sheet', .8, 5); placard(d, q+31, y-18, (AM, CY, MAG, LR)[k % 4])
    p.rect(x+110, y-95, 1, 30, 'wrought-iron').rect(x+140, y-95, 1, 30, 'wrought-iron').rect(x+106, y-65, 40, 16, 'chainlink'); return m
SHEETS = [('chemworks-a', 'Chemical works 1', [('Distillation column', column_still, 60, 480, 110, 460), ('Pressure sphere', sphere, 240, 260, 170, 230), ('Lined tank, acid', vessel, 480, 260, 96, 240), ('Tank, sludge', lambda m, x, y: vessel(m, x, y, 74, 160, SLUDGE, MAG, .55), 640, 260, 74, 190), ('Reactor', reactor_vessel, 240, 480, 130, 205), ('Reactor, cold', lambda m, x, y: reactor_vessel(m, x, y, 130, 170, 'brine', False), 410, 480, 130, 205), ('Flare', flare, 940, 500, 46, 480), ('Cryogenic bottles', cryo_farm, 590, 480, 180, 145), ('Pipe rack', pipe_rack, 40, 740, 330, 125), ('Wet lab', fume_lab, 410, 740, 300, 122), ('Drum store', drum_store, 750, 740, 192, 90), ('Control room', control, 770, 620, 230, 108)]),
          ('chemworks-b', 'Chemical works 2', [('Stair tower', lambda m, x, y: scaffold(m, x, y, 320), 60, 400, 96, 330), ('Process steel', bay, 230, 400, 300, 380), ('Vat line', vat_line, 600, 400, 312, 110), ('Drum store', drum_store, 60, 600, 192, 90), ('Control room', control, 320, 600, 230, 108), ('Wet lab', fume_lab, 620, 600, 300, 122)])]
W, H, G = 2048, 1536, 1180
def draw():
    """a works that has grown for sixty years: spheres and tanks on the left over their catch pits, three columns through a steel
    process tower in the middle, the laboratory block on the right, one pipe bridge tying it all together and the drains beneath.
    tank farm > stair tower > process decks > pipe bridge > laboratory > down to the sump"""
    from overhang import dusk, city
    m = Map('chemworks', 'The Chemical Works', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. Fly the lander with W, A and D; Ride has a runner too. Turn Breakable on and click to blast. Every tank is full, every pipe is steel, and the flare is lit.'; m.fog, m.par = .34, .35; m.lighting = dict(ambient=.5)
    # ---- far: smog lit from below, other works on the horizon
    sky(F, 0, G+20, ('obsidian', 'wrought-iron', 'blue-conifer', 'mangrove-tree', 'broad-oak', 'giant-redwood'), 31); city(F, G-30, 71, 80, 330, 'basalt-columns', (34, 90), .06); city(F, G-4, 72, 40, 190, SOOT, (50, 130), .09, edge=MATTE)
    for x, h, w in ((90, 520, 44), (690, 640, 52), (1330, 560, 46), (1980, 480, 40)): F.poly([(x, G), (x+w, G), (x+w-10, G-h), (x+10, G-h)], SOOT); [F.rect(x+8, G-h+k, w-16, 12, 'terracotta-tile') for k in (12, 60)]; r = rng(x); [F.ell(x+w/2+k*17+r.integers(-8, 8), G-h-14-k*11, 15+k*4, 9+k*2.4, 'basalt-columns') for k in range(9)]
    for x, w, h in ((560, 210, 300), (1180, 190, 260)): F.poly([(x, G), (x+w, G), (x+w*.8, G-h*.6), (x+w*.86, G-h), (x+w*.14, G-h), (x+w*.2, G-h*.6)], SOOT)
    # ---- ground and what is under it: bunds, a drain gallery, the sump
    P.rect(0, G, W, H-G, 'cobblestone'); strata(P, G+50, H, 81, 'cobblestone', 'packed-earth', .45); P.rect(0, G, W, 18, 'reinforced-concrete').rect(0, G, W, 3, 'asphalt'); P.rect(0, H-26, W, 26, DEEP).rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP).rect(0, 0, W, 6, DEEP)
    y = 1420; P.rect(120, y-150, 1810, 150, 0); B.rect(120, y-150, 1810, 150, 'industrial-brick'); P.rect(112, y-160, 1826, 12, 'reinforced-concrete').rect(112, y, 1826, 10, 'reinforced-concrete'); [column(P, q, y-148, 148, 22, 'reinforced-concrete') for q in range(236, 1900, 208)]
    P.rect(700, y, 640, 70, 0).rect(692, y, 8, 78, 'reinforced-concrete').rect(1340, y, 8, 78, 'reinforced-concrete').rect(692, y+70, 656, 8, 'reinforced-concrete').rect(700, y+16, 640, 54, SLUDGE); grating(P, 700, y-2, 130); grating(P, 1220, y-2, 120); grating(P, 930, y-2, 180)
    pipe(D, [(120, y-128), (1930, y-128)], 'verdigris-copper', 12, 'aluminium-panel', 'bronze'); pipe(D, [(120, y-108), (1930, y-108)], 'copper-pipe', 8, 'brass-panel', 'bronze'); [lampstrip(D, q, y-146, 34, 'neon-amber' if (q//208) % 2 else LED) for q in range(320, 1900, 208)]; [placard(D, q, y-70, AM, s=23) for q in range(330, 1900, 416)]
    drum_store(m, 300, y, 7, 7); drum_store(m, 1500, y, 8, 8); cryo_farm(m, 1690, y, 4, 96)
    for q in (60+60, 1880-20): P.rect(q, G, 46, 100, 0)
    P.rect(120, G, 48, 96, 0); P.rect(1860, G, 48, 96, 0)
    # ---- tank farm
    sphere(m, 190, G, 210, GAS, 'GAS'); sphere(m, 430, G, 150, OIL, 'OIL'); vessel(m, 636, G, 92, 250, ACID, AM, .8); P.rect(0, 0, 0, 0, 0)
    # ---- process tower: three columns standing through four decks
    rows = bay(m, 860, G, 470, 150, 4); [column_still(m, q, G if False else rows[-1]-2, hh, 46) for q, hh in ((905, 330), (1060, 430), (1220, 270))]
    reactor_vessel(m, 890, rows[0]-2, 130, 128); reactor_vessel(m, 1160, rows[0]-2, 130, 128, 'brine', False); vat_line(m, 888, G, 2); vat_line(m, 1116, G, 2)
    vessel(m, 906, rows[1]-2, 72, 96, 'crystal-solution', CY, .7); vessel(m, 1170, rows[1]-2, 72, 96, ACID, AM, .7); cryo_farm(m, 884, rows[2]-2, 3, 86); drum_store(m, 1130, rows[2]-2, 12, 7); [lampstrip(D, q, yy+14, 36, (LED, 'neon-amber')[(q//150) % 2]) for yy in rows for q in (930, 1080, 1240)]
    a = P.a[1138:1149, 1130:1182]; a[~np.isin(a & 255, [0, ID[ACID]&255, ID['glazed-lining']&255])] = 0      # nothing steel over an open acid vat
    scaffold(m, 752, G, 660); [grating(P, 846, yy-2, 12) for yy in rows]
    # ---- pipe bridge from the farm, over the yard, to the laboratory
    yb = rows[1]-46; lattice(P, 1340, yb+40, 1530, yb+40, 22, OXIDE, 3, 5); grating(P, 1334, yb+38, 200); [pipe(P, [(1334, yb+k), (1540, yb+k)], c, 8, 'brass-panel', 'bronze') for k, c in ((-14, 'copper-pipe'), (0, 'verdigris-copper'))]; rail(D, 1334, yb+38, 200, AM)
    pipe_rack(m, 192, G-330, 540, 60) if False else None; pipe(P, [(300, G-268), (300, G-330), (858, G-330)], 'copper-pipe', 9, 'brass-panel', 'bronze'); pipe(P, [(506, G-208), (506, G-300), (858, G-300)], 'verdigris-copper', 9, 'aluminium-panel', 'bronze'); valve(P, 600, G-330); valve(P, 560, G-300, CY); [P.rect(q, G-326, 5, 326, MATTE) for q in (416, 600)]
    # ---- laboratory block: concrete frame, seven floors of work
    x, w, fl = 1540, 330, 122; n = 6
    for k in range(n+1): P.rect(x-10, G-k*fl-10, w+20, 10, 'reinforced-concrete')
    for q in (x-10, x+w): P.rect(q, G-n*fl, 10, n*fl, 'reinforced-concrete')
    for k in range(n): yy = G-10-k*fl; P.rect(x-10, yy-36, 10, 36, 0); P.rect(x+w, yy-76, 10, 40, 'glass-block'); B.rect(x, yy-fl+10, w, fl-10, 'painted-steel'); P.rect(x+w//2-24+(60 if k % 2 else -90), yy-fl, 46, 10, 0) if k < n-1 else None
    fume_lab(m, x+14, G-10-fl, 300, 112, 14); fume_lab(m, x+14, G-10-3*fl, 300, 112, 24); control(m, x+44, G-10-4*fl, 230, 96); drum_store(m, x+70, G-10, 22, 8); cryo_farm(m, x+60, G-10-2*fl, 5, 82); vat_line(m, x+30, G-10-5*fl, 3)
    for k in range(n-1): yy = G-10-k*fl; q = x+w//2-24+(60 if k % 2 else -90); P.rect(q-2, yy-fl, 50, 10, 0); P.rect(q-30, yy-30, 34, 4, GRATE).rect(q+40, yy-60, 34, 4, GRATE).rect(q-30, yy-88, 34, 4, GRATE); [P.rect(a, yy-fl+6 if False else b, 2, 26, MATTE) for a, b in ()]
    P.rect(x-24, G-n*fl-16, w+48, 8, 'reinforced-concrete'); D.text(x+2, G-n*fl-40, 'LABORATORY', 'neon-cyan', 3); vessel(m, x+250, G-n*fl-16, 60, 90, 'water', CY, .8)
    flare(m, 1938, G, 760); pipe(P, [(1880, G-n*fl+40), (1948, G-n*fl+40)], 'steel-pipe', 7, 'aluminium-panel', 'bronze')
    backing(m, G+6)
    m.view = [40, G-250, 480, 270]; pilot(m, 60, G-12)
    m.step('Under the spheres', 400, G-70, 60, 70, 'Do not lean on anything.'); m.step('Stair tower', 750, G-420, 100, 60, 'Left, right, left, right.'); m.step('Column deck', 1010, rows[3]-60, 200, 60, 'The top of the process tower.'); m.step('Pipe bridge', 1360, yb-10, 160, 50, 'Two decks down and across.'); m.step('The sump', 940, y-60, 170, 60, 'Everything ends up down here.')
    return m
