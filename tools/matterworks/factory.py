"""Matterworks: a decommissioned smart-material factory on the Salt Choir sleeper ship, built round one machine (spine.py).

The machine decides the building. Water, fire and metal each need a clear way through, and in a side view a way through is a cut. So the
heavy masses stand on the keel on either side of the water's path, and only a light roof crosses it."""
from spine import *
from ship import *
from lights import LIT, light, save
from loads import settle
import dress
import stock

GROUND = 954
def structure(m):
    p = m.P; p.rect(0, GROUND, W, 70, SEAM).rect(0, GROUND, W, 3, LIP).rect(0, GROUND+12, W, 2, INK)
    # --- feed tower: two legs on the keel, a storey for each job, head frame on top
    post(p, 104, 60, GROUND, 16, CAST, False); p.rect(322, 60, 18, GROUND-60, CAST).rect(322, 60, 2, GROUND-60, LIP)
    p.rect(92, 52, 248, 12, CAST).rect(92, 52, 248, 2, LIP); truss(p, 120, 326, 64, 16); p.rect(120, 118, 18, 10, CAST).rect(300, 118, 26, 10, CAST)
    for f, a, b in ((226, 184, 248), (320, 190, 242), (404, 190, 242)): deck(m, [(120, f), (a, f)], 12); deck(m, [(b, f), (326, f)], 12)
    p.rect(120, 500, 206, 38, SEAM).rect(120, 536, 206, 2, INK); deck(m, [(120, 604), (326, 604)], 12); deck(m, [(120, 706), (326, 706)], 14); deck(m, [(120, 830), (326, 830)], 12)
    for x in (146, 262): post(p, x, 538, GROUND, 36, CAST, False)                                                # the grain lands between these two
    # --- relay galleries under the tank, and the pier that carries it
    post(p, 450, 320, 1006, 36, CAST, False)
    deck(m, [(340, 500), (450, 500)], 14); deck(m, [(340, 400), (450, 400)], 13); deck(m, [(340, 604), (450, 604)], 14); deck(m, [(340, 706), (450, 706)], 14); deck(m, [(340, 830), (450, 830)], 12); p.rect(486, 894, 50, 12, CAST)
    # --- under the launder
    post(p, 872, 650, GROUND, 24, CAST, False); p.rect(996, 674, 30, GROUND-674, CAST); deck(m, [(786, 834), (996, 834)], 12)
    # --- foundry: hearth hall and casting shaft under one deep girder
    p.rect(1160, 294, 736, 20, CAST).rect(1160, 294, 736, 1, LIP).rect(1160, 313, 736, 1, INK); truss(p, 1160, 1894, 314, 20, 24); p.line([(1172, 334), (1224, 386)], CAST, 8)
    p.rect(1504, 466, 114, 26, CAST).rect(1504, 466, 114, 1, LIP)
    p.poly([(1586, 334), (1650, 334), (1642, 362), (1618, 362)], CAST); post(p, 1618, 334, 954, 24, CAST, False); p.rect(1436, 314, 182, 20, CAST).poly([(1530, 492), (1618, 492), (1618, 580)], CAST); post(p, 1880, 316, GROUND, 14, CAST, False)
    for x0, x1, y1 in ((1402, 1436, 26),):       # stacks: real flues, open to the void
        p.rect(x0-9, y1, x1-x0+18, 316-y1, FIRE).rect(x0, y1, x1-x0, 336-y1, 0); [p.rect(x0-11, y, 11, 5, SCORED).rect(x1, y, 11, 5, SCORED) for y in range(y1, 290, 46)]
    p.rect(1120, 784, 104, 14, LIGHT_); deck(m, [(1272, 786), (1290, 786)], 12); deck(m, [(1272, 640), (1290, 640)], 12)
    # --- recovery: cold side
    p.rect(1642, 928, 238, 26, SEAM); [deck(m, [(1642, y), (1880, y)], 13) for y in (846, 740, 610)]
    post(p, 1740, 316, 954, 18, CAST, False); post(p, 1868, 316, 954, 26, CAST, False); p.poly([(1722, 334), (1776, 334), (1758, 360), (1740, 360)], CAST).poly([(1846, 334), (1868, 334), (1868, 360)], CAST).poly([(1642, 334), (1668, 334), (1642, 364)], CAST)          # the wing's middle pier: every floor in it is loaded
    return m
def garden(m):
    p = m.P; p.rect(1026, 940, 198, 14, 'red-brick').rect(1100, 930, 124, 24, 'red-brick').rect(1164, 918, 60, 36, 'red-brick')
    for x0, x1, k in ((1032, 1094, 940), (1106, 1158, 930)): p.rect(x0, k, x1-x0, 5, 'rich-loam'); [p.rect(x, k-1, 1, 1, 'trellis-bud') for x in range(x0+6, x1-3, 9)]
    return m
def draw():
    m = Map('matterworks', 'Matterworks · Domino Run', W, H, version=2)
    structure(m); feed(m); water(m); heat(m); recovery(m); garden(m); stock.fill(m); dress.signals(m); line(m); dress.dress(m)
    m.fog, m.par, m.view, m.lighting = .30, .10, [96, 40, 960, 540], LIT | dict(ambient=.42, haze=.25, shafts=1.)
    m.about = 'Blast the orange plate at 216,219 with radius 14 and watch it travel right. Cut the bright link at 416,474 first and the water goes to the left sump.'
    m.lights = dress.lit(); return m


if __name__ == '__main__': print(save(draw()))
