"""layers.py OUT [arm] [w h]   do the scenery layers hold still while the camera drifts by fractions of a cell?
Each plane should slide as one rigid sheet of whole pixels. 'torn' is the share of pixels that do not, 'off' is how far dressing strays from Play."""
import sys, bench
import numpy as np
from pathlib import Path
from PIL import Image
out, arm = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else 'forward'; view = [int(v) for v in sys.argv[3:5]] or [480, 270]; N = 24
lit = dict(relief=1, light=1, shadow=.8, ambient=.6, mirror=0, foliage=0, surface=1, still=1); arms = [['play', ['play'], {}], ['dressing', ['scripted'], {}], ['wall', ['effects'], {}], ['vista', ['background'], {}]]
if arm != 'compatibility': arms += [['lit-dressing', ['play', 'scripted'], lit], ['lit-wall', ['play', 'effects'], lit]]
d, e = bench.run(out, arm, dict(map='kernel', at=[430, 1170], view=view, step=.13, n=N, arms=arms), 'layers', 'layers.gd'); print(d.get('driver', d), e); p = Path(out)/f'{arm}-kernel-layers'; zero = np.array(d['zero'])
def load(a, i): im = np.array(Image.open(p/f'{a}-{i:02d}.png').convert('RGB')).astype(int); h, w = im.shape[:2]; return im[int(h*.22):int(h*.44), int(w*.40):int(w*.62)] if a == 'lit-wall' else im[h//8:h*7//8, w//8:w*7//8]
for a, *_ in arms:
    ims = [load(a, i) for i in range(N)]; torn, off = [], []
    for i in range(1, N):
        A, B = ims[i-1], ims[i]; H, W = A.shape[:2]; best = None
        for dx in range(-3, 4):
            for dy in range(-3, 4):
                x0, x1, y0, y1 = max(dx, 0), W+min(dx, 0), max(dy, 0), H+min(dy, 0); q = (np.abs(B[y0:y1, x0:x1]-A[y0-dy:y1-dy, x0-dx:x1-dx]).max(2) > 8).mean()
                if best is None or q < best[0]-1e-9: best = (q, dx, dy)
        torn.append(best[0]); off.append(np.abs(np.array(best[1:])-(zero[i]-zero[i-1])).max())
    print(f'{arm:13s} {a:13s} torn mean {np.mean(torn):.3%} worst {np.max(torn):.3%} | differs from Play motion by up to {max(off):.1f} px')
