"""bench.py : run probe.gd scenes in a private Workbench. DEMOLITION_PLAYER points at a player folder."""
import json, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path
HERE = Path(__file__).resolve().parent
def player(): return Path(os.environ.get('DEMOLITION_PLAYER') or Path.home()/'CyberSand-Assessments/Demolition24/player')
def run(out, job, shown=False, timeout=75, script='probe.gd', args=('--pilot-by-instance',), env=None):
    out = Path(out).resolve(); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); shutil.copy(HERE/script, out/script); e = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (out/'profile'/q).mkdir(parents=True); e[q] = str(out/'profile'/q)
    (out/'job.json').write_text(json.dumps(job), 'utf8'); e.update(JOB=str(out/'job.json').replace('\\', '/'), OUT=str(out).replace('\\', '/'), **(env or {})); draw = ['--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3', '--windowed', '--resolution', '1600x900', '--disable-vsync'] if shown else ['--headless', '--fixed-fps', '60']
    if shown: e['CYBERSAND_MATERIAL_PUBLICATION'] = 'blit'
    if shown == 'lit': draw = ['--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--windowed', '--resolution', '1600x900', '--disable-vsync']; args = (*args, '--lighting')
    with open(out/'console.log', 'w', encoding='utf8') as log:
        q = subprocess.Popen([str(player()/'Godot_v4.7-stable_win64.exe'), *draw, '--audio-driver', 'Dummy', '--path', str(player()/'godot'), '--script', str(out/script), '--', *args], stdout=log, stderr=subprocess.STDOUT, env=e)
        try: q.wait(timeout)
        except subprocess.TimeoutExpired: q.kill(); q.wait(); log.write(f'\nERROR: bench stopped this run after {timeout} s\n')
    s = (out/'console.log').read_text('utf8', errors='replace')
    shutil.rmtree(out/'profile', ignore_errors=True); f = out/'run.json'; d = json.loads(f.read_text('utf8')) if f.exists() else dict(rows=[], notes=[], fault='no receipt'); d['errors'] = [l[:300] for l in s.splitlines() if 'ERROR' in l and 'leaked' not in l][:6]; d['said'] = [l for l in s.splitlines() if l.startswith('PROBE')]; return d
