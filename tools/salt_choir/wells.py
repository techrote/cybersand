"""R&D Department · Instrument Wells. A dark well with a prototype hung in it, ceramic cleanrooms over it, warm fabrication beside
it and a black optics gallery off one side. The same ship as Greenglass, better kept: brushed alloy, enamel, smoked glass, white
task light, and amber only where an instrument says something.

The shutter is real. It hangs in front of the well lamp from one orange rod at (1066,440). Cut the rod and it drops into a buffered
tray of its own: the beam then passes the prototype's glass core and throws the rings of it on the far wall. The lamp, the prototype
and the bridges stay put, and the way in under the tray stays open.

Work moves left to right: parts are cut and fired west of x 640, put together in the tall hall, and go through the door in the well
jamb at row 664 on one level floor to the bridge beside the prototype. A narrow service shaft between hall and well serves every storey."""
from ship import *
from lights import light, LIT, save
from loads import settle
W, H, GROUND = 2048, 1024, 1004
ALLOY = 'stitch-plate'
STONE = ['reinforced-concrete@concrete-seam', 'bloom-steel', 'zinc-sheet', 'reinforced-concrete@concrete-worn', 'painted-steel@paint-bone', 'enamel-steel@enamel-cream']
WHITEWARE = ['zinc-sheet', 'steel-plate@steel-pale', 'reinforced-concrete@concrete-worn', 'painted-steel@paint-bone', 'enamel-steel@enamel-cream', 'gypsum-board']
CHROME = ['steel-plate@steel-matte', 'bloom-steel', 'zinc-sheet', 'aluminium-panel@aluminium-sheet', 'gypsum-board']
FOIL, GOLDFOIL, FROST = 'lagged-pipe@lagging-foil', 'gold-leaf', 'aluminium-panel@aluminium-frost'
BLACKOUT, CARBON = 'steel-plate@steel-matte', 'carbon-fibre'
RED = 'painted-steel@sign-carmine'


def walk(m, pts, t=11, **o): return deck(m, pts, t, rail=SHEET, post='zinc-sheet', plate=ALLOY, every=o.pop('every', 64), **o)


# ---- instruments
def ring(d, x, y, r, w=3, m='zinc-sheet', hi=SHEET): d.ell(x, y, r, r, m, inner=1-w/r).ell(x-.7, y-.7, r-.5, r-.5, hi, inner=1-1.2/r); return d
def lens(d, x, y, h, stand, glass='frosted-glass'):
    """a lens seen from the side in its ring, on a post down to row stand"""
    d.rect(x-1, y+h//2, 3, stand-y-h//2, 'zinc-sheet').rect(x-5, stand-3, 11, 3, SCORED); d.ell(x, y, max(2.5, h*.16), h/2, SHEET).ell(x, y, max(1.5, h*.16-1), h/2-2, glass); return d
def box(d, x, y, w, h, m='zinc-sheet', lamp=None, stand=None):
    d.rect(x, y, w, h, m).rect(x, y, w, 1, SHEET).rect(x, y+h-1, w, 1, INK).rect(x+w-1, y, 1, h, INK)
    if stand: [d.rect(q, y+h, 2, stand-y-h, SCORED) for q in (x+3, x+w-5)]
    return pilot(d, x+3, y+3, lamp) if lamp else d
def slabtable(d, x, y, w, top=16):
    """an optical table on isolators"""
    d.rect(x, y-top, w, 7, SCORED).rect(x, y-top, w, 1, SHEET).rect(x, y-top+6, w, 1, INK); [d.rect(q, y-top+3, 1, 1, INK) for q in range(x+4, x+w-2, 5)]
    for q in (x+6, x+w-16): d.rect(q, y-top+7, 10, top-7, 'zinc-sheet').rect(q, y-top+9, 10, 2, INK).rect(q-1, y-2, 12, 2, INK)
    return d
def vac(d, x, y, w, h=30, ports=3, ramp=CHROME):
    """a long vacuum vessel with bolted flanges, on a frame standing on row y"""
    c = y-h*.5-10; [d.rect(q, c, 4, y-c, SCORED) for q in (x+10, x+w-14)]; d.rect(x+4, y-4, w-8, 4, SCORED); tube(d, [(x+5, c), (x+w-5, c)], h, ramp)
    for i in range(ports+1): q = x+int(i*(w-6)/ports); d.rect(q, c-h/2-3, 6, h+6, 'zinc-sheet').rect(q, c-h/2-3, 1, h+6, SHEET).rect(q+5, c-h/2-3, 1, h+6, INK); [d.rect(q+2, c-h/2+k, 2, 1, INK) for k in range(0, h, 5)]
    for i in range(ports): q = x+int((i+.5)*(w-6)/ports)+3; d.rect(q-4, c-h/2-7, 9, 7, 'bloom-steel').rect(q-5, c-h/2-9, 11, 3, SHEET); ball(d, q+.5, c, 5, 5, ['zinc-sheet']); d.ell(q+.5, c, 3, 3, SMOKED if i % 2 else 'dark-glass@glass-amber')
    return d
def chamber(d, x, y, r, lamp=AMBER):
    """a round ultra-high-vacuum chamber, ports all round"""
    c = y-r-13; d.rect(x-r*.7, y-4, 1.4*r, 4, SCORED); [d.line([(x+s*r*.5, y-4), (x+s*r*.3, c+r*.6)], SCORED, 3) for s in (-1, 1)]
    for a in np.linspace(0, 2*np.pi, 8, endpoint=False): ax, ay = np.cos(a), np.sin(a); tube(d, [(x+ax*r*.8, c+ay*r*.8), (x+ax*(r+7), c+ay*(r+7))], 7, CHROME)
    ball(d, x, c, r, r, CHROME); ring(d, x, c, r*.62, 3); d.ell(x, c, r*.40, r*.40, SMOKED).rect(x-1, c-1, 3, 3, lamp); return d
def dewar(d, x, y, w=30, h=62, lamp=CYAN): cylinder(d, x, y-3, w, h, WHITEWARE, top=w//3, bands=(.32, .8)); d.rect(x+w//2-3, y-h-9, 7, 8, 'zinc-sheet').rect(x+w//2-6, y-h-10, 13, 2, SHEET).rect(x+2, y-3, w-4, 3, INK).rect(x+w//2-4, y-h//2, 9, 5, INK).rect(x+w//2-3, y-h//2+1, 7, 1, lamp); return d
def column(d, x, y, h=54, lamp=AMBER):
    """an electron microscope: stacked lenses over a stage"""
    d.rect(x, y-18, 34, 18, WHITEWARE[3]).rect(x, y-18, 34, 2, SHEET).rect(x, y-2, 34, 2, INK); q = y-18
    for w, k in ((20, 10), (14, 7), (18, 6), (12, 9), (16, 5), (9, 10)):
        if y-q > h: break
        d.rect(x+13-w//2, q-k, w, k, 'zinc-sheet').rect(x+13-w//2, q-k, 2, k, SHEET).rect(x+13-w//2, q-1, w, 1, INK); q -= k
    d.rect(x+12, q-6, 3, 6, SCORED); display(d, x+38, y-32, 16, 11, lamp, x); d.rect(x+36, y-15, 22, 2, SHEET).rect(x+45, y-13, 3, 13, SCORED); return d
def stepper(d, x, y, w=78, h=56, lamp=AMBER):
    """a lithography tool: enamel cabinet, amber window, wafer port"""
    bezel(d, x, y-h, w, h, 5, 3, WHITEWARE, WHITEWARE[4]); d.rect(x+7, y-h+9, w-34, 22, INK).rect(x+8, y-h+10, w-36, 20, 'dark-glass@glass-amber').rect(x+8, y-h+10, w-36, 2, lamp).rect(x+16, y-h+22, w-52, 3, SCORED).rect(x+(w-34)//2, y-h+13, 9, 9, 'zinc-sheet'); display(d, x+w-22, y-h+10, 15, 10, lamp, x); d.rect(x+w-22, y-h+27, 15, 1, INK)
    d.rect(x+3, y-18, w-6, 1, 'zinc-sheet'); [d.rect(q, y-17, 1, 15, 'zinc-sheet') for q in range(x+20, x+w-8, 20)]; d.rect(x+2, y-2, w-4, 2, INK); return d
def lathe(d, x, y, w=70):
    d.rect(x, y-16, w, 6, SCORED).rect(x, y-16, w, 1, SHEET); [d.rect(q, y-10, 12, 10, 'bloom-steel') for q in (x+3, x+w-15)]; d.rect(x, y-34, 20, 18, 'steel-plate@steel-teal').rect(x, y-34, 20, 1, 'zinc-sheet'); ball(d, x+24, y-25, 5, 8, CHROME); tube(d, [(x+28, y-25), (x+w-18, y-25)], 7, BRASS, collar=11); d.rect(x+w-18, y-30, 12, 14, 'zinc-sheet').rect(x+w//2, y-22, 11, 6, 'zinc-sheet').rect(x+w//2+4, y-26, 3, 4, SHEET); pilot(d, x+5, y-30, AMBER); return d
def press(d, x, y, w=44, h=66):
    for q in (x, x+w-9): d.rect(q, y-h, 9, h, 'bloom-steel').rect(q, y-h, 2, h, SHEET)
    d.rect(x-2, y-h-9, w+4, 13, 'steel-plate@steel-teal').rect(x-2, y-h-9, w+4, 1, 'zinc-sheet').rect(x-2, y-14, w+4, 14, 'steel-plate@steel-teal').rect(x-2, y-14, w+4, 1, 'zinc-sheet'); cylinder(d, x+w//2-8, y-h+30, 16, 26, CHROME); d.rect(x+9, y-h+30, w-18, 8, SCORED).rect(x+11, y-18, w-22, 4, 'zinc-sheet').rect(x+15, y-20, w-30, 2, 'copper'); pilot(d, x+w+3, y-h+8, AMBER); return d
def kiln(d, x, y, w=54, h=52):
    """a sintering furnace, door a hand's breadth open"""
    bezel(d, x, y-h, w, h, 7, 4, DARK, 'firebrick'); d.rect(x+8, y-h+12, w-16, 22, INK).rect(x+10, y-h+14, w-20, 18, 'molten-glass').rect(x+10, y-h+14, w-20, 9, 'ladle-lining').rect(x+14, y-h+26, w-28, 4, 'firebrick').rect(x+w//2-4, y-h-14, 9, 14, SCORED).rect(x+4, y-3, w-8, 3, INK); display(d, x+8, y-13, 14, 7, AMBER, x); return d
def welder(d, x, y): arm(d, x, y, [(x-9, y-38), (x+18, y-54), (x+38, y-32)], BRASS, STEEL, 10); d.rect(x+37, y-27, 2, 6, SHEET).rect(x+37, y-21, 3, 2, WHITE).rect(x+35, y-20, 7, 1, AMBER).rect(x+34, y-22, 1, 1, AMBER).rect(x+43, y-24, 1, 1, AMBER).rect(x+41, y-18, 1, 1, AMBER); bench(d, x+20, y, 40, 18, SCORED, 'bloom-steel'); return d
def gyro(d, x, y, r): c = y-r-8; ring(d, x, c, r, 2); d.ell(x, c, r*.42, r-1, SHEET, inner=.72).ell(x, c, r-1, r*.35, 'zinc-sheet', inner=.74); ball(d, x, c, r*.36, r*.36, BRASS); d.rect(x-1, c+r, 3, 5, SCORED).rect(x-6, y-3, 13, 3, SCORED); return d
def shelfware(d, x, y, w, seed):
    """instruments put away on a shelf at row y"""
    r = rng(seed); q = x+4
    while q < x+w-16:
        k = int(r.integers(5))
        if k == 0: gyro(d, q+8, y, 8); q += 20
        elif k == 1: tube(d, [(q, y-8), (q+22, y-8)], 9, BRASS, collar=8); d.rect(q+3, y-3, 2, 3, SCORED).rect(q+17, y-3, 2, 3, SCORED); q += 27
        elif k == 2: ball(d, q+7, y-8, 7, 7, CHROME); d.rect(q+3, y-2, 9, 2, SCORED); q += 18
        elif k == 3: box(d, q, y-13, 18, 13, 'bloom-steel', AMBER); d.rect(q+7, y-9, 8, 5, SMOKED); q += 22
        else: d.poly([(q+1, y), (q+6, y-17), (q+9, y-17), (q+14, y)], 'zinc-sheet').rect(q+5, y-20, 5, 4, 'copper'); q += 19
    return d
def shelves(m, x, y, w, rows, pitch, seed):
    m.B.rect(x, y-rows*pitch-8, w, rows*pitch+8, BLACKOUT)
    for i in range(rows): f = y-3-i*pitch; m.B.rect(x, f, w, 3, 'zinc-sheet').rect(x, f, w, 1, SHEET); m.D.rect(x+3, f-pitch+4, w-6, 1, WHITE); shelfware(m.D, x, f, w, seed+i)
    return m


def cleanroom(m, x, y, w, h, c=16, tubes=None, wall='enamel-steel@enamel-cream', t=7):
    """an eight-sided window into a ceramic room"""
    b, d = m.B, m.D; panels(b, x, y, w, h, wall, 'zinc-sheet', 40, 0); b.rect(x, y, w, 9, INK).rect(x, y+h-14, w, 14, TILE).rect(x, y+h-15, w, 1, SHEET).rect(x, y+h-5, w, 5, SCORED); inset(m, x, y, w, h, c, 1, STONE, 'gypsum-board'); bezel(b, x, y, w, h, c, t, STONE[::-1][:5]); [tubelight(d, q, y+6, 34) for q in (tubes if tubes is not None else range(x+c+4, x+w-c-34, 58))]; return m
def shop(m, x, y, w, h, tubes=None, wall=None, tint=AMBER): return works(m, x, y, w, h, wall, tubes, tint)


def structure(m):
    p = m.P; p.rect(0, GROUND, W, H-GROUND, SOOT).rect(0, GROUND, W, 2, LIP).rect(0, GROUND+2, W, 1, INK).rect(0, GROUND+3, W, 9, ALLOY)
    walk(m, [(0, 90), (60, 90), (108, 42), (640, 42), (694, 92), (952, 92), (994, 126), (1560, 126), (1636, 52), (2048, 52)], 13)
    walk(m, [(0, 206), (60, 206), (92, 236), (600, 236), (634, 206), (970, 206)], 13)
    for pts in ([(0, 438), (46, 438), (90, 398), (170, 398), (222, 350), (330, 350)], [(0, 640), (40, 640), (90, 592), (170, 592), (206, 560), (330, 560)], [(84, 690), (220, 690), (272, 740), (330, 740)], [(0, 806), (90, 806), (134, 850), (640, 850), (668, 872), (1800, 872), (1838, 838), (2048, 838)]): walk(m, pts)
    for pts, k in (([(446, 322), (650, 322), (676, 300), (970, 300)], 11), ([(446, 412), (620, 412), (656, 446), (970, 446)], 15), ([(446, 520), (600, 520), (638, 556), (690, 556)], 11), ([(446, 622), (560, 622), (604, 664), (970, 664)], 13), ([(446, 730), (640, 730), (682, 770), (970, 770)], 11)): walk(m, pts, k)
    for pts in ([(1550, 236), (1740, 236), (1768, 262), (2048, 262)], [(1550, 372), (1892, 372), (1936, 330), (2048, 330)], [(1550, 494), (1880, 494), (1928, 540), (2048, 540)], [(1550, 616), (1868, 616), (1904, 650), (2048, 650)], [(1550, 730), (1756, 730), (1798, 770), (2048, 770)]): walk(m, pts)
    # the well: a cast frame on two legs, rails and bridges inside it
    o = dict(body=ALLOY); post(p, 1226, 820, GROUND, 14, ALLOY); post(p, 1452, 820, GROUND, 14, ALLOY)
    bezel(p, 956, 137, 604, 694, 88, 34, STONE); bezel(p, 962, 143, 592, 682, 85, 10, STONE[:4])
    for x, y in ((956, 330), (956, 560), (1526, 330), (1526, 560)): p.rect(x, y, 34, 22, SCORED).rect(x, y, 34, 2, LIP).rect(x, y+20, 34, 2, INK); [p.rect(q, y+8, 4, 4, SHEET) for q in (x+7, x+22)]
    for x in (990, 1512): p.rect(x, 250, 14, 6, SCORED)
    # The top deck is the trunk. A shaft at x 910 lets the fabrication side and the well down from it; everything east of that cut stands
    # on the well's right jamb and legs, everything west of it on the shaft piers at 330 and 446.
    pier(m, 330, 0, 42, doors=(42,), cap=False, **o); pier(m, 446, 0, 42, doors=(42,), cap=False, **o); pier(m, 1240, 0, 126, doors=(126,), **o)
    pier(m, 330, 236, GROUND, doors=(850,), shuts=(350, 560, 740, GROUND), **o); pier(m, 446, 236, GROUND, shuts=(322, 412, 520, 622, 730, 850, GROUND), **o); pier(m, 636, 60, 220, shuts=(206,), cap=False, **o)
    pier(m, 896, 92, GROUND, doors=(206, 446, 664, 872), shuts=(300, 770, GROUND), **o); pier(m, 760, 92, 206, doors=(206,), **o); pier(m, 780, 206, 300, doors=(300,), **o);
    pier(m, 560, 850, GROUND, shuts=(GROUND,), **o); pier(m, 832, 872, GROUND, shuts=(GROUND,), **o); m.bulk += [(1226, 1240, 872), (1226, 1240, GROUND), (1452, 1466, 872), (1452, 1466, GROUND)]
    pier(m, 1566, 137, GROUND, doors=(872,), shuts=(236, 372, 494, 616, 730, GROUND), **o); pier(m, 1800, 262, 372, doors=(372,), **o); pier(m, 1720, 616, 730, doors=(730,), **o); pier(m, 1840, 838, GROUND, doors=(GROUND,), **o)
    for x, y, n, s in ((344, 249, 26, 1), (446, 861, 26, -1), (1580, 383, 22, 1), (1580, 627, 22, 1), (330, 361, 22, -1)): knee(p, x, y, n, s)
    # the door through the well jamb, level with the hall on one side and the bridge on the other
    portal(m, 956, 664, 34)
    # inspection bridges. Each stops at an end post with a lamp on it
    for pts, x, n, s in (([(1030, 400), (1152, 400)], 990, 0, 1), ([(990, 664), (1152, 664)], 990, 40, 1), ([(1384, 588), (1526, 588)], 1526, 0, -1), ([(1410, 352), (1498, 352)], 1526, 0, -1)): walk(m, pts, 14, every=40); (knee(p, x, pts[0][1]+14, n, s, 8) if n else None)
    for x, y, s in ((1152, 400, 1), (1152, 664, 1), (1384, 588, -1), (1410, 352, -1), (1030, 400, -1), (1498, 352, 1)): overlook(m, x, y, s, 14)
    # The two upper bridges hang from the crane rail, clear of the jambs, so there is a way up behind each of them
    for x, y in ((1036, 400), (1142, 400), (1416, 352), (1488, 352)): p.rect(x, 268, 4, y-266, SCORED).rect(x, 268, 1, y-266, SHEET)
    for x, y0, y1, s in ((990, 414, 470, 1), (1526, 366, 576, -1)): [ledge(p, x, y, s) for y in range(y0, y1, 28)]
    ladder(m.D, 1008, 390, 482); ladder(m.D, 1508, 342, 588); ladder(m.D, 698, 546, 664); ladder(m.D, 66, 680, 806); ladder(m.D, 1108, 582, 664)
    # the shutter's tray: cast, buffered, clear over the bridge
    p.poly([(990, 592), (1100, 592), (1100, 600), (1062, 606), (1012, 622), (990, 622)], CAST).rect(990, 592, 110, 2, 'reinforced-concrete@concrete-worn').rect(1042, 584, 5, 8, SCORED).rect(1092, 584, 5, 8, SCORED); [p.rect(x, 589, 8, 3, 'rubber') for x in (1050, 1062, 1074)]; m.D.rect(1046, 595, 40, 4, HAZ)
    # ways down
    for x0, x1, y, t, to, x, s in ((14, 40, 90, 13, 206, 0, 1), (14, 40, 438, 11, 640, 0, 1), (14, 40, 806, 11, GROUND, 0, 1), (298, 324, 560, 11, 740, 330, -1),
            (914, 940, 92, 13, 206, 910, 1), (914, 940, 206, 13, 300, 910, 1), (914, 940, 300, 11, 446, 910, 1), (914, 940, 446, 15, 664, 910, 1), (914, 940, 872, 11, GROUND, 910, 1), (800, 826, 872, 11, GROUND, 832, -1), (464, 490, 850, 11, GROUND, 460, 1),
            (2018, 2044, 52, 13, 262, 2048, -1), (1584, 1610, 236, 11, 372, 1580, 1), (2018, 2044, 330, 11, 540, 2048, -1), (1584, 1610, 494, 11, 616, 1580, 1), (2018, 2044, 650, 11, 770, 2048, -1), (2018, 2044, 838, 11, GROUND, 2048, -1),
            (1422, 1448, 797, 36, GROUND, 1452, -1)):
        way_down(m, x0, x1, y, t, to, steps=rungs(y+t, to), side=x)
    for x0, x1, y, t, to in ((112, 138, 236, 13, 398), (700, 726, 206, 13, 300), (800, 826, 770, 11, 872)): way_down(m, x0, x1, y, t, to)
    way_down(m, 1616, 1642, 730, 11, 872, hang=True); way_down(m, 646, 672, 664, 13, 744, hang=True)
    for y in (273, 419): ledge(p, 956, y, -1)              # past the doors at 896 the holds change sides
    p.rect(944, 188, 12, 18, CAST).rect(944, 188, 12, 2, CHEQUER); mast(m, 944, 461, 636, -1, 138); ledge(p, 1452, 834, -1)
    mast(m, 144, 249, 370, -1); mast(m, 732, 219, 272, -1, 18); mast(m, 686, 567, 646, 1, 18); mast(m, 84, 701, 780, -1, 18); p.rect(1096, 600, 3, 34, 'aluminium-panel@aluminium-sheet'); ledge(p, 1099, 630, 1); mast(m, 832, 781, 838, -1, 18); mast(m, 1140, 678, 772, -1); mast(m, 1392, 602, 770, 1)
    ledge(p, 990, 556, 1); p.rect(1028, 520, 14, 4, CHEQUER).rect(1024, 518, 6, 6, SCORED)
    # travelling bridge and hoist
    p.rect(1004, 244, 508, 26, 'bloom-steel').rect(1004, 244, 508, 3, SHEET).rect(1004, 266, 508, 4, INK).rect(1004, 253, 508, 2, 'zinc-sheet'); [p.rect(x, 249, 3, 15, INK) for x in range(1030, 1500, 34)]; [p.rect(x, 240, 26, 34, SCORED).rect(x, 240, 26, 2, LIP) for x in (1004, 1486)]
    p.rect(1222, 234, 76, 46, 'zinc-sheet').rect(1222, 234, 76, 3, SHEET).rect(1222, 276, 76, 4, INK).rect(1230, 244, 24, 22, SCORED).rect(1266, 244, 24, 22, SCORED).rect(1244, 280, 32, 14, SCORED).rect(1244, 280, 32, 1, LIP)
    cylinder(p, 1250, 352, 20, 60, CHROME, bands=(.3, .6)); p.rect(1242, 346, 36, 9, 'zinc-sheet').rect(1242, 346, 36, 2, SHEET)
    # lamp housing in the west jamb, and the shutter that hangs before it
    p.rect(990, 482, 34, 36, 'bloom-steel').rect(990, 482, 34, 2, SHEET).rect(990, 516, 34, 2, INK).rect(1024, 486, 4, 5, SCORED).rect(1024, 509, 4, 5, SCORED)
    p.rect(1064, 414, 5, 55, SIGNAL).rect(1064, 414, 1, 55, 'copper').rect(1058, 414, 17, 4, SCORED).rect(1060, 466, 13, 4, 'aluminium-panel@aluminium-sheet').rect(1060, 470, 13, 50, 'aluminium-panel@aluminium-sheet').rect(1060, 470, 2, 50, FROST).rect(1060, 492, 13, 9, HAZ).rect(1057, 517, 19, 4, 'aluminium-panel@aluminium-sheet').rect(1057, 520, 19, 1, 'rubber')
    return m


def prototype(m, x, y):
    """the thing they are building: a laced mast with foil sails and a round bus. It hangs from the hoist and touches nothing else"""
    p, d = m.P, m.D
    def edge(pts, m_): p.line(pts+[pts[0]], m_, 2)
    for a in (x-9, x+7): p.rect(a, y, 3, 318, 'zinc-sheet').rect(a, y, 1, 318, SHEET)
    for i in range(16): j = y+4+i*20; p.line([(x-7, j), (x+7, j+18)], 'aluminium-panel@aluminium-sheet', 2).rect(x-9, j-2, 19, 3, SCORED)
    # the middle bay of the mast is a glass core in metal rings. It carries what hangs below it and still lets the beam by
    p.rect(x-15, y+96, 31, 82, 0).rect(x-12, y+96, 25, 82, 'tempered-pane@tempered-clear'); [p.rect(x-15, y+j, 31, 4, 'zinc-sheet').rect(x-15, y+j, 31, 1, SHEET) for j in (94, 109, 122, 135, 148, 161, 175)]
    p.poly([(x-9, y-4), (x+10, y-4), (x+15, y+8), (x-14, y+8)], 'zinc-sheet').rect(x-14, y+8, 30, 4, 'copper-pipe@copper-run')
    for pts, m_ in (([(x-12, y+18), (x-12, y+92), (x-48, y+112), (x-44, y+46)], FROST), ([(x+13, y+14), (x+60, y+44), (x+52, y+100), (x+13, y+86)], FOIL), ([(x-12, y+186), (x-12, y+268), (x-60, y+250), (x-54, y+206)], 'solar-panel'), ([(x+13, y+178), (x+48, y+198), (x+62, y+256), (x+13, y+244)], FROST), ([(x-12, y+274), (x-12, y+300), (x-40, y+306), (x-46, y+268)], FROST), ([(x+13, y+252), (x+52, y+266), (x+42, y+302), (x+13, y+300)], 'copper@copper-roll')):
        p.poly(pts, m_); cx, cy = np.mean(pts, 0); [p.line([(cx+(q[0]-cx)*f, cy+(q[1]-cy)*f) for q in pts+[pts[0]]], 'zinc-sheet', 1) for f in (.62,)]; edge(pts, SHEET); [p.line([(cx, cy), q], 'zinc-sheet', 1) for q in pts]; p.rect(cx-2, cy-2, 5, 5, GOLDFOIL)
    for j, s in ((56, -1), (52, 1), (226, -1), (212, 1), (284, -1), (276, 1)): p.rect(x+(9 if s > 0 else -13), y+j, 5, 5, SCORED)
    ball(p, x+.5, y+306, 25, 18, CHROME); p.rect(x-25, y+303, 51, 5, GOLDFOIL).rect(x-25, y+303, 51, 1, 'gypsum-board'); [p.rect(x-20+k*10, y+311, 5, 5, INK) for k in range(5)]; p.poly([(x-10, y+322), (x+11, y+322), (x+16, y+336), (x-15, y+336)], 'copper'); [pilot(d, x+a, y+b) for a, b in ((-2, 40), (1, 140), (-2, 236))]; [d.rect(x-20+k*10, y+311, 5, 5, AMBER) for k in (1, 3)]
    return m


def well(m):
    b, d, p = m.B, m.D, m.P; infill(m, 956, 137, 604, 735, 80); b.poly(octagon(972, 153, 572, 664, 80), BLACKOUT)
    for x in range(1000, 1530, 58): b.rect(x, 170, 50, 620, 'cladding-panel@cladding-slate' if (x//58) % 3 == 0 else 'reinforced-concrete@concrete-seam').rect(x, 170, 1, 620, SCORED); [b.rect(x+4, y, 3, 3, SCORED) for y in range(196, 780, 58)]
    for y in range(226, 790, 116): b.rect(990, y, 536, 2, INK)
    for x, w, r in ((1040, 14, DARK), (1062, 8, COPPER), (1452, 10, COPPER), (1474, 17, DARK)): tube(b, [(x, 160), (x, 800)], w, r[:4], collar=76)
    k = np.zeros(b.a.shape, bool); yy, xx = np.mgrid[0:H, 0:W]; k[137:831, 956:1560] = True; out = k & ((xx-956+yy-137 < 100) | (1560-xx+yy-137 < 100) | (1560-xx+831-yy < 100) | (xx-956+831-yy < 100)); b.a[out] = 0
    prototype(m, 1259, 355); d.rect(1412, 270, 17, 4, SCORED).rect(1414, 274, 13, 2, WHITE)
    # guy chains and loose hooks
    for x, y in ((1022, 330), (1498, 330)): d.rect(x-1, 270, 1, y-270, 'zinc-sheet').rect(x+2, 270, 1, y-270, 'zinc-sheet'); d.rect(x-5, y, 12, 14, YEL if x < 1200 else 'zinc-sheet').line([(x, y+14), (x, y+21), (x+5, y+23), (x+6, y+18)], SHEET, 2)
    sag(d, 1298, 262, 1480, 274, 26, 'copper'); sag(d, 1298, 266, 1470, 274, 40, INK); sag(d, 1240, 290, 1146, 396, 12, 'copper')
    # plinth on its isolators
    p.rect(1120, 756, 278, 41, 'bloom-steel').rect(1120, 756, 278, 3, SHEET).rect(1120, 793, 278, 4, INK).rect(1150, 738, 218, 10, 'zinc-sheet').rect(1150, 738, 218, 2, SHEET).rect(1190, 726, 138, 12, SCORED).rect(1190, 726, 138, 2, LIP); [p.rect(x, 748, 16, 8, SCORED) for x in range(1158, 1350, 36)]
    for x in range(1130, 1390, 37): cylinder(p, x, 790, 22, 26, BRASS if x % 2 else CHROME, bands=(.4,))
    [pilot(d, x, 731, AMBER) for x in (1204, 1259, 1312)]; p.rect(1096, 784, 320, 13, ALLOY).rect(1096, 784, 320, 2, LIP)
    fill(m, 1016, 797, ('desk', 48, AMBER), ('cab', 20, 42)); display(d, 1100, 378, 16, 11, AMBER, 3); d.rect(1107, 391, 2, 9, SCORED); display(d, 1440, 566, 16, 11, AMBER, 5); d.rect(1447, 579, 2, 9, SCORED); fill(m, 1040, 400, ('cab', 18, 30, STEEL, 1, AMBER)); fill(m, 1470, 352, ('cab', 18, 30))
    for x, y in ((1090, 416), (1104, 680), (1440, 604), (1462, 368)): bulkhead(d, x, y, AMBER)
    d.rect(1190, 178, 138, 3, SCORED); tubelight(d, 1238, 172, 44); d.rect(1020, 494, 5, 12, WHITE); fan(d, 1100, 208, 22); fan(d, 1416, 208, 22); return m


def ceramics(m):
    """the cleanroom block: one enamelled hull with windows cut in it"""
    b, d, p = m.B, m.D, m.P; infill(m, 0, 0, 640, 236, 71); infill(m, 640, 0, 330, 206, 72); b.poly([(92, 236), (92, 74), (112, 53), (600, 53), (632, 84), (632, 206), (600, 236)], 'gypsum-board')
    for x in range(120, 630, 46): b.rect(x, 53, 1, 183, 'zinc-sheet')
    for y in (98, 142, 190): b.rect(92, y, 540, 1, 'zinc-sheet')
    r = rng(2); [b.rect(int(r.integers(96, 610)), int(r.integers(60, 220)), int(r.integers(8, 30)), 1, 'reinforced-concrete@concrete-worn') for _ in range(50)]
    cleanroom(m, 104, 128, 146, 102, 18); fill(m, 120, 225, ('cab', 20, 44, WHITEWARE), ('bench', 40)); stepper(d, 190, 225, 48, 48)
    cleanroom(m, 262, 76, 196, 154, 26, tubes=(296, 382), t=9); b.rect(276, 100, 168, 100, 'dark-glass@glass-float'); arm(d, 306, 216, [(296, 160), (336, 138), (346, 164)], WHITEWARE, CHROME, 14); arm(d, 414, 216, [(424, 160), (384, 138), (374, 164)], WHITEWARE, CHROME, 14); cylinder(d, 332, 216, 56, 24, CHROME, bands=(.3, .7)); d.rect(338, 189, 44, 3, SHEET).rect(346, 187, 28, 2, 'dark-glass@glass-lit-cool').rect(358, 178, 4, 9, WHITE)
    cleanroom(m, 474, 60, 142, 76, 16, t=6); fill(m, 492, 131, ('scopes', 50), ('cab', 18, 40, WHITEWARE), ('slab', 16, 38, BONE)); cleanroom(m, 474, 148, 142, 84, 16, t=6); fill(m, 490, 227, ('lockers', 50, 40, BONE), ('slide', 34, 44))
    room(m, 'works', 4, 82, 118, 206, c=10, tubes=(22,)); fill(m, 10, 206, ('stores', 54, 2)); room(m, 'works', 150, 320, 0, 42, c=0, tubes=(170, 250)); fill(m, 160, 42, ('rack', 48, 34), ('stores', 60, 1)); room(m, 'lab', 470, 620, 0, 42, c=0); fill(m, 480, 42, ('bench', 60), ('desk', 46))
    # white rooms on to the well
    room(m, 'lab', 706, 834, 14, 92, ('scopes', 50), ('desk', 46), c=14); room(m, 'works', 856, 940, 20, 92, ('slab', 20, 40), ('stores', 40, 2), c=12, tubes=(880,))
    room(m, 'lab', 652, 756, 112, 206, c=14); chamber(d, 690, 206, 20); fill(m, 722, 206, ('cab', 18, 42, WHITEWARE)); room(m, 'lab', 782, 938, 112, 206, c=14); fill(m, 792, 206, ('desk', 50)); column(d, 852, 206); fill(m, 914, 206, ('cab', 16, 46, WHITEWARE))
    infill(m, 970, 0, 590, 126, 73); room(m, 'lab', 1006, 1232, 26, 126, c=16, tubes=(1030, 1100, 1170)); vac(d, 1020, 126, 90, 30); fill(m, 1122, 126, ('rack', 34, 48)); column(d, 1162, 126, 58, CYAN); room(m, 'lab', 1262, 1400, 26, 126, c=16, tubes=(1284, 1344)); dewar(d, 1276, 126, 30, 60); dewar(d, 1312, 126, 30, 60, AMBER); fill(m, 1350, 126, ('slide', 34, 46)); room(m, 'works', 1420, 1552, 44, 126, ('pump', 44), ('valves', 48, 42), c=12, tubes=(1440, 1500))
    return m


def west(m):
    b, d, p = m.B, m.D, m.P; infill(m, 0, 217, 330, 787, 74); [tube(d, pts, w, CHROME, 34, collar=90) for pts, w in (([(30, -10), (30, 270), (92, 330), (92, 470)], 30), ([(96, 236), (96, 272), (30, 350), (30, 730), (70, 780), (190, 780), (222, 806), (222, 850)], 30), ([(66, 236), (66, 700), (110, 748), (332, 748)], 19))]
    room(m, 'works', 196, 322, 268, 350, ('rack', 34), ('slab', 20, 40), ('stores', 40, 2), c=12, tubes=(214, 276)); room(m, 'works', 112, 322, 438, 560, c=16, tubes=(140, 210, 270)); mill(d, 210, 560, 76, 62); fill(m, 296, 560, ('cab', 18, 40, BRASS)); cylinder(d, 130, 592, 44, 58, CHROME, 14, bands=(.4,)); tube(d, [(152, 530), (152, 508), (240, 508), (240, 498)], 9, COPPER, 8, collar=30)
    room(m, 'works', 112, 322, 598, 690, c=0, tubes=(130, 200)); b.rect(224, 598, 98, 142, PLATES[1]); mill(d, 116, 690, 66, 52); fill(m, 190, 690, ('stores', 30, 2)); fill(m, 280, 740, ('slab', 22, 42)); tubelight(d, 270, 640, 28, AMBER)
    room(m, 'works', 140, 322, 770, 850, c=12, tubes=(240, 286)); fill(m, 236, 850, ('stores', 74, 2)); lift(m, 345, 247, 850, (420, 640), 50, 'zinc-sheet'); lift(m, 396, 247, 850, (560,), 50, 'zinc-sheet')
    return m


def hall(m):
    """the assembly hall: two storeys of height, a runway under its roof, the next mast on its stand and a sail frame going across"""
    b, d, p = m.B, m.D, m.P; panels(b, 700, 461, 256, 203, PLATES[1], INK, 52, 50); b.rect(700, 461, 256, 9, INK).rect(700, 652, 256, 12, SCORED); [b.rect(x, 470, 7, 182, SCORED) for x in (760, 826)]; b.poly([(704, 470), (720, 470), (704, 486)], SCORED)
    # a tall window on to the shaft and the well jamb behind it, so the two spaces read as one line
    b.rect(912, 470, 44, 194, BLACKOUT); [b.rect(912, y, 44, 1, SCORED) for y in range(490, 660, 34)]
    p.rect(716, 474, 176, 7, YEL).rect(716, 474, 176, 1, LIP).rect(716, 479, 176, 2, 'bronze'); [p.rect(x, 461, 8, 13, SCORED) for x in (728, 800, 876)]
    p.rect(816, 481, 26, 8, SCORED).rect(822, 489, 2, 22, SHEET).rect(834, 489, 2, 22, SHEET)
    # the sail frame on the hoist: open ribs, one panel of foil on
    f = [(804, 511), (854, 511), (864, 556), (848, 594), (806, 584)]; p.line(f+[f[0]], 'zinc-sheet', 3); c = np.mean(f, 0); [p.line([tuple(c), q], 'zinc-sheet', 2) for q in f]; p.poly([f[0], f[1], tuple(c)], FOIL); p.rect(c[0]-3, c[1]-3, 7, 7, GOLDFOIL)
    # the mast on its stand, half its bays laced
    d.rect(712, 648, 104, 5, SCORED).rect(712, 648, 104, 1, SHEET); [d.rect(x, 653, 6, 11, 'bloom-steel') for x in (720, 762, 802)]
    for y in (620, 634): d.rect(716, y, 98, 3, 'zinc-sheet').rect(716, y, 98, 1, SHEET)
    [d.line([(716+i*14, 634), (730+i*14, 622)], 'aluminium-panel@aluminium-sheet', 2) for i in range(4)]; [d.rect(x, 618, 3, 30, SCORED) for x in (716, 758, 800)]; ball(d, 822, 632, 12, 14, CHROME); d.rect(812, 630, 22, 4, GOLDFOIL)
    welder(d, 742, 618) if False else None; arm(d, 836, 664, [(828, 626), (806, 600), (786, 612)], BRASS, STEEL, 10); d.rect(784, 616, 3, 3, WHITE).rect(781, 619, 8, 1, AMBER)
    [tubelight(d, x, 482, 44, WHITE) for x in (736, 852)]; pendant(d, 772, 481, 74, AMBER); fill(m, 846, 664, ('cab', 16, 42, STEEL, 2)); return m


def fabrication(m):
    b, d, p = m.B, m.D, m.P; infill(m, 460, 217, 500, 633, 75)
    room(m, 'works', 470, 600, 254, 322, ('lockers', 38), ('stores', 50, 2), c=10, tubes=(490, 550)); room(m, 'lab', 650, 770, 226, 300, ('bench', 48), ('slide', 32, 44), c=12); room(m, 'lab', 800, 946, 226, 300, c=12); fill(m, 812, 300, ('sink', 30)); vac(d, 850, 300, 84, 26)
    room(m, 'works', 466, 610, 338, 412, c=12, tubes=(484, 550)); mill(d, 474, 412, 62, 54); mill(d, 544, 412, 56, 50); room(m, 'lab', 690, 948, 326, 446, c=18, tubes=(716, 790, 870)); stepper(d, 706, 446, 92, 72); stepper(d, 806, 446, 70, 62)
    room(m, 'works', 466, 596, 430, 520, c=12, tubes=(486, 548), wall='industrial-brick@brick-firebox'); kiln(d, 476, 520, 52, 58); kiln(d, 536, 520, 48, 50); hall(m)
    room(m, 'works', 466, 560, 540, 622, c=12, tubes=(490,)); mill(d, 474, 622, 70, 54); room(m, 'works', 574, 684, 574, 664, c=12, tubes=(600,)); lathe(d, 574, 664, 62)
    room(m, 'works', 466, 640, 646, 730, c=12, tubes=(486, 560)); fill(m, 474, 730, ('valves', 54, 46), ('pump', 46), ('xfmr', 40)); room(m, 'works', 690, 948, 684, 770, c=14, tubes=(712, 790, 870)); fill(m, 700, 770, ('rack', 48, 50), ('desk', 40, AMBER))
    room(m, 'works', 466, 660, 754, 850, c=12, tubes=(490, 600)); fill(m, 474, 850, ('drum', 26, 40, COPPER), ('drum', 26, 48, CHROME), ('drum', 26, 40, STEEL), ('stores', 70, 3)); room(m, 'works', 690, 948, 788, 872, c=12, tubes=(716, 890), wall='steel-plate@steel-splice'); fill(m, 700, 872, ('xfmr', 44), ('xfmr', 44), ('valves', 64, 44), ('stores', 52, 2))
    [bulkhead(d, x, y) for x, y in ((640, 533), (590, 634), (664, 744), (930, 240), (930, 470), (930, 560))]; return m


def optics(m):
    """black baffles, one long table, and light that has been told where to go"""
    b, d, p = m.B, m.D, m.P; infill(m, 1560, 0, 488, 52, 79); room(m, 'works', 1660, 1780, 0, 52, c=0, tubes=(1690,)); fill(m, 1670, 52, ('rack', 48, 38), ('stores', 40, 1)); room(m, 'lab', 1860, 2000, 0, 52, c=0); fill(m, 1870, 52, ('bench', 50), ('scopes', 50)); b.rect(1588, 63, 460, 199, BLACKOUT); [b.poly([(x, 63), (x+26, 63), (x+8, 104), (x-18, 104)], CARBON) for x in range(1610, 2040, 40)]; [b.rect(x, 104, 2, 158, SOOT) for x in range(1610, 2040, 40)]; b.rect(1588, 63, 460, 6, INK)
    slabtable(d, 1610, 236, 122, 26); slabtable(d, 1790, 262, 236, 30)
    # source, expander, splitter, then the long arm to the great ring
    box(d, 1614, 178, 34, 16, 'bloom-steel', AMBER, 210); d.rect(1648, 184, 4, 5, SCORED); lens(d, 1666, 186, 18, 210); lens(d, 1700, 186, 30, 210); lens(d, 1722, 186, 22, 210)
    for x, h in ((1806, 26), (1836, 38), (1902, 24)): lens(d, x, 186, h, 232)
    d.poly([(1866, 176), (1884, 176), (1884, 196), (1866, 196)], 'zinc-sheet').line([(1867, 195), (1883, 177)], 'frosted-glass', 2).rect(1874, 196, 3, 36, 'zinc-sheet'); d.ell(1990, 174, 11, 40, SHEET).ell(1990, 174, 8, 37, BLACKOUT).ell(1990, 174, 7, 35, 'frosted-glass', inner=.86); d.rect(1988, 212, 5, 20, SCORED); box(d, 1934, 214, 28, 18, 'bloom-steel', AMBER)
    d.rect(1652, 186, 214, 1, RED).rect(1884, 186, 98, 1, RED).rect(1875, 104, 1, 72, RED).rect(1870, 98, 12, 6, SCORED); [bulkhead(d, x, 70, RED) for x in (1650, 2010)]
    display(d, 1764, 212, 16, 11, AMBER, 7); d.rect(1771, 225, 2, 24, SCORED); return m


def east(m):
    b, d, p = m.B, m.D, m.P; infill(m, 1580, 262, 468, 742, 76)
    room(m, 'works', 1586, 1640, 290, 372, c=10, tubes=(1602,)); fill(m, 1614, 372, ('slab', 20, 42)); room(m, 'lab', 1650, 1794, 262, 372, c=16, tubes=(1676, 1740)); vac(d, 1662, 372, 96, 34); fill(m, 1766, 372, ('cab', 18, 46, WHITEWARE)); room(m, 'lab', 1822, 1900, 292, 372, c=12, tubes=(1842,)); fill(m, 1830, 372, ('slide', 34, 46), ('cab', 16, 40, WHITEWARE)); room(m, 'works', 1950, 2044, 274, 330, c=0, tubes=(1980,)); fill(m, 1956, 330, ('stores', 70, 2))
    room(m, 'lab', 1590, 1862, 394, 494, c=18, tubes=(1616, 1690, 1764)); vac(d, 1616, 494, 90, 40); chamber(d, 1744, 494, 25); vac(d, 1786, 494, 62, 26, 2); tube(d, [(1936, 346), (1936, 420), (1990, 474), (1990, 540)], 26, CHROME, 30, collar=60); tube(d, [(1974, 346), (1974, 400), (2024, 452), (2024, 540)], 20, CHROME, 30, collar=60)
    room(m, 'lab', 1590, 1700, 512, 616, c=16, tubes=(1614,)); dewar(d, 1602, 616, 38, 72); dewar(d, 1646, 616, 38, 72, AMBER); room(m, 'lab', 1716, 1862, 522, 616, c=14, tubes=(1734, 1800)); column(d, 1728, 616, 62); fill(m, 1792, 616, ('scopes', 50)); room(m, 'works', 1936, 2044, 560, 650, c=12, tubes=(1960,)); fill(m, 1944, 650, ('rack', 48, 52), ('slab', 20, 40))
    room(m, 'works', 1590, 1710, 640, 730, c=12, tubes=(1614, 1670)); fill(m, 1654, 730, ('rack', 48, 54)); room(m, 'works', 1826, 2044, 672, 770, c=16, tubes=(1850, 1920, 1990)); fill(m, 1838, 770, ('xfmr', 44), ('xfmr', 44), ('rack', 64, 54)); room(m, 'works', 1738, 1792, 640, 730, c=10, tubes=(1752,)); fill(m, 1744, 730, ('bottles', 36))
    room(m, 'works', 1590, 1780, 754, 872, c=16, tubes=(1614, 1690, 1740)); press(d, 1606, 872, 50, 70); fill(m, 1666, 872, ('lockers', 38), ('stores', 60, 3))
    tube(d, [(2060, 806), (1900, 806), (1870, 826), (1800, 826), (1773, 806), (1773, 748)], 26, CHROME, 26, collar=70); return m


def vaults(m):
    b, d, p = m.B, m.D, m.P; infill(m, 0, 861, W, 143, 77)
    tube(d, [(-10, 878), (54, 878), (84, 910), (84, 1010)], 28, CHROME, 30, collar=60); room(m, 'works', 120, 322, 884, GROUND, c=16, tubes=(150, 220, 280)); fill(m, 132, GROUND, ('rack', 32, 60)); vac(d, 172, GROUND, 96, 34, ramp=BRASS); fill(m, 282, GROUND, ('slab', 24, 48)); room(m, 'works', 350, 440, 890, GROUND, c=14, tubes=(376,)); fill(m, 356, GROUND, ('xfmr', 40), ('stores', 30, 3))
    room(m, 'works', 470, 550, 890, GROUND, c=14, tubes=(494,)); fill(m, 478, GROUND, ('drum', 28, 56, CHROME), ('cab', 24, 48, BRASS)); infill(m, 580, 883, 250, 121, 78); blastdoor(m, 640, GROUND, 116, 98); tubelight(d, 680, 886, 40)
    # the reference collection: instruments no longer in use, kept lit
    bezel(b, 910, 884, 316, 120, 22, 12, STONE, BLACKOUT); shelves(m, 950, 994, 122, 2, 46, 5); shelves(m, 1086, 994, 122, 2, 46, 9); [tubelight(d, x, 884, 50) for x in (980, 1120)]
    b.rect(1254, 883, 284, 121, PLATES[1]); [rack(d, x, GROUND, 4, 78, x) for x in (1256, 1328)]; fill(m, 1482, GROUND, ('xfmr', 44)); [tubelight(d, x, 884, 26, AMBER) for x in (1284, 1356, 1428)]; cables(d, [(1270, 912), (1530, 912)], 5)
    room(m, 'works', 1590, 1700, 890, GROUND, c=14, tubes=(1616, 1664)); fill(m, 1598, GROUND, ('rack', 48, 66), ('cab', 28, 60)); room(m, 'works', 1716, 1830, 890, GROUND, c=14, tubes=(1750,)); fill(m, 1724, GROUND, ('slab', 26, 50), ('stores', 60, 3)); tube(d, [(2060, 880), (1920, 880), (1890, 910), (1890, 1010)], 30, CHROME, 30, collar=60); room(m, 'works', 1926, 2044, 906, GROUND, c=14, tubes=(1960,)); fill(m, 1934, GROUND, ('drum', 30, 60, COPPER), ('stores', 60, 3)); return m


def draw():
    m = Map('instrumentwells', 'R&D Department · Instrument Wells', W, H, version=2); m.fog, m.par, m.view = .30, .10, [780, 130, 960, 540]
    m.about = 'Blast the orange rod at 1066,440 with radius 5: the shutter drops and the well lamp crosses the prototype.'
    m.lighting = LIT | dict(ambient=.40, haze=.3, shafts=1.)
    hull(m); structure(m); ceramics(m); west(m); fabrication(m); optics(m); east(m); vaults(m); well(m); settle(reopen(m))
    m.keep_walls = [[1036, 404, 200, 200]]          # the wall the beam falls on, behind the shutter
    m.lights = [light('spot', 1030, 500, 0, spread=30, reach=700, falloff=.1, soft=.02, strength=4.0, colour='eaf4ff', name='Well lamp behind shutter'),
                light('spot', 1420, 272, 121, spread=44, reach=470, falloff=.45, soft=.25, strength=1.9, colour='ffdcae', name='Bridge work light', mounted=True),
                light('projector', 1660, 186, 0, spread=5, reach=390, falloff=.1, soft=.02, strength=3.2, colour='ff2a1c', shadows=False, name='Alignment beam'),
                light('spot', 360, 90, 90, spread=110, reach=150, strength=1.2, soft=.5, colour='ffffff', name='Cleanroom fill'),
                light('spot', 786, 618, 270, spread=200, reach=120, strength=1.5, soft=.4, colour='ffb45a', name='Welding flare'),
                light('spot', 758, 490, 72, spread=70, reach=230, strength=1.5, soft=.3, falloff=.4, colour='fff0d8', name='Hall work light', mounted=True),
                light('spot', 1039, 890, 90, spread=140, reach=150, strength=1.0, soft=.4, colour='f0f4ff', name='Collection light')]
    return m


if __name__ == '__main__': print(save(draw()))
