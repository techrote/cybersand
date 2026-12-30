"""What grows in the Grow Ladder. Drawn on D, B or F, where nothing lives and nothing spreads; trunks that carry go on Play.
Each kind has its own outline: a canopy, a frond, a blade, a pad, a strand, a cap. None is a recoloured copy of another."""
from ship import *

OAK = ['charred-timber', 'oak-timber@oak-bark', 'oak-log@oak-coppice', 'oak-log@oak-coppice', 'pitch-pine@pine-pitch']          # all of it bears load: living flora never does
GREY = ['charred-timber', 'spire-tree', 'weeping-willow', 'driftwood', 'birch-log']
LEAF = ['moss-wall@moss-deep', 'moss-wall@moss-canopy', 'hanging-epiphyte', 'branch-vine', 'climbing-vine', 'plant']
LUSH = ['moss-wall@moss-canopy', 'bloom-climber', 'fern-bracken', 'meadow-grass', 'shore-creeper']
WET = ['moss-wall@moss-canopy', 'nutrient-vein', 'giant-kelp', 'desalt-reed', 'floating-fern']
SILVER = ['steel-plate@steel-matte', 'reinforced-concrete@concrete-seam', 'salt-fan', 'silk-pod', 'salt-bladder', 'puffball-colony']
DEAD = ['charred-timber', 'peat-block', 'spent-loam', 'thatch', 'straw-bale']
LILAC = ['smoke-eye', 'memory-mesh', 'myco-network', 'mycelium', 'smoke-baffle']


def blob(d, cx, cy, rx, ry, m):
    """a leaf cluster cut in steps of three cells, two when it is small"""
    k = 3 if ry > 4.5 else 2; y0 = int(cy-ry)//k*k
    for j in range(int(2*ry/k)+2):
        v = (y0+k*(j+.5)-cy)/max(ry, 1)
        if abs(v) < 1: w = rx*np.sqrt(1-v*v); x = int(cx-w)//k*k; d.rect(x, y0+k*j, max(k, int(2*w)//k*k), k, m)
    return d
def clumps(d, cx, cy, rx, ry, seed, tones=LEAF, n=None, s=9, only=None):
    """a leaf mass: dark clumps first, lighter ones up and to the left, so it has a lit side and holes"""
    r = rng(seed); s = min(max(s, 5), max(4, min(rx, ry)*.62)); n = max(5, int(rx*ry/(s*s)*1.5)); pts = []
    while len(pts) < n:
        x, y = r.uniform(-1, 1, 2)
        if x*x+y*y < 1: pts.append((x, y))
    for k, (lo, hi, dx, dy, f) in enumerate(((0, 2, 0, 0, 1.3), (2, len(tones), -3, -3, .85))):
        for x, y in pts:
            if k and x+y > .75: continue
            q = s*r.uniform(.95, 1.5)*f; m = tones[min(len(tones)-1, int(r.integers(lo, max(lo+1, min(hi, len(tones))))))]; blob(d, cx+x*rx+dx, cy+y*ry+dy, q*1.15, q*.8, m)
    return d
def limb(p, pts, w0, w1, ramp=OAK):
    """a tapering bough"""
    q = bend(pts, 14); n = len(q)-1
    for i, (a, b) in enumerate(zip(q, q[1:])): t = w0+(w1-w0)*i/n; tube(p, [a, b], max(1.5, t), ramp if t > 9 else ramp[1:4] if t > 5 else ramp[2:4] if t > 3 else ramp[2:3])
    return p
def gnarl(p, x, y, h, seed, w=12, ramp=OAK, spread=1., reach=3, roots=True):
    """a twisted trunk on row y. Returns the ends of its boughs, where leaves go"""
    r = rng(seed); tips = []
    if roots: [limb(p, [(x+s*w*.2, y-h*.16), (x+s*w*.8, y-3), (x+s*w*q, y+1)], w*.5, 2, ramp) for s, q in ((-1, 1.7), (1, 1.5), (-1, 1.0), (1, 2.1))]
    mid = (x+r.uniform(-.12, .12)*h, y-h*.32); top = (x+r.uniform(-.10, .14)*h, y-h*.58); limb(p, [(x, y), mid, top], w, w*.66, ramp)
    def grow(a, ang, n, t, k):
        b = (a[0]+n*np.cos(ang), a[1]-n*np.sin(ang)); c = (a[0]+(b[0]-a[0])*.5+r.uniform(-4, 4), a[1]+(b[1]-a[1])*.5+r.uniform(-5, 2)); limb(p, [a, c, b], t, t*.6, ramp); tips.append(b)
        if k: [grow(b, ang+s*r.uniform(.35, .85), n*r.uniform(.55, .8), t*.6, k-1) for s in (-1, 1)]
    for ang in ((2.55, 1.75, .95, .35) if spread > .8 else (2.1, 1.5, .9)): grow(top if ang not in (2.55, .35) else mid, ang+r.uniform(-.12, .12), h*.30*spread, w*.55, reach-2)
    return tips
def vine(d, x, y, n, seed, tones=LEAF, bloom=None, every=5, sway=.35):
    """one hanging strand"""
    r = rng(seed); q = x; k = 0
    while k < n:
        step = int(r.integers(6, 12)); d.rect(q, y+k, 1, step+1, tones[1]); q += int(r.integers(-1, 2)) if r.random() < sway*2 else 0
        s = 1 if r.random() < .5 else -1; m = tones[int(r.integers(2, len(tones)))]; d.rect(q+(1 if s > 0 else -3), y+k+1, 3, 2, m); (d.rect(q+s*2, y+k+3, 2, 1, tones[-1]) if r.random() < .5 else None)
        if bloom and r.random() < .30: d.rect(q-1, y+k+2, 3, 2, bloom)
        k += step
    return d
def curtain(d, x0, x1, y, seed, long=40, every=9, tones=LEAF, bloom=None):
    r = rng(seed); x = x0
    while x < x1: vine(d, x, y, int(r.uniform(.25, 1)**1.4*long), seed+x, tones, bloom); x += int(r.integers(max(3, int(every*.7)), every*2+2))
    return d
def drape(d, x0, x1, y, seed, long=40, tones=LEAF, tip=None, step=5, wave=26):
    """a whole hanging of foliage: full at the top, uneven along its foot, one or two loose strands"""
    r = rng(seed); n = noise(max(8, x1-x0+8), wave, seed)*.5+.5
    for x in range(x0, x1, step):
        k = max(5, int(long*(.25+.75*n[x-x0])*r.uniform(.75, 1.1))); a = int(k*r.uniform(.25, .5)); b = int(k*r.uniform(.6, .85)); d.rect(x, y, step, a, tones[1+int(r.integers(2))]).rect(x, y+a, step, b-a, tones[2+int(r.integers(max(1, len(tones)-3)))]).rect(x+int(r.integers(0, 2)), y+b, step-1, k-b, tip[int(r.integers(len(tip)))] if tip else tones[-1-int(r.integers(2))])
        if r.random() < .16: d.rect(x+1, y+k, 1, int(k*r.uniform(.2, .6)), tones[1]).rect(x, y+k+int(k*.2), 3, 2, (tip or tones)[-1])
    return d
def reeds(d, x0, x1, y, h, seed, tones=('fern-bracken', 'meadow-grass', 'reed-knot', 'marsh-reed'), head=None, gap=3):
    """blades from row y: tall in the middle of the clump, leaning out at its edges"""
    r = rng(seed); w = max(1, x1-x0)
    for x in np.arange(x0, x1, gap):
        u = (x-x0)/w*2-1; n = int(h*(1-.35*u*u)*r.uniform(.62, 1)); lean = u*n*.16+r.uniform(-.08, .08)*n; m = tones[int(r.integers(len(tones)))]; k = max(1, abs(round(lean))); s = 1 if lean > 0 else -1; q = n/(k+1)
        for j in range(k+1): a = int(y-n+j*q); d.rect(x+s*(k-j), a, 1, int(q)+1, m)
        if head and r.random() < .55: d.rect(x+s*k, y-n-5, 2, 7, head).rect(x+s*k, y-n-7, 1, 2, head)
    return d
def tufts(d, x0, x1, y, seed, tones=('bloom-climber', 'meadow-grass', 'shore-creeper'), h=6, gap=6):
    """low crop: one rosette every few cells"""
    r = rng(seed)
    for x in range(x0, x1-3, gap): n = int(r.integers(max(2, h-3), h+1)); m = tones[int(r.integers(len(tones)))]; d.rect(x+1, y-n, 2, n, tones[0]).rect(x-1, y-n+1, 3, 2, m).rect(x+2, y-n+2, 3, 2, m).rect(x+1, y-n-1, 2, 2, tones[-1])
    return d
def fronds(p, x, y, r_, seed, tones=('giant-kelp', 'glazed-lining', 'tide-kelp', 'floating-fern'), n=11, droop=.75, a0=-.25, a1=np.pi+.25, leaf=.20):
    """a crown of long feathered leaves"""
    r = rng(seed)
    for i, a in enumerate(np.linspace(a0, a1, n)):
        L = r_*r.uniform(.82, 1.05); pts = [(x+L*t*np.cos(a), y-L*t*np.sin(a)*(1-.25*t)+droop*L*t*t*(.55+.45*abs(np.cos(a)))) for t in np.linspace(0, 1, 15)]; m, hi = tones[1+i % 2], tones[-1]
        for j in range(1, 15, 1 if r_ > 90 else 2):
            (ax, ay), (bx, by) = pts[j-1], pts[j]; t = j/14; q = leaf*L*np.sin(np.pi*min(1, t*.86+.10)); ux, uy = bx-ax, by-ay; k = np.hypot(ux, uy); ux, uy = ux/k, uy/k
            for s in (-1, 1): p.line([(bx, by), (bx+q*(ux*.45-s*uy*.75), by+q*(uy*.45+s*ux*.75)+q*.25)], m if s > 0 else hi, 2)
        p.line(pts, tones[0], 2)
    return p
def lilies(d, x0, x1, y, seed, blooms=('tower-fungus', 'puffball-colony'), pad=('water-lily', 'plant', 'meadow-grass')):
    """pads lying on water whose surface is row y"""
    r = rng(seed); x = x0+2
    while x < x1-10:
        w = int(r.integers(8, 17)); d.rect(x, y-1, w, 1, pad[int(r.integers(len(pad)))]).rect(x+1, y, w-2, 1, 'moss-wall@moss-canopy')
        if r.random() < .5: c = x+w//2; m = blooms[int(r.integers(len(blooms)))]; d.rect(c-3, y-4, 2, 3, m).rect(c+2, y-4, 2, 3, m).rect(c-1, y-6, 3, 5, m).rect(c, y-4, 1, 2, 'sulfur-block')
        x += w+int(r.integers(1, 8))
    return d
def orchid(d, x, y, h, m, seed, eye='fan-coral'):
    r = rng(seed); [d.line([(x, y), (x+s*7, y-6), (x+s*13, y-3)], 'climbing-vine', 2) for s in (-1, 1)]
    for s in (-1, 1, .3):
        pts = [(x+s*h*.42*t*t, y-h*(1.25*t-.35*t*t)) for t in np.linspace(0, 1, 9)]; d.line(pts, 'fern-bracken', 1)
        for (px, py), q in zip(pts[3:], (3, 4, 4, 4, 3, 2)): px += r.integers(-2, 3); d.rect(px-q+1, py-1, 2*q-1, 3, m).rect(px-1, py-q+1, 3, 2*q-1, m).rect(px, py, 1, 1, eye)
    return d
def bush(d, x, y, w, h, seed, tones=LUSH, bloom=None, n=None):
    clumps(d, x+w/2, y-h*.52, w/2, h*.5, seed, tones, n, 8); r = rng(seed+1)
    if bloom: [d.rect(x+int(r.uniform(.1, .9)*w), y-int(r.uniform(.2, .95)*h), 3, 2, bloom) for _ in range(max(3, w*h//140))]
    return d
def spikes(d, x, y, r_, seed, tones=('silk-pod', 'salt-fan', 'puffball-colony'), n=13):
    """an agave: stiff blades from one point"""
    for i, a in enumerate(np.linspace(.12, np.pi-.12, n)): L = r_*(1 if i % 2 else .78); d.poly([(x-2, y), (x+2, y), (x+L*np.cos(a), y-L*np.sin(a))], tones[i % len(tones)]).line([(x, y), (x+L*np.cos(a), y-L*np.sin(a))], tones[-1], 1)
    return d
def cactus(d, x, y, h, w=11, arms=1, bloom='fan-coral', ramp=('moss-wall@moss-canopy', 'fern-bracken', 'climbing-vine', 'reed-knot')):
    ramp = list(ramp); cylinder(d, x-w//2, y, w, h, ramp, top=w//2); [d.rect(x-w//2+2+k*3, y-h+w//2, 1, h-w//2, ramp[0]) for k in range((w-2)//3)]
    for i in range(arms): s = 1 if i % 2 else -1; k = y-h*(.42+.2*i); tube(d, [(x+s*w*.4, k), (x+s*(w+3), k), (x+s*(w+3), k-h*.30)], max(5, w-4), ramp, 6)
    return d.rect(x-3, y-h-3, 7, 4, bloom).rect(x-1, y-h-4, 3, 2, 'sulfur-block') if bloom else d
def barrel(d, x, y, r_, bloom=None):
    ball(d, x, y-r_*.85, r_, r_*.9, ['moss-wall@moss-canopy', 'fern-bracken', 'climbing-vine', 'reed-knot', 'ash-fern']); [d.rect(x-r_+3+k*4, y-r_*1.4, 1, r_*1.2, 'moss-wall@moss-dry') for k in range(max(1, (2*r_-4)//4))]; return d.rect(x-3, y-2*r_*.9-1, 7, 3, bloom) if bloom else d
def cap(d, x, y, h, r_, tones=('spire-tree', 'driftwood', 'puffball-colony', 'gypsum-board'), stem=('driftwood', 'cast-wax'), gill=None, lean=0, flat=.62):
    """a mushroom standing on row y"""
    t = max(3, int(r_*.28)); d.line([(x, y), (x+lean*.5, y-h*.5), (x+lean, y-h)], stem[0], t).line([(x-1, y), (x+lean*.5-1, y-h*.5), (x+lean-1, y-h)], stem[1], max(1, t//2)); cx, cy = x+lean, y-h; k = max(3, int(r_*flat))
    for j in range(k): w = r_*np.sqrt(1-(1-(j+.5)/k)**2); m = tones[min(len(tones)-1, int((1-j/k)*len(tones)))]; d.rect(cx-w, cy-k+j, 2*w, 1, m); d.rect(cx+w*.45, cy-k+j, w*.55, 1, tones[max(0, tones.index(m)-1)])
    if gill: d.rect(cx-r_+2, cy, 2*r_-4, 2, gill); [d.rect(cx-r_+4+q, cy+1, 1, 2, tones[0]) for q in range(0, int(2*r_-7), 3)]
    return d
def antler(d, x, y, h, seed, m='fan-coral', hi='shelf-fungus', t=6, n=5):
    """a branching fungus, forked like a horn"""
    r = rng(seed)
    def grow(a, ang, L, w, k):
        b = (a[0]+L*np.cos(ang), a[1]-L*np.sin(ang)); d.line([a, b], m, max(1, round(w))); (d.line([(a[0]-w*.3, a[1]), (b[0]-w*.3, b[1])], hi, 1) if w > 2 else None)
        if k: [grow(b, ang+s*r.uniform(.22, .58), L*r.uniform(.66, .86), w*.68, k-1) for s in (-1, 1)]
        else: d.rect(b[0]-1, b[1]-2, 3, 3, hi)
    for i in range(n): grow((x+(i-n/2)*t*.8, y), np.pi/2+(n/2-i-.5)*.36, h*(.34 if h > 70 else .40), t, 3 if h > 70 else 2)
    return d
def pitcher(d, x, y, h, lean=0, seed=1):
    """a pitcher plant: veined trap, red lip and lid"""
    w = h*.30; pts = [(x-w*.25, y), (x-w*.62+lean*.5, y-h*.45), (x-w*.8+lean, y-h*.8), (x+w*.8+lean, y-h*.8), (x+w*.62+lean*.5, y-h*.45), (x+w*.25, y)]; d.poly(pts, 'shore-creeper').poly([pts[2], (x-w*.2+lean, y-h*.8), (x-w*.1+lean*.5, y-h*.3), pts[1]], 'meadow-grass'); r = rng(seed)
    for k in range(5): q = x+lean+(k-2)*w*.3; d.line([(q, y-h*.78), (x+lean*.5+(k-2)*w*.18, y-h*.4), (x, y-h*.12)], 'ember-bloom', 1)
    d.ell(x+lean, y-h*.8, w*.95, h*.07, 'fan-coral').ell(x+lean, y-h*.8, w*.7, h*.035, 'charred-timber'); d.poly([(x+lean-w*.9, y-h*.84), (x+lean-w*.1, y-h*1.06), (x+lean+w*1.1, y-h*.98), (x+lean+w*.4, y-h*.88)], 'meadow-grass').line([(x+lean+w*.7, y-h*.82), (x+lean+w*.8, y-h*.95)], 'fern-bracken', 2); return d
def crop(d, x0, x1, y, h, seed, fruits=('fan-coral', 'shelf-fungus', 'quick-match', 'climbing-vine'), every=13):
    """fruiting vines let down on strings from row y"""
    r = rng(seed)
    for x in range(x0, x1, every):
        n = int(h*r.uniform(.72, 1)); d.rect(x, y, 1, n, 'thatch'); clumps(d, x, y+n*.52, every*.62, n*.46, seed+x, LUSH, 9, 7)
        for _ in range(int(n/7)): fx, fy = x+int(r.integers(-6, 6)), y+int(r.uniform(.2, 1)*n); m = fruits[int(r.integers(len(fruits)))]; d.rect(fx, fy, 3, 4, m).rect(fx, fy, 1, 1, 'gypsum-board')
    return d
def wisteria(d, tips, seed, long=34):
    """racemes under the leaves: each a tapering column, dark within"""
    r = rng(seed)
    for x, y in tips:
        for _ in range(4):
            q = int(x+r.uniform(-16, 16)); n = int(long*r.uniform(.5, 1)); w = int(r.integers(4, 7)); top = int(y+r.uniform(-3, 8))
            for j in range(0, n, 6): k = max(1, round(w*(1-j/n)**.7)); d.rect(q-k//2, top+j, k, 6, LILAC[2+(j//6+q) % 3])
    return d
def fall(d, x, y, w, h, seed, foam=True):
    """water coming down in front of the wall behind it"""
    r = rng(seed); d.rect(x, y, w, h, 'water')
    for q in range(x, x+w):
        k = 0
        while k < h: n = int(r.integers(9, 28)); m = (None, 'frosted-glass', 'silk', None, None, 'living-lattice')[int(r.integers(6))]; (d.rect(q, y+k, 1, min(n, h-k), m) if m else None); k += n
    if foam: [d.rect(x-3+int(r.integers(w+4)), y+h-int(r.integers(1, 5)), int(r.integers(2, 5)), 1, ('silk', 'puffball-colony')[int(r.integers(2))]) for _ in range(w//2+4)]
    return d
def trays(m, x, y, w, rows, pitch, seed, crops=None, lamp=WHITE, d=None):
    """a rack of growing trays standing on row y, each under a lamp of its own"""
    d = d or m.D; r = rng(seed); crops = crops or [('bloom-climber', 'meadow-grass', 'shore-creeper'), ('fern-bracken', 'climbing-vine', 'plant'), ('moss-wall@moss-canopy', 'mycelium', 'myco-network')]
    [d.rect(q, y-rows*pitch-3, 2, rows*pitch+3, 'zinc-sheet') for q in (x, x+w-2)]
    for i in range(rows): f = y-4-i*pitch; d.rect(x, f, w, 3, 'zinc-sheet').rect(x+1, f, w-2, 1, 'rich-loam@loam-black').rect(x+4, f-pitch+5, w-8, 1, lamp); tufts(d, x+4, x+w-3, f, seed+i, crops[int(r.integers(len(crops)))], min(8, pitch-9), 6)
    return m
def pot(d, x, y, s=14, ramp=('raw-clay', 'tempering-clay', 'copper')):
    ball(d, x, y-s*.55, s*.5, s*.58, ['red-brick@brick-soaked', *ramp]); return d.rect(x-s*.3, y-s*1.12, s*.6, 3, ramp[1]).rect(x-s*.3, y-s*1.12, s*.6, 1, ramp[2]).rect(x-s*.32, y-s*.5, s*.64, 1, 'red-brick@brick-soaked')
def bed(m, x0, x1, y, h=9, soil='rich-loam@loam-black', kerb='reinforced-concrete@concrete-seep'):
    """a planted trough on a deck: kerb and soil on Play, inert"""
    m.P.rect(x0, y-h, x1-x0, h, kerb).rect(x0+3, y-h, x1-x0-6, h-3, soil).rect(x0, y-h, 3, 1, LIP).rect(x1-3, y-h, 3, 1, LIP); return m
def rootring(d, cx, cy, rx, ry, seed, n=4, ramp=OAK, spill=16):
    """an opening woven round with roots"""
    r = rng(seed)
    for k in range(n):
        o = r.uniform(-spill*.3, spill); a = r.uniform(.0, .5); pts = [(cx+(rx+o+4*np.sin(t*5+k))*np.cos(t), cy+(ry+o*.8+4*np.cos(t*4+k))*np.sin(t)) for t in np.linspace(np.pi*(.92+a*.2), np.pi*(2.08-a*.2), 26)]
        d.line(pts, ramp[1+k % 3], int(r.integers(5, 10)))
    return d
def roots(d, x0, x1, y0, y1, seed, n=9, ramp=OAK):
    """stilt roots from a crown at y0 to the floor at y1"""
    r = rng(seed); c = (x0+x1)/2
    for k in range(n): u = (k+.5)/n; x = x0+(x1-x0)*u; limb(d, [(c+(x-c)*.30, y0), (c+(x-c)*.75+r.uniform(-5, 5), y0+(y1-y0)*r.uniform(.3, .55)), (x, y1)], r.uniform(3, 6), 2, ramp)
    return d
def moss(m, x0, x1, y, seed, cover=.5, hang=14, tones=('moss-wall@moss-deep', 'moss-wall@moss-canopy', 'moss-wall')):
    """moss on the lip of a deck and a fringe under its edge"""
    r = rng(seed); x = x0
    while x < x1:
        w = int(r.integers(8, 34))
        if r.random() < cover: m.D.rect(x, y-2, min(w, x1-x), 2, tones[int(r.integers(len(tones)))])
        x += w
    r = rng(seed+3); x = x0
    while x < x1-12:                                    # drapes in patches, with bare plate between them
        w = int(r.integers(16, 60)); (drape(m.D, x, min(x+w, x1), y+11, seed+x, hang, LEAF if r.random() < .6 else LUSH) if r.random() < cover*1.1 else None); x += w+int(r.integers(6, 40))
    return m
