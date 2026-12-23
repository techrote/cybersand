"""WARHEAD VIADUCT: a breakout by armour. The upper deck is wired to blow behind you; the arsenal under it is worse.
checkpoint > the wired mile > glass drop > the arsenal, back the other way > the last bridge"""
from props import *
W, H = 2048, 896; L1, L2 = 330, 760
def draw():
    m = Map('viaduct', 'Warhead Viaduct', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. A and D drive, S brakes. Do not stop on the upper deck.'; m.fog, m.par = .3, .4; m.lighting = dict(ambient=.55, light=1.2, relief=1., shadow=.8, mirror=1.)
    m.ride('stuntbuggy', 'W and S drive, A and D lean, Space hops. Faster, looser, much less armour.'); m.ride('trialsbike', 'W and S drive, A and D lean, hold Space to preload a hop.'); m.ride('gyrocube', 'Roll, launch, burst, grip. The arsenal roof is a road too.'); m.ride('acrobat', 'On foot. You are quicker than the charges, just.')
    F.rect(0, 0, W, H, SYN); F.rect(0, 200, W, 700, 'memory-mesh'); F.rect(0, 300, W, 600, 'fire-char'); F.ell(1500, 150, 70, 70, 'thermite-brick').ell(1500, 146, 60, 60, 'ember-bloom'); skyline(F, 420, 71, 90, 260, 'fire-char', lit=.10); skyline(F, 440, 72, 50, 150, SOOT, lit=.2); [F.line([(x, 440), (x+dx, 30)], 'signal-lamp', 5) for x, dx in ((300, 160), (900, -120), (1300, 60), (1800, -200))]
    # ---- the upper deck, on arches, with gantries over it
    slab(P, 0, L1, 1900, 22, 'asphalt', SOOT, 64); [D.rect(x, L1+3, 24, 2, AM) for x in range(20, 1890, 60)]; rail(D, 0, L1, 1890, OXIDE)
    for x in range(40, 1900, 200): B.poly([(x, L1+20), (x+200, L1+20), (x+200, H), (x+176, H), (x+176, L1+150), (x+160, L1+96), (x+130, L1+62), (x+100, L1+52), (x+70, L1+62), (x+40, L1+96), (x+24, L1+150), (x+24, H), (x, H)], BOARD)
    P.rect(0, 0, 10, H, SOOT).rect(W-10, 0, 10, H, SOOT)
    G = L1-138                                             # underside of the gantry boom
    P.rect(150, G-14, 1660, 14, MATTE); [P.rect(x, G-14, 2, 14, OXIDE) for x in range(170, 1800, 40)]; [D.rect(x, G, 9, L1-G, OXIDE).rect(x-10, G+4, 29, 5, OXIDE).line([(x+9, G+30), (x+30, G+4)], OXIDE, 4).line([(x, G+30), (x-21, G+4)], OXIDE, 4) for x in range(200, 1820, 230)]
    [floodlamp(D, x, G+16, (AM, WH)[k % 2], 16) for k, x in enumerate(range(260, 1800, 175))]; [billboard(D, x, G-90, w, 58, t, c, k, n) for n, (x, w, t, c, k) in enumerate(((300, 210, 'OBEY SPEED', AM, 3), (760, 250, 'NOVA ARMS', MG, 4), (1330, 260, 'NEXT EXIT: NEVER', CY, 2)))]; [D.rect(x, G-32, 5, 20, 'steel-pipe') for x in (330, 480, 790, 970, 1360, 1560)]
    bunker(D, 40, L1, 96, 58, 3, 'GATE', LR if False else MG); [crate(D, x, L1, 26, 20, 'wrought-iron') for x in (150, 1200, 1232)]; mech(D, 610, L1+2, 96); mech(D, 1120, L1+2, 74, 'painted-steel'); debris(D, 160, 1880, np.full(1900, L1), 9)
    # the wired mile: each eye sees the hull and drops what hangs beside it
    def ev(x, tx, ty): eye(P, x, G); row = G-9; wire(P, (x, G-3), (x, row), (tx, row), (tx, ty))
    for n, x in enumerate(range(270, 1780, 96)):
        kind = 'pmpdpt'[n % 6]
        if kind in 'pd': pot(P, x, G+1, 'gunpowder' if kind == 'p' else 'oil', 27, 13); ev(x+24, x, G)
        elif kind == 'm': curtain(P, x, G+1, 64, 'magnesium-plate', 5); ev(x+20, x-2, G+1)
        else: curtain(P, x, G+1, 64, 'thermite-brick', 5); ev(x+20, x-2, G+1)
    [mine(P, x, L1, -46, ('gunpowder', 'oil')[k % 3 == 2]) for k, x in enumerate(range(330, 1780, 192))]
    # end of the road: a glass deck, a drop, a sprung net of thatch
    P.rect(1900, L1, 138, 22, 0).rect(1900, L1, 138, 4, 'shatter-panel'); P.rect(1838, G-10, 200, 10, MATTE); eye(P, 1960, G); wire(P, (1960, G-3), (1960, G-6), (2032, G-6), (2032, L1+5)); P.rect(2034, G-10, 4, L1-G+20, MATTE); P.rect(2030, L1+5, 4, 3, SOOT).rect(2032, L1+4, 1, 2, SYN); P.rect(2031, L1+4, 1, 1, 'glow-plug'); sign(D, 1912, L1-70, 'STOP HERE', AM, 1)
    [P.rect(1900+4*k, L1+150+k*0, 2, 1, 0) for k in range(1)]
    # ---- the arsenal, right to left: shells, gas, lava and a door that only likes speed
    P.rect(0, L2, W, H-L2, DEEP).rect(10, L2, W-20, 5, WETROAD); C = L2-150
    P.rect(10, C-36, 1810, 36, SOOT).rect(10, C-3, 1810, 3, OXIDE); B.rect(10, C-10, W-20, 170, KILN); [B.rect(x, C, 60, 150, MATTE) for x in range(60, 1980, 130)]; bundle(D, 10, 1820, C+8, 3, 8)
    for x in range(150, 1700, 100): [D.rect(x+j*16, L2-40, 10, 40, ('painted-steel', OXIDE, 'brass-panel')[(x//100+j) % 3]).poly([(x+j*16, L2-40), (x+j*16+10, L2-40), (x+j*16+5, L2-54)], (LR, AM, 'wrought-iron')[(x//100) % 3]) for j in range(4)]
    [floodlamp(D, x, C+26, (AM, MG, CY)[k % 3], 20) for k, x in enumerate(range(120, 1980, 155))]; sign(D, 1560, C+40, 'ARSENAL 4', AM, 3); sign(D, 960, C+44, 'NO NAKED FLAME', LG if False else MG, 2)
    def sense(x, *to, row=C-14): eye(P, x, C); wire(P, (x, C-3), (x, row)); [wire(P, (x, row), (a, row), (a, b)) for a, b in to]
    # gas racks: one spark, three cages, then the sprinklers
    for x in (1500, 1400, 1300): cage(P, x, C+12, 56, 30); P.rect(x+20, C-3, 14, 9, MATTE); P.rect(x-4, C+13, 1, 1, 'glow-plug'); wire(P, (x-4, C-14), (x-4, C+12))
    sense(1580, (1296, C-13)); c, t = dump(P, 1180, C-40, 90, 34, 'water'); P.rect(1180, C-4, 90, 6, 0); P.rect(1150, C-52, 150, 6, SOOT); wire(P, (1296, C-14), (1296, C-50), (c, C-50), (c, t)); P.rect(1290, C-50, 5, 1, 'delay-cell')
    # slag line: thermite curtains dropping lava on wet road
    [mine(P, x, L2, 46) for x in (1640, 1120, 560, 380)]
    for x in (1080, 1000, 920): curtain(P, x, C+1, 80, 'thermite-brick', 6); sense(x+26, (x-2, C+1), row=C-20)
    # the speed door and the magazine
    x = 700; P.rect(x-8, C, 28, 40, SOOT).rect(x-10, C+38, 32, 5, BAND).rect(x, C+43, 12, 1, 'shutter-cell').rect(x, C+44, 12, L2-C-44, 'shutter-slat').rect(x+6, C, 1, 43, SYN); sense(990, (x+6, C), row=C-28); sign(D, 730, C+50, 'FASTER', LR if False else AM, 2)
    for n, x in enumerate((590, 500, 410, 320)): pot(P, x, C+1, ('gunpowder', 'oil')[n % 2], 29, 15); sense(x+28, (x, C), row=C-20)
    # last bridge: out over the drop, and the whole rack goes up for you
    P.rect(40, C+34, 200, 3, MATTE); q = neon(P, 52, C+12, 'CLEAR', LG, 3); sense(250, (246, C+2), row=C-26); wire(P, (246, C+2), (246, q), (142, q)); [rockets(P, x, C+36, (CY, MG, AM, CY)) and wire(P, (246, C+34), (246, C+34)) for x in ()]; door(D, 16, L2, 40, 70, haz=True)
    m.actor('pixeltank_scout_virtual', 70, L1-22); S = lambda y, x, label, brief, w=80: m.step(label, x-w//2, y-100, w, 100, brief)
    S(L1, 420, 'Run the gate', 'D. Go, and keep going.'); S(L1, 1100, 'The wired mile', 'Everything above you is on a trigger. You are the trigger.'); S(L1, 1720, 'Outlast it', 'Nearly there.'); S(L2, 1960, 'Drop', 'Stop on the glass. Trust it.', 150)
    S(L2, 1230, 'No naked flame', 'Left with A. Three cages, one spark.'); S(L2, 880, 'Slag line', 'Molten rain on a wet road.'); S(L2, 600, 'The door', 'It opens if you keep moving.'); S(L2, 130, 'Clear', 'Out.')
    m.fx('rain', 'F', 0, 0, W, 420, (.6, .7, .9, .5), 90, 62., .5, (-.25, 1.)); m.fx('beacon', 'D', 200, G-30, 1500, 20, (1., .25, .2, .8), 7, 2., .6, (0., 1.)); m.fx('haze', 'B', 10, C, 1980, 140, (1., .55, .25, .3), 18, 6., .4, (-1., 0.)); m.fx('machinery', 'B', 200, C, 1500, 130, (1., .7, .3, .6), 30, 14., .5, (.1, -1.)); m.fx('haze', 'F', 0, 330, W, 120, (.9, .4, .5, .3), 14, 5., .4, (1., 0.))
    m.view = [0, 160, 480, 270]; return m
_g = lambda k, until, t=1500, **q: dict(keys=[k], until=until, max=t, **q)
A = [_g('D', 'x>560', shot='v1'), _g('D', 'x>1000', shot='v2'), _g('D', 'x>1500', shot='v3'), _g('D', 'x>1935'), dict(keys=['S'], until='y>600', max=600, shot='v4'), dict(keys=['S'], max=80)]
B_ = [_g('A', 'x<1330', shot='v5'), _g('A', 'x<930', shot='v6'), _g('A', 'x<480', shot='v7'), _g('A', 'x<120', 1500, shot='v8')]
DRIVE = A+B_; _w = lambda q: {**q, 'keys': [{'D': 'W', 'A': 'S', 'S': 'Shift'}[k] for k in q['keys']]}
LEGS = dict(wheels=(None, [_w(q) for q in A+B_]), a=((70, L1-22), A), b=((1960, L2-60), B_))
LEGS['door'] = ((1100, L2-20), [dict(keys=['S'], max=300, shot='d0'), *[dict(keys=['S'], max=200, shot=f'd{k}') for k in range(1, 5)]]); LEGS['push'] = ((1100, L2-20), [dict(keys=['S'], max=1700, shot='p0')])
