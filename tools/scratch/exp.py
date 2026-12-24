"""Scratch timing probe, never merged: run one real case several ways on a hosted runner and print the time."""
import json, os, re, shutil, subprocess, sys, tempfile, time
from pathlib import Path
sys.path.insert(0, 'tools/ci'); import run_godot_regressions as R
godot, what = sys.argv[1], sys.argv[2]
cases = {c.name: c for c in R.discover_cases()}
def run(name, extra=(), profile=None, limit=None, env=None):
    case = cases[name]; prof = Path(profile or tempfile.mkdtemp()); art = Path(tempfile.mkdtemp())
    e = R.isolated_engine_environment(prof, {**os.environ, 'CYBERSAND_TEST_ARTIFACT_DIR': str(art), 'MEGAFLORA_APP_EVIDENCE_DIR': str(art), **(env or {})})
    c = R.case_command(godot, case); c = [c[0], *extra, *c[1:]]; log = art/'log.txt'; t = time.time()
    with log.open('wb') as f:
        p = subprocess.Popen(c, stdout=f, stderr=subprocess.STDOUT, env=e)
        try: code = p.wait(limit)
        except subprocess.TimeoutExpired: subprocess.run(['taskkill', '/PID', str(p.pid), '/T', '/F'] if os.name == 'nt' else ['kill', '-9', str(p.pid)]); p.wait(); code = 'stopped'
    s = log.read_text('utf8', 'replace'); print('EXP', name, list(extra), env or '', 'exit', code, round(time.time()-t, 1), 's', 'errors', s.count('ERROR:'), flush=True); return s, prof
if what == 'voyage':
    for extra in ((), ('--max-fps', '60'), ('--max-fps', '30'), ('--max-fps', '15')):
        s, _ = run('test_pixelboats_large_world', extra, limit=170)
        P = [json.loads(l.split(' ', 1)[1]) for l in s.splitlines() if l.startswith('PIXELBOATS_TRAVERSAL_PROGRESS')]
        if len(P) > 2: print('EXP   ticks/s', round((P[-1]['native_steps']-P[1]['native_steps'])*1000/(P[-1]['elapsed_ms']-P[1]['elapsed_ms']), 2), 'steps', P[-1]['native_steps'], flush=True)
else:
    for name in what.split(','):
        s, prof = run(name)
        sizes = {str(p.relative_to(prof)): p.stat().st_size for p in prof.rglob('*.cache')}; print('EXP   cache files', len(sizes), sum(sizes.values()), list(sizes)[:2], flush=True)
        warm = Path(tempfile.mkdtemp())
        for p in prof.rglob('shader_cache'):
            if p.is_dir(): shutil.copytree(p, warm/p.relative_to(prof))
        run(name, profile=warm)
