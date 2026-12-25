"""THE LAST CITY: the ObjectShard stress canvas. Not a course: a district made to come down, drawn from the approved elements of the
six worlds, with dials. draw(level) goes from 1 to 5; each level adds towers, contents and things hung between them. The numbers it is
judged by are frame time and stutters while everything falls at once (stress.gd runs the same cuts every time)."""
from kit import *
import greenhouse as gh, chemworks as ch, freight as fr, smartlab as sl, arsenal as ar
LEVEL = {1: (2048, 1024, 4, 6, 1), 2: (3072, 1024, 7, 7, 2), 3: (3072, 1536, 7, 11, 3), 4: (4096, 1536, 10, 11, 3), 5: (4096, 2048, 10, 16, 4)}       # width, height, towers, floors, density
SKIN = (('reinforced-concrete', 'painted-steel'), ('industrial-brick', 'industrial-brick'), ('aluminium-panel', 'ceramic-tile'), (BAND, 'painted-steel'), ('sandstone-block', 'concrete'))
def tower(m, x, y, w, floors, seed, dense, fl=84):
    """a full building: frame, slabs, party walls, windows, and something on every floor. Returns its roof row"""
    p, b, d, r = m.P, m.B, m.D, rng(seed); frame, wall = SKIN[seed % len(SKIN)]; n = max(2, w//110)
    for k in range(floors):
        yy = y-k*fl; b.rect(x-20, yy-fl-10, w+40, fl+20, wall); p.rect(x-6, yy-fl, w+12, 9, frame); [p.rect(x+i*(w-12)//n, yy-fl+9, 12, fl-9, frame) for i in range(n+1)]
        [p.rect(q, yy-fl+30, 6, 26, GB_) for q in (x+3, x+w-9)]; f = yy
        for i in range(n):
            a = x+i*(w-12)//n+14; u = (w-12)//n-18
            if r.random() > .45+.16*dense: continue
            kind = int(r.integers(9))
            if kind == 0: tank(p, a+4, f, min(60, u-8), 40, ('water', 'oil', 'brine', 'toxic-sludge')[int(r.integers(4))], EDGE, .8, 4)
            elif kind == 1: servers(p, a+4, f, max(1, u//22-1), 48)
            elif kind == 2: [p.rect(a+6+j*22, f-20-v*20, 20, 20, 'walnut-panel').rect(a+9+j*22, f-17-v*20, 14, 15, ('sand', 'coal', 'stone', 'gunpowder')[int(r.integers(4))]) for v in range(2) for j in range(u//22-v)]
            elif kind == 3: p.rect(a+4, f-4, u-8, 4, 'aluminium-panel').rect(a+4, f-9, u-8, 5, LOAM); gh.crop(p, a+6, a+u-6, f-9, r, None, 1.4)
            elif kind == 4: [p.rect(a+8+j*18, f-52, 13, 52, 'aluminium-panel').rect(a+10+j*18, f-48, 9, 44, 'fuel-gas') for j in range(u//18-1)]
            elif kind == 5: desk(p, a+4, f, min(58, u-6), seed+k)
            elif kind == 6: [p.rect(a+5+j*17, f-17-v*22, 11, 17, 'brass-panel').rect(a+8+j*17, f-14-v*22, 5, 11, 'gunpowder') for v in range(2) for j in range(u//17)]; p.rect(a+2, f-22, u-4, 4, 'oak-timber')
            elif kind == 7: p.ell(a+u//2, f-22, 22, 22, 'verdigris-copper').ell(a+u//2, f-22, 15, 15, MATTE)
            else: p.rect(a+6, f-34, u-12, 34, 'glass-block').rect(a+10, f-30, u-20, 26, 'crystal-solution')
        if k % 2: lampstrip(d, x+w//2-20, yy-fl+9, 40, (LED, CY, 'neon-amber', MAG)[(k+seed) % 4])
    return y-floors*fl
GB_ = 'glass-block'
def draw(level=3):
    from overhang import city
    W, H, towers, floors, dense = LEVEL[level]; G = H-150; m = Map(f'stress{level}', f'The Last City {level}', W, H); P, D, B, F = m.P, m.D, m.B, m.F
    m.about = 'The ObjectShard stress canvas. Turn Breakable on and take the legs off something.'; m.fog, m.par = .32, .35; m.lighting = dict(ambient=.5)
    sky(F, 0, G+20, ('obsidian', 'wrought-iron', 'blue-conifer', 'mangrove-tree', 'broad-oak', 'giant-redwood'), 7+level, 22); city(F, G-10, 90+level, 120, 520, 'basalt-columns', (40, 120), .08); city(F, G, 95, 60, 300, SOOT, (50, 140), .1, edge=MATTE)
    P.rect(0, G, W, H-G, 'cobblestone'); strata(P, G+26, H, 17, 'cobblestone', 'packed-earth', .45); P.rect(0, G, W, 14, 'reinforced-concrete').rect(0, G, W, 3, 'asphalt').rect(0, H-24, W, 24, DEEP).rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP).rect(0, 0, W, 6, DEEP)
    [(P.rect(x, G+36, 300, 66, 0), B.rect(x-20, G+16, 340, 106, 'industrial-brick'), lampstrip(D, x+130, G+36, 40, 'neon-amber')) for x in range(120, W-340, 430)]
    r = rng(100+level); pitch = (W-120)//towers; roofs = []
    for i in range(towers):
        w = int(pitch*(.52+.16*r.random())); x = 70+i*pitch+int(r.integers(0, max(1, pitch-w-40))); n = max(3, int(floors*(.55+.45*r.random()))); top = tower(m, x, G, w, n, i+level*10, dense); roofs.append((x, w, top)); c = i % 5
        if c == 0: ch.vessel(m, x+w//2-50, top, 90, 110, 'water', CY, .85)
        elif c == 1: ar.coil_tower(m, x+w//2-60, top, 170, 116)
        elif c == 2: ch.sphere(m, x+w//2-60, top, 120, 'fuel-gas', 'GAS')
        elif c == 3: gh.glass_rib(m, x+4, top, w-8, 130, False, i)
        else: sl.drop_rig(m, x+w//2-50, top, 120, 100)
    for (x0, w0, t0), (x1, w1, t1) in zip(roofs, roofs[1:]):        # what hangs between them
        a, b, yy = x0+w0+6, x1-6, max(t0, t1)+84*2-8
        while yy < G-140 and b-a > 30:
            lattice(P, a, yy, b, yy, 18, OXIDE, 3, 5); rail(D, a, yy, b-a, AM)
            if b-a > 120: fr.sling(m, (a+b)//2-40, yy+18, yy+84, lambda m, x, y: fr.container(m, x, y, int(yy) % 6, 80, 36, 'coal'), 80, 36)
            yy += 84*(5-dense)
    backing(m, G+6); m.view = [40, G-250, 480, 270]; m.actor('acrobat', 30, G-12); m.step('Look up', W//2, G-80, 100, 80, 'Then run.'); m.legs = [(x, w) for x, w, _ in roofs]; m.ground = G
    return m
if __name__ == '__main__':
    import art, json; art.latch = lambda m: None
    for level in map(int, sys.argv[1:] or ['1']):
        m = draw(level); a = m.P.a & 255; hard = np.isin(a, [i for i, r in enumerate(MAT) if r and r.get('valid') and not r['movable']]); print(level, m.w, m.h, 'solid cells', int((hard & (a > 0)).sum()), 'loose', int(((~hard) & (a > 0)).sum()), write(m, REPO/'godot/data/exemplar_maps'))
        cut = []          # the ground floor out from under every tower, more of it on one side, so that they lean on the way down
        for i, (x, w) in enumerate(m.legs):
            for k in range(4+i % 3): cut.append([x-6, m.ground-(k+1)*16, w+12, 16])
            for k in range(3): d = (w+12)//(2+k); cut.append([x-6 if i % 2 else x+w+6-d, m.ground-(5+i % 3+k)*16, d, 16])
        (Path(sys.argv[0]).parent/'samples'/f'stress{level}.cuts.json').write_text(json.dumps(cut))
