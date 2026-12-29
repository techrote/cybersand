"""look.py OUT MAP x,y,w,h[,name] ... [-- key=value ...]   the same views with the relief pass off and on (Forward+), at an optional tick"""
import sys, bench
from pathlib import Path
a = sys.argv[1:]; i = a.index('--') if '--' in a else len(a); extra = {k: float(v) for k, v in (q.split('=') for q in a[i+1:])}; shots = [[*map(int, s.split(',')[:4]), (s.split(',')+[f'v{n}'])[4]] for n, s in enumerate(a[2:i])]
job = dict(map=a[1], pan=[0, 0, 0, 480, 270], shots=shots, cool=.5, warm=1, ticks=extra.pop('ticks', 0))
for tag, on in (('off', {}), ('on', dict(relief=1, light=1, shadow=1, ambient=.55, mirror=1, foliage=1, **{}) | extra)):
    d, e = bench.run(a[0], 'forward', job | on, tag); print(tag, d.get('failed', 'ok')[-600:], repr(d.get('refused', '')), e)
from PIL import Image
im = [Image.open(Path(a[0])/f'forward-{a[1]}-{t}'/f'{s[4]}.png').convert('RGB') for s in shots for t in ('off', 'on')]; w, h = im[0].size; o = Image.new('RGB', (w*2, h*len(shots))); [o.paste(m.resize((w, h)), ((k % 2)*w, k//2*h)) for k, m in enumerate(im)]; o.save(Path(a[0])/f'look-{a[1]}.png')
