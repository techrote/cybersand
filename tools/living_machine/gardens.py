"""Orchard transept, wet stairs and the tide cellars, in garden-local cells.

The orchard and orchid case hang over different floors. Nothing bears on
the nursery gate. The keel is supplied again by the ship after assembly.
"""

from pathlib import Path
import sys

if __name__ == '__main__':
    tools = Path(__file__).resolve().parents[1]
    sys.path[:0] = [str(tools / 'salt_choir'), str(tools / 'matterworks')]

from flora import *
from lights import light
from growladder import wet_ladder, orchids, basin, OLD, WARM

KEEL = 1384
SLATE = 'granite-block@granite-dark'


def framework(m):
    p, d, b, f = m.P, m.D, m.B, m.F
    p.rect(0, KEEL, 1344, 24, CAST)
    f.rect(0, 140, 1344, KEEL - 140, SOOT)
    for x in range(8, 1320, 102):
        tube(f, [(x, 144), (x, 1390)], 34, DARK if x % 4 else BLACK, collar=212)
        tube(f, [(x + 28, 144), (x + 28, 1390)], 9, RUST, collar=302)
    for y in range(280, 1300, 161):
        f.rect(0, y, 1344, 8, INK).rect(0, y, 1344, 2, SCORED)
    deck(m, [(0, 300), (1344, 300)], 13, plate=OLD)
    for x0, x1, y in [
        (20, 352, 684),
        (352, 766, 740),
        (812, 1300, 574),
        (812, 1300, 774),
        (16, 352, 863),
        (16, 352, 1007),
        (352, 766, 963),
        (766, 1300, 939),
        (352, 1300, 1178),
    ]:
        deck(m, [(x0, y), (x1, y)], 14, plate=CAST, rail=None)
    deck(m, [(20, 1150), (352, 1150)], 13, plate=CAST, rail=None)
    for x, top, cuts in [
        (8, 300, (684, 863, 1007)),
        (352, 300, (684, 740, 863, 963, 1150)),
        (766, 300, (740, 939, 963, 1178)),
        (812, 300, (574, 774, 939)),
        (1292, 300, (574, 774, 939, 1178)),
    ]:
        pier(m, x, top, KEEL, w=16, shuts=cuts, cap=False, body=CAST)
    for x, y0, y1, w in [
        (191, 684, KEEL, 14),
        (552, 740, 963, 18),
        (614, 963, KEEL, 16),
        (977, 774, KEEL, 16),
        (1150, 939, KEEL, 16),
        (1080, 574, 774, 12),
    ]:
        post(p, x, y0, y1, w, CAST, False)
    # The spout pier forks at the beam over the wet stairs.
    p.rect(428, 466, 14, 37, CAST)
    p.rect(428, 310, 14, 158, CAST)
    p.rect(76, 313, 9, 9, CAST)
    for x0, y, to, side in [
        (150, 300, 352, None),
        (728, 300, 500, 766),
        (1224, 300, 430, None),
        (154, 684, 863, None),
        (30, 863, 1007, 24),
        (151, 1007, 1150, None),
        (305, 684, 863, None),
        (306, 863, 1007, None),
        (306, 1007, 1150, None),
        (306, 1150, KEEL, None),
        (398, 740, 963, None),
        (383, 963, 1178, 368),
        (386, 1178, KEEL, 368),
        (716, 740, 963, 766),
        (716, 963, 1178, 766),
        (716, 1178, KEEL, 766),
        (837, 774, 939, 828),
        (837, 939, 1178, 828),
        (837, 1178, KEEL, None),
        (1110, 939, 1178, 1150),
        (1110, 1178, KEEL, 1150),
        (1235, 774, 939, None),
        (1246, 939, 1178, 1292),
        (1246, 1178, KEEL, 1292),
    ]:
        way_down(m, x0, x0 + 26, y, 14, to, hang=side is None, steps=rungs(y + 14, to) if side else (), side=side or 0)
    # Open the landing of the long eastern riser. Its holds are cut steel.
    way_down(m, 785, 811, 300, 14, KEEL, steps=rungs(314, KEEL), side=782)
    ladder(d, 42, 306, 683)
    for y in rungs(314, 684):
        ledge(p, 24, y, 1)
    way_down(m, 48, 74, 300, 14, 684, ladder_=False)


def sunroom(m):
    p, d, b = m.P, m.D, m.B
    # Tension rods of the overhead garden vanish into the ship's crown.
    for x in (215, 496, 804, 1075):
        post(p, x, 0, 118, 10, OLD, False)
    truss(p, 122, 1190, 100, 22, 27)
    for x in (168, 376, 592, 809, 1024, 1154):
        p.rect(x, 72, 6, 55, LIP).rect(x + 2, 72, 3, 55, WELD)
    for i, (x0, x1) in enumerate(((168, 376), (376, 592), (592, 809), (809, 1024), (1024, 1154))):
        cloth, hem = [('cardboard', 'straw-bale'), (CHAMBER, 'copper'), ('oilcloth', YEL)][i % 3]
        for x in range(x0, x1, 4):
            u = (x - x0) / (x1 - x0)
            y = 46 + (34 - i * 3) * 4 * u * (1 - u)
            b.rect(x, y, 4, 26, cloth).rect(x, y, 4, 3, hem).rect(x, y + 20, 4, 2, hem)
        for x in range(x0 + 10, x1 - 20, 34):
            b.rect(x, 123, 31, 138, WARM).rect(x, 192, 31, 3, SCORED)
        tubelight(d, x0 + 32, 122, 48, AMBER)
    # Fruit is drawn behind, living climbers on real bars on the hanging frame.
    for i, x in enumerate((202, 408, 860)):
        crop(b, x, x + 125, 128, 108, 151 + i, ('sulfur-block', 'fan-coral', 'quick-match'), 21)
        p.rect(x, 122, 4, 113, OLD).rect(x + 112, 122, 4, 113, OLD)
        p.rect(x - 8, 234, 132, 7, OLD).rect(x - 8, 234, 132, 1, LIP)
        for q in range(x + 16, x + 100, 28):
            p.rect(q, 233, 1, 1, 'bloom-climber')
        tubelight(d, x + 37, 241, 43, WHITE)
    b.rect(558, 122, 270, 178, SLATE)
    tips = gnarl(b, 682, 299, 148, 17, 17, spread=1.45, reach=2)
    for i, (x, y) in enumerate(tips):
        clumps(b, x, y, 30, 18, 37 + i, LILAC[1:])
    wisteria(d, tips, 26, 51)
    bed(m, 569, 708, 300, 6, 'packed-earth')
    # Keep the overhead beds dormant. Active roots here sever the deck's load path.
    for a, c in [(0, 150), (1172, 1344)]:
        room(m, 'works', a, c, 171, 300, c=12, tubes=(a + 18, a + 88))
        trays(m, a + 13, 300, 76, 4, 26, 22)
        fan(d, a + 116, 224, 25)
        pump(d, a + 97, 300)
    drape(d, 1000, 1157, 122, 113, 54, LEAF, ('tower-fungus', 'cloner'), step=8)
    pitcher(d, 1094, 300, 100, 12, 43)
    pitcher(d, 1141, 300, 72, -3, 35)


def glasshouses(m):
    # Rebuild two working subassemblies at their original pitch. Do not
    # carry over the old map's ground plane, hardpoints, roads or lighting.
    kit = Map('nursery', '', 2048, 1024, version=2)
    kit.bulk = []
    wet_ladder(kit)
    orchids(kit)
    for x0, x1, y0, y1, dx, dy in [(195, 894, 217, 646, -128, 94), (1116, 1572, 179, 741, -280, 134)]:
        for a, source in [(m.P, kit.P), (m.B, kit.B), (m.D, kit.D)]:
            v = source.a[y0:y1, x0:x1]
            dest = a.a[y0 + dy : y1 + dy, x0 + dx : x1 + dx]
            dest[v != 0] = v[v != 0]
    p, d, b = m.P, m.D, m.B
    p.rect(348, 483, 20, 59, 0)
    p.rect(352, 542, 16, 8, 'water')
    # A high berth for the failed dry line with one remaining fig.
    panels(b, 368, 313, 398, 240, 'industrial-brick@brick-grime', step=68)
    deck(m, [(454, 495), (766, 495)], 13)
    post(p, 454, 495, 516, 12, CAST, False)
    post(p, 657, 507, 650, 12, CAST, False)
    p.rect(436, 466, 32, 14, CAST).rect(454, 480, 12, 15, CAST)
    fan(d, 490, 376, 29)
    tube(d, [(400, 315), (400, 351), (454, 351), (454, 435)], 13, STEEL, collar=42)
    for x in (490, 650, 702):
        tubelight(d, x, 313, 36, AMBER)
    tips = gnarl(p, 606, 495, 149, 16, 15, spread=1.35, reach=2)
    for i, (x, y) in enumerate(tips):
        clumps(b, x, y, 31, 18, 77 + i, LEAF)
        for k in range(4):
            d.rect(x + k * 7 - 13, y + 6 * k % 13, 4, 4, 'sulfur-block')
    bed(m, 510, 705, 495, 7, 'packed-earth')

    bush(b, 603, 488, 65, 26, 117, LUSH)
    drape(b, 433, 539, 313, 234, 35, LUSH, step=8)
    m.lights.extend(
        [
            light(
                'spot',
                236,
                313,
                76,
                spread=106,
                reach=388,
                strength=2.3,
                soft=0.38,
                colour='fff2d2',
                name='Wet stairs',
            ),
            light(
                'projector',
                564,
                646,
                270,
                spread=142,
                reach=151,
                strength=1.1,
                soft=0.55,
                colour='7fd8d0',
                pattern='caustic',
                scale=1.4,
                drift=0.3,
                name='Sluice',
            ),
            light(
                'spot', 1026, 446, 90, spread=149, reach=167, strength=1.6, soft=0.5, colour='ffe9c4', name='Orchids'
            ),
        ]
    )
    # The vault has its own inspection hole and mast. The broken return
    # and the remaining bark are fixed to the wall across the old bed.
    p.rect(1013, 574, 26, 15, 0).rect(1019, 314, 14, 8, 0)
    panels(b, 828, 588, 464, 186, 'reinforced-concrete@concrete-oilstain', step=69)
    for x in (852, 1210):
        tubelight(d, x, 588, 34, AMBER if x < 1100 else WHITE)
    p.line([(875, 773), (991, 602)], 'rusted-steel', 11)
    p.line([(843, 660), (972, 772)], OXIDE, 7)
    p.rect(841, 588, 8, 172, CAST)
    bed(m, 1052, 1228, 774, 13, 'spent-loam')
    cactus(d, 1084, 761, 96)
    cactus(d, 1130, 761, 69, 8, 2)
    for x in (1190, 1238):
        spikes(d, x, 761, 38, x)
    b.poly([(922, 588), (970, 588), (921, 625), (896, 609)], 'salt-plaster')
    bush(b, 873, 768, 72, 30, 1, DEAD)
    p.rect(1196, 682, 12, 79, 'wood').rect(1195, 694, 1, 1, 'shelf-fungus')


def cellars(m):
    """Dry, repairable soil races. The eastern coral desk has a service inlet."""
    p, b, d = m.P, m.B, m.D
    for x0, x1, y0, y1 in [
        (368, 766, 754, 963),
        (828, 1292, 788, 939),
        (368, 766, 977, 1178),
        (828, 1292, 953, 1178),
        (368, 766, 1192, 1384),
        (828, 1292, 1192, 1384),
    ]:
        panels(b, x0, y0, x1 - x0, y1 - y0, SLATE, step=66, course=70)
        for x in range(x0 + 40, x1 - 42, 167):
            tubelight(d, x, y0, 37, AMBER if (x + y0) % 2 else WHITE)
    # The old port office has become a spore chamber, hung under the glass.
    for x, h, r in ((891, 76, 22), (922, 106, 29), (955, 49, 17)):
        cap(d, x, 939, h, r, gill='mycelium')
    for x in (1034, 1094):
        p.rect(x, 838, 14, 101, 'wood').rect(x - 1, 857, 1, 1, 'shelf-fungus')
        p.rect(x + 14, 874, 1, 1, 'shelf-fungus')
    drape(b, 995, 1135, 788, 72, 43, LILAC, step=10)
    for x, h in ((1179, 54), (1207, 82)):
        cap(b, x, 939, h, 23, ('smoke-eye', 'memory-mesh', 'myco-network', 'mycelium'), lean=6)
    # Coral revives when fed at the brass collar on the left of the vein.
    p.rect(868, 1134, 109, 44, CAST).rect(871, 1133, 49, 1, 'nutrient-vein')
    p.rect(920, 1133, 1, 1, 'lumen-coral').rect(868, 1133, 2, 1, 'bronze')
    d.rect(868, 1128, 5, 3, YEL)
    bezel(b, 868, 973, 104, 161, 15, 5, DARK, SOOT)
    tubelight(d, 889, 978, 55)
    # Puffball mycelium can cross the earth ridge. The partition at its
    # far edge stands between the colony and the dry utility column.
    p.rect(994, 1156, 100, 22, 'packed-earth').rect(1021, 1152, 46, 4, 'packed-earth')
    p.rect(1042, 1150, 2, 2, 'puffball-colony').rect(1094, 1152, 3, 26, 'wall')
    tube(d, [(1168, 961), (1208, 961), (1208, 1056), (1168, 1056)], 16, COPPER, collar=37)
    cylinder(d, 1175, 1178, 48, 94, VESSEL, 13, bands=(0.2, 0.5, 0.72))
    # Fallen grate, streaks of lime and the last green in the dark.
    for x, y in ((458, 1365), (484, 1365), (520, 1365), (680, 1384)):
        cap(
            d,
            x,
            y,
            40 + x % 61,
            23,
            ('salt-vine', 'tide-kelp', 'spiral-coral', 'lumen-coral'),
            ('tide-kelp', 'lumen-coral'),
            'lumen-coral',
        )
    p.rect(414, 1365, 200, 19, CAST).rect(442, 1357, 126, 8, 'packed-earth')
    for x in (446, 494, 559):
        p.rect(x, 1356, 1, 1, 'carpet-moss')
    p.line([(425, 1270), (561, 1356)], 'steel-grating', 6).rect(422, 1270, 5, 95, 'rusted-steel')
    p.rect(888, 1350, 89, 34, CAST).rect(890, 1342, 73, 8, 'packed-earth')
    p.rect(930, 1340, 2, 2, 'tower-fungus')
    antler(d, 1044, 1384, 124, 36, 'fan-coral', 'ember-screen', 8, 5)
    antler(b, 1085, 1384, 73, 34, 'fan-coral', 'quick-match', 4, 3)
    tube(d, [(1166, 1226), (1202, 1226), (1202, 1384)], 27, VESSEL, collar=46)
    pump(d, 1188, 1384)
    m.lights.append(
        light(
            'spot',
            1050,
            1378,
            270,
            spread=139,
            reach=173,
            strength=1.9,
            soft=0.5,
            colour='ff8651',
            name='Coral boughs',
        )
    )


def tide_bell(p, x, y, floor, height):
    """The dry throat sees the rising liquid at its bottom right corner.
    A two-cell throat supports both diagonal and upright buds. A lone diagonal
    first child is usually lost as ash in Breakable.
    """
    p.rect(x - 4, y - height, 8, height + 1, CAST)
    p.rect(x - 4, y + 1, 5, floor - y - 1, CAST)
    p.rect(x - 1, y - height + 3, 2, height - 3, 0).rect(x, y, 1, 1, 'tide-kelp')


def nursery(m):
    """West intake from the mould, separate brackish reserve to its east."""
    p, b, d = m.P, m.B, m.D
    panels(b, 24, 698, 328, 452, OLD, step=61, course=74)
    for x in (36, 89, 214, 254):
        cylinder(
            d, x, 863, 40, 121 if x < 190 else 97, VESSEL, 12, bands=(0.2, 0.53, 0.76), gauge=(26, 31, 5, 38, 'water')
        )
    tube(d, [(51, 745), (51, 723), (273, 723), (273, 775)], 12, COPPER, collar=36)
    for x in (104, 237):
        tubelight(d, x, 698, 42, WHITE)
        bulkhead(d, x, 877)
        tubelight(d, x - 29, 1021, 28, AMBER)
    # Dormant earth shelf opposite a live sand bed. The hatch stays clear.
    p.rect(74, 997, 72, 10, 'packed-earth')
    p.rect(214, 999, 82, 8, 'sandstone-block').rect(219, 991, 72, 8, 'sand')
    for x in (227, 253, 279):
        p.rect(x, 990, 1, 1, 'seed')
    drape(b, 200, 302, 878, 61, 34, LEAF, step=8)
    basin(p, 33, 146, 1140, 17, 5, wall=4, floor=10)
    for x in (58, 91, 127):
        p.rect(x, 1134, 1, 1, 'floating-fern').rect(x - 1, 1134, 1, 1, 'nano-feed')
    pump(d, 225, 1150)
    fan(d, 248, 1068, 23)
    # Gravity empties the suspended header directly over the eastern seeds.
    # The bells expose successive ports to the rising water.
    panels(b, 24, 1163, 277, 221, SOOT, step=53)
    p.rect(28, 1163, 156, 221, CAST).rect(36, 1172, 140, 178, 0)
    p.rect(36, 1202, 119, 8, CAST).rect(36, 1176, 115, 26, 'water')
    # Suspend the long shelf from its dry side. The discharge must not
    # take the shelf with it when the right shutter releases.
    p.poly([(36, 1210), (124, 1210), (36, 1280)], CAST)
    p.rect(151, 1172, 4, 4, CAST).rect(151, 1176, 4, 1, 'shutter-cell')
    p.rect(151, 1177, 4, 25, 'shutter-slat')
    p.rect(0, 1150, 154, 1, 'memory-mesh').rect(153, 1151, 1, 25, 'memory-mesh')
    for x in (34, 88, 126):
        p.rect(x, 1151, 14, 3, 'signal-lamp@lamp-green')
    # Rake the blue waterline up to the actual right-hand shutter. Leave
    # the vertical gap unpainted where a released slat used to be.
    d.rect(119, 1172, 31, 2, SCORED).rect(122, 1174, 25, 2, WHITE)
    d.rect(159, 1172, 4, 30, WELD).rect(159, 1172, 1, 30, LIP)
    for y in (1177, 1187, 1197):
        d.rect(163, y, 5, 1, SHEET)
    for x, y, h in [(60, 1337, 51), (99, 1335, 64), (144, 1339, 43)]:
        tide_bell(p, x, y, 1350, h)
    p.rect(36, 1350, 140, 3, TILE).rect(31, 1316, 1, 28, LIP)
    p.rect(35, 1345, 1, 1, 'float-switch').rect(26, 1345, 9, 1, 'memory-mesh')
    p.rect(15, 1341, 11, 9, 'signal-lamp@lamp-frost')
    # Raking task lamps above each stand illuminate the stem without
    # putting any solid or painted foliage in the growth volume.
    for x, y, w, tone in [(53, 1274, 17, WHITE), (86, 1259, 26, AMBER),
                          (133, 1284, 21, WHITE), (265, 1270, 24, WHITE)]:
        start = 1254 if x > 200 else 1210
        d.rect(x+w//2, start, 2, y-5-start, SCORED)
        d.rect(x-2, y-5, w+4, 5, SCORED)
        tubelight(d, x, y, w, tone)
    tubelight(d, 62, 1210, 52)
    # Brine returns through three bores of its own, one open at launch.
    p.rect(208, 1222, 86, 162, CAST).rect(212, 1228, 78, 126, 0)
    p.rect(212, 1229, 78, 21, 'brine').rect(212, 1250, 78, 4, 'metal')
    for x, y, h in [(226, 1337, 47), (251, 1340, 61), (277, 1336, 53)]:
        tide_bell(p, x, y, 1354, h)
    for x in (227, 251, 275):
        p.rect(x - 2, 1250, 5, 4, 0 if x == 251 else 'copper')
    tubelight(d, 223, 1256, 40, AMBER)
    bezel(d, 206, 1176, 17, 20, 4, 3, VESSEL, INK)
    tube(d, [(214, 1186), (235, 1186), (235, 1222)], 9, VESSEL, collar=26)


def crop_press(p, x, y):
    """A wider dry separator. A grazer meets a newly rooted bed without
    intervention. The well on the left receives feed. Nano Seed
    covers the other face, leaving a free volume for upward branching."""
    p.rect(x, y, 180, 128, CAST).rect(x + 5, y + 6, 170, 116, 0)
    p.rect(x + 4, y + 62, 172, 6, SCORED).rect(x + 118, y + 62, 21, 6, 0)
    p.rect(x + 5, y + 55, 110, 7, 'glass').rect(x + 139, y + 55, 36, 7, 'red-brick')
    p.rect(x + 94, y + 54, 21, 1, 'branch-vine').rect(x + 139, y + 54, 10, 1, 'branch-vine')
    p.rect(x + 105, y + 22, 10, 1, 'nibblebyte').rect(x + 117, y + 96, 9, 1, 'lanternsnail')
    p.rect(x + 96, y + 96, 4, 26, 'red-brick').rect(x + 100, y + 96, 1, 26, 'nano-seed')
    p.rect(x + 101, y + 121, 72, 1, 'nano-seed')
    # Two intakes share the seed bed. Recovered feed can pay for further
    # coral growth on the other side of the brick divider, via the sill.
    for slot in (124, 134):
        p.rect(x + slot, y + 121, 1, 4, 'nutrient-vein')
    # Feed from the crown downward. A pipe at the base pays the already
    # crowded bottom cells and leaves very little room for further growth.
    p.rect(x + 74, y + 72, 2, 50, 'glass').rect(x + 78, y + 72, 3, 50, 'glass')
    p.rect(x + 80, y + 124, 55, 1, 'nutrient-vein').rect(x + 80, y + 93, 1, 32, 'nutrient-vein')
    p.rect(x + 78, y + 93, 3, 1, 'nutrient-vein').rect(x + 78, y + 93, 1, 12, 'nutrient-vein')
    p.rect(x + 77, y + 121, 1, 1, 'lumen-coral')


def glassworks(m):
    p, b, d = m.P, m.B, m.D
    # Visible load ports and service access along both sides of this press.
    x, y = 422, 1050
    crop_press(p, x, y)
    bezel(b, 418, 1044, 188, 134, 13, 5, STEEL, SOOT)
    for q in (430, 507, 567):
        d.rect(q, 1058, 2, 44, INK).rect(q, 1120, 2, 52, INK)
    tubelight(d, 451, 1056, 30, AMBER)
    tubelight(d, 550, 1118, 21)
    # Dead exhaust and rack bolted to the wall. Keep the feed gap
    # and the coral taps clear of bright trim in the lower pan.
    bezel(d, 408, 991, 24, 30, 5, 4, VESSEL, INK)
    tube(d, [(420, 1006), (461, 1006), (461, 1049)], 16, DARK, collar=28)
    for q in (485, 600):
        d.rect(q, 995, 7, 32, WELD).rect(q, 996, 2, 30, LIP)
        for t in (997, 1023):
            d.rect(q+3, t, 2, 2, SHEET)
    for t in (1003, 1010, 1017):
        d.rect(488, t, 116, 3, SCORED)
    cylinder(d, 641, 1178, 58, 151, BRASS, 22, bands=(0.2, 0.55, 0.83))
    tube(d, [(596, 1096), (664, 1096), (664, 1060)], 9, VESSEL, collar=24)
    # The independent lattice cassette is pre-inoculated at the soil line.
    p.rect(579, 858, 127, 105, CAST).rect(583, 863, 119, 80, 0)
    p.rect(586, 935, 112, 8, 'packed-earth').rect(638, 934, 1, 1, 'living-lattice')
    b.rect(583, 864, 119, 70, 'steel-plate@steel-teal')
    tubelight(d, 611, 863, 53)
    for x in (590, 694):
        d.rect(x, 864, 2, 63, OXIDE)
    cylinder(d, 599, 858, 48, 74, VESSEL, 12, bands=(0.3, 0.5, 0.67))
    pump(d, 656, 858, 44, 26)
    # Deadwood growing brackets on a real upright in the ruined bay.
    b.rect(412, 778, 138, 185, 'industrial-brick@brick-grime')
    p.rect(462, 797, 20, 166, 'wood').rect(461, 805, 1, 1, 'shelf-fungus')
    p.rect(482, 825, 1, 1, 'shelf-fungus').rect(461, 881, 1, 1, 'shelf-fungus')
    drape(b, 425, 548, 754, 7, 53, LEAF, step=8)
    tubelight(d, 482, 755, 43, AMBER)


def service_detail(m):
    """Old pipes and jars stay behind the living stock. Leave the middle of
    each cell clear so the new branches have a dark field to grow against."""
    b, d = m.B, m.D
    # A brass screw, a wheel and a shaded service lamp pick out the sluice.
    b.rect(82, 316, 56, 68, 'steel-plate@steel-teal')
    b.rect(87, 317, 1, 64, SHEET).rect(90, 317, 2, 64, INK)
    handwheel(b, 113, 328, 7, OXIDE)
    tubelight(d, 94, 324, 26)
    for x in (128, 245, 286):
        b.rect(x, 557, 5, 127, INK).rect(x, 557, 1, 127, SCORED)
    tube(b, [(150, 520), (150, 587), (269, 587), (269, 667)], 13, DARK, r=5, collar=38)
    tube(b, [(136, 533), (136, 603), (240, 603), (240, 642)], 6, COPPER, collar=39)
    for x in (180, 217, 249):
        b.rect(x, 610, 2, 34, 'cable-core').ell(x, 645, 7, 9, 'bronze').rect(x - 3, 642, 2, 5, SHEET)
    tubelight(d, 161, 586, 26, AMBER)
    # The dead line has two unused sockets. The living line has a skimmer.
    for x in (1032, 1072):
        b.rect(x, 606, 22, 43, SCORED).rect(x + 2, 609, 18, 37, INK)
        for j in range(614, 643, 6):
            b.rect(x + 2, j, 18, 2, LIP)
    b.rect(1115, 599, 10, 85, SCORED).rect(1117, 599, 2, 85, 'zinc-sheet')
    for y in (605, 643, 680):
        b.rect(1110, y, 20, 3, INK).rect(1110, y, 20, 1, LIP)
    tube(b, [(1156, 590), (1156, 650), (1253, 650), (1253, 718)], 14, RUST, r=5, collar=36)
    tubelight(d, 516, 508, 58, AMBER)
    tube(b, [(533, 519), (533, 552), (602, 552), (602, 579)], 12, COPPER, collar=36)
    # Pump and inspection cabinets behind the paired cisterns.
    b.rect(36, 884, 120, 90, INK).rect(39, 886, 114, 86, CHAMBER)
    for x in (42, 80, 118):
        b.rect(x, 891, 32, 75, SOOT)
        for y in (896, 922, 948):
            b.rect(x, y, 32, 2, SCORED).rect(x + 4, y + 3, 24, 18, OLD)
            b.rect(x + 12, y + 6, 8, 2, SHEET)
    tubelight(d, 57, 881, 41)
    for x in (50, 77, 104):
        cylinder(b, x, 1118, 24, 63, BRASS, 6, 5, bands=(0.23, 0.76))
    tube(b, [(23, 1030), (23, 1047), (116, 1047), (116, 1059)], 6, STEEL, collar=23)
    tubelight(d, 248, 882, 28)
    b.rect(220, 931, 66, 42, OLD).rect(224, 934, 58, 35, 'ceramic-tile@tile-lab')
    for x in (230, 245, 260):
        b.rect(x, 944, 11, 20, 'steel-plate@steel-teal').rect(x + 2, 937, 6, 7, 'copper-pipe')
    # Seams behind the dark return basin and a contact inspection strip.
    for x in (46, 84, 122, 160):
        b.rect(x, 1211, 2, 136, INK)
    for y in range(1240, 1340, 8):
        b.rect(161, y, 9 if y % 3 else 5, 1, LIP)
    for x in (219, 274):
        b.rect(x, 1261, 3, 90, INK).rect(x + 2, 1261, 1, 90, SCORED)
    # The exposed face of the rail has been capped off. A short spout
    # descends to the one-cell inlet at the foot of the coral stock.
    tube(b, [(846, 1028), (870, 1028), (870, 1118)], 8, COPPER, collar=25)
    handwheel(b, 870, 1074, 8)
    b.rect(868, 1116, 5, 9, SCORED).rect(867, 1123, 8, 3, LIP)
    tubelight(d, 871, 1118, 12, AMBER)
    for y in (1002, 1040, 1078):
        b.rect(954, y, 14, 2, SCORED).rect(957, y + 2, 8, 18, CHAMBER)
    b.rect(1000, 958, 95, 164, 'granite-block@granite-dressed')
    for x in (1001, 1079):
        b.rect(x, 958, 14, 172, INK).rect(x + 2, 958, 8, 172, BONE).rect(x + 4, 958, 4, 172, SCORED)
        for y in range(974, 1126, 47):
            b.rect(x - 4, y, 22, 5, SCORED).rect(x - 4, y, 22, 1, LIP)
    drape(b, 1006, 1086, 953, 59, 55, LILAC, step=11)
    tubelight(d, 1017, 959, 45)
    for x in (895, 951):
        b.rect(x, 1204, 5, 148, OLD).rect(x, 1204, 2, 148, INK)
    tube(b, [(865, 1204), (865, 1233), (973, 1233)], 10, COPPER, collar=24)
    for x in (443, 489, 537):
        b.rect(x, 1192, 1, 43, 'bronze')
        b.ell(x, 1242, 8, 11, 'steel-plate@steel-teal').ell(x, 1240, 6, 7, 'salt-fan')
    # Sight windows beneath the autoclave.
    for x in (442, 472, 502):
        b.rect(x, 1130, 23, 30, INK).rect(x + 3, 1133, 17, 24, CHAMBER)
        b.rect(x + 3, 1135, 17, 2, SCORED)
    tube(b, [(627, 1209), (686, 1209), (686, 1289)], 18, DARK, r=4, collar=42)
    tubelight(d, 650, 1219, 21)


def build(m):
    framework(m)
    sunroom(m)
    glasshouses(m)
    cellars(m)
    nursery(m)
    glassworks(m)
    # The living fungus eats its wood. Keep a cast spine between each
    # pair of exposed faces, separate from the substrate of the next room.
    for x, y, w, h in [(1196, 682, 12, 79), (1034, 838, 14, 101), (1094, 838, 14, 101), (462, 797, 20, 166)]:
        m.P.rect(x + 3, y, w - 6, h, CAST)
    service_detail(m)
    # The copied stair gate had a second orange panel behind its plug.
    # Use a split jamb so the working cut remains readable after a blast.
    m.D.rect(134, 356, 12, 26, INK)
    for y in (356, 378):
        m.D.rect(140, y, 6, 4, HAZ).rect(140, y, 6, 1, YEL)
    return m


def witness():
    """SALT_PLAYER and the headless native bench in tools/matterworks.
    Even the control mutations below happen only on local copies.
    No blast, structural fracture or remote ignition is modelled here.
    """
    import bench

    m = Map('garden', '', 1344, 1408, version=2)
    m.lights = []
    build(m)
    zones = {
        'crop': (422, 1050, 180, 68, 'branch-vine nibblebyte nano-waste'),
        'pan': (427, 1118, 170, 54, 'nano-waste lanternsnail nano-feed nano-seed branchite'),
        'return': (427, 1118, 91, 54, 'lumen-coral'),
        'birth': (579, 858, 127, 105, 'living-lattice'),
        'nursery': (36, 1210, 140, 140, 'water tide-kelp'),
        'brackish': (212, 1254, 78, 100, 'brine tide-kelp'),
        'case': (470, 674, 102, 66, 'water dock-moss'),
        'dry': (518, 674, 54, 66, 'water'),
        'coral': (868, 953, 109, 225, 'nutrient-vein lumen-coral'),
        'ridge': (979, 953, 147, 225, 'myco-network puffball-colony'),
        'trellis': (160, 122, 864, 120, 'bloom-climber'),
        'pond': (33, 1022, 113, 128, 'floating-fern'),
        'host': (412, 754, 140, 209, 'wood shelf-fungus'),
        'sand': (214, 879, 82, 128, 'seed plant'),
    }
    print('Panel columns', {k: v[-1] for k, v in zones.items()})
    for run in ('open', 'cut-return', 'capped', 'no-seed', 'no-snail', 'no-vine'):
        plane = m.P.a.copy()
        edits = [(150, 870, 1133, 1, 1, 'nano-feed')]
        if run == 'open':
            edits += [(15, 132, 360, 12, 16, 'empty'), (250, 0, 1150, 1, 1, 'spark')]
        if run == 'cut-return':
            plane[1174, 526:529] = m.P.ids[CAST]
        if run == 'capped':
            plane[1112:1118, 540:561] = m.P.ids[SCORED]
            plane[935:943, 586:698] = ID['glass']
            plane[1133, 895:898] = 0
        if run == 'no-seed':
            plane[plane == ID['nano-seed']] = 0
            edits = []
        if run == 'no-snail':
            plane[plane == ID['lanternsnail']] = 0
        if run == 'no-vine':
            plane[plane == ID['branch-vine']] = 0
        last = {}
        for t, frame in bench.run(plane, [0, 150, 250, 450, 700, 1000, 1500], edits, workers=2, timeout=300):
            cells = bench.material(frame)
            for k, (x, y, w, h, stocks) in zones.items():
                window = cells[y : y + h, x : x + w]
                last[k] = [int((window == ID[n]).sum()) for n in stocks.split()]
            print(run, t, last, flush=True)
            # Compare before critters expire. At 1500 even the closed
            # pan can recycle waste from its own expired snails.
            if t == 150:
                early = last['return'][0]
            if t == 1000:
                if run in ('open', 'cut-return'):
                    assert (last['return'][0] > early) == (run == 'open')
                    assert last['pan'][2] > 0 and last['pan'][4] > 0
                else:
                    assert last['pan'][4] == 0
                if run == 'no-seed':
                    assert last['pan'][2] > 0
                if run == 'no-snail':
                    assert last['pan'][0] > 0 and last['pan'][2] == 0
        if run == 'open':
            assert last['pan'][4] > 0 and last['nursery'][1] > 3
            assert last['case'][1] > 3 and last['dry'][0] == 0
        else:
            assert last['nursery'] == [0, 3] and last['case'][0] == 0
        if run in ('no-snail', 'no-seed'):
            assert last['pan'][4] == 0


def root_repairs():
    """Test only the five-column service trench. Connectivity is by faces."""
    import bench
    from scipy.ndimage import label

    m = Map('garden', '', 1344, 1408, version=2)
    m.lights = []
    build(m)
    for fill in ('packed-earth', 'wall', 'empty'):
        edits = [(32, 1046, 1152, 3, 26, 'empty')]
        if fill != 'empty':
            edits.append((128, 1046, 1152, 3, 26, fill))
        for t, frame in bench.run(m.P.a, [32, 128, 256], edits, workers=2, timeout=300):
            trench = bench.material(frame)[1152:1178, 1045:1050]
            parts, _ = label(trench == ID['myco-network'])
            connected = bool((set(parts[:, 0]) & set(parts[:, -1])) - {0})
            print(fill, t, 'connected', connected)
            assert connected == (t == 32 or (t == 256 and fill == 'packed-earth'))


if __name__ == '__main__':
    if '--roots' in sys.argv:
        root_repairs()
    else:
        witness()
