"""The ship the three Salt Choir districts share: decks, hatches, lifts, pipes, tubes and the fittings of its rooms.

Coordinates are cells. A thing that stands takes its floor row (the first solid row below it); a thing that hangs takes the row
it hangs from. P is Play, D the dressing exactly on the Play grid, B the rooms behind, F the hull far behind. What carries is on P.
Only D and P give off light, and only within about 90 cells, so each room is lit by its own tubes. Nothing here writes a letter."""
import sys
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'exemplar_maps')]
from art import ID, MAT, REPO, Map, Plane, np, rng, noise, rough, write, rects

# ---- what the ship is made of. Ramps run from shadow to highlight; each was chosen from the lit sheet, not from its flat colour
STEEL = ['steel-plate@steel-matte', 'reinforced-concrete@concrete-seam', 'bloom-steel', 'zinc-sheet', 'steel-plate@steel-pale', 'aluminium-panel@aluminium-sheet']
DARK = ['reinforced-concrete@concrete-soot', 'steel-plate@steel-matte', 'reinforced-concrete@concrete-seam', 'bloom-steel', 'lead-sheet']
COPPER = ['red-brick@brick-soaked', 'giant-redwood', 'copper-pipe@copper-run', 'copper', 'cable-core']
BRASS = ['walnut-panel', 'brass-panel@brass-rivet', 'bronze', 'brass-panel@brass-spun', 'gold-leaf']
PALE = ['bloom-steel', 'zinc-sheet', 'aluminium-panel@aluminium-sheet', 'enamel-steel@enamel-cream', 'gypsum-board']
RUST = ['red-brick@brick-soaked', 'steel-plate@steel-burnt', 'rusted-steel', 'copper']
GLOW = ['moss-wall@moss-deep', 'toxic-sludge', 'acid', 'acid', 'acid']
VESSEL = ['steel-plate@steel-matte', 'reinforced-concrete@concrete-seam', 'bloom-steel', 'lead-sheet', 'zinc-sheet']
BLACK = ['reinforced-concrete@concrete-soot', 'reinforced-concrete@concrete-soot', 'steel-plate@steel-matte', 'steel-plate@steel-grease']
INK, SOOT, SEAM = 'steel-plate@steel-matte', 'reinforced-concrete@concrete-soot', 'reinforced-concrete@concrete-seam'
WELD, RIVET, SCORED, LIP, SHEET = 'steel-plate@steel-welded', 'steel-plate@steel-corner', 'bloom-steel', 'steel-plate@steel-pale', 'aluminium-panel@aluminium-sheet'
TILE, CREAM, BONE = 'ceramic-tile@tile-lab', 'enamel-steel@enamel-cream', 'painted-steel@paint-bone'
YEL, HAZ, OXIDE, SIGNAL = 'gold-leaf', 'painted-steel@paint-hazard', 'painted-steel@paint-oxide', 'painted-steel@paint-signal'
WHITE, AMBER, CYAN, GREEN = 'led-white', 'neon-amber', 'neon-cyan', 'uranium-glass'
CHAMBER = 'steel-plate@steel-teal'
CLEAR, SMOKED = 'chemical-glass@glass-lab', 'dark-glass@glass-rimmed'
LIGHT = np.array([-.46, -.60, .655])


def pick(p, ramp, k):
    """paint values for a brightness field k in 0..1"""
    v = np.array([p.ids[m] for m in ramp]); return v[np.clip((k*len(ramp)).astype(int), 0, len(ramp)-1)]


def lay(p, x0, y0, value, on):
    """stamp an array at (x0, y0) where on is set, clipped to the canvas"""
    h, w = on.shape; ax, ay = max(-x0, 0), max(-y0, 0); bx, by = min(w, p.w-x0), min(h, p.h-y0)
    if bx <= ax or by <= ay: return
    view = p.a[y0+ay:y0+by, x0+ax:x0+bx]; q = on[ay:by, ax:bx]; view[q] = np.broadcast_to(value, on.shape)[ay:by, ax:bx][q]


def bend(pts, r):
    """round the corners of a polyline"""
    pts = [np.array(q, float) for q in pts]; out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, v = a-b, c-b; lu, lv = np.hypot(*u), np.hypot(*v); k = min(r, lu/2, lv/2)
        p0, p1 = b+u/lu*k, b+v/lv*k
        out += [(1-t)**2*p0+2*t*(1-t)*b+t*t*p1 for t in np.linspace(0, 1, 9)]
    return out+[pts[-1]]


def tube(p, pts, w, ramp=STEEL, r=None, collar=0, ring=None, parts=(), clip=None):
    """a round pipe along pts, lit from the upper left. collar: cells between flanges. parts: (from, to, ramp) along its length"""
    q = bend(pts, w*1.1 if r is None else r); x0, y0 = (int(min(a[i] for a in q)-w) for i in (0, 1)); x1, y1 = (int(max(a[i] for a in q)+w)+2 for i in (0, 1))
    yy, xx = np.mgrid[y0:y1, x0:x1]+.5; best = np.full(xx.shape, 1e9); side = np.zeros(xx.shape); nx, ny, run = np.zeros(xx.shape), np.zeros(xx.shape), np.zeros(xx.shape); s = 0.
    for a, b in zip(q, q[1:]):
        d = b-a; n = np.hypot(*d)
        if n < 1e-6: continue
        d /= n; f = np.clip((xx-a[0])*d[0]+(yy-a[1])*d[1], 0, n); ex, ey = xx-a[0]-f*d[0], yy-a[1]-f*d[1]; e = np.hypot(ex, ey); k = e < best
        best[k] = e[k]; side[k] = (-(xx-a[0])*d[1]+(yy-a[1])*d[0])[k]; nx[k], ny[k], run[k] = -d[1], d[0], (s+f)[k]; s += n
    ends = [(q[0], q[1]-q[0]), (q[-1], q[-2]-q[-1])]; on = best <= w/2                      # flat ends
    for a, d in ends: on &= ((xx-a[0])*d[0]+(yy-a[1])*d[1]) >= -.5
    def shade(half): t = np.clip(side/half, -1, 1); k = np.clip(t*(nx*LIGHT[0]+ny*LIGHT[1])+np.sqrt(1-t*t)*LIGHT[2], 0, 1); return np.repeat(k[::2], 2, 0)[:len(k)]
    if clip is not None: on &= clip(xx, yy)
    lay(p, x0, y0, pick(p, ramp, shade(w/2)*1.02), on)
    for a, b, m in parts: lay(p, x0, y0, pick(p, m, shade(w/2)), on & (run >= a) & (run < b))
    if collar:
        near = best <= w/2+max(1, w//9); z = (run+collar*.5) % collar
        for a, d in ends: near &= ((xx-a[0])*d[0]+(yy-a[1])*d[1]) >= -.5
        if clip is not None: near &= clip(xx, yy)
        t = max(3, w//5); lay(p, x0, y0, pick(p, ring or ramp, np.clip(shade(w/2+2)*1.1+.06, 0, .99)), near & (z < t)); lay(p, x0, y0, p.ids[INK], near & (z >= t) & (z < t+1))
    return p


def cylinder(p, x, y, w, h, ramp=STEEL, top=0, foot=0, bands=(), gauge=None):
    """an upright vessel standing on row y; top and foot are the heights of its rounded ends"""
    yy, xx = np.mgrid[0:h, 0:w]+.5; t = (xx-w/2)/(w/2); v = np.zeros(yy.shape); on = np.ones(yy.shape, bool)
    if top: k = yy < top; v[k] = -((top-yy)/top)[k]
    if foot: k = yy > h-foot; v[k] = ((yy-h+foot)/foot)[k]
    on &= t*t+v*v <= 1; z = np.sqrt(np.clip(1-t*t-v*v, 0, 1)); k = np.clip(t*LIGHT[0]*1.25+v*LIGHT[1]+z*LIGHT[2], 0, 1); k = np.repeat(k[::3], 3, 0)[:h]; lay(p, int(x), int(y-h), pick(p, ramp, k), on)
    for b in bands: j = int(h*b); g = on & (yy > j) & (yy < j+3); lay(p, int(x), int(y-h), pick(p, ramp, np.clip(k+.22, 0, .99)), g); lay(p, int(x), int(y-h), p.ids[INK], on & (yy > j+3) & (yy < j+4))
    if gauge: gx, gy, gw, gh, m = gauge; p.rect(x+gx-1, y-h+gy-1, gw+2, gh+2, INK).rect(x+gx, y-h+gy, gw, gh, m)
    return p


def ball(p, cx, cy, rx, ry, ramp=STEEL, cut=None):
    yy, xx = np.mgrid[int(cy-ry)-1:int(cy+ry)+2, int(cx-rx)-1:int(cx+rx)+2]+.5; t, v = (xx-cx)/rx, (yy-cy)/ry; r2 = t*t+v*v; on = r2 <= 1
    if cut is not None: on &= cut(xx, yy)
    k = np.clip(t*LIGHT[0]+v*LIGHT[1]+np.sqrt(np.clip(1-r2, 0, 1))*LIGHT[2], 0, 1); k = np.repeat(k[::2], 2, 0)[:len(k)]; lay(p, int(cx-rx)-1, int(cy-ry)-1, pick(p, ramp, k), on); return p


def octagon(x, y, w, h, c): return [(x+c, y), (x+w-c, y), (x+w, y+c), (x+w, y+h-c), (x+w-c, y+h), (x+c, y+h), (x, y+h-c), (x, y+c)]


def bezel(p, x, y, w, h, c, t, ramp=STEEL, fill=None):
    """a mitred frame round an eight-sided opening: every face takes the light its own way"""
    yy, xx = np.mgrid[0:h, 0:w]+.5; s = np.stack([xx, yy, w-xx, h-yy, (xx+yy-c)/2**.5, (w-xx+yy-c)/2**.5, (w-xx+h-yy-c)/2**.5, (xx+h-yy-c)/2**.5]); n = s.argmin(0); d = s.min(0)
    tone = np.array([.42, .93, .30, .16, .74, .60, .10, .24])[n]+np.where(d < 1.6, .20, np.where(d > t-1.6, -.22, 0))
    if fill: lay(p, x, y, p.ids[fill] if fill != 'empty' else 0, d >= t)
    lay(p, x, y, pick(p, ramp, np.clip(tone, 0, .99)), (d >= 0) & (d < t)); return p


# ---- decks
def profile(pts):
    """floor row for every column from pts[0].x to pts[-1].x; slopes come out as treads three cells deep"""
    xs = np.arange(pts[0][0], pts[-1][0]); ys = np.zeros(len(xs), int)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        k = (xs >= x0) & (xs < x1); g = xs[k]-x0; ys[k] = y0 if y0 == y1 else np.round(y0+(y1-y0)*(np.floor(g/3)*3+1.5)/(x1-x0)).astype(int)
    return xs, ys


def deck(m, pts, t=11, rail=YEL, post='bronze', plate=WELD, lip=LIP, every=52, gaps=(), ribs=True):
    """a walkway of plate girder on Play, its hand rail beside it on D. pts: corners; a pair at two heights is a stair"""
    p, d = m.P, m.D; xs, ys = profile(pts); w = p.w
    for x, y in zip(xs, ys):
        if not 0 <= x < w: continue
        a, k = p.a, p.ids; a[y:y+2, x] = k[lip]; a[y+2:y+3, x] = k[INK]; a[y+3:y+t-2, x] = k[plate]; a[y+t-2:y+t, x] = k[SCORED]; a[y+t-1:y+t, x] = k[INK]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(1, round((x1-x0)/every))
        for i in range(1, n):
            x = round(x0+(x1-x0)*i/n)
            if 0 <= x < w and xs[0] <= x < xs[-1]: y = ys[x-xs[0]]; p.rect(x-1, y+3, 3, t-5, SCORED).rect(x, y+3, 1, t-5, INK)
        if ribs and y0 == y1 and x1-x0 > 60:
            for x in range(int(x0)+14, int(x1)-14, 26): d.rect(x, y0+t, 2, 2, SCORED)
    if rail:
        def free(x): return not any(a <= x < b for a, b in gaps)
        top = [(int(x), int(y)) for x, y in zip(xs, ys) if 0 <= x < w and free(x)]
        slope = lambda i: ys[max(0, min(len(ys)-1, i))]
        for x, y in top:
            yy = int(round(np.mean([slope(x-xs[0]+o) for o in (-3, 0, 3)]))); d.rect(x, yy-12, 1, 1, rail); d.rect(x, yy-6, 1, 1, post)
        for x, y in top:
            if x % 19 == 0 or not free(x-1) or not free(x+1): d.rect(x, y-12, 1, 12, post); d.rect(x, y-13, 1, 2, rail)
    return m


def post(p, x, y0, y1, w=14, body=WELD, cap=True):
    """a bearing column from row y0 down to row y1"""
    p.rect(x, y0, w, y1-y0, body).rect(x, y0, 2, y1-y0, LIP).rect(x+2, y0, 1, y1-y0, INK).rect(x+w-3, y0, 3, y1-y0, SCORED).rect(x+w-1, y0, 1, y1-y0, INK)
    for y in range(y0+22, y1-10, 44): p.rect(x, y, w, 4, SCORED).rect(x, y, w, 1, LIP)
    if cap: p.rect(x-3, y0, w+6, 5, SCORED).rect(x-3, y0, w+6, 1, LIP).rect(x-4, y1-6, w+8, 6, SCORED).rect(x-4, y1-6, w+8, 1, LIP)
    return p


def knee(p, x, y, n, side, t=6):
    """a bracket under a deck, from a post at x out to one side"""
    p.line([(x, y+n), (x+side*n, y)], SCORED, t).line([(x, y+n-t//2), (x+side*n, y-t//2)], LIP, 1); return p


def truss(p, x0, x1, y, h=16, step=18, m=SCORED, hi=LIP):
    p.rect(x0, y, x1-x0, 4, m).rect(x0, y, x1-x0, 1, hi).rect(x0, y+h-4, x1-x0, 4, m).rect(x0, y+h-4, x1-x0, 1, hi); n = max(1, round((x1-x0)/step)); q = (x1-x0)/n
    for i in range(n): a, b = x0+i*q, x0+(i+1)*q; p.line([(a, y+h-4), ((a+b)/2, y+3), (b, y+h-4)], m, 2)
    return p


# ---- light fittings. All on D: they hang on what is drawn above them and go when it goes
def tubelight(d, x, y, w=34, m=WHITE):
    d.rect(x-3, y, w+6, 2, INK).rect(x-2, y+2, w+4, 2, SHEET).rect(x, y+4, w, 2, m); return d
def sourlight(d, x, y, w=28):
    """the process lamp: green glass over a warm tube, which together light a room yellow-green"""
    d.rect(x-3, y, w+6, 2, INK).rect(x-2, y+2, w+4, 2, SCORED).rect(x, y+4, w, 2, 'acid').rect(x, y+5, w, 1, 'uranium-glass'); [d.rect(q, y+4, 2, 1, AMBER) for q in range(x+4, x+w-2, 11)]; return d
def bulkhead(d, x, y, m=AMBER): d.rect(x-4, y, 9, 2, INK).rect(x-3, y+2, 7, 3, m).rect(x-4, y+5, 9, 1, INK).rect(x, y+2, 1, 3, INK); return d
def pendant(d, x, y, drop, m=AMBER): d.rect(x, y, 1, drop, INK).poly([(x-2, y+drop), (x+3, y+drop), (x+8, y+drop+6), (x-7, y+drop+6)], SCORED).rect(x-6, y+drop+6, 13, 2, m); return d
def pilot(d, x, y, m=AMBER): d.rect(x-1, y-1, 4, 4, INK).rect(x, y, 2, 2, m); return d


# ---- walls of rooms, on B
def panels(b, x, y, w, h, m, seam=INK, step=30, course=0, hi=None):
    b.rect(x, y, w, h, m)
    for i in range(x+step, x+w-4, step): b.rect(i, y, 1, h, seam); (b.rect(i+1, y, 1, h, hi) if hi else None)
    if course: [b.rect(x, j, w, 1, seam) for j in range(y+course, y+h-3, course)]
    return b
def lab(m, x, y, w, h, wall=BONE, step=34, tubes=None, tint=WHITE, dado=TILE):
    """a white room: enamel wall, tiled dado, ceiling void and its own tubes. y is the ceiling row, y+h the floor"""
    b, d = m.B, m.D; panels(b, x, y, w, h, wall, 'zinc-sheet', step, 0, None); b.rect(x, y+h-20, w, 20, dado).rect(x, y+h-21, w, 1, SHEET).rect(x, y+h-3, w, 3, SCORED).rect(x, y, w, 7, INK).rect(x, y+7, w, 2, SCORED)
    for i in range(x+8, x+w-10, 22): b.rect(i, y+2, 12, 3, SCORED)
    for i in (tubes if tubes is not None else range(x+16, x+w-36, 66)): tubelight(d, i, y+1, 34, tint)
    return m
PLATES = (RIVET, 'fire-door@door-armour', 'industrial-brick@brick-grime', 'cladding-panel@cladding-slate', 'steel-plate@steel-splice', 'corrugated-steel@profile-slate', 'reinforced-concrete@concrete-oilstain')
def works(m, x, y, w, h, wall=None, tubes=None, tint=AMBER, step=40):
    """a dark service room: riveted plate, conduit, one or two warm lamps"""
    b, d = m.B, m.D; panels(b, x, y, w, h, wall or PLATES[(x//7+y//11) % len(PLATES)], INK, step); b.rect(x, y, w, 5, INK).rect(x, y+h-4, w, 4, INK)
    k = (x//13+y//17+w//29) % 5          # what runs along the ceiling is not the same twice in a row
    if k == 0: [tube(b, [(x, y+11+i*7), (x+w, y+11+i*7)], t, (DARK, COPPER, STEEL)[i], collar=38+9*i) for i, t in enumerate((4, 3, 5))]
    elif k == 1: b.rect(x, y+8, w, 15, 'steel-pipe@duct-bone').rect(x, y+8, w, 2, LIP).rect(x, y+22, w, 1, INK); [b.rect(i, y+7, 3, 17, SCORED) for i in range(x+18, x+w-4, 46)]; [b.rect(i, y+13, 16, 6, INK).rect(i, y+14, 16, 1, SCORED).rect(i, y+17, 16, 1, SCORED) for i in range(x+30, x+w-20, 92)]
    elif k == 2: b.rect(x, y+9, w, 3, SCORED).rect(x, y+9, w, 1, LIP); [b.rect(x, y+13+2*i, w, 1, c) for i, c in enumerate(('cable-core', 'bronze', OXIDE, 'lead-sheet'))]; [b.rect(i, y+8, 2, 15, SCORED) for i in range(x+12, x+w-2, 34)]
    elif k == 3: tube(b, [(x, y+15), (x+w, y+15)], 13, VESSEL, collar=64); tube(b, [(x, y+26), (x+w, y+26)], 3, COPPER, collar=50)
    else: [b.rect(i, y+5, 5, h-9, SCORED).rect(i, y+5, 1, h-9, LIP) for i in range(x+20, x+w-8, 58)]; b.rect(x, y+12, w, 5, SCORED).rect(x, y+12, w, 1, LIP)
    for i in (tubes if tubes is not None else range(x+22, x+w-20, 74)): tubelight(d, i, y+1, 20, tint)
    return m
def cell(m, x, y, w, h, tubes=None, wall=CHAMBER):
    """a process chamber: black plate with green in the joints"""
    b, d = m.B, m.D; panels(b, x, y, w, h, wall, INK, 32, 34); b.rect(x, y, w, 6, INK).rect(x, y+h-5, w, 5, INK)
    for i in range(x+10, x+w-8, 48): tube(b, [(i, y), (i, y+h)], 5, DARK[1:], collar=44)
    for i in (tubes if tubes is not None else range(x+14, x+w-30, 60)): sourlight(d, i, y+1, 28)
    return m


# ---- openings
def hatch(d, x, y, w=26, h=40, ramp=STEEL, lamp=AMBER, leaf=WELD, light=False):
    """a pressure door standing on row y"""
    bezel(d, x-5, y-h-5, w+10, h+5, 7, 5, ramp, leaf); d.rect(x+w//2, y-h, 1, h, INK).rect(x+2, y-h//2, w-4, 1, INK); ball(d, x+w//2+.5, y-h*.5, 5, 5, ramp); d.rect(x+5, y-h+7, w-10, 6, SMOKED)
    if light: d.rect(x+w//2-6, y-h-10, 13, 4, INK).rect(x+w//2-5, y-h-9, 11, 2, lamp)
    return d
def slide(d, x, y, w=30, h=42, lamp=WHITE, leaf='zinc-sheet', pane='dark-glass@glass-lit-cool'):
    """a pair of sliding leaves in a square head"""
    d.rect(x-4, y-h-6, w+8, h+6, SCORED).rect(x-4, y-h-6, w+8, 1, SHEET).rect(x-4, y-h-6, 1, h+6, SHEET).rect(x, y-h, w, h, leaf).rect(x+w//2, y-h, 1, h, INK).rect(x, y-h, w, 1, INK); [d.rect(q, y-h+6, w//2-6, h//2-4, pane).rect(q, y-h+6, w//2-6, 1, INK) for q in (x+3, x+w//2+4)]
    return d.rect(x+w//2-7, y-h-4, 15, 2, SCORED).rect(x+2, y-9, w-4, 1, INK)
def slab(d, x, y, w=22, h=40, leaf='painted-steel@paint-chipped', lamp=None):          # lamp: kept for callers, drawn dark
    """a plain service door with a kick plate"""
    d.rect(x-3, y-h-3, w+6, h+3, INK).rect(x-3, y-h-3, w+6, 1, SCORED).rect(x, y-h, w, h, leaf).rect(x+w-5, y-h//2, 3, 2, SHEET).rect(x, y-7, w, 6, SCORED); [d.rect(x+4, y-h+5+j*3, w-8, 1, INK) for j in range(4)]; return d
def blastdoor(m, x, y, w, h, ramp=STEEL):
    """a hangar door in its frame, standing on row y"""
    d = m.B; bezel(d, x-16, y-h-16, w+32, h+16, 26, 16, ramp, 'fire-door@door-armour'); half = w//2
    for s in (0, 1):
        q = x+s*half; bezel(d, q+3, y-h+4, half-6, h-10, 14, 5, DARK, WELD)
        for j in range(4): d.rect(q+14, y-h+22+j*(h-40)//4, half-28, 3, SCORED).rect(q+14, y-h+25+j*(h-40)//4, half-28, 1, INK)
        ball(d, q+half/2, y-h*.52, 11, 11, STEEL); ball(d, q+half/2, y-h*.52, 6, 6, DARK)
    d.rect(x+half-1, y-h, 3, h, INK).rect(x, y-7, w, 7, HAZ); [bulkhead(m.D, q, y-h-12) for q in (x+w//5, x+w-w//5)]; return m


# ---- fittings that stand on a floor (d: any plane)
def cabinet(d, x, y, w=20, h=38, ramp=STEEL, doors=2, lit=None):
    d.rect(x, y-h, w, h, ramp[-3]).rect(x, y-h, w, 1, ramp[-1]).rect(x, y-h, 1, h, ramp[-1]).rect(x+w-2, y-h, 2, h, ramp[0]).rect(x, y-2, w, 2, INK)
    for k in range(1, doors): d.rect(x+k*w//doors, y-h+2, 1, h-4, INK)
    for k in range(doors): d.rect(x+(k+1)*w//doors-4, y-h//2-3, 1, 6, ramp[0])
    for j in (y-h+5, y-h+8): d.rect(x+3, j, w-7, 1, ramp[0])
    if lit: pilot(d, x+w-7, y-h+12, lit)
    return d
def bench(d, x, y, w, h=17, top=SHEET, body='zinc-sheet', legs=False):
    d.rect(x, y-h, w, 3, top).rect(x, y-h+3, w, 1, INK)
    if legs: [d.rect(q, y-h+4, 2, h-4, SCORED) for q in range(x+2, x+w-1, max(1, (w-5)//max(1, w//30)))]; d.rect(x+2, y-6, w-4, 1, SCORED)
    else:
        d.rect(x+1, y-h+4, w-2, h-4, body).rect(x+1, y-2, w-2, 2, INK)
        for q in range(x+14, x+w-5, 14): d.rect(q, y-h+5, 1, h-7, INK)
        for q in range(x+4, x+w-8, 14): d.rect(q, y-h+7, 6, 1, SCORED)
    return d
GLASSWARE = ['uranium-glass', 'chemical-glass', 'cured-resin', 'frosted-glass', 'acid']
def glassware(d, x, y, w, seed, inks=GLASSWARE):
    """flasks, racks and a still along a bench top at row y"""
    r = rng(seed); q = x
    while q < x+w-9:
        k = int(r.integers(5)); m = inks[int(r.integers(len(inks)))]; h = int(r.integers(6, 12))
        if k == 0: d.poly([(q+3, y-h), (q+6, y-h), (q+9, y), (q, y)], 'frosted-glass'); d.poly([(q+2, y-h//2), (q+7, y-h//2), (q+9, y), (q, y)], m); q += 11
        elif k == 1: ball(d, q+4.5, y-5, 4.5, 4.5, ['chemical-glass', m, 'frosted-glass']); d.rect(q+4, y-13, 2, 5, 'frosted-glass'); q += 12
        elif k == 2:
            d.rect(q, y-3, 14, 1, SCORED).rect(q, y-8, 14, 1, SCORED)
            for j in range(4): d.rect(q+1+j*3, y-10, 2, 9, 'frosted-glass').rect(q+1+j*3, y-int(r.integers(4, 8)), 2, 4, m)
            q += 17
        elif k == 3: d.rect(q, y-h, 6, h, 'frosted-glass').rect(q, y-h+3, 6, h-3, m).rect(q-1, y-h-1, 8, 2, SHEET); q += 9
        else: d.rect(q, y-9, 12, 9, 'zinc-sheet').rect(q, y-9, 12, 1, SHEET).rect(q+2, y-7, 5, 4, SMOKED).rect(q+9, y-6, 1, 2, WHITE); q += 15
    return d
def display(d, x, y, w=18, h=12, m=CYAN, seed=1):
    """an instrument face: one trace, no writing"""
    d.rect(x-1, y-1, w+2, h+2, INK).rect(x, y, w, h, 'painted-steel@paint-enamel'); r = rng(seed+x); t = noise(w+4, 4, seed+x*7, h*.33); d.line([(x+i, y+h//2+round(t[i])) for i in range(1, w-1, 2)], m, 1); return d.rect(x+w//2-1, y+h+1, 3, 3, SCORED)
def desk(d, x, y, w, seed, m=CYAN): bench(d, x, y, w, 15, SHEET, 'zinc-sheet', True); [display(d, q, y-31, 17, 11, m, seed) for q in range(x+4, x+w-17, 23)]; return d
def rack(d, x, y, n=3, h=44, seed=1, lamps=(AMBER, CYAN)):
    r = rng(seed+x)
    for k in range(n):
        q = x+k*16; d.rect(q, y-h, 15, h, INK).rect(q, y-h, 15, 1, 'lead-sheet').rect(q, y-h, 1, h, 'lead-sheet')
        for j in range(4, h-4, 5): d.rect(q+2, y-h+j, 11, 3, SCORED); (d.rect(q+10, y-h+j+1, 1, 1, lamps[int(r.integers(len(lamps)))]) if r.random() < .55 else None)
    return d
def jars(m, x, y, w, rows, pitch=20, seed=1, inks=('acid', 'nano-seed', 'sulfur-block', 'cured-resin', 'slag-glass', 'moss-wall@moss-dry'), lamp=WHITE):
    """specimen shelving, back wall and shelves on B, jars on D. y is the floor"""
    r = rng(seed); h = rows*pitch+6; m.B.rect(x, y-h, w, h, BONE); d = m.D
    for i in range(rows):
        f = y-4-i*pitch; m.B.rect(x, f, w, 2, SHEET).rect(x, f+2, w, 1, INK); q = x+3
        if i == rows-1 or i % 2 == 0: [d.rect(g, f-pitch+4, 9, 1, lamp) for g in range(x+6, x+w-10, 30)]
        while q < x+w-8:
            jw, jh = int(r.integers(5, 9)), int(r.integers(8, 13))
            if r.random() < .84: k = inks[int(r.integers(len(inks)))]; d.rect(q, f-jh, jw, jh, 'frosted-glass').rect(q+1, f-jh+3, jw-2, jh-3, k).rect(q, f-jh-1, jw, 2, SCORED); (d.rect(q+2, f-jh+5, jw-4, 3, 'moss-wall@moss-deep') if r.random() < .5 else None)
            q += jw+int(r.integers(2, 4))
    for q in (x, x+w-3): m.B.rect(q, y-h, 3, h, 'zinc-sheet').rect(q, y-h, 1, h, SHEET)
    return m
def crate(d, x, y, w=20, h=15, m='pine-planks', edge='walnut-panel', strap=None):
    d.rect(x, y-h, w, h, m).rect(x, y-h, w, 2, edge).rect(x, y-2, w, 2, edge).rect(x, y-h, 2, h, edge).rect(x+w-2, y-h, 2, h, edge)
    return d.rect(x+w//2-1, y-h, 3, h, strap) if strap else d.line([(x+2, y-h+2), (x+w-3, y-3)], edge, 1)
def stores(d, x, y, w, seed, high=3):
    """crates, drums and cases in uneven stacks"""
    r = rng(seed); q = x; kinds = (('pine-planks', 'walnut-panel', None), ('cardboard', 'bronze', 'walnut-panel'), ('painted-steel', INK, None), ('zinc-sheet', SCORED, INK), (OXIDE, INK, 'zinc-sheet'))
    while q < x+w-14:
        if r.random() < .22: [cylinder(d, q, y, 12, 17, (RUST, STEEL, COPPER)[int(r.integers(3))], bands=(.28, .62))]; q += 14; continue
        ww = int(r.integers(15, 25)); f = y
        for k in range(int(r.integers(1, high+1))): h = int(r.integers(10, 17)); a = kinds[int(r.integers(len(kinds)))]; crate(d, q+(int(r.integers(0, 3)) if k else 0), f, ww-2*(k > 0), h, *a); f -= h
        q += ww+int(r.integers(2, 9))
    return d
def bottles(d, x, y, n=4, h=26, ramps=(RUST, PALE, STEEL)):
    for k in range(n): cylinder(d, x+k*9, y, 8, h, ramps[k % len(ramps)], top=5); d.rect(x+k*9+3, y-h-3, 2, 4, 'brass-panel')
    d.rect(x-1, y-h//2, n*9+1, 1, INK); return d
def handwheel(d, x, y, r=6, m='bronze', hub=SCORED): d.ell(x, y, r, r, m, inner=.68).rect(x-r, y, 2*r+1, 1, m).rect(x, y-r, 1, 2*r+1, m).rect(x-1, y-1, 3, 3, hub); return d
def manifold(d, x, y, w, h, ramp=STEEL, seed=1, lamp=AMBER):
    """valves on headers standing on row y"""
    n = max(2, w//16); tube(d, [(x, y-h+4), (x+w, y-h+4)], 7, ramp, collar=24); tube(d, [(x, y-9), (x+w, y-9)], 9, ramp, collar=30)
    for k in range(n): q = x+8+k*(w-16)//max(1, n-1); tube(d, [(q, y-h+6), (q, y-12)], 5, ramp); handwheel(d, q, y-h//2-(k % 2)*5, 5, ('bronze', OXIDE)[k % 2])
    [d.rect(q, y-5, 3, 5, SCORED) for q in (x+3, x+w-6)]; pilot(d, x+w-3, y-h-3, lamp); return d
def pump(d, x, y, w=44, h=28, ramp=STEEL, end=COPPER):
    d.rect(x, y-4, w, 4, SCORED).rect(x, y-4, w, 1, LIP); tube(d, [(x+4, y-h*.45), (x+w*.62, y-h*.45)], h*.62, ramp, collar=9); ball(d, x+w*.76, y-h*.47, h*.36, h*.40, end); ball(d, x+w*.76, y-h*.47, 4, 4, DARK); tube(d, [(x+w*.76, y-h*.6), (x+w*.76, y-h-3), (x+w+5, y-h-3)], 6, end, collar=16); return d
def louvre(m, x, y, w, h, lamp=WHITE):
    """a lit exhaust grille in the wall"""
    bezel(m.B, x-3, y-3, w+6, h+6, 4, 3, STEEL, SEAM)
    for j in range(y+1, y+h-2, 5): m.D.rect(x+1, j, w-2, 2, lamp); m.D.rect(x, j+2, w, 2, SHEET).rect(x, j+4, w, 1, INK)
    return m
def crane(d, x0, x1, y, at, drop, ramp=BRASS, hook=True):
    """a travelling hoist on a runway hung at row y"""
    d.rect(x0, y, x1-x0, 6, ramp[2]).rect(x0, y, x1-x0, 1, ramp[-1]).rect(x0, y+5, x1-x0, 1, INK); [d.rect(q, y+2, 2, 2, INK) for q in range(x0+8, x1-4, 16)]
    d.rect(at-13, y+6, 27, 9, ramp[1]).rect(at-13, y+6, 27, 1, ramp[-1]); [ball(d, q, y+7, 3, 3, DARK) for q in (at-9, at+9)]; [d.rect(at+q, y+15, 1, drop-15, SCORED) for q in (-3, 3)]
    if hook: d.rect(at-5, y+drop, 11, 6, ramp[2]).line([(at, y+drop+6), (at, y+drop+11), (at+3, y+drop+13), (at+4, y+drop+10)], SCORED, 2)
    return d
def ladder(d, x, y0, y1, m='bronze'):
    d.rect(x, y0, 1, y1-y0, m).rect(x+8, y0, 1, y1-y0, m); [d.rect(x, y, 9, 1, m) for y in range(y0+3, y1, 5)]; return d
def cables(d, pts, n=4, inks=('bronze', 'copper', INK, OXIDE, 'cable-core'), gap=3):
    """a tidy loom, one line for each core"""
    for k in range(n): o = k*gap; d.line([(x+(o if abs(x1-x) < abs(y1-y) else 0), y+(o if abs(x1-x) >= abs(y1-y) else 0)) for (x, y), (x1, y1) in zip(pts, pts[1:]+[(2*pts[-1][0]-pts[-2][0], 2*pts[-1][1]-pts[-2][1])])], inks[k % len(inks)], 1)
    return d
def sag(d, x0, y0, x1, y1, s, m=INK, t=1):
    n = max(4, abs(x1-x0)//5); return d.line([(round(x0+(x1-x0)*i/n), round(y0+(y1-y0)*i/n+4*s*(i/n)*(1-i/n))) for i in range(n+1)], m, t)


# ---- the parts every district has: hull behind, lift, ventilation trunk
def hull(m): m.F.rect(0, 0, m.w, m.h, SOOT); return m
def infill(m, x, y, w, h, seed, ramps=(BLACK, DARK, DARK, VESSEL, BLACK, DARK, RUST), dense=.8, near=3):
    """service space between rooms: risers and a few cross runs on F, with a handful of nearer ones on B. A back layer holds
    32,768 rectangles and the first brush stroke on it needs some thousands more, so most of the plant is on the far one"""
    r = rng(seed); f, b = m.F, m.B; inside = lambda xx, yy: (xx >= x) & (xx < x+w) & (yy >= y) & (yy < y+h); q = x+1
    while q < x+w-6:
        t = int(r.integers(5, 15)); k = ramps[int(r.integers(len(ramps)))]
        if r.random() < dense: tube(f, [(q+t/2, y-1), (q+t/2, y+h+1)], t, k if t > 8 else k[1:4], collar=int(r.integers(70, 160)), ring=k[-2:], clip=inside)
        q += t+int(r.integers(1, 7))
    for _ in range(max(1, h//110)): j = int(r.integers(y+8, y+h-6)); t = int(r.integers(5, 10)); tube(f, [(x-1, j), (x+w+1, j)], t, ramps[int(r.integers(len(ramps)))][1:4], collar=int(r.integers(60, 120)), clip=inside)
    for _ in range(max(1, near*w//200)): t = int(r.integers(4, 9)); q = int(r.integers(x+6, x+w-6)); tube(b, [(q, y-1), (q, y+h+1)], t, (DARK, COPPER, VESSEL, STEEL)[int(r.integers(4))], collar=int(r.integers(70, 130)), clip=inside)
    return m
def lift(m, x, y0, y1, cars, w=42, rack_=YEL, seed=1):
    """a service hoist: shaft on B, guides and cars on D"""
    b, d = m.B, m.D; b.rect(x, y0, w, y1-y0, SOOT)
    for q in (x, x+w-5): b.rect(q, y0, 5, y1-y0, WELD).rect(q, y0, 1, y1-y0, LIP).rect(q+4, y0, 1, y1-y0, INK)
    c = x+w//2; b.rect(c-6, y0, 13, y1-y0, INK)
    for q in (c-6, c+5): d.rect(q, y0, 2, y1-y0, rack_)
    for y in range(y0+3, y1, 6): b.rect(c-4, y, 9, 2, 'bronze')
    for y in range(y0+40, y1-10, 92): b.rect(x+5, y, w-10, 3, SCORED); pilot(d, x+7, y+6)
    for y in cars:
        bezel(d, x+4, y-46, w-8, 48, 6, 4, BRASS, 'empty'); m.B.rect(x+8, y-42, w-16, 40, 'cladding-panel@cladding-sodium'); d.rect(x+9, y-41, w-18, 2, AMBER).rect(x+8, y-16, w-16, 1, YEL).rect(c-3, y-54, 7, 9, SCORED).rect(x+4, y+2, w-8, 3, SCORED)
    return m
def trunk(p, pts, w, ramp=COPPER, every=34, ink=INK):
    """a square ventilation trunk with riveted joints; pts run along its middle"""
    q = [np.array(a, float) for a in pts]; tone = lambda n: float(np.clip(.52+n[0]*-.32+n[1]*-.42, 0, .99))
    left, right = [], []
    for i, a in enumerate(q):
        d0 = (q[i]-q[i-1]) if i else (q[1]-q[0]); d1 = (q[i+1]-q[i]) if i+1 < len(q) else d0; d0, d1 = d0/np.hypot(*d0), d1/np.hypot(*d1); n0, n1 = np.array([-d0[1], d0[0]]), np.array([-d1[1], d1[0]]); n = n0+n1; n /= n@n0; left.append(a+n*w/2); right.append(a-n*w/2)
    for i in range(len(q)-1):
        d = q[i+1]-q[i]; L = np.hypot(*d); d /= L; n = np.array([-d[1], d[0]]); a, b, c, e = left[i], left[i+1], right[i+1], right[i]; mix = lambda u, v, t: u+(v-u)*t
        for t0, t1, s in ((0, .16, 1), (.16, .84, 0), (.84, 1, -1)): k = tone(n*s); k = k if s else .5; p.poly([mix(a, e, t0), mix(b, c, t0), mix(b, c, t1), mix(a, e, t1)], ramp[min(len(ramp)-1, int(k*len(ramp)))])
        for j in range(int(every*.5), int(L), every):
            t = j/L; u, v = mix(a, b, t), mix(e, c, t); p.line([tuple(u), tuple(v)], ramp[-1], 2).line([tuple(u+d*2), tuple(v+d*2)], ink, 1)
            for s in (.12, .3, .5, .7, .88): z = mix(u, v, s)-d*3; p.rect(z[0], z[1], 1, 1, ink)
    return p


# ---- machines
def arm(d, x, y, pts, ramp=PALE, joint=STEEL, t=9):
    """a jointed robot arm on a foot at (x, y)"""
    d.rect(x-10, y-5, 21, 5, SCORED).rect(x-7, y-9, 15, 4, 'zinc-sheet'); q = [(x, y-9)]+pts
    for i, (a, b) in enumerate(zip(q, q[1:])): tube(d, [a, b], max(3, t-2*i), ramp)
    for i, a in enumerate(q[:-1]): ball(d, a[0], a[1], max(3, t*.62-i), max(3, t*.62-i), joint); d.rect(a[0]-1, a[1]-1, 2, 2, INK)
    a = q[-1]; d.line([(a[0]-3, a[1]), (a[0]-3, a[1]+5)], SCORED, 2).line([(a[0]+3, a[1]), (a[0]+3, a[1]+5)], SCORED, 2); return d
def mill(d, x, y, w=58, h=46, ramp=PALE, lamp=AMBER):
    """an enclosed machining centre"""
    bezel(d, x, y-h, w, h, 6, 4, ramp, 'zinc-sheet'); ww = int(w*.5); d.rect(x+7, y-h+9, ww, h-22, INK).rect(x+8, y-h+10, ww-2, 2, lamp).rect(x+8+ww//2, y-h+12, 5, 9, 'zinc-sheet').rect(x+9+ww//2, y-h+21, 3, 4, SHEET).rect(x+10, y-20, ww-6, 5, SCORED).rect(x+7+ww//2, y-h+9, 1, h-22, SCORED)
    q = x+12+ww; d.rect(q, y-h+8, w-ww-18, 17, SCORED); display(d, q+2, y-h+10, w-ww-23, 8, AMBER, x); [d.rect(q+2+k*4, y-h+29, 2, 2, (AMBER, SCORED)[k % 2]) for k in range((w-ww-20)//4)]; d.rect(x+4, y-9, w-8, 1, INK).rect(x+2, y-2, w-4, 2, INK); return d
def still(d, x, y, w, h, glow=GREEN, ramp=VESSEL):
    """a glass process column between steel ends"""
    d.rect(x-3, y-5, w+6, 5, SCORED).rect(x-3, y-5, w+6, 1, LIP); cylinder(d, x, y-5, w, h-5, GLOW); d.rect(x+2, y-h+3, 2, h-12, 'frosted-glass')
    for j in range(y-h+16, y-8, 22): d.rect(x-1, j, w+2, 2, ramp[3]).rect(x-1, j+2, w+2, 1, INK)
    cylinder(d, x-3, y-h+8, w+6, 13, ramp, top=8); r = rng(x+y)
    for _ in range(max(2, w*h//160)): d.rect(x+3+int(r.integers(max(1, w-6))), y-9-int(r.integers(max(1, h-24))), 1+int(r.integers(2)), 1, 'sulfur-block')
    return d
def domed(m, d, x, y, w, h, ramp=VESSEL, glow=GREEN, belt=.46):
    """a squat reactor with a lit belt round its middle"""
    cylinder(d, x, y-4, w, h-4, ramp, top=int(h*.42), bands=(.42,)); j = y-4-int((h-4)*(1-belt)); hh = int(h*.20); cylinder(d, x+2, j+hh, w-4, hh, GLOW); d.rect(x, j-2, w, 2, ramp[4]).rect(x, j+hh, w, 2, ramp[4]).rect(x, j+hh+2, w, 1, INK)
    for q in range(x+w//6, x+w-3, max(8, w//6)): d.rect(q, j, 2, hh, ramp[1])
    d.rect(x+w//2-6, y-h-5, 13, 7, ramp[2]).rect(x+w//2-8, y-h-6, 17, 2, ramp[4]); [d.rect(q, y-4, 5, 4, INK) for q in (x+3, x+w-8)]; return d


# ---- more fittings
def inset(m, x, y, w, h, c=12, t=4, ramp=STEEL, fill=INK):
    """set a room into the hull: dark corners and a mitred frame over what is already drawn on B"""
    for a in range(c):
        for q, j in ((x, y+a), (x+w-c+a, y+a), (x, y+h-c+a), (x+w-c+a, y+h-c+a)): pass
        m.B.rect(x, y+a, c-a, 1, fill).rect(x+w-c+a, y+a, c-a, 1, fill).rect(x, y+h-1-a, c-a, 1, fill).rect(x+w-c+a, y+h-1-a, c-a, 1, fill)
    bezel(m.B, x, y, w, h, c, t, ramp); return m
def hood(d, x, y, w=36, h=46, lamp=GREEN, seed=1):
    """a fume cupboard at work"""
    d.rect(x, y-h, w, h, 'zinc-sheet').rect(x, y-h, w, 1, SHEET).rect(x+3, y-h+9, w-6, h-28, INK).rect(x+3, y-h+9, w-6, 2, lamp).rect(x+3, y-19, w-6, 2, SHEET).rect(x+2, y-h+4, w-4, 2, SCORED).rect(x+w//2-4, y-h-14, 8, 14, SCORED).rect(x+w//2-4, y-h-14, 2, 14, 'zinc-sheet'); glassware(d, x+5, y-19, w-9, seed)
    d.rect(x+2, y-14, w-4, 12, 'lead-sheet').rect(x+w//2, y-14, 1, 12, INK).rect(x, y-2, w, 2, INK); return d
def scope(d, x, y): d.rect(x, y-3, 12, 3, SCORED).rect(x+8, y-13, 3, 10, 'zinc-sheet').line([(x+3, y-14), (x+8, y-10)], SHEET, 3).rect(x+2, y-6, 7, 1, SHEET).rect(x+4, y-5, 2, 1, WHITE); return d
def sink(d, x, y, w=30): bench(d, x, y, w, 17); d.rect(x+6, y-17, w-12, 3, SCORED).line([(x+w//2, y-18), (x+w//2, y-27), (x+w//2+6, y-27), (x+w//2+6, y-24)], SHEET, 2); return d
def lockers(d, x, y, n=4, h=42, m='steel-plate@steel-teal'):
    for k in range(n): q = x+k*12; d.rect(q, y-h, 11, h, m).rect(q, y-h, 11, 1, 'zinc-sheet').rect(q, y-h, 1, h, 'zinc-sheet').rect(q+3, y-h+5, 5, 1, INK).rect(q+3, y-h+7, 5, 1, INK).rect(q+8, y-h//2, 1, 4, SHEET).rect(q, y-2, 11, 2, INK)
    return d
def table(d, x, y, w=30, m='walnut-panel'):
    d.rect(x, y-13, w, 2, m).rect(x+w//2-1, y-11, 3, 10, SCORED).rect(x+w//2-6, y-2, 13, 2, SCORED); [d.rect(q, y-8, 8, 2, OXIDE).rect(q+3, y-6, 2, 6, SCORED) for q in (x-9, x+w+1)]; [d.rect(q, y-16, 3, 3, c) for q, c in ((x+5, SHEET), (x+w-10, 'copper'))]; return d
def vending(d, x, y, w=20, h=40, lamp=AMBER):
    d.rect(x, y-h, w, h, OXIDE).rect(x, y-h, w, 1, 'copper').rect(x+2, y-h+4, w-8, h-16, 'dark-glass@glass-amber').rect(x+2, y-h+4, w-8, 1, lamp); [d.rect(x+3+i*4, y-h+8+j*7, 3, 4, ('sulfur-block', 'copper', 'zinc-sheet')[(i+j) % 3]) for i in range(max(1, (w-9)//4)) for j in range((h-20)//7)]; d.rect(x+w-4, y-h+10, 2, 5, lamp).rect(x+3, y-9, w-9, 4, INK); return d
def bunk(d, x, y, w=46): [d.rect(x, y-j, w, 3, SCORED).rect(x+2, y-j-4, w-4, 4, m).rect(x+2, y-j-6, 9, 3, BONE) for j, m in ((12, 'felt-board'), (36, 'oilcloth'))]; [d.rect(q, y-50, 2, 50, 'zinc-sheet') for q in (x-1, x+w-1)]; return d
def fan(d, cx, cy, r, m='zinc-sheet', back=SOOT, spin=.4):
    ball(d, cx, cy, r, r, [SCORED]); d.ell(cx, cy, r-3, r-3, back)
    for k in range(5): a = k*2*np.pi/5+spin; d.poly([(cx+3*np.cos(a+1.2), cy+3*np.sin(a+1.2)), (cx+(r-4)*np.cos(a), cy+(r-4)*np.sin(a)), (cx+(r-4)*np.cos(a+.55), cy+(r-4)*np.sin(a+.55)), (cx+3*np.cos(a+2), cy+3*np.sin(a+2))], m)
    ball(d, cx, cy, 4, 4, STEEL); d.ell(cx, cy, r, r, 'zinc-sheet', inner=.92); [d.rect(cx-r+2, cy+q, 2*r-3, 1, INK) for q in (-r//2, r//2)]; return d
def spin(d, x, y, w=34, lamp=CYAN): cylinder(d, x, y-3, w, 22, PALE, top=5); d.rect(x+3, y-3, w-6, 3, INK).rect(x+4, y-15, w-8, 5, SMOKED).rect(x+6, y-13, w-12, 1, lamp).rect(x-1, y-20, w+2, 2, SHEET); return d      # a centrifuge
def transformer(d, x, y, w=40, h=34):
    d.rect(x, y-h, w, h-3, 'steel-plate@steel-teal').rect(x, y-h, w, 1, 'zinc-sheet'); [d.rect(q, y-h+5, 3, h-12, INK).rect(q+1, y-h+5, 1, h-12, 'zinc-sheet') for q in range(x+3, x+w-4, 6)]; [d.rect(q, y-h-8, 4, 8, 'ceramic-tile').rect(q+1, y-h-11, 2, 3, 'copper') for q in range(x+5, x+w-5, 12)]; d.rect(x-2, y-3, w+4, 3, INK); return d
def cots(d, x, y, w): d.rect(x, y-9, w, 2, SHEET).rect(x+2, y-12, w-4, 3, BONE).rect(x+2, y-14, 8, 2, SHEET); [d.rect(q, y-7, 2, 7, SCORED) for q in (x+3, x+w-5)]; return d


def fill(m, x, y, *items, d=None, gap=5):
    """stand things side by side on floor row y, left to right: (name, width, ...). Returns the next free column"""
    near, quiet = d or m.D, d or m.B
    for it in items:
        k, w, *o = it if isinstance(it, tuple) else (None, it)
        if k is None: x += w; continue
        s = x*7+y; d = quiet if k in ('cab', 'hatch', 'slide', 'slab', 'stores', 'lockers', 'table', 'bunk', 'fan', 'xfmr', 'drum', 'cot', 'ladder', 'pump', 'valves', 'sink', 'scopes', 'bottles') else near
        if k == 'bench': bench(d, x, y, w); glassware(d, x+4, y-17, w-6, s, *o)
        elif k == 'scopes': bench(d, x, y, w); [scope(d, q, y-17) for q in range(x+5, x+w-14, 20)]
        elif k == 'desk': desk(d, x, y, w, s, *o)
        elif k == 'cab': cabinet(d, x, y, w, *o)
        elif k == 'hatch': x += 5; hatch(d, x, y, w, *o); w += 5
        elif k == 'slide': x += 4; slide(d, x, y, w, *o); w += 4
        elif k == 'slab': x += 3; slab(d, x, y, w, *o); w += 3
        elif k == 'rack': rack(d, x, y, max(1, w//16), *(o or [44]), seed=s)
        elif k == 'pump': pump(d, x, y, w, *o)
        elif k == 'valves': manifold(d, x, y, w, *(o or [42]))
        elif k == 'stores': stores(d, x, y, w, s, *o)
        elif k == 'bottles': bottles(d, x, y, max(1, w//9), *o)
        elif k == 'mill': mill(d, x, y, w, *o)
        elif k == 'still': still(d, x+3, y, w-6, *o)
        elif k == 'dome': domed(m, d, x, y, w, *o)
        elif k == 'hood': hood(d, x, y, w, *(o or [46]), seed=s)
        elif k == 'sink': sink(d, x, y, w)
        elif k == 'lockers': lockers(d, x, y, max(1, w//12), *o)
        elif k == 'table': table(d, x+9, y, w-18)
        elif k == 'vend': vending(d, x, y, w)
        elif k == 'bunk': bunk(d, x, y, w)
        elif k == 'spin': spin(d, x, y, w)
        elif k == 'fan': fan(d, x+w//2, y-(o[0] if o else 38), w//2)
        elif k == 'xfmr': transformer(d, x, y, w)
        elif k == 'drum': cylinder(d, x, y, w, *o)
        elif k == 'cot': cots(d, x, y, w)
        elif k == 'ladder': ladder(d, x, y-(o[0] if o else 60), y); w = 9
        else: raise KeyError(k)
        x += w+gap
    return x


def rail_(d, x, y, w):
    d.rect(x, y-12, w, 1, YEL).rect(x, y-6, w, 1, 'bronze'); [d.rect(q, y-12, 1, 12, 'bronze') for q in range(x+3, x+w, 19)]


def room(m, kind, x0, x1, ceil, floor, *items, c=10, frame=STEEL, at=8, **o):
    w, h = x1-x0, floor-ceil; dict(lab=lab, works=works, cell=cell)[kind](m, x0, ceil, w, h, **o)
    if c: inset(m, x0, ceil, w, h, c, 4, frame)
    return fill(m, x0+at, floor, *items)


# ---- second pass: what is open, what is shut, and how the load gets past an opening
# In a side view whatever carries to a floor also stands in the way on it. So a storey is either a spine, where the piers stop short in a
# lintel and the deck over them is carried by the piers beside or hung from above, or it is partitioned, and reached through a hatch.
# Open:   a white lamp under a cast lintel, chequer plate under foot.     Shut: a braced pier with buffers at its foot and no lamp.
# To cut: signal orange with a hazard band, and nothing else is that colour.
CAST, CHEQUER = 'reinforced-concrete@concrete-seam', 'steel-plate@iron-diamond'
CLEAR_H = 42


def ceiling(p, x, y):
    """first solid row above (x, y) on Play"""
    q = int(y)-1
    while q > 0 and p.a[q, int(x)] == 0: q -= 1
    return q+1


def portal(m, x, f, w=14, h=CLEAR_H, lamp=True, reach=10, gus=22):
    """open a pier at floor row f: a cast lintel on splayed gussets hands its load to the deck above, clear of the way through"""
    p, d = m.P, m.D; top = f-h; c = max(ceiling(p, x-reach-14, top-10), ceiling(p, x+w+reach+13, top-10)); p.rect(x-reach-14, top, w+2*reach+28, h, 0)
    if top-9-c > 44: p.poly([(x, top-40), (x+w, top-40), (x+w+reach, top-8), (x-reach, top-8)], CAST).line([(x, top-40), (x-reach, top-8)], LIP, 1)                 # a tall storey: corbels on the pier itself
    else: n = max(4, min(gus, top-9-c)); p.poly([(x-reach-n, c), (x+w+reach+n, c), (x+w+reach, top-8), (x-reach, top-8)], CAST).line([(x-reach-n, c), (x-reach, top-8)], LIP, 1).line([(x+w+reach+n-1, c), (x+w+reach-1, top-8)], INK, 1)
    p.rect(x-reach-2, top-9, w+2*reach+4, 9, CAST).rect(x-reach-2, top-9, w+2*reach+4, 1, LIP).rect(x-reach-2, top-1, w+2*reach+4, 1, INK); [p.rect(q, top-6, 2, 2, SCORED) for q in (x-reach+1, x+w+reach-3)]
    q = [i for i in range(x-reach, x+w+reach) if p.a[f, i] and not p.a[f-1, i]]; p.a[f:f+2, q] = p.ids[CHEQUER]               # only where the floor is at that row: on a stair it would be a lip
    if lamp: d.rect(x+w//2-7, top, 14, 2, SHEET).rect(x+w//2-6, top+2, 12, 1, WHITE)
    m.__dict__.setdefault('ways', []).append(('door', x, x+w, f)); return m


def shut(m, x, f, w=14, c=None):
    """a pier that is a bulkhead on this floor: cross-braced, with buffers. Noted, so that the access audit knows it is meant"""
    p = m.P; c = c if c is not None else f-60; [p.line([(x+3, j+16), (x+w-4, j)], SCORED, 2).line([(x+3, j), (x+w-4, j+16)], SCORED, 2) for j in range(int(c)+6, f-24, 20)]
    for s, q in ((-1, x-6), (1, x+w)):
        if p.a[f, int(min(p.w-1, max(0, q+2)))] != 0: p.rect(q, f-9, 6, 9, CAST).rect(q, f-9, 6, 1, LIP).rect(q+(0 if s < 0 else 4), f-9, 2, 9, INK)
    m.__dict__.setdefault('bulk', []).append((x, x+w, f)); return m


def pier(m, x, y0, y1, w=14, doors=(), shuts=(), body=WELD, cap=True):
    """a bearing pier, with the floors it lets through and the floors it closes. Draw the decks first"""
    post(m.P, x, y0, y1, w, body, cap); [shut(m, x, f, w) for f in shuts]; [portal(m, x, f, w) for f in doors]; return m


def way_down(m, x0, x1, y, t=11, to=None, ladder_=True, steps=None, side=0, hang=False):
    """a hatch in a deck, x0 to x1, with a coaming; its ladder is paint, the ledges beside it are Play. steps: rows for ledges on the wall at `side`.
    hang: no wall is near, so the ledges are on a mast let down from the hatch's own east edge"""
    p, d = m.P, m.D; p.rect(x0, y, x1-x0, t+1, 0); d.rect(x0-2, y-13, x1-x0+4, 13, 0)
    for q in (x0-3, x1): p.rect(q, y, 3, t, CAST).rect(q, y, 3, 2, YEL)
    d.rect(x0-3, y-12, 1, 12, YEL).rect(x1+2, y-12, 1, 12, YEL)
    if ladder_ and to: ladder(d, (x0+x1)//2-4, y-10, to)
    if steps: [ledge(p, side, j, 1 if side < (x0+x1)/2 else -1) for j in steps]
    if hang and to and to-y-t > 34: p.rect(x1+1, y+t, 4, to-30-y-t, SCORED).rect(x1+1, y+t, 1, to-30-y-t, LIP); [ledge(p, x1+1, j, -1, 10) for j in range(to-34, y+t+3, -28)]
    m.__dict__.setdefault('ways', []).append(('hatch', x0, x1, y)); return m


def reopen(m, up=16):
    """last of all: whatever was planted or stood across a hatch after it was cut is taken off again, on Play and on the dressing"""
    for kind, x0, x1, y in getattr(m, 'ways', ()):
        if kind == 'hatch': m.P.rect(x0, y-up, x1-x0, up+4, 0)
    return m


def rungs(top, floor):
    """rows for holds between the underside of a deck and the floor below, never more than 28 apart, the lowest clear of a vehicle"""
    a, b = top+15, floor-26; n = max(1, int(np.ceil((b-a)/28))) if b > a else 0; return [int(round(a+(b-a)*i/n)) for i in range(n+1)] if n else [b] if b > top+4 else []


def ledge(p, x, y, s, n=13):
    """a climbing step on a wall face at x, out to side s"""
    q = x if s > 0 else x-n; p.rect(q, y, n, 3, CHEQUER).rect(q, y, n, 1, LIP); p.line([(x, y+n-3), (x+s*(n-4), y+3)], SCORED, 2); return p


def overlook(m, x, y, s, t=11, lamp=AMBER):
    """the end of a platform that is meant to end: a toe board, a stout end post and a lamp. s: the side the drop is on"""
    p, d = m.P, m.D; q = x-4 if s > 0 else x; p.rect(q, y-5, 4, t+5, CAST).rect(q, y-5, 4, 1, LIP); d.rect(q, y-15, 3, 10, 'zinc-sheet'); return pilot(d, q+(0 if s > 0 else 1), y-19, lamp)


def flight(m, x0, y0, x1, y1, t=8, **o):
    """a stair by itself, from one floor row to another"""
    return deck(m, [(x0, y0), (x1, y1)] if x0 < x1 else [(x1, y1), (x0, y0)], t, ribs=False, **o)


def mast(m, x, y0, y1, side, first=22):
    """a hung climbing mast from the underside of a deck, with ledges out to one side"""
    p = m.P; p.rect(x, y0, 4, y1-y0, SCORED).rect(x, y0, 1, y1-y0, LIP).rect(x-1, y1-3, 6, 3, SCORED); [ledge(p, x+(4 if side > 0 else 0), y, side) for y in range(y0+first, y1, 28)]; return m
