"""steady.py OUT MAP x y   does light stick to the World when the camera moves? The same cells photographed from shifted cameras, paused."""
import sys, bench
import numpy as np
from pathlib import Path
from PIL import Image
out, name, x, y = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); steps = (0, 1, 3, 7, 16, 41)
shots = [[x+s, y, 480, 270, f's{s}'] for s in steps]; job = dict(map=name, pan=[0, 0, 0, 480, 270], shots=shots, cool=.3, warm=.5)
for tag, on in (('plain', {}), ('lit', dict(relief=1, light=1, shadow=1, ambient=.6, surface=1, still=1))):
    d, e = bench.run(out, 'forward', job | on, 'steady-'+tag); p = Path(out)/f'forward-{name}-steady-{tag}'
    def cells(s):
        im = np.array(Image.open(p/f's{s}.png').convert('RGB')).astype(int); h, w = im.shape[:2]; j = ((np.arange(270)+.5)*h/270).astype(int); i = ((np.arange(480)+.5)*w/480).astype(int); return im[j][:, i]
    base = cells(0)
    for s in steps[1:]: q = np.abs(base[40:230, s:479]-cells(s)[40:230, :479-s]).max(2); Image.fromarray((np.clip(q*4, 0, 255)).astype(np.uint8)).save(Path(out)/f'steady-{tag}-{s}.png'); print(tag, 'shift', s, 'changed over 6/255:', f'{(q > 6).mean():.4%}', 'over 24:', f'{(q > 24).mean():.4%}', 'mean', q.mean().round(3))
