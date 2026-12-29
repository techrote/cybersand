"""REACTOR RUN: fly the coolant trench, circle a live core, and leave by the roof while the building lets go.
intake > turbine hall > the drop > flooded trench > the core > the stack"""
from props import *
W, H = 2048, 1152; A1, A2, A3 = (150, 360), (520, 730), (860, 1090)      # each lane: roof, floor
def draw():
    m = Map('reactor', 'Reactor Run', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. W thrusts, A and D turn, Shift is the airbrake, C lets it drift.'; m.fog, m.par = .28, .4; m.lighting = dict(ambient=.5, light=1.2, relief=1.1, shadow=.85, mirror=1.)
    m.ride('jetbarrel', 'A barrel with far too much jet. Same keys, twice the opinion.'); m.ride('pxf_wisp', 'Hover craft with attitude assist. The calm way round.'); m.ride('rocketblade', 'All thrust, no manners. A and D slide it, W climbs.'); m.ride('gyrocube', 'No wings at all. Grip the walls and burst the gaps.')
    F.rect(0, 0, W, H, DEEP); F.rect(0, 0, W, 140, 'memory-mesh'); skyline(F, 150, 31, 40, 120, 'fire-char', lit=.14)
    P.rect(0, 0, W, H, DEEP); strata(P, 380, 520, 61, DEEP, BASALT, .5, 14, 30); strata(P, 740, 860, 62, DEEP, 'slate', .5, 14, 30); pockets(P, 12, 20, (30, 390, 1980, 110), DEEP); veins(P, 41, 12, (30, 750, 1980, 100), DEEP, URAN, 6, WH)
    for a, b in (A1, A2, A3): P.rect(40, a, 1968, b-a, 0); P.rect(40, a-8, 1968, 8, MATTE).rect(40, b, 1968, 8, MATTE); [P.rect(x, a-8, 3, 8, OXIDE).rect(x, b, 3, 8, OXIDE) for x in range(60, 2000, 64)]
    P.rect(1880, A1[1], 128, A2[0]-A1[1], 0).rect(40, A2[1], 128, A3[0]-A2[1], 0); [P.rect(x, y, 6, 130, HAZ) for x, y in ((1874, A1[1]+8), (168, A2[1]+8))]
    def throat(k, x, top, bot, w=26):
        """a bulkhead with a hole in it"""
        a, b = (A1, A2, A3)[k]; P.rect(x, a, w, top-a, MATTE).rect(x, bot, w, b-bot, MATTE).rect(x-3, top-6, w+6, 6, HAZ).rect(x-3, bot, w+6, 6, HAZ); [D.rect(x+4, y, w-8, 3, AM) for y in list(range(a+12, top-12, 20))+list(range(bot+14, b-6, 20))]
    def sense(k, x, *to, up=14):
        a = (A1, A2, A3)[k][0]; eye(P, x, a); row = a-up; wire(P, (x, a-3), (x, row)); [wire(P, (x, row), (q, row), (q, r)) for q, r in to]
    lights = lambda k, cs, step=150: [floodlamp(D, x, (A1, A2, A3)[k][0]+14, cs[i % len(cs)], 14) for i, x in enumerate(range(90, 1990, step))]
    # ---- 1 intake and turbine hall
    a, b = A1; B.rect(40, a, 1968, b-a, SOOT); [B.rect(x, a+8, 84, b-a-16, 'signal-lamp@lamp-amber' if False else MATTE) for x in range(60, 1980, 110)]; [turbine(D, x, b, 150, 110, c) for x, c in ((470, CY), (900, AM), (1330, CY))]; [fan(D, x, a+50, 30) for x in (420, 700, 1120, 1560)]; bundle(D, 40, 2008, a+4, 2, 5); lights(0, (WH, AM)); sign(D, 80, a+36, 'INTAKE', CY, 3); [gear(D, x, b-50, q) for x, q in ((730, 40), (1190, 46), (1640, 52))]
    P.rect(60, b-10, 130, 10, SOOT).rect(60, b-10, 130, 3, HAZ)
    throat(0, 330, a+60, b-60); throat(0, 780, a+30, b-100); throat(0, 1250, a+110, b-20); throat(0, 1600, a+58, b-62)
    for x, load, w in ((560, 'sodium', 60), (1010, 'gunpowder', 60)): c, t = dump(P, x, a-46, w, 34, load); P.rect(x, a-10, w, 12, 0); sense(0, x-40, (c, a-60) if False else (c, t), up=60)
    P.rect(560, b-2, 90, 30, 'glazed-lining').rect(566, b, 78, 24, 'water').rect(566, b-2, 78, 3, 0); [P.rect(x, b-3, 40, 3, 'thatch').rect(x+18, b-4, 2, 1, 'ember-bloom') for x in (1010, 1050)]
    for n, x in enumerate((1380, 1460, 1540, 1700, 1780)): curtain(P, x, a+1, 60, ('magnesium-plate', 'thermite-brick')[n % 2], 5); sense(0, x-20, (x-2, a+1))
    q = neon(P, 1660, a+90, 'DOWN', LR, 4) if False else None; sign(D, 1700, b-60, 'DOWN >', AM, 3)
    # ---- 2 coolant trench, back left: it floods as you go
    a, b = A2; B.rect(40, a, 1968, b-a, 'glazed-lining'); [B.rect(x, a, 24, b-a, MATTE) for x in range(120, 1980, 170)]; [pipe(D, [(40, y), (2008, y)], mm, t) for y, mm, t in ((a+20, 'copper-pipe', 14), (a+40, 'steel-pipe', 10), (b-24, 'verdigris-copper', 16))]; lights(1, (CY, MG, CY), 130); sign(D, 1500, a+70, 'COOLANT', CY, 4); [spine(B, x, a, 34, b-a) for x in (1230, 640)]
    P.rect(200, b-30, 1640, 30, SOOT).rect(206, b-30, 1628, 26, 0).rect(206, b-18, 1628, 14, 'water'); [D.line([(x, b-18), (x+3, b-44), (x-2, b-70)], 'giant-kelp', 3) for x in range(260, 1800, 90)]          # dressing: real kelp would grow shut
    throat(1, 1650, a+50, b-80); throat(1, 1150, a+90, b-50); throat(1, 760, a+30, b-110); throat(1, 380, a+80, b-60)
    for x, load, w, h in ((1740, 'water', 90, 40), (1400, 'sodium', 60, 26), (1000, 'water', 110, 40), (520, 'sodium', 60, 26)): c, t = dump(P, x, a-h-12, w, h, load); P.rect(x, a-10, w, 12, 0); sense(1, x+w+24, (c, t), up=h+26)
    for x in (1560, 1300, 900, 660): cage(P, x, a+14, 56, 30, 'fuel-gas'); P.rect(x+22, a, 12, 9, MATTE); sense(1, x+76, (x-4, a+14)); P.rect(x-4, a+15, 1, 1, 'glow-plug')
    # ---- 3 the core, right again: round it, not through it
    a, b = A3; B.rect(40, a, 1968, b-a, OBSID); [B.rect(x, a, 40, b-a, 'slate') for x in range(70, 1990, 90)]; lights(2, (LG if False else WH, CY), 210); [servers(D, x, b, 6, 100) for x in (220, 420, 1420, 1640)]; [bundle(D, p, q, a+4, 2, p) for p, q in ((180, 760), (1240, 1900))]
    cx, cy = 1000, (a+b)//2; P.ell(cx, cy, 58, 58, MATTE).ell(cx, cy, 52, 52, 'glazed-lining').ell(cx, cy, 46, 46, URAN).ell(cx, cy, 24, 24, 'phosphor-panel').ell(cx, cy, 11, 11, WH); [P.poly([(cx+58*np.cos(t-.12), cy+58*np.sin(t-.12)), (cx+58*np.cos(t+.12), cy+58*np.sin(t+.12)), (cx+72*np.cos(t), cy+72*np.sin(t))], OXIDE) for t in np.arange(0, 6.2, .785)]; D.line([(cx, a), (cx, b)], 'cable-bundle', 5)
    throat(2, 300, a+70, b-90); throat(2, 640, a+110, b-40); throat(2, 1360, a+60, b-90); top = a-16
    for x in (820, 900, 1090, 1170): pot(P, x, a+1, ('gunpowder', 'oil')[(x//10) % 2], 27, 13); sense(2, x-30, (x, a))
    P.rect(1460, a+66, 330, 3, MATTE); q = neon(P, 1470, a+42, 'MELTDOWN', LR, 5) if False else neon(P, 1470, a+38, 'MELTDOWN', LR, 4); sense(2, 1430, (1452, a+4), up=20); wire(P, (1452, a+4), (1452, q), (1469, q)); P.rect(1449, a, 3, q-a+2, MATTE)
    for n, x in enumerate((1500, 1590, 1680, 1770)): curtain(P, x, a+1, 34, 'magnesium-plate', 4); wire(P, (1452, a-20), (x-2, a-20), (x-2, a+1))
    # ---- 4 the stack: straight up through everything, out over the city
    P.rect(1888, 60, 112, A3[0]-60, 0); [P.rect(x, 60, 8, A3[0]-60, KILN) for x in (1880, 2000)]; B.rect(1888, 0, 112, A3[0], KILN); [B.rect(1896, y, 96, 3, OXIDE) for y in range(80, A3[0], 46)]; P.rect(0, 0, W, 60, 0); P.rect(0, 60, 1880, 4, PALE); P.rect(1880, 60, 128, A1[0]-60, 0); P.rect(1880, 60, 8, A1[0]-60, KILN).rect(2000, 60, 8, A3[0]-60, KILN)
    P.rect(1888, A1[0]-8, 112, 8, 0).rect(1888, A1[1], 112, 8, 0).rect(1888, A2[0]-8, 112, 8, 0).rect(1888, A2[1], 112, 8, 0).rect(1888, A3[0]-8, 112, 8, 0)
    [P.rect(1880, p, 8, q-p, 0).rect(1880, p-4, 8, 4, HAZ).rect(1880, q, 8, 4, HAZ) for p, q in (A1, A2)]     # both lanes open into the stack
    P.rect(1888, A2[1]+4, 112, 4, 'shatter-panel'); sense(2, 1850, (1882, A2[1]+6), up=16); P.rect(1882, A2[1]+6, 5, 1, SYN).rect(1887, A2[1]+6, 1, 1, 'glow-plug'); sign(D, 1902, A3[0]-60, 'UP', LG if False else CY, 4)
    for x in (300, 700, 1100, 1500): rockets(P, x, 50, (CY, MG, AM, CY, MG)); wire(P, (x-2, 57), (x-2, 50), (x-1, 50))
    P.rect(200, 57, 1690, 1, SYN).rect(200, 58, 1690, 2, MATTE); eyex = 1870; P.rect(1872, 20, 128, 5, MATTE); eye(P, 1944, 25); wire(P, (1944, 22), (1944, 19), (1868, 19), (1868, 57)); P.rect(1864, 14, 140, 4, MATTE).rect(1864, 14, 3, 43, MATTE); q = neon(P, 1560, 30, 'CLEAN AIR', LG, 2); wire(P, (1556, 57), (1556, q), (1559, q))
    m.actor('arcadelander', 120, A1[1]-24); S = lambda k, x, label, brief, w=90: m.step(label, x-w//2, (A1, A2, A3)[k][0], w, (A1, A2, A3)[k][1]-(A1, A2, A3)[k][0], brief)
    S(0, 480, 'Through the intake', 'Up, then lean right. Mind the bulkhead.'); S(0, 1120, 'Turbine hall', 'High gap, then low gap.'); S(0, 1840, 'White curtain', 'It burns behind you.'); S(1, 1820, 'The drop', 'Down the shaft, then left.'); S(1, 1050, 'Outfly the flood', 'Sodium and water. You know how this goes.'); S(1, 250, 'End of the trench', 'Down again.')
    S(2, 760, 'The core', 'Right. Go round it. Over or under.'); S(2, 1420, 'Meltdown', 'That was you.'); m.step('Up the stack', 1890, 560, 108, 80, 'Straight up. The glass is already going.'); m.step('Clean air', 1890, 24, 108, 60, 'Look back.')
    m.fx('rain', 'F', 0, 0, W, 150, (.6, .75, .95, .4), 40, 60., .4, (.2, 1.)); m.fx('machinery', 'B', 60, A1[0], 1800, 200, (1., .8, .4, .6), 40, 20., .5, (1., .1)); m.fx('steam', 'D', 240, A2[1]-60, 1500, 50, (.7, .95, 1., .5), 30, 14., .5, (0., -1.)); m.fx('haze', 'B', 40, A3[0], 1960, 220, (.4, 1., .5, .35), 20, 6., .5, (1., 0.)); m.fx('beacon', 'D', 1300, A3[0]+10, 560, 20, (1., .2, .2, .9), 5, 3., .7, (0., 1.))
    m.view = [40, 130, 480, 270]; return m
FA = [(150, 280, 30), (270, 255, 14), (400, 255), (640, 250), (735, 222, 12), (850, 222, 20), (1040, 260), (1195, 300, 14), (1330, 300, 24), (1480, 270), (1555, 254, 14), (1680, 254), (1900, 262), (1945, 330)]
FB = [(1945, 560), (1850, 618), (1740, 610, 22), (1600, 612, 22), (1400, 640), (1220, 645, 20), (1100, 645, 20), (860, 588, 20), (720, 586, 20), (500, 630), (440, 636, 20), (330, 638, 20), (150, 640), (105, 730)]
FC = [(110, 900), (190, 965), (260, 962, 20), (380, 964, 20), (560, 1000), (610, 1012, 18), (720, 1012, 18), (860, 930), (1000, 898, 24), (1140, 930), (1300, 956, 20), (1420, 958, 20), (1700, 975), (1900, 975), (1944, 900)]
FD = [(1944, 640), (1944, 300), (1944, 60, 30), (1944, 36, 30)]
fl = lambda pts, shot, lim=1500: dict(fly=pts, limit=lim, shot=shot, speed=90)
DRIVE = [fl(FA[:5], 'r1'), fl(FA[5:9], 'r2'), fl(FA[9:], 'r3'), fl(FB[:6], 'r4'), fl(FB[6:10], 'r5'), fl(FB[10:], 'r6'), fl(FC[:7], 'r7'), fl(FC[7:10], 'r8'), fl(FC[10:], 'r9'), fl(FD[:2], 'ra'), fl(FD[2:], 'rb'), dict(keys=['W'], max=40), dict(keys=[], max=60, shot='rc')]
LEGS = dict(a=((120, A1[1]-24), DRIVE[:3]), b=((1945, 430), DRIVE[3:6]), c=((105, 800), DRIVE[6:]))
