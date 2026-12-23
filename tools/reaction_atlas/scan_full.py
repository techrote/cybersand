"""scan_full.py OUT [N] [POCKETS]   every grid pocket copied to N odd offsets of one World and triggered: does the label hold wherever it is drawn?"""
import sys, grid_full as F, grid_mech as M, rooms as R
from lab_core import *
from concurrent.futures import ThreadPoolExecutor
def one(a):
    g, i, n = a; p = i['p']; w, h = i['w']+2*T, i['h']+2*T; cols = max(1, min(n, 2000//(w+9))); rows = -(-n//cols); W_, H_ = (max(512, -(-v//64)*64) for v in (cols*(w+9)+16, rows*(h+13)+16))
    base = F.armed(g, i['pocket']).a[i['y']-T:i['y']+i['h']+T, i['x']-T:i['x']+i['w']+T]; a = np.zeros((H_, W_), np.uint16); at = []
    for k in range(n):
        x, y = 4+(k % cols)*(w+9)+(k*3+k//cols) % 8, 4+(k//cols)*(h+13)+(k*5+k//cols*3) % 12; a[y:y+h, x:x+w] = base; at.append(dict(i, x=x+T, y=y+T))
    fr, log = lab(R.Frame(a), [*range(0, g.ticks, 12), g.ticks], Path(sys.argv[1])/i['pocket'], 3); done = [[t is not None for _, t in M.stages(fr, j)] for j in at]
    whole = sum(all(d) for d in done); return i['pocket'], p.role, p.caption, whole, n, [sum(c) for c in zip(*done)], [s[0] for s in p.stages]
n = int(sys.argv[2]) if len(sys.argv) > 2 else 24; only = sys.argv[3].split(',') if len(sys.argv) > 3 else None; bad = 0
jobs = [(g, i, n) for g in (F.standard(), F.advanced()) for i in g.index if not only or i['pocket'] in only or i['exp'].key in only]
with ThreadPoolExecutor(3) as ex:
    for k, role, cap, whole, n, per, names in ex.map(one, jobs):
        ok = whole == (0 if role == 'control' else n); bad += not ok; print('ok  ' if ok else 'BAD ', k, role[0], cap[:30].ljust(30), f'{whole}/{n}', '; '.join(f'{a} {b}' for a, b in zip(names, per)), flush=True)
print('pockets off label:', bad); sys.exit(1 if bad else 0)
