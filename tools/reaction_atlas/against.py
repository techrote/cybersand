"""against.py CONTROL_DIR NEW_DIR   every pocket of a finished `atlas.py measure` or `quality.py run` that differs between two builds."""
import sys, json
from pathlib import Path
a, b = map(Path, sys.argv[1:3]); total = 0
for p in sorted(a.glob('*.json')):
    q = b/p.name
    if not q.is_file(): print(p.stem, 'NOT RUN'); continue
    x, y = json.loads(p.read_text(encoding='utf8')), json.loads(q.read_text(encoding='utf8'))
    x, y = x.get('pockets', x), y.get('pockets', y); cut = lambda u, v: u[:min(len(u), len(v or []))] if isinstance(u, list) else u
    x = {k: cut(u, y.get(k)) for k, u in x.items()}; y = {k: cut(v, x.get(k)) for k, v in y.items()}; bad = [k for k in x if x[k] != y.get(k)]; total += len(bad)
    print(f'{p.stem}: {len(x)} pockets, {len(bad)} differ')
    for k in bad[:40]:
        u, v = x[k], y[k]
        if isinstance(u, dict): print('  ', k, u['caption'][:30], '|', u['verdict'], '>', v['verdict'], '|', ' '.join(f for f in u if u[f] != v.get(f)))
        else: print('  ', k, u[0]['caption'][:30], '|', ' '.join(f"{f}:{[r[f] for r in u]}>{[r[f] for r in v]}" for f in u[0] if f != 'end' and [r[f] for r in u] != [r[f] for r in v])[:170])
print('total', total)
