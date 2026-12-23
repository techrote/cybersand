"""GRIDLOCK MINE: sixteen linked rooms under a drowned arcology. Tiles, ledges, loot, traps, and an idol that is not yours.
night market > the haul road, with the roof coming down behind you > the hothouse > the vault"""
from props import *
W, H, T = 2048, 1280, 24; FL = [328, 616, 904, 1192]; X0, X1 = 64, 1984; TALL = 186
def draw():
    m = Map('gridlock', 'Gridlock Mine', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. A/D run, Space jumps twice, Shift slides. Take the idol. Run.'; m.fog, m.par = .25, .35; m.lighting = dict(ambient=.52, light=1.2, relief=1.1, shadow=.85, mirror=.9, foliage=1.)
    m.ride('gyrocube', 'Winds up, launches, bursts once in the air and rolls up walls. The best climber.'); m.ride('arcadelander', 'Fly it. Quick turns, strong airbrake; tight but the rooms are made for it.'); m.ride('monowheel', 'One wheel, all balance. For people who like trouble.')
    r = rng(5); MS = (DEEP, BASALT, 'slate', DEEP, 'cobblestone', DEEP, 'steel-plate@steel-scored', KILN); F.rect(0, 0, W, H, DEEP)
    q = noise(W, 300, 3, 1.)
    for j in range(0, H, T):                               # square-cut rock: courses of tiles, with seams of plate and brick
        for i in range(0, W, T): v = value(i, j); P.rect(i, j, T, T, MS[int(v*7.99)]); P.rect(i, j, T, 1, SOOT).rect(i, j, 1, T, SOOT)
    roof = {}
    for k, y in enumerate(FL):                             # four long galleries with a stepped roof and a neck between rooms
        h = TALL
        for i in range(X0, X1, T):
            c = (i-X0)//T; near = c % 20
            h = 114 if near in (0, 19) else int(np.clip(h+int(r.integers(-1, 2))*T, 138, TALL)); roof[k, c] = y-h; P.rect(i, y-h, T, h, 0)
    rf = lambda k, x: roof[k, int(np.clip((x-X0)//T, 0, 79))]; bus = lambda k, n=0: FL[k]-206-6*n
    floor = lambda k, m1=PALE: P.rect(X0, FL[k], X1-X0, 4, m1)
    [floor(k, mm) for k, mm in enumerate((PALE, 'packed-earth', MOSS, GOLD))]
    for k in range(3): a = X1-104 if k % 2 == 0 else X0+8; P.rect(a, FL[k], 96, FL[k+1]-FL[k]-100, 0); P.rect(a-4, FL[k], 4, 16, HAZ).rect(a+96, FL[k], 4, 16, HAZ); [D.rect(a, y, 96, 2, GRATE_) for y in range(FL[k]+30, FL[k+1]-110, 40)]; floodlamp(D, a+48, FL[k]+50, (AM, CY, MG)[k])
    def sense(k, x, n, *to, row=None):
        """ceiling eye; its wire runs through the rock just above, down to each target"""
        t = max(rf(k, x-4), rf(k, x+4)); eye(P, x, t); row = min([t-5]+[b for a, b in to])-2-4*n if row is None else row; wire(P, (x, t-3), (x, row)); [wire(P, (x, row), (a, row), (a, b)) for a, b in to]
    def tank(k, x, w, load, h=30, hot=False):
        """a load over the lane whose mouth is flush with the roof"""
        y = FL[k]-190
        if hot: c, t = hopper(P, x-w//2, y, w, h, load, 12, 'firebrick'); P.rect(c-6, y+h+6, 12, max(rf(k, c)-y-h-6, 0), 0); return c, t
        c, t = dump(P, x-w//2, y, w, h, load); P.rect(x-w//2, y+h+2, w, max(max(rf(k, q) for q in range(x-w//2, x+w//2, 8))-y-h-2, 0), 0); return c, t
    def pit(k, x, w, load, depth=13, shell='firebrick'): P.rect(x-4, FL[k], w+8, depth+12, shell).rect(x, FL[k], w, depth+4, 0).rect(x, FL[k]+4, w, depth, load); return P
    def loot(k, x, up, w=54, seed=0):
        y = FL[k]-up; P.rect(x, y, w, 5, 'steel-plate').rect(x, y, w, 1, GOLD); [D.ell(int(x+6+j*8), y-2-(j*5+seed) % 4, 4, 3, (GOLD, URAN, 'neon-cyan', GOLD)[(j+seed) % 4]) for j in range((w-6)//8)]; D.rect(x+w//2, y+5, 2, 4, OXIDE); return y
    def lit(k, x, c, drop=16): floodlamp(D, x, rf(k, x)+drop, c, drop)
    # ======================================== 0 NIGHT MARKET, right
    y = FL[0]; F.rect(0, 0, W, 330, 'memory-mesh'); B.rect(X0, y-200, X1-X0, 200, KILN)
    for i, kind in enumerate(('market', 'market', 'doors', 'market')): room(B, D, X0+8+i*480, y-150, 464, 150, kind, 40+i, wall=(KILN, SOOT, MATTE, KILN)[i], panel=(SOOT, KILN, 'signal-lamp', SOOT)[i])
    for x, t, c, s in ((150, 'NOODLE BAR', MG, 2), (400, 'TEETH', CY, 3), (640, 'PAWN', AM, 3), (900, 'NO SLEEP', MG, 2), (1190, 'RIG REPAIR', CY, 2)): sign(D, x, y-104, t, c, s)
    [string(D, x, y-150, x+440, y-146, 18, (AM, MG, CY, AM), 14) for x in (80, 560, 1040)]; [pipe(D, [(x, y-190), (x, y)], t=7) for x in (540, 1024, 1500)]; [D.rect(x, y-13, 20, 3, 'mahogany-panel').rect(x+9, y-10, 2, 10, 'wrought-iron') for x in (220, 250, 700, 960)]
    loot(0, 300, 34); loot(0, 360, 52, 40, 1); loot(0, 800, 34, 70, 2)
    pit(0, 610, 44, 'acid', shell='glazed-lining'); pit(0, 1080, 48, 'acid', shell='glazed-lining'); sign(D, 1068, y-62, 'MIND THE GAP', LG if False else 'neon-amber', 1)
    # the idol: gold on a plinth in a shaft of light. Lifting it is walking past it.
    B.rect(1512, y-170, 460, 170, OBSID); [B.rect(1530+i*56, y-150, 26, 150, 'slate').rect(1534+i*56, y-140, 18, 6, 'neon-amber') for i in range(8)]; x = 1700
    P.rect(x-22, y-5, 44, 5, 'marble').rect(x-14, y-9, 28, 4, 'marble'); D.ell(x, y-30, 12, 14, GOLD).ell(x, y-46, 9, 9, GOLD).rect(x-14, y-20, 28, 10, GOLD).rect(x-5, y-48, 3, 3, 'neon-magenta').rect(x+3, y-48, 3, 3, 'neon-magenta').rect(x-3, y-41, 7, 2, OBSID); [D.line([(x+s*4, y-118), (x+s*26, y-12)], 'wax-block', 1) for s in (-1, 1)]; floodlamp(D, x, y-124, AM)
    c1, c2 = tank(0, 1600, 70, 'stone'), tank(0, 1500, 60, 'coal'); sense(0, 1660, 0, (c1[0], c1[1]), (c2[0], c2[1]), row=bus(0)); wire(P, (1660, bus(0)), (1760, bus(0))); yy = bus(0)
    t = rf(0, 1840)+4; P.rect(1786, t, 130, 3, MATTE); q = neon(P, 1794, t+6, 'THIEF', LR, 3); wire(P, (1760, yy), (1790, yy), (1790, q), (1793, q))
    # ======================================== 1 HAUL ROAD, left: everything overhead lets go just behind you
    y = FL[1]; B.rect(X0, y-200, X1-X0, 200, KILN); [B.rect(x, y-190, 70, 190, SOOT) for x in range(120, 1950, 210)]
    for x in range(110, 1960, 80): t = rf(1, x); D.rect(x, t, 9, y-t, TAR).rect(x-14, t+2, 38, 8, TAR).line([(x+8, t+26), (x+24, t+9)], TAR, 5).line([(x, t+26), (x-14, t+9)], TAR, 5)
    [lit(1, x, AM) for x in range(150, 1960, 160)]; D.rect(X0, y-3, X1-X0, 2, RUST); [D.rect(x, y-1, 5, 2, TAR) for x in range(X0, X1, 14)]
    for x in (1640, 1240, 840, 300): D.poly([(x, y-24), (x+44, y-24), (x+38, y-8), (x+6, y-8)], RUST).ell(x+12, y-6, 5, 5, 'wrought-iron').ell(x+32, y-6, 5, 5, 'wrought-iron').ell(x+22, y-26, 18, 6, (BASALT, GOLD)[x % 80 == 0])
    drill(D, 480, y, 150); mech(D, 1010, y+2, 90); sign(D, 1500, y-96, 'HAUL ROAD', AM, 2); loot(1, 1380, 34, 60, 3); loot(1, 640, 34, 60, 1)
    # every load has its own trigger beside it: a pulse is slower than a runner, so a shared wire would fall behind
    for n, (kind, x, *w) in enumerate((('p', 1770), ('t', 1660, 'stone'), ('p', 1560), ('c', 1480), ('t', 1370, 'sand'), ('p', 1270), ('m', 1130), ('p', 1040), ('t', 930, 'coal'), ('p', 830), ('c', 740), ('t', 640, 'stone'), ('m', 520), ('p', 430), ('p', 340))):
        if kind == 't': c, t = tank(1, x, 64, w[0], 26); sense(1, x+52, 0, (c, t))
        elif kind == 'm': t = max(rf(1, x), rf(1, x+4)); curtain(P, x, t+1, 60, 'thermite-brick', 5); sense(1, x+24, 0, (x-2, t+1))
        else: t = max(rf(1, x-12), rf(1, x+12)); pot(P, x, t+1, 'gunpowder' if kind == 'p' else 'oil', 25, 12); sense(1, x+34, 0, (x, t))
    [mine(P, x, FL[1], 44, ('gunpowder', 'oil')[k % 3 == 2]) for k, x in enumerate((1690, 1430, 1060, 850, 440))]
    pit(1, 570, 40, 'lava', 10); pit(1, 1180, 40, 'lava', 10)
    # ======================================== 2 HOTHOUSE, right: growth, gas, a burning bridge
    y = FL[2]; B.rect(X0, y-200, X1-X0, 200, MATTE); [B.rect(x, y-180, 100, 164, 'glazed-lining' if (x//120) % 3 else 'dark-glass@glass-ribbed') for x in range(80, 1960, 120)]; bundle(D, X0, X1, y-178, 3, 4)
    [dome(D, x, y, 130, 112, x) for x in (150, 520, 1010)]; [mushroom(D, x, y+2, h, q, 'myco-network', 'tower-fungus', LUMEN) for x, h, q in ((350, 90, 34), (430, 60, 22), (900, 100, 40), (1380, 84, 30))]; [crystal_plant(D, x, y, h, x, 'myco-network', LANT) for x, h in ((320, 44), (720, 56), (1240, 50), (1450, 46), (1840, 60))]
    [vines(D, X0+c*T, X0+c*T+T, roof[2, c], c, ('nutrient-vein', LUMEN, 'tower-fungus', 'climbing-vine'), 80, 8) for c in range(80)]; [tree(D, x, y, h, x, 'walnut-panel', ('moss-wall@moss-flowering', 'tower-fungus', 'lantern-bloom')) for x, h in ((760, 120), (1580, 130))]
    sign(D, 210, y-140, 'HYDRO 9', LUMEN, 2); loot(2, 640, 34, 60, 2); [lit(2, x, MG if x % 480 else CY) for x in range(130, 1960, 230)]
    for x, w in ((470, 50), (560, 50), (650, 50)): t = max(rf(2, x), rf(2, x+w), rf(2, x+w//2))+10; cage(P, x, t+4, w, 30, 'fuel-gas' if w == 50 else 'acid'); P.rect(x+w//2-4, t-12, 8, 12, MATTE); P.rect(x-4, t+4, 1, 1, 'glow-plug'); wire(P, (x-4, bus(2, 1)), (x-4, t+3)); P.rect(x-7, t-2, 5, 4, MATTE); P.rect(x-4, t-2, 1, 5, SYN)
    sense(2, 390, 1, (650-4, bus(2, 1)), row=bus(2, 1))
    # thatch bridge over a long pool: the far end lights as you step off the near one, sprinklers answer
    P.rect(1080, y, 320, 40, 'glazed-lining').rect(1086, y, 308, 34, 0).rect(1086, y+12, 308, 22, 'water').rect(1086, y, 308, 4, 'thatch'); [P.rect(x, y+4, 4, 30, TAR) for x in range(1120, 1390, 50)]
    sense(2, 1070, 0, (1104, bus(2)+1), row=bus(2)); t = max(rf(2, 1090), rf(2, 1116)); wire(P, (1104, bus(2)), (1104, t)); pot(P, 1104, t+1, 'oil', 27, 13)
    c, t = tank(2, 1240, 110, 'water', 24); wire(P, (1104, bus(2)), (c, bus(2)), (c, t)); P.rect(1130, bus(2), 6, 1, 'delay-cell')
    c, t = tank(2, 1740, 70, 'toxic-sludge'); sense(2, 1680, 0, (c, t))
    # ======================================== 3 THE VAULT, left: gold floor, lava lake, two doors, one last insult
    y = FL[3]; B.rect(X0, y-200, X1-X0, 200, OBSID); [B.rect(x, y-190, 60, 190, 'slate').rect(x+8, y-170, 44, 120, OBSID).text(x+14, y-150, 'XO#'[i % 3], (AM, MG, CY)[i % 3], 5) for i, x in enumerate(range(90, 1950, 118))]
    [column(D, x, y-TALL, TALL, 20, 'marble') for x in range(176, 1950, 236)]; [crystals(D, x, y+2, 6, h, x, URAN, WH) for x, h in ((1500, 60), (980, 46), (420, 64))]; [D.ell(x, y-3, 26, 9, GOLD).ell(x+14, y-6, 14, 8, GOLD) for x in (1430, 1660, 560, 330, 230)]; [lit(3, x, AM) for x in range(180, 1960, 210)]
    P.rect(1080, y, 330, 24, 'firebrick').rect(1086, y, 318, 18, 0).rect(1086, y+9, 318, 9, 'lava'); [P.rect(x, y-2, 34, 5, 'marble').rect(x+12, y+3, 10, 15, 'marble') for x in (1128, 1206, 1284, 1350)]
    x = 860; P.rect(x-4, rf(3, x), 20, y-rf(3, x)-64, MATTE).rect(x, y-64, 12, 1, 'shutter-cell').rect(x, y-63, 12, 63, 'shutter-slat'); P.rect(x+6, rf(3, x), 1, y-64-rf(3, x), SYN); sense(3, 1046, 0, (x+6, rf(3, x)))
    row = bus(3); sense(3, 690, 1, (640, bus(3, 1)+2), row=bus(3, 1)); xs = (640, 540, 440, 340); wire(P, (690, bus(3, 1)), (xs[-1], bus(3, 1)))
    for n, x in enumerate(xs): t = max(rf(3, x), rf(3, x+4)); wire(P, (x, bus(3, 1)), (x, t+1)); curtain(P, x+2, t, 74, ('thermite-brick', 'magnesium-plate')[n % 2], 5)
    t = max(rf(3, q) for q in range(90, 260, 8))+4; P.rect(86, t-4, 176, 4, MATTE); q = neon(P, 96, t+4, 'DAYLIGHT', LG, 3); sense(3, 300, 0, (268, row), row=row); wire(P, (268, row), (268, t-2)) ; wire(P, (268, t-2), (268, q), (240, q)); P.rect(270, t-4, 4, 40, MATTE); door(D, 90, y, 44, 64, haz=True); rockets(P, 150, t+44, (CY, MG, AM, CY)) if False else None
    m.actor('acrobat', 100, FL[0]-24); S = lambda k, x, label, brief, w=70: m.step(label, x-w//2, FL[k]-104, w, 104, brief)
    S(0, 900, 'Through the market', 'Right. Jump the acid.'); S(0, 1720, 'Take the idol', 'Go on. What is the worst that could happen?'); S(1, 1500, 'Run', 'Left, fast. The road is coming down behind you.'); S(1, 300, 'Off the haul road', 'Two lava cuts. Jump both. Then drop.')
    S(2, 760, 'Past the gas', 'Three cages, one spark.'); S(2, 1460, 'Cross the bridge', 'It is on fire. It was always going to be.'); S(2, 1880, 'Into the vault', 'Down again.'); S(3, 1040, 'Stepping stones', 'Lava. Four stones.'); S(3, 760, 'The speed door', 'It opens for you.'); S(3, 200, 'Daylight', 'Through the falling fire.')
    m.fx('rain', 'F', 0, 0, W, 330, (.6, .75, .95, .4), 60, 60., .4, (.2, 1.)); m.fx('haze', 'B', X0, 240, 1900, 90, (.9, .3, .6, .3), 14, 5., .4, (1., 0.)); m.fx('dust', 'B', X0, 440, 1900, 170, (1., .7, .4, .5), 50, 9., .5, (-.3, 1.)); m.fx('haze', 'B', X0, 780, 1900, 110, (.3, 1., .7, .3), 16, 5., .4, (1., 0.)); m.fx('dust', 'D', X0, 760, 1900, 140, (.7, 1., .6, .6), 40, 5., .5, (.3, -.6)); m.fx('machinery', 'B', X0, 1040, 1900, 150, (1., .7, .2, .6), 30, 12., .5, (.1, -1.))
    m.view = [64, 90, 480, 270]; return m
def value(i, j):
    """patchy choice of tile, 0..1"""
    a = np.random.default_rng((i//96)*7919+(j//72)*104729+1).random(); b = np.random.default_rng(i*31+j*17+5).random(); return a if b < .72 else b
_go = lambda k, until, t=1400, **q: dict(keys=['D' if k % 2 == 0 else 'A'], until=until, max=t, unstick=True, **q)
J = [(570, 1040), (1210, 610), (1050,), (1420, 1330, 1250, 1175, 1110)]
R = [[_go(0, 'x>1740', hop=[596, 1064], shot='g0'), _go(0, 'x>1890', 700)], [_go(1, 'x<1480', shot='a1'), _go(1, 'x<960', hop=[1234], shot='a2'), _go(1, 'x<480', hop=[624], shot='a3'), _go(1, 'x<150')], [_go(2, 'x>560', shot='b1'), _go(2, 'x>1000', shot='b2'), _go(2, 'x>1360', shot='b3'), _go(2, 'x>1890')], [_go(3, 'x<1060', hop=[1418, 1345, 1268, 1190, 1126], shot='g4'), _go(3, 'x<560', shot='g5'), _go(3, 'x<130', shot='g6')]]
DROP = [dict(keys=[], until=f'y>{FL[k+1]-60}', max=300) for k in range(3)]
DRIVE = R[0]+[DROP[0]]+R[1]+[DROP[1]]+R[2]+[DROP[2]]+R[3]
LEGS = {f'g{k}': ((100 if k % 2 == 0 else 1930, FL[k]-24), R[k]) for k in range(4)}
