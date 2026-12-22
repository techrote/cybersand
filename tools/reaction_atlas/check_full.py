"""check_full.py EVAL OUT   press Run and Reset in the real Workbench, twice, and compare with the headless runs."""
import sys, verify, build, grid_full as F, rooms as R
from lab_core import *
from concurrent.futures import ThreadPoolExecutor
JOBS = [('Full-Standard', 'A1A,A4A,A10A,A14A'), ('Full-Advanced', 'B4A,B7C,C1A,C3A'), ('Full-Advanced', 'C2A,C4A,C5A'), ('Room-Kiln', 'Room'), ('Room-Cistern', 'Room,Stop 1'), ('Room-Garden', 'Room')]
if len(sys.argv) > 3: JOBS = [tuple(j.split(':')) for j in sys.argv[3:]]
def job(a):
    k, (label, names) = a; p = Path(sys.argv[2])/f'job{k}'; shutil.rmtree(p, ignore_errors=True); p.mkdir(parents=True)
    for f in ('open.gd', 'open_full.gd', 'check_full.gd'): shutil.copy(HERE/f, p/f)
    build.LABEL[label] = label; r = verify.start(p/'check_full.gd', verify.environment(p, Path(sys.argv[1]), label, CHECK_POCKETS=names)); (p/'console.log').write_text(r, encoding='utf8'); shutil.rmtree(p/'profile', ignore_errors=True)
    return label, json.loads((p/'check.json').read_text()) if 'FULL DONE' in r else r[-1500:]
ok = True
with ThreadPoolExecutor(3) as ex: res = list(ex.map(job, enumerate(JOBS)))
for label, log in res:
    if isinstance(log, str): print('BAD', label, log); ok = False; continue
    guide = {p['pocket']: p for p in json.loads((Path(sys.argv[1])/f'Data/{label}.guide.json').read_text('utf8'))['pockets']}; first = {}
    for r in log:
        if 'reset_wrong' in r: ok &= r['reset_wrong'] == 0; print('   reset', r['pocket'], 'wrong cells', r['reset_wrong']); continue
        p = guide[r['pocket']]; x, y, w, h = p['box']; m = np.array(r['cells']).reshape(h, w) & 255
        if label.startswith('Full'):
            g = dict(Standard=F.standard, Advanced=F.advanced)[label[5:]](); i = g.pocket(r['pocket']); st = i['p'].stages; dx = dy = 0
        else: st = next(f() for f in R.ROOMS.values() if f().name == label).stages; dx = dy = 0
        keep = [(n, int((m[b:b+d, a:a+c] == (0 if q == 'empty' else ID[q.rstrip('*')])).sum()), t) for n, (a, b, c, d), q, t, *_ in st]
        n = first.setdefault(r['pocket'], m); ok &= r['healthy']
        print(label, r['pocket'], 'run', r['run'], r['said'], '| cells differing from run 0:', int((n != m).sum()), '|', '; '.join(f'{a} {b}/{c}' for a, b, c in keep))
print('ok' if ok else 'BAD'); sys.exit(0 if ok else 1)
