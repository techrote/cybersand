"""The Logic Foundry, sleeper deck 07.

The view through the pressure windows is on F. Racks, folded steel, service
trunks and the gallery sit on B. Legends and light housings are on D. All
three are static, editable Strata planes. Only the caller paints Play.
"""
from dataclasses import dataclass

from kit import (AM, CY, EDGE, HAZ, LED, MAG, MATTE, OXIDE, SCORED,
                 cable, ibeam, ladder, rail, rng)
from variants import light


@dataclass(frozen=True)
class Bay:
    """Interior cell bounds. Allow 8 on either side, 24 above and 8 below."""
    x: int
    y: int
    w: int
    h: int
    title: str
    tone: str = 'cyan'


VOID = 'wet-asphalt'
PANEL = 'carbon-fibre'
BLACK = 'heat-shield-tile'
IRON = 'wrought-iron'
NIGHT = 'cladding-panel@cladding-night'
CORNER = 'steel-plate@steel-corner'
SLATE = 'corrugated-steel@profile-slate'
VENT = 'steel-pipe@duct-slat'
OIL = 'steel-plate@steel-grease'
COLD = 'steel-plate@steel-teal'
HOT = 'steel-plate@steel-burnt'
BRASS = 'brass-panel@brass-spun'
PIPE = 'copper-pipe@copper-run'
PAINT = 'cladding-panel@cladding-sodium'
FOIL = 'lagged-pipe@lagging-foil'
CERAMIC = 'enamel-steel@enamel-cream'
TRIMS = {'cyan': (CY, COLD), 'white': (EDGE, NIGHT),
         'rose': (MAG, 'painted-steel@paint-plum'), 'amber': (AM, HOT)}


def _orbit(f):
    """Earth limb, facing the observation slit. Distant shipyard below."""
    stream = rng(705)
    f.rect(0, 0, f.w, f.h, 'obsidian')
    for _ in range(240):
        x, y = int(stream.integers(f.w)), int(stream.integers(70))
        f.rect(x, y, 1 if x % 7 else 2, 1, EDGE if y % 4 else LED)
    cx = f.w // 2
    for size, ink in ((492, 'solar-panel'), (485, 'painted-steel'),
                      (481, 'enamel-steel'), (479, CY), (477, 'painted-steel'),
                      (473, NIGHT), (463, 'dark-glass'), (457, VOID)):
        f.ell(cx + 18, 481, size, size - 18, ink)
    for _ in range(65):
        x = int(stream.integers(cx - 170, cx + 186))
        y = 29 + (x - cx - 18)**2 // 940 + int(stream.integers(0, 29))
        f.rect(x, y, int(stream.integers(4, 24)), 1, COLD if y % 3 else NIGHT)
    # Rasterise just the upper horizon. Large uniform sheets compress well
    # and leave room in the layer budget for the user's own additions.
    f.rect(0, 70, f.w, f.h - 70, VOID)
    for x in range(0, f.w, 19):
        top = int(stream.integers(13, 43))
        f.rect(x, f.h - top, 17, top, (SLATE, MATTE, NIGHT)[x % 3])
        for y in range(f.h - top + 4, f.h, 6):
            f.rect(x + 3, y, 5, 1, IRON if y % 7 else AM)
            f.rect(x + 11, y, 2, 1, EDGE)


def _insignia(d, x, y):
    """Pouring crucible in a diagonally cut shield."""
    d.poly([(x, y), (x + 42, y), (x + 42, y + 30),
            (x + 31, y + 41), (x, y + 41)], AM)
    d.poly([(x + 4, y + 13), (x + 29, y + 13), (x + 37, y + 8),
            (x + 30, y + 21), (x + 25, y + 21), (x + 21, y + 30),
            (x + 11, y + 30)], BLACK)
    for i in range(3):
        d.rect(x + 10 + 6 * i, y + 5, 3, 5, BLACK)
    d.rect(x + 8, y + 33, 17, 2, BLACK)


def _bridge(m):
    b, d, w = m.B, m.D, m.w
    b.rect(0, 0, w, 6, CORNER)
    b.rect(0, 6, w, 4, IRON)
    # Bowed mullions, vacuum line and bolts in the strip above the racks.
    for x in range(580, w - 579, 105):
        b.line([(x, 7), (x + 11, 17), (x + 11, 49), (x - 3, 60)], BLACK, 7)
        b.rect(x + 11, 19, 2, 28, SCORED)
    b.rect(0, 58, w, 12, VENT)
    for x in range(0, w, 76):
        b.rect(x, 58, 5, 12, CORNER)
        b.rect(x + 1, 61, 2, 3, BRASS)
    for x, edge in ((0, 1), (w, -1)):
        for n, ink in ((14, CORNER), (8, EDGE), (6, NIGHT), (0, PANEL)):
            end = x + edge * (565 + n)
            b.poly([(x, 4), (end, 4), (end - 25 * edge, 58), (x, 58)], ink)
    _insignia(d, 30, 10)
    d.text(88, 13, 'THE', AM, 2)
    d.rect(89, 34, 33, 2, AM).rect(89, 40, 23, 2, AM)
    d.text(138, 14, 'LOGIC', AM, 5)
    d.text(313, 14, 'FOUNDRY', CY, 5)
    # Compact instructions share the same baseline on the starboard panel.
    x = w - 517
    d.rect(x - 7, 15, 32, 32, CY).text(x, 21, 'P', BLACK, 3)
    d.text(x + 38, 21, 'RUN', CY, 3)
    d.text(x+151, 46, 'PAUSE TO EDIT     /     BRUSH RADIUS 2', CY, 1)
    for dx, label, value, ink in ((144, 'BRINE', '1', CY), (344, 'ERASE', '0', AM)):
        d.rect(x + dx - 24, 14, 2, 34, SCORED)
        d.text(x + dx, 21, label, EDGE, 3)
        d.text(x + dx + 103, 21, value, ink, 3)


def _riser(b, left, y, height, copper=False):
    """A pipe chase with staggered retainers. All of it is behind Play."""
    b.rect(left, y, 26, height, BLACK)
    b.rect(left + 2, y, 5, height, VENT).rect(left + 8, y, 4, height, OIL)
    b.rect(left + 14, y, 10, height, PIPE if copper else SLATE)
    b.rect(left + 16, y, 1, height, BRASS if copper else EDGE)
    for i, t in enumerate(range(y + 9, y + height - 12, 53)):
        b.rect(left + 12, t, 14, 9, IRON).rect(left + 12, t + 1, 14, 5, CORNER)
        if i % 3 == 1:
            b.rect(left + 1, t + 15, 10, 24, FOIL if copper else PAINT)
        else:
            b.rect(left, t + 4, 12, 6, SCORED)


def _gallery(m):
    """Service doors, safety rails and overhead cabling over the shipyard."""
    b, d, w, y = m.B, m.D, m.w, m.h - 43
    b.rect(0, y - 3, w, 5, MATTE)
    ibeam(b, 0, y + 32, w, 11, MATTE, SCORED)
    for i, x in enumerate(range(0, w - 148, 158)):
        b.line([(x, y), (x + 16, y + 16), (x + 16, y + 31)], CORNER, 5)
        cable(b, x + 19, y, x + 154, y, 10, IRON, 2)
        cable(b, x + 54, y, x + 154, y, 6, OIL, 2)
        if i % 3 == 0:
            b.rect(x + 18, y + 1, 93, 31, HOT if i == 6 else NIGHT)
            b.rect(x + 23, y + 6, 23, 26, BLACK).rect(x + 25, y + 8, 19, 24, SCORED)
            b.rect(x + 34, y + 8, 1, 24, MATTE).rect(x + 27, y + 16, 15, 3, HAZ)
            b.rect(x + 25, y + 4, 19, 2, AM)
            d.text(x + 54, y + 14, ('LIFT 07', 'ACCESS', 'SERVICE', 'LINE 03')[i // 3], EDGE, 1)
        else:
            b.rect(x + 39, y + 1, 32, 6, CORNER).rect(x + 41, y + 6, 28, 1, LED)
        rail(d, x + 113 if i % 3 == 0 else x + 18, y + 31,
             45 if i % 3 == 0 else 140, BRASS, IRON, 12)
    b.rect(w - 103, y, 103, 32, OIL)
    d.text(w - 98, y + 10, 'DECK 07', AM, 2)


def _bay(m, bay):
    x, y, w, h = bay.x, bay.y, bay.w, bay.h
    ink, trim = TRIMS[bay.tone]
    b, d = m.B, m.D
    b.rect(x - 8, y - 24, w + 16, h + 32, MATTE)
    b.rect(x - 6, y - 22, w + 12, 22, trim)
    b.rect(x, y, w, h, BLACK)
    # Keep the backs of the circuit racks low contrast. Seams and recessed
    # inspection plates should recede when Play is filled with live wires.
    for i, xx in enumerate(range(x + 6, x + w - 10, 116)):
        width = min(x + w - 5 - xx, 112)
        b.rect(xx, y + 3, width, h - 6, VOID if bay.tone != 'amber' else 'tar-block')
        if width < 28:
            continue
        for yy in range(y + 9, y + h - 24, 84):
            b.rect(xx + 3, yy, width - 6, 1, 'carbon-fibre')
            b.rect(xx + 6, yy + 4, 2, 2, IRON).rect(xx + width - 8, yy + 4, 2, 2, IRON)
        if i % 2:
            b.rect(xx + 8, y + h - 19, width - 16, 13, OIL)
            for t in range(xx + 15, xx + width - 16, 6):
                b.rect(t, y + h - 16, 3, 7, BLACK)
    for xx in (x - 7, x + w + 1):
        b.rect(xx, y - 22, 6, h + 27, CORNER)
        for yy in range(y + 18, y + h - 20, 61):
            b.rect(xx, yy, 6, 16, trim).rect(xx + 1, yy + 3, 4, 2, EDGE)
    b.rect(x, y + h, w, 2, SCORED).rect(x, y + h + 2, w, 3, VENT)
    k = 2 if w >= 12 * len(bay.title) + 23 else 1
    end = x + 6 * k * len(bay.title) + 22
    b.rect(x, y - 21, end - x, 19, PANEL)
    d.rect(x + 3, y - 19, 4, 14, ink)
    d.text(x + 14, y - 12 - 3 * k, bay.title, ink, k)
    # Recessed grilles double as the housings for the real light fixtures.
    for t in range(end + 16, x + w - 102, 142):
        b.rect(t, y - 20, 89, 14, BLACK).rect(t + 2, y - 18, 85, 10, VENT)
        b.rect(t - 9, y - 16, 4, 4, BRASS).rect(t + 94, y - 16, 4, 4, BRASS)
    slots = 4 if w > 1000 else 2
    for i in range(slots):
        xx = x + (2 * i + 1) * w // (2 * slots)
        b.rect(xx - 21, y - 4, 42, 4, IRON)
        d.rect(xx - 17, y - 3, 34, 2, CERAMIC if bay.tone == 'amber' else LED)
        m.lights.append(light('spot', xx, y - 2, 70 if i % 2 == 0 else 110,
                              name=f'{bay.title} {i + 1}', spread=53, soft=.09,
                              reach=h + 36, strength=.87, falloff=.65,
                              colour='ffac65' if bay.tone == 'amber' else '94dbff'))


def dress(m, bays):
    """Frame the working bays before the caller adds components and labels."""
    m.fog = m.par = 0.
    m.keep_walls = [[0, 0, m.w, m.h]]
    m.lighting = dict(ambient=.58, relief=1., shadow=.93, light=.84, surface=1.,
                      shafts=.48, haze=.06, bloom=.24, placed=1., contrast=1.01)
    m.lights = [light('key', m.w // 2, 8, 63, strength=.24, soft=.08,
                      colour='ccdfff', name='Observation slit')]
    _orbit(m.F)
    _bridge(m)
    _gallery(m)
    _riser(m.B, 3, 70, m.h - 116)
    _riser(m.B, m.w - 27, 70, m.h - 116, True)
    for bay in bays:
        _bay(m, bay)
    # The open trunk between decks carries real Play connections.
    top = bays[0]
    join = top.y + top.h + 4
    floor = min(b.y for b in bays[1:]) - 24
    m.B.rect(top.x, join, top.w, floor - join, VOID)
    m.B.rect(top.x, floor - 5, top.w, 5, OIL)
    if len(bays) == 3:
        x = (bays[1].x + bays[1].w + bays[2].x) // 2
        m.B.rect(x - 12, floor, 24, m.h - floor - 46, VENT)
        ladder(m.B, x - 5, floor + 4, m.h - floor - 52, SCORED)
        for y in range(floor + 10, m.h - 58, 74):
            m.D.rect(x - 12, y, 24, 4, OXIDE).rect(x - 11, y + 1, 3, 2, AM)
    return m
