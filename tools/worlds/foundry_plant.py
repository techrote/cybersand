"""Logic Foundry · dual commodity line made of world materials, with no controller.

All coordinates in the modules are local to a 720 by 384 production gallery.
The western sockets read bits on rows 40 and 240, both travelling east.
The east outputs retain the first actual Steam and Brine sightings.
In the full installation the loom adds a Q7 gate after the steam latch.
"""
from kit import (Map, Path, AM, CY, LED, LA, LG, MATTE, SCORED, SOOT,
                 EDGE, HAZ, OXIDE, KILN, ibeam, bolt, rects, preview, cable,
                 ladder, rail, fan, conduit, valve)

W, H = 720, 384
DIODE = 'diode-plate'
SHEET = 'aluminium-panel@aluminium-sheet'
SALT = 'salt-screen@salt-violet'
CHUTE = 'cullet-chute@chute-jade'
GRATE = 'filings-grate@alloy-grill'
PROBE = 'brine-probe@probe-band'
DROP = 'drop-glass@drop-carmine'


def batch(p):
    # The brine key closes the top input of the AND on the incoming bit.
    p.rect(8, 20, 26, 20, MATTE).rect(11, 23, 20, 16, 'brine')
    p.rect(20, 39, 1, 1, PROBE)
    p.rect(0, 40, 20, 1, DIODE).rect(20, 40, 1, 1, 'coincidence-gate')
    p.rect(21, 40, 122, 1, DIODE).rect(39, 41, 96, 1, DROP)
    for i in range(41, 133, 19):
        p.rect(i, 33, 15, 7, LG)

    # Sand challenge on the outer lanes, glass from the cassette in the middle.
    p.rect(15, 48, 5, 43, SHEET).rect(154, 48, 5, 43, SHEET)
    p.rect(21, 62, 10, 28, 'sand').rect(143, 62, 10, 28, 'sand')
    p.rect(20, 90, 134, 1, CHUTE)
    for side in (-1, 1):
        p.line([(87 + side * 68, 93), (87 + side * 16, 145),
                (87 + side * 16, 160)], MATTE, 5)
    p.rect(68, 160, 39, 6, SHEET)
    p.rect(87, 160, 1, 1, 'glass-counter').rect(88, 160, 177, 1, DIODE)
    p.rect(77, 161, 20, 6, LG)

    # An independent alloy hopper qualifies dispatch. The grate must pass stock
    # before the vertical leg of the AND is high. Sand stays on the grate.
    p.rect(183, 37, 5, 104, SHEET).rect(306, 37, 5, 104, SHEET)
    p.rect(188, 56, 118, 26, 'alloy-filings').rect(188, 46, 118, 10, 'sand')
    p.rect(188, 82, 118, 1, GRATE)
    p.rect(183, 140, 128, 6, MATTE)
    p.rect(245, 140, 1, 1, 'ore-pickup').rect(246, 140, 20, 1, DIODE)
    p.rect(222, 141, 35, 6, LA).rect(265, 141, 1, 19, 'odd-gate')
    p.rect(265, 160, 1, 1, 'coincidence-gate').rect(266, 160, 134, 1, DIODE)

    # The glass and ore rendezvous pays out exactly one tagged grain per bolt.
    p.rect(295, 161, 98, 1, 'trip-bolt')
    for i in range(295, 391, 20):
        p.rect(i, 153, 16, 7, LA)
    p.rect(285, 174, 5, 28, SHEET).rect(398, 174, 5, 28, SHEET)
    p.rect(290, 201, 108, 1, GRATE)
    for side in (-1, 1):
        p.line([(344 + side * 56, 204), (344 + side * 22, 238),
                (344 + side * 22, 245)], MATTE, 5)
    p.rect(320, 245, 49, 7, SHEET)
    p.rect(344, 245, 1, 1, 'ore-pickup').rect(345, 245, 176, 1, DIODE)
    p.rect(333, 246, 22, 6, LA)


def reflux(p):
    # Filings enable a repeating shutter. Water in this tank is finite.
    p.rect(411, 246, 5, 39, MATTE).rect(411, 285, 112, 6, SHEET)
    p.rect(416, 251, 105, 34, 'water')
    p.rect(521, 245, 1, 1, 'shutter-cell').rect(521, 246, 1, 39, 'shutter-slat')
    p.rect(521, 217, 1, 28, SHEET).rect(521, 291, 5, 52, MATTE)
    p.rect(477, 238, 35, 7, LG)

    # A closed lava jacket heats the evaporator floor without touching water.
    p.rect(521, 334, 165, 15, 'glazed-lining')
    p.rect(528, 334, 29, 1, 'hearthstone').rect(528, 335, 29, 9, 'lava')
    p.rect(681, 217, 5, 117, MATTE).rect(521, 212, 165, 6, SHEET)
    # The steam itself controls a second curtain between the evaporator and
    # side condenser. The low opening lets condensate return to the hot leg.
    p.rect(542, 217, 1, 1, 'steam-bell').rect(543, 217, 144, 1, DIODE)
    p.rect(559, 218, 1, 1, 'shutter-cell').rect(559, 219, 1, 44, 'shutter-slat')
    p.rect(559, 263, 3, 62, SHEET)
    p.rect(569, 218, 112, 3, 'condenser-fin')
    for i in range(572, 679, 9):
        p.rect(i, 221, 3, 12, 'condenser-fin')
    p.rect(534, 209, 21, 8, LA).rect(687, 217, 1, 1, 'seal-relay')
    p.rect(688, 217, 32, 1, DIODE).rect(691, 218, 22, 12, LG)


def leach(p):
    # Second command toggles an independent fresh-water sluice.
    p.rect(0, 240, 105, 1, DIODE).rect(105, 240, 1, 1, 'shutter-cell')
    p.rect(105, 241, 1, 40, 'shutter-slat').rect(14, 241, 5, 40, MATTE)
    p.rect(19, 247, 86, 34, 'water').rect(14, 281, 93, 6, SHEET)
    p.rect(105, 287, 5, 53, MATTE).rect(56, 232, 39, 8, LG)
    # Only the salt passes the screen. On the right a brine assay picks up
    # the real product and records even a transient touch of the probe.
    p.rect(131, 191, 5, 56, SHEET).rect(232, 191, 5, 150, MATTE)
    p.rect(136, 226, 96, 20, 'salt').rect(136, 216, 96, 10, 'sand')
    p.rect(136, 246, 96, 1, SALT)
    p.rect(105, 340, 132, 6, SHEET)
    p.rect(125, 340, 1, 1, PROBE).rect(126, 340, 117, 1, DIODE)
    p.rect(243, 340, 1, 1, 'seal-relay').rect(244, 340, 15, 1, DIODE)
    p.rect(258, 341, 1, 13, 'odd-gate').rect(259, 353, 461, 1, DIODE)
    p.rect(238, 328, 14, 12, LG)
    # A wet joint placed below the line records the chemical release.
    p.rect(276, 354, 136, 15, 'ceramic-tile')
    p.rect(280, 354, 128, 1, 'flood-patch').rect(280, 355, 128, 10, 'water')
    for i in range(425, 695, 40):
        p.rect(i, 354, 31, 7, LG)


def greenhouse(p, x, y):
    # A salt assay opens a clean-water valve. Wet roots start the return pump.
    # The steam link (also Q7 in the full build) starts an empty nozzle.
    # The requested supply never exceeds the return from the real drain.
    p.rect(338, 39, 5, 44, SHEET).rect(472, 39, 5, 44, SHEET)
    p.rect(343, 47, 129, 32, 'water').rect(338, 79, 139, 4, MATTE)
    p.rect(402, 79, 16, 4, 'reinforced-concrete')
    p.rect(338, 83, 5, 55, MATTE).rect(681, 45, 5, 93, MATTE)
    p.rect(338, 133, 348, 6, MATTE).rect(343, 133, 338, 2, 'red-brick')
    # Living probes are at floor level. Short horizontal indicator bars make
    # the advance of water visible. The drain is clear of the probe pockets.
    for i in [372, 428, 484, 564, 620, 659]:
        p.rect(i, 132, 1, 1, 'dock-moss').rect(i+1, 132, 1, 1, 'root-tap@root-ceramic')
        p.rect(i+1, 133, 17, 6, LG)
    p.rect(589, 73, 57, 4, SHEET).rect(569, 93, 43, 4, SHEET)
    p.rect(661, 82, 20, 4, MATTE)
    return dict(version=1, valves=[[x+402, y+79, 16, 4]],
                drain=[x+447, y+129, 18, 4, 2], nozzle=[x+635, y+49, 90, 2, 2],
                supply=0, pump=True, pipe_capacity=1800, links=[
                    {'when': 'lit', 'at': [x+241, y+337, 8, 3], 'do': 'valve 0'},
                    {'when': 'lit', 'at': [x+429, y+133, 8, 3], 'do': 'drain'},
                    {'when': 'lit', 'at': [x+691, y+218, 8, 3], 'do': 'nozzle'}])


BLACK = 'carbon-fibre'
SLATE = 'corrugated-steel@profile-slate'
BRASS = 'brass-panel@brass-spun'
TEAL = 'steel-plate@steel-teal'
BURN = 'steel-plate@steel-burnt'
VENT = 'steel-pipe@duct-slat'
NIGHT = 'cladding-panel@cladding-night'


def stencilled(d, x, y, text, tone, size=2):
    length = 6 * size * len(text)
    d.rect(x-4, y-3, length+7, 7*size+6, BLACK)
    d.rect(x-3, y-1, 1, 7*size+2, tone)
    d.text(x, y, text, tone, size)


def housing(b, x, y, w, h, colour, dark=NIGHT):
    # Narrow drawn top lip, shadowed reveal and cast lugs. Put these on
    # Effects so even the smallest etched signal on Play is still editable.
    b.rect(x-5, y-5, w+10, h+10, MATTE)
    b.rect(x-3, y-3, w+6, h+5, colour)
    b.rect(x, y, w, h, dark)
    b.rect(x, y, w, 2, SCORED)
    for cx in (x-2, x+w+1):
        for cy in (y+6, y+h-7):
            b.rect(cx-2, cy-4, 5, 9, SCORED)
            bolt(b, cx, cy, BRASS)


def gauge(d, x, y, h):
    for i in range(0, h, 7):
        w = 6 if i % 28 == 0 else 3
        d.rect(x, y+i, w, 1, EDGE)


def tapered(b, d, x, y, wide, narrow, h, tone):
    b.poly([(x-wide, y), (x+wide, y), (x+narrow, y+h), (x-narrow, y+h)], NIGHT)
    for sign in (-1, 1):
        a, z = x + sign*wide, x + sign*narrow
        b.line([(a, y), (z, y+h)], tone, 9)
        b.line([(a, y), (z, y+h)], SCORED, 5)
        b.rect(a-6, y-3, 13, 6, tone)
        bolt(d, a+sign*4, y, BRASS)
    for i in (6, 16):
        d.line([(x-7, y+i), (x, y+i+4), (x+7, y+i)], SCORED)


def dress_plant(b, d):
    # One continuous process gantry. Tubes in the background show the
    # service runs around the upper farm and the condenser, never live bits.
    for start, end in ((7, 160), (175, 316), (331, 696)):
        ibeam(b, start, 4, end-start, 23, MATTE, SLATE, 32)
        for i in (start, end-5):
            b.rect(i, 4, 5, 23, BURN)
            bolt(d, i+2, 8)
    for x in (166, 321, 704):
        b.rect(x, 5, 7, 124, VENT)
        for y in range(20, 120, 24):
            b.rect(x-1, y, 9, 4, BURN)
    stencilled(d, 39, 8, 'Q0  GLASS', CY)
    stencilled(d, 186, 8, 'ALLOY FEED', AM)
    stencilled(d, 343, 8, 'CISTERN', CY)
    stencilled(d, 507, 8, 'MOSS  /  RETURN', CY)
    stencilled(d, 10, 8, 'KEY', AM, 1)
    housing(b, 16, 44, 143, 46, TEAL)
    tapered(b, d, 87, 95, 73, 19, 52, TEAL)
    for a in (20, 153):
        b.rect(a-8, 79, 14, 18, TEAL)
        d.rect(a-8, 84, 14, 3, BRASS)
        d.rect(a-6, 93, 10, 2, CY)
    for a in (34, 137):
        gauge(d, a, 53, 30)
    b.rect(66, 144, 43, 27, SLATE)
    stencilled(d, 7, 147, 'CULLET', LED, 1)
    d.rect(102, 155, 66, 3, TEAL).rect(102, 163, 66, 2, TEAL)
    for i in (111, 150):
        d.rect(i, 154, 4, 12, BRASS)
    d.text(119, 144, '>', CY, 1)
    housing(b, 184, 36, 126, 110, BURN)
    b.rect(187, 87, 120, 49, BLACK)
    for a in (184, 305):
        d.rect(a-5, 76, 15, 12, BURN)
        d.rect(a-3, 80, 11, 4, AM)
    gauge(d, 191, 93, 40)
    gauge(d, 297, 93, 40)
    stencilled(d, 205, 92, 'SAND STAYS', EDGE, 1)
    ibeam(b, 159, 151, 129, 17, TEAL, VENT)
    stencilled(d, 176, 151, 'BOTH  >  ', AM, 1)
    housing(b, 287, 167, 114, 34, BURN)
    tapered(b, d, 344, 205, 60, 26, 34, BURN)
    b.rect(315, 236, 57, 20, VENT)
    d.rect(282, 198, 14, 5, HAZ).rect(394, 198, 14, 5, HAZ)
    d.rect(290, 148, 112, 3, BURN)
    stencilled(d, 302, 174, '98 BOLTS', AM, 1)
    d.text(307, 186, 'ALLOY FILINGS', AM, 1)
    b.rect(372, 241, 52, 9, BURN)
    d.rect(385, 241, 6, 9, BRASS)
    d.text(382, 228, '>', AM, 1)

    # Feed valve, drain chase and elevated return nozzle. Louvered steel
    # panels mark the dry gallery behind them. Root lamps are on Play.
    housing(b, 338, 38, 139, 45, TEAL)
    housing(b, 338, 87, 348, 52, TEAL)
    b.rect(479, 38, 208, 49, SLATE).rect(483, 42, 199, 46, NIGHT)
    b.rect(507, 49, 48, 26, VENT)
    b.rect(528, 77, 7, 61, SLATE)
    conduit(b, [(456, 129), (456, 148), (698, 148), (698, 35), (635, 35), (635, 47)], 7)
    d.rect(627, 41, 17, 7, MATTE).rect(629, 46, 13, 3, CY)
    d.rect(443, 127, 26, 4, VENT).rect(446, 126, 20, 1, AM)
    d.rect(395, 78, 29, 6, HAZ).rect(401, 78, 18, 6, BLACK)
    d.text(367, 91, 'V1', AM, 1)
    gauge(d, 348, 46, 29)
    gauge(d, 669, 91, 35)
    for x in (372, 428, 484, 564, 620, 659):
        d.rect(x-2, 131, 23, 10, TEAL)
        d.rect(x-1, 132, 21, 8, BLACK)
    stencilled(d, 494, 59, 'PUMP', CY, 1)
    d.text(574, 58, 'NOZZLE', CY, 1)
    d.text(482, 115, 'ROOT TAPS', CY, 1)
    for offset in (0, 10):
        d.line([(541+offset, 143), (547+offset, 148), (541+offset, 153)], OXIDE, 2)

    # Brine recovery and glazed joint station.
    ibeam(b, 5, 175, 268, 26, MATTE, BURN, 35)
    stencilled(d, 13, 181, 'Q1  BRINE', CY)
    stencilled(d, 150, 181, 'SALT', AM)
    housing(b, 14, 239, 92, 48, TEAL)
    housing(b, 131, 204, 105, 43, BURN)
    housing(b, 105, 251, 132, 95, TEAL)
    b.rect(103, 242, 6, 39, BLACK)
    gauge(d, 20, 251, 27)
    gauge(d, 224, 255, 71)
    d.text(27, 214, 'FRESH', LED, 1)
    d.text(141, 265, 'DISSOLVE', CY, 1)
    d.text(123, 349, 'ASSAY >', CY, 1)
    for x in (8, 243):
        b.rect(x, 198, 5, 133, VENT)
        b.rect(x+6, 198, 3, 111, OXIDE)
        cable(b, x, 200, x+24, 200, 8, BLACK)
    b.rect(5, 297, 91, 51, BURN)
    b.rect(8, 300, 85, 45, MATTE)
    fan(d, 31, 322, 19)
    ladder(d, 67, 298, 50, BRASS)
    b.rect(263, 266, 142, 70, SLATE)
    b.rect(270, 271, 128, 60, MATTE)
    for start in (278, 374):
        b.rect(start, 274, 17, 52, VENT)
        for i in (281, 316):
            bolt(d, start+8, i, BRASS)
    b.rect(300, 275, 68, 52, NIGHT)
    d.text(310, 283, 'GLAZE', AM, 2)
    d.text(310, 306, 'WET SEAM', CY, 1)
    conduit(b, [(275, 336), (275, 345), (410, 345), (410, 356)], 6)
    b.rect(269, 350, 151, 23, TEAL)
    for i in (268, 414):
        d.rect(i, 353, 8, 17, HAZ)
    stencilled(d, 20, 364, 'BRINE   >   V1   /   WET SEAM', AM, 1)

    # Heat circuit and cold side. Leave the entire live steam column clear.
    ibeam(b, 416, 160, 288, 24, MATTE, VENT)
    stencilled(d, 425, 165, 'REFLUX', AM)
    stencilled(d, 541, 165, 'Q7 & STEAM', CY)
    conduit(b, [(439, 194), (439, 224), (483, 224), (483, 241)], 8)
    cable(b, 523, 187, 674, 187, 14, BURN)
    cable(b, 599, 187, 674, 187, 17, TEAL)
    valve(d, 439, 210)
    d.text(461, 201, 'COOLANT', EDGE, 1)
    housing(b, 411, 244, 110, 47, TEAL)
    housing(b, 521, 212, 165, 135, TEAL, BLACK)
    b.rect(526, 218, 33, 116, KILN)
    b.rect(563, 218, 118, 115, NIGHT)
    b.rect(563, 233, 118, 6, SLATE)
    for a in range(570, 676, 14):
        b.rect(a, 238, 4, 64, BLACK)
        b.rect(a+1, 252, 1, 36, MATTE)
    stencilled(d, 582, 246, 'COLD FINS', CY, 1)
    gauge(d, 417, 251, 29)
    gauge(d, 669, 269, 59)
    for i in (190, 202, 232, 310):
        d.rect(689, i, 13, 4, BURN)
    b.rect(689, 188, 13, 162, VENT)
    b.rect(422, 302, 87, 44, SLATE)
    d.rect(426, 308, 79, 32, BLACK)
    d.text(438, 314, 'HOT', AM, 2)
    d.rect(432, 332, 66, 4, HAZ)
    b.rect(421, 350, 287, 15, TEAL)
    rail(d, 425, 379, 273, BRASS, OXIDE, 12)


def plant(m, x, y):
    """Install a translated copy while preserving the surrounding set."""
    if m.version != 2 or x < 0 or y < 0 or x+W > m.w or y+H > m.h:
        raise ValueError('Production gallery requires a 720×384 wide-material region')
    unit = Map('plant', 'Production gallery', W, H, version=2)
    batch(unit.P)
    reflux(unit.P)
    leach(unit.P)
    if getattr(m, 'equipment', None):
        raise ValueError('The greenhouse requires the shared equipment block')
    m.equipment = greenhouse(unit.P, x, y)
    dress_plant(unit.B, unit.D)
    for dest, source in ((m.P, unit.P), (m.D, unit.D), (m.B, unit.B)):
        view = dest.a[y:y+H, x:x+W]
        mask = source.a != 0
        view[mask] = source.a[mask]


if __name__ == '__main__':
    import json
    m = Map('plant', 'Production gallery', W, H, version=2)
    plant(m, 0, 0)
    out = Path(__file__).resolve().parents[2] / 'build'
    out.mkdir(exist_ok=True)
    (out / 'plant.json').write_text(json.dumps(dict(rects=rects(m.P.a), equipment=m.equipment)), encoding='utf8')
    preview(m, out / 'plant.png', k=2)
    print('Plant test input, rectangles per plane', [len(rects(q.a)) for q in (m.P, m.D, m.B)])
