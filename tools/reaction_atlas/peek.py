"""peek.py standard|advanced FRAMES_OUT POCKET t0,t1,...   native cells of one pocket as a contact sheet (flat palette, diagnostic only)"""
import sys
import grid_full as F
from lab_core import *
from PIL import Image
a = sys.argv[1:]; g = dict(standard=F.standard, advanced=F.advanced)[a[0]](); ts = [int(t) for t in a[3].split(',')]
i = g.pocket(a[2]); fr, _ = lab(F.armed(g, a[2]), sorted({0, *ts}), Path(a[1]), 4); k = 4 if i['w'] < 100 else 3
ims = [image(f, g, i, k) for t, f in fr if t in ts]; w = max(m.width for m in ims); n = 2 if ims[0].width > 400 else 3
out = Image.new('RGB', (w*n, (ims[0].height+4)*-(-len(ims)//n)))
for j, m in enumerate(ims): out.paste(m, (w*(j % n), (m.height+4)*(j//n)))
out.save(a[1]+'.png'); print(out.size)
