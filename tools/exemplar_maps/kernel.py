"""DEEP KERNEL: seven biomes, straight down. A runner falls through somebody else's mine to the machine at the bottom.
scrap surface > burning coal seam > gas and fungus > the frozen vault > the flood > slag rain > the kernel"""
from props import *
W, H = 1536, 2048; FL = [262, 520, 780, 1040, 1300, 1560, 1866]; RX, LX = (1392, 1486), (50, 144)
def draw():
    m = Map('kernel', 'Deep Kernel', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. A/D run, Space jumps, Shift slides. Keep going down.'; m.fog, m.par = .3, .35; m.lighting = dict(ambient=.58, light=1.15, relief=1.1, shadow=.85, mirror=.9, foliage=1.)
    # ---- night over a scrap yard, then rock all the way
    F.rect(0, 0, W, H, DEEP); F.rect(0, 0, W, 320, SYN); F.rect(0, 120, W, 200, 'memory-mesh'); F.rect(0, 200, W, 120, 'myco-network'); F.ell(1180, 110, 62, 62, 'puffball-colony').ell(1160, 98, 52, 52, SYN); skyline(F, 300, 401, 50, 150, 'fire-char', lit=.1); skyline(F, 310, 402, 30, 90, SOOT, lit=.16)
    rock = ('packed-earth', BASALT, ROCK, 'slate', 'cobblestone', BASALT, OBSID); P.rect(0, 236, W, H-236, DEEP)
    tops = [236, 380, 630, 890, 1150, 1410, 1660, H]
    for k in range(7): strata(P, tops[k], tops[k+1], 50+k, DEEP, rock[k], .45, 12, 30)
    P.rect(0, 0, 14, H, DEEP).rect(W-14, 0, 14, H, DEEP)
    flo, cei = [], []
    for k, y in enumerate(FL):
        h = (150, 124, 140, 132, 140, 128, 236)[k]; before = P.a.copy(); f = gallery(P, 40, 1496, y, h, 600+k*10, (5, 9, 8, 8, 6, 7, 4)[k], (30, 30, 34, 28, 22, 24, 34)[k]); flo.append(f); col = np.array([np.argmax(P.a[y-h-70:y, x] == 0)+y-h-70 for x in range(40, 1496)]); cei.append(col)
    P.rect(0, 0, W, 112, 0) if False else P.a.__setitem__((slice(0, 262-40), slice(14, W-14)), 0)
    fl = lambda k, x: int(flo[k][x-40]); ce = lambda k, x: int(cei[k][x-40]) if k else 60
    for k in range(6): a, b = RX if k % 2 == 0 else LX; shaft(P, a, b, fl(k, a)-10, FL[k+1]-60, 700+k); P.rect(a-10, fl(k, a-8), 8, 14, HAZ); D.rect(a-6, FL[k]-4, 3, FL[k+1]-FL[k]-50, 'steel-pipe').rect(b+4, FL[k]-4, 3, FL[k+1]-FL[k]-50, 'steel-pipe'); [D.rect(a-6, y, b-a+12, 2, 'steel-grating') for y in range(FL[k]+30, FL[k+1]-60, 40)]; [floodlamp(D, (a+b)//2, y, (AM, CY, MG)[k % 3]) for y in range(FL[k]+44, FL[k+1]-90, 90)]
    # back walls: rock with old machinery built into it
    for k in range(1, 7):
        B.rect(0, tops[k]-30, W, tops[k+1]-tops[k]+40, (KILN, DEEP, SOOT, DEEP, KILN, DEEP)[k-1]); r = rng(80+k)
        for x in range(60, 1480, 150):
            if r.random() < .55: q = int(r.integers(60, 120)); B.rect(x, FL[k]-q-20, q, q+30, (MATTE, SOOT, KILN)[int(r.integers(3))]); B.rect(x, FL[k]-q-20, q, 4, OXIDE)
    pockets(P, 9, 26, (60, 330, 1400, 1500), DEEP)
    veins(P, 21, 16, (40, 400, 1450, 230), DEEP, 'coal' if False else 'charred-timber', 9); veins(P, 22, 14, (40, 660, 1450, 220), DEEP, LUMEN, 6); veins(P, 23, 16, (40, 920, 1450, 220), DEEP, QUARTZ, 7, CY); veins(P, 24, 12, (40, 1180, 1450, 220), DEEP, 'copper', 8); veins(P, 25, 14, (40, 1440, 1450, 210), DEEP, GOLD, 7, AM); veins(P, 26, 16, (40, 1700, 1450, 330), DEEP, URAN, 7, 'led-white')
    def sense(k, x, *targets):
        """ceiling eye in gallery k; its wire runs in the rock just above to every target (x, y)"""
        top = max(ce(k, q) for q in range(max(x-4, 40), min(x+5, 1495))); eye(P, x, top); row = min([top-5]+[t[1] for t in targets])-4
        wire(P, (x, top-3), (x, row)); [wire(P, (x, row), (tx, row), (tx, ty)) for tx, ty in targets]; return row
    def roofed(k, x, w=40): return min(ce(k, q) for q in range(max(40, x-w), min(1495, x+w)))
    # ================= 1 SCRAP: rain, a dead crane, the first flare
    y = FL[0]; crane(D, 330, fl(0, 330), 150, 130); mech(D, 640, fl(0, 640)+2, 120); mech(D, 1080, fl(0, 1080)+2, 80, 'painted-steel'); bunker(D, 90, fl(0, 90)+4, 110, 62, 1, 'NIGHT CREW', AM); drill(D, 1300, fl(0, 1300), 170); debris(D, 60, 1380, flo[0][20:], 5); string(D, 200, 120, 640, 130, 40, (AM, WH)); D.rect(200, 118, 3, 140, 'steel-pipe').rect(640, 128, 3, 130, 'steel-pipe'); [D.rect(x, fl(0, x)-60, 3, 60, 'steel-pipe') and floodlamp(D, x+1, fl(0, x)-66, WH) for x in (480, 860, 1220)]
    billboard(D, 760, 96, 190, 44, 'DEEP KERNEL', CY, 2, 4); D.rect(800, 140, 4, 120, 'steel-pipe').rect(900, 140, 4, 120, 'steel-pipe')
    P.rect(400, 176, 220, 6, MATTE); gauge(P, 420, 182, fl(0, 420)-29); wire(P, (420, 181), (420, 178), (590, 178), (590, 172), (603, 172)); rockets(P, 604, 172, (CY, MG, AM, CY)); D.rect(404, 182, 4, 80, OXIDE).rect(612, 182, 4, 80, OXIDE); sign(D, 470, 190, 'NO ENTRY', MG, 1)
    # ================= 2 COAL: props, a seam that lights under your feet, slung charges
    for x in range(190, 1390, 96): c = ce(1, x); D.rect(x, c-4, 9, fl(1, x)-c+6, TAR).rect(x-14, c-2, 38, 8, TAR).line([(x+8, c+22), (x+24, c+6)], TAR, 5).line([(x, c+22), (x-14, c+6)], TAR, 5); floodlamp(D, x+48, c+18, AM, 16) if x % 192 else None
    for a, b in ((980, 1180), (560, 760), (260, 420)): f0 = max(int(flo[1][a-40:b-40].max()), 0); [P.rect(q, fl(1, q)+3, 1, 9, 'coal').rect(q, fl(1, q), 1, 2, GRATE) for q in range(a, b)]; P.rect(b-4, fl(1, b-4)+1, 2, 3, 'quick-match')
    for n, x in enumerate((1236, 1130, 1040, 950, 850, 750, 650, 560, 460, 360)): t = max(ce(1, x-12), ce(1, x+12)); pot(P, x, t+2, ('gunpowder', 'gunpowder', 'oil')[n % 3], 25, 12); sense(1, x+32, (x, t+1))
    [D.rect(q, fl(1, q)-14, 26, 10, RUST).rect(q+3, fl(1, q)-4, 4, 4, 'tar-block').rect(q+18, fl(1, q)-4, 4, 4, 'tar-block') for q in (1140, 1180, 1220, 700)]; veins(D, 5, 30, (160, 400, 1200, 110), 'packed-earth', 'coal'); sign(D, 1270, fl(1, 1270)-86, 'SEAM 2', AM, 2)
    # ================= 3 FUNGUS: glass gas cages, spore light, an acid bath
    for x, h, r_ in ((210, 84, 34), (300, 54, 20), (520, 96, 40), (760, 70, 26), (900, 100, 44), (1130, 80, 30), (1260, 56, 22)): mushroom(D, x, fl(2, x)+2, h, r_, 'myco-network', 'tower-fungus', LUMEN)
    [crystal_plant(D, x, fl(2, x), 46, x, 'myco-network', LANT) for x in (260, 430, 660, 1010, 1210, 1330)]; [vines(D, a, a+130, roofed(2, a+60)+20, a, ('nutrient-vein', LUMEN, 'tower-fungus'), 70, 13) for a in range(170, 1380, 170)]
    for a in (380, 820, 1090): P.rect(a, FL[2]+16, 80, 26, 'glazed-lining').rect(a+5, FL[2]+12, 70, 26, 'toxic-sludge'); [P.rect(q, fl(2, q), 1, 4, GRATE) for q in range(a-2, a+82)]; [P.rect(q, fl(2, q)+4, 1, max(FL[2]+12-fl(2, q)-4, 0), 0) for q in range(a+5, a+75)]
    for x, w in ((560, 54), (760, 60), (990, 54)): t = roofed(2, x+w//2, w//2+8)+10; cage(P, x, t+6, w, 34); P.rect(x-6, t-14, w+12, 17, DEEP); P.rect(x-3, t+4, 1, 1, 'glow-plug'); wire(P, (x-3, t-14), (x-3, t+3))
    row = min(roofed(2, x+27, 40) for x in (560, 760, 990))-12; sense(2, 470, (557, row)); wire(P, (557, row), (987, row)); [wire(P, (x-3, row), (x-3, roofed(2, x+w//2, w//2+8)+13)) for x, w in ((560, 54), (760, 60), (990, 54))]; sign(D, 1180, fl(2, 1180)-96, 'DO NOT BREATHE', URAN, 1)
    # ================= 4 FROST: a glass wall, a lava fall into the brine
    for x in range(170, 1390, 34): c = ce(3, x); q = 14+(x*7) % 30; P.poly([(x-7, c-3), (x+7, c-3), (x, c+q)], 'ice') if fl(3, x)-c-q > 62 else None
    [crystals(D, x, fl(3, x)+3, 6, h, x) for x, h in ((220, 60), (430, 90), (700, 70), (930, 100), (1180, 76), (1340, 50))]; [crystals(D, x, ce(3, x)-2, 5, 50, x, up=False) for x in (330, 560, 820, 1060, 1270)]
    P.rect(1016, ce(3, 1020)-6, 9, fl(3, 1020)-ce(3, 1020)+10, 'shatter-panel'); row = roofed(3, 1080, 90)-14; sense(3, 1150, (1012, row)); wire(P, (1012, row), (1012, ce(3, 1012)+8), (1014, ce(3, 1012)+8)); P.rect(1015, ce(3, 1012)+9, 1, 1, 'glow-plug')
    P.rect(560, FL[3]+12, 160, 40, 'glazed-lining').rect(566, FL[3]+8, 148, 38, 'brine'); [P.rect(q, fl(3, q), 1, 4, GRATE) for q in range(558, 722)]; [P.rect(q, fl(3, q)+4, 1, max(FL[3]+8-fl(3, q)-4, 0), 0) for q in range(566, 714)]
    tx = 620; t = roofed(3, tx, 70)-60; c, wy = hopper(P, tx-40, t, 80, 34, 'lava', 12, 'firebrick'); P.rect(c-6, t+34, 12, ce(3, c)-t-30, 'shutter-slat').rect(c-6, ce(3, c)-1, 12, 3, 0); sense(3, 800, (c, wy))
    [P.rect(q, fl(3, q), 14, 3, 'powder-sieve') for q in range(604, 640, 14)]; sign(D, 880, fl(3, 880)-90, 'COLD STORE', CY, 2)
    # ================= 5 FLOOD: the cistern lets go behind you; sodium goes in ahead
    bundle(D, 160, 1390, roofed(4, 700, 500)+10, 3, 7); [turbine(D, x, fl(4, x)+3, 90, 62, g) for x, g in ((280, CY), (640, AM), (980, CY))]; [gear(D, x, fl(4, x)-50, r_) for x, r_ in ((470, 34), (860, 26), (1180, 38))]; [fan(D, x, ce(4, x)+36, 20) for x in (560, 1080)]
    t = roofed(4, 330, 110)-72; c, wy = dump(P, 230, t, 200, 46, 'water'); P.rect(230, t+48, 200, max(ce(4, q) for q in range(230, 430))-t-46, 0); sense(4, 480, (c, wy))
    P.rect(860, FL[4]+14, 130, 34, BOARD).rect(866, FL[4]+10, 118, 32, 'water'); [P.rect(q, fl(4, q), 1, 4, GRATE) for q in range(858, 992)]; [P.rect(q, fl(4, q)+4, 1, max(FL[4]+10-fl(4, q)-4, 0), 0) for q in range(866, 984)]; [P.rect(q, fl(4, q), 1, 4, 'powder-sieve') for q in range(900, 950)]
    t = roofed(4, 925, 60)-44; c, wy = dump(P, 895, t, 60, 22, 'sodium'); P.rect(895, t+24, 60, max(ce(4, q) for q in range(895, 955))-t-22, 0); sense(4, 1060, (c, wy)); sign(D, 1250, fl(4, 1250)-90, 'WET SECTION', CY, 1); spine(B, 1330, 1170, 34, 150)
    # ================= 6 SLAG: fire falling from the roof all the way back
    for a, b in ((1040, 1210), (640, 850), (260, 430)): [P.rect(q, fl(5, q)+6, 1, 12, 'firebrick').rect(q, fl(5, q)+5, 1, 7, 'lava').rect(q, fl(5, q)+4, 1, 1, 0).rect(q, fl(5, q), 1, 4, GRATE) for q in range(a, b)]
    for k, x in enumerate((1260, 1160, 1060, 960, 860, 760, 660, 560, 460, 350)):
        t = max(ce(5, x-12), ce(5, x+12))+1
        if k % 3 == 2: curtain(P, x, t+1, 44, 'thermite-brick', 5); sense(5, x+24, (x-2, t+1))
        else: pot(P, x, t+1, ('oil', 'gunpowder')[k % 3], 27, 13); sense(5, x+34, (x, t))
    [gear(D, x, fl(5, x)-44, r_) for x, r_ in ((560, 40), (930, 30))]; [crane(D, x, fl(5, x), 92, 70, RUST, 30) for x in (460, 1080)]; [D.rect(x, fl(5, x)-44, 40, 46, 'firebrick').rect(x+5, fl(5, x)-38, 30, 34, 'broad-oak').ell(x+20, fl(5, x)-14, 12, 9, 'molten-glass') for x in (220, 700, 1240)]; sign(D, 1170, fl(5, 1170)-92, 'SLAG RAIN', AM, 2)
    # ================= 7 THE KERNEL
    y = FL[6]; reactor(D, 800, y-118, 84); [bundle(D, a, b, y-210, 3, a) for a, b in ((150, 660), (940, 1400))]; [crystals(D, x, fl(6, x)+3, 7, h, x, URAN, WH) for x, h in ((230, 80), (430, 60), (1130, 90), (1300, 60))]; [servers(D, x, fl(6, x)+3, 5, 90) for x in (300, 540, 1000, 1180)]
    top = y-206; P.rect(240, top, 1130, 7, MATTE); wire(P, (246, top+3), (1364, top+3))
    gauge(P, 260, top+7, fl(6, 260)-29); wire(P, (260, top+6), (260, top+3)); yy = neon(P, 420, top-34, 'KERNEL', LG, 4); wire(P, (416, top+3), (416, yy), (419, yy)); P.rect(1000, top-8, 230, 2, MATTE); y2 = neon(P, 1010, top-34, 'UNLOCKED', LA, 3); wire(P, (1006, top+3), (1006, y2), (1009, y2))
    for x in (640, 930): wire(P, (x-1, top+3), (x-1, top+12)); rockets(P, x, top+12, (CY, MG, AM, CY, MG))
    for x in (360, 500, 1080, 1220): wire(P, (x, top+3), (x, top+9)); pot(P, x, top+10)
    P.rect(1366, top, 40, 7, MATTE); door(D, 1420, fl(6, 1420), 40, 62, haz=True)
    m.ride('gyrocube', 'Winds up, launches, bursts once in the air and rolls up walls.'); m.ride('arcadelander', 'Fly it down. Quick turns and a strong airbrake.'); m.ride('monowheel', 'One wheel, all balance.')
    m.actor('acrobat', 120, FL[0]-24); S = lambda k, x, label, brief, w=70: m.step(label, x-w//2, fl(k, x)-96, w, 100, brief)
    S(0, 1180, 'Into the scrap', 'Run right. Something will salute.'); S(1, 1000, 'Light the seam', 'Left now. The roof burns, then the floor.'); S(2, 700, 'Hold your breath', 'Glass cages, bad air. One touch sets off three.'); S(3, 940, 'Through the ice', 'The wall is only glass. Keep left.'); S(3, 460, 'Past the lava fall', 'Fire into brine. Do not wait to look.')
    S(4, 640, 'Outrun the cistern', 'It empties behind you.'); S(4, 1140, 'Sodium', 'Over the grate, then look back.'); S(5, 900, 'Slag rain', 'All the way left. Do not stop.'); S(5, 230, 'Out of the fire', 'Last drop.'); S(6, 800, 'The kernel', 'Say hello to the machine.'); S(6, 1330, 'Unlocked', 'It was waiting for you.')
    m.fx('rain', 'F', 0, 0, W, 300, (.6, .75, .95, .5), 90, 62., .5, (.18, 1.)); m.fx('dust', 'B', 40, 400, 1450, 120, (1., .7, .4, .4), 30, 6., .4, (-.4, .3)); m.fx('haze', 'B', 40, 660, 1450, 120, (.6, .3, .9, .3), 14, 5., .4, (1., 0.)); m.fx('haze', 'B', 40, 930, 1450, 110, (.5, .85, 1., .3), 14, 4., .4, (-1., 0.)); m.fx('steam', 'D', 860, 1230, 140, 70, (.8, .95, 1., .5), 20, 14., .5, (0., -1.)); m.fx('machinery', 'B', 40, 1430, 1450, 130, (1., .6, .2, .7), 40, 18., .6, (.2, -1.)); m.fx('haze', 'B', 40, 1700, 1450, 160, (.4, 1., .5, .3), 16, 5., .45, (1., 0.))
    m.view = [20, 60, 480, 270]; return m
_go = lambda k, until, t=900, **q: dict(keys=['D' if k % 2 == 0 else 'A'], until=until, max=t, unstick=True, **q)
R = [[_go(k, 'x>1436' if k % 2 == 0 else 'x<98', 2600, shot=f'k{k}'), dict(keys=[], until=f'y>{FL[k+1]-60}', max=400)] for k in range(6)]+[[_go(6, 'x>800', 900, shot='k6'), _go(6, 'x>1340', 700), dict(keys=[], max=300, shot='k7')]]
DRIVE = sum(R, []); LEGS = {'act': ((1420, FL[1]-24), [_go(1, 'x<1000', shot='s1'), _go(1, 'x<700', shot='s2'), _go(1, 'x<420', shot='s3')]), 'rain': ((1420, FL[5]-24), [_go(5, 'x<1000', shot='s1'), _go(5, 'x<700', shot='s2'), _go(5, 'x<420', shot='s3')]), **{f'g{k}': ((1420 if k % 2 else 110, FL[k]-24), [_go(k, 'x>780' if k % 2 == 0 else 'x<760', 900, shot='mid')]+R[k]) for k in range(7)}}
