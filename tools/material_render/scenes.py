"""scenes.py OUT   from a lit Workbench map to the graded Grey Area 51 and back, the way a player goes: F2, confirm, menu.
Lighting and the scene grade run together there; neither may paint through the sampled player or a machine. Vulkan only."""
import sys, json, bench
import numpy as np
from pathlib import Path
from PIL import Image
out = sys.argv[1]; LIT = dict(relief=1, light=1.2, shadow=.8, ambient=.55, surface=1, still=1)
d, e = bench.run(out, 'forward', dict(map='viaduct', rig='runner', lit=LIT), 'scenes', 'scenes.gd'); p = Path(out)/'forward-viaduct-scenes'; load = lambda n: np.array(Image.open(p/f'{n}.png').convert('RGB')).astype(float); ok = True
def say(good, *a): global ok; ok &= bool(good); print('ok  ' if good else 'FAIL', *a)
say('failed' not in d, 'route', d.get('steps'), str(d.get('failed', ''))[-600:])
if 'failed' in d: print(e); sys.exit(1)
say(d['driver'] == 'vulkan', 'renderer', d['driver']); say(d['refused_inside'], 'a standalone scene cannot replace the Workbench World from inside it')
for k in d:
    if isinstance(d[k], dict) and 'order' in d[k]:
        s = d[k]; want = dict(both=(1, 1), grade=(1, 0), relief=(0, 1), plain=(0, 0), again=(1, 1)).get(k.split('-')[-1]); want = want and (0, want[1]) if k.startswith('hull') else want; say(not s['fault'] and (want is None and not s['grade'] or (s['grade'], s['relief']) == want), k, 'grade', s['grade'], 'relief', s['relief'], s['order'], s['fault'])
plain = load('player-plain'); x, y, cx, cy, vw, vh = d['player']; H, W = plain.shape[:2]; kx, ky = W/vw, H/vh
box = (slice(int((y-cy)*ky)+2, int((y-cy+14)*ky)-2), slice(int((x-cx)*kx)+2, int((x-cx+8)*kx)-2))
for a in ('both', 'grade', 'relief', 'both-again'): g = load('player-'+a); say(plain[box].size > 0 and np.abs(g[box]-plain[box]).max() <= 1, f'sampled player, {a}: {plain[box].size//3} pixels, worst change {np.abs(g[box]-plain[box]).max() if plain[box].size else -1:.0f}; World changed on {(np.abs(g-plain).max(2) > 1).mean():.1%}')
for m in ('machine', 'hull'):
    def plates(pre): black, white = load(pre+m+'-plate-black'), load(pre+m+'-plate-white'); clean = (load(pre+m+'-plate-black-bare').max(2) < 2) & (load(pre+m+'-plate-white-bare').min(2) > 253); solid = clean & ((white-black).mean(2) < 1); return black, white, solid, clean & ~solid & ((white-black).mean(2) < 254)
    sets = {k: plates(k) for k in ('', 'lit-')}; base = load(m+'-plain')
    for a in ('plain', 'both', 'grade', 'relief', 'both-again'):
        lit = a not in ('plain', 'grade'); black, white, solid, part = sets['lit-' if lit else '']; g, bare = load(f'{m}-{a}'), load(f'{m}-{a}-bare'); miss = np.abs(g-(black+(white-black)/255*bare)).max(2); q = part & (bare.max(2) < 254); worst = lambda v: v.max() if v.size else -1; moved = worst(np.abs(g-base).max(2)[solid])
        say(solid.sum() > 300 and worst(miss[solid]) <= 3 and (lit and m == 'hull' or moved <= 1) and (not q.any() or (miss[q] > 3).mean() < .002), f"{'sampled machine' if m == 'machine' else 'physics machine'}, {a}: {solid.sum()} solid pixels, worst miss against its own plates {worst(miss[solid]):.0f}, change from plain {moved:.0f}; {q.sum()} part-covered, wrong {(miss[q] > 3).mean() if q.any() else 0:.2%}; World changed on {(np.abs(bare-load(f'{m}-plain-bare')).max(2) > 1).mean():.1%}")
say(np.abs(load('player-both')-load('player-both-again')).max() <= 1, 'the same picture after switching both off and on'); print('PASS' if ok else 'FAIL', [q for q in e if 'leaked' not in q and 'RID' not in q]); sys.exit(not ok)
