"""Tide Mill. A header tank hangs over the sluice gallery on one breakable pin.

Run python tools/worlds/tidemill.py. P is the whole simulation. D is the
near dressing, B the walls of the mill and F the opposite bank. The numbered
collars and the mill's teeth are paint, never scripted triggers.
"""
import json
from math import cos, sin, pi

from kit import (AM, CY, DEEP, EDGE, FLAKE, HAZ, KILN, LED, MATTE,
                 OXIDE, PALE, SOOT, Map, Path, cable, crate, desk,
                 fan, ibeam, ladder, lampstrip, lattice, pipe, rail,
                 servers, sign, sky, tank, valve, write)
from overhang import city
from district_asset import adoption, place

SHEET = 'aluminium-panel@aluminium-sheet'
COIL = 'steel-plate@steel-rolled'
SPUN = 'brass-panel@brass-spun'
TEMPER = 'steel-plate@steel-temper'
ENAMEL = 'painted-steel@paint-enamel'
PANE = 'dark-glass@glass-float'
JADE = 'dark-glass@glass-jade'
TIDE = 'reinforced-concrete@concrete-seep'
BRICK = 'industrial-brick@brick-firebox'
OX = 'verdigris-copper'
W, H, GROUND = 2048, 1280, 1120
CROWN, VALVE, KEEL = (1024, 262), (1024, 498), (781, 828)
PUMPS = [(303, 1046), (1409, 371)]


def drum(p, x, y, radius, rim, spokes, hub):
    """Spoked flywheel. The dark field behind the rim shows through."""
    p.ell(x, y, radius, radius, rim, inner=.88)
    p.ell(x, y, radius-2, radius-2, SPUN, inner=.98)
    for i in range(10):
        a = .15 + pi * i / 5
        p.line([(x, y), (x+int((radius-2)*cos(a)), y+int((radius-2)*sin(a)))],
               spokes, max(2, radius//12))
    p.ell(x, y, radius//3, radius//3, rim).ell(x, y, radius//4, radius//4, hub)


def river(m):
    """The opposite bank stays visible when the near mill is torn open."""
    f = m.F
    sky(f, 0, H, ('obsidian', 'wrought-iron', 'blue-conifer', 'mangrove-tree',
                  'giant-redwood', 'broad-oak'), 407, 12)
    f.ell(1590, 245, 120, 120, 'bronze').ell(1590, 245, 108, 108, 'brass-panel')
    for i in range(8):
        f.rect(1420, 264+i*14, 300, 4+i, 'blue-conifer')
    city(f, 1060, 311, 170, 550, 'basalt-columns', (45, 125), .065)
    # The locks and old railway bridge read through gaps between the supports.
    for x in range(84, W+120, 316):
        f.rect(x, 708, 42, 370, SOOT)
        lattice(f, x-135, 699, x+174, 699, 24, MATTE, 3, 6)
        f.line([(x-132, 697), (x+20, 576), (x+174, 697)], SOOT, 9)
        for k in range(-5, 6):
            f.rect(x+20+24*k, 578+19*abs(k), 3, 120-19*abs(k), SOOT)
        f.rect(x+16, 575, 7, 4, 'brass-panel')
    f.rect(0, 1056, W, H-1056, 'blue-conifer')
    for x in range(2, W, 23):
        f.rect(x, 1060+x*11 % 65, 12+x % 16, 2, 'verdigris-copper')


def footing(m):
    p, b, d = m.P, m.B, m.D
    p.rect(0, GROUND, W, H-GROUND, DEEP)
    p.rect(0, 0, 8, H, DEEP).rect(W-8, 0, 8, H, DEEP)
    p.rect(0, GROUND, W, 20, TIDE)
    # Wet dock. A real basin, separated from the two lower service tunnels.
    for x in (8, 1328):
        p.rect(x, 962, 712, 158, SOOT)
        p.rect(x+20, 996, 666, 105, 0)
        p.rect(x, 962, 712, 14, PALE)
        b.rect(x, 956, 712, 210, TIDE)
        pipe(d, [(x+18, 1020), (x+697, 1020)], OX, 10, SPUN)
        for q in range(x+54, x+670, 113):
            p.rect(q, 994, 10, 108, KILN)
            lampstrip(d, q+18, 998, 22, CY)
            if q != 288:
                crate(p, q+20, 1101, 26, 24, FLAKE)
    p.rect(720, 1058, 608, 62, 'water')
    for x in (720, 1308):
        b.rect(x, 955, 20, 175, TIDE)
        for j in range(970, 1112, 12):
            d.rect(x+3, j, 13 if j % 24 == 10 else 6, 2, 'brass-panel')
    # The upper mill cantilevers off the west quay. Clear the pin and the
    # taller left dolphin takes the first impact, tipping the mill eastward.
    p.rect(730, 819, 22, 301, TIDE).rect(717, 819, 43, 20, PALE)
    ibeam(p, 749, 820, 67, 16, MATTE, COIL)
    p.line([(740, 858), (701, 971)], MATTE, 9)
    p.rect(815, 1093, 56, 27, TIDE).rect(824, 968, 38, 125, TIDE)
    p.rect(1195, 1073, 52, 47, TIDE)


def collar(m, point, digit):
    x, y = point
    m.P.rect(x-8, y-10, 16, 20, SPUN).rect(x-8, y-5, 16, 10, AM)
    top = y-35 if digit == 2 else y
    # The signs are fixed to the standing gantry and the west abutment.
    sign_top = 216 if digit == 1 else top
    m.D.rect(x-42, sign_top, 3, 34 if digit == 1 else 40, COIL)
    m.D.line([(x-22, top), (x-14, top), (x-10, y-9)], AM, 2)
    sign(m.D, x-46, top-10, str(digit), LED, 3, ENAMEL)


def header(m):
    p, b, d = m.P, m.B, m.D
    # Gantry and trolley, rooted at both towers. The only physical path
    # from the cistern to the gantry runs straight through the top collar.
    lattice(p, 603, 173, 1445, 173, 40, MATTE, 4, 8)
    ibeam(p, 598, 208, 852, 10, EDGE, COIL)
    rail(d, 603, 171, 845, OX)
    for x in range(692, 1430, 92):
        p.rect(x, 211, 35, 4, HAZ)
        lampstrip(d, x, 218, 15, CY)
    p.rect(970, 217, 108, 15, OXIDE).rect(1002, 231, 44, 8, COIL)
    p.rect(1019, 238, 10, 61, MATTE)
    for x in (860, 1188):
        p.line([(1024, 290), (x, 366)], COIL, 6)
        p.rect(x-9, 356, 18, 20, SPUN)
        d.rect(x-5, 361, 10, 6, LED)
    collar(m, CROWN, 1)
    tank(p, 853, 504, 342, 140, 'water', SHEET, .71, 8)
    # Glass relief plug. Opening it alone is the local failure control.
    p.rect(986, 496, 76, 8, 'chemical-glass')
    p.rect(VALVE[0]-8, VALVE[1]-2, 16, 12, AM)
    p.rect(848, 369, 18, 8, COIL).rect(1182, 369, 18, 8, COIL)
    for x in (854, 1186):
        for y in (398, 454, 488):
            p.rect(x-3, y, 14, 6, TEMPER)
    b.rect(857, 371, 335, 128, JADE)
    sign(d, 939, 381, 'HEAD WATER', LED, 3, ENAMEL)
    pipe(d, [(833, 393), (833, 515), (972, 515)], OX, 8, SHEET)
    pipe(d, [(1215, 393), (1215, 515), (1076, 515)], OX, 8, SHEET)
    valve(d, 923, 515, CY)
    valve(d, 1125, 515, CY)
    for x in (865, 1172):
        ladder(d, x, 383, 107)
    for y in range(387, 495, 12):
        d.rect(880, y, 8 if y % 24 == 3 else 4, 2, LED)


def mill(m):
    """A free-standing, glass-roofed gallery on a breakaway support."""
    p, b, d = m.P, m.B, m.D
    b.rect(803, 592, 442, 237, BRICK)
    b.rect(820, 612, 412, 197, ENAMEL)
    for x in range(821, 1213, 49):
        b.rect(x, 616, 44, 176, JADE if x % 2 else PANE)
        b.rect(x, 704, 44, 4, BRICK)
    for x in (870, 1178):
        drum(b, x, 703, 61, OX, COIL, SPUN)
    drum(b, 1024, 702, 104, TEMPER, SPUN, OX)
    for y in (596, 805):
        pipe(d, [(821, y+4), (1227, y+4)], OX, 10, SPUN)
    # One bank cantilevers above the other. The strike teeth belong to Play.
    ibeam(p, 801, 819, 446, 17, MATTE, COIL)
    p.line([(936, 833), (1024, 866), (1112, 833)], MATTE, 8)
    p.rect(1004, 819, 40, 17, 'chemical-glass')
    for x in (807, 1233):
        p.rect(x, 589, 10, 233, COIL)
        p.rect(x-2, 646, 14, 38, 'glass-block')
        ladder(d, x+14 if x < 1000 else x-15, 603, 213)
    p.rect(798, 586, 452, 6, 'glass-block')
    for x in (819, 877, 943, 1084, 1150, 1208):
        p.poly([(x-9, 588), (x, 560), (x+9, 588)], TEMPER)
    for x in (840, 1166):
        ibeam(p, x-30, 696, 113, 12, EDGE, MATTE)
        tank(p, x, 696, 66, 46, 'brine', SPUN, .53)
    for x in (863, 1152):
        tank(p, x, 819, 44, 63, 'sand', FLAKE, .86)
    for x in (852, 968, 1092, 1188):
        lampstrip(d, x, 593, 22, CY)
    sign(d, 970, 688, 'SLUICE', AM, 3, ENAMEL)
    collar(m, KEEL, 2)


def tower(m, x, east):
    """One turbine hall and a counterweight tower with a maintenance hoist."""
    p, b, d = m.P, m.B, m.D
    w = 232
    wall = TIDE if east else BRICK
    b.rect(x, 163, w, 815, wall)
    for q in (x+5, x+w-17):
        p.rect(q, 164, 12, 801, COIL)
        p.rect(q+1, 489, 10, 224, TEMPER)
    for k, y in enumerate(range(962, 176, -132)):
        ibeam(p, x, y-8, w, 10, EDGE, MATTE)
        b.rect(x+18, y-122, w-36, 110, SOOT)
        ladder(d, x+19, y-124, 115)
        for q in range(x+40, x+w-30, 33):
            b.rect(q, y-110, 28, 67, JADE if east else 'dark-glass@glass-amber')
        rail(d, x+30, y-8, w-50, SPUN)
        lampstrip(d, x+94, y-126, 42, LED if k % 2 else CY)
        if k == 5 or (east and k == 4):
            continue
        if (k+int(east)) % 3 == 0:
            tank(p, x+52, y-8, 113, 57, 'acid' if east else 'brine', SHEET, .61)
            sign(d, x+71, y-96, 'LINED' if east else 'BRINE', AM, 2)
        elif (k+int(east)) % 3 == 1:
            for q in (x+75, x+157):
                drum(p, q, y-46, 39, TEMPER, COIL, SPUN)
        else:
            desk(p, x+48, y-8, 72, k+3)
            servers(p, x+140, y-8, 3, 65)
            fan(d, x+80, y-82, 24)
    ibeam(p, x-6, 156, w+12, 14, MATTE, EDGE)
    p.rect(x+32, 112, w-64, 44, OXIDE).rect(x+40, 118, w-80, 32, 0)
    sign(d, x+49, 124, 'EAST 02' if east else 'WEST 01', CY, 3, ENAMEL)
    p.rect(x+45, 45, 4, 70, COIL).rect(x+42, 38, 10, 9, AM)
    pipe(d, [(x-10, 948), (x-10, 270), (x+124, 270), (x+124, 166)], OX, 8, SPUN)
    pipe(d, [(x+w+12, 960), (x+w+12, 282), (x+161, 282), (x+161, 164)], COIL, 9, SHEET)
    sign(d, x+28, 213, 'MILL' if east else 'TIDE', LED, 7, ENAMEL)
    # Optional last act. The two bright bands identify the unsupported
    # bay above the acid bath and fixed service bridge.
    if east:
        for q in (x+5, x+w-17):
            p.rect(q-2, 613, 16, 20, OXIDE).rect(q-2, 620, 16, 6, CY)


def kiln(m, x, east):
    """Ceramic stacks and the open quench baths, on either side of the dock."""
    p, b, d = m.P, m.B, m.D
    ibeam(p, x, 720, 352, 16, MATTE, COIL)
    b.rect(x+8, 674, 337, 302, BRICK if east else TIDE)
    for q in range(x+12, x+350, 106):
        p.rect(q, 733, 15, 230, KILN)
        lampstrip(d, q+22, 738, 43, AM)
        tank(p, q+20, 962, 72, 105, 'brine' if east else 'water', COIL, .50)
        b.rect(q+18, 764, 77, 85, JADE)
        fan(d, q+56, 807, 32)
    for i in range(3):
        q = x+47+106*i
        top = (340, 212, 413)[2-i if east else i]
        p.rect(q, top, 46, 720-top, BRICK).rect(q+8, top, 30, 720-top, 0)
        p.rect(q-4, top, 54, 15, COIL).rect(q+5, top, 36, 5, AM)
        b.rect(q+8, top+6, 30, 708-top, KILN)
        for y in range(681, top+40, -66):
            p.rect(q-3, y, 52, 10, SPUN)
        ladder(d, q+52, top+11, 700-top)
    for y in (617, 685):
        pipe(d, [(x+13, y), (x+342, y)], COIL, 14, SHEET)
        rail(d, x, y-7, 350, SPUN)


def draw():
    m = Map('tidemill', 'Tide Mill', W, H)
    m.about = 'Enable Breakable, then Play. Blast the amber drain, then collars 1 and 2. Again resets the dock.'
    m.fog, m.par = .42, .16
    m.lighting = dict(ambient=.65, relief=1., shadow=.8, mirror=.95)
    m.view = [64, 91, 1920, 1080]
    river(m)
    footing(m)
    for x, east in ((481, False), (1335, True)):
        tower(m, x, east)
    for x, east in ((46, False), (1650, True)):
        kiln(m, x, east)
    for a, b in ((395, 492), (1557, 1652)):
        lattice(m.P, a, 701, b, 701, 20, OXIDE, 3, 4)
        rail(m.D, a, 699, b-a)
    cable(m.D, 329, 527, 492, 469, 37)
    cable(m.D, 1557, 469, 1718, 527, 37)
    header(m)
    mill(m)
    # The same reviewed repair sits behind the east tower's upper deck
    # and the west quay's service tunnel. Only one loses its backing.
    for x, y in PUMPS:
        pipe(m.D, [(x-32, y+27), (x+120, y+27)], OX, 8, SPUN)
        place(m, x, y)
    ibeam(m.P, 1275, 945, 70, 10, EDGE, COIL)
    m.P.rect(1330, 952, 10, 14, COIL)
    m.P.rect(1282, 945, 32, 3, CY)
    m.actor('arcadelander', 1300, 939)
    m.ride('pxf_wisp', 'Fly above the quench dock. Leave the falling header clear.')
    return m


if __name__ == '__main__':
    destination = Path(__file__).resolve().parents[2]/'godot/data/exemplar_maps'
    print(write(draw(), destination))
    path = destination/'tidemill.json'
    document = json.loads(path.read_text('utf8'))
    document['art_receipts'] = [adoption(x, y) for x, y in PUMPS]
    path.write_text(json.dumps(document, separators=(',', ':'))+'\n', 'utf8', newline='\n')
