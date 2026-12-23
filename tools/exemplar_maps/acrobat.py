"""NULL GARDEN: a biology lab built into a cavern, run from the roof to the drowned crypt. Right, left, right, left, right.
roof gaps > glass roof > ceiling vat bursts behind you > silk bridge > burning greenhouse > timed door > powder and power > stepping stones"""
from art import *
W, H = 2048, 1536; X0, X1 = 30, 2018
FL = [340, 610, 880, 1150, 1420]
def draw():
    m = Map('nullgarden', 'Null Garden', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. A/D run, Space jumps twice, Shift slides, Shift+Space bullet-jumps at the mouse, C glides.'; m.fog, m.par = .34, .35
    cavern(F, 44, SYN, ('memory-mesh', 'fire-char', DEEP), 900); [mushroom(F, x, y, h, r_) for x, y, h, r_ in ((520, 330, 130, 60), (640, 330, 70, 30), (1290, 330, 170, 76), (1420, 330, 90, 38), (980, 330, 60, 24), (1720, 330, 110, 48))]
    top = 64+rough(W, 14, 30); P.over(top, DEEP); D.over(top+7, ROCK); stalactites(D, 40, 2010, top, 15, DEEP, long=100, w=22, every=46); vines(D, 40, 2000, 66, 16, long=120, every=16)
    P.rect(0, 0, X0, H, DEEP).rect(X1, 0, W-X1, H, DEEP)
    r = rng(8)
    def floor(k, holes=(), t=16):
        y = FL[k]; P.rect(X0, y, X1-X0, t, SOOT).rect(X0, y, X1-X0, 4, PALE); [P.rect(q, y+4, 1, t-4, MATTE) for q in range(X0+50, X1, 64)]
        for a, b in holes: P.rect(a, y, b-a, t, 0); P.rect(a-3, y, 3, t, HAZ).rect(b, y, 3, t, HAZ)
        return y
    def stack(k, bays, wall=MATTE, panel='signal-lamp', h=250):
        """the rooms on floor k, two storeys high: (x, w, lower, upper)"""
        y = FL[k]; B.rect(X0, y-h, X1-X0, h, SOOT)
        for n, (x, w, lo, hi) in enumerate(bays):
            kw = (dict(wall=MATTE, panel='signal-lamp'), dict(wall=KILN, panel=SOOT), dict(wall=SOOT, panel=MATTE))[n % 3]
            if hi: room(B, D, x, y-h, w, h//2-14, hi, x+k, **kw); slab(D, x-4, y-h//2-14, w+8, 9); rail(D, x-4, y-h//2-14, w+8)
            if lo: room(B, D, x, y-h//2-5, w, h//2+5, lo, x+k+7, **kw)
            else: B.rect(x, y-h, w, h-8, 0)                  # an open bay: the cavern shows through
            B.rect(x+w, y-h, 14, h, BOARD); D.rect(x+w-3, y-h+6, 20, 5, OXIDE)
    # ================= ROOF, right
    y = floor(0, ((430, 500), (780, 856), (1180, 1262), (1880, 1990)))
    for x in (150, 700, 1100, 1520): D.rect(x, y-60, 3, 60, 'steel-plate').rect(x-10, y-52, 23, 2, 'steel-plate').rect(x-1, y-64, 5, 5, MG)
    rail(D, X0, y, 396); rail(D, 503, y, 276); rail(D, 860, y, 316); rail(D, 1266, y, 610); skull(D, 1690, y-26, 250); ribs(D, 1712, y, 7, 130); [crystal_plant(D, x, y, 60, x) for x in (330, 560, 930, 1040, 1360, 1480)]; [crate(D, x, y, 22, 18, c) for x, c in ((210, 'brass-panel'), (234, 'rusted-steel'), (640, 'painted-steel'))]
    vat(D, 300, y, 40, 90, 4, thing='small') if False else None; sign(D, 70, y-110, 'NULL GARDEN', CY, 3); D.rect(80, y-86, 3, 86, 'steel-pipe').rect(270, y-86, 3, 86, 'steel-pipe'); waterfall(F, 840, 40, 26, 420, 9)
    # glass roof: the plate cracks the skylight you are standing on
    P.rect(1880, y, 110, 16, 0).rect(1880, y, 110, 3, 'shatter-panel').rect(1990, y-90, 28, 106, SOOT); P.rect(1930, y-90, 60, 8, SOOT); gauge(P, 1950, y-82, y-28); wire(P, (1950, y-83), (1950, y-86), (1992, y-86), (1992, y+2)); P.rect(1991, y+2, 1, 1, SYN).rect(1990, y+3, 1, 1, 'glow-plug'); P.rect(1989, y+3, 1, 1, 0); sign(D, 1800, y-70, 'NO ROOF ACCESS', MG, 1)
    # ================= 1 BIOLAB, left: the vat in the ceiling goes once you are past
    y = FL[1]; stack(1, ((60, 260, 'lab', 'store'), (340, 250, 'doors', 'control'), (610, 230, 'lab', 'lab'), (860, 260, None, None), (1140, 340, 'doors', None), (1500, 230, 'lab', 'control'), (1750, 250, 'store', 'garden'))); floor(1, ((60, 150), (562, 656)))
    P.rect(1140, y-254, 340, 14, SOOT).rect(1140, y-240, 14, 116, SOOT).rect(1466, y-240, 14, 116, SOOT).rect(1154, y-240, 312, 112, 'toxic-sludge').rect(1154, y-240, 312, 10, 0).rect(1140, y-128, 340, 4, 'shatter-panel').rect(1140, y-128, 14, 12, SOOT).rect(1466, y-128, 14, 12, SOOT)
    [D.ell(q, y-110+(q*7) % 9, 9, 6, 'uranium-glass') for q in range(1170, 1460, 40)]; sign(D, 1244, y-104, 'SPECIMEN 0', LG if False else 'branchite', 2); gauge(P, 1090, y-124, y-28); P.rect(1060, y-132, 80, 8, SOOT); wire(P, (1090, y-125), (1090, y-128), (1138, y-128)); P.rect(1139, y-127, 1, 1, 'glow-plug').rect(1139, y-126, 1, 1, 0)
    vat(D, 900, y, 180, 226, 5); [pipe(D, [(q, y-250), (q, y-8)], t=9) for q in (872, 1106)]
    # a silkling starts across the pit when the map starts, and has laid a bridge by the time you arrive
    P.rect(556, y+16, 4, 60, SOOT).rect(660, y+16, 4, 60, SOOT).rect(556, y+76, 108, 6, SOOT); P.rect(556, y+60, 108, 16, 'acid') if False else P.rect(560, y+56, 100, 20, 'brine'); [P.rect(q, y+50, 1, 26, 'desalt-reed') for q in range(570, 656, 11)]
    P.rect(660, y-124, 130, 8, SOOT); P.rect(655, y, 1, 1, 'silkling'); P.rect(556, y+1, 6, 15, SOOT); yy = neon(P, 676, y-100, 'JUMP', LR, 3); gauge(P, 770, y-116, y-28); wire(P, (770, y-117), (770, y-120), (752, y-120), (752, yy), (747, yy)); P.rect(670, yy+1, 84, 3, MATTE)
    # ================= 2 GREENHOUSE, right: fire on the benches, tanks above
    y = FL[2]; stack(2, ((60, 300, 'store', 'lab'), (380, 330, 'garden', None), (730, 330, 'garden', None), (1080, 330, 'garden', None), (1430, 260, 'lab', 'control'), (1710, 290, 'doors', 'store'))); floor(2, ((1900, 1990),)); P.rect(384, y-1, 1026, 1, MOSS)
    for q in range(420, 1380, 40): P.rect(q, y-2, 1, 1, 'ember-bloom')
    P.rect(300, y-124, 80, 8, SOOT); gauge(P, 340, y-116, y-28); P.rect(380, y-96, 1000, 3, SILVER).rect(380, y-104, 1000, 8, 'thatch'); P.rect(376, y-124, 1010, 6, SOOT); wire(P, (340, y-117), (340, y-121), (374, y-121), (374, y-104)); P.rect(375, y-103, 1, 1, 'glow-plug').rect(376, y-103, 4, 1, 'quick-match').rect(376, y-105, 200, 1, 'quick-match').rect(376, y-104, 1, 1, 'quick-match')
    wire(P, (374, y-121), (374, y-198), (1160, y-198)); [P.rect(q, y-198, 6, 1, 'delay-cell') for q in (400, 740, 1000)]
    for k, q in enumerate((640, 900, 1160)): P.rect(q-60, y-190, 120, 66, SOOT).rect(q-54, y-186, 108, 58, 'water').rect(q-6, y-186, 12, 1, 'shutter-cell').rect(q-6, y-185, 12, 68, 'shutter-slat').rect(q-6, y-124, 12, 6, 'shutter-slat').rect(q, y-198, 1, 12, SYN)
    # ================= 3 POWER, left: two gauges and one door, then the powder line
    y = FL[3]; stack(3, ((60, 230, 'store', 'control'), (310, 300, 'control', 'store'), (630, 280, None, None), (930, 300, 'control', 'control'), (1250, 260, 'store', 'lab'), (1530, 220, 'doors', 'store'), (1770, 230, 'lab', 'control'))); floor(3, ((56, 150),))
    [servers(D, q, y, 4, 70) for q in range(960, 1220, 80)]; P.rect(1230, y-124, 330, 8, SOOT); gauge(P, 1520, y-116, y-28); gauge(P, 1430, y-116, y-28); P.rect(1465, y-132, 30, 8, MATTE).rect(1474, y-122, 1, 3, 'pair-cell'); wire(P, (1520, y-117), (1520, y-121), (1475, y-121)); wire(P, (1430, y-117), (1430, y-121), (1473, y-121)); wire(P, (1474, y-123), (1474, y-134), (1253, y-134), (1253, y-117)); P.rect(1240, y-116, 26, 40, SOOT).rect(1236, y-76, 34, 6, BAND).rect(1250, y-70, 6, 1, 'shutter-cell').rect(1250, y-69, 6, 69, 'shutter-slat').rect(1253, y-117, 1, 47, SYN); sign(D, 1380, y-92, 'SPRINT', AM, 2); lamp(P, 1290, y-108, LG, top=True); wire(P, (1294, y-110), (1294, y-134))
    [mushroom(F, q, y+40, h, r_) for q, h, r_ in ((700, 190, 60), (820, 130, 40), (640, 100, 30))]; F.rect(620, y-60, 300, 80, DEEP) if False else None; eggs(D, 660, y, 5, 9, 30); web(D, 720, y-250, 700, y, 3, n=3, t=7)
    P.rect(330, y-124, 520, 8, SOOT); gauge(P, 820, y-116, y-28); wire(P, (820, y-117), (820, y-121), (790, y-121)); P.rect(787, y-122, 3, 3, 'charge-bank')
    for k, q in enumerate((740, 640, 540, 440)): P.rect(q-9, y-104, 19, 3, MATTE).rect(q-9, y-112, 3, 8, MATTE).rect(q+7, y-112, 3, 8, MATTE).rect(q-6, y-109, 13, 5, 'gunpowder')
    P.rect(757, y-121, 30, 1, 'metal').rect(757, y-120, 1, 10, 'metal').rect(748, y-110, 10, 1, 'metal'); wire(P, (790, y-121), (790, y-126), (426, y-126)); [wire(P, (q-14, y-126), (q-14, y-111)) for q in (640, 540, 440)]; [P.rect(q-13, y-110, 1, 1, 'glow-plug').rect(q-12, y-110, 6, 1, 'quick-match').rect(q-9, y-110, 3, 1, 'quick-match') for q in (640, 540, 440)]
    yy = neon(P, 640, y-92, 'RUN', LR, 4) if False else None
    # ================= 4 CRYPT, right: stepping stones over black water; the sign wakes at the end
    y = FL[4]; B.rect(X0, y-250, X1-X0, 250, DEEP); F.rect(0, y-254, W, 300, 'verdigris-copper') if False else None; [B.poly([(q, y), (q, y-150), (q+20, y-200), (q+60, y-232), (q+100, y-200), (q+120, y-150), (q+120, y)], KILN) for q in range(60, 1960, 170)]; [B.poly([(q+12, y), (q+12, y-146), (q+30, y-188), (q+60, y-216), (q+90, y-188), (q+108, y-146), (q+108, y)], 'glazed-lining' if (q//170) % 3 == 1 else SOOT) for q in range(60, 1960, 170)]
    [column(D, q, y-250, 250, 22, BOARD) for q in range(190, 1960, 170)]; vines(D, 60, 2000, y-250, 33, ('nutrient-vein', 'branchite', 'lattice-tree'), 90, 18); [crystal_plant(D, q, y-1, 70, q, 'giant-kelp', 'spiral-coral') for q in (250, 640, 1010, 1330, 1690)]
    P.rect(X0, y, X1-X0, H-y, DEEP); P.rect(420, y, 1240, 70, 0).rect(420, y+8, 1240, 62, 'water'); stones = [420+k*96 for k in range(1, 13)]
    for q in stones: P.rect(q-22, y, 44, 6, DRESS).rect(q-16, y+6, 32, 64, SOOT)
    P.rect(X0, y, 390, 6, DRESS).rect(1660, y, X1-1660, 6, DRESS); [P.rect(q+40, y+66, 1, 4, 'tide-kelp') for q in stones[::2]]
    for k, q in enumerate(stones[1::3]): P.rect(q-1, y-126, 3, 3, MATTE) if False else None
    P.rect(1700, y-250, 300, 10, SOOT); gauge(P, 1740, y-240, y-28); P.rect(1760, y-114, 236, 3, MATTE); yy = neon(P, 1768, y-142, 'SIGNAL OUT', LG, 3); wire(P, (1740, y-241), (1740, y-246), (1756, y-246), (1756, yy), (1767, yy)); door(D, 1930, y, 40, 60, haz=True)
    # ---- rooms the lab uses as ceilings: every floor slab also has its own ceiling line
    m.actor('acrobat', 110, 340-14); S = lambda k, x, label, brief, w=70: m.step(label, x-w//2, FL[k]-110, w, 108, brief)
    S(0, 560, 'First gap', 'Run right. Space to jump.'); S(0, 1320, 'Third gap', 'Space again in the air jumps twice.'); S(1, 1800, 'Through the glass', 'Stand on the skylight. It will not hold.', 120); S(1, 980, 'Past specimen 0', 'It comes down behind you. Do not stop.'); S(1, 500, 'Over the brine', 'Jump the pit at a run.')
    S(2, 700, 'Into the greenhouse', 'The blinds burn, the buds wake.'); S(2, 1560, 'Under the sprinklers', 'The roof tanks open one by one.'); S(3, 1180, 'Sprint door', 'Two gauges in under two seconds, or it stays shut.'); S(3, 380, 'Powder line', 'Keep left while it goes off above you.'); S(4, 1700, 'Stepping stones', 'Twelve stones, black water.'); S(4, 1880, 'Signal out', 'You made it.')
    m.fx('haze', 'B', 30, 90, 1980, 240, (.4, .8, 1., .3), 14, 5., .35, (1., 0.)); m.fx('steam', 'D', 420, FL[4]-30, 1240, 40, (.5, .9, .9, .4), 26, 9., .4, (0., -1.)); m.fx('dust', 'B', 60, FL[3]-240, 1900, 230, (1., .8, .5, .4), 30, 6., .35, (.3, .4)); m.fx('light_shaft', 'F', 1200, 70, 300, 260, (.6, .9, 1., .4), 4, 3., .5, (0., 1.)); m.fx('beacon', 'D', 140, 270, 1400, 20, (1., .3, .7, .9), 5, 2., .7, (0., 1.))
    m.view = [X0, 130, 480, 270]; return m
R0 = [dict(keys=['D'], hop=[418, 768, 1168], until='x>1935', max=1800, shot='a1'), dict(keys=[], until='y>560', max=500), dict(keys=[], max=60, shot='a2')]
R1 = [dict(keys=['A'], until='x<1000', max=900, shot='a3'), dict(keys=['A'], hop=[668], twice=True, until='x<120', max=1200, shot='a4'), dict(keys=[], until='y>830', max=300)]
R2 = [dict(keys=['D'], until='x>760', max=900, shot='a5'), dict(keys=['D'], until='x>1945', max=1500, shot='a6'), dict(keys=[], until='y>1100', max=300)]
R3 = [dict(keys=['A'], until='x<1180', max=900, shot='a7'), dict(keys=['A'], until='x<430', max=900, shot='a8'), dict(keys=['A'], until='y>1300', max=900)]
R4 = [dict(keys=['D'], hop=[408]+[420+k*96+12 for k in range(1, 13)], until='x>1700', max=1500, shot='a9'), dict(keys=['D'], until='x>1890', max=400), dict(keys=[], max=300, shot='a10')]
DRIVE = R0+R1+R2+R3+R4
LEGS = dict(a=((110, 320), R0), b=((1850, FL[1]-20), R1), c=((90, FL[2]-20), R2), d=((1960, FL[3]-20), R3), e=((90, FL[4]-20), R4))
