"""THE HYDROFARM BUNKERS. Elements first; the world is put together only from what has been seen lit and kept."""
from kit import *
from greenhouse import crop, PLANTS
RC, WET, GEL = 'reinforced-concrete', 'mossy-cobblestone', 'glass-block'
def vault(m, x, y, w=360, h=170, back='concrete', ribs=90):
    """a cast concrete barrel vault: thick springers, a curved crown, ribs, a wet dado and a drain. Clears its own space"""
    p, b, d = m.P, m.B, m.D; p.rect(x-18, y-h-22, w+36, h+22, RC); top = arch(x+w/2, y-h*.55, w/2, h*.45, n=40); p.poly([(x, y), *top, (x+w, y)], 0); b.poly([(x, y), *top, (x+w, y)], back); b.rect(x, y-26, w, 26, WET)
    for q in range(x+ribs//2, x+w-8, ribs): t = (q+3-x-w/2)/(w/2); yy = y-h*.55-h*.45*(1-t*t)**.5; b.rect(q, yy, 8, y-yy, RC)
    d.rect(x, y-28, w, 2, 'moss-wall'); return m
def blast_door(m, x, y, h=104, open_=True):
    """a round vault door on its hinge, bolts out"""
    p, d = m.P, m.D; r = h//2; p.rect(x-10, y-h-14, 24, h+14, RC).rect(x-6, y-h, 16, h, 0); cx = x+r+22 if open_ else x+2; p.ell(cx, y-r-2, r, r, 'steel-plate').ell(cx, y-r-2, r-7, r-7, 'painted-steel').ell(cx, y-r-2, 15, 15, 'brass-panel'); [p.rect(cx+(r-2)*np.cos(a)-3, y-r-2+(r-2)*np.sin(a)-3, 7, 7, 'zinc-sheet') for a in np.arange(0, 6.2, .785)]; [p.line([(cx, y-r-2), (cx+26*np.cos(a), y-r-2+26*np.sin(a))], 'brass-panel', 3) for a in (0, 1.57, 3.14, 4.71)]; p.rect(cx-6, y-4, 12, 4, MATTE); beacon(d, x+2, y-h-18, 'neon-amber'); return m
def raceway(m, x, y, w=320, tiers=3, seed=1, step=44):
    """long hydroponic channels: a trough of moving water, floating rafts of crop above it, lamps over that"""
    p, d, r = m.P, m.D, rng(seed); [p.rect(q, y-tiers*step-6, 5, tiers*step+6, EDGE) for q in (x, x+w//2-2, x+w-5)]
    for k in range(tiers):
        yy = y-k*step-6; p.rect(x+5, yy-3, w-10, 3, 'polymer-panel').rect(x+5, yy-12, 3, 9, 'polymer-panel').rect(x+w-8, yy-12, 3, 9, 'polymer-panel'); p.rect(x+8, yy-11, w-16, 8, 'polymer-panel' if False else 'water'); p.rect(x+10, yy-13, w-20, 2, 'cork'); crop(p, x+12, x+w-12, yy-13, r, PLANTS[(k+seed) % 5], 1.1) if False else crop(d, x+12, x+w-12, yy-13, r, PLANTS[(k+seed) % 5], 1.25)
        p.rect(x+5, yy-step+8, w-10, 3, MATTE); [p.rect(q, yy-step+11, 40, 2, (MAG, LED, VIO)[(k+q//60) % 3]) for q in range(x+20, x+w-50, 60)]
    return m
def algae_wall(m, x, y, n=7, h=128):
    """glass columns of algae, bubbling, each a little further along than the last"""
    p, d = m.P, m.D; p.rect(x-4, y-h-10, n*30+8, 7, EDGE).rect(x-4, y-8, n*30+8, 8, EDGE)
    for k in range(n): q = x+k*30; p.rect(q, y-h-3, 24, h-5, GEL).rect(q+3, y-h, 18, h-10, ('nano-feed', 'toxic-sludge', 'toxic-sludge')[k % 3]); d.rect(q+8, y-h+6, 2, h-24, 'led-white') if k % 2 else None
    pipe(d, [(x, y-h-16), (x+n*30, y-h-16)], 'copper-pipe', 6, 'brass-panel', 'bronze'); return m
def turbine_hall(m, x, y, w=250, h=110):
    """two pump-turbines on a plinth, a penstock coming in, a control desk"""
    p, d = m.P, m.D; p.rect(x, y-12, w, 12, RC)
    for q in (x+52, x+158): p.ell(q, y-50, 38, 38, 'verdigris-copper').ell(q, y-50, 29, 29, MATTE); [p.line([(q, y-50), (q+27*np.cos(a), y-50+27*np.sin(a))], 'aluminium-panel', 4) for a in np.arange(.3, 6.4, .785)]; p.ell(q, y-50, 9, 9, 'brass-panel').rect(q-20, y-16, 40, 5, 'steel-plate').rect(q+30, y-60, 26, 18, 'copper')
    pipe(p, [(x-10, y-96), (x+w+10, y-96)], 'steel-pipe', 16, 'aluminium-panel', 'bronze'); [p.rect(q-7, y-90, 14, 8, 'steel-pipe') for q in (x+52, x+158)]; screen(d, x+200, y-78, 40, 24, 8); return m
def seed_bank(m, x, y, w=220, h=110, seed=5):
    """drawers floor to ceiling, a ladder on a rail, frost on the front"""
    p, d, r = m.P, m.D, rng(seed); p.rect(x, y-h, w, h, 'zinc-sheet')
    for j in range(6):
        for i in range(w//18): c = ('walnut-panel', 'oak-timber', 'brass-panel', 'painted-steel', 'terracotta-tile')[int(r.integers(5))]; p.rect(x+3+i*18, y-h+4+j*18, 15, 14, c)
    [d.rect(x+9+i*18, y-h+10+j*18, 3, 2, LED) for j in range(6) for i in range(w//18)]; return m
def compost(m, x, y, w=150, h=84):
    """a digester: hot, sealed, and full of gas on top of sludge"""
    p, d = m.P, m.D; p.rect(x, y-h, w, h, 'rusted-steel').ell(x+w/2, y-h, w/2, 20, 'rusted-steel').rect(x+6, y-h+2, w-12, h-8, SOOT).rect(x+9, y-h+4, w-18, 26, 'fuel-gas').rect(x+9, y-h+30, w-18, h-40, 'toxic-sludge'); [d.rect(x-2, y-h+q, w+4, 3, MATTE) for q in (12, 46)]; p.rect(x+w//2-6, y-h-32, 12, 16, 'brass-panel'); valve(p, x+w+8, y-20); return m
def shaft_lift(m, x, y, h=300, w=70):
    """a goods lift: guide rails, a cage on two ropes, a counterweight, ledges to climb beside it"""
    p, b, d = m.P, m.B, m.D; b.rect(x, y-h, w, h, 'steel-plate'); [d.rect(q, y-h, 3, h, 'brass-panel') for q in (x+4, x+w-7)]; [d.line([(x+4, yy), (x+w-5, yy-34)], MATTE, 1) for yy in range(y, y-h+34, -34)]; c = y-h//2; p.rect(x+10, c-52, w-20, 4, BAND).rect(x+10, c-4, w-20, 4, BAND).rect(x+10, c-52, 3, 52, BAND).rect(x+w-13, c-52, 3, 52, BAND); [p.rect(q, y-h, 1, h-(y-c)-52, 'wrought-iron') for q in (x+w//2-5, x+w//2+4)]; lampstrip(d, x+w//2-10, c-48, 20); return m
SHEETS = [('hydrofarm-a', 'Hydrofarm bunkers', [('Vault', vault, 60, 220, 360, 200), ('Blast door', blast_door, 500, 220, 130, 130), ('Raceways', raceway, 690, 220, 300, 150), ('Algae wall', algae_wall, 60, 420, 210, 150), ('Pump-turbines', turbine_hall, 320, 420, 250, 120), ('Seed bank', seed_bank, 640, 420, 220, 115), ('Digester', compost, 60, 600, 150, 125), ('Goods lift', shaft_lift, 900, 620, 70, 310), ('Raceways in a vault', lambda m, x, y: (vault(m, x, y, 420, 190), raceway(m, x+30, y, 360, 3, 3)), 280, 720, 420, 215)])]
W, H = 2048, 1536
def draw():
    """nothing lives on the hill any more. Under it: four levels of vaults round a goods lift, warm and bright, and a reservoir
    behind one wall that feeds the lot. gate > lift shaft > raceways > algae > seed bank > the pumps under the dam"""
    from overhang import city
    m = Map('hydrofarm', 'The Hydrofarm Bunkers', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. Fly the lander with W, A and D; Ride has a runner too. Turn Breakable on and click to blast. The reservoir is on the other side of that wall.'; m.fog, m.par = .32, .35; m.lighting = dict(ambient=.5)
    sky(F, 0, 560, ('obsidian', 'wrought-iron', 'blue-conifer', 'mangrove-tree', 'broad-oak'), 63, 20); F.ell(420, 150, 40, 40, 'puffball-colony').ell(404, 142, 36, 36, 'obsidian', only=('puffball-colony',)); city(F, 520, 57, 50, 200, SOOT, (40, 110), .02, edge=MATTE)
    hill = lambda x: int(356+34*np.sin(x*.0031+.6)+16*np.sin(x*.0093+2)+7*np.sin(x*.027)); r = rng(8)
    for x in range(W): h = hill(x); P.rect(x, h, 1, H-h, 'packed-earth'); P.rect(x, h, 1, 3+int(2*r.random()), 'spent-loam' if False else 'raw-clay'); F.rect(x, h-70-int(26*np.sin(x*.0021+4)), 1, 420, SOOT)
    strata(P, 430, 760, 71, 'packed-earth', 'cobblestone', .42); strata(P, 760, H, 72, 'packed-earth', 'cobblestone', .55); a = P.a[900:]; rows = np.arange(900, H)[:, None]; dark = (rows+30*np.sin(np.arange(W)*.006)) > 1330; a[dark & (a == ID['packed-earth'])] = ID['basalt-columns']
    P.rect(0, H-24, W, 24, DEEP).rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP).rect(0, 0, W, 6, DEEP)
    # ---- the hill: dead trees, vents, a gate, a mast, a cracked road
    for x, h, s in ((210, 120, 3), (330, 90, 4), (690, 150, 5), (1330, 110, 6), (1460, 160, 7), (1800, 100, 8)): tree(P, x, hill(x)+4, h, s, 'charred-timber', ('charred-timber',))
    for x in (520, 1210, 1620): h = hill(x); P.rect(x, h-46, 34, 60, RC).rect(x+6, h-46, 22, 46, 0).rect(x-6, h-54, 46, 8, 'steel-plate').rect(x+4, h-40, 26, 3, GRATE); lampstrip(D, x+7, h-46, 20, 'neon-amber')
    g = hill(960); P.rect(850, g-96, 230, 12, RC).rect(850, g-84, 16, 110, RC).rect(1064, g-84, 16, 110, RC).rect(866, g-84, 198, 90, 0); B.rect(866, g-84, 198, 92, 'concrete'); P.rect(866, g+6, 198, 10, RC); blast_door(m, 1090, g+6, 90); D.text(884, g-70, 'FARM 9', 'neon-amber', 4); lampstrip(D, 940, g-84, 50); P.rect(850, g-38, 16, 44, 0)
    lattice(P, 1540, hill(1540), 1552, hill(1540)-210, 16, OXIDE, 2, 4); beacon(D, 1552, hill(1540)-212)
    # ---- four levels of vaults either side of the lift
    lv = (640, 880, 1120, 1360); cx = 940; sh = 96
    kinds = {0: ((130, 360, 'race'), (520, 340, 'algae'), (1090, 360, 'race'), (1480, 250, 'seed')), 1: ((110, 420, 'race'), (560, 300, 'seed'), (1090, 420, 'race')), 2: ((110, 330, 'digest'), (480, 390, 'race'), (1090, 420, 'algae')), 3: ((130, 380, 'race'), (560, 310, 'digest'), (1090, 420, 'pumps'))}
    for j, y in enumerate(lv):
        for x, w, k in kinds[j]: vault(m, x, y, w, 172)
        cells = sorted(kinds[j]); 
        for x, w, k in cells:
            if k == 'race': raceway(m, x+28, y, w-70, 3, x % 5, 42)
            elif k == 'algae': algae_wall(m, x+28, y, (w-60)//30, 104); 
            elif k == 'seed': seed_bank(m, x+20, y, (w-44)//18*18+4, 110, x)
            elif k == 'digest': compost(m, x+34, y, 130, 78); (compost(m, x+w-124, y, 84, 60) if w > 320 else None)
            elif k == 'pumps': turbine_hall(m, x+60, y, 250, 110)
            [lampstrip(D, q, y-168+int(((q+20-x-w/2)/(w/2))**2*30), 40, ('neon-amber' if j == 3 else LED)) for q in (x+w//4-20, x+3*w//4-20)]
        # passages through every pier, tall enough to run through
        xs = [(x, x+w) for x, w, k in cells]+[(cx, cx+sh)]; xs.sort()
        for (a0, a1), (b0, b1) in zip(xs, xs[1:]): P.rect(a1-2, y-44, b0-a1+4, 44, 0); B.rect(a1-2, y-44, b0-a1+4, 44, 'concrete'); P.rect(a1-2, y, b0-a1+4, 8, RC).rect(a1-2, y-52, b0-a1+4, 8, RC); lampstrip(D, (a1+b0)//2-9, y-44, 18, 'neon-amber')
    # ---- the lift shaft from the gate to the pumps
    P.rect(cx-14, g+6, sh+28, lv[3]-g+2, RC).rect(cx, g+6, sh, lv[3]-g-6, 0); shaft_lift(m, cx, lv[3], lv[3]-g-6, sh)
    for y in lv: P.rect(cx-14, y-44, 14, 44, 0).rect(cx+sh, y-44, 14, 44, 0); P.rect(cx, y, 30, 6, GRATE)
    [P.rect(cx if k % 2 else cx+sh-34, yy, 34, 4, GRATE) for k, yy in enumerate(range(g+40, lv[3]-20, 32))]
    # ---- the reservoir: a lined cavern on the right, a dam wall, a penstock to the pumps
    x0, x1, y0, y1 = 1580, 1960, 740, 1400; P.rect(x0-26, y0-20, x1-x0+52, y1-y0+46, RC); P.poly([(x0, y1), (x0, y0+70), (x0+90, y0), (x1-90, y0), (x1, y0+70), (x1, y1)], 0); B.poly([(x0, y1), (x0, y0+70), (x0+90, y0), (x1-90, y0), (x1, y0+70), (x1, y1)], 'basalt-columns'); a = P.a[y0+96:y1, x0:x1]; a[a == 0] = ID['water']; [B.rect(q, y0+20, 10, y1-y0-20, RC) for q in range(x0+60, x1-20, 90)]; [lampstrip(D, q, y0+(4 if 0 < i < 3 else 30), 30, CY) for i, q in enumerate((x0+60, x0+130, x0+220, x0+290))]; [D.rect(x0+4, yy, 16, 2, LED) for yy in range(y0+110, y1, 40)]
    pipe(D, [(1500, lv[3]-96), (1590, lv[3]-96)], 'steel-pipe', 16, 'aluminium-panel', 'bronze'); P.rect(1510, lv[2]-172, 44, 172, RC) if False else None
    # ---- mains and roots through the earth between levels
    for y in (lv[0]+34, lv[1]+34, lv[2]+34): pipe(P, [(120, y), (cx-14, y)], 'verdigris-copper', 10, 'aluminium-panel', 'bronze'); pipe(P, [(cx+sh+14, y), (1500, y)], 'copper-pipe', 10, 'brass-panel', 'bronze')
    backing(m, lambda x: hill(x)+24)
    m.view = [820, g-190, 480, 270]; pilot(m, 790, hill(790)-10)
    m.step('Down the shaft', cx, lv[0]-60, 96, 60, 'Ledges on both sides.'); m.step('The long vault', 180, lv[1]-60, 120, 60, 'Follow the water.'); m.step('The green wall', 1300, lv[2]-60, 120, 60, 'Back under the lift.'); m.step('The pumps', 1240, lv[3]-60, 160, 60, 'The reservoir is behind that wall.'); m.step('Fresh air', 880, g-60, 160, 60, 'All the way up. Fast, if the wall went.')
    return m
