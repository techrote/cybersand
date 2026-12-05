import sys, os, glob, numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spill_metrics as sm
S = os.path.dirname(os.path.abspath(__file__))
cols = sys.argv[1].split(',')        # e.g. nz_vb2_p8,v5_fast3,salva
ticks = [int(t) for t in sys.argv[2].split(',')]
out = sys.argv[3]
crop = (250, 150, 950, 560)
W, H = crop[2] - crop[0], crop[3] - crop[1]
img = Image.new('RGB', (W * len(cols) + 6 * (len(cols) - 1), (H + 18) * len(ticks)), (25, 25, 25))
d = ImageDraw.Draw(img)
base = sm.read_pgm(sorted(glob.glob(os.path.join(S, 'nat', 'cur_vb2_p8', 'native_*.pgm')))[0])
for c, name in enumerate(cols):
    for r, t in enumerate(ticks):
        x0, y0 = c * (W + 6), r * (H + 18)
        if name == 'salva':
            rgb = np.full(base.shape + (3,), (10, 12, 20), np.uint8); rgb[base == 1] = (110, 110, 110)
            f = os.path.join(S, 'salva', f'salva_{t:04d}.txt')
            pts = np.loadtxt(f, skiprows=1, ndmin=2) if os.path.exists(f) else np.zeros((0, 2))
            tile = Image.fromarray(rgb); dd = ImageDraw.Draw(tile)
            for px, py in pts: dd.ellipse((px - 3.6, py - 3.6, px + 3.6, py + 3.6), fill=(70, 150, 255))
        else:
            pgm = sm.read_pgm(os.path.join(S, 'nat', name, f'native_{t:04d}.pgm'))
            rgb = np.zeros(pgm.shape + (3,), np.uint8); rgb[:] = (10, 12, 20); rgb[pgm == 1] = (110, 110, 110)
            w = pgm >= 2; m = (pgm[w].astype(int) - 2) * 215 // 253 + 40
            rgb[w] = np.stack([m // 5, m // 2, m], 1)
            tile = Image.fromarray(rgb); dd = ImageDraw.Draw(tile)
            pf = os.path.join(S, 'nat', name, f'native_{t:04d}.parcels')
            if os.path.exists(pf) and os.path.getsize(pf):
                for px, py, _ in np.loadtxt(pf, ndmin=2): dd.point((px, py), fill=(170, 220, 255))
        img.paste(tile.crop(crop), (x0, y0 + 18))
        d.text((x0 + 4, y0 + 3), f'{name}  t={t} ({t/60:.1f}s)', fill=(230, 230, 230))
img.save(out)
