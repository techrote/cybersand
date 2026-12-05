"""Spout/drain-spike and drain metrics on the owner's water-silly-adv canvas.

Usage (repo root, frames from pf_renaissance_bench framedir=DIR frameevery=10):
  pf_renaissance_bench water-silly-adv-canvas variant=b2 inertia=1 ballistic=1 \
      pour=8 bcap=32768 facerel=0 ticks=1200 warmup=0 workers=4 framedir=DIR frameevery=10
  python native/bench/spill/spike_metrics.py DIR [DIR ...]

Per directory: the upper tank (x 377..897) over ticks 120-900 and the right
drain (x 700..820, y 440..640) from tick 120:
  slits  surface columns >= 5 rows deeper than the surface 3 columns either side
  holes  Empty cells between the tank surface and its floor
  wave   standard deviation of the smoothed surface around its 121-column trend
  stalk  tallest column over the drain above the 15-column median surface
  left   upper-tank Water plus in-flight parcels inside it (k cells) every 300 ticks
2026-12-04 reference (slits/holes/stalk/left at 1200): before the drain work
1.05/25/1.8/27.8k; 1cba552d6 5.11/232/20.5/15.8k; 7c961abb5 2.15/38/2.1/18.9k.
"""
import glob
import os
import sys

import numpy as np
from scipy.ndimage import median_filter, uniform_filter1d

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spill_metrics as sm  # noqa: E402

TANK = (377, 897)  # upper tank lip and right wall on water-silly(-adv)


def geometry(first_frame):
    g = sm.geometry(first_frame)
    g['lip'], g['right'] = TANK
    return g


def tank_left(p, parcels, g):
    depth, _ = sm.native_frame(p, g)
    air = 0.0
    if os.path.exists(parcels) and os.path.getsize(parcels):
        par = np.loadtxt(parcels, ndmin=2)
        x = par[:, 0].astype(int)
        y = par[:, 1]
        fl = g['floor']
        m = (x >= g['lip']) & (x < g['right']) & (y < fl[np.clip(x, 0, len(fl) - 1)])
        air = par[m, 2].sum() / 255.0
    return (depth.sum() + air) / 1000


def tops(p, x0, x1, y0, y1, empty):
    sub = p[y0:y1, x0:x1] >= 2
    return np.where(sub.any(0), sub.argmax(0) + y0, empty)


def measure(d):
    frames = sorted(glob.glob(os.path.join(d, 'native_*.pgm')))
    g = geometry(sm.read_pgm(frames[0]))
    lip, right, fl = g['lip'], g['right'], g['floor']
    slits, holes, wave, stalk, left = [], [], [], [], {}
    for path in frames:
        t = int(path[-8:-4])
        p = sm.read_pgm(path).astype(int)
        if t % 300 == 0:
            left[t] = tank_left(p, path[:-4] + '.parcels', g)
        if t < 120:
            continue
        tp2 = tops(p, 700, 820, 440, 640, 640)
        stalk.append(int((median_filter(tp2, size=15, mode='nearest') - tp2).max()))
        if t > 900:
            continue
        x0, x1 = lip + 40, right - 10
        tp = tops(p, x0, x1, 150, int(fl[x0:x1].min()), 9999)
        lo = np.minimum(np.roll(tp, 3), np.roll(tp, -3))
        hi = np.maximum(np.roll(tp, 3), np.roll(tp, -3))
        s = (tp - lo >= 5) & (tp - hi >= 5)
        s[:3] = False
        s[-3:] = False
        slits.append(int(s.sum()))
        holes.append(sum(int((p[tp[i]:fl[x], x] == 0).sum()) for i, x in enumerate(range(x0, x1)) if tp[i] < 9999))
        smooth = uniform_filter1d(tp.astype(float), 9)
        trend = uniform_filter1d(tp.astype(float), 121)
        wave.append(float(np.std((smooth - trend)[60:-60])))
    return slits, holes, wave, stalk, left


if __name__ == '__main__':
    for d in sys.argv[1:]:
        slits, holes, wave, stalk, left = measure(d)
        print(f"{os.path.basename(os.path.normpath(d)):12s} slits {np.mean(slits):5.2f} holes {np.mean(holes):6.0f} "
              f"wave {np.mean(wave):5.2f} stalk {np.mean(stalk):5.1f} (p90 {np.percentile(stalk, 90):4.1f}) left "
              + ' '.join(f"{t}:{v:.1f}k" for t, v in sorted(left.items())))
