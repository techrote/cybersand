"""FIVE TRICKS: a night show for the five player rigs. One lane, five hand-overs, one signature each.
Loose Cannon jumps the bus > Trials Rat crosses the logs and planks > Afterimage takes the ledges > Vector Rush sets down on the high pad > Barrel Rocket rights itself and lands."""
from joins import *
from overhang import dusk, city
W, H, F = 1984, 512, 404
def stand(m, x, w, seed):
    """a raked crowd behind the lane: heads in three rows, phones up"""
    B = m.B; r = rng(seed)
    for k in range(4): B.rect(x+k*4, F-26-k*13, w-k*8, 13, (SOOT, 'fire-char')[k % 2]).rect(x+k*4, F-26-k*13, w-k*8, 2, 'steel-plate')
    for k in range(4):
        for q in range(x+8+k*4, x+w-8-k*4, 7):
            if r.random() < .8: c = ('walnut-panel', 'painted-steel', 'rusted-steel', 'hearthstone', 'verdigris-copper')[int(r.integers(5))]; y = F-28-k*13; B.rect(q, y-3, 5, 4, c).rect(q+1, y-6, 3, 3, 'swell-clay'); r.random() < .12 and B.rect(q+3, y-9, 1, 2, WH)
def arch(m, x, t, c):
    D = m.D; D.rect(x, F-120, 5, 120, OXIDE).rect(x+90, F-120, 5, 120, OXIDE); [D.line([(x, F-k), (x+5, F-k-8)], EDGE, 1) for k in range(0, 112, 12)]; sign(D, x+48-len(t)*6, F-116, t, c, 2); [lampstrip(D, x+8+k*28, F-92, 18, c) for k in range(3)]
def draw():
    m = Map('tricks', 'Five Tricks', W, H); P, D, B, V = m.P, m.D, m.B, m.F; m.about = 'P to play. Five short tricks, five rigs. The Course hands you the next one.'; m.fog, m.par = .2, .35; m.lighting = dict(relief=1, light=1.15, shadow=.8, ambient=.52, mirror=.8, foliage=.8, surface=1, lamps=1)
    dusk(V, 0, 420, ('coal', 'wet-asphalt', 'memory-mesh', 'myco-network', 'tower-fungus')); city(V, 420, 21, 60, 190, 'memory-mesh', lit=.03); city(V, 440, 22, 50, 170, 'fire-char', lit=.1, neon=.2); V.rect(0, 420, W, 100, 'coal')
    P.rect(0, F, W, H-F, SOOT).rect(0, F, W, 3, PALE).rect(0, 0, 8, H, SOOT).rect(W-8, 0, 8, H, SOOT)
    [stand(m, x, w, k) for k, (x, w) in enumerate(((150, 280), (500, 330), (1240, 170), (1600, 330)))]; [floodlamp(D, x, 150, (AM, WH, CY)[k % 3], 150) for k, x in enumerate(range(90, W-60, 190))]; string(D, 10, 130, 980, 130, 46, (AM, MG, CY), 24); string(D, 990, 130, W-10, 130, 46, (CY, AM, MG), 24)
    # 1 buggy: kicker, a bus in the pit, a long landing slope that lets the springs work
    arch(m, 30, 'CANNON', AM); slope(m, 170, F, 250, F-22, 14, ease=14); P.rect(170, F-22, 80, 26, 0) if False else None
    for x in range(170, 250): y = round(F-22*(x-170)/80); P.rect(x, y, 1, F-y, SOOT).rect(x, y, 1, 3, PALE)
    for x in range(250, 304): y = F+15 if x < 262 else round(F+15-19*(x-262)/42); P.rect(x, F, 1, max(y-F, 0), 0).rect(x, y, 1, 3, PALE)      # miss it and the pit floor climbs out by itself
    D.rect(250, F-9, 52, 23, 'painted-steel').rect(250, F-9, 52, 3, BONE); [D.rect(x, F-4, 7, 7, 'dark-glass') for x in range(253, 298, 9)]; D.ell(260, F+13, 4, 4, 'rubber').ell(290, F+10, 4, 4, 'rubber')
    for x in range(304, 420): y = round(F-4*(420-x)/116); P.rect(x, y, 1, F-y, SOOT).rect(x, y, 1, 3, PALE)
    P.rect(245, F-22, 5, 12, HAZ).rect(304, F-4, 5, 5, HAZ)
    # 2 bike: three logs, then planks over a pit with two gaps to hop
    arch(m, 470, 'RAT', 'neon-magenta')
    for x, r_ in ((570, 3), (606, 4), (644, 5)): P.ell(x, F, 15, r_, 'oak-timber').ell(x, F, 6, r_*.5, 'oak-log')
    P.rect(690, F, 150, 34, 0).rect(690, F+34, 150, 3, PALE); [P.rect(a, F, b, 5, 'pine-planks').rect(a, F, b, 2, PALE) for a, b in ((690, 44), (748, 40), (802, 38))]; [D.rect(a, F+5, 4, 29, SILVER) for a in (694, 726, 752, 782, 806, 834)]
    for x in range(690, 840, 6): D.rect(x, F+31-(x//6 % 3), 4, 4, 'thatch')
    # 3 runner: ledges, a gap, a wall top
    arch(m, 880, 'IMAGE', CY); [deck(m, x, F-h, w, 9, edge=CY, under=False) for x, h, w in ((990, 16, 50), (1056, 34, 48), (1122, 52, 58), (1206, 52, 56))]; hang(m, (1000, 1068, 1132, 1240), F-52, 60, False)
    # 4 lander: over the stack and down on a pad no wider than it needs to be
    for x, h in ((1330, 118), (1354, 150)): P.rect(x, F-h, 20, h, MATTE).rect(x, F-h, 20, 4, EDGE).rect(x, F-h+20, 20, 5, HAZ)
    arch(m, 1262, 'VECTOR', CY); P.rect(1430, F-70, 56, 70, SHEET).rect(1430, F-70, 56, 3, LIP); D.rect(1434, F-73, 48, 3, HAZ); [P.rect(x, F-66, 3, 3, CY) for x in (1430, 1483)]
    # 5 barrel: lying on its back on a high shelf; tip it off, stand it up on the jet, set it down
    arch(m, 1540, 'BARREL', AM); deck(m, 1592, 196, 60, 10, edge=AM, under=False); hang(m, (1598, 1642), 196, 40, False); deck(m, 1716, 262, 44, 9, edge=AM, under=False); hang(m, (1722, 1752), 262, 40, False); P.rect(1816, F-26, 60, 26, SHEET).rect(1816, F-26, 60, 3, LIP); D.rect(1822, F-29, 48, 3, HAZ); sign(D, 1826, F-60, 'LAND', AM, 1)
    for k, (a, x, y, q) in enumerate((('stuntbuggy', 70, F-10, {}), ('trialsbike', 520, F-9, {}), ('acrobat', 930, F-10, {}), ('arcadelander', 1306, F-8, {}), ('jetbarrel', 1622, 187, dict(angle=90.)))): m.actor(a, x, y, **q)
    S = m.step; S('Jump the bus', 340, F-60, 60, 62, 'W flat out. Let the springs take the landing.', 'pilot', 1, 2); S('Logs and planks', 842, F-60, 26, 62, 'W over the logs. Hold Space, let go at each gap.', 'pilot', 2, 3); S('Up the ledges', 1214, F-100, 44, 50, 'D and Space, Space again near the top.', 'pilot', 3, 4)
    S('Set it on the pad', 1436, F-100, 44, 32, 'W lifts, A and D lean, Shift brakes. Over the stack, down gently.', 'pilot', 4, 5); S('Catch the barrel', 1820, F-52, 52, 28, 'Tip it off with D. W burns, C holds it upright.', 'mark', 5)
    m.fx('haze', 'B', 8, F-80, W-16, 80, (.9, .5, .8, .3), 20, 6., .35, (1., 0.)); m.fx('beacon', 'D', 60, 130, W-120, 20, (1., .8, .4, .8), 8, 2., .6, (0., 1.)); m.view = [0, 190, 480, 270]; return m
_k = lambda k, until, t=600, **q: dict(keys=k, until=until, max=t, must=True, **q)
DRIVE = [_k(['W'], 'step>=1', 700, shot='t1'), dict(actor=2, keys=['W'], until='x>672', max=700), _k(['W'], 'step>=2', 900, tap={'Space': [52, 34]}, shot='t2'), _k(['D'], 'step>=3', 500, actor=3, hop=[962, 1030, 1094, 1166], twice=True, shot='t3'),
         dict(actor=4, fly=[(1306, 340, 20), (1300, 226, 20), (1352, 216, 20), (1420, 240, 20), (1458, 285, 14), (1458, 312, 10)], limit=600, speed=60, shot='t4'), dict(actor=5, keys=['D'], until='x>1662', max=200), dict(fly=[(1690, 190, 24), (1790, 220, 20), (1846, 300, 16), (1846, 352, 12), (1846, 366, 8)], limit=700, speed=60, shot='t5')]
if __name__ == '__main__':
    m = draw(); preview(m, sys.argv[1]); print(write(m, sys.argv[2] if len(sys.argv) > 2 else REPO/'godot/data/exemplar_maps'))
