"""Reusable joins for suspended and flooded places. One rule keeps them readable: what you can stand on has a bright lip
and a lit edge on Play; anything behind it is darker and has neither. Each piece says how much room it leaves."""
from props import *
LIP, LIP2, SHEET = 'steel-plate@steel-pale', PALE, 'steel-plate@steel-matte'
def deck(m, x, y, w, t=14, top=PALE, body=SOOT, edge=AM, ends='both', under=True):
    """suspended floor: lip, body, ribs below, a small lamp in each open end so the edge shows from a distance"""
    m.P.rect(x, y, w, t, body).rect(x, y, w, 3, top).rect(x, y+t-2, w, 2, SHEET)
    for k in range(32, w-6, 32): m.P.rect(x+k, y+3, 1, t-5, SHEET)
    if ends in ('both', 'left'): m.P.rect(x, y, 5, t, HAZ).rect(x, y+4, 2, 3, edge)
    if ends in ('both', 'right'): m.P.rect(x+w-5, y, 5, t, HAZ).rect(x+w-2, y+4, 2, 3, edge)
    if under:
        for k in range(14, w-20, 58): m.D.poly([(x+k, y+t), (x+k+16, y+t), (x+k+12, y+t+7), (x+k+4, y+t+7)], OXIDE)
    return m
def hang(m, xs, y, top, plate_=True):
    """rods from a deck at row y up to row top"""
    for x in xs: m.D.rect(x, top, 2, y-top, 'cable-bundle'); m.D.rect(x-3, y-5, 8, 5, OXIDE) if plate_ else None
    return m
def terrace(m, x, y, n, run=52, rise=12, d=1, body=SOOT, top=PALE):
    """steps Gyrocrate can hop: rises of 12, room to roll between. d is the way it climbs; returns the last (x, y)"""
    for k in range(n): a = x+k*run if d > 0 else x-(k+1)*run; y -= rise; m.P.rect(a, y, run, rise*(k+1)+2, body).rect(a, y, run, 3, top).rect(a if d > 0 else a+run-3, y, 3, 4, HAZ)
    return x+d*n*run, y
def slope(m, x0, y0, x1, y1, t=14, top=PALE, body=SOOT, ease=40):
    """a road a tracked machine can climb: keep rise/run at .28 or less, a one-cell stair at .37 stalls Scout"""
    assert abs((y1-y0)/(x1-x0)) <= .305, (x0, x1, y0, y1); ramp(m.P, x0, y0, x1, y1, t, top, body, ease); return m
def bulkhead(m, x, floor, clear=34, w=16, top=None, tag=None, m_=SHEET):
    """a doorway through a wall: `clear` cells of real headroom on Play, a striped header, jambs behind"""
    top = floor-clear-40 if top is None else top; m.P.rect(x, top, w, floor-clear-top, m_).rect(x, floor-clear-5, w, 5, HAZ); m.D.rect(x-3, floor-clear, 3, clear, OXIDE).rect(x+w, floor-clear, 3, clear, OXIDE).rect(x-3, floor-clear-8, w+6, 3, EDGE)
    if tag: sign(m.D, x+w//2-len(tag)*6, floor-clear-28, tag, AM, 2)
    return m
def trough(m, x0, x1, y, deep, run, brim=4, shell=12, body=SOOT, fluid='water'):
    """a road that dips and holds water: slopes of run cells, flat between them, brim cells of dry freeboard. Returns the profile"""
    n = x1-x0; f = np.clip(np.minimum(np.arange(n)/run, (n-1-np.arange(n))/run), 0, 1); f = f*f*(3-2*f)*.35+f*.65; prof = np.round(deep*f).astype(int)
    for i, q in enumerate(prof): m.P.rect(x0+i, y, 1, int(q), 0); m.P.rect(x0+i, y+int(q), 1, shell, body).rect(x0+i, y+int(q), 1, 3, PALE); q > brim and fluid and m.P.rect(x0+i, y+brim, 1, int(q)-brim, fluid)
    return prof
def culvert(m, x0, x1, y, inlets, deep=5, fluid='water'):
    """a drain under a road: a solid steel lid level with row y, a channel below, and slotted inlets at the given (x, width).
    Keep inlets away from where a tracked machine stops: its wheels feel for the ground and drop into a slot"""
    m.P.rect(x0-2, y, x1-x0+4, deep+5, SHEET).rect(x0, y+2, x1-x0, deep, fluid or 0); [m.P.rect(k, y, 2, 2, fluid or 0) for x, w in inlets for k in range(x, x+w, 3)]; return m
def hoop(m, x, y, h, back=OXIDE):
    """a rib round a hanging trough, for the underside"""
    m.D.rect(x, y, 4, h, back).rect(x-2, y+h-3, 8, 4, back); return m
def catwalk(m, x, y, w): m.D.rect(x, y, w, 2, GRATE).rect(x, y+2, w, 1, 'wrought-iron'); return rail(m.D, x, y, w, 'wrought-iron', 'wrought-iron', 9)
def tower(m, x, y0, w, y1, seed, skin=SOOT, lit=.3, crown=True, cols=(AM, 'led-white', CY)):
    """a hanging block of flats: solid on Play, its windows are real lamps in its face"""
    P = m.P; P.rect(x, y0, w, y1-y0, skin).rect(x, y0, 2, y1-y0, SHEET).rect(x+w-2, y0, 2, y1-y0, SHEET); r = rng(seed)
    for j in range(y0+14, y1-14, 22):
        P.rect(x+2, j+13, w-4, 2, SHEET)
        for i in range(x+8, x+w-12, 15): P.rect(i, j, 9, 10, 'wrought-iron').rect(i+1, j+1, 7, 8, cols[int(r.integers(len(cols)))] if r.random() < lit else 'dark-glass')
    if crown: P.rect(x-4, y0, w+8, 5, LIP).rect(x-4, y1-5, w+8, 5, OXIDE)
    return m
