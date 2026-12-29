"""Build, measure and compare the Reaction Atlas.
  atlas.py measure OUT [Grid ...] [--workers N]   run the native World, write OUT/<Grid>.json
  atlas.py check OUT [Grid ...]                   rerun and compare with the committed baseline
"""
import sys, concurrent.futures as cf
import grid_contact, grid_state, grid_life, grid_flora, grid_smart, grid_mech, grid_show
from lab_core import *
GRIDS = {'Contact-Wet': grid_contact.wet, 'Contact-Hot': grid_contact.hot, 'States': grid_state.build, 'Life': grid_life.build,
         'Flora': grid_flora.build, 'Smart': grid_smart.build, 'Mechanisms': grid_mech.build, 'Showcases': grid_show.build}
BASE = HERE/'baseline'
GAS = {'smoke', 'steam', 'foam', 'fire'}
LIT = {'memory-mesh', 'synaptech', 'pulse-cell', 'metal', 'conductive-granules', 'edge-weaver', 'nutrient-vein', 'branchite'}|{m['name'] for m in MAT if m['kernel'] in ('Combustible', 'Coal')}
GLOW = {m['name'] for m in MAT if m['kernel'] in ('Combustible', 'Coal')}         # flicker on lava forever; says it runs, not that it progresses
def cut(f, i): return f[i['y']:i['y']+i['h'], i['x']:i['x']+i['w']]
def lit(q):
    out = {}
    for m in LIT:
        n = int(((q[..., 0] == ID[m]) & (q[..., 1] > 0)).sum())
        if n: out[m] = n
    return out
def held_out(start): return {m for m in start if 150 <= ID[m] <= 155}
def near(a, b, m): return abs(a-b) <= (max(6, .2*a) if m in ('water', 'brine') else 0)   # moving liquid splits into partial cells
LIVING = {ID[m] for m in ('plant', 'fungus', 'branchite')}|set(range(150, 156))|set(range(167, 198))
def verdict(rows, end, i, energy):
    """rows = [(tick, counts, lit)]. Returns (verdict, reason, last tick that changed anything lasting)."""
    t0, c0, l0 = rows[0]; c1, l1 = rows[-1][1:]
    new = set().union(*(c for _, c, _ in rows))-set(c0)
    ran = new or any(not near(n, c.get(m, 0), m) for _, c, _ in rows for m, n in c0.items()) or any(l != l0 for *_, l in rows)
    held = [NAME[m] for m in LIVING if NAME[m] in c0 and i['p'].role != 'working']
    burnt = held and all(a == 0 for x, y, m, a in energy if NAME[int(m)] in held) and [int(m) for *_, m, a in energy if 150 <= m <= 155]
    if not ran and burnt: return 'never started', 'its growth energy ran out while it was blocked', 0
    if not ran: return 'never started', 'no cell changed'+(', energy kept' if any(a for *_, a in energy) else ''), 0
    keep = lambda c: {m: n for m, n in c.items() if m not in GAS or m in c0}
    last = 0
    for (ta, a, la), (tb, b, lb) in zip(rows, rows[1:]):
        a, b = keep(a), keep(b); la, lb = ({m: n for m, n in l.items() if m not in GLOW} for l in (la, lb))
        if any(not (a.get(m, 0) == b.get(m, 0) or m in ('water', 'brine') and near(a.get(m, 0), b.get(m, 0), m)) for m in {*a, *b}) or la != lb: last = tb
    gone = [m for m, n in c0.items() if c1.get(m, 0) <= .02*n]
    solid = lambda c: {m: n for m, n in c.items() if m not in GAS and m not in ('water', 'brine')}
    if i['p'].role == 'control' and set(gone) <= GAS|{'spark'} and solid(c0) == solid(c1) and new <= {'smoke', 'water'}:
        aged = gone or [m for m in c0 if m in GAS]
        return 'never started', 'only the '+', '.join(aged)+' aged out' if aged else 'only the source ran', last
    rule = getattr(i['exp'], 'rule', None)
    if rule:
        s, t = rule['s'], rule['t']
        started = any(c.get(m, 0) for _, c, _ in rows if _ is not None for m in (rule['ps'], rule['pt']) if m not in c0 and not (m == 'smoke' and s == 'fire')) \
            or any(c.get(t, 0) != c0.get(t, 0) for _, c, _ in rows if t not in ('water', 'brine'))
        if not started and 'INSTEAD' not in i['p'].caption: return 'never started', 'the rule never fired', last
    if last > .92*end: return 'still running', f'changing at tick {last}', last
    grown = [NAME[m] for m in LIVING if NAME[m] in c0 and (max(c.get(NAME[m], 0) for _, c, _ in rows) > c0[NAME[m]])]
    if grown and not [m for m in gone if m not in GAS]:
        left = sum(int(a & 255) for x, y, m, a in energy if NAME[int(m)] in grown and int(m) in LIVING)
        return ('ran until depleted', 'growth energy spent: '+', '.join(grown), last) if left == 0 else ('stuck halfway', f'growth stopped with {left} energy unspent', last)
    if gone: return 'ran until depleted', 'used up: '+', '.join(gone), last
    spent = [m for m in l0 if m not in l1 and m in ('edge-weaver', 'pulse-cell')]
    if spent: return 'ran until depleted', 'energy spent: '+', '.join(spent), last
    if all(near(n, c1.get(m, 0), m) for m, n in c0.items()): return 'runs without using anything up', 'no starting material lost', last
    return 'stuck halfway', 'left: '+', '.join(m for m in c0 if m != 'wall'), last
def measure(name, out, workers=2, frames=False, shift=(0, 0)):
    g = GRIDS[name]()
    if any(shift): g = g.shifted(*shift)
    run = grid_mech.armed(g) if name in ('Mechanisms', 'Showcases') else g
    fr, log = (grid_mech.solo if run is not g else lab)(g, schedule(g.ticks), Path(out)/(name+'_%d_%d' % shift if any(shift) else name), workers)
    en = ENERGY[run.sha]
    pockets = {}
    for i in g.index:
        rows = [(t, counts(cut(f, i)[..., 0]), lit(cut(f, i))) for t, f in fr]
        start = counts(cut(run.a, i))
        mine = en[(en[:, 0] >= i['x']) & (en[:, 0] < i['x']+i['w']) & (en[:, 1] >= i['y']) & (en[:, 1] < i['y']+i['h'])].tolist()
        v, why, last = verdict(rows, g.ticks, i, mine)
        first = next((t for t, c, l in rows if t and (set(c)-set(rows[0][1]) or l != rows[0][2] or any(not near(n, c.get(m, 0), m) for m, n in rows[0][1].items()))), None)
        peak = {}
        for t, c, _ in rows:
            for m, n in c.items():
                if m not in start and n > peak.get(m, (0, 0))[0]: peak[m] = (n, t)
        mid = [rows[k] for k in sorted({len(rows)//4, len(rows)//2, 3*len(rows)//4})]
        d = dict(role=i['p'].role, caption=i['p'].caption, exp=i['exp'].key, start=start, end=rows[-1][1], first=first, last=last, verdict=v, why=why,
                 new={m: dict(first=next(t for t, c, _ in rows if m in c), peak=peak[m][0], peak_tick=peak[m][1]) for m in peak},
                 stages=[dict(tick=t, cells=c, lit=l) for t, c, l in mid],
                 lit_peak={m: max(l.get(m, 0) for *_, l in rows) for m in LIT if any(m in l for *_, l in rows)}, lit_end=rows[-1][2])
        if hasattr(i['p'], 'stages'):
            q = grid_mech.stages(fr, i); d['chain'] = q; done = [t for _, t in q if t]
            d['verdict'] = 'completed' if all(t for _, t in q) else 'never started' if not done else 'stuck halfway'
            d['why'] = f'{len(done)} of {len(q)} stages reached'
        elif i['p'].goal and v != 'never started':
            m, n = i['p'].goal; hit = [t for t, c, l in rows if (l if m[-1] == '*' else c).get(m.rstrip('*'), 0) >= n and t]
            d['goal'] = [m, n, hit[0] if hit else None]
            if hit: d['verdict'], d['why'] = 'completed', f'{m.rstrip("*")} reached {n} at tick {hit[0]}; then '+(why if v != 'still running' else 'kept running')
            elif m[-1] != '*' and max(c.get(m, 0) for _, c, _ in rows) <= start.get(m, 0): d['verdict'], d['why'] = 'never started', f'{m} never grew; '+('its energy ran out while it waited' if m in held_out(start) else why)
            elif v != 'ran until depleted': d['verdict'], d['why'] = 'stuck halfway', f'{m.rstrip("*")} never reached {n}'
        if i['exp'].family == 'flora' and v != 'never started':
            m = next(k for k in start if ID[k] >= 167); n = max(c.get(m, 0) for _, c, _ in rows); d['peak'] = [m, n]
            if i['p'].role == 'working': fed = n; d['verdict'], d['why'] = 'completed', f'grew to {n} cells; '+why
            elif i['p'].role == 'control': d['verdict'], d['why'] = 'stuck halfway', f'{n} cells from its own reserve, {fed} when fed'
        d['energy'] = {NAME[m]: sum(q[3] & 255 for q in mine if q[2] == m) for m in {q[2] for q in mine}}
        pockets[i['pocket']] = d
    if name == 'Showcases' and not any(shift): broken(pockets, out, workers, g.ticks)
    walls = all(bool((f[g.a == WALL][:, 0] == WALL).all()) for _, f in fr)
    res = dict(grid=name, sha256=g.sha, width=g.w, height=g.h, ticks=g.ticks, workers=workers, shells_intact=walls,
               ms_per_tick=float(re.search(r'ms_per_tick=([\d.]+)', log)[1]), pockets=pockets)
    if any(shift): return res
    (Path(out)/f'{name}.json').write_text(json.dumps(res, indent=0, sort_keys=False)+'\n', encoding='utf8')
    if frames: return res, fr, g
    return res
def broken(pockets, out, workers, ticks):
    """Run each showcase again with its one documented change; the named stage must then never happen."""
    g = GRIDS['Showcases']()
    for e in g.exps:
        p = e.pockets[0]; name, p.draw, idx, *ink = p.breaks[0]; p.idx = idx; p.change = name
        if ink: p.gate = (*p.gate[:4], ink[0])
    g = Grid(g.name, g.title, g.w, g.exps); fr, _ = grid_mech.solo(g, schedule(ticks), Path(out)/'Showcases_broken', workers)
    for i in g.index:
        q = grid_mech.stages(fr, i)
        pockets[i['pocket']]['break'] = dict(change=i['p'].change, stage=q[i['p'].idx][0], blocked=q[i['p'].idx][1] is None, chain=q, end=counts(cut(fr[-1][1], i)[..., 0]))
def compare(a, b):
    bad = [f'{k}.{f}' for k in a['pockets'] for f in ('start', 'end', 'first', 'last', 'verdict', 'new', 'stages', 'chain', 'goal', 'energy', 'break', 'lit_peak', 'lit_end')
           if json.loads(json.dumps(a['pockets'][k].get(f))) != json.loads(json.dumps(b['pockets'].get(k, {}).get(f)))]
    if a['sha256'] != b['sha256']: bad.insert(0, 'plane sha256')
    return bad
if __name__ == '__main__':
    a = sys.argv[1:]; w = 2
    if '--workers' in a: k = a.index('--workers'); w = int(a[k+1]); del a[k:k+2]
    mode, out, names = a[0], a[1], a[2:] or list(GRIDS)
    if mode == 'shift':    # the same layouts at three other canvas positions, nine for the chains
        base = {n: json.loads((Path(out)/f'{n}.json').read_text(encoding='utf8')) for n in names}; tab = {}
        with cf.ProcessPoolExecutor(1 if set(names) <= {'Mechanisms', 'Showcases'} else 3) as ex:
            jobs = [(n, s, ex.submit(measure, n, out, 2, False, s)) for n in names for s in ((13, 7), (37, 26), (50, 61))+(((6, 33), (27, 48), (1, 1), (3, 2), (22, 15), (45, 12)) if n in ('Mechanisms', 'Showcases') else ())]
            for n, s, f in jobs:
                for k, p in f.result()['pockets'].items(): tab.setdefault(n, {}).setdefault(k, []).append([list(s), p['verdict'], p['first'], p['last']])
        for n in names:
            for k, v in tab[n].items():
                same = sum(q[1] == base[n]['pockets'][k]['verdict'] for q in v)
                if same < len(v): print(n, k, base[n]['pockets'][k]['caption'], '|', base[n]['pockets'][k]['verdict'], '|', [q[1] for q in v])
        f = Path(out)/'shift.json'; f.write_text(json.dumps({**(json.loads(f.read_text()) if f.is_file() else {}), **tab})+'\n'); sys.exit(0)
    ok = True; names = sorted(names, key=lambda n: ['Contact-Hot', 'Contact-Wet', 'States', 'Flora', 'Mechanisms', 'Showcases', 'Life', 'Smart'].index(n))   # slowest first
    with cf.ProcessPoolExecutor(3 if w < 3 else 2) as ex:  # at most six simulation threads, so the PC stays usable
        for n, f in [(n, ex.submit(measure, n, out, w)) for n in names]:
            r = f.result(); line = f"{n}: {len(r['pockets'])} pockets, {r['ticks']} ticks, {r['ms_per_tick']} ms/tick, shells intact {r['shells_intact']}"
            ok &= r['shells_intact']
            if mode == 'check':
                bad = compare(json.loads((BASE/f'{n}.json').read_text(encoding='utf8')), r); ok &= not bad
                line += ', matches baseline' if not bad else f', {len(bad)} DIFFERENCES: '+' '.join(bad[:12])
            print(line, flush=True)
    sys.exit(0 if ok else 1)
