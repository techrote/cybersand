"""dark.py OUT [scene,...]   whether the dark is dark. The same views at no daylight, little and ordinary, exposure fixed and bloom off,
with the views into the light: what arrives, what shines by itself, what hangs in the air, and what is left when all light is taken away.
Fails if anything at all is left at zero daylight. Writes dark.json and one sheet a view."""
import json, os, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image
import depth
# The air of each start is its own; only daylight, the far view and the colour kept by actors are set here.
BARE = dict(bloom=0., haze=0., shafts=0., exposure=1., contrast=1., colour=1., mode=0., show=0., torch=0.)
def air(preset):
    text = (depth.HERE.parents[1]/'godot/scripts/depth_air_presets.gd').read_text('utf8'); import re
    base = {k: float(v) for k, v in re.findall(r'"(\w+)":\[[-\d.]+,[-\d.]+,([-\d.]+)\]', text[text.index('const RANGES'):text.index('\n\n', text.index('const RANGES'))])}
    row = re.search(r'\n\t"%s":\{(.*?)\}' % preset, text[text.index('const PRESETS'):])[1]; base.update({k: float(v) for k, v in re.findall(r'"(\w+)":([-\d.]+)', row)}); base.pop('day', None); return base
def arms(preset):
    a = dict(air(preset), **BARE, follow=False); zero = dict(a, ambient=0., sky=0., actor=0.)
    return {'zero': zero, 'low': dict(a, ambient=.1), 'ordinary': dict(a, ambient=.6), 'arriving': dict(zero, show=1.), 'shining': dict(zero, show=2.), 'air': dict(zero, show=3.), 'left': dict(zero, show=4.)}
SCENES = {'night-works': 'night', 'night-garden': 'garden', 'depth-lab': 'industrial', 'pressure': 'industrial', 'industry': 'industrial', 'rainworks': 'night', 'lumen-hollow': 'garden'}
def measure(p):
    im = np.asarray(Image.open(p).convert('RGB')).astype(float); top = im.max(axis=2); return dict(black=round(float((top <= 2).mean()), 4), dark=round(float((top <= 12).mean()), 4), median=float(np.median(top)), p99=float(np.percentile(top, 99)), most=float(top.max()), mean=round(float(im.mean()), 2))
if __name__ == '__main__':
    out = Path(sys.argv[1]).resolve(); scenes = sys.argv[2].split(',') if len(sys.argv) > 2 else list(SCENES); fault = []
    for s in scenes: depth.SCENES[s] = dict(depth.SCENES[s], steps=[['still', '']])
    with ThreadPoolExecutor(2) as pool: rows = list(pool.map(lambda s: depth.run(out, s, 'stills', arms(SCENES[s]), depth.HERE.parents[1]/'godot', 0), scenes))
    table = {}
    for d in rows:
        if 'failed' in d: fault.append(f"{d['scene']}: {d['failed']}"); continue
        for v in depth.SCENES[d['scene']]['views']:
            row = {a: measure(out/d['scene']/f'{v[4]}-{a}.png') for a in arms('night')}; table[f"{d['scene']}/{v[4]}"] = row
            # Names over actors are labels, visors and lamps on machines shine, and both are drawn above the light pass. A picture
            # without actors must be black outright; one with them may keep two hundredths, and no more than one brighter than 12.
            alone = v[4] == 'roof'; r = row['left']
            if r['median'] > 0 or r['black'] < (.9999 if alone else .98) or r['dark'] < .99: fault.append(f"{d['scene']}/{v[4]}: {row['left']} is left with every light off")
            ims = [Image.open(out/d['scene']/f'{v[4]}-{a}.png').convert('RGB') for a in row]; w = 640; h = int(ims[0].height*w/ims[0].width); sheet = Image.new('RGB', (w*3, h*3))
            for i, im in enumerate(ims): sheet.paste(im.resize((w, h), Image.LANCZOS), (i % 3*w, i//3*h))
            sheet.save(out/f"{d['scene']}-{v[4]}.png")
            print(f"{d['scene']}/{v[4]}", {a: (r['black'], r['median'], r['mean']) for a, r in row.items()})
    (out/'dark.json').write_text(json.dumps(table, indent=1)); print('\n'.join(fault) or 'nothing is left without light'); sys.exit(bool(fault))
