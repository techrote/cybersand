"""Saltline service district. Run python tools/worlds/district.py --godot PATH."""
import argparse
import json
import os
import subprocess
from tempfile import TemporaryDirectory

from kit import (Map, Path, AM, CY, LED, OXIDE, EDGE, SCORED, MATTE, KILN, SOOT, DEEP,
                 HAZ, PALE, PANE, FLUTE, LIME, BONE, MOSS, FLOWER, TAR, ID, np, sky,
                 cable, conduit, valve, ibeam, lattice, bolt, lampstrip, sign, rail, slab,
                 tree, vines, column, ladder, crate, tank, write)
from overhang import city
from district_asset import place, adoption

ROOT = Path(__file__).resolve().parents[2]
CONNECTOR = [(434, 385), (484, 381), (572, 367), (667, 371), (737, 360), (789, 368), (820, 369)]
SPILLWAY = [(1279, 369), (1360, 360), (1456, 365), (1526, 354), (1630, 339), (1694, 345), (1760, 335)]
BRASS = 'brass-panel'
COPPER = 'verdigris-copper'


def station(m, x, floor, tint, number, label):
    """Keep the open service way free. All interior pillars and piping are behind Play."""
    p, d, b = m.P, m.D, m.B
    top = floor - 214
    # Old powerhouse and new glass clerestory.
    b.rect(x, top, 398, 214, KILN).rect(x+12, top+12, 374, 190, SOOT)
    for q in range(x+20, x+366, 34):
        b.rect(q, top+17, 29, 66, FLUTE).rect(q+3, top+21, 23, 54, PANE)
        b.rect(q, top+42, 29, 2, MATTE).rect(q, top+70, 29, 2, MATTE)
        b.line([(q+4, top+39), (q+16, top+22)], COPPER)
        d.rect(q+6, top+85, 20, 2, tint)
    ibeam(p, x, top-3, 398, 13, EDGE, SCORED)
    ibeam(b, x, top+89, 398, 9)
    for q in (x+10, x+129, x+253, x+373):
        column(b, q, top+97, 117, 12, MATTE)
        d.rect(q+3, top+111, 6, 14, HAZ)
        d.rect(q+3, floor-16, 6, 14, HAZ)
    for q in range(x+20, x+370, 46):
        d.rect(q, top+100, 39, 70, KILN).rect(q+2, top+103, 35, 64, SCORED)
        for y in range(top+111, top+146, 7):
            d.rect(q+4, y, 31, 3, MATTE)
    conduit(d, [(x+22, floor), (x+22, top+115), (x+354, top+115), (x+354, floor)], 6)
    valve(d, x+22, floor-56)
    sign(d, x+57, floor-84, number, tint, 4)
    sign(d, x+146, floor-81, label, LED, 3)
    lampstrip(d, x+316, floor-68, 31, tint)
    for q in (x+55, x+271):
        d.rect(q, top-72, 55, 69, MATTE).rect(q+5, top-66, 45, 59, OXIDE)
        d.rect(q-2, top-70, 59, 6, EDGE).rect(q, top-26, 55, 3, BRASS)
        d.rect(q+8, top-56, 39, 2, tint)
        ladder(d, q+8, top-44, 41)
        conduit(d, [(q+42, top-7), (q+42, top-40), (q+65, top-40), (q+65, top)])
    vines(d, x+94, x+146, top+6, x, (MOSS, FLOWER, COPPER), 34)
    rail(d, x+23, floor, 348, tint)
    for q in (x+196, x+215, x+234):
        crate(d, q, floor, 18, 14, TAR)


def channel(m):
    p, b, d = m.P, m.B, m.D
    # Genuine wet channel. The decorated service supports sit behind the road.
    p.rect(435, 463, 385, 63, 'water')
    for x in (453, 798):
        lattice(b, x, 479, x, 147, 22, MATTE, 3, 5)
        b.rect(x-4, 144, 31, 8, EDGE).rect(x+7, 137, 9, 7, AM)
        d.rect(x, 175, 23, 9, HAZ)
        lampstrip(d, x+2, 232, 19, CY)
    cable(b, 465, 149, 810, 149, 59, MATTE, 6)
    cable(b, 465, 151, 810, 151, 73, BRASS, 2)
    d.rect(530, 207, 216, 53, MATTE).rect(535, 212, 206, 42, SOOT)
    d.text(544, 219, 'SALTLINE', AM, 4)
    for x in (547, 728):
        d.rect(x, 181, 3, 26, EDGE)
        bolt(d, x+1, 212)
    for x in range(475, 801, 32):
        b.rect(x, 424, 14, 48, SOOT)
        b.rect(x+2, 430, 10, 4, CY)
    conduit(b, [(435, 403), (491, 403), (491, 426), (737, 426), (737, 405), (820, 405)], 13)
    valve(d, 489, 418)
    for (x, y), (x1, y1) in zip(CONNECTOR, CONNECTOR[1:]):
        lattice(b, x, y+11, x1, y1+11, 13, MATTE, 2, 3)
        d.line([(x, y-14), (x1, y1-14)], BRASS, 2)
        for q in range(x, x1, 18):
            at = round(y+(q-x)*(y1-y)/(x1-x))
            d.rect(q, at-14, 2, 14, OXIDE)
            d.rect(q, at+10, 6, 2, CY)
    for x, y in (CONNECTOR[0], CONNECTOR[-1]):
        sign(d, x-9, y-57, 'A' if x < 600 else 'B', CY)
        d.rect(x-1, y-31, 3, 29, CY)
    # Protected handmade brass inspection plate in the crooked span.
    p.rect(620, 372, 8, 3, BRASS).rect(623, 372, 2, 3, CY)


def gallery(m):
    # Lined plating bath and water catch basin above the service way.
    p, d = m.P, m.D
    tank(p, 946, 238, 110, 52, 'acid', EDGE, .67)
    tank(p, 1091, 238, 108, 52, 'water', EDGE, .75)
    ibeam(p, 932, 238, 277, 9)
    p.rect(949, 202, 2, 30, 'glazed-lining')
    p.rect(946, 216, 4, 6, OXIDE)
    d.rect(937, 215, 8, 7, AM)
    sign(d, 956, 258, 'ACID', AM)
    sign(d, 1096, 258, 'RINSE', CY)
    conduit(d, [(972, 194), (972, 159), (1122, 159), (1122, 193)], 6)
    valve(d, 1068, 159)


def trellis(p, x, y, wet):
    """Each bud gets a one-cell drip well. The second row stays dry."""
    p.rect(x, y, 114, 5, EDGE).rect(x+2, y-3, 110, 3, 'rich-loam')
    for q in range(x+5, x+110, 8):
        p.rect(q-2, y-4, 1, 1, 'ceramic-tile')
        p.rect(q, y-4, 1, 1, 'trellis-bud')
        if wet:
            p.rect(q-1, y-4, 1, 1, 'water')


def spillway(m):
    """A second long crossing to a seawater nursery. The short route is intact."""
    p, d, b = m.P, m.D, m.B
    p.rect(1280, 480, 480, 46, 'water')
    p.rect(1760, 335, 544, 191, DEEP)
    slab(p, 1760, 335, 544, 26, PALE, KILN)
    p.rect(1274, 369, 6, 8, EDGE).rect(1274, 374, 6, 5, CY)
    p.rect(1760, 335, 7, 7, EDGE).rect(1760, 340, 7, 5, CY)
    p.rect(2274, 114, 30, 221, KILN)
    # A tidal wheel in a gantry. Moving water and the road belong to Play.
    for q, r in ((1390, 62), (1512, 48), (1650, 80)):
        y = 438
        b.ell(q, y, r, r, MATTE).ell(q, y, r-7, r-7, SOOT)
        for i in range(10):
            a = i*np.pi/5
            end = (round(q+(r-10)*np.cos(a)), round(y+(r-10)*np.sin(a)))
            b.line([(q, y), end], COPPER, 6)
            b.rect(end[0]-4, end[1]-4, 8, 8, OXIDE)
        b.ell(q, y, 15, 15, EDGE).ell(q, y, 8, 8, BRASS)
        d.ell(q, y, r, r, OXIDE, inner=.96)
        d.ell(q, y, r-4, r-4, BRASS, inner=.99)
    for i, (x, y) in enumerate(SPILLWAY):
        b.rect(x-4, y+15, 8, 164, MATTE)
        d.rect(x-2, y+12, 4, 13, HAZ)
        d.rect(x-1, y-25, 2, 24, COPPER).rect(x-3, y-28, 6, 4, AM)
        if i == 0:
            continue
        x0, y0 = SPILLWAY[i-1]
        lattice(b, x0, y0+10, x, y+10, 12, SCORED, 2, 3)
        cable(d, x0, y0-24, x, y-24, 9, 'wrought-iron', 2)
    # Sawtooth roof and a dry/wet experiment inside the last station.
    b.rect(1792, 125, 505, 210, KILN)
    for x in range(1800, 2256, 76):
        pts = [(x, 129), (x+64, 75), (x+64, 129)]
        b.poly(pts, FLUTE)
        b.line(pts, EDGE, 5)
        b.rect(x, 142, 60, 170, PANE)
        b.rect(x+28, 142, 4, 170, MATTE)
        for y in range(146, 310, 38):
            b.rect(x, y, 61, 3, MATTE)
        tree(d, x+26, 327, 50+x%23, x, leaf=(MOSS, COPPER, FLOWER))
    ibeam(p, 1789, 126, 512, 12)
    ibeam(p, 1810, 237, 473, 10)
    d.rect(1806, 143, 16, 192, EDGE)
    sign(d, 1832, 161, '03', CY, 4)
    sign(d, 1908, 161, 'TIDAL NURSERY', LED, 3)
    for x, tag, water in ((1930, 'WET', True), (2090, 'DRY', False)):
        d.rect(x-6, 192, 126, 43, MATTE).rect(x-3, 195, 120, 37, SOOT)
        trellis(p, x, 232, water)
        sign(d, x+40, 198, tag, CY if water else AM, 1)
    place(m, 1829, 262)
    conduit(d, [(1828, 289), (1815, 289), (1815, 217), (1880, 217)], 6)
    conduit(d, [(1917, 289), (1959, 289), (1959, 247)], 6)
    valve(d, 1959, 271)
    vines(d, 2184, 2265, 134, 274, (MOSS, FLOWER, COPPER), 48)
    rail(d, 2001, 335, 255, CY)
    for q in range(1780, 2250, 88):
        p.rect(q, 388, 67, 98, SOOT).rect(q+6, 396, 55, 84, FLUTE)
        p.rect(q+6, 400, 55, 4, CY)
    # Production pipe recipe will fill this protected service bay.
    p.rect(1774, 494, 484, 26, 0)
    b.rect(1764, 485, 510, 44, KILN)
    p.rect(1992, 502, 15, 13, EDGE).rect(1995, 505, 9, 7, AM)


def district():
    m = Map('district', 'Saltline', 2304, 576)
    m.view = [0, 53, 910, 512]
    m.fog, m.par = .24, .18
    m.lighting = dict(ambient=.61, relief=1, shadow=.86, mirror=.84)
    m.about = 'D to Rinse, A back. Or continue east to the wet and dry trellises. Compare Deck 1 in Paint > GEN brush.'
    p, d, b, f = m.P, m.D, m.B, m.F
    sky(f, 0, 498, ('wrought-iron', 'blue-conifer', 'mangrove-tree', 'broad-oak', 'giant-redwood'), 29, 10)
    rng = np.random.default_rng(73)
    for x, y in rng.integers([0, 2], [m.w, 94], size=(258, 2)):
        f.rect(x, y, 1, 1, 'aluminium-panel')
    f.ell(678, 109, 61, 61, BRASS).ell(678, 109, 59, 59, 'raw-clay')
    f.ell(678, 113, 55, 55, 'giant-redwood')
    f.ell(656, 81, 4, 4, BRASS)
    for y in (123, 140, 148):
        f.rect(610, y, 136, 3, 'blue-conifer')
    city(f, 489, 218, 86, 190, SOOT, (32, 78), .18)
    p.rect(0, 526, m.w, 50, DEEP)
    for x, floor, w in ((0, 385, 435), (820, 369, 460)):
        p.rect(x, floor, w, 526-floor, DEEP)
        slab(p, x, floor, w, 19, EDGE, MATTE)
        for q in range(x+17, x+w-66, 72):
            p.rect(q, floor+30, 54, 80, SOOT).rect(q+4, floor+37, 46, 63, KILN)
            p.rect(q+8, floor+45, 38, 42, PANE)
            p.rect(q+10, floor+50, 34, 2, AM if q%5 else CY)
    p.rect(0, 159, 22, 226, KILN).rect(1253, 145, 27, 167, KILN)
    station(m, 21, 385, AM, '01', 'INTAKE')
    station(m, 854, 369, CY, '02', 'RINSE')
    for x, y in ((429, 385), (820, 369)):
        p.rect(x, y, 6, 4, EDGE).rect(x, y+4, 6, 8, CY)
    channel(m)
    gallery(m)
    spillway(m)
    # A wall patched around a hand-placed hatch. Neither it nor the turbine
    # panel touches actor clearance. Their planes remain independently editable.
    p.rect(154, 204, 16, 24, OXIDE).rect(157, 207, 10, 18, PANE)
    p.rect(159, 212, 6, 2, CY)
    conduit(d, [(228, 215), (219, 215), (219, 260)], 7)
    conduit(d, [(316, 215), (342, 215), (342, 260)], 7)
    place(m, 228, 188)
    for x in (47, 189, 250, 864, 1051, 1200):
        y = 168 if x < 400 else 152
        tree(d, x, y, 36+x%31, x, leaf=(MOSS, COPPER, FLOWER))
    m.actor('pixeltank_scout', 116, 370)
    m.ride('acrobat', 'On foot. Run from the intake to the rinse room and back.')
    m.step('Rinse station', 1120, 314, 105, 55, 'D over the striped span. Both cyan doorways are pinned.')
    m.step('Back to intake', 56, 323, 118, 62, 'A back over the span. The brass hatch is protected during local regeneration.')
    return m


def compile_strokes(m, godot):
    strokes = [
        dict(recipe='Deck', path=CONNECTOR, radius=11, seed=17, locks=[[620, 372, 8, 3]]),
        dict(recipe='Bond', path=[(105, 181), (129, 200), (152, 223), (162, 234), (184, 206), (204, 184)],
             radius=15, seed=47, locks=[[154, 204, 16, 24]]),
        dict(recipe='Deck', path=SPILLWAY, radius=9, seed=32, locks=[]),
        dict(recipe='Pipe', path=[(1772, 505), (1881, 505), (1888, 510), (2140, 510), (2150, 503), (2262, 503)],
             radius=5, seed=21, locks=[[1992, 502, 15, 13]])]
    with TemporaryDirectory() as folder:
        path = Path(folder)/'brush.json'
        path.write_text(json.dumps(dict(size=[m.w, m.h], strokes=strokes)), 'utf8')
        raw = Path(str(path)+'.play')
        raw.write_bytes(m.P.a.astype('<u2').tobytes())
        subprocess.run([godot, '--headless', '--path', str(ROOT/'godot'),
                        '--script', 'res://tools/bake_service_district.gd', '--', str(path)], check=True)
        m.P.a[:] = np.frombuffer(raw.read_bytes(), '<u2').reshape(m.h, m.w)
        records = json.loads(path.read_text('utf8'))
    assert m.P.a[372, 623] == ID[CY] and m.P.a[212, 159] == ID[CY]
    return records


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--godot', default=os.getenv('GODOT', 'godot'))
    args = parser.parse_args()
    world = district()
    recipes = compile_strokes(world, args.godot)
    destination = ROOT/'godot/data/exemplar_maps'
    print(write(world, destination))
    path = destination/'district.json'
    document = json.loads(path.read_text('utf8'))
    document['gen_regions'] = recipes
    document['art_receipts'] = [adoption(228, 188), adoption(1829, 262)]
    path.write_text(json.dumps(document, separators=(',', ':'))+'\n', 'utf8', newline='\n')
