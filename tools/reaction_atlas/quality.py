"""Before/after bench for tuned reactions.
  quality.py run OUT Fire[,Grid...] [--shifts N]        measure REACTION_ATLAS_PLAYER, write OUT/<Grid>.json, print a table
  quality.py diff BEFORE AFTER Grid                      print the two tables side by side
Fuel numbers: lit = first tick any fuel burns; new = first tick fuel that never touched the starting flames burns or is gone;
reach = cells from those flames to the furthest burning or burnt fuel; lost = fuel cells gone or changed at the end;
half = tick at which half the fuel is gone; out = last tick with burning fuel or fire."""
import sys, importlib, concurrent.futures as cf
from lab_core import *
SHIFTS = ((0, 0), (13, 7), (37, 26), (50, 61), (6, 33), (27, 48))
HOT = [ID[m] for m in ('fire', 'lava', 'spark')]
def dilate(m, n=1):
    for _ in range(n):
        p = np.pad(m, 1); m = np.zeros_like(m)
        for dy in (0, 1, 2):
            for dx in (0, 1, 2): m |= p[dy:dy+m.shape[0], dx:dx+m.shape[1]]
    return m
def fuel(fr, i):
    s = np.s_[i['y']:i['y']+i['h'], i['x']:i['x']+i['w']]; ids = [ID[m] for m in i['p'].fuel]
    m0 = fr[0][1][s][..., 0]; f0 = np.isin(m0, ids); src = np.isin(m0, HOT); band = dilate(src) & f0 if src.any() else np.zeros_like(f0)
    yy, xx = np.nonzero(src) if src.any() else (np.array([0]), np.array([0])); d = np.maximum(np.maximum(xx.min()-np.arange(m0.shape[1]), np.arange(m0.shape[1])-xx.max()), 0)[None, :]
    d = np.maximum(d, np.maximum(np.maximum(yy.min()-np.arange(m0.shape[0]), np.arange(m0.shape[0])-yy.max()), 0)[:, None])
    r = dict(lit=None, new=None, reach=0, half=None, out=0); n0 = int(f0.sum()); peak = 0
    for t, f in fr:
        q = f[s]; here = np.isin(q[..., 0], ids); hot = here & (q[..., 1] > 0) if i['p'].fuel[0] in BURNS else np.zeros_like(here)
        hit = f0 & (hot | ~here); lit = int(hot.sum()); peak = max(peak, lit)
        if t and hit.any():
            if r['lit'] is None: r['lit'] = t
            r['reach'] = max(r['reach'], int(d[hit].max()))
            if r['new'] is None and (hit & ~band).any(): r['new'] = t
        gone = n0-int(here.sum())
        if r['half'] is None and gone*2 >= n0: r['half'] = t
        if lit or (q[..., 0] == ID['fire']).any(): r['out'] = t
    c = counts(fr[-1][1][s][..., 0])
    r.update(fuel=n0, lost=n0-sum(c.get(m, 0) for m in i['p'].fuel), peak=peak, end={k: v for k, v in c.items() if k != 'wall'}, burning=bool(r['out'] >= fr[-1][0]))
    return r
BURNS = {m['name'] for m in MAT if m['kernel'] in ('Combustible', 'Coal', 'Oil')}
def one(name, shift, out, tag='', step=12):
    g = importlib.import_module('grid_'+name.lower()).build()
    if os.environ.get('QS_ONLY'):                          # QS_ONLY=R40,R41 keeps a retune loop short
        g = Grid(g.name, g.title, g.w, [e for e in g.exps if e.key in os.environ['QS_ONLY'].split(',')], ticks=g.ticks)
    g = g.shifted(*shift) if any(shift) else g
    fr, log = lab(g, [*range(0, g.ticks, step), g.ticks], Path(out)/f'{name}_{shift[0]}_{shift[1]}{tag}')
    m = importlib.import_module('grid_'+name.lower()); score = getattr(m, 'score', fuel)
    return {i['pocket']: dict(caption=i['p'].caption, exp=i['exp'].title, role=i['p'].role, **score(fr, i)) for i in g.index}
def run(name, out, shifts=2, pool=None):
    own = pool is None; pool = pool or cf.ProcessPoolExecutor(3)
    q = [pool.submit(one, name, s, out) for s in SHIFTS[:shifts]]; r = [f.result() for f in q]
    if own: pool.shutdown()
    return {k: [p[k] for p in r] for k in r[0]}
def cell(v): return '-' if v is None else f'{v:.0f}' if isinstance(v, float) else str(v)
def table(r):
    keys = [k for k, v in next(iter(r.values()))[0].items() if k not in ('caption', 'exp', 'role', 'end', 'burning', 'fuel') and not isinstance(v, dict)]
    for k, runs in r.items():
        print(f"{k:5}{runs[0]['role'][0]} {runs[0]['caption'][:22]:22} "+(f"of {runs[0]['fuel']:4} " if 'fuel' in runs[0] else '')+'  '.join(f"{q} {'/'.join(cell(p[q]) for p in runs)}" for q in keys)+(' STILL' if any(p.get('burning') for p in runs) else ''))
if __name__ == '__main__':
    a = sys.argv[1:]; n = 2
    if '--shifts' in a: k = a.index('--shifts'); n = int(a[k+1]); del a[k:k+2]
    if a[0] == 'run':
        for name in a[2].split(','):
            r = run(name, a[1], n); Path(a[1]).mkdir(parents=True, exist_ok=True); (Path(a[1])/f'{name}.json').write_text(json.dumps(r)); print('##', name); table(r)
    if a[0] == 'sweep':                                    # sweep OUT Grid name:tune name:tune ...   (tune is the dev DLL's RQ_TUNE string)
        res = {}
        with cf.ThreadPoolExecutor(3) as ex:
            def job(v, s):
                import subprocess
                tag, _, tune = v.partition(':'); d = Path(a[1])/tag; d.mkdir(parents=True, exist_ok=True)
                code = f"import sys,json;sys.path.insert(0,{str(HERE)!r});import quality;print('@@'+json.dumps(quality.one({a[2]!r},{s!r},{str(d)!r})))"
                q = subprocess.run([sys.executable, '-c', code], capture_output=True, text=True, env={**os.environ, 'RQ_TUNE': tune})
                if '@@' not in q.stdout: raise RuntimeError(q.stderr[-900:])
                return json.loads(q.stdout.split('@@')[1])
            jobs = {(v, s): ex.submit(job, v, s) for v in a[3:] for s in SHIFTS[:n]}
            for v in a[3:]: res[v.partition(':')[0]] = [jobs[v, s].result() for s in SHIFTS[:n]]
        for tag, r in res.items(): (Path(a[1])/tag/f'{a[2]}.json').write_text(json.dumps({k: [p[k] for p in r] for k in r[0]}))
        if a[2] != 'Fire':
            print(f"{'':28}{'want':>5}"+''.join(f'{t[:22]:>25}' for t in res)); print(f"{'':33}"+f"{'first goal peak last':>25}"*len(res))
            for k in next(iter(res.values()))[0]:
                q0 = next(iter(res.values()))[0][k]; row = f"{k:5}{q0['caption'][:22]:23}{q0['want']:5}"
                for r in res.values(): row += f"{' '.join('/'.join(cell(p[k][q]) for p in r) for q in ('first', 'goal', 'peak', 'last')):>25}"
                print(row)
            sys.exit(0)
        print(f"{'':28}"+''.join(f'{t[:21]:>23}' for t in res)); print(f"{'':28}"+f"{'new half out lost%':>23}"*len(res))
        for k in next(iter(res.values()))[0]:
            row = f"{k:5}{next(iter(res.values()))[0][k]['caption'][:22]:23}"
            for r in res.values():
                av = lambda q: (lambda v: '-' if not v else f'{sum(v)/len(v):.0f}'+('' if len(v) == n else '*'))([p[k][q] for p in r if p[k][q] is not None])
                row += f"{av('new')+' '+av('half')+' '+av('out')+' '+format(100*sum(p[k]['lost'] for p in r)/n/r[0][k]['fuel'], '.0f')+'%':>23}"
            print(row)
