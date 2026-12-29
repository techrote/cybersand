"""BLACKOUT: the grid is down. Every roof has a breaker plate; drive over it and that block comes back.
seven roofs, kicker ramps, glass skylights, a crane, a train and a very long way down"""
from props import *
W, H = 2048, 896
ROOF = [(0, 300, 330), (344, 640, 350), (670, 960, 330), (1004, 1240, 352), (1284, 1540, 374), (1570, 1800, 356), (1844, 2048, 380)]   # x0, x1, roof row
def draw():
    m = Map('blackout', 'Blackout', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. W drives, S reverses, A and D lean, Space hops, Shift brakes, C rights you.'; m.fog, m.par = .3, .45; m.lighting = dict(ambient=.42, light=1.35, relief=1., shadow=.7, mirror=1.)
    m.ride('trialsbike', 'The hard way. Hold Space before a lip, let go on it, and lean or it will throw you.'); m.ride('gyrocube', 'D rolls, Space launches, Space again bursts. Grip the far wall if you come up short.'); m.ride('acrobat', 'On foot, two jumps and a glide.'); m.ride('arcadelander', 'Cheating, with style. Fly it and land on the plates.')
    F.rect(0, 0, W, H, SYN); F.rect(0, 180, W, 300, 'memory-mesh'); F.rect(0, 330, W, 600, 'fire-char'); F.ell(300, 130, 56, 56, 'puffball-colony').ell(284, 120, 46, 46, SYN); skyline(F, 620, 91, 220, 430, 'fire-char', lit=.012, neon=False); skyline(F, 700, 92, 120, 320, SOOT, lit=.01, neon=False)
    P.rect(0, H-40, W, 40, WETROAD).rect(0, H-44, W, 4, DEEP); [D.rect(x, H-41, 30, 2, 'wax-block') for x in range(10, W, 70)]
    words = ('NOODLE', 'HOTEL', 'SYNTH', 'PAWN', 'ARCADE', 'CLINIC', 'GRID'); ms = (LA, LR, LG, LA, LR, LG, LA)
    for n, (a, b, y) in enumerate(ROOF):
        w = b-a; body = (KILN, SOOT, MATTE, KILN, SOOT, MATTE, SOOT)[n]
        P.rect(a, y, w, H-44-y, body).rect(a, y, w, 5, PALE).rect(a, y+5, w, 2, OXIDE); [P.rect(q, y+7, 6, H-51-y, BOARD) for q in (a, b-6)]
        # facade: rows of windows on one riser each, a sign down the front; all dark until the plate
        px = a+(46 if n else 170); plate(P, px, y); bus = y+14; wire(P, (px, y+2), (px, bus)); wire(P, (a+14, bus), (b-16, bus))
        for c, q in enumerate(range(a+16, b-26, 26)):
            if c % 5 == 2 and w > 220: wire(P, (q+4, bus), (q+4, y+34)); P.text(q-1, y+40, words[n][0], ms[n], 1) if False else None
            rows = range(y+26, min(y+26+22*9, H-90), 22); wire(P, (q+13, bus), (q+13, rows[-1]+4))
            for j in rows: P.rect(q-1, j-1, 12, 13, MATTE).rect(q, j, 9, 11, ms[(c*3+j//22+n) % 7] if (c+j//22) % 4 else 'dark-glass').rect(q+9, j+4, 1, 1, MESH).rect(q+10, j+4, 3, 1, SYN); P.rect(q-1, j-1, 11, 1, MATTE)
        # roof kit, dressing only
        r = rng(n+4); [D.rect(q, y-14, 20, 14, 'aluminium-panel').rect(q+2, y-12, 16, 6, 'dark-glass').rect(q+4, y-4, 3, 4, MATTE) for q in range(a+70, b-60, 97)]; D.rect(a+w//2, y-70, 3, 70, 'steel-plate').rect(a+w//2-12, y-60, 27, 2, 'steel-plate').rect(a+w//2-8, y-46, 19, 2, 'steel-plate'); beacon(D, a+w//2+1, y-70, MG); [D.rect(a+30, y-26, 34, 20, 'painted-steel').rect(a+34, y-6, 3, 6, MATTE).rect(a+57, y-6, 3, 6, MATTE)] if n % 2 else rail(D, a+8, y, w-16)
        # the sign above the roof, on the same breaker
        t = words[n]; k = 4 if w > 240 else 3; tw = len(t)*6*k; sx = a+w//2-tw//2+(30 if n == 0 else 0); sy = y-138; P.rect(sx-4, sy+7*k+1, tw+6, 3, MATTE); q = neon(P, sx, sy, t, ms[(n+2) % 7], k); D.rect(sx+6, sy+7*k+4, 3, 138-7*k-4, 'steel-pipe').rect(sx+tw-10, sy+7*k+4, 3, 138-7*k-4, 'steel-pipe')
        lx = b-12; P.rect(lx-1, y-1, 3, 1, 0) if False else None
        # the riser to the sign is a spark gap: the roof lamp row fires a rocket battery instead of a pole in the lane
        rx = sx+tw+2; D.rect(rx, q, 3, y-q, 'cable-bundle'); eye(P, sx+tw//2, q+5) if False else None
    # signs are fed from their own eye under the board, so nothing stands in the road
    for n, (a, b, y) in enumerate(ROOF): w = b-a; t = words[n]; k = 4 if w > 240 else 3; tw = len(t)*6*k; sx = a+w//2-tw//2+(30 if n == 0 else 0); q = y-138+7*k; x = sx+tw+8; P.rect(x-6, q-2, 13, 8, MATTE); P.rect(x, q+3, 1, 1, 'load-cell').rect(x, q+4, 1, 2, 'glass').rect(x, q, 1, 3, SYN); wire(P, (x, q), (sx+tw-2, q)); P.rect(sx-4, q+1, tw+8, 3, MATTE)
    # kickers at each lip
    for n, (a, b, y) in enumerate(ROOF[:-1]): up = y > ROOF[n+1][2]; hgt = y-ROOF[n+1][2]+10 if up else 9; L = 130 if up else 64; [P.rect(b-L+i, y-int(hgt*(i/(L-1))**1.5), 1, int(hgt*(i/(L-1))**1.5)+1, HAZ if (i//6) % 2 else BAND) for i in range(L)]
    # breakers: what the plate also does
    for n, x in ((1, 560), (3, 1160), (4, 1450)): y = ROOF[n][2]; P.rect(x-10, y+1, 21, 5, 'shatter-panel') if False else None
    for n, x in ((1, 470), (2, 860), (4, 1370), (5, 1650)):
        y = ROOF[n][2]; P.rect(x-20, y+7, 41, 6, MATTE).rect(x-18, y+5, 37, 4, 'magnesium-plate').rect(x-18, y, 37, 5, GRATE); P.rect(x, y+9, 1, 5, SYN).rect(x, y+9, 1, 1, 'glow-plug')
    # street level: the tram, and rescue ramps nobody will need
    D.rect(480, H-84, 420, 40, OXIDE).rect(480, H-84, 420, 4, 'aluminium-panel'); [D.rect(x, H-76, 24, 14, AM) for x in range(492, 890, 34)]; [D.ell(x, H-44, 5, 5, 'wrought-iron') for x in range(500, 890, 40)]; [floodlamp(D, x, H-110, AM, 0) and D.rect(x, H-104, 2, 60, 'steel-pipe') for x in range(320, 2000, 170)]
    crane(D, 1000, 420, 150, 110, OXIDE, 60) if False else None; [cable(D, a_[1]-20, a_[2]-60, b_[0]+30, b_[2]-60, 18) for a_, b_ in zip(ROOF, ROOF[1:])]
    # finale: the last plate lights the lot and the battery goes up
    a, b, y = ROOF[-1]; rockets(P, 1930, y-80, (CY, MG, AM, CY, MG)); P.rect(1926, y-83, 60, 2, MATTE).rect(1990, y-83, 3, 83, MATTE); eye(P, 1912, y-80); wire(P, (1912, y-83), (1912, y-86), (1929, y-86), (1929, y-80)); D.rect(1924, y-76, 3, 76, 'steel-pipe'); P.rect(2030, y-90, 18, 90, SOOT); door(D, 2000, y, 28, 44)
    m.actor('stuntbuggy', 60, 330-14); S = lambda n, label, brief: m.step(label, ROOF[n][0]+30, ROOF[n][2]-70, 70, 70, brief)
    for n, (label, brief) in enumerate((('First breaker', 'W. The block wakes up under you.'), ('Second block', 'Off the ramp flat out. Lean back a little.'), ('Third block', 'This one is uphill. Space at the lip.'), ('Fourth block', 'Long drop. Land on two wheels.'), ('Fifth block', 'Uphill again.'), ('Sixth block', 'Nearly the whole street.'), ('Grid restored', 'Stop at the wall. Turn round. Look.'))):
        if n == 0: m.step(label, 140, 260, 60, 70, brief)
        else: S(n, label, brief)
    m.fx('rain', 'F', 0, 0, W, 860, (.6, .75, .95, .5), 90, 62., .5, (.2, 1.)); m.fx('rain', 'D', 0, 0, W, 440, (.7, .85, 1., .4), 60, 63., .4, (.2, 1.)); m.fx('haze', 'B', 0, 640, W, 200, (.5, .5, .9, .3), 18, 6., .4, (1., 0.)); m.fx('beacon', 'D', 100, 280, 1900, 30, (1., .2, .6, .8), 7, 2., .6, (0., 1.))
    m.view = [0, 190, 480, 270]; return m
G = lambda until, t=700, **q: dict(keys=['W', 'D'][:1], until=until, max=t, **q)
DRIVE = [G('x>210', shot='c0')]+[G(f'x>{ROOF[n][0]+90}', 900, shot=f'c{n}') for n in range(1, 6)]+[G('x>1930', 900), dict(keys=['Shift'], max=260, shot='c7')]
LEGS = {f'r{n}': ((ROOF[n][0]+90, ROOF[n][2]-16), [G(f'x>{ROOF[n+1][0]+80}', 700, shot='j')]) for n in range(6)}
def alt(key):
    """the same run for rides that need the hop: hold Space into each lip, let go on it"""
    lips = [b-30 for a, b, y in ROOF[:-1]]; return [dict(keys=[key], until=f'x>{ROOF[n+1][0]+90}', max=900, hop=[lips[n]], shot=f'c{n}') for n in range(6)]
LEGS |= dict(bike=(None, alt('W')), cube=(None, alt('D')), foot=(None, [dict(q, twice=True) for q in alt('D')]))
