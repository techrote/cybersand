"""bench.py OUT compare            the same map and camera path under Compatibility, Mobile and Forward+
bench.py OUT relief             the opt-in relief pass: off, relief, light, both, both with shadow (needs REACTION_ATLAS_PLAYER)
Runs one at a time so nothing else is on the GPU."""
import sys, os, json, shutil
from pathlib import Path
HERE = Path(__file__).resolve().parent; sys.path.insert(0, str(HERE.parents[0]/'reaction_atlas'))
import lab_core
ARMS = dict(compatibility=['--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3'], mobile=['--rendering-method', 'mobile', '--rendering-driver', 'vulkan'], forward=['--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan'])
SCENES = dict(nullgarden=dict(map='nullgarden', pan=[40, 480, 1500, 480, 270], shots=[[860, 420, 480, 270, 'vat'], [380, 700, 480, 270, 'greenhouse']]), slagline=dict(map='slagline', pan=[40, 440, 1300, 480, 270], shots=[[1000, 420, 480, 270, 'foundry'], [560, 90, 480, 270, 'motorway']]))
def run(out, arm, job, n=0, script='bench.gd'):
    p = Path(out)/f"{arm}-{job['map']}-{n}"; shutil.rmtree(p, ignore_errors=True); p.mkdir(parents=True); root = lab_core.player(); [shutil.copy(HERE/f, p/f) for f in ('bench.gd', 'panel.gd', 'layers.gd', 'display.gd', 'order.gd', 'scenes.gd')]; env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (p/'profile'/q).mkdir(parents=True); env[q] = str(p/'profile'/q)
    for q in ('XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME'): env[q] = env['APPDATA']
    env.update(BENCH=json.dumps(job), OUT=str(p), CYBERSAND_MATERIAL_PUBLICATION='blit', **job.get('env', {}))
    r = lab_core.play([lab_core.engine(), *ARMS[arm], '--audio-driver', 'Dummy', '--disable-vsync', '--windowed', '--resolution', '1600x900', '--path', str(root/'godot'), '--script', str(p/script)], int(os.environ.get('BENCH_SECONDS', 200)), env=env); s = r.stdout+r.stderr
    (p/'console.log').write_text(s, encoding='utf8'); shutil.rmtree(p/'profile', ignore_errors=True); line = next((l for l in s.splitlines() if l.startswith('BENCH {')), None)
    errs = sorted({l[:200] for l in s.splitlines() if 'ERROR' in l or 'error(' in l})[:6]
    return (json.loads(line[6:]) if line else dict(failed=s[-600:])), errs
if __name__ == '__main__':
    out, mode = sys.argv[1:3]; table = []
    full = dict(relief=1, light=1, shadow=1, ambient=.6, mirror=1, foliage=1); far = dict(pan=[0, 0, 700, 1280, 720])
    if mode == 'relief': jobs = [('forward', s, m) for s in (sys.argv[3].split(',') if len(sys.argv) > 3 else SCENES) for m in ({}, dict(relief=1, light=0), dict(relief=0, light=1), dict(full, shadow=0), full, dict(far), dict(full, **far))]
    if mode == 'compare': jobs = [(a, s, {}) for s in SCENES for a in ARMS]
    for a, s, more in jobs:
        d, e = run(out, a, {**SCENES[s], **more}, '-'.join(f'{k}{v}' for k, v in more.items() if k != 'pan')+('-far' if 'pan' in more else '') or 0); table.append(dict(arm=a, scene=s, asked=more, **d, errors=e)); f = lambda k, w='warm': d.get(w, {}).get(k, {})
        print(a, s, {k: v for k, v in more.items() if k != 'pan'} or 'off', 'FAR' if 'pan' in more else '', d.get('driver'), d.get('device'), '| open', d.get('open_ms'), 'ms | cold worst', f('frame', 'cold').get('worst'), '| warm frame', f('frame'), '| gpu', f('gpu').get('p50'), f('gpu').get('p99'), '| cpu', f('cpu').get('p50'), '| step', f('native_step').get('p50'), f('native_step').get('p99'), '| refused', repr(d.get('refused')), '| vram', d.get('vram_mb'), d.get('failed', '')[-300:], e, flush=True)
    (Path(out)/f'{mode}.json').write_text(json.dumps(table, indent=1))
