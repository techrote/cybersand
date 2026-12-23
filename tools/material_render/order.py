"""order.py OUT [arm] [cases]   does the lighting pass leave machines alone? One tank, one boat, one body and one craft, each held still.
"wet" is the boat again with the proven Water composition switched on, which draws its submerged parts through the water.
Every picture must equal: the machine's own pixels, at their own coverage, over the World as lit at that moment. 'solid' pixels must
also match lighting off. The same check on the former drawing order is the control: it has to fail."""
import sys, json, shutil, bench
import numpy as np
from pathlib import Path
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
out, arm = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else 'forward'
LIT = dict(relief=1, light=1, shadow=.8, ambient=.6, mirror=.8, foliage=.8, surface=1); DATA = Path(__file__).resolve().parents[2]/'godot/data/exemplar_maps'
CASES = dict(tank=dict(map='viaduct', spawn=[122, 308], view=[35, 258, 175, 99]), boat=dict(map='blackwater', run=150), wet=dict(map='blackwater', run=150, env=dict(CYBERSAND_DIAG_ACTOR_AUTHORITY='material_history', CYBERSAND_DIAG_WATER_COMPOSITION='1', CYBERSAND_DIAG_PRESENTATION='coherent')), body=dict(map='nullgarden'), craft=dict(map='stack'))
def go(name):
    c = CASES[name]; lit = {} if arm == 'compatibility' else {**LIT, **json.loads((DATA/f"{c['map']}.json").read_text('utf8')).get('lighting', {}), 'still': 1}
    d, e = bench.run(out, arm, {**c, 'lit': lit}, name, 'order.gd'); p = Path(out)/f"{arm}-{c['map']}-{name}"; load = lambda n: np.array(Image.open(p/f'{n}.png').convert('RGB')).astype(float)
    if 'faults' not in d: return name, False, [str(d), str(e)]
    black, white = load('plate-black'), load('plate-white'); clean = (load('plate-black-bare').max(2) < 2) & (load('plate-white-bare').min(2) > 253)
    blown = np.zeros_like(clean)
    through = (white-black).mean(2)/255; solid = clean & (through < .004); part = clean & (through >= .004) & (through < .996); rest = clean & (through >= .996); say = [f"{name}: {d['model']} at {[round(v, 1) for v in d['at']]} tick {d['tick']} on {d['driver']}; pose held {d['held']}; water composition {d['water']}; solid {solid.sum()}, part-covered {part.sum()}, World {rest.sum()} pixels"]; ok = (arm == 'compatibility' or d['driver'] == 'vulkan') and d['held'] and solid.sum()+part.sum() > 500 and d['water'] == (name == 'wet')
    off = load('off'); lift = 0
    for a in ['off', 'on', 'again', 'off-old', 'on-old']:
        if a not in d['faults']: continue
        got, bare = load(a), load(a+'-bare'); want = black+(white-black)/255*bare; miss = np.abs(got-want).max(2); same = (np.abs(got-off).max(2) <= 1)
        blown |= bare.max(2) >= 254; seen = part & (bare.max(2) < 254); bad = [(miss[m] > 3).mean() if m.sum() else 0 for m in (solid, seen)]; fine = max(bad) < .002 and not d['faults'][a]; old = a.endswith('old')
        say.append(f"  {a:8s} solid wrong {bad[0]:.3%} (worst {miss[solid].max():.0f}), part-covered wrong {bad[1]:.3%}; solid same as lighting off {same[solid].mean():.3%}; World same as lighting off {same[rest].mean():.2%}; order: {d['faults'][a] or 'holds'}")
        if a == 'on-old': ok &= not fine
        elif not old: ok &= fine and (a != 'on' or same[solid].mean() > .998) and (a != 'again' or same.mean() > .998)
    say.append(f"  {(part & blown).sum()} part-covered pixels stand before a World brighter than a picture can store and are not judged")
    return name, bool(ok), say+[f'  errors {e}' if e else '  no errors', f"  {'PASS' if ok else 'FAIL'}"]
if __name__ == '__main__':
    with ThreadPoolExecutor(4) as ex: rows = list(ex.map(go, sys.argv[3].split(',') if len(sys.argv) > 3 else CASES))
    for _, _, say in rows: print('\n'.join(say))
    sys.exit(not all(r[1] for r in rows))
