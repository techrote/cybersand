"""access.py MODULE [PICTURE OUT]    what a body on Play can stand on, and where a floor that looks continuous is not

A walk is a floor a small body can follow: steps of up to four cells, 24 rows of clear height, no deeper than a tray of still water.
Every end of a walk is a wall, a drop or the edge of the canvas. A wall with a matching floor behind it is either a deliberate bulkhead,
noted by the recipe through ship.shut, or a mistake. Platforms that hang or cantilever are not joins. Nothing here says how anyone should get about."""
from loads import BEARS
import importlib, sys
from ship import np, MAT
HEAD, STEP = 24, 4
HARD = [q['id'] for q in MAT if q['valid'] and q['state'] == 'Solid' and not q['movable']]


def walks(a, head=HEAD):
    """connected floors: a list of {x: floor row}"""
    solid = np.isin(a & 65535, HARD); H, W = solid.shape; clear = np.zeros((H, W), np.int32)
    for y in range(1, H): clear[y] = np.where(solid[y-1], 0, clear[y-1]+1)          # open rows above row y
    stand = solid & (clear >= head); name = {}; out = []
    cols = [np.flatnonzero(stand[:, x]).tolist() for x in range(W)]; live = {}
    parent = []
    def find(i):
        while parent[i] != i: parent[i] = parent[parent[i]]; i = parent[i]
        return i
    ident = []
    for x in range(W):
        now = {}
        for y in cols[x]:
            near = [i for v, i in live.items() if abs(v-y) <= STEP]
            if near:
                i = near[0]
                for j in near[1:]: parent[find(j)] = find(i)
            else: i = len(parent); parent.append(i)
            now[y] = i; ident.append((x, y, i))
        live = now
    got = {}
    for x, y, i in ident: got.setdefault(find(i), []).append((x, y))
    return [sorted(v) for v in got.values() if len(v) >= 14], solid


def ends(walk, solid):
    """(side, x, row, what) for both ends of a walk"""
    H, W = solid.shape; out = []
    for side, (x, y) in ((-1, walk[0]), (1, walk[-1])):
        q = x+side
        if q < 0 or q >= W: out.append((side, x, y, 'edge')); continue
        body = solid[max(0, y-HEAD+4):y-STEP, q]; out.append((side, x, y, 'wall' if body.any() else 'drop'))
    return out


def joins(ws, solid, reach=44, slack=12):
    """walls between two floors that match: (x0, x1, left row, right row)"""
    left = [(x, y) for w in ws for s, x, y, k in ends(w, solid) if s < 0 and k == 'wall']; right = [(x, y) for w in ws for s, x, y, k in ends(w, solid) if s > 0 and k == 'wall']
    return sorted({(x+1, u, y, v) for x, y in right for u, v in left if 0 < u-x <= reach and abs(v-y) <= slack})


def lips(ws, solid, reach=40, slack=16):
    """open gaps between two floors that seem to continue"""
    right = [(x, y) for w in ws for s, x, y, k in ends(w, solid) if s > 0 and k == 'drop']; left = [(x, y) for w in ws for s, x, y, k in ends(w, solid) if s < 0 and k == 'drop']
    return sorted({(x+1, u, y, v) for x, y in right for u, v in left if 0 < u-x <= reach and abs(v-y) <= slack})


def report(m):
    bulk = [(x0, x1, f, f) for x0, x1, f in getattr(m, 'bulk', ())]
    ws, solid = walks(m.P.a); js = joins(ws, solid); known = [j for j in js if any(a-10 <= (j[0]+j[1])/2 <= b+10 and c-14 <= j[2] <= d+14 for a, b, c, d in bulk)]; ls = lips(ws, solid); shut = [w for w in ws if all(e[3] == 'wall' for e in ends(w, solid))]
    return dict(walks=ws, solid=solid, joins=[j for j in js if j not in known], bulkheads=known, lips=ls, shut=shut)


def overlay(m, picture, out, view=None):
    from PIL import Image, ImageDraw
    r = report(m); im = Image.open(picture).convert('RGB'); vx, vy, vw, vh = view or (0, 0, m.w, m.h); k = im.width/vw; s = r['solid'][vy:vy+vh, vx:vx+vw]
    big = np.array(Image.fromarray(s.astype(np.uint8)*255).resize(im.size, 0)) > 0; edge = big & ~(np.roll(big, 1, 0) & np.roll(big, -1, 0) & np.roll(big, 1, 1) & np.roll(big, -1, 1)); a = np.array(im); a[big] = (a[big]*.55+np.array([120, 160, 255])*.45).astype(np.uint8); a[edge] = (190, 215, 255); im = Image.fromarray(a); g = ImageDraw.Draw(im); P = lambda x, y: ((x-vx)*k, (y-vy)*k)
    for w in r['walks']: g.point([P(x, y-2) for x, y in w], (90, 255, 120)); [g.rectangle((*P(x, y-3), *P(x+1, y-1)), fill=(90, 255, 120)) for x, y in w]
    for x0, x1, y0, y1 in r['joins']: g.rectangle((*P(x0-3, y0-34), *P(x1+3, y0+4)), outline=(255, 70, 70), width=2)
    for x0, x1, y0, y1 in r['bulkheads']: g.rectangle((*P(x0-3, y0-34), *P(x1+3, y0+4)), outline=(150, 150, 160), width=2)
    for x0, x1, y0, y1 in r['lips']: g.rectangle((*P(x0-3, y0-14), *P(x1+3, y0+6)), outline=(255, 210, 60), width=2)
    im.save(out); return r


def carried(s, x, f, w, h, to, up=4, down=12):
    """slide a box w by h, left edge x and feet on row f, along the floor to left edge `to`; None if it gets there, else where it stops"""
    step = 1 if to > x else -1
    while x != to:
        x += step; rows = [q for q in range(f-up, f+down+1) if s[q, x:x+w].any()]
        if not rows: return x, f, 'no floor'
        q = rows[0]
        if s[q-h:q, x:x+w].any(): return x, q, 'blocked'
        f = q
    return None


def openings(m, big=(26, 20), small=(15, 14)):
    """every opening the kit drew, tried on the finished cells. A door: the buggy's box from either side, or only as far as the doorway where a hatch lies on the other side. A hatch: footing
    beside it, a clear drop for someone on foot, and no more than 40 rows between one foothold and the next on the way back up"""
    s = np.isin(m.P.a & 65535, BEARS); s[-1] = True; bad = []; n = {'door': 0, 'hatch': 0}
    def floor(x, w, y): r = [q for q in range(max(20, y-30), min(m.h, y+40)) if s[q, x:x+w].any() and not s[q-14:q, x:x+w].any()]; return min(r, key=lambda q: abs(q-y)) if r else None
    for kind, x0, x1, y in getattr(m, 'ways', ()):
        n[kind] = n.get(kind, 0)+1
        if kind == 'door':
            shaft = any(k != 'door' and abs(v-y) < 3 and (0 <= q-x1 < 14 or 0 <= x0-r < 14) for k, q, r, v in m.ways)
            for w, h in (small,) if shaft else (big, small):
                for a, b in ((x0-6-w, x1-w), (x1-w, x0-6-w)) if shaft else ((x0-12-w, x1+12), (x1+12, x0-12-w)):
                    f = floor(a, w, y); r = (a, y, 'no footing') if f is None else carried(s, a, f, w, h, b)
                    if r: bad.append((kind, x0, y, f'{w}x{h}', 'from the '+('west' if a < b else 'east'), r))
        else:
            sides = [q for q in (x0-3-small[0], x1+3) if 0 <= q <= m.w-small[0] and s[y:y+3, q:q+small[0]].any(1).any()]
            if not sides: bad.append((kind, x0, y, 'no footing beside it'))
            x = next((q for q in range(x0, x1-small[0]+1) if not s[y-2:y+38, q:q+small[0]].any()), None)
            if x is None: bad.append((kind, x0, y, 'no clear drop')); continue
            b = y+38
            while b < m.h-1 and not s[b, x:x+small[0]].any(): b += 1
            lo, hi = max(0, x0-22), min(m.w, x1+22); feet = sorted({q for c in range(lo, hi) for q in np.flatnonzero(s[y:b+1, c] & ~s[y-1:b, c])+y}); gaps = [(int(q-p), int(p)) for p, q in zip(feet, feet[1:]) if q-p > 40]
            if gaps: bad.append((kind, x0, y, 'climb', max(gaps)))
    return n, bad


if __name__ == '__main__':
    mod = importlib.import_module(sys.argv[1]); m = mod.draw(); r = overlay(m, sys.argv[2], sys.argv[3]) if len(sys.argv) > 3 else report(m)
    print(sys.argv[1], len(r['walks']), 'walks,', len(r['shut']), 'walled at both ends,', len(r['joins']), 'unexplained walls,', len(r['bulkheads']), 'bulkheads,', len(r['lips']), 'gaps that look continuous'); [print('  wall x %d-%d rows %d | %d' % j) for j in r['joins']]; [print('  gap  x %d-%d rows %d | %d' % j) for j in r['lips']]

    n, bad = openings(m); print('openings', n, 'faults', len(bad)); [print('  ', *q) for q in bad]
