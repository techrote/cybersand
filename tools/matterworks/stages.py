"""stages.py OUT [cut] [plain]   fire the real map in the real Workbench, lit Vulkan, and say at which turn each stage was reached.
cut: break the plug line's link first.   plain: with Breakable off, and a brush stroke for a blast.   LATE=n: wait n turns before firing"""
import json, os, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE.parent/'salt_choir')]
from spine import ID, RELEASE, LINK
from photo import session
ALL = [0, 0, 2048, 1024]
def w(name, area, m, n, **o): return dict(name=name, area=area, m=ID[m], min=n, **o)
STAGES = [w('grains on the contact', [178, 496, 4, 4], 'conductive-granules', 8), w('pulse in the line', [314, 499, 20, 8], 'memory-mesh', 2, lit=True), w('pulse past the link', [470, 505, 40, 1], 'memory-mesh', 5, lit=True), w('plug gate open', [555, 611, 4, 37], 'shutter-slat', 10, below=True),
    w('drain filled with clay', [562, 690, 44, 50], 'swell-clay', 1700), w('pulse at the tank gate', [546, 200, 1, 48], 'memory-mesh', 20, lit=True), w('tank gate open', [544, 249, 4, 47], 'shutter-slat', 10, below=True), w('clay swollen shut', [562, 690, 44, 50], 'swollen-clay', 1700),
    w('basin to the weir', [700, 626, 60, 4], 'water', 100), w('water on the hearth', [1060, 690, 60, 40], 'water', 20), w('hearth alight', [1050, 560, 174, 160], 'fire', 60), w('heat plate tripped', [1224, 480, 7, 14], 'sentry-tripped', 5), w('charge runs', [1344, 424, 150, 60], 'lava', 200),
    w('metal in the mould', [1332, 850, 120, 50], 'lava', 500), w('mould trip plates', [1323, 884, 140, 14], 'sentry-tripped', 5), w('metal on the ice', [1464, 780, 154, 90], 'lava-crust', 50), w('garden gate open', [1112, 805, 4, 23], 'shutter-slat', 10, below=True), w('water in the garden', [1026, 900, 198, 40], 'water', 200), w('water in the sump', [560, 900, 200, 106], 'water', 1000)]
COUNTS = [('tank', [352, 134, 188, 162], 'water'), ('sump', [560, 784, 200, 222], 'water'), ('hearth', [1050, 600, 174, 130], 'water'), ('garden', [1026, 843, 198, 100], 'water'), ('sodium left', [1050, 700, 174, 30], 'sodium'), ('charge left', [1344, 420, 150, 60], 'thermite-brick'), ('metal in the mould', [1322, 820, 142, 80], 'lava')]
# what the run is meant to use up or move: the release, the grains and clay, the curtains, the hearth bed, the charge, the mould and its ice
SPENT = ('conductive-granules', 'swell-clay', 'shutter-slat', 'shutter-cell', 'sodium', 'quick-match', 'straw-bale', 'coal', 'thermite-brick', 'glass-block', 'gunpowder', 'glow-plug', 'ice', 'trellis-bud', 'rich-loam', 'sentry-plate', 'water', 'oil')
def lost(out):
    """building cells that are no longer where they were drawn, after the last turn"""
    import numpy as np, factory; from scipy import ndimage
    a = factory.draw().P.a & 65535; b = np.fromfile(Path(out)/'end.u16', '<u2').reshape(a.shape); gone = (a != 0) & ~np.isin(a, [ID[k] for k in SPENT]) & (a != b)
    lab, n = ndimage.label(gone, np.ones((3, 3))); parts = sorted(((int((lab[s] == i+1).sum()), s[1].start, s[0].start, s[1].stop-s[1].start, s[0].stop-s[0].start) for i, s in enumerate(ndimage.find_objects(lab))), reverse=True)
    print(f'building cells {int(((a != 0) & ~np.isin(a, [ID[k] for k in SPENT])).sum())}, lost {int(gone.sum())}:', '; '.join(f'{c} at {x},{y} ({w}x{h})' for c, x, y, w, h in parts[:14] if c > 5))
def main(out, *how):
    late = int(os.environ.get('LATE', 60)); plain = 'plain' in how; cut = 'cut' in how; shots = [int(v) for v in os.environ.get('AT', '1500,2900,3300,5000').split(',')]
    hit = lambda at, r: dict(paint=[at[0]-r//2, at[1]-r//2, r, r], m=0) if plain else dict(blast=list(at), r=r)
    acts = [dict(turns=late), dict(shot='before', view=ALL)]+([hit(LINK, 14), dict(turns=60)] if cut else [])+[dict(watch=STAGES), hit(json.loads(os.environ.get('AIM', json.dumps(RELEASE))), 14)]; t = 0
    for k in shots: acts += [dict(turns=k-t), dict(shot=f't{k}', view=ALL)]; t = k
    acts += [dict(missed=True), dict(dump='end')]+[dict(count=a, m=ID[m], name=n) for n, a, m in COUNTS]
    print(session(out, dict(map='matterworks', acts=acts, breakable=not plain, w=int(os.environ.get('SALT_W', 2300)), h=int(os.environ.get('SALT_H', 1240))), timeout=400)); lost(out)
if __name__ == '__main__': main(*sys.argv[1:])
