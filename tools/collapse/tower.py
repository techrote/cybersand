"""tower.py [preview.png] : draws the Collapse Theatre tower as real materials and writes godot/data/collapse/theatre.json + .play

The building is modules on joints. A module is one coherent piece of building, small enough to come loose (at most 16384
cells of bounding box); a joint is a short band of steel plate between two modules and the only thing connecting them.
Ratings are worked out here from the finished drawing: each joint carries its share of the weight above it with SAFETY to
spare, so the building stands until something takes a joint away. Which joint goes next is decided while it runs, by
workbench_structure_model.gd. Nothing in this file says when anything falls."""
import json, sys, zlib, hashlib
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'exemplar_maps')]
from art import *
OUT = REPO/'godot/data/collapse'; W, H, GROUND = 1024, 704, 620
STRUCT = {1, 7, 31, 40, 43, 57, 58, 62, 63, 64, 66, 70, 71, 72}      # what a loose piece can be made of
SLAB, COL, WALL, CLAD, JOINT = PALE, BOARD, LIME, 'painted-steel@paint-midnight', 'painted-steel@paint-signal'
WARM, COOL, DARK = 'dark-glass@glass-lit', 'dark-glass@glass-lit-cool', PANE
SAFETY = 1.9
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
    def bay(s, key, name, x, y, w, storeys, h, kinds, face='', mid=None, seed=0):
        """a frame of slabs and columns; `face` is the side that shows cladding and windows"""
        p, T, C = s.p, 6, 8; m = s.module(key, name, x, y, w, storeys*h-2)
        for k in range(storeys):
            top = y+k*h; bot = top+h-(2 if k == storeys-1 else 0)
            p.rect(x, top, w, T, SLAB).rect(x, top+T-1, w, 1, MATTE)
            for cx in (x, x+w-C): p.rect(cx, top+T, C, bot-top-T, COL)
            if face:
                fx = x if face == 'l' else x+w-C
                p.rect(fx, top+T, C, bot-top-T, 0).rect(fx+(0 if face == 'l' else C-3), top+T, 3, bot-top-T, CLAD).rect(fx+(3 if face == 'l' else 0), top+T, 5, 4, COL).rect(fx+(3 if face == 'l' else 0), bot-7, 5, 7, COL)
                p.rect(fx+(0 if face == 'l' else C-3), top+T+5, 3, bot-top-T-13, WARM if s.g.random() < .62 else DARK)
            if mid: p.rect(x+mid, top+T, 5, bot-top-T, WALL).rect(x+mid, bot-17, 5, 17, 0) if k % 2 else p.rect(x+mid, top+T, 5, bot-top-T, WALL)
            last = k == storeys-1; floor = bot if not last else bot
            if not last: # rooms need a floor of their own; the lowest storey stands open on the module below
                a = x+C; b = x+w-C; cut = x+mid if mid else None
                for i, (ra, rb) in enumerate(((a, cut), (cut+5, b)) if cut else ((a, b),)): s.room(ra, top+T, rb-ra, floor-top-T, kinds[(k*2+i) % len(kinds)], seed*31+k*7+i)
            else:
                a = x+C; b = x+w-C; n = 2 if w > 90 else 1
                for i in range(n): s.lamp(a+(b-a)*(2*i+1)//(2*n), top+T, COOL if s.g.random() < .6 else WARM, 12)
        c = x+w//2+(3 if mid and abs(mid-w//2) < 5 else 0)
        m['cracks'] = [[[c+7, y+k*h, 2, T] for k in range(storeys)]+([[x, y+h+T+6, C, 2]] if storeys > 1 else []), [[x+w-C, y+T+8, C, 2], [x+w//4, y, 2, T]]]
        return m
    def stand(s, a, b, xs, y, w=8): s.joint(f'{a}>{b}', a, b, [[x, y, w, 2] for x in xs])
    def legs(s, a, b, xs, y, w=8):
        """one joint a column, so they can go one after another"""
        for i, x in enumerate(xs): s.joint(f'{a}.{i}', a, b, [[x, y, w, 2]])
    def tie(s, a, b, x, ys, w=2, h=5): s.joint(f'{a}-{b}', a, b, [[x, y, w, h] for y in ys], 'tie')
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
        m['cracks'] = [[[a+w//2, GROUND, 2, 14]], [[a+w//4, GROUND, 2, 14]]]; s.joint(k+'.l', k, 'ground', [[a-4, GROUND+2, 4, 4]]); s.joint(k+'.r', k, 'ground', [[a+w, GROUND+2, 4, 4]])
    # ---- the shaft: two bays wide, five modules high, each module two storeys of 38
    L, R, BW, SH = 396, 518, 119, 38; rows = []
    KIND = [['store', 'plant'], ['office', 'store'], ['office', 'home'], ['home', 'bath'], ['home', 'office']]
    for k in range(5):
        y0 = GROUND-76*(k+1)
        s.bay(f'L{k}', f'West bay {2*k+1}-{2*k+2}', L, y0, BW, 2, SH, KIND[k], 'l', 52, 10+k); s.bay(f'R{k}', f'East bay {2*k+1}-{2*k+2}', R, y0, BW, 2, SH, KIND[(k+2) % 5], 'r', 60, 20+k)
        for side, x in (('L', L), ('R', R)): s.legs(f'{side}{k}', f'{side}{k-1}' if k else 'ground', (x, x+52, x+BW-8) if side == 'L' else (x, x+60, x+BW-8), y0+74)
        s.tie(f'L{k}', f'R{k}', L+BW, (y0, y0+38), R-L-BW, 5)
    # ---- setback: narrower, off centre, so the skyline steps
    U, UW = 424, 86; top = GROUND-380
    for k in range(2):
        y0 = top-68*(k+1)
        for i, x in enumerate((U, U+UW+2)):
            key = f'U{k}{"LR"[i]}'; s.bay(key, f'Upper floor {11+k*2}', x, y0, UW, 2, 34, KIND[(k+i*2) % 5], 'lr'[i], None, 40+k*2+i); s.legs(key, f'U{k-1}{"LR"[i]}' if k else ('L4', 'R4')[i], (x, x+UW-8), y0+66)
        s.tie(f'U{k}L', f'U{k}R', U+UW, (y0, y0+34))
    # ---- crown: the water tank, the sign and the mast
    ct = top-136; cx, cw = 448, 112
    m = s.module('crown', 'Crown tank', cx, ct-44, cw, 42); p.rect(cx, ct-44, 4, 42, EDGE).rect(cx+cw-4, ct-44, 4, 42, EDGE).rect(cx, ct-6, cw, 4, EDGE); p.rect(cx+4, ct-36, cw-8, 30, 'water')
    p.rect(cx+14, ct-6, 6, 2, MATTE); m['cracks'] = [[[cx+cw//2, ct-6, 2, 4]], [[cx, ct-26, 4, 2]]]; s.legs('crown', 'U1L', (cx+6,), ct-2); s.joint('crown>U1R', 'crown', 'U1R', [[cx+cw-14, ct-2, 8, 2]])
    m = s.module('mast', 'Mast', 498, ct-92, 12, 46); p.rect(502, ct-92, 3, 90-44, OXIDE).rect(498, ct-60, 12, 2, OXIDE).rect(500, ct-76, 8, 2, OXIDE).rect(cx, ct-46, cw, 2, OXIDE); s.modules.pop(); p.rect(502, ct-46, 3, 2, OXIDE)
    s.modules[-1]['box'] = [cx, ct-92, cw, 90]
    # ---- the pod: a machine room hung off the west face, held only by its ties
    px, pw, py = 324, 68, GROUND-76*3-30
    m = s.module('pod', 'Hung plant room', px, py, pw, 58); p.rect(px, py, pw, 5, SLAB).rect(px, py+53, pw, 5, SLAB).rect(px, py+5, 5, 48, CLAD).rect(px+pw-5, py+5, 5, 48, COL).rect(px, py+14, 5, 26, WARM); s.room(px+5, py+5, pw-10, 48, 'plant', 71)
    m['cracks'] = [[[px+pw//2, py, 2, 5], [px+pw//2, py+53, 2, 5]], [[px+pw-5, py+26, 5, 2]]]; s.joint('pod-L2', 'pod', 'L2', [[px+pw, py+53, 4, 5]], 'tie'); s.joint('pod-L3', 'pod', 'L3', [[px+pw, py, 4, 5]], 'tie')
    # ---- the annex: a lower block across a service gap, joined by a bridge, with the fuel tank on its roof
    A, AW = 716, 112
    for k in range(3):
        y0 = GROUND-72*(k+1); s.bay(f'A{k}', f'Annex {k+1}', A, y0, AW, 2, 36, KIND[(k+1) % 5], 'r', 50, 60+k); s.legs(f'A{k}', f'A{k-1}' if k else 'ground', (A, A+50, A+AW-8), y0+70)
    by = GROUND-76*3+38; m = s.module('bridge', 'Skybridge', R+BW+4, by, A-R-BW-8, 34); bw = A-R-BW-8; bx = R+BW+4
    p.rect(bx, by, bw, 4, CLAD).rect(bx, by+29, bw, 5, SLAB); [p.rect(q, by+4, 3, 25, EDGE) for q in range(bx, bx+bw-2, 15)]; [p.rect(q+3, by+8, 12, 14, COOL if (q//15) % 3 else WARM) for q in range(bx, bx+bw-14, 15)]
    m['cracks'] = [[[bx+bw//2, by, 2, 4], [bx+bw//2, by+29, 2, 5], [bx+bw//2, by+8, 2, 14]]]; s.joint('bridge-R2', 'bridge', 'R2', [[bx-4, by+29, 4, 5]], 'tie'); s.joint('bridge-A2', 'bridge', 'A2', [[bx+bw, by+29, 4, 5]], 'tie')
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
    d = dict(format='cybersand-collapse-theatre', version=1, id='theatre', title='Collapse Theatre', extent=[W, H], ground=GROUND, joint_material=ID[JOINT] & 255, triggers=[dict(tick=90, joint='L1>L0.0'.replace('L1>L0', 'L1'), shows=['west'])], modules=s.modules, joints=s.joints, play=dict(file='theatre', bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest()))
    (OUT/'theatre.json').write_text(json.dumps(d, separators=(',', ':'))+'\n', 'utf8', newline='\n')
    print(len(s.modules), 'modules', sum(m['mass'] for m in s.modules), 'cells in them;', len(s.joints), 'joints;', (OUT/'theatre.play').stat().st_size, 'bytes'); print('\n'.join('  ! '+b for b in bad) or '  every module is one piece and small enough')
    if len(sys.argv) > 1:
        from PIL import Image
        Image.fromarray(RGB[s.p.a & 255]).save(sys.argv[1])
