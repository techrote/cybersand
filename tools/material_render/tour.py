"""tour.py OUT MAP x,y,w,h ... [-- key=value]   lit photographs of a map (Forward+), as its own lighting asks"""
import sys, json, bench
from pathlib import Path
a = sys.argv[1:]; i = a.index('--') if '--' in a else len(a); extra = {k: float(v) for k, v in (q.split('=') for q in a[i+1:])}
look = json.loads((Path(__file__).resolve().parents[2]/f'godot/data/exemplar_maps/{a[1]}.json').read_text('utf8'))['lighting']; job = dict(map=a[1], pan=[0, 0, 0, 480, 270], shots=[[*map(int, s.split(',')[:4]), f't{n}'] for n, s in enumerate(a[2:i])], cool=.2, warm=.3, ticks=2, **(dict(relief=1, light=1, shadow=.8, ambient=.6, mirror=.8, foliage=.8, surface=1) | look | extra))
d, e = bench.run(a[0], 'forward', job, 'tour'); print(d.get('failed', 'ok')[-400:], e)
from PIL import Image
im = [Image.open(Path(a[0])/f'forward-{a[1]}-tour'/f't{n}.png').convert('RGB') for n in range(i-2)]; w, h = im[0].size; c = 1 if len(im) < 2 else 2; o = Image.new('RGB', (w*c, h*-(-len(im)//c))); [o.paste(m.resize((w, h)), ((k % c)*w, k//c*h)) for k, m in enumerate(im)]; o.save(Path(a[0])/f'tour-{a[1]}.png')
