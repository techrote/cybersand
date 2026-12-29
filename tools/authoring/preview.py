"""preview.py OUT [--plain]   does the Workbench's finished-picture preview equal what the click then gives, and does Undo take it away?
A kit stamp and a brush dab on Overhang, lit Vulkan (or --plain for the Compatibility renderer). Needs REACTION_ATLAS_PLAYER."""
import sys, os, json, shutil
from pathlib import Path
import numpy as np
from PIL import Image
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE.parent/'reaction_atlas')]
import lab_core
out = Path(sys.argv[1]).resolve(); plain = '--plain' in sys.argv; shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); root = lab_core.player(); shutil.copy(HERE/'preview.gd', out/'preview.gd')
job = dict(map='overhang', view=[34, 380, 256, 144], steps=[dict(name='stamp', stamp='stamp-kiln-arch', at=[150, 392]), dict(name='dab', paint=lab_core.ID['steel-plate@steel-pale'], radius=9, at=[110, 430]), dict(name='glow', paint=lab_core.ID['neon-magenta'], radius=5, at=[230, 420])])
if not plain: job['lit'] = dict(relief=1, light=1.15, shadow=.8, ambient=.5, mirror=.85, foliage=.8, surface=1, lamps=1)
env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (out/'profile'/q).mkdir(parents=True); env[q] = str(out/'profile'/q)
env.update(JOB=json.dumps(job), OUT=str(out), CYBERSAND_MATERIAL_PUBLICATION='blit')
r = lab_core.play([lab_core.engine(), *(['--rendering-driver', 'opengl3'] if plain else ['--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan']), '--audio-driver', 'Dummy', '--windowed', '--resolution', '1600x900', '--path', str(root/'godot'), '--script', str(out/'preview.gd')], 200, env=env); s = r.stdout+r.stderr
(out/'console.log').write_text(s, 'utf8'); shutil.rmtree(out/'profile', ignore_errors=True); line = next((l for l in s.splitlines() if l.startswith('PREVIEW {')), None); print('\n'.join(l[:200] for l in s.splitlines() if 'ERROR' in l)[:900]); ok = line is not None; d = json.loads(line[8:]) if line else {}
load = lambda n: np.array(Image.open(out/f'{n}.png').convert('RGB')).astype(int)
for k, v in d.items():
    before, tint, shown, placed, undone = (load(f'{k}-{n}') for n in ('0-before', '1-tints', '3-preview-bare', '4-placed', '5-undone')); area = np.abs(placed-before).max(2) > 4; off = lambda a, b: float((np.abs(a-b).max(2)[area] > 4).mean()) if area.any() else 1.; same = off(shown, placed); back = float((np.abs(undone-before).max(2) > 4).mean())
    good = v['accepted'] and area.sum() > 200 and same < .01 and back < .001; ok &= good; print('ok  ' if good else 'FAIL', k, f"changes {area.mean():.1%} of the picture; preview differs from the result on {same:.2%} of it, the old tints on {off(tint, placed):.0%}; after Undo {back:.3%} differs; preview built in {v['build_ms']:.1f} ms, click to landed {v['landed_ms']:.0f} ms")
print('PASS' if ok else 'FAIL'); sys.exit(not ok)
