"""ledger.py OUT [Grid ...]: where a tuned build changes an atlas verdict, and by how much. Baseline is baseline/."""
import sys, json
from pathlib import Path
from lab_core import HERE, NAME
def diff(a, b): return ' '.join(f"{m} {a.get(m,0)}>{b.get(m,0)}" for m in sorted({*a, *b}, key=lambda m: -abs(a.get(m, 0)-b.get(m, 0)))[:4] if a.get(m, 0) != b.get(m, 0) and m != 'wall')
if __name__ == '__main__':
    out = Path(sys.argv[1]); tot = {}
    for name in sys.argv[2:] or [p.stem for p in (HERE/'baseline').glob('*.json')]:
        a = json.loads((HERE/f'baseline/{name}.json').read_text(encoding='utf8'))['pockets']; b = json.loads((out/f'{name}.json').read_text(encoding='utf8'))['pockets']
        same = sum(a[k]['end'] == b[k]['end'] and a[k]['verdict'] == b[k]['verdict'] for k in a); print(f'## {name}: {same} of {len(a)} pockets end the same')
        for k, p in a.items():
            q = b[k]
            if p['verdict'] != q['verdict'] or (p['end'] != q['end'] and '-a' in sys.argv): print(f"{k:6}{p['role'][0]} {p['caption'][:26]:27}{p['verdict']} > {q['verdict']} | {q['why'][:60]} | {diff(p['end'], q['end'])}")
