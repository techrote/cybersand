"""Shared pieces for the breakable worlds. Every element is a function of (m, x, y): x is its left edge, y the floor row it
stands on or the ceiling row it hangs from. What should break is on Play; only what is far away or paper-thin is dressing."""
import sys
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'exemplar_maps')]
from art import *
from props import *
LOAM, MAG, LED, VIO = 'rammed-earth', 'neon-magenta', 'led-white', 'phosphor-panel'
# Growing loams swell when wet and burst what holds them, so beds are inert soil and their wet line is dressing.
def lattice(p, x0, y0, x1, y1, d=14, m=MATTE, t=2, chord=4):
    """a straight truss between two points: two chords d apart and a zigzag, drawn along the longer axis"""
    n = max(abs(x1-x0), abs(y1-y0)); ux, uy = (x1-x0)/n, (y1-y0)/n; q = (uy*uy+ux*ux)**.5; px, py = -uy/q*d, ux/q*d
    p.line([(x0, y0), (x1, y1)], m, chord); p.line([(x0+px, y0+py), (x1+px, y1+py)], m, chord); k = max(1, round(n/(d*1.1))); pts = []
    for i in range(k+1): f = i/k*n; pts.append((x0+ux*f+(px if i % 2 else 0), y0+uy*f+(py if i % 2 else 0)))
    p.line(pts, m, t); return p
def arch(cx, base, rx, ry, a0=180., a1=360., n=48, r=0): return [(cx+(rx-r)*np.cos(np.radians(a)), base+(ry-r)*np.sin(np.radians(a))) for a in np.linspace(a0, a1, n)]
def ibeam(p, x, y, w, h=12, m=MATTE, web=SCORED, ribs=24):
    """a riveted girder lying on row y"""
    p.rect(x, y, w, h, web).rect(x, y, w, 3, m).rect(x, y+h-3, w, 3, m)
    for q in range(x+ribs//2, x+w-2, ribs): p.rect(q, y+3, 2, h-6, m)
    return p
def grating(p, x, y, w, post=0): p.rect(x, y, w, 2, 'steel-grating').rect(x, y+2, w, 3, MATTE); [p.rect(q, y+5, 3, post, MATTE) for q in range(x+2, x+w-2, 46)] if post else None; return p
def hang(p, x, y0, y1, m='wrought-iron', w=1): p.rect(x, y0, w, y1-y0, m); return p
def tank(p, x, y, w, h, fluid, wall=EDGE, full=.85, t=4, lid=False, feet=0):
    """an open vessel whose floor is row y; feet lifts it"""
    y -= feet; p.rect(x, y-h, t, h, wall).rect(x+w-t, y-h, t, h, wall).rect(x, y-t, w, t, wall); d = int((h-t)*full); p.rect(x+t, y-t-d, w-2*t, d, fluid)
    if fluid == 'acid': p.rect(x+t, y-h, 2, h-t, 'glazed-lining').rect(x+w-t-2, y-h, 2, h-t, 'glazed-lining').rect(x+t, y-t-2, w-2*t, 2, 'glazed-lining')      # it eats everything else
    if lid: p.rect(x, y-h-3, w, 3, wall)
    if feet: [p.rect(q, y, 6, feet, MATTE) for q in (x+4, x+w-10)]
    return p
def bolt(p, x, y, m='brass-panel'): p.rect(x-1, y-1, 3, 3, m); return p
def valve(p, x, y, m=LR): p.ell(x, y, 7, 7, 'copper', inner=.55).rect(x-7, y, 15, 1, 'copper').rect(x, y-7, 1, 15, 'copper').rect(x-1, y-1, 3, 3, m); return p
def conduit(p, pts, t=8, m='copper-pipe', hi='brass-panel', band='bronze'): return pipe(p, pts, m, t, hi, band)
def frame(m, x, y, w, h): m.B.rect(x, y, w, h, SOOT)
def sky(f, y0, y1, tones, seed=5, sway=26):
    """evening in bands of flat colour with ragged cloud between them. Use only tones the sky sheet shows without a pattern"""
    r = rng(seed); x = np.arange(f.w); n = len(tones); f.rect(0, y0, f.w, y1-y0, tones[0]); step = (y1-y0)/n
    wave = lambda a, k: sum(a/(j+1)*np.sin(x*(j+1)*k+r.random()*6.3) for j in range(5))
    for i in range(1, n):
        edge = y0+i*step+wave(sway, .0021+.0012*r.random()); [f.rect(int(q), int(e), 2, y1-int(e), tones[i]) for q, e in zip(x[::2], edge[::2])]
    for i in range(1, n):
        for _ in range(9):      # streaks of each tone lying in the one above and below it
            cx, cy, w, h = int(r.integers(0, f.w)), int(y0+i*step+r.normal(0, step*.42)), int(r.integers(120, 460)), int(r.integers(3, 11)); up = r.random() < .5
            for q in range(max(0, cx-w), min(f.w, cx+w), 2): t = 1-((q-cx)/w)**2; hh = int(h*t+1.6*np.sin(q*.05+cx)); (f.rect(q, cy-hh, 2, hh, tones[i if up else i-1]) if hh > 0 else None)
    return f
def backing(m, ground, mat='cobblestone', grow=40):
    """the layers slide against each other, so a back wall must reach past its opening: carry what is there outwards, then fill"""
    a = m.B.a
    for x in range(m.w):
        g = int(ground(x)) if callable(ground) else ground; a[g:, x][a[g:, x] == 0] = 65535
    hole = a == 65535
    for _ in range(grow):
        for s, d in ((1, 1), (-1, 1), (1, 0), (-1, 0)): b = np.roll(a, s, d); q = (a == 65535) & (b != 65535) & (b != 0); a[q] = b[q]
    a[a == 65535] = ID[mat]; return m
def pilot(m, x, y):
    """who the player is. Posts and legs reach the ground, and on one plane that is a wall to anyone on foot: so a lander, with the runner to choose"""
    m.actor('arcadelander', x, y-6); m.ride('acrobat', 'On foot. Legs and posts are walls: blast through, or go over.'); m.ride('gyrocube', 'Rolls, hops and holds its angle.'); return m
class Sheet:
    """a sample canvas: elements in rows on plain shelves, one light level, nothing around them to flatter them"""
    def __init__(s, key, title, w=1024, h=768): s.m = Map(key, title, w, h); s.m.fog = 0.; s.m.par = 0.; s.m.lighting = dict(relief=1, light=1, shadow=.8, ambient=.55, mirror=.8, foliage=.8, surface=1); s.items = []; s.m.actor('reference_barrel', w-20, h-12); s.m.P.rect(0, h-6, w, 6, SOOT)
    def put(s, name, f, x, y, w, h, hung=False, back=None):
        """f draws at (x, y); w and h only frame the picture and the label"""
        if back: s.m.B.rect(x-8, y-h if not hung else y, w+16, h, back)
        (s.m.P.rect(x-8, y, w+16, 5, SOOT) if not hung else s.m.P.rect(x-8, y-6, w+16, 6, SOOT)); f(s.m, x, y); s.items.append(dict(name=name, box=[x-8, (y-h if not hung else y-6), w+16, h+6])); return s
