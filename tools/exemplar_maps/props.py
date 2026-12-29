"""Second drawing kit: caves, big props and set-pieces for the lit maps. Same rules as art.py: only real materials."""
from art import *
GOLD, URAN, QUARTZ, LUMEN, LANT = 'gold-leaf', 'uranium-glass', 'quartz-crystal', 'lumen-coral', 'lantern-bloom'
RUST, GRATE_, WETROAD, BASALT, OBSID = 'rusted-steel', 'steel-grating', 'wet-asphalt', 'basalt-columns', 'obsidian'
# ---- cave shapes
def gallery(p, x0, x1, floor, height, seed, amp=10, camp=26, slope=0., lip=None):
    """carve a walkable cave: a smooth floor and a rough roof. Returns the floor row for every x in x0..x1"""
    n = x1-x0; f = floor+slope*np.arange(n)+noise(n, 74, seed, amp*.7)+noise(n, 23, seed+1, amp*.16); c = f-height-rough(n, seed+2, camp); f = f.round().astype(int); c = np.minimum(c, f-58).round().astype(int)
    for i in range(n):
        p.a[max(c[i], 0):f[i], x0+i] = 0
        if lip: p.rect(x0+i, f[i], 1, 3, lip)
    return f
def shaft(p, x0, x1, y0, y1, seed):
    """a ragged vertical drop"""
    a, b = noise(max(y1-y0, 1), 41, seed, 9), noise(max(y1-y0, 1), 37, seed+1, 9)
    for j in range(y1-y0): p.rect(x0+a[j], y0+j, x1-x0+b[j]-a[j], 1, 0)
    return p
def pockets(p, seed, n, box, base, r0=10, r1=34):
    """closed bubbles in solid rock, for looks and for diggers"""
    r = rng(seed); x0, y0, w, h = box
    for _ in range(n):
        x, y, q = r.uniform(x0, x0+w), r.uniform(y0, y0+h), r.uniform(r0, r1); k = int(q)+4
        if np.isin(p.a[max(int(y)-k, 0):int(y)+k, max(int(x)-k, 0):int(x)+k], [ID[base]]).all(): p.ell(x, y, q, q*.6, 0)
    return p
def strata(p, y0, y1, seed, old, new, cover=.4, thick=9, step=34):
    """wavy bands of another rock"""
    r = rng(seed); W_ = p.w; k = p.a == ID[old]
    for y in range(y0, y1, step):
        if r.random() > cover*2: continue
        c = y+rough(W_, seed+y, 26); t = thick*(.6+noise(W_, 120, seed+y+1, .4)); yy = np.arange(p.h)[:, None]; p.a[k & (yy >= c) & (yy < c+t)] = ID[new]
    return p
def veins(p, seed, n, box, base, ore, size=7, light=None):
    """ore blobs; some hold a light so the rock itself shines"""
    r = rng(seed); x0, y0, w, h = box
    for _ in range(n):
        x, y = r.uniform(x0, x0+w), r.uniform(y0, y0+h)
        for _ in range(int(r.integers(3, 8))): p.ell(x+r.normal(0, size), y+r.normal(0, size*.7), r.uniform(2, size*.7), r.uniform(1.5, size*.5), ore, only=[base])
        if light and r.random() < .5: p.ell(x, y, 2.2, 2.2, light, only=[base, ore])
    return p
def crystals(d, x, y, n, h, seed, m=QUARTZ, core=CY, up=True):
    """a cluster of shards with a lit heart"""
    r = rng(seed)
    for k in range(n):
        a = (r.uniform(.25, .75) if up else r.uniform(-.75, -.25))*np.pi; q = r.uniform(.5, 1)*h; w = max(2, q*.16); ex, ey = x+q*np.cos(a), y-q*np.sin(a); nx, ny = -np.sin(a)*w, -np.cos(a)*w
        d.poly([(x-nx, y-ny), (x+nx, y+ny), (ex+nx*.6, ey+ny*.6), (ex+(ex-x)*.12, ey+(ey-y)*.12), (ex-nx*.6, ey-ny*.6)], m).line([(round(x), round(y)), (round(x+(ex-x)*.8), round(y+(ey-y)*.8))], core, 1)
    return d
# ---- lights
def floodlamp(d, x, y, m=WH, drop=0):
    """hanging work light"""
    if drop: d.rect(x, y-drop, 1, drop, 'cable-bundle')
    return d.poly([(x-3, y), (x+4, y), (x+8, y+6), (x-7, y+6)], 'steel-plate').rect(x-6, y+6, 13, 2, m)
def string(d, x0, y0, x1, y1, sag, ms=(AM,), every=18):
    n = max(int(abs(x1-x0)/every), 2); cable(d, x0, y0, x1, y1, sag)
    for i in range(1, n): u = i/n; d.rect(round(x0+(x1-x0)*u)-1, round(y0+(y1-y0)*u+sag*4*u*(1-u))+2, 3, 4, ms[i % len(ms)])
    return d
def beacon(d, x, y, m='neon-magenta'): return d.rect(x-3, y-3, 7, 3, 'wrought-iron').rect(x-2, y-8, 5, 5, m).rect(x-3, y-10, 7, 2, 'wrought-iron')
# ---- machines
def gear(d, cx, cy, r_, m=RUST, hub='brass-panel', teeth=None):
    teeth = teeth or max(8, r_//4)
    for k in range(teeth): a = 2*np.pi*k/teeth; q = np.pi/teeth*.5; d.poly([(cx+(r_-2)*np.cos(a-q), cy+(r_-2)*np.sin(a-q)), (cx+(r_+r_*.16+2)*np.cos(a-q*.7), cy+(r_+r_*.16+2)*np.sin(a-q*.7)), (cx+(r_+r_*.16+2)*np.cos(a+q*.7), cy+(r_+r_*.16+2)*np.sin(a+q*.7)), (cx+(r_-2)*np.cos(a+q), cy+(r_-2)*np.sin(a+q))], m)
    d.ell(cx, cy, r_, r_, m).ell(cx, cy, r_*.78, r_*.78, 'wrought-iron')
    for k in range(5): a = 2*np.pi*k/5+.3; d.line([(cx, cy), (round(cx+r_*.8*np.cos(a)), round(cy+r_*.8*np.sin(a)))], m, max(3, r_//8))
    return d.ell(cx, cy, r_*.24, r_*.24, hub).ell(cx, cy, r_*.1, r_*.1, 'wrought-iron')
def turbine(d, x, y, w, h, glow=CY):
    d.rect(x, y-h, w, h, 'steel-plate').rect(x, y-h, w, 4, 'brass-panel').rect(x, y-6, w, 6, 'wrought-iron').ell(x+w//2, y-h//2, h*.36, h*.36, 'wrought-iron').ell(x+w//2, y-h//2, h*.28, h*.28, 'dark-glass')
    for k in range(8): a = k*np.pi/4; d.line([(x+w//2, y-h//2), (round(x+w//2+h*.27*np.cos(a)), round(y-h//2+h*.27*np.sin(a)))], 'aluminium-panel', 2)
    d.ell(x+w//2, y-h//2, 4, 4, glow)
    for k in range(3): d.rect(x+5, y-h+10+k*7, 9, 3, (AM, glow, 'neon-magenta')[k])
    return pipe(d, [(x+w-8, y-h), (x+w-8, y-h-26), (x+w+30, y-h-26)], 'steel-pipe', 7, 'aluminium-panel')
def reactor(d, cx, cy, r_, m=URAN, ring='steel-plate', core='led-white'):
    d.ell(cx, cy, r_*1.28, r_*1.28, 'wrought-iron').ell(cx, cy, r_*1.18, r_*1.18, ring).ell(cx, cy, r_*1.02, r_*1.02, 'wrought-iron').ell(cx, cy, r_*.94, r_*.94, m).ell(cx, cy, r_*.6, r_*.6, 'phosphor-panel').ell(cx, cy, r_*.3, r_*.3, core)
    for k in range(12): a = k*np.pi/6; d.ell(cx+r_*1.1*np.cos(a), cy+r_*1.1*np.sin(a), r_*.06+1, r_*.06+1, 'brass-panel')
    for k in range(6): a = k*np.pi/3+.26; d.line([(round(cx+r_*1.2*np.cos(a)), round(cy+r_*1.2*np.sin(a))), (round(cx+r_*1.7*np.cos(a)), round(cy+r_*1.7*np.sin(a)))], 'copper-pipe', max(6, r_//8))
    return d
def mech(d, x, y, s, m=RUST):
    """a dead walking machine sat on row y"""
    P = lambda pts: [(x+a*s, y-b*s) for a, b in pts]
    d.poly(P([(-.34, .55), (-.4, .95), (-.12, 1.12), (.22, 1.08), (.4, .9), (.34, .5), (.1, .42), (-.2, .44)]), m).poly(P([(-.1, 1.06), (.04, 1.2), (.24, 1.18), (.3, 1.02)]), 'painted-steel').poly(P([(.06, 1.14), (.22, 1.13), (.24, 1.05), (.1, 1.05)]), 'dark-glass')
    for a, b, c, e in ((-.22, .5, -.42, .22), (.2, .48, .46, .26)): d.line([tuple(map(round, P([(a, b)])[0])), tuple(map(round, P([(c, e)])[0]))], 'steel-plate', max(4, int(s*.09))).line([tuple(map(round, P([(c, e)])[0])), tuple(map(round, P([(c+.12, 0.02)])[0]))], m, max(4, int(s*.08)))
    d.line([tuple(map(round, q)) for q in P([(.36, .84), (.7, .7), (.84, .34)])], 'steel-plate', max(4, int(s*.08))).ell(*P([(.84, .3)])[0], s*.07, s*.07, m).line([tuple(map(round, q)) for q in P([(-.38, .86), (-.66, .52), (-.6, .04)])], m, max(4, int(s*.08)))
    d.ell(*P([(-.06, .78)])[0], s*.1, s*.1, 'wrought-iron').ell(*P([(-.06, .78)])[0], s*.055, s*.055, AM); return d
def crane(d, x, y, h, reach, m=OXIDE, drop=40):
    d.rect(x-5, y-h, 10, h, m)
    for k in range(0, h-10, 14): d.line([(x-5, y-k), (x+4, y-k-13)], 'brass-panel', 1)
    s = 1 if reach > 0 else -1; d.rect(min(x-s*26, x+reach), y-h-8, abs(reach)+26, 8, m)
    for k in range(0, abs(reach), 14): d.line([(x+s*k, y-h-1), (x+s*(k+13), y-h-8)], 'brass-panel', 1)
    d.line([(x, y-h-30), (x+reach, y-h-6)], 'cable-bundle', 1).line([(x, y-h-30), (x-s*24, y-h-6)], 'cable-bundle', 1).rect(x-2, y-h-30, 5, 24, m).rect(x-s*26-(8 if s > 0 else 0), y-h, 16, 14, 'wrought-iron'); d.rect(x+reach-s*12, y-h, 1, drop, 'cable-bundle').rect(x+reach-s*12-4, y-h+drop, 9, 6, 'brass-panel'); return beacon(d, x, y-h-30)
def drill(d, x, y, h, w=34):
    """tunnel drill: tower, bit and power pack"""
    d.rect(x, y-h, 5, h, OXIDE).rect(x+w-5, y-h, 5, h, OXIDE); [d.line([(x+4, y-k), (x+w-5, y-k-w)], OXIDE, 2).line([(x+w-5, y-k), (x+4, y-k-w)], OXIDE, 2) for k in range(0, h-w, w)]
    d.rect(x+w//2-5, y-h+10, 10, h-26, 'steel-plate').rect(x+w//2-9, y-h//2, 18, 22, 'painted-steel'); [d.rect(x+w//2-8+k, y-16+k*2, 16-2*k, 2, 'brass-panel') for k in range(8)]; return d.rect(x-4, y-h-6, w+8, 6, HAZ)
def bunker(d, x, y, w, h, seed, name=None, tint=CY):
    """small armoured cabin with lit slits"""
    r = rng(seed); d.rect(x, y-h, w, h, MATTE).rect(x-3, y-h, w+6, 4, EDGE).rect(x, y-4, w, 4, SOOT)
    for k in range(x+8, x+w-14, 20): d.rect(k, y-h+12, 12, 6, tint if r.random() < .7 else 'dark-glass')
    d.rect(x+w//2-8, y-26, 16, 26, 'steel-plate').rect(x+w//2-8, y-8, 16, 4, HAZ); d.rect(x+w-6, y-h-22, 2, 22, 'steel-plate'); beacon(d, x+w-5, y-h-20)
    return sign(d, x+6, y-h-20, name, tint, 1) if name else d
def bundle(d, x0, x1, y, n, seed):
    """a run of mixed pipes under a ceiling"""
    r = rng(seed); q = y
    for _ in range(n): t = int(r.integers(4, 11)); m = ('copper-pipe', 'steel-pipe', 'verdigris-copper', 'brass-panel', RUST)[int(r.integers(5))]; pipe(d, [(x0, q+t//2), (x1, q+t//2)], m, t, 'aluminium-panel', ('bronze', 'wrought-iron')[int(r.integers(2))]); q += t+2
    return d
def debris(d, x0, x1, y, seed, ms=(RUST, 'wrought-iron', 'cobblestone', 'painted-steel')):
    r = rng(seed)
    for x in range(x0, x1, 7):
        if r.random() < .45: yy = y if np.isscalar(y) else int(y[min(x-x0, len(y)-1)]); w, h = int(r.integers(2, 8)), int(r.integers(1, 5)); d.rect(x, yy-h, w, h, ms[int(r.integers(len(ms)))])
    return d
def follow(d, xs, f, x0, fn, **k):
    """place props standing on a gallery floor"""
    for x in xs: fn(d, x, int(f[x-x0]), **k)
    return d
def shelf(p, x, y, w, m=GRATE_, t=4): return p.rect(x, y, w, t, 'steel-plate').rect(x, y, w, 1, 'aluminium-panel')
def billboard(b, x, y, w, h, t, m, k, seed=1):
    b.rect(x-4, y-4, w+8, h+8, 'wrought-iron').rect(x, y, w, h, SOOT); r = rng(seed)
    for j in range(y+2, y+h-2, 3): b.rect(x+2, j, int(r.integers(4, max(w//3, 5))), 1, 'polymer-panel')
    tw = len(t)*6*k; b.text(x+(w-tw)//2, y+(h-7*k)//2, t, m, k); return b.rect(x, y+h-3, w, 2, m).rect(x, y+1, w, 2, m)
# ---- set-pieces on Play. All are set off by a wire that ends at the given cell
def pot(p, x, y, load='gunpowder', w=23, h=11):
    """a charge slung in silk: the plug on top fires it, the sling burns and the rest falls alight. Wire to (x, y-1)"""
    a = x-w//2; p.rect(a-1, y+2, w+2, h+2, 'silk').rect(a, y+2, w, h, load).rect(x-1, y+1, 3, 1, 0).rect(x, y, 1, 1, 'glow-plug').rect(x-3, y, 2, 3, 'wrought-iron').rect(x+2, y, 2, 3, 'wrought-iron').rect(a-1, y+1, 1, 1, 'wrought-iron').rect(a+w, y+1, 1, 1, 'wrought-iron'); return p
def chase(p, xs, y, load='gunpowder', w=23, h=11):
    """charges on one wire at row y: they go one after another as the pulse runs along"""
    wire(p, (xs[0], y), (xs[-1], y)); [p.rect(x, y+1, 1, 7, SYN) and pot(p, x, y+8, load, w, h) for x in xs]; return p
def hopper(p, x, y, w, h, load, mouth=10, shell=SOOT):
    """a tank over the lane, top at row y; opens on a pulse. Wire to (x+w//2, y-7)"""
    c = x+w//2; p.rect(x-6, y-6, w+12, h+12, shell).rect(x, y, w, h, load).rect(c-mouth//2, y, mouth, 1, 'shutter-cell').rect(c-mouth//2, y+1, mouth, h+5, 'shutter-slat').rect(c, y-6, 1, 6, SYN); return c, y-7
def dump(p, x, y, w, h, load, shell=SOOT):
    """a tank whose whole glass floor lets go at once. Not for anything hot. Wire to (x-2, y-7)"""
    p.rect(x-7, y-6, w+14, h+6, shell).rect(x, y, w, h, load).rect(x-7, y+h, 7, 4, shell).rect(x+w, y+h, 7, 4, shell).rect(x, y+h, w, 2, 'shatter-panel').rect(x-2, y-6, 1, h+6, SYN).rect(x-1, y+h, 1, 1, 'glow-plug'); return x-2, y-7
def cage(p, x, y, w, h, gas='fuel-gas', frame='wrought-iron'):
    """glass box of gas or liquid: any heat on the glass lets it all go"""
    p.rect(x-2, y-2, w+4, h+4, 'shatter-panel').rect(x, y, w, h, gas); return p.rect(x-4, y-5, w+8, 3, frame)
def rockets(p, x, y, ms=(CY, MG, AM)):
    """firework rack: each rocket sits on neon and trails it. Bring the wire to (x-1, y)"""
    p.rect(x-1, y+1, 1, 1, 'glow-plug').rect(x-1, y+3, 9*len(ms)+4, 2, MATTE).rect(x, y+2, 9*len(ms)+2, 1, 'quick-match').rect(x, y+1, 1, 1, 0)
    for k, m in enumerate(ms): p.rect(x+4+9*k, y+1, 1, 1, 'rocket').rect(x+3+9*k, y+1, 1, 1, m).rect(x+5+9*k, y+1, 1, 1, m)
    return p
def curtain(p, x, y, h, m='magnesium-plate', w=4):
    """a burning wall: magnesium goes white and fast, thermite turns to lava. Wire to (x-2, y)"""
    p.rect(x, y, w, h, m).rect(x-2, y+1, 1, 1, 'glow-plug').rect(x-1, y+1, 1, 1, 0); return p
def mine(p, x, y, away, load='gunpowder', w=34):
    """a slotted grate full of powder, set off by a floor plate a little further along: it goes up at your tail. away: cells from plate to grate, signed"""
    d = 1 if away > 0 else -1; a = x+away-w//2; e = a-1 if d > 0 else a+w; plate(p, x, y); p.rect(a-2, y, w+4, 11, 'firebrick').rect(a, y+2, w, 7, load); [p.rect(q, y, 3, 2, GRATE_).rect(q+3, y, 2, 2, 0) for q in range(a, a+w-4, 5)]
    p.rect(e, y+5, 1, 1, 'glow-plug'); wire(p, (x, y+2), (x, y+5), (e-d, y+5)); return p
