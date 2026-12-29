"""watch.py OUT [key=value ...] : one Collapse Theatre run in a private profile, headless or lit, with receipts.
  show=west|crown|control tier=show|stress turns=600 shots=60,200,400 lit=1 ledger=1 movie=1 flat=1 speed=Half timeout=100   Needs COLLAPSE_PLAYER."""
import json, os, shutil, subprocess, sys, statistics as st
from pathlib import Path
HERE = Path(__file__).resolve().parent
def run(out, timeout=100, lit=False, fixed=True, extra=(), **job):
    out = Path(out).resolve(); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); player = Path(os.environ['COLLAPSE_PLAYER'])
    e = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (out/'profile'/q).mkdir(parents=True); e[q] = str(out/'profile'/q)
    shutil.copy(HERE/'watch.gd', out/'watch.gd'); (out/'job.json').write_text(json.dumps(job), 'utf8'); e.update(JOB=(out/'job.json').as_posix(), OUT=out.as_posix(), CYBERSAND_MATERIAL_PUBLICATION='blit')
    draw = ['--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--windowed', '--resolution', '1600x900', *(['--write-movie', str(out/'film.avi'), '--fixed-fps', '60'] if job.get('movie') else [])] if lit else ['--headless', *(['--fixed-fps', '60'] if fixed else [])]
    with open(out/'console.log', 'w', encoding='utf8') as log:
        q = subprocess.Popen([str(player/'Godot_v4.7-stable_win64.exe'), *draw, '--audio-driver', 'Dummy', '--path', str(player/'godot'), '--script', str(out/'watch.gd'), '--', '--pilot-by-instance', *(['--lighting'] if lit else []), *extra], stdout=log, stderr=subprocess.STDOUT, env=e)
        try: q.wait(timeout)
        except subprocess.TimeoutExpired: q.kill(); q.wait()
    shutil.rmtree(out/'profile', ignore_errors=True); f = out/'run.json'; s = (out/'console.log').read_text('utf8', errors='replace')
    d = json.loads(f.read_text('utf8')) if f.exists() else dict(rows=[], notes=[], fault='no receipt (stopped after %s s)' % timeout); d['errors'] = [l[:300] for l in s.splitlines() if 'ERROR' in l and 'leaked' not in l and 'BUG' not in l and 'Pages in use' not in l][:6]; return d
def tell(d):
    R = d['rows']; N = {k: v for k, v in d['notes']}; print('fault', repr(d['fault']), 'turns', R[-1]['t'] if R else 0, 'open', N.get('open')); [print('  !', e) for e in d['errors']]
    if not R: return
    n = [len(r['b']) for r in R]; a = [sum(not b[6] for b in r['b']) for r in R]; u = sorted(r['us']/1000 for r in R); q = lambda f: round(u[min(int(f*len(u)), len(u)-1)], 1)
    print(f"loose peak {max(n)}, awake peak {max(a)}, turns with 8+ awake {sum(v >= 8 for v in a)}, 12+ awake {sum(v >= 12 for v in a)}; turn ms med {q(.5)} p95 {q(.95)} p99 {q(.99)} worst {u[-1]:.0f}; standing {R[-1]['held']}")
    rep = N.get('report', {}); ev = rep.get('events', []); kinds = {}
    for e in ev: kinds[e['kind']] = kinds.get(e['kind'], 0)+1
    print('events', kinds, 'waiting', rep.get('waiting'))
    for e in ev[:int(os.environ.get('EVENTS', '40'))]: print('  t%-4d %s' % (e['tick'], {k: v for k, v in e.items() if k not in ('tick',)}))
    if d['fault']: print(str(N.get('why'))[:1500])
if __name__ == '__main__':
    k = dict(a.split('=', 1) for a in sys.argv[2:]); lit = k.pop('lit', '0') == '1'; t = int(k.pop('timeout', '100')); job = {q: (v if q in ('show', 'tier', 'speed', 'handback', 'water') else [int(i) for i in v.split(',')] if q == 'shots' else bool(int(v)) if q in ('ledger',) else int(v)) for q, v in k.items()}
    tell(run(sys.argv[1], t, lit, **job))
