"""Drawing kit for the exemplar maps. Four planes of paint values (look << 8 in v1, look << 16 in v2):
  P play: collides, reacts, is driven on     D dressing: exactly behind Play, never collides (rails, pipes, props)
  B back walls: rooms and big machines       F far vista
Everything is a shape made of real materials; there are no pictures in here."""
import sys, json, zlib, hashlib
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; REPO = HERE.parents[1]
sys.path.insert(0, str(REPO/'tools/reaction_atlas'))
from lab_core import ID, FONT, MAT, RGB, finishes
# ---- names used everywhere
ROCK, DEEP, DRESS = 'granite-block@granite-faceted', 'granite-block@granite-dark', 'granite-block@granite-dressed'
SOOT, PALE, BOARD = 'reinforced-concrete@concrete-soot', 'reinforced-concrete@concrete-worn', 'reinforced-concrete@concrete-boards'
MATTE, SCORED, EDGE = 'steel-plate@steel-matte', 'steel-plate@steel-scored', 'steel-plate@steel-pale'
KILN, LIME, GLAZE = 'industrial-brick@brick-soot', 'industrial-brick@brick-limewash', 'industrial-brick@brick-glazed'
TAR, SILVER, FLAKE = 'oak-timber@oak-tarred', 'oak-timber@oak-silver', 'oak-timber@oak-painted'
PANE, FLUTE, AMBER = 'dark-glass@glass-rimmed', 'dark-glass@glass-ribbed', 'dark-glass@glass-amber'
OXIDE, BONE, BAND = 'painted-steel@paint-oxide', 'painted-steel@paint-bone', 'painted-steel@paint-banded'
MOSS, FLOWER, DRY = 'moss-wall@moss-deep', 'moss-wall@moss-flowering', 'moss-wall@moss-dry'
LA, LG, LR = 'signal-lamp@lamp-amber', 'signal-lamp@lamp-green', 'signal-lamp@lamp-red'
SYN, MESH, HAZ, GRATE, CONC = 'synaptech', 'memory-mesh', 'hazard-stripe', 'steel-grating', 'reinforced-concrete'
CY, MG, AM, WH = 'neon-cyan', 'neon-magenta', 'neon-amber', 'led-white'
def rng(s): return np.random.default_rng(s)
def noise(n, step, seed, amp=1.):
    """smooth 1-D noise, -amp..amp"""
    k = rng(seed).uniform(-1, 1, n//step+3); t = np.arange(n)/step; i = t.astype(int); f = t-i; f = f*f*(3-2*f); return amp*(k[i]*(1-f)+k[i+1]*f)
def rough(n, seed, amp): return noise(n, 97, seed, amp*.6)+noise(n, 31, seed+1, amp*.28)+noise(n, 9, seed+2, amp*.12)
# Select the wire layout once per document. ID 256 is a real stock and
# cannot be distinguished from a legacy look by inspecting the number alone.
LEGACY_IDS = {name: value for name, value in ID.items() if value < 254}
WIDE_IDS = dict(ID)
for number, key, base, name, *_ in finishes.ROWS:
    assert ID[name] == base
    WIDE_IDS[name + '@' + key] = base | (number << 16)
    if base < 254: LEGACY_IDS[name + '@' + key] = base | (number << 8)


class Plane:
    def __init__(s, w, h, fill=0, *, version=1):
        if version not in (1, 2): raise ValueError("Unknown map format")
        s.ids = WIDE_IDS if version == 2 else LEGACY_IDS
        s.a = np.full((h, w), s.ids[fill] if fill else 0, np.uint32 if version == 2 else np.uint16)
        s.w, s.h = w, h
    def rect(s, x, y, w, h, m):
        x0, y0, x1, y1 = max(int(x), 0), max(int(y), 0), min(int(x+w), s.w), min(int(y+h), s.h)
        if x1 > x0 and y1 > y0: s.a[y0:y1, x0:x1] = 0 if m in (0, 'empty') else s.ids[m]
        return s
    def mask(s, k, m, only=None):
        if only is not None: k = k & np.isin(s.a, [0 if o == 'empty' else s.ids[o] for o in only])
        s.a[k] = 0 if m in (0, 'empty') else s.ids[m]; return s
    def ell(s, cx, cy, rx, ry, m, inner=0., only=None):
        x0, x1, y0, y1 = max(int(cx-rx)-1, 0), min(int(cx+rx)+2, s.w), max(int(cy-ry)-1, 0), min(int(cy+ry)+2, s.h)
        if x1 <= x0 or y1 <= y0: return s
        yy, xx = np.mgrid[y0:y1, x0:x1]; q = ((xx-cx)/max(rx, .5))**2+((yy-cy)/max(ry, .5))**2; k = (q <= 1) & (q >= inner*inner); v = s.a[y0:y1, x0:x1]
        if only is not None: k &= np.isin(v, [0 if o == 'empty' else s.ids[o] for o in only])
        v[k] = 0 if m in (0, 'empty') else s.ids[m]; return s
    def line(s, pts, m, t=1):
        """stair-stepped stroke with square ends, watertight at any slope"""
        v = 0 if m in (0, 'empty') else s.ids[m]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = int(max(abs(x1-x0), abs(y1-y0), 1))
            for i in range(n+1):
                x, y = round(x0+(x1-x0)*i/n), round(y0+(y1-y0)*i/n); ax, ay = max(x-t//2, 0), max(y-t//2, 0)
                s.a[ay:max(y-t//2+t+(1 if t == 1 and x1 != x0 and y1 != y0 else 0), 0), ax:max(x-t//2+t, 0)] = v
        return s
    def poly(s, pts, m):
        """filled polygon by scan lines"""
        p = np.array(pts, float); y0, y1 = int(max(p[:, 1].min(), 0)), int(min(p[:, 1].max(), s.h-1)); v = 0 if m in (0, 'empty') else s.ids[m]; q = np.roll(p, -1, 0)
        for y in range(y0, y1+1):
            c = y+.5; k = (p[:, 1] <= c) != (q[:, 1] <= c); xs = np.sort(p[k, 0]+(c-p[k, 1])*(q[k, 0]-p[k, 0])/(q[k, 1]-p[k, 1]))
            for a, b in zip(xs[::2], xs[1::2]): s.a[y, max(int(round(a)), 0):max(int(round(b)), 0)] = v
        return s
    def under(s, ys, m, x=0, deep=None):
        """solid from the profile ys[x] down (deep rows, or to the floor)"""
        for i, y in enumerate(ys): s.a[max(int(y), 0):(s.h if deep is None else max(int(y)+deep, 0)), x+i:x+i+1] = 0 if m == 0 else s.ids[m]
        return s
    def over(s, ys, m, x=0):
        for i, y in enumerate(ys): s.a[:max(int(y), 0), x+i:x+i+1] = s.ids[m]
        return s
    def text(s, x, y, t, m, k=2, gap=1):
        for ch in t.upper():
            for i, col in enumerate(FONT.get(ch, FONT['?'])):
                for j in range(7):
                    if col >> j & 1: s.rect(x+i*k, y+j*k, k, k, m)
            x += (5+gap)*k
        return x
    def shade(s, seed, old, new, scale=9, cover=.35):
        """swap patches of one material for another so a big wall is not one flat field"""
        k = s.a == s.ids[old]; h, w = s.a.shape; g = rng(seed).random((h//scale+2, w//scale+2)) < cover; s.a[k & np.kron(g, np.ones((scale, scale), bool))[:h, :w]] = s.ids[new]; return s
class Map:
    def __init__(m, key, title, w, h, *, version=1):
        m.version = version
        m.key, m.title, m.w, m.h = key, title, w, h; m.P, m.D, m.B, m.F = (Plane(w, h, version=version) for _ in range(4)); m.actors, m.route, m.air, m.checks = [], [], [], []; m.view = [0, 0, 480, 270]; m.about = ''; m.fog, m.par = .3, .35; m.lighting = dict(ambient=.6); m.rides = []
    def actor(m, model, x, y, **o): m.actors.append(dict(model=model, x=x, y=y, **o)); return len(m.actors)
    def ride(m, model, note): m.rides.append([model, note]); return m
    def step(m, label, x, y, w, h, brief='', action='mark', actor=0, target=0):
        r = dict(label=label[:40], region=[int(v) for v in (x, y, w, h)], actor=actor, action=action, target=target)
        if brief: assert len(brief) <= 100, brief; r['brief'] = brief
        m.route.append(r)
    def fx(m, kind, plane, x, y, w, h, colour, count=40, speed=10., strength=.5, direction=(0., 1.)):
        m.air.append(dict(id=f'{kind}-{len(m.air)}'.replace('_', '-'), plane={'D': 'scripted', 'B': 'effects', 'F': 'background'}[plane], kind=kind, region=[int(x), int(y), int(w), int(h)], seed=len(m.air)+3, count=count, speed=speed, strength=strength, direction=list(direction), colour=list(colour), enabled=True))
# ---- structure on Play
def slab(p, x, y, w, t=12, top=PALE, body=SOOT, seam=40):
    """a floor: thin pale walking lip, dark body, expansion joints"""
    p.rect(x, y, w, t, body).rect(x, y, w, 4, top)
    for k in range(seam, w, seam): p.rect(x+k, y+4, 1, t-4, MATTE)
    return p
def column(p, x, y, h, w=18, body=BOARD):
    p.rect(x, y, w, h, body).rect(x-3, y, w+6, 6, PALE).rect(x-5, y+h-8, w+10, 8, PALE).rect(x, y+9, w, 3, OXIDE); return p
def brace(p, x, y, n, d, m=MATTE, t=5):
    """knee under a slab: d=1 goes right and down"""
    return p.line([(x, y), (x+n*d, y+n)], m, t)
def ramp(p, x0, y0, x1, y1, t=14, top=PALE, body=SOOT, ease=0):
    """ease: cells of rounding at each end, so a vehicle at speed is not thrown off the crest"""
    n = abs(int(x1-x0)); d = 1 if x1 > x0 else -1; v = np.minimum(1, np.minimum(np.arange(n)+.5, n-np.arange(n)-.5)/max(ease, .5)); f = np.cumsum(v)/v.sum()
    for i in range(n): y = round(y0+(y1-y0)*f[i]); x = x0+d*i; p.rect(x, y, 1, t, body); p.rect(x, y, 1, 4, top)
    return p
def rail(d, x, y, w, m=AM, posts='painted-steel@paint-oxide', h=11):
    """hand rail standing on row y, dressing only"""
    d.rect(x, y-h, w, 1, m).rect(x, y-h//2, w, 1, posts)
    for k in range(0, w, 14): d.rect(x+k, y-h, 2, h, posts)
    return d
def ladder(d, x, y, h, m='brass-panel'):
    d.rect(x, y, 2, h, m).rect(x+9, y, 2, h, m)
    for k in range(3, h, 6): d.rect(x, y+k, 11, 1, m)
    return d
def pipe(d, pts, m='copper-pipe', t=8, shine=None, band='bronze'):
    d.line(pts, m, t)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 == x1:
            d.rect(x0-t//2+1, min(y0, y1), 1, abs(y1-y0), shine or 'brass-panel')
            for y in range(min(y0, y1)+20, max(y0, y1)-8, 46): d.rect(x0-t//2-2, y, t+4, 5, band)
        else:
            d.rect(min(x0, x1), y0-t//2+1, abs(x1-x0), 1, shine or 'brass-panel')
            for x in range(min(x0, x1)+20, max(x0, x1)-8, 46): d.rect(x, y0-t//2-2, 5, t+4, band)
    for x, y in pts[1:-1]: d.rect(x-t//2-2, y-t//2-2, t+4, t+4, band)
    return d
def cable(d, x0, y0, x1, y1, sag, m='cable-bundle', t=2):
    n = max(abs(x1-x0)//6, 4); return d.line([(round(x0+(x1-x0)*i/n), round(y0+(y1-y0)*i/n+sag*4*(i/n)*(1-i/n))) for i in range(n+1)], m, t)
def lampstrip(d, x, y, w=26, m='led-white'): d.rect(x-2, y, w+4, 4, 'aluminium-panel').rect(x, y+3, w, 3, m); return d
def sign(d, x, y, t, m, k=2, back=SOOT):
    w = len(t)*6*k+2*k; d.rect(x-k-2, y-k-2, w+4+k, 7*k+2*k+4, 'wrought-iron').rect(x-k, y-k, w+k, 7*k+2*k, back); d.text(x+k//2, y, t, m, k); return d
def crate(d, x, y, w=20, h=16, m='brass-panel', dark='wrought-iron'):
    d.rect(x, y-h, w, h, m).rect(x, y-h, w, 2, dark).rect(x, y-2, w, 2, dark).rect(x, y-h, 2, h, dark).rect(x+w-2, y-h, 2, h, dark).line([(x+2, y-h+2), (x+w-3, y-3)], dark, 1); return d
def fan(d, cx, cy, r):
    d.ell(cx, cy, r, r, 'wrought-iron').ell(cx, cy, r-3, r-3, SOOT)
    for k in range(5): a = k*2*np.pi/5+.4; d.line([(cx, cy), (round(cx+(r-5)*np.cos(a)), round(cy+(r-5)*np.sin(a)))], 'steel-plate', 4)
    d.ell(cx, cy, 4, 4, 'brass-panel'); return d
def window_grid(b, x, y, w, h, seed, lit=(AM, 'led-white', CY), cell=(9, 12), frame=MATTE, off='dark-glass', p=.3):
    r = rng(seed); b.rect(x, y, w, h, frame)
    for j in range(y+4, y+h-cell[1]+3, cell[1]):
        for i in range(x+4, x+w-cell[0]+3, cell[0]): b.rect(i, j, cell[0]-4, cell[1]-5, lit[int(r.integers(len(lit)))] if r.random() < p else off)
    return b
def skyline(f, base, seed, lo, hi, m, lit=.12, wmin=40, wmax=130, neon=True, x0=0, x1=None):
    r = rng(seed); x = x0; x1 = f.w if x1 is None else x1
    while x < x1:
        w = int(r.integers(wmin, wmax)); h = int(r.integers(lo, hi)); y = base-h; f.rect(x, y, w, h, m)
        if r.random() < .5: f.rect(x+w//4, y-h//9, w//2, h//9, m)
        if r.random() < .5: f.rect(x+w//2, y-h//6, 2, h//6, m); f.rect(x+w//2-1, y-h//6, 4, 3, 'neon-magenta')
        for j in range(y+8, base-6, 11):
            for i in range(x+5, x+w-5, 8):
                if r.random() < lit: f.rect(i, j, 4, 5, ('neon-amber', 'wax-block', 'neon-cyan')[int(r.integers(3))])
        if neon and r.random() < .35: c = (CY, MG, AM)[int(r.integers(3))]; f.rect(x+3, y+20, 3, min(h//2, 90), c)
        x += w+int(r.integers(-8, 14))
    return f
def stalactites(p, x0, x1, ys, seed, m, long=60, w=14, every=26):
    """hang spikes from a ceiling; ys is one row number or a profile"""
    r = rng(seed); x = x0
    while x < x1:
        n = int(r.integers(long//4, long)); ww = int(r.integers(w//2, w)); y = int(ys if np.isscalar(ys) else ys[min(x, len(ys)-1)])
        for k in range(n): q = max(1, round(ww*(1-k/n)**1.5)); p.rect(x-q//2, y+k-2, q, 1, m)
        x += int(r.integers(every//2, every*2))
    return p
def vines(d, x0, x1, y, seed, ms=('myco-network', 'tower-fungus', 'mycelium'), long=70, every=9):
    r = rng(seed); x = x0
    while x < x1:
        n = int(r.integers(long//5, long)); xx = x
        for k in range(n):
            xx += int(r.integers(-1, 2)) if k % 4 == 0 else 0; d.rect(xx, y+k, 2, 1, ms[0] if k < n*.7 else ms[1])
            if r.random() < .22: d.rect(xx+int(r.integers(-3, 3)), y+k, 3, 2, ms[int(r.integers(len(ms)))])
        d.rect(xx-1, y+n, 4, 3, ms[-1]); x += int(r.integers(every//2, every*2))
    return d
def crystal_plant(d, x, y, h, seed, m='myco-network', tip='tower-fungus'):
    r = rng(seed)
    def grow(px, py, a, n, t):
        qx, qy = px+n*np.cos(a), py-n*np.sin(a); d.line([(round(px), round(py)), (round(qx), round(qy))], m, t)
        if n < h*.16: d.ell(qx, qy, 3, 3, tip); return
        for s in (-1, 1): grow(qx, qy, a+s*r.uniform(.3, .8), n*r.uniform(.55, .75), max(1, t-1))
    grow(x, y, np.pi/2, h*.42, 4); return d
def mushroom(f, x, y, h, r_, m='living-lattice', cap='prism-flora', glow='lumen-coral'):
    f.rect(x-h//22-1, y-h, h//11+2, h, m).ell(x, y-h, r_, r_*.55, cap).rect(x-r_-1, y-h+1, 2*r_+3, r_, 0) if False else None
    for k in range(int(r_*.6)): q = round(r_*np.sqrt(max(0, 1-(1-k/(r_*.6))**2))); f.rect(x-q, y-h-int(r_*.6)+k, 2*q, 1, cap)
    f.rect(x-h//24-1, y-h, h//12+2, h, m).rect(x-r_, y-h-1, 2*r_, 2, glow)
    for k in range(-r_+6, r_-5, 9): f.rect(x+k, y-h+2, 1, 4+abs(k) % 7, glow)
    return f
def tree(d, x, y, h, seed, bark='walnut-panel', leaf=('myco-network', 'tower-fungus', 'mycelium')):
    r = rng(seed); tips = []
    def grow(px, py, a, n, t):
        qx, qy = px+n*np.cos(a), py-n*np.sin(a); d.line([(round(px), round(py)), (round(qx), round(qy))], bark, max(2, t))
        if n < h*.13: tips.append((qx, qy)); return
        for s in (-1, 1): grow(qx, qy, a+s*r.uniform(.25, .7), n*r.uniform(.62, .8), t-2)
    grow(x, y, np.pi/2, h*.34, h//11+3)
    for qx, qy in tips:
        for _ in range(4): d.ell(qx+r.uniform(-6, 6), qy+r.uniform(-5, 5), r.uniform(3, 7), r.uniform(2, 5), leaf[int(r.integers(len(leaf)))])
    return d
def dome(d, x, y, w, h, seed, leaf=('myco-network', 'tower-fungus', 'mycelium')):
    """a planted glass cloche standing on row y"""
    c = 16; d.poly([(x+c, y-h), (x+w-c, y-h), (x+w, y-h+c), (x+w, y), (x, y), (x, y-h+c)], SYN); tree(d, x+w//2, y-8, int(h*.8), seed, leaf=leaf); d.rect(x+4, y-9, w-8, 5, MOSS)
    d.line([(x+c, y-h), (x+w-c, y-h), (x+w, y-h+c), (x+w, y), (x, y), (x, y-h+c), (x+c, y-h)], 'acrylic-sheet', 2).line([(x+c+5, y-h+5), (x+6, y-h+c+5), (x+6, y-24)], 'led-white', 1)
    d.rect(x-4, y-5, w+8, 7, 'steel-plate').rect(x+c+6, y-h-5, w-2*c-12, 5, 'steel-plate').rect(x+w//2-14, y-h+1, 28, 3, 'led-white'); return d
def vat(d, x, y, w, h, seed, fluid='uranium-glass', deep='giant-kelp', thing='brain'):
    """specimen tube standing on row y"""
    r = rng(seed); d.rect(x, y-h, w, h, deep).rect(x+3, y-h, w-6, h, fluid if thing == 'small' else deep)
    if thing != 'small':
        for k in range(3): d.rect(x+w//2-(w//2-6)//(k+1), y-h, 2*((w//2-6)//(k+1)), h, ('giant-kelp', 'tide-kelp', 'spiral-coral')[k]) if k < 2 else None
    for _ in range(h//9): d.rect(x+4+int(r.integers(max(w-10, 1))), y-int(r.integers(6, h-3)), 2, 2, 'led-white' if thing != 'small' else 'phosphor-panel')
    if thing == 'brain':
        cx, cy = x+w//2, y-int(h*.68); R = int(w*.3)
        for k in range(9): a = np.pi*(.15+.7*k/8); pts = [(cx+R*.75*np.cos(a), cy+R*.4)]; q = pts[0][0]
        for k in range(11):
            q, yy = cx-R*.8+k*R*.16, cy+R*.5; pts = [(q, yy)]
            for j in range(9): q += r.uniform(-7, 7)+(q-cx)*.05; yy += h*.045; pts.append((q, yy))
            d.line([(round(a), round(b)) for a, b in pts], 'tower-fungus' if k % 3 else 'myco-network', 4 if k in (4, 5, 6) else 2)
        d.ell(cx, cy, R, R*.72, 'myco-network')
        for _ in range(26): a, q = r.uniform(0, 2*np.pi), r.uniform(.2, .86); d.ell(cx+R*q*np.cos(a), cy+R*.72*q*np.sin(a), R*.2, R*.17, ('tower-fungus', 'mycelium', 'inhibitor-cell')[int(r.integers(3))])
    if thing == 'small': d.ell(x+w//2, y-h*.6, w*.18, h*.13, 'mossy-cobblestone').rect(x+w//2-2, y-int(h*.5), 4, int(h*.28), 'mossy-cobblestone').line([(x+w//2, y-int(h*.4)), (x+w//2-w//5, y-int(h*.22))], 'mossy-cobblestone', 2).line([(x+w//2, y-int(h*.4)), (x+w//2+w//5, y-int(h*.22))], 'mossy-cobblestone', 2)
    d.rect(x, y-h, 2, h, 'acrylic-sheet').rect(x+w-2, y-h, 2, h, 'acrylic-sheet').rect(x+5, y-h+4, 2, h-12, 'led-white'); cap = max(6, w//9)
    d.rect(x-cap//2, y-h-cap, w+cap, cap, 'steel-plate').rect(x-cap//2, y-cap, w+cap, cap, 'steel-plate').rect(x, y-h-1, w, 2, 'led-white').rect(x+3, y-cap+2, w-6, 2, 'brass-panel'); return d
def screen(d, x, y, w, h, seed, m=CY, back='dark-glass'):
    r = rng(seed); d.rect(x-2, y-2, w+4, h+4, 'wrought-iron').rect(x, y, w, h, back)
    for k in range(2, h-2, 4): d.rect(x+2, y+k, int(r.integers(2, max(w-4, 3))), 1, m)
    return d
def desk(d, x, y, w, seed):
    d.rect(x, y-12, w, 3, 'aluminium-panel').rect(x+3, y-9, 3, 9, 'wrought-iron').rect(x+w-6, y-9, 3, 9, 'wrought-iron')
    for k in range(x+6, x+w-20, 24): screen(d, k, y-27, 16, 11, seed+k)
    return d
def servers(d, x, y, n, h=44):
    for k in range(n):
        d.rect(x+k*17, y-h, 15, h, MATTE).rect(x+k*17, y-h, 15, 2, 'steel-plate')
        for j in range(5, h-5, 5): d.rect(x+k*17+3, y-h+j, 6, 2, CY if (j+k) % 3 else 'branchite'); d.rect(x+k*17+11, y-h+j, 2, 2, AM if (j*k) % 4 == 0 else 'wrought-iron')
    return d
def door(d, x, y, w=22, h=32, m='steel-plate', haz=False):
    d.rect(x-4, y-h-4, w+8, h+4, 'wrought-iron').rect(x, y-h, w, h, m).rect(x+w//2, y-h, 1, h, 'wrought-iron').rect(x+w//2-6, y-h+8, 4, 6, 'dark-glass').rect(x+w//2+3, y-h+8, 4, 6, 'dark-glass')
    if haz: d.rect(x, y-12, w, 7, HAZ)
    return lampstrip(d, x-2, y-h-12, w+4, AM)
def room(b, d, x, y, w, h, kind, seed, wall=MATTE, panel='signal-lamp'):
    """back wall of a room whose floor is row y+h. b takes the wall, d the furniture"""
    r = rng(seed); b.rect(x, y, w, h, wall)
    for i in range(x+4, x+w-8, 34): b.rect(i, y+6, 30, h-18, panel)
    b.rect(x, y+h-10, w, 10, SOOT).rect(x, y, w, 5, SOOT)
    for i in range(x+24, x+w-30, 90): lampstrip(d, i, y+4, 30, ('led-white', AM)[seed % 2])
    f = y+h; q = x+14
    if kind == 'lab':
        while q < x+w-50:
            k = int(r.integers(4))
            if k == 0: [vat(d, q+j*30, f, 22, min(h-24, 50), seed+j, thing='small') for j in range(2)]; q += 72
            elif k == 1: desk(d, q, f, 58, seed+q); q += 70
            elif k == 2: servers(d, q, f, 3, min(h-20, 44)); q += 62
            else: door(d, q+6, f); q += 48
    elif kind == 'control':
        screen(d, x+w//2-46, y+14, 92, min(h-52, 46), seed); desk(d, x+w//2-70, f, 140, seed+1); servers(d, x+12, f, max(1, (w-190)//40), min(h-20, 44)); servers(d, x+w-12-17*max(1, (w-190)//40), f, max(1, (w-190)//40), min(h-20, 44))
    elif kind == 'store':
        while q < x+w-30: n = int(r.integers(1, 4)); [crate(d, q, f-16*j, 22, 16, ('brass-panel', 'painted-steel', 'rusted-steel')[int(r.integers(3))]) for j in range(n)]; q += 26+int(r.integers(12))
    elif kind == 'garden':
        n = max(1, (w-20)//110); [dome(d, x+12+k*(w-20)//n, f, (w-20)//n-16, h-16, seed+k) for k in range(n)]
    elif kind == 'doors':
        n = max(1, w//120); [door(d, x+30+k*(w-60)//n, f, haz=k % 2 == 1) for k in range(n)]
        [d.rect(x+80+k*(w-60)//n, f-26, 14, 26, 'aluminium-panel') for k in range(n)]
    elif kind == 'market':
        while q < x+w-60:
            ww = int(r.integers(44, 72)); c = (CY, MG, AM)[int(r.integers(3))]; d.rect(q, f-34, ww, 34, 'walnut-panel').rect(q+3, f-28, ww-6, 16, ('wax-block', 'neon-amber')[int(r.integers(2))]).rect(q-3, f-42, ww+6, 8, ('painted-steel', 'inhibitor-cell', 'verdigris-copper')[int(r.integers(3))]).rect(q-3, f-34, ww+6, 2, c)
            for j in range(q+6, q+ww-6, 9): d.rect(j, f-24, 5, 10, ('copper', 'walnut-panel', 'moss-wall', 'tower-fungus')[int(r.integers(4))])
            q += ww+14
    return b
def spine(b, x, y, w, h):
    """lift shaft with a yellow rack and a cab"""
    b.rect(x, y, w, h, SOOT).rect(x, y, 5, h, 'steel-plate').rect(x+w-5, y, 5, h, 'steel-plate')
    for k in range(y, y+h, 7): b.rect(x+w//2-6, k, 12, 2, 'brass-panel')
    b.rect(x+w//2-8, y, 2, h, 'brass-panel').rect(x+w//2+6, y, 2, h, 'brass-panel')
    for k in range(y+30, y+h, 90): b.rect(x+5, k, w-10, 4, 'neon-amber')
    return b
def skull(d, x, y, s, m='spent-loam', dark=SOOT, hi='puffball-colony'):
    """long beast skull, snout to the left; x,y is the jaw hinge, s its length"""
    P = lambda pts: [(x+a*s, y+b*s) for a, b in pts]
    d.poly(P([(-1, .02), (-.93, -.1), (-.7, -.19), (-.42, -.3), (-.2, -.44), (.05, -.47), (.12, -.3), (.05, -.08), (-.1, .02), (-.5, .06), (-.9, .1)]), m).poly(P([(-.95, .14), (-.5, .1), (0, .06), (.06, .16), (-.3, .2), (-.8, .22)]), hi)
    d.poly(P([(-.3, -.3), (-.1, -.36), (-.02, -.24), (-.16, -.14), (-.3, -.18)]), dark).poly(P([(-.72, -.1), (-.56, -.15), (-.5, -.07), (-.62, -.02)]), dark)
    for k in range(12): q = x+(-.9+k*.07)*s; d.poly([(q, y+.05*s), (q+.035*s, y+.05*s), (q+.016*s, y+.14*s)], hi)
    return d
def ribs(d, x, y, n, s, m='spent-loam'):
    for k in range(n):
        q = 1-abs(k-n*.4)/n*.7; cx = x+k*s*.32; pts = [(cx+s*.25*np.sin(t*2.6), y-s*q*np.sin(t*2.2)) for t in np.linspace(0, 1.25, 14)]; d.line([(round(a), round(b)) for a, b in pts], m, max(3, int(s*.05)))
    return d.line([(x-10, round(y-s*.72)), (round(x+n*s*.16), round(y-s*.98)), (round(x+n*s*.32), round(y-s*.6))], m, max(4, int(s*.07)))
def eggs(d, x, y, n, seed, size=26):
    r = rng(seed)
    for k in range(n):
        q = r.uniform(.5, 1)*size; cx = x+int(k*size*1.15); d.ell(cx, y-q*.8, q*.62, q, 'inhibitor-cell').ell(cx, y-q*.8, q*.5, q*.86, 'shelf-fungus').ell(cx-q*.1, y-q*.95, q*.34, q*.55, 'wax-block').ell(cx-q*.14, y-q*1.1, q*.12, q*.18, 'led-white')
    return d
def web(d, x0, y0, x1, y1, seed, m='inhibitor-cell', n=5, t=5, hi='tower-fungus'):
    """thick organic strands between two places"""
    r = rng(seed)
    for k in range(n):
        a, b = (x0+r.uniform(-40, 40), y0+r.uniform(-30, 30)), (x1+r.uniform(-60, 60), y1+r.uniform(-40, 40)); pts = [(a[0]+(b[0]-a[0])*u+r.uniform(-14, 14), a[1]+(b[1]-a[1])*u+r.uniform(-14, 14)+60*u*(1-u)) for u in np.linspace(0, 1, 9)]
        for j, (p, q) in enumerate(zip(pts, pts[1:])): w = max(2, int(t*(1.6-2.4*(j/8)*(1-j/8)))); d.line([(round(p[0]), round(p[1])), (round(q[0]), round(q[1]))], m, w); d.line([(round(p[0]), round(p[1])-w//2), (round(q[0]), round(q[1])-w//2)], hi, 1)
    return d
def waterfall(d, x, y, w, h, seed, m=('living-lattice', 'prism-flora', 'puffball-colony', 'silk')):
    r = rng(seed)
    for k in range(w): n = int(r.integers(h//2, h)); d.rect(x+k, y, 1, h, m[int(r.integers(2))]); d.rect(x+k, y+int(r.integers(h)), 1, n//5, m[2 + int(r.integers(2))])
    return d.rect(x-6, y+h-4, w+12, 4, 'silk')
def cavern(f, seed, sky, tones, base):
    """layered blue-to-black rock halls: each tone is a nearer, darker silhouette"""
    f.rect(0, 0, f.w, f.h, sky); q = rng(seed+99)
    for k in range(max(2, f.w//420)):                            # pools of cold light behind the silhouettes
        cx, cy, rx = q.uniform(0, f.w), q.uniform(.25, .55)*base, q.uniform(150, 330)
        for u, t in ((1., 'lattice-tree'), (.72, 'living-lattice'), (.4, 'prism-flora')): f.ell(cx, cy, rx*u, rx*u*.8, t)
    for k, t in enumerate(tones):
        q = (k+1)/len(tones); top = rough(f.w, seed+k*11, 90)+f.h*(.05+.10*k/len(tones)); low = base-(1-q)*190+rough(f.w, seed+k*11+5, 100); f.over(top, t); f.under(low, t); stalactites(f, 0, f.w, top, seed+k*13, t, long=int(150-60*q), w=34, every=60); r = rng(seed+k)
        for _ in range(int(7-3*q)): x = int(r.integers(f.w)); w = int(r.integers(30, 110)); f.poly([(x-w, f.h), (x-w//3, f.h*.45), (x, f.h*r.uniform(.12, .4)), (x+w//3, f.h*.5), (x+w, f.h)], t) if r.random() < .6 else None
    return f
def wire(p, *pts): return p.line(list(pts), SYN)
def gauge(p, x, y0, y1):
    """height gauge hung over a lane: the Load Cell in its tip feels a body within 24 cells. Wire up at (x, y0-1)"""
    p.rect(x-3, y0, 7, y1-y0-3, MATTE).rect(x-5, y1-5, 11, 3, HAZ).rect(x-1, y1-2, 3, 2, HAZ).rect(x, y0, 1, y1-y0-1, SYN).rect(x, y1-1, 1, 1, 'load-cell'); return p
def eye(p, x, y):
    """ceiling eye set into a roof whose last solid row is y-1: sees a body anywhere below. Wire up at (x, y-3)"""
    p.rect(x-4, y-3, 9, 4, MATTE).rect(x-2, y, 5, 1, HAZ).rect(x, y-3, 1, 1, SYN).rect(x, y-2, 1, 1, 'load-cell').rect(x, y-1, 1, 2, 'glass'); return p
def plate(p, x, y):
    """floor plate flush with row y. Wire on from (x, y+2)"""
    p.rect(x-6, y, 13, 2, HAZ).rect(x, y, 1, 1, 'load-cell').rect(x, y+1, 1, 1, SYN); return p
def tube(p, *pts):
    """a wire inside a steel conduit, for runs in the open"""
    p.line(list(pts), MATTE, 3); return p.line(list(pts), SYN)
def lamp(p, x, y, m=LA, w=9, h=7, top=False):
    """latching lamp; bring the wire to (x+4, y+h+1) below it, or to (x+4, y-2) with top=True"""
    return p.rect(x-1, y-1, w+2, h+2, MATTE).rect(x, y, w, h, m).rect(x+w//2, y-1 if top else y+h, 1, 1, MESH)
def neon(p, x, y, t, m=LA, k=2):
    """letters made of signal lamps, dark until a pulse reaches the mesh line under them; returns the mesh row"""
    n = p.text(x, y, t, m, k); p.rect(x, y+7*k, n-x, 1, MESH); return y+7*k
def shutter(p, x, y, w, h, head=BAND):
    """a hanging curtain w wide and h tall under row y; wire comes in on top at (x+w//2, y-6)"""
    p.rect(x-4, y-6, w+8, 5, head).rect(x, y-1, w, 1, 'shutter-cell').rect(x, y, w, h, 'shutter-slat').rect(x+w//2, y-6, 1, 5, SYN); return p
def burner(p, x, y, d=1): p.rect(x, y, 1, 1, 'glow-plug'); return p
# ---- file format read by godot/scripts/workbench_exemplar_maps.gd
def rects(a):
    """greedy rectangles; big fields first keep the row count low"""
    left = a.astype(np.int32).copy(); out = []; H, W = a.shape
    for y in range(H):
        row = left[y]; xs = np.flatnonzero(row); i = 0
        while i < len(xs):
            x = int(xs[i]); v = int(row[x])
            if not v: i += 1; continue
            e = x
            while e < W and row[e] == v: e += 1
            h = 1
            while y+h < H and (left[y+h, x:e] == v).all(): h += 1
            left[y:y+h, x:e] = 0; out.append([x, y, e-x, h, v]); i = int(np.searchsorted(xs, e))
    return out
def latch(m):
    """a gate toggles on every pulse; one Memory Mesh cell in its wire lets only the first through, so an opened gate stays open"""
    a = m.P.a; head = (a & (65535 if m.version == 2 else 255)) == ID['shutter-cell']; near = np.zeros_like(head)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1): near |= np.roll(head, (dy, dx), (0, 1))
    a[near & (a == ID[SYN])] = ID[MESH]
def write(m, folder):
    latch(m)
    folder = Path(folder); folder.mkdir(parents=True, exist_ok=True)
    if m.version == 2:
        raw = m.P.a.astype('<u4').view(np.uint8).reshape(-1, 4)[:, :3].tobytes()
    else:
        raw = m.P.a.astype('<u2').tobytes()
    planes = {k: rects(p.a) for k, p in (('scripted', m.D), ('effects', m.B), ('background', m.F))}
    for k, r in planes.items(): assert len(r) <= 32768, (m.key, k, len(r))
    d = dict(format='cybersand-exemplar-map', version=m.version, id=m.key, title=m.title, about=m.about, extent=[m.w, m.h], looks=m.version, view=m.view, play=dict(bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest()), actors=m.actors, route=m.route, fog=m.fog, **({'equipment': m.equipment} if getattr(m, 'equipment', None) else {}), parallax=m.par, planes=planes, atmosphere=m.air, lighting=m.lighting, rides=m.rides)
    if getattr(m, 'lights', None): d['lights'] = m.lights
    if getattr(m, 'keep_walls', None): d['keep_walls'] = m.keep_walls
    (folder/f'{m.key}.json').write_text(json.dumps(d, separators=(',', ':'))+'\n', 'utf8', newline='\n'); (folder/f'{m.key}.play').write_bytes(zlib.compress(raw, 9))
    return {k: len(v) for k, v in planes.items()}, (folder/f'{m.key}.json').stat().st_size, (folder/f'{m.key}.play').stat().st_size
def preview(m, path, box=None, k=1):
    """flat palette composite, diagnostic only"""
    from PIL import Image
    out = np.zeros((m.h, m.w, 3), np.uint8)
    for p in (m.F, m.B, m.D, m.P): v = p.a & (65535 if m.version == 2 else 255); q = v > 0; out[q] = RGB[v[q]]
    if box: x, y, w, h = box; out = out[y:y+h, x:x+w]
    Image.fromarray(out).resize((out.shape[1]*k, out.shape[0]*k), 0).save(path)

def wiring(m):
    """follow every sense along its wire: which receivers can it reach? A sense that reaches none, or a receiver nobody reaches, is a drawing fault"""
    a = m.P.a & (65535 if m.version == 2 else 255); go = np.isin(a, [ID[SYN], ID[MESH], ID['delay-cell'], ID['pair-cell']]); see = {ID[k]: k for k in ('load-cell', 'moist-cell', 'thermo-cell')}; act = {ID[k]: k for k in ('shutter-cell', 'glow-plug', 'signal-lamp', 'charge-bank', 'auger-head')}
    from collections import deque
    lab = np.zeros(a.shape, np.int32); n = 0; reach = {}
    for y, x in np.argwhere(go):
        if lab[y, x]: continue
        n += 1; q = deque([(y, x)]); lab[y, x] = n; hit = {}; src = []
        while q:
            j, i = q.popleft()
            for dj in (-1, 0, 1):
                for di in (-1, 0, 1):
                    v, u = j+dj, i+di
                    if not (0 <= v < a.shape[0] and 0 <= u < a.shape[1]): continue
                    if go[v, u] and not lab[v, u]: lab[v, u] = n; q.append((v, u))
                    elif a[v, u] in act: hit[act[a[v, u]]] = hit.get(act[a[v, u]], 0)+1
                    elif a[v, u] in see and (u, v) not in src: src.append((int(u), int(v)))
        reach[n] = (src, hit, (int(x), int(y)))
    bad = [r for r in reach.values() if not r[0] or not r[1]]
    for s_, h, at in reach.values(): print('  wire', 'from', s_, 'to', h, '' if s_ and h else f'<<< LOOSE at {at}')
    return not bad
