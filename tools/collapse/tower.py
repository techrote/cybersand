"""tower.py [preview.png] : draws the Collapse Theatre tower as real materials and writes godot/data/collapse/

The building is modules on joints. A module is one coherent room box, small enough to come loose (at most 16384 cells of
bounding box). A joint is what carries it: the columns of the open storey underneath, or a steel tie to its neighbour.
A joint that fails turns to rubble cell for cell, so what stood on it really has a storey to fall.
Ratings are worked out here from the finished drawing: each joint carries its share of the weight above it with SAFETY to
spare, so the building stands until something takes a joint away. Which joint goes next is decided while it runs, by
workbench_structure_model.gd. Nothing in this file says when anything falls: the first failure is acid eating a column."""
import json, sys, zlib, hashlib
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'exemplar_maps')]
from art import *
OUT = REPO/'godot/data/collapse'; W, H, GROUND = 1024, 704, 620
STRUCT = {1, 7, 31, 40, 43, 57, 58, 62, 63, 64, 66, 70, 71, 72}      # what a loose piece can be made of
SLAB, COL, WALL, CLAD, JOINT = PALE, BOARD, LIME, 'painted-steel@paint-midnight', 'painted-steel@paint-signal'
WARM, COOL, DARK = 'dark-glass@glass-lit', 'dark-glass@glass-lit-cool', PANE
SAFETY = 1.32
# Where the director looks. A shot begins when its event has happened and `wait` turns have passed; the newest one holds.
SHOTS = [dict(on='start', wait=0, at=[512, 352], scale=1, say='22 floors and rooms, 64 columns and ties. Nothing here is on a timer.'),
         dict(on='start', wait=55, at=[440, 500], scale=3, say='Acid eats through a plug, one cell at a time.', show=['west']), dict(on='start', wait=55, at=[467, 220], scale=3, say='Acid eats through a plug, under the top floors.', show=['crown']),
         dict(on='eaten', wait=0, at=[452, 520], scale=3, say='The columns under the acid room are being eaten.', show=['west']), dict(on='eaten', wait=0, at=[467, 224], scale=3, say='The columns under the top floors are being eaten.', show=['crown']),
         dict(on='freed', wait=0, at=[430, 440], scale=2, show=['west']), dict(on='freed', wait=0, at=[500, 200], scale=2, show=['crown']), dict(on='freed', wait=48, at=[512, 352], scale=1),
         dict(on='plaza', wait=20, at=[330, 540], scale=2, say='The plaza gives way into the metro.'), dict(on='plaza', wait=170, at=[512, 352], scale=1), dict(on='quiet', wait=0, at=[400, 560], scale=2), dict(on='quiet', wait=260, at=[512, 352], scale=1)]
# One tower, several first failures. A swap changes one material for another inside one box: [x, y, w, h], from, to.
# bear and crush: how much of its designed load a floor still bears once it is loose, and how fast its walls go beyond that.
# impact: the share of a blow that arrives as load on what still stands. Floors flex.
SHOWS = [('west', 'Twist', 'Acid takes the west columns near the ground. The west side goes first and twists the rest.', lambda z: [], .30, .06, .20),
         ('crown', 'Pancake', 'Acid takes the columns under the top floors. They come down on everything below.', lambda z: [(z['west'], 'acid', 'water'), (z['crown'], 'water', 'acid')], .90, .05, .30),
         ('control', 'Control', 'The same tower with water where the acid was. Nothing should happen.', lambda z: [(z['west'], 'acid', 'water')], .30, .06, .20)]
def fill(k, side, depth, mat, up=0):
    """material standing in the empty part of one room: k is a module of the shaft or the setback, side its left or right cell"""
    if k[0] == 'U': x, y, w, room = 424+(88 if k[2] == 'R' else 0)+8, GROUND-5*76-66*(int(k[1])+1)+6, 70, 26
    else:
        n = int(k[1]); y, room = GROUND-76*(n+1)+6, 32; x, w = (396+(8 if side == 'l' else 57), 44 if side == 'l' else 54) if k[0] == 'L' else (518+(8 if side == 'l' else 65), 52 if side == 'l' else 46)
    return [x, y+room-depth-up, w, depth], None, mat
def extreme(z):
    """everything at once. Growth is of kinds that are soft: a hard one would hold up whatever falls past it, so those stand on the ground"""
    rooms = [('L1', 'l', 10, 'acid'), ('R3', 'r', 10, 'acid'), ('U1R', 'l', 7, 'acid'), ('R1', 'l', 9, 'lava'), ('L3', 'r', 9, 'lava'), ('U0L', 'l', 6, 'lava'),
             ('R2', 'l', 14, 'oil'), ('R2', 'r', 14, 'oil'), ('L2', 'l', 12, 'oil'), ('U1L', 'l', 9, 'oil'), ('R4', 'l', 8, 'gunpowder'), ('L4', 'r', 6, 'sodium'), ('R0', 'r', 9, 'coal'), ('U0R', 'l', 18, 'fuel-gas')]
    green = [('L2', 'r', 'carpet-moss', 'water-lily'), ('R1', 'r', 'fungus', 'fern-bracken'), ('R0', 'l', 'plant', 'marsh-reed'), ('L0', 'l', 'myco-network', 'puffball-colony'), ('L0', 'r', 'carpet-moss', 'giant-kelp'), ('L4', 'l', 'plant', 'lantern-bloom')]
    out = [fill(*r) for r in rooms]
    for k, side, low, high in green: out += [fill(k, side, 2, low), fill(k, side, 3, 'water', 2), fill(k, side, 3, high, 5)]
    for i, (low, high) in enumerate((('carpet-moss', 'plant'), ('fungus', 'fern-bracken'), ('plant', 'hanging-epiphyte'))): y = GROUND-[14, 86, 158][i]; out += [([724, y, 96, 3], None, low), ([724, y-4, 96, 4], None, 'water'), ([724, y-8, 96, 4], None, high)]
    for i, kind in enumerate(('bamboo-reed', 'tower-fungus', 'mangrove-tree', 'climbing-vine')): out += [([844+i*42, GROUND-3, 30, 3], None, 'rich-loam'), ([852+i*42, GROUND-7, 5, 4], None, kind), ([844+i*42, GROUND-6, 30, 3], None, 'water')]
    return out+[(z['west'], 'water', 'acid'), (z['crown'], 'water', 'acid'), (z['metro'], None, 'water'), (z['pool'], None, 'water')]
TIERS = [('show', 'Show', 'The tuned scene.', lambda z: []),
         ('crew', 'Crew', 'The same tower with four machines in it, pushing back at what falls on them.', lambda z: []),
         ('stress', 'Stress', 'Harder on purpose: both acid rooms, a flooded metro and a full roof pool.', lambda z: [(z['west'], 'water', 'acid'), (z['crown'], 'water', 'acid'), (z['metro'], None, 'water'), (z['pool'], None, 'water')]),
         ('extreme', 'Extreme', 'Acid, lava, oil, powder, sodium and gas in room after room, and things growing in the rest.', extreme)]
# Machines in the wreck, each holding the controls a player would. Turns count from Play.
def turns(first, *steps, rounds=9):
    """a program that goes round and round: each step is (turns it lasts, what it does)"""
    out, t = [], first
    for _ in range(rounds):
        for n, step in steps: out.append({'from': t, 'until': t+n, **step}); t += n
    return out
CREW = [dict(name='Scout', model='pixeltank_scout_virtual', kind='tracks', tune='hot', at=[250, GROUND], stands=True, say='Goes down with the plaza, is buried, and digs itself out.',
             program=turns(330, (80, {'do': 'drive left', 'way': [-1, 0]}), (55, {'do': 'drive right', 'way': [1, 0]}))),
        dict(name='Gyrocrate', model='gyrocrate', kind='flywheel', tune='hot', at=[668, GROUND], stands=True, say='Caught under the skybridge. Winds up and grinds against the jam.',
             program=turns(300, (120, {'do': 'twist left', 'way': [-1, 0]}), (35, {'do': 'twist right', 'way': [1, 0]}))),
        dict(name='Wisp', model='pxf_wisp', kind='lander', heavier=160, stronger=240, at=[190, 400], say='Rams the wreck, backs off, and rams it again.',
             program=[{'from': 0, 'until': 330, 'do': 'hover', 'to': [190, 400]}, {'from': 330, 'until': 440, 'do': 'line up', 'to': [240, 500]}]+turns(440, (115, {'do': 'push right', 'to': [900, 500], 'force': 460}), (75, {'do': 'back off', 'to': [225, 480]}))),
        dict(name='Surveyor', model='surveyor', kind='hover', at=[298, 480], say='Holds its post by the hung plant room, which swats it across the plaza.',
             program=[{'from': 0, 'until': 9999, 'do': 'hold post', 'to': [298, 480]}])]
class Tower:
    def __init__(s): s.p = Plane(W, H); s.modules, s.joints, s.zones, s.g = [], [], {}, rng(24)
    # ---- parts
    def module(s, key, name, x, y, w, h, **k): s.modules.append(dict(id=key, name=name, box=[x, y, w, h], cracks=[], **k)); return s.modules[-1]
    def joint(s, key, a, b, cells, kind='stand'):
        for c in cells: s.p.rect(*c, JOINT)
        s.joints.append(dict(id=key, a=a, b=b, kind=kind, cells=[list(map(int, c)) for c in cells]))
    def lamp(s, x, y, m=WARM, w=10): s.p.rect(x-1, y, 2, 2, MATTE).rect(x-w//2, y+2, w, 3, m)
    def room(s, x, y, w, h, kind, seed):
        """what is in a room: every item stands on the floor or hangs from the ceiling, in one piece with it"""
        p, r, f = s.p, rng(seed), y+h
        if kind == 'office':
            for i in range(x+8, x+w-16, 24): p.rect(i, f-8, 14, 2, 'wood').rect(i+1, f-6, 2, 6, MATTE).rect(i+11, f-6, 2, 6, MATTE).rect(i+4, f-13, 6, 5, COOL if r.random() < .6 else DARK)
        elif kind == 'home':
            p.rect(x+5, f-6, 18, 6, 'red-brick').rect(x+5, f-10, 4, 4, 'red-brick').rect(x+w-16, f-18, 10, 18, 'wood').rect(x+30, f-9, 12, 2, 'wood').rect(x+35, f-7, 2, 7, MATTE)
        elif kind == 'store':
            for i in range(x+4, x+w-12, 18): p.rect(i, f-22, 2, 22, EDGE).rect(i+12, f-22, 2, 22, EDGE); [p.rect(i+2, f-j, 10, 2, 'steel-grating') for j in (8, 15, 22)]
        elif kind == 'plant':
            for i in range(x+6, x+w-20, 30): p.rect(i, f-16, 18, 16, OXIDE).rect(i+3, f-13, 12, 4, EDGE).rect(i+7, f-20, 4, 4, MATTE)
        elif kind == 'bath':
            for i in range(x+5, x+w-14, 22): p.rect(i, f-6, 14, 6, 'ceramic-tile').rect(i+2, f-6, 10, 4, 0)
        n = max(1, w//40)
        for i in range(n):
            if r.random() < .86: s.lamp(x+w*(2*i+1)//(2*n), y, WARM if kind in ('home', 'bath') else COOL if r.random() < .7 else WARM)
    def bay(s, key, name, x, y, w, room, leg, kinds, face='', mid=None, seed=0, under=None, legs=()):
        """a room box, slab over room over slab, standing on the columns of the open storey below it"""
        p, T, C = s.p, 6, 8; h = 2*T+room; m = s.module(key, name, x, y, w, h); bot = y+h-T; r = rng(seed)
        for top in (y, bot): p.rect(x, top, w, T, SLAB).rect(x, top+T-1, w, 1, MATTE)
        for cx in (x, x+w-C): p.rect(cx, y+T, C, room, COL)
        if face:
            o = x if face == 'l' else x+w-3; i = x+3 if face == 'l' else x+w-C
            p.rect(i, y+T, 5, room, 0).rect(o, y+T, 3, room, CLAD).rect(i, y+T, 5, 4, COL).rect(i, bot-6, 5, 6, COL).rect(o, y+T+5, 3, room-12, WARM if r.random() < .7 else DARK)
            p.rect(o, bot+T, 3, 13, CLAD).rect(o, bot+T+2, 3, 11, COOL if r.random() < .6 else DARK)      # curtain wall hung over the open storey
        if mid: p.rect(x+mid, y+T, 5, room, WALL)
        a, b = x+C, x+w-C; cells = ((a, x+mid), (x+mid+5, b)) if mid else ((a, b),)
        for i, (q, t) in enumerate(cells): s.room(q, y+T, t-q, room, kinds[i % len(kinds)], seed*31+i)
        for i in range(2 if w > 90 else 1): n = 2 if w > 90 else 1; s.lamp(a+(b-a)*(2*i+1)//(2*n), bot+T, COOL if r.random() < .6 else WARM, 12)
        c = x+w//2+(9 if mid and abs(mid-w//2) < 8 else 0); m['cracks'] = [[[c, y, 2, h]], [[x+w//4, y, 2, h], [x+w*3//4+4, y, 2, h]]]     # a floor breaks in two, then each half again
        m['crush'] = [[x, y+T+6, w, 2]]                                       # and under too much weight its walls go, just below the top slab
        for i, q in enumerate(legs):
            c = [x+q, y+h, C, leg]; p.rect(*c, COL).rect(c[0], c[1], C, 2, JOINT).rect(c[0], c[1]+leg-2, C, 2, JOINT); s.joints.append(dict(id=f'{key}.{i}', a=key, b=under, kind='stand', cells=[c]))
        return m
    def tie(s, a, b, x, ys, w=2, h=5): s.joint(f'{a}-{b}', a, b, [[x, y, w, h] for y in ys], 'tie')
def lab(s, key, x, y, w, drop, vat, acid):
    """an acid room in an open storey: a hung vat, a slow plug, and a bund that holds the spill against the columns.
    Only Wall is safe from acid here, so the vat, the bund and the skin of the deck are Wall. Which room holds acid
    and which holds as much plain water is the show's choice; see SHOWS"""
    p, f, v = s.p, y+drop, x+vat                                                      # f: top of the deck below
    p.rect(x, f, w, 2, 'wall').rect(x+w-3, f-9, 3, 9, 'wall').rect(v, y+4, 40, 13, 'wall').rect(v+3, y+4, 34, 10, 'acid' if acid else 'water').rect(v, y, 3, 4, 'wall').rect(v+37, y, 3, 4, 'wall')
    p.rect(v+17, y+14, 6, 3, 'insulation'); s.zones[key] = [v+3, y+4, 34, 10]
def draw():
    s = Tower(); p = s.p
    # ---- ground: bedrock that never breaks, a concrete apron tied to the edge, and the metro under the plaza
    y = np.arange(H)[:, None]; n = np.stack([rough(W, 90+i, 5) for i in range(1)])[0]
    p.a[GROUND+8:] = ID[ROCK]; p.shade(5, ROCK, DEEP, 11, .4); p.rect(0, GROUND, W, 8, CONC).rect(0, GROUND, W, 2, SLAB); p.a[GROUND+30:][:, :] = np.where(p.a[GROUND+30:] == ID[DEEP], ID[DEEP], p.a[GROUND+30:])
    # the rock is granite and would be one with the building, which is what we want: it reaches the edge, so it is the ground
    mx0, mx1, my = 96, 372, 684                                               # metro hall
    p.rect(mx0, GROUND+8, mx1-mx0, my-GROUND-8, 0).rect(mx0-4, GROUND+8, 4, my-GROUND-8, LIME).rect(mx1, GROUND+8, 4, my-GROUND-8, LIME).rect(mx0, my, mx1-mx0, 4, SLAB)
    for x in range(mx0+20, mx1-8, 46): p.rect(x, my-4, 26, 4, MATTE)
    p.rect(mx0+150, my-26, 96, 20, OXIDE).rect(mx0+154, my-22, 88, 9, COOL).rect(mx0+158, my-6, 8, 2, MATTE).rect(mx0+228, my-6, 8, 2, MATTE)
    # the plaza over it: two decks that rest on stubs and can be knocked through
    for i, (a, w) in enumerate(((mx0+4, 130), (mx0+138, 130))):
        k = f'plaza{i}'; p.rect(a-4, GROUND, w+8, 8, 0); m = s.module(k, 'Plaza deck', a, GROUND, w, 14); p.rect(a, GROUND, w, 5, SLAB).rect(a, GROUND+5, w, 3, CONC)
        for q in range(a+16, a+w-12, 32): p.rect(q, GROUND+8, 4, 6, MATTE)
        m['cracks'] = [[[a+w//2, GROUND, 2, 14]], [[a+w//4, GROUND, 2, 14], [a+w*3//4, GROUND, 2, 14]]]; s.joint(k+'.l', k, 'ground', [[a-4, GROUND+2, 4, 4]]); s.joint(k+'.r', k, 'ground', [[a+w, GROUND+2, 4, 4]])
    # ---- the shaft: two bays wide, five modules high, one open storey under every room box
    L, R, BW, P = 396, 518, 119, 76; ROOM, LEG = 32, 32
    KIND = [['store', 'plant'], ['office', 'store'], ['office', 'home'], ['home', 'bath'], ['home', 'office']]
    for k in range(5):
        y0 = GROUND-P*(k+1); lo = 'ground' if k == 0 else None
        s.bay(f'L{k}', f'West floor {2*k+1}', L, y0, BW, ROOM, LEG, KIND[k], 'l', 52, 10+k, lo or f'L{k-1}', (0, 52, BW-8)); s.bay(f'R{k}', f'East floor {2*k+1}', R, y0, BW, ROOM, LEG, KIND[(k+2) % 5], 'r', 60, 20+k, lo or f'R{k-1}', (0, 60, BW-8))
        s.tie(f'L{k}', f'R{k}', L+BW, (y0, y0+38), R-L-BW, 5)
    # ---- setback: narrower, off centre, so the skyline steps
    U, UW, UP = 424, 86, 66; top = GROUND-5*P
    for k in range(2):
        y0 = top-UP*(k+1)
        for i, x in enumerate((U, U+UW+2)): s.bay(f'U{k}{"LR"[i]}', f'Upper floor {11+k*2}', x, y0, UW, 26, 28, KIND[(k+i*2) % 5], 'lr'[i], None, 40+k*2+i, f'U{k-1}{"LR"[i]}' if k else ('L4', 'R4')[i], (0, UW-8))
        s.tie(f'U{k}L', f'U{k}R', U+UW, (y0, y0+32), 2, 5)
    # ---- crown: the water tank, the sign and the mast
    ct = top-2*UP; cx, cw, CL = 440, 128, 14                                  # tank bottom stands CL above the top deck
    m = s.module('crown', 'Crown tank', cx, ct-CL-40, cw, 40); base = ct-CL
    p.rect(cx, base-40, 5, 40, EDGE).rect(cx+cw-5, base-40, 5, 40, EDGE).rect(cx, base-5, cw, 5, EDGE).rect(cx, base-42, cw, 2, OXIDE).rect(cx+5, base-37, cw-10, 32, 'water')
    p.rect(502, base-88, 3, 46, OXIDE).rect(498, base-62, 11, 2, OXIDE).rect(500, base-76, 7, 2, OXIDE); m['box'] = [cx, base-88, cw, 88]
    m['cracks'] = [[[cx+cw//2, base-88, 2, 88]], [[cx+cw//4, base-42, 2, 42], [cx+cw*3//4, base-42, 2, 42]]]
    for i, (q, u) in enumerate(((cx+4, 'U1L'), (cx+cw-14, 'U1R'))): p.rect(q, base, 10, CL, JOINT); s.joints.append(dict(id=f'crown.{i}', a='crown', b=u, kind='stand', cells=[[q, base, 10, CL]]))
    # ---- the pod: a machine room hung off the west face, held only by its ties
    px, pw, py = 322, 70, GROUND-P*3-20
    m = s.module('pod', 'Hung plant room', px, py, pw, 64); p.rect(px, py, pw, 5, SLAB).rect(px, py+59, pw, 5, SLAB).rect(px, py+5, 5, 54, CLAD).rect(px+pw-5, py+5, 5, 54, COL).rect(px, py+12, 5, 18, WARM); s.lamp(px+22, py+5, WARM)
    # fuel beside a furnace, one wall between them. The furnace is lined with Wall, which nothing in here melts or eats
    p.rect(px+5, py+33, 30, 26, MATTE).rect(px+7, py+35, 26, 22, 'oil').rect(px+35, py+37, 26, 22, 'wall').rect(px+38, py+44, 20, 12, 'lava').rect(px+35, py+33, 3, 26, 'wall')
    m['cracks'] = [[[px+33, py, 5, 64]], [[px+16, py, 2, 64], [px+pw-14, py, 2, 64]]]; s.joint('pod-L2', 'pod', 'L2', [[px+pw, GROUND-P*3+39, 4, 5]], 'tie'); s.joint('pod-L3', 'pod', 'L3', [[px+pw-5, GROUND-P*4+38, 9, 6]], 'tie'); p.rect(px+pw-5, GROUND-P*4+44, 5, py-(GROUND-P*4+44), COL)
    # ---- the annex: a lower block across a service gap, joined by a bridge, with the fuel tank on its roof
    A, AW, AP = 716, 112, 72
    for k in range(3): s.bay(f'A{k}', f'Annex floor {2*k+1}', A, GROUND-AP*(k+1), AW, 30, 30, KIND[(k+1) % 5], 'r', 50, 60+k, f'A{k-1}' if k else 'ground', (0, 50, AW-8))
    by = GROUND-P*3+10; m = s.module('bridge', 'Skybridge', R+BW+4, by, A-R-BW-8, 34); bw = A-R-BW-8; bx = R+BW+4
    p.rect(bx, by, bw, 4, CLAD).rect(bx, by+29, bw, 5, SLAB); [p.rect(q, by+4, 3, 25, EDGE) for q in range(bx, bx+bw-2, 15)]; [p.rect(q+3, by+8, 12, 14, COOL if (q//15) % 3 else WARM) for q in range(bx, bx+bw-14, 15)]
    m['cracks'] = [[[bx+bw//2, by, 2, 34]], [[bx+bw//4, by, 2, 34], [bx+bw*3//4, by, 2, 34]]]; s.joint('bridge-R2', 'bridge', 'R2', [[bx-4, by+29, 4, 5]], 'tie'); s.joint('bridge-A2', 'bridge', 'A2', [[bx+bw, by+29, 4, 5]], 'tie')
    # ---- a roof pool on the annex, dry except in the stress tier
    pt = GROUND-AP*3; p.rect(A, pt-16, 4, 16, COL).rect(A+AW-4, pt-16, 4, 16, COL); s.zones['pool'] = [A+4, pt-13, AW-8, 13]; s.zones['metro'] = [mx0, my-26, 150, 22]
    lab(s, 'west', L, GROUND-P*2+44, 64, 32, 8, True); lab(s, 'crown', U-4, top-28, 79, 28, 25, False)
    p.rect(U-4, top-6, 3, 6, 'wall')                                          # a low lip on the weather side: most of the spill stays in
    return s
def finish(s):
    """weights and ratings from the finished drawing; nothing is typed in"""
    a = (s.p.a & 255); solid = np.isin(a, list(STRUCT)); lab = np.zeros(a.shape, np.int32); seam = np.zeros(a.shape, bool)
    for j in s.joints:
        for x, y, w, h in j['cells']: seam[y:y+h, x:x+w] = True
    body = solid & ~seam; key = {}
    def flood(sy, sx, v):
        st = [(sy, sx)]; lab[sy, sx] = v; n = 0
        while st:
            y, x = st.pop(); n += 1
            for u, t in ((y-1, x), (y+1, x), (y, x-1), (y, x+1)):
                if 0 <= u < H and 0 <= t < W and body[u, t] and not lab[u, t]: lab[u, t] = v; st.append((u, t))
        return n
    flood(H-1, 0, 1); bad = []
    for i, m in enumerate(s.modules):
        x, y, w, h = m['box']; ys, xs = np.nonzero(body[y:y+h, x:x+w] & (lab[y:y+h, x:x+w] == 0))
        if len(ys) == 0: bad.append(f"{m['id']}: nothing of its own; it is joined to {set(np.unique(lab[y:y+h, x:x+w]))-{0}}"); m['mass'] = 1; continue
        cnt = {};
        while len(ys): n = flood(y+ys[0], x+xs[0], i+2 if not cnt else 9000+len(bad)); cnt[len(cnt)] = n; ys, xs = np.nonzero(body[y:y+h, x:x+w] & (lab[y:y+h, x:x+w] == 0))
        m['mass'] = cnt[0]
        if len(cnt) > 1: bad.append(f"{m['id']}: {len(cnt)-1} loose parts inside it, {list(cnt.values())[1:6]} cells")
        gy, gx = np.nonzero(lab == i+2); m['box'] = [int(gx.min()), int(gy.min()), int(gx.max()-gx.min()+1), int(gy.max()-gy.min()+1)]; b = m['box']
        if (b[2]+2)*(b[3]+2) > 16384: bad.append(f"{m['id']}: bounding box {b[2]}x{b[3]} is too big to come loose")
    left = body & (lab == 0)
    if left.any(): ys, xs = np.nonzero(left); bad.append(f'{int(left.sum())} structural cells belong to no module, first at {xs[0]},{ys[0]}')
    # a column may hang from the floor above for a while, so nothing but that floor may touch its side
    name = {i+2: m['id'] for i, m in enumerate(s.modules)}
    for j in s.joints:
        if j['kind'] == 'stand':
            for x, y, w, h in j['cells']:
                if h < 9: continue
                for q in (x-1, x+w):
                    near = {name.get(int(v), 'the ground') for v in np.unique(lab[y:y+h-3, q])[1 if lab[y:y+h-3, q].min() == 0 else 0:]}-{j['a']}
                    if near: bad.append(f"{j['id']}: its side touches {sorted(near)}")
    mass = {m['id']: m['mass'] for m in s.modules}; top = {m['id']: m['box'][1] for m in s.modules}; load = dict(mass)
    for m in sorted(s.modules, key=lambda m: m['box'][1]):
        legs = [j for j in s.joints if j['a'] == m['id'] and j['kind'] == 'stand']; wide = sum(c[2] for j in legs for c in j['cells']) or 1
        for j in legs:
            share = load[m['id']]*sum(c[2] for c in j['cells'])/wide; j['rating'] = round(share*SAFETY)
            if j['b'] != 'ground': load[j['b']] += share
    for j in s.joints:
        if j['kind'] == 'tie': hung = [q for q in (j['a'], j['b']) if not any(t['a'] == q and t['kind'] == 'stand' for t in s.joints)]; j['rating'] = round(mass[hung[0]]*SAFETY*.8) if hung else round(min(mass[j['a']], mass[j['b']])*.55)
    return bad
if __name__ == '__main__':
    s = draw(); bad = finish(s); raw = s.p.a.astype('<u2').tobytes(); OUT.mkdir(parents=True, exist_ok=True); (OUT/'theatre.play').write_bytes(zlib.compress(raw, 9))
    ids = lambda m: ID[m] if m else 0
    flat = lambda rows: [[*map(int, at), int(ids(a)), int(ids(b))] for at, a, b in rows]
    shows = [dict(id=k, name=n, hint=t, swaps=flat(sw(s.zones)), bear=b, crush=c, impact=i) for k, n, t, sw, b, c, i in SHOWS]; tiers = [dict(id=k, name=n, hint=t, swaps=flat(sw(s.zones)), **({'crew': CREW} if k == 'crew' else {})) for k, n, t, sw in TIERS]
    d = dict(format='cybersand-collapse-theatre', version=1, id='theatre', title='Collapse Theatre', extent=[W, H], ground=GROUND, shots=SHOTS, shows=shows, tiers=tiers, modules=s.modules, joints=s.joints, play=dict(file='theatre', bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest()))
    (OUT/'theatre.json').write_text(json.dumps(d, separators=(',', ':'))+'\n', 'utf8', newline='\n')
    print(len(s.modules), 'modules', sum(m['mass'] for m in s.modules), 'cells in them;', len(s.joints), 'joints;', (OUT/'theatre.play').stat().st_size, 'bytes'); print('\n'.join('  ! '+b for b in bad) or '  every module is one piece and small enough')
    if len(sys.argv) > 1:
        from PIL import Image
        Image.fromarray(RGB[s.p.a & 255]).save(sys.argv[1])
