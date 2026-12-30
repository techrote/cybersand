"""The east tower, drawn in local cells. The dark well hangs over a meltwater relay.

A signal entering on the keel opens the crucible's side. Its toe still
serves as a manual release. One grain has to fall before the output comb
can empty. Only a real delivery to the basket opens the brine return.
"""
if __name__ == '__main__':
    from district import blank  # also selects the admitted drawing and native bench kits

from ship import *
from lights import light
import wells
from loads import settle

FIRE, TRIM, ARMOUR = 'firebrick', 'ladle-lining', 'mesh-concrete'
MESH = 'memory-mesh'
BASE = 1384


def conductor(p, pts):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        assert x0 == x1 or y0 == y1
        p.rect(min(x0, x1), min(y0, y1), abs(x1-x0)+1, abs(y1-y0)+1, MESH)


def recast(m):
    """Gravity run from the lined crucible through the thaw switch to the weigh basket."""
    p = m.P
    # The pot hangs from the cast header. The little orange toe is outside
    # its load path. A sill keeps the first crust back from the receiver.
    p.rect(116, 1030, 85, 33, CAST).rect(197, 1062, 10, 62, CAST)
    p.rect(110, 1062, 5, 62, 0).rect(101, 1070, 10, 46, CAST)
    p.rect(115, 1114, 84, 10, FIRE).rect(115, 1062, 84, 56, TRIM)
    p.rect(121, 1066, 72, 48, 0).rect(121, 1076, 72, 38, 'lava')
    # Carry the lip back to the riser. A hot fireclay toe lost its edge
    # as the side opened and dropped heavy stock onto the ice.
    p.rect(115, 1114, 92, 10, CAST).rect(115, 1114, 92, 2, TRIM)
    p.rect(165, 1120, 24, 2, SIGNAL)
    p.rect(115, 1124, 35, 8, CAST)
    p.poly([(150, 1124), (163, 1124), (150, 1163)], CAST)
    p.rect(115, 1062, 6, 62, CAST)
    # The keel lead comes up beside the ladder, never across an open hatch.
    p.rect(193, 1078, 14, 36, 0).rect(194, 1078, 4, 1, 'shutter-cell')
    p.rect(194, 1079, 4, 35, 'shutter-slat')
    conductor(p, [(0, 1391), (104, 1391), (104, 1044), (196, 1044), (196, 1077)])
    p.rect(105, 1292, 7, 16, 'signal-lamp@lamp-amber')
    p.rect(172, 1045, 16, 5, 'signal-lamp@lamp-amber')
    p.rect(115, 1132, 28, 252, CAST).rect(143, 1132, 7, 144, TRIM)
    p.rect(142, 1276, 121, 18, TRIM).rect(143, 1294, 120, 90, CAST)
    # Ice can freeze a through-bearing as the stream moves. Both edges
    # of the charge have clearance from the piers at the start.
    p.rect(150, 1250, 80, 26, TILE).rect(157, 1190, 67, 60, 'ice')
    p.rect(230, 1272, 24, 4, 'hydraulic-lime').rect(253, 1240, 10, 36, TILE)
    # In Breakable the ice and tilting crust can trap water on *top*
    # of the melt. Sense both levels. A hot front reaching the wall
    # between them also trips an irreversible emergency deluge.
    p.rect(253, 1243, 1, 10, 'float-switch@float-ribs')
    p.rect(253, 1253, 1, 13, 'sentry-plate')
    p.rect(253, 1266, 1, 6, 'float-switch@float-ribs')
    conductor(p, [(254, 1243), (254, 1271)])
    # Read both banks. Lava can cap the trench before water reaches the
    # far wall. The near pickup wraps the sill and faces the first lime
    # to set. Its buried wire passes underneath all 23 exposed lime cells.
    p.rect(224, 1250, 6, 1, 'float-switch@float-ribs')
    p.rect(229, 1251, 1, 21, 'float-switch@float-ribs')
    conductor(p, [(228, 1251), (228, 1277), (254, 1277), (254, 1269)])
    # It is deliberately possible to cut the exposed carrier under the tank.
    p.rect(263, 1168, 34, 216, CAST).rect(297, 1168, 104, 20, CAST)
    # Landing the well on the slats instead tore the machine apart.
    # Put a ten-cell air gap between the header and the girders above.
    p.rect(240, 1030, 34, 200, CAST).rect(246, 1228, 27, 15, CAST)
    p.rect(270, 1050, 135, 10, 0).rect(274, 1030, 128, 19, CAST)
    p.rect(270, 1030, 4, 30, CAST).rect(270, 1072, 14, 96, CAST)
    p.rect(270, 1060, 131, 12, ARMOUR).rect(284, 1060, 117, 19, 'heat-shield-tile')
    p.rect(284, 1094, 110, 74, 'water').rect(394, 1079, 7, 45, 'heat-shield-tile')
    p.rect(395, 1124, 4, 1, 'shutter-cell').rect(395, 1125, 4, 43, 'shutter-slat')
    conductor(p, [(254, 1269), (279, 1269), (279, 1066), (396, 1066), (396, 1123)])
    p.rect(280, 1238, 9, 18, 'signal-lamp@lamp-frost')
    # Open launder into a refractory return, with its own pier beneath the slope.
    p.poly([(401, 1168), (509, 1190), (509, 1204), (401, 1188)], CAST)
    p.rect(411, 1182, 22, 202, CAST).rect(433, 1230, 14, 154, FIRE)
    p.rect(447, 1340, 173, 44, FIRE).rect(447, 1332, 163, 8, 'sodium')
    p.rect(610, 1064, 10, 276, FIRE).rect(620, 1064, 12, 320, CAST)
    # Steam must rise directly under the bell. The adjacent blind stack
    # first receives smoke through a baffle and retains soot in its crown.
    p.rect(528, 1120, 82, 10, FIRE).rect(528, 1130, 6, 74, FIRE)
    p.rect(534, 1129, 37, 1, 'steam-bell').rect(571, 1129, 6, 1, 'boiler-scale')
    p.rect(577, 1129, 6, 1, 'steam-trap')
    p.rect(583, 1120, 27, 10, 0).rect(583, 1129, 27, 1, 'smoke-baffle')
    p.rect(578, 1064, 5, 56, FIRE).rect(583, 1064, 27, 4, FIRE)
    p.rect(583, 1068, 27, 1, 'soot-bed')
    p.rect(571, 1128, 39, 1, 0)
    p.rect(571, 1128, 12, 1, FIRE)
    p.rect(684, 1058, 18, 6, 'signal-lamp@lamp-amber')
    p.rect(565, 1046, 175, 11, CAST).rect(565, 1057, 12, 63, CAST)
    p.rect(610, 1058, 22, 6, CAST).rect(720, 1058, 13, 326, CAST)
    # The lead follows the west jamb and loops over the smoke gallery.
    conductor(p, [(534, 1128), (545, 1128), (545, 1110), (577, 1110),
                  (577, 1057), (720, 1057), (720, 1120), (637, 1120)])
    # The steam bell spends one pilot only. Its one-cell sealed chute ends
    # on a counter, which feeds the *separate* diode bus over the carmine bank.
    p.rect(632, 1111, 88, 9, ARMOUR).rect(637, 1121, 1, 1, 'drop-glass')
    p.rect(632, 1121, 5, 66, CLEAR).rect(638, 1121, 5, 66, CLEAR)
    p.rect(632, 1187, 5, 2, ARMOUR).rect(637, 1187, 1, 1, 'glass-counter')
    p.rect(638, 1187, 82, 1, 'diode-plate').rect(645, 1188, 67, 1, 'drop-glass@drop-carmine')
    p.rect(645, 1182, 10, 5, 'signal-lamp@lamp-amber')
    p.rect(632, 1192, 88, 1, 'cullet-chute@chute-jade')
    p.rect(632, 1320, 88, 20, ARMOUR).rect(632, 1319, 88, 1, 'glass-counter')
    p.rect(643, 1320, 68, 1, MESH).rect(660, 1321, 32, 6, 'signal-lamp@lamp-green')
    p.rect(658, 1340, 34, 44, CAST)
    # Real arrival in the deep basket releases the polishing bath back
    # under the first header. This return uses neither upstream signal.
    p.rect(354, 1196, 57, 47, ARMOUR).rect(360, 1201, 45, 36, 0)
    p.rect(360, 1207, 45, 30, 'brine')
    p.rect(354, 1205, 6, 32, 0).rect(355, 1205, 4, 1, 'shutter-cell')
    p.rect(355, 1206, 4, 31, 'shutter-slat')
    p.rect(297, 1279, 114, 5, 'copper-laminate').rect(302, 1278, 90, 1, 'sea-cement')
    conductor(p, [(644, 1320), (626, 1320), (626, 1375), (422, 1375),
                  (422, 1198), (357, 1198), (357, 1204)])
    p.rect(415, 1253, 7, 14, 'signal-lamp@lamp-green')


def plenum(m):
    """A cast-rack discharge or a cut through the orange seal starts this firebox.

    The far oil pocket has a full Metal lid. The live pocket has an open
    throat below the thermite blades, then one row of smoke baffles to a
    hood. The smoke eye looks UP into that hood. Its output exhausts a
    reservoir of condensate through a normally closed slat gate.
    """
    p = m.P
    # Condensate bell with spare space above a cold catcher
    p.rect(354, 62, 154, 8, ARMOUR).rect(354, 70, 8, 230, ARMOUR)
    p.rect(362, 174, 28, 126, CAST).rect(390, 174, 65, 10, CAST)
    p.poly([(390, 184), (455, 184), (390, 243)], CAST)
    p.rect(362, 52, 112, 11, CAST)
    p.rect(362, 70, 113, 6, 'condenser-fin').rect(362, 76, 113, 26, 'steam')
    # A deeper cantilever on a full pier keeps the east end of this tray
    # intact when the original gas load returns as liquid.
    p.rect(475, 70, 8, 52, ARMOUR).rect(362, 164, 121, 27, CAST)
    p.rect(438, 191, 24, 80, CAST)
    p.rect(477, 122, 4, 1, 'shutter-cell').rect(477, 123, 4, 41, 'shutter-slat')
    p.rect(455, 271, 54, 29, TILE).rect(455, 201, 7, 70, TILE)
    p.rect(462, 265, 39, 6, 'sea-cement').rect(501, 265, 5, 6, 'float-switch')
    p.rect(500, 271, 8, 12, 'signal-lamp@lamp-green')
    # Smokebox. Oil on the right sits directly behind a continuous baffle.
    p.rect(508, 62, 216, 8, FIRE).rect(508, 70, 10, 230, FIRE)
    p.rect(714, 70, 10, 230, FIRE).rect(518, 288, 196, 12, FIRE)
    p.rect(518, 70, 196, 1, 'soot-bed')
    p.rect(518, 119, 196, 7, 'metal').rect(531, 119, 140, 6, 0)
    p.rect(531, 125, 140, 1, 'smoke-baffle')
    p.rect(518, 119, 13, 1, 'smoke-eye@smoke-port')
    conductor(p, [(530, 120), (513, 120), (513, 114), (478, 114), (478, 121)])
    p.rect(486, 109, 14, 5, 'signal-lamp@lamp-amber')
    p.rect(518, 198, 196, 8, 'metal').rect(538, 198, 68, 8, 0)
    p.rect(620, 206, 9, 82, 'metal')
    p.rect(518, 279, 102, 9, 'oil').rect(629, 279, 85, 9, 'oil')
    # A cast crown hangs the water jar clear of the hot shelf.
    p.rect(606, 126, 65, 15, CAST)
    p.rect(608, 141, 63, 38, TILE).rect(613, 145, 53, 27, 'water')
    p.rect(608, 165, 5, 7, 0).rect(609, 165, 3, 1, 'shutter-cell')
    p.rect(609, 166, 3, 6, 'shutter-slat')
    p.rect(608, 172, 5, 3, SIGNAL).rect(608, 161, 5, 3, SIGNAL)
    # Only water *below* the cast plug rack can request ignition. The
    # amber pilot visible at the far corner is on this lead, before the gate.
    p.rect(250, 292, 30, 1, 'float-switch@float-ribs')
    conductor(p, [(264, 293), (264, 305), (718, 305),
                  (718, 143), (610, 143), (610, 164)])
    p.rect(674, 144, 17, 4, 'signal-lamp@lamp-amber')
    p.rect(265, 293, 16, 5, 'signal-lamp@lamp-green')
    p.rect(531, 194, 100, 4, 'glass-block')
    p.rect(541, 185, 70, 9, 'sodium').rect(542, 183, 64, 2, 'quick-match')
    for x in range(544, 600, 5):
        p.rect(x, 164, 2, 19, 'thermite-brick').rect(x+2, 164, 3, 19, 'straw-bale')
    p.rect(544, 162, 57, 2, 'quick-match').rect(518, 162, 26, 5, 'quick-match')


def sockets(m):
    """Removable copper backing under the optical shop's twenty cast beads."""
    p = m.P
    # Float the rack on one centre foot. A connection through the roof
    # or the side pier makes cooling the plugs a building load change.
    p.rect(201, 196, 8, 102, CAST).rect(327, 196, 8, 102, CAST)
    p.rect(199, 190, 2, 110, 0).rect(335, 190, 1, 110, 0)
    p.rect(209, 211, 20, 10, CAST).rect(303, 211, 24, 10, CAST)
    p.rect(209, 254, 37, 38, CAST).rect(287, 254, 40, 38, CAST)
    p.rect(209, 292, 118, 6, TILE).rect(251, 298, 26, 2, CAST)
    p.rect(229, 192, 4, 31, 'metal').rect(299, 192, 4, 31, 'metal')
    p.rect(233, 201, 66, 19, 'water').rect(233, 220, 66, 3, 'copper')
    p.rect(209, 221, 20, 2, 'metal').rect(303, 221, 24, 2, 'metal')
    # Permanent glass shoulders establish the rack's material strength
    # before the twenty separate molten beads cool into glass.
    p.rect(201, 251, 45, 3, CAST).rect(287, 251, 48, 3, CAST)
    p.rect(239, 251, 7, 3, 'glass').rect(287, 251, 10, 3, 'glass')
    for x in range(246, 286, 2):
        p.rect(x, 251, 1, 3, 'copper-pipe').rect(x+1, 251, 1, 1, 0)
        p.rect(x+1, 252, 1, 1, 'molten-glass').rect(x+1, 253, 1, 1, 'copper')
    p.rect(286, 251, 1, 3, 'copper-pipe')


def instrument(m):
    """Retain the optical path, mounts and shutter tray as one matched instrument.

    Rebuild the surrounding supports and approach. Only the 604 by 694
    octagonal frame and its interior come from the R&D donor.
    """
    source = Map('well', 'Well', wells.W, wells.H, version=2)
    wells.structure(source)
    wells.well(source)
    for plane in ('P', 'D', 'B'):
        getattr(m, plane).a[312:1006, 122:726] = getattr(source, plane).a[137:831, 956:1560]
    m.keep_walls.append([202, 579, 200, 200])
    m.lights.extend([
        light('spot', 196, 675, 0, spread=30, reach=700, falloff=.1, soft=.02,
              strength=4., colour='eaf4ff', name='Bench collimator'),
        light('spot', 586, 447, 121, spread=44, reach=470, falloff=.45, soft=.25,
              strength=1.9, colour='ffdcae', name='Hoist flood', mounted=True),
        light('spot', 337, 1192, 68, spread=84, reach=222, falloff=.65, soft=.3,
              strength=1.8, colour='ffbb73', name='Mould shop')])
    # Close the old vault access onto a solid plinth. Main entrance is
    # through the west jamb at the end of the stepped maintenance shaft.
    p = m.P
    p.rect(588, 972, 26, 34, CAST).rect(588, 972, 26, 2, LIP)
    m.D.rect(595, 960, 16, 46, 0)
    p.rect(112, 1006, 638, 24, CAST).rect(112, 1006, 638, 2, SHEET)
    p.rect(112, 1023, 638, 4, SCORED).rect(112, 1027, 638, 2, INK)
    # Loads bypass the water gate and the thaw plug. The two keystone
    # piers land beside the instruments instead of across their mouths.
    post(p, 95, 858, BASE, 20, CAST, False)
    post(p, 266, 1030, 1060, 28, CAST, False)
    post(p, 612, 1030, 1046, 22, CAST, False)
    post(p, 730, 300, BASE, 22, CAST, False)
    p.rect(720, 420, 12, 450, CAST).rect(752, 300, 16, 1006, CAST)
    p.poly([(216, 1030), (336, 1030), (303, 1060), (260, 1060)], CAST)
    p.poly([(555, 1030), (678, 1030), (648, 1046), (576, 1046)], CAST)
    p.poly([(692, 1030), (740, 1030), (740, 1065)], CAST)
    # West shaft. Real holds, changing work landings, a route past
    # the doorway and a second flight down to the furnace service floor.
    post(p, 6, 300, BASE, 14, CAST, False)
    for i, floor in enumerate((426, 548, 687, 839, 1006, 1168, 1272)):
        lower = floor > 840
        east = 128 if floor < 840 else 97
        wells.walk(m, [(20, floor), (east, floor)], t=14)
        way_down(m, 28, 54, floor, 14, to=(548, 687, 839, 1006, 1168, 1272, BASE)[i],
                 steps=rungs(floor+14, (548, 687, 839, 1006, 1168, 1272, BASE)[i]), side=20)
        if floor != 839:
            well_lip = 92 if lower else 116
            p.rect(well_lip-7, floor-3, 7, 3, SCORED)
            bulkhead(m.D, well_lip-6, floor-32)
    p.rect(95, 853, 42, 10, CAST)
    way_down(m, 62, 89, 300, 12, to=426, hang=True)
    for j in (426, 687, 1006, 1272):
        works(m, 22, j-80, 72 if j > 840 else 96, 80, step=31, tubes=(57,))
    fill(m, 60, 426, ('rack', 48, 54))
    wells.dewar(m.D, 70, 548, 26, 58, AMBER)
    fill(m, 62, 687, ('desk', 48))
    fill(m, 60, 839, ('cab', 26, 40))
    fill(m, 58, 1006, ('bottles', 32))
    fill(m, 60, 1168, ('slab', 22, 40))
    fill(m, 60, 1272, ('xfmr', 28))
    fill(m, 54, BASE, ('stores', 36, 2))
    for y, ink in ((460, WHITE), (743, AMBER), (1090, AMBER), (1327, WHITE)):
        pendant(m.D, 76, y, 18, ink)


def clean_deck(m):
    """Skylight wing. Pale ceramic metrology, a low service gallery and blackened smokebox."""
    p, b, d = m.P, m.B, m.D
    wells.walk(m, [(0, 300), (740, 300)], 12)
    # Low bow slope, then a raised casing with three vent heads
    wells.walk(m, [(8, 126), (84, 126), (144, 68), (323, 68), (365, 48), (681, 48), (739, 112)], 14, ribs=False)
    post(p, 10, 126, 224, 12, CAST, False)
    post(p, 724, 104, 300, 17, CAST, False)
    p.rect(336, 62, 18, 238, CAST)
    p.rect(494, 48, 24, 20, CAST).rect(648, 48, 22, 20, CAST)
    p.rect(120, 176, 219, 14, CAST).rect(120, 176, 219, 2, LIP)
    p.rect(18, 211, 122, 13, CAST).rect(18, 211, 122, 2, LIP)
    p.rect(120, 174, 18, 37, CAST)
    p.rect(18, 184, 7, 27, CAST)
    p.rect(182, 76, 16, 111, CAST)
    p.rect(116, 224, 12, 26, CAST)
    p.rect(108, 248, 28, 6, CAST).rect(112, 254, 20, 1, WHITE)
    way_down(m, 40, 68, 211, 13, to=300, hang=True)
    wells.cleanroom(m, 200, 84, 135, 92, c=14)
    wells.vac(d, 215, 176, 78, 37)
    wells.dewar(d, 296, 176, 23, 54)
    works(m, 24, 143, 94, 68, wall=SEAM, tubes=(53,))
    fill(m, 73, 211, ('sink', 33))
    lab(m, 0, 224, 201, 76, tubes=(12, 75, 145))
    fill(m, 78, 300, ('spin', 32), ('bench', 42), ('scopes', 38))
    works(m, 201, 190, 135, 110, wall=INK, tubes=(211, 292))
    # No second copper line behind the real copper when the tank drains.
    b.rect(229, 199, 74, 24, INK)
    panels(b, 359, 70, 149, 224, CHAMBER, INK, 27, 60)
    panels(b, 518, 70, 196, 224, 'industrial-brick@brick-soot', INK, 36)
    # The space under the condenser is a valve room.
    lab(m, 390, 184, 65, 116, tubes=(415,))
    wells.column(b, 398, 300, 54)
    wells.dewar(d, 414, 300, 24, 58, AMBER)
    for x, y, tint in ((382, 83, WHITE), (431, 83, WHITE), (542, 73, AMBER),
                       (640, 73, AMBER), (544, 210, AMBER), (656, 210, WHITE)):
        tubelight(d, x, y, 26, tint)
    for x in (386, 429, 580, 628, 668):
        p.rect(x, 29, 24, 19, CAST).rect(x-3, 25, 30, 6, LIP)
        for y in range(32, 46, 4):
            p.rect(x+3, y, 18, 2, INK)
    # Second, unlit catch is deliberately separate behind the metal septum.
    for x in (523, 638):
        b.rect(x, 276, 66, 2, HAZ)
    p.rect(748, 214, 14, 950, WELD)
    tube(b, [(756, 152), (756, 1378)], 13, COPPER, collar=67)


def hot_shop(m):
    p, b, d = m.P, m.B, m.D
    panels(b, 115, 1030, 614, 354, INK, 'steel-plate@steel-grease', 53, 112)
    works(m, 116, 1050, 138, 226, wall='industrial-brick@brick-soot', tubes=(145, 220))
    works(m, 298, 1189, 113, 195, wall='steel-plate@steel-teal', tubes=(333,))
    wells.press(d, 312, BASE, 38, 75)
    wells.kiln(d, 354, BASE, 53, 69)
    wells.welder(b, 327, 1284)
    p.rect(297, 1188, 22, 90, CAST).rect(399, 1243, 12, 36, CAST)
    p.rect(297, 1284, 114, 12, CAST).rect(300, 1293, 23, 91, CAST)
    p.rect(401, 1293, 10, 91, CAST)
    for x in (322, 365):
        b.rect(x, 1072, 4, 95, SCORED)
    for y in (1094, 1120, 1140, 1160):
        d.rect(386, y, 6, 1, SHEET)
    tubelight(d, 302, 1072, 46, WHITE)
    panels(b, 447, 1130, 163, 210, 'industrial-brick@brick-grime', 'steel-plate@steel-matte', 34)
    b.rect(444, 1329, 164, 3, 'painted-steel@paint-oxide')
    for x in (481, 563):
        tube(b, [(x, 1200), (x, 1320)], 8, DARK, collar=35)
        for y in (1197, 1316):
            bezel(b, x-8, y, 16, 10, 3, 2, VESSEL, INK)
    for x, y, tone in ((455, 1208, AMBER), (658, 1342, AMBER), (338, 1294, AMBER)):
        tubelight(d, x, y, 24, tone)
    tubelight(d, 544, 1132, 14, WHITE)
    tubelight(d, 684, 1127, 18, WHITE)
    p.rect(406, 1030, 14, 125, CAST)
    p.rect(406, 1145, 82, 10, CAST).rect(406, 1145, 82, 2, LIP)
    p.line([(420, 1110), (456, 1147)], CAST, 7)
    crane(d, 414, 556, 1036, 474, 49)
    fill(m, 428, 1145, ('rack', 48, 46))
    for x in (634, 705):
        tube(b, [(x, 1128), (x, 1312)], 8, wells.CHROME, collar=40)
    for x in range(304, 592, 54):
        b.rect(x, 1032, 22, 4, 'steel-pipe@duct-bone')
    rail_(d, 632, 1320, 88)
    for x in range(451, 605, 32):
        d.rect(x, 1342, 14, 3, HAZ)
    # The upper service seal. Split shoes dress the hot pot below.
    for x, y in ((607, 159), (607, 176)):
        pilot(d, x, y)
    # The full-depth test wall stays dark enough to read the falling cullet.
    b.rect(641, 1124, 60, 192, SOOT)


def fittings(m):
    """Valve jaws flank the actual slats. Keep the sightlines down both chutes."""
    p, b, d = m.P, m.B, m.D
    for x, top, foot in ((196, 1078, 1114), (397, 1124, 1168),
                         (357, 1205, 1237), (479, 122, 164), (610, 165, 172)):
        for y in (top-4, foot):
            d.rect(x-10, y, 20, 4, 'brass-panel@brass-rivet')
            d.rect(x-10, y, 20, 1, SHEET).rect(x-5, y+1, 10, 2, HAZ)
        if foot-top > 10:
            b.rect(x-3, top, 6, foot-top, INK)
            d.rect(x+6, top+1, 2, foot-top-2, 'bronze')
    # Three water contacts. Read top to bottom as the header drains.
    # None touches the control lead or the valve head.
    for y in (1104, 1131, 1158):
        p.rect(283, y, 1, 5, 'float-switch').rect(281, y, 2, 5, 'signal-lamp@lamp-frost')
    # The upper lamp reads the steam lead. The lower one waits for glass.
    p.rect(646, 1121, 13, 4, 'signal-lamp@lamp-frost')
    b.rect(643, 1134, 76, 45, 'steel-plate@steel-grease')
    for x in (663, 683, 703):
        cylinder(b, x-5, 1179, 11, 39, DARK, top=4, bands=(.35, .79))
    for y in (1126, 1144, 1162, 1180):
        d.rect(643, y, 5, 1, SHEET)
    # The new salt charge sits directly above its copper bed.
    for x, y, w in ((119, 1059, 79), (284, 1083, 109),
                    (362, 1203, 42), (232, 196, 67), (365, 78, 105)):
        b.rect(x, y, w, 3, SCORED).rect(x, y, w, 1, LIP)
    for x in (304, 327, 350, 373, 396):
        b.rect(x, 1268, 2, 8, 'copper').rect(x-2, 1267, 6, 2, 'bronze')
    d.rect(634, 1189, 9, 2, YEL)
    # Rack end plates, set back from the removable plug and its clamps.
    for x in (236, 292):
        d.rect(x, 240, 4, 11, WELD).rect(x, 240, 1, 11, LIP)


def build(m):
    m.P.rect(0, BASE, m.w, 24, CAST)
    infill(m, 2, 310, 751, 1074, 406, dense=.47, near=1)
    infill(m, 100, 116, 618, 194, 407, dense=.47, near=1)
    clean_deck(m)
    sockets(m)
    plenum(m)
    instrument(m)
    recast(m)
    hot_shop(m)
    fittings(m)
    return settle(m)


def check():
    """Run from the command line with SALT_PLAYER set as for tools/matterworks/bench.py.

    Workbench headless World crops, four workers, finite edits, no Breakable.
    The two controls for the lower line interrupt different physical handoffs.
    """
    import hashlib
    import bench as native

    def frames(crop, ticks, edits):
        raw = crop.astype('<u4').view('u1').reshape(-1, 4)[:, :3].tobytes()
        print('Play', hashlib.sha256(raw).hexdigest())
        rows = native.run(crop, ticks, edits, workers=4, timeout=300)
        print(native.run.log)
        return {t: native.material(frame) for t, frame in rows}

    def count(a, mat):
        return int(np.count_nonzero(a == ID[mat]))

    plane = build(blank(768)).P.a
    for sealed in (False, True):
        crop = plane[:512].copy()
        if sealed:
            crop[125, 531:671] = ID['metal']
        print('sealed flue' if sealed else 'working flue')
        # Remove the carrier pins after cooling to check the *cast glass*
        # holds water independently. Then release six plugs without removing
        # the interleaved pipe separators or touching the firebox.
        edits = [(820, 260, 220, 14, 3, 'empty')]
        edits += [(820, x, 253, 1, 1, 'empty') for x in range(247, 287, 2)]
        edits += [(1000, x, 252, 1, 1, 'empty') for x in range(247, 259, 2)]
        upper = frames(crop, [820, 1000, 1250, 1850, 2000, 3200], edits)
        assert count(upper[820][251:254, 246:286], 'glass') == 20
        assert count(upper[1000][253, 246:286], 'copper') == 0
        assert count(upper[1000][254:292, 209:327], 'water') == 0
        assert count(upper[1000][223:251, 209:327], 'water') > 500
        assert count(upper[1000][165:172, 608:613], 'shutter-slat') == 18
        assert count(upper[1250][251:254, 246:286], 'glass') == 14
        downstream = count(upper[1250][254:292, 209:327], 'water')
        assert downstream > 500
        assert count(upper[1850][165:172, 608:613], 'shutter-slat') == 0
        assert count(upper[1850], 'fire') > 0
        oil = count(upper[3200][:, 518:620], 'oil')
        shielded = count(upper[3200][:, 629:714], 'oil')
        smoke = count(upper[2000][71:119, 518:714], 'smoke')
        coal = count(upper[3200], 'coal')
        discharge = count(upper[3200][164:272, 460:508], 'water')
        print('casting run-off', downstream, 'oil open/sealed', oil, shielded,
              'hood smoke', smoke, 'coal', coal, 'condensate', discharge)
        assert oil < 700 and shielded == 765
        assert (smoke == coal == discharge == 0) if sealed else (smoke and coal and discharge > 500)

    for mode in ('keel', 'blocked pilot', 'missing bell', 'manual'):
        print(mode)
        crop = plane[896:].copy()
        if mode == 'blocked pilot':
            crop[1154-896, 637] = ID['metal']
        if mode == 'missing bell':
            crop[1129-896, 534:571] = ID['ceramic-tile']
        # A local pulse on the keel tests the port. The full-length buried
        # lead is exercised separately by the integrated Workbench take.
        edits = [(120, 169, 218, 16, 10, 'empty')] if mode == 'manual' else [(120, 4, 494, 2, 1, 'spark')]
        lower = frames(crop, [120, 900, 1500, 1850, 2450, 3400], edits)
        assert count(lower[120], 'sodium') == 1304 and count(lower[120], 'cullet') == 0
        assert count(lower[120], 'drop-glass') == 68
        assert count(lower[900][:, 194:198], 'shutter-slat') == (140 if mode == 'manual' else 0)
        hot = lower[1500 if mode == 'manual' else 1850]
        lime = count(lower[900], 'concrete')
        jets = count(hot[294:, 447:608], 'water')
        fire = count(hot, 'fire')
        steam = count(hot, 'steam')
        final = lower[3400]
        assert lime and jets and fire and steam and count(final, 'sodium') < 100
        grain = count(final[225:291, 637], 'cullet')
        glass = count(final[304:, 632:720], 'cullet')
        bank = count(final[1188-896, 645:712], 'drop-glass')
        brine = count(final[347:383, 297:411], 'brine')
        patina = count(final[347:388, 297:411], 'verdigris-copper')
        paving = count(final[347:388, 297:411], 'cobblestone')
        print('lime set', lime, 'water', jets, 'fire', fire, 'steam', steam,
              'pilot/bank/basket', grain, bank, glass, 'return brine/patina/paving', brine, patina, paving)
        assert grain == (0 if mode == 'missing bell' else 1)
        if mode == 'blocked pilot':
            assert final[1153-896, 637] == ID['cullet']
        if mode in ('blocked pilot', 'missing bell'):
            assert bank == 67 and glass == brine == patina == paving == 0
        else:
            assert final[1186-896, 637] == ID['cullet']
            assert bank == 0 and glass == 67 and brine and patina and paving


if __name__ == '__main__':
    check()
