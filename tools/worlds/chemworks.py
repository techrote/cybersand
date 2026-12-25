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
    text(d, cx-len(name)*9+2, cy-26, name, OXIDE, 3); placard(d, cx, cy+28, AM, s=21); return m
def vessel(m, x, y, w=96, h=210, fluid=ACID, tint=AM, full=.7):
    """a lined storage tank with a sight glass, ladder and bund wall"""
    p, d = m.P, m.D; p.rect(x-22, y-26, 6, 26, 'reinforced-concrete').rect(x+w+16, y-26, 6, 26, 'reinforced-concrete'); p.rect(x, y-h, w, h, EDGE).ell(x+w/2, y-h, w/2, 16, EDGE); p.rect(x+6, y-h+2, w-12, h-8, 'glazed-lining'); lv = int((h-14)*full); p.a[y-h+4:y-9, x+9:x+w-9] = 0; p.rect(x+9, y-9-lv, w-18, lv, fluid)
    [p.rect(x-2, y-h+k, w+4, 3, MATTE) for k in range(14, h-10, 44)]; d.rect(x+w-24, y-h+18, 8, h-40, 'dark-glass').rect(x+w-23, y-9-lv, 6, max(1, lv-22), fluid); [d.rect(x+w-16, yy, 4, 1, 'led-white') for yy in range(y-h+22, y-30, 14)]
    ladder(d, x+10, y-h-14, h+14); placard(d, x+w//2-4, y-h//2, tint, s=25); p.rect(x+w//2-5, y-h-24, 10, 12, 'brass-panel'); return m
def column_still(m, x, y, h=430, w=46):
    """a distillation column: trays inside, platforms outside, a condenser drum at the top"""
    p, d = m.P, m.D; p.rect(x-10, y-14, w+20, 14, 'reinforced-concrete').rect(x, y-h, w, h-14, EDGE).ell(x+w/2, y-h, w/2, 12, EDGE); p.a[y-h+4:y-20, x+5:x+w-5] = 0
    for k, yy in enumerate(range(y-24, y-h+16, -24)): p.rect(x+5 if k % 2 else x+15, yy, w-20, 3, 'copper'); p.rect(x+6 if k % 2 else x+16, yy-4, w-22, 4, (OIL, OIL, BRINE)[k % 3])
    for k, yy in enumerate(range(y-90, y-h+20, -88)): a = x-34 if k % 2 else x+w; p.rect(a, yy, 34, 4, GRATE); p.line([(a if k % 2 else a+33, yy+3), (x if k % 2 else x+w-1, yy+26)], MATTE, 3); rail(d, a, yy, 34, AM)
    p.rect(x+w, y-h+18, 34, 8, 'copper-pipe').rect(x+w+26, y-h+18, 8, 40, 'copper-pipe'); p.rect(x+w+4, y-h+58, 60, 30, 'copper').rect(x+w+9, y-h+63, 50, 20, OIL); p.line([(x+w-1, y-h+124), (x+w+34, y-h+88)], MATTE, 4); d.rect(x+w//2-1, y-h+10, 2, h-34, MATTE); beacon(d, x+w//2, y-h-12); return m
def reactor_vessel(m, x, y, w=130, h=170, fluid='rocket', hot=True):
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
    for q in (x+12, x+112): p.rect(q, y-h+14, 78, 5, EDGE).rect(q, y-h+14, 4, 70, EDGE).rect(q+74, y-h+14, 4, 70, EDGE).rect(q+30, y-h, 18, 14, 'zinc-sheet'); d.rect(q+4, y-h+19, 70, 34, 'dark-glass@glass-lit'); p.rect(q, y-30, 78, 5, 'slate').rect(q+3, y-25, 72, 25, 'painted-steel')
    for q, f in ((x+22, ACID), (x+44, BRINE), (x+64, 'nano-feed'), (x+122, 'crystal-solution'), (x+146, 'resin'), (x+168, ACID)): flask(p, q, y-30, f)
    p.rect(x+206, y-30, 84, 5, 'slate').rect(x+210, y-25, 6, 25, MATTE).rect(x+280, y-25, 6, 25, MATTE); screen(d, x+216, y-58, 30, 20, 3); [p.rect(x+206, yy, 84, 3, 'oak-timber') for yy in (y-84, y-66)]; [p.rect(q, yy-10, 6, 10, ('stained-glass', 'dark-glass', 'frosted-glass', 'dark-glass@glass-amber')[int(r.integers(4))]) for yy in (y-84, y-66) for q in range(x+209, x+286, 9)]; return m
def flask(p, x, y, fluid, s=14):
    """a glass vessel standing on row y"""
    p.poly([(x, y), (x+s, y), (x+s//2+2, y-s), (x+s//2+2, y-s-5), (x+s//2-2, y-s-5), (x+s//2-2, y-s)], 'chemical-glass'); p.poly([(x+2, y-2), (x+s-2, y-2), (x+s-5, y-s//2-1), (x+5, y-s//2-1)], fluid)
def cryo_farm(m, x, y, n=5, h=120):
    """liquid gas bottles in a caged bay"""
    p, d = m.P, m.D
    for k in range(n): q = x+8+k*34; p.rect(q, y-h, 26, h, 'aluminium-panel').ell(q+13, y-h, 13, 9, 'aluminium-panel').rect(q+4, y-h+4, 18, h-8, (GAS, 'steam', VAP)[k % 3]); p.rect(q+10, y-h-14, 6, 8, 'brass-panel'); d.rect(q, y-h+20, 26, 7, (LR, CY, AM)[k % 3]).rect(q+2, y-12, 22, 3, 'frosted-glass')
    pipe(p, [(x, y-h-16), (x+n*34+8, y-h-16)], 'copper-pipe', 6, 'brass-panel', 'bronze'); d.rect(x, y-h+40, n*34+10, 1, 'chainlink'); return m
def flare(m, x, y, h=420):
    """the flare stack, guyed, always burning"""
    p, d = m.P, m.D; p.rect(x+16, y-h, 14, h, OXIDE); [p.rect(x+13, yy, 20, 4, MATTE) for yy in range(y-h+20, y, 60)]; [d.rect(x+16, yy, 14, 16, 'hazard-stripe') for yy in range(y-h+40, y-60, 120)]; p.rect(x+10, y-10, 26, 10, 'reinforced-concrete').rect(x+12, y-h-8, 22, 8, 'firebrick'); d.poly([(x+15, y-h-8), (x+31, y-h-8), (x+36, y-h-30), (x+24, y-h-62), (x+16, y-h-28)], 'neon-amber').poly([(x+19, y-h-8), (x+28, y-h-8), (x+27, y-h-34)], 'led-white'); return m
def control(m, x, y, w=230, h=96):
    """the control room: mimic wall, desks, blast window"""
    p, b, d = m.P, m.B, m.D; b.rect(x, y-h, w, h, 'heat-shield-tile'); p.rect(x-8, y-h-10, w+16, 10, 'reinforced-concrete').rect(x-8, y-h, 8, h-40, 'reinforced-concrete').rect(x+w, y-h, 8, 24, 'reinforced-concrete').rect(x+w+2, y-h+24, 4, 34, 'glass-block').rect(x+w, y-38, 8, 38, 'reinforced-concrete')
    [screen(d, x+14+k*52, y-h+14, 44, 26, k+1, (CY, AM, 'phosphor-panel', LR)[k]) for k in range(4)]; [d.line([(x+16, y-46), (x+60, y-46), (x+60, y-40), (x+150, y-40), (x+150, y-48), (x+210, y-48)], CY, 1)]; [desk(p, q, y, 58, q) for q in (x+18, x+92, x+160)]; return m
def drum_store(m, x, y, seed=3, n=9):
    """drums, two rows and a third where someone stopped caring"""
    p, r = m.P, rng(seed)
    for row in range(3):
        for k in range(n-row*2): q = x+k*21+row*21+(int(r.integers(0, 4)) if row else 0); yy = y-row*28; c = ('painted-steel', OXIDE, 'zinc-sheet', BAND)[int(r.integers(4))]; p.rect(q, yy-28, 19, 28, c).rect(q+3, yy-24, 13, 21, (OIL, SLUDGE, ACID, VAP, OIL)[int(r.integers(5))]).rect(q, yy-19, 19, 2, MATTE).rect(q, yy-9, 19, 2, MATTE)
    return m
SHEETS = [('chemworks-a', 'Chemical works 1', [('Distillation column', column_still, 60, 480, 110, 460), ('Pressure sphere', sphere, 240, 260, 170, 230), ('Lined tank, acid', vessel, 480, 260, 96, 240), ('Tank, sludge', lambda m, x, y: vessel(m, x, y, 74, 160, SLUDGE, MAG, .55), 640, 260, 74, 190), ('Reactor', reactor_vessel, 240, 480, 130, 205), ('Reactor, cold', lambda m, x, y: reactor_vessel(m, x, y, 130, 170, 'brine', False), 410, 480, 130, 205), ('Flare', flare, 940, 500, 46, 480), ('Cryogenic bottles', cryo_farm, 590, 480, 180, 145), ('Pipe rack', pipe_rack, 40, 740, 330, 125), ('Wet lab', fume_lab, 410, 740, 300, 122), ('Drum store', drum_store, 750, 740, 192, 90), ('Control room', control, 770, 620, 230, 108)])]
