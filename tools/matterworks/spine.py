"""The working parts of the Matterworks, all on Play, in the order they hand on. Cells of a 2048 x 1024 canvas.
Nothing here is timed, and nothing is painted into its later state: each part starts on what the part before it sends.

  release -> grains fall -> they close a gap -> pulse -> plug drops into the drain -> reservoir gate opens -> basin fills
  -> weir -> hearth burns -> fuse -> charge melts -> mould and ice -> trip plate -> run-off gate -> garden
  with the link cut: no plug, so the same water leaves by the drain to the left sump and stops there"""
import sys
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'salt_choir')]
from ship import ID, Map, np, CAST, SCORED, LIP, INK, SEAM, WELD, SIGNAL, HAZ, TILE
SYN, MESH, GRAIN = 'synaptech', 'memory-mesh', 'conductive-granules'
AMBER_, GREEN_, RED_ = 'signal-lamp@lamp-amber', 'signal-lamp@lamp-green', 'signal-lamp@lamp-red'
FIRE, LADLE = 'firebrick', 'ladle-lining'
W, H = 2048, 1024
RELEASE, LINK = (216, 219), (416, 474)                      # where to act: the orange plate, and the plug line's link

def cable(p, pts, m=MESH):
    """signal line, one cell wide, square corners. Never across a path of water: it would catch it like a gutter"""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]): p.rect(min(x0, x1), min(y0, y1), abs(x1-x0)+1, abs(y1-y0)+1, m)
    return p
def lamps(p, pts, w=8, h=3, m=AMBER_):
    """lamps that touch a line: dark until the pulse has passed, then lit for good"""
    for x, y in pts: p.rect(x, y, w, h, m)
    return p
def gate(p, x, y, n, t=4):
    """a shutter in a vertical opening: head on row y, curtain n rows below it (47 at most)"""
    p.rect(x, y, t, 1, 'shutter-cell').rect(x, y+1, t, n, 'shutter-slat')

def feed(m):
    """hopper, orange release, glazed chute, bunker with a four-cell gap in its floor contact, and an oil float for a battery"""
    p = m.P
    p.poly([(124, 118), (136, 118), (196, 200), (196, 226), (184, 226), (184, 206)], CAST).poly([(308, 118), (296, 118), (236, 200), (236, 226), (248, 226), (248, 206)], CAST)
    p.poly([(146, 134), (286, 134), (236, 203), (236, 214), (196, 214), (196, 203)], GRAIN)
    p.rect(196, 214, 40, 10, SIGNAL).rect(196, 217, 40, 2, HAZ)
    p.rect(190, 226, 6, 190, 'chemical-glass@glass-lab').rect(236, 226, 6, 190, 'chemical-glass@glass-lab')
    p.rect(122, 462, 30, 38, CAST).rect(126, 466, 22, 33, 'oil').rect(149, 499, 1, 1, 'oil-float').rect(148, 499, 1, 1, 'oil')
    p.rect(150, 499, 28, 1, SYN).rect(182, 499, 133, 1, SYN); return m           # the gap is to one side: a broken plate's crumbs land in the middle, and do not conduct
LIGHT_ = 'heat-shield-tile'          # what must hang free once a curtain has gone is light: a 'wall' cell weighs as much as 27 of concrete
def water(m):
    """tank, fall, basin with its drain under the fall, swell-clay plug, sump, weir and launder"""
    p = m.P
    # tank. The wall over the gate hangs from the roof girder and not on the curtain; the hood turns the jet down short of the weir
    p.rect(340, 90, 212, 44, LIGHT_).rect(340, 134, 20, 186, CAST).rect(540, 134, 12, 114, LIGHT_).rect(340, 296, 212, 24, CAST).poly([(486, 320), (552, 320), (486, 386)], CAST)
    p.rect(360, 150, 180, 146, 'water').rect(540, 248, 12, 48, 0); gate(p, 544, 248, 47)
    p.rect(552, 224, 60, 6, LIGHT_).rect(606, 230, 6, 104, LIGHT_)
    # the plug: swell clay in a hopper on the pier, its mouth over the drain
    p.rect(490, 546, 70, 224, CAST).rect(490, 522, 5, 24, LIGHT_).rect(486, 500, 74, 22, LIGHT_).rect(552, 522, 8, 88, LIGHT_).rect(536, 700, 24, 306, CAST); p.poly([(495, 522), (552, 522), (552, 648), (495, 552)], 'swell-clay')
    p.rect(552, 610, 8, 38, 0).rect(552, 610, 3, 38, 'swell-clay'); gate(p, 555, 610, 37); p.rect(552, 610, 3, 1, CAST).rect(559, 610, 1, 1, CAST)
    # drain pocket 562..606 in the basin floor, on a shelf that lets it out to the right, into the sump under the basin
    p.rect(560, 784, 200, 222, 0).rect(560, 742, 112, 34, CAST).rect(664, 736, 8, 6, CAST).poly([(560, 776), (660, 776), (560, 880)], CAST)
    p.poly([(606, 698), (764, 688), (764, 716), (606, 716)], CAST).rect(608, 699, 84, 15, LIGHT_).poly([(706, 716), (760, 716), (760, 800)], CAST).rect(760, 624, 12, 386, CAST).rect(760, 716, 26, 294, CAST)
    p.rect(560, 1006, 200, 18, CAST)
    for y in range(990, 890, -24): p.rect(560, y, 1, 4, 'float-switch').rect(550, y-2, 10, 8, GREEN_)         # sump gauge: each lamp sees its own float
    p.poly([(760, 624), (772, 624), (1062, 676), (1062, 686), (772, 642)], CAST); return m
def heat(m):
    """sodium hearth, coke basket, fuse, thermite charge on a glass floor. The hearth spills back under the launder's lip into the run-off tank"""
    p = m.P
    p.rect(1050, 730, 174, 36, FIRE).rect(1050, 712, 10, 18, FIRE).poly([(1130, 766), (1224, 766), (1224, 870)], FIRE).rect(1224, 316, 10, 638, FIRE).rect(1230, 316, 22, 638, CAST).rect(1230, 600, 42, 354, CAST).poly([(1252, 578), (1272, 600), (1252, 600)], CAST).rect(1230, 660, 5, 90, FIRE)
    p.rect(1060, 722, 164, 8, 'sodium').rect(1096, 720, 128, 2, 'quick-match').rect(1190, 712, 34, 8, 'straw-bale').rect(1190, 710, 34, 2, 'quick-match')         # no powder: Breakable counts a quick heap of it as a blast
    p.rect(1170, 680, 54, 8, FIRE).rect(1170, 664, 4, 16, FIRE).rect(1174, 664, 50, 16, 'coal').rect(1168, 662, 54, 2, 'quick-match').rect(1168, 664, 2, 46, 'quick-match').rect(1168, 710, 22, 2, 'quick-match')
    p.rect(1252, 474, 82, 14, FIRE).rect(1222, 482, 2, 182, 'quick-match').rect(1224, 480, 7, 14, 'sentry-plate')     # the fuse climbs the wall to a heat plate; a wire goes on from there, so no bearing wall burns through
    p.rect(1322, 334, 22, 156, FIRE).rect(1494, 334, 10, 156, FIRE)
    [p.rect(1344+k*5, 424, 2, 50, 'thermite-brick').rect(1346+k*5, 424, 3, 50, 'straw-bale') for k in range(30)]     # fins: a solid block only burns its skin
    p.rect(1344, 422, 150, 2, 'thermite-brick').rect(1344, 474, 150, 6, 'quick-match').rect(1344, 475, 5, 4, 'gunpowder').rect(1344, 480, 150, 4, 'glass-block')
    p.rect(1026, 828, 94, 14, CAST).poly([(1026, 842), (1110, 842), (1026, 900)], CAST).rect(1110, 828, 10, 14, CAST).rect(1110, 766, 10, 38, LIGHT_); p.rect(1110, 804, 10, 24, 0); gate(p, 1112, 804, 23); return m
def recovery(m):
    """lined mould, chill of ice under the edge of the pour, a trip plate at each end of the mould"""
    p = m.P
    p.rect(1310, 912, 320, 42, FIRE).rect(1322, 830, 10, 82, LADLE).rect(1452, 862, 12, 50, LADLE).rect(1322, 900, 142, 12, LADLE).rect(1290, 316, 32, 638, CAST)
    p.rect(1464, 846, 154, 66, 'ice'); p.rect(1323, 884, 9, 14, 'sentry-plate').rect(1452, 886, 8, 12, 'sentry-plate'); return m
def line(m):
    """last of all, so that no wall is drawn over a wire"""
    p = m.P
    cable(p, [(314, 499), (314, 505), (392, 505), (392, 474), (440, 474), (440, 505), (556, 505), (556, 609)])                    # to the plug, by way of the link
    cable(p, [(333, 505), (333, 405), (476, 405), (476, 308), (346, 308), (346, 112), (546, 112), (546, 247)])                      # the long way, under and over the tank, to its gate
    cable(p, [(559, 968), (546, 968), (546, 900), (476, 900), (476, 609), (346, 609)])                                           # sump to the bypass gallery
    cable(p, [(1322, 892), (1315, 892), (1315, 791), (1116, 791), (1116, 803)])                                                  # trip plate to the garden gate
    cable(p, [(1456, 898), (1456, 920), (1624, 920), (1624, 560)])                                                               # trip plate to the recovery hall
    cable(p, [(1230, 482), (1342, 482), (1342, 478)]); p.rect(1342, 477, 2, 1, 'glow-plug')                                        # heat plate to the igniter under the charge
    return m
