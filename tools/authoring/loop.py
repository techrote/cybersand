"""loop.py OUT   one authoring loop in four rooms: preview, place, Undo, Redo, Save, then reopen the file in a fresh process.
Requires the preview to equal the result, Undo to restore the first picture, and the reopened cells, looks and picture to equal what was saved. Lit Vulkan. Needs REACTION_ATLAS_PLAYER."""
import sys, os, json, shutil
from pathlib import Path
import numpy as np
from PIL import Image
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE.parent/'reaction_atlas')]
import lab_core
out = Path(sys.argv[1]).resolve(); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True); I = lab_core.ID; bad = 0
LIT = dict(relief=1, light=1.15, shadow=.8, ambient=.5, mirror=.85, foliage=.8, surface=1, lamps=1)
ROOMS = dict(overhang=dict(view=[34, 380, 256, 144], steps=[dict(name='arch', stamp='stamp-kiln-arch', at=[150, 392]), dict(name='glow', paint=I['neon-magenta'], radius=5, at=[230, 420])]),
    tricks=dict(view=[180, 290, 256, 144], steps=[dict(name='bulkhead', stamp='stamp-bulkhead-34-clear', at=[290, 330]), dict(name='plate', paint=I['steel-plate@steel-pale'], radius=8, at=[230, 330])]),
    salvage=dict(view=[300, 320, 256, 144], steps=[dict(name='step', stamp='stamp-hop-step-8-high', at=[380, 400]), dict(name='deck', stamp='tile-hung-deck', at=[330, 360])]),
    blackwater=dict(view=[120, 400, 256, 144], steps=[dict(name='header', stamp='stamp-flood-door-header', at=[230, 430]), dict(name='glow', paint=I['neon-magenta'], radius=4, at=[190, 440])]))
def go(d, job, prof):
    d.mkdir(parents=True, exist_ok=True); shutil.copy(HERE/'preview.gd', d/'preview.gd'); env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for q in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (prof/q).mkdir(parents=True, exist_ok=True); env[q] = str(prof/q)
    env.update(JOB=json.dumps(job | dict(lit=LIT)), OUT=str(d), CYBERSAND_MATERIAL_PUBLICATION='blit')
    r = lab_core.play([lab_core.engine(), '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--audio-driver', 'Dummy', '--windowed', '--resolution', '1600x900', '--path', str(lab_core.player()/'godot'), '--script', str(d/'preview.gd')], 240, env=env); s = r.stdout+r.stderr
    (d/f"console-{'reopen' if 'reopen' in job else 'edit'}.log").write_text(s, 'utf8'); line = next((l for l in s.splitlines() if l.startswith('PREVIEW {')), None); return json.loads(line[8:]) if line else {}
for room, job in ROOMS.items():
    d = out/room; prof = out/'profile'/room; a = go(d, job | dict(map=room, save='loop-'+room), prof); b = go(d, dict(map=room, view=job['view'], steps=[], reopen='loop-'+room), prof); load = lambda n: np.array(Image.open(d/f'{n}.png').convert('RGB')).astype(int)
    if not a or not b: print('FAIL', room, 'no result; see', d); bad += 1; continue
    for s in job['steps']:
        k = s['name']; before, shown, placed, undone = (load(f'{k}-{n}') for n in ('0-before', '3-preview-bare', '4-placed', '5-undone')); area = np.abs(placed-before).max(2) > 4; same = float((np.abs(shown-placed).max(2)[area] > 4).mean()) if area.any() else 1.; back = float((np.abs(undone-before).max(2) > 4).mean()); ok = a[k]['accepted'] and area.sum() > 200 and same < .01 and back < .001; bad += not ok
        print('ok  ' if ok else 'FAIL', room, k, f"changes {area.mean():.1%} of the picture; preview off by {same:.2%}; after Undo {back:.3%} differs; {a[k]['message']}")
    kept, again = load('kept-cells'), load('reopened-cells'); cells = int((kept != again).any(2).sum()) if kept.shape == again.shape else -1
    p, q = load('kept'), load('reopened'); x, y, w, h = job['view']; j = y+(np.arange(p.shape[0])*h//p.shape[0]); i = x+(np.arange(p.shape[1])*w//p.shape[1]); wet = np.array(Image.open(d/'kept-cells.png'))[..., 0][j][:, i] == I['water']; wet |= np.roll(wet, 6, 0) | np.roll(wet, -6, 0)      # ripples are drawn on a clock, so Water is compared by cells only
    pic = float(((np.abs(p-q).max(2) > 4) & ~wet).mean()); ok = a['save']['accepted'] and cells == 0 and pic < .001; bad += not ok
    print('ok  ' if ok else 'FAIL', room, 'save and reopen', f"{cells} cells or looks differ, {pic:.3%} of the picture outside Water ({wet.mean():.0%} is Water); {a['save']['message'][:110]}")
shutil.rmtree(out/'profile', ignore_errors=True); print('PASS' if not bad else f'FAIL {bad}'); sys.exit(bool(bad))
