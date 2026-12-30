"""The fork in the ship. Coordinates below the concourse are relative to the hopper.
The wall of the water tower and the firebrick web take the weight on either
side of the free surface. No column is allowed to cross the open launder.
"""
from ship import *
import spine
import dress
import stock
from grid_mech import k2
from lights import light

OFFSET = 384
WIDTH = 1728
KX, KY = 162, 42


def switchyard(m):
    """The Atlas K2 valve. The water shutter and the carrier share one service pad.
    A lower drain goes to a deep bowl. A second, shallow bowl catches the overflow.
    Both have glass inspection faces and a separate gauge at the bottom.
    """
    p, d, b = m.P, m.D, m.B

    class Valve:
        def rect(self, x, y, w, h, material):
            # End the spill in clean recovery stock, before the Atlas sodium bed.
            if material not in ('sodium', 'phosphor-panel', 'gunpowder', 'magnesium-plate'):
                p.rect(KX+x, KY+y, w, h, material)
            return self

        def dot(self, x, y, material):
            return self.rect(x, y, 1, 1, material)

    # Keep the slot within the bearing. A thin lip on the far side broke
    # off beside the newly formed scar and made a second, unwanted drain.
    k2(start=37, slot=43)(Valve())
    p.rect(158, 38, 4, 124, 'glazed-lining').rect(158, 38, 52, 4, 'glazed-lining')
    p.rect(330, 40, 5, 160, 'chemical-glass')
    for x, y, w in [(159, 158, 104), (261, 186, 110)]:
        p.rect(x, y, 4, 235-y, 'glazed-lining').rect(x+w-4, y, 4, 235-y, 'glazed-lining')
        p.rect(x, 231, w, 4, 'glazed-lining')
        p.rect(x+40, 231, 10, 1, 'float-switch').rect(x+40, 232, 10, 3, 'signal-lamp@lamp-green')
        panels(b, x, y, w, 230-y, CHAMBER, step=26)
        for j in range(y+10, 230, 9):
            d.rect(x+w-10, j, 5, 1, YEL)
        tubelight(d, x+15, y+3, 32)
    # Restrict the two inputs to one marked socket, well above the spill.
    d.rect(154, 133, 14, 2, SIGNAL).rect(154, 135, 2, 8, SIGNAL)
    d.rect(174, 138, 2, 2, CYAN)
    p.rect(210, 38, 4, 27, CAST).rect(206, 60, 124, 5, CAST)
    p.rect(259, 154, 6, 34, 'glazed-lining')
    # Underpin both cantilevers. A four-cell unsupported floor buckled
    # below the Edge Weaver in Breakable before it could seal the notch.
    p.rect(162, 146, 32, 14, CAST).rect(203, 146, 59, 14, CAST)
    p.poly([(162, 158), (189, 158), (162, 181)], CAST)
    p.poly([(215, 158), (262, 158), (262, 185)], CAST)
    # Two full-height bearing piers leave the catch float and the
    # vertical chute between them, with no load path through the valve.
    p.rect(162, 158, 28, 73, CAST).rect(234, 158, 28, 73, CAST)
    p.rect(186, 146, 8, 38, CAST).rect(205, 146, 30, 27, CAST)
    p.poly([(212, 172), (235, 172), (235, 197)], CAST)
    for x in (168, 244):
        p.rect(x, 166, 10, 61, SCORED).rect(x, 173, 4, 47, WELD)
    p.rect(164, 154, 29, 2, LIP).rect(204, 154, 55, 2, LIP)
    # Recess the blind return into the upper casing, clear of the open
    # watercourse. Inspection ribs replace three inoperable valve wheels.
    tube(b, [(184, 66), (184, 88), (232, 88), (232, 106)], 12, DARK, collar=22)
    bezel(b, 222, 101, 20, 14, 4, 3, VESSEL, INK)
    bezel(b, 254, 82, 52, 36, 6, 4, DARK, INK)
    for y in range(89, 113, 5):
        b.rect(261, y, 38, 3, SEAM).rect(261, y, 38, 1, SCORED)
    d.rect(164, 141, 40, 1, YEL).rect(204, 141, 3, 1, SIGNAL)
    bezel(b, 146, 30, 237, 209, 18, 8, STEEL)
    return m


def pilot(m):
    """A brine ampoule opens the supply gate and arms the same wire
    as the manual Spark pad. Only the wet catch can send its output."""
    p, d, b = m.P, m.D, m.B
    case = 'glazed-lining'
    mesh = 'memory-mesh'
    # Probe lives in a dry toe. The orange cap at (1150,94) is the only cut.
    p.rect(97, 61, 55, 89, case).rect(101, 65, 47, 81, 0)
    p.rect(101, 69, 47, 23, 'brine').rect(101, 92, 47, 5, SIGNAL)
    p.rect(116, 93, 21, 3, HAZ)
    p.rect(148, 132, 1, 13, 'brine-probe')
    # The original powder chase also blasted the valve apart under
    # Breakable. A pilot line now admits water through the same throat.
    p.rect(162, 42, 4, 8, case).rect(162, 50, 4, 1, 'shutter-cell')
    p.rect(162, 51, 4, 21, 'shutter-slat')
    p.rect(166, 62, 3, 10, case)
    p.rect(162, 72, 2, 67, 0)
    # Carry the two tank cheeks on their own uprights. Give the overflow
    # guard a heel right down to the instrument deck.
    p.rect(335, 40, 6, 195, CAST).rect(332, 44, 2, 151, LIP)
    p.rect(154, 38, 4, 197, CAST)
    p.rect(149, 70, 5, 69, CAST).rect(88, 69, 12, 65, CAST)
    p.rect(333, 66, 19, 66, CAST)
    # A strip of dormant reed serves as packing between the scar and its
    # far abutment. It stops water without making the new scar a path
    # for the weight of the far side of the shop.
    p.rect(186, 142, 40, 19, 'wall').rect(205, 142, 1, 4, 0)
    p.rect(204, 146, 3, 32, 0).rect(193, 161, 25, 20, 0)
    p.rect(206, 142, 2, 19, 'reed-knot')
    p.rect(91, 0, 10, 145, 'wall').rect(149, 0, 11, 139, 'wall')
    # Confine the scar to the short throat. A continuing Weaver can
    # otherwise trace the edge of the entire measuring cup.
    p.rect(201, 151, 3, 4, 'inhibitor-cell')
    p.rect(148, 98, 1, 30, 'wall')
    # The toe hangs from the roof, never between two structural piers.
    # Reed packing seals the flanks without carrying the gate's weight.
    p.rect(101, 92, 47, 5, 'reed-knot')
    p.rect(124, 65, 5, 27, 'wall').rect(125, 65, 3, 27, WELD)
    p.rect(121, 92, 11, 5, SIGNAL).rect(122, 93, 9, 2, HAZ)
    # A dark well under the pilot keeps the open and closed states distinct.
    d.rect(101, 97, 47, 49, INK)
    for x in (104, 143):
        d.rect(x, 102, 2, 40, SCORED)
    for y in range(111, 142, 8):
        d.rect(139, y, 4, 1, BRASS[2])
    p.rect(172, 185, 18, 45, 'wall')
    # Suspend the right tank cheek and the return gallery independently
    # of the disappearing slats. The head hangs from the crosshead.
    p.rect(147, 0, 15, 60, CAST).rect(206, 0, 18, 79, CAST)
    p.rect(171, 62, 46, 20, CAST).rect(171, 81, 10, 48, CAST)
    p.poly([(180, 82), (214, 82), (180, 113)], CAST)
    p.rect(154, 28, 67, 14, CAST).rect(154, 38, 56, 3, LIP)
    p.rect(219, 53, 117, 11, CAST).rect(275, 0, 14, 54, CAST)
    p.rect(333, 0, 10, 233, CAST)
    for x in (154, 213, 282, 337):
        p.rect(x, 5, 3, 43, SCORED)
    p.rect(160, 50, 2, 1, mesh).rect(160, 50, 1, 90, mesh)
    p.rect(91, 145, 10, 90, CAST)
    p.rect(88, 147, 66, 17, CAST)
    p.rect(89, 151, 65, 2, LIP)
    p.rect(145, 149, 8, 87, CAST)
    p.rect(92, 68, 6, 48, SCORED)
    spine.cable(p, [(149, 139), (164, 139)])
    p.rect(149, 146, 10, 2, 'signal-lamp@lamp-amber')
    p.rect(152, 146, 6, 2, mesh).rect(149, 139, 1, 8, mesh)
    # Seat the spark point in a flush terminal, not a second orange lever.
    d.rect(161, 134, 10, 7, WELD).rect(162, 137, 3, 3, YEL)
    d.rect(171, 138, 7, 2, INK).rect(174, 138, 2, 1, CYAN)
    # Give the low drain and the two float gauges a clean visible floor.
    for x, width in ((194, 40), (265, 51)):
        b.rect(x, 214, width, 17, INK)
        for y in (218, 224, 230):
            d.rect(x+width-6, y, 5, 1, LIP)
    for x in (107, 143):
        p.rect(x, 150, 5, 85, WELD)
    # Left catch feeds a narrow lime press. The water sits over a dry
    # working space so the glass and the liquid can actually drop through.
    p.rect(95, 164, 60, 71, 'enamel-steel').rect(99, 168, 52, 63, 0)
    p.rect(99, 170, 52, 21, 'water')
    # The short gate carries only the last few cells of the shelf.
    # A full-width glass floor cracked in the middle even when idle.
    p.rect(99, 191, 44, 8, CAST).rect(143, 191, 8, 1, 'drop-glass')
    p.rect(99, 218, 52, 13, 'hydraulic-lime')
    spine.cable(p, [(200, 232), (200, 236), (151, 236), (151, 191)])
    p.rect(155, 215, 3, 14, 'signal-lamp@lamp-amber')
    p.rect(152, 219, 3, 1, mesh)
    # Right gauge takes the line into the return pier. The west half
    # of this cable steps diagonally through the expansion joint.
    spine.cable(p, [(305, 232), (305, 242), (44, 242), (44, 244)])
    # A removable service panel behind the rising conduit.
    p.rect(37, 249, 14, 51, 'steel-plate@steel-teal')
    for y in (252, 290):
        p.rect(37, y, 14, 4, HAZ)
    spine.cable(p, [(44, 245), (44, 312), (19, 312), (19, 850), (0, 850)])
    # Keep the signalling path across the expansion joint diagonal.
    # This loft hangs from the overhead frame independent of the hopper.
    p.rect(37, 274, 14, 2, 0).rect(44, 274, 1, 1, mesh).rect(45, 275, 1, 1, mesh)
    p.rect(316, 0, 24, 230, 'wall')
    for y in (379, 533, 706, 831):
        p.rect(20, y, 3, 12, 'signal-lamp@lamp-green')
    for x, colour in [(101, AMBER), (207, WHITE), (301, GREEN)]:
        tubelight(d, x, 249, 24, colour)


def loft(m):
    """Suspended inspection shops over the long transfer walk."""
    p, d, b = m.P, m.D, m.B
    for x, end, top in ((38, 578, 16), (658, 1052, 67), (1110, 1666, 32)):
        # Two strongpoints into the overhead hull. The lowest deck hangs from
        # those shoulders, so all three spans are open underneath.
        for q in (x+14, end-34):
            post(p, q, 0, 240, 20, CAST, False)
        p.rect(x, top, end-x, 12, CAST).rect(x, top, end-x, 2, LIP)
        deck(m, [(x, 235), (end, 235)], 14, plate=CAST, rail=None)
        b.rect(x+16, top+12, end-x-32, 207-top, INK)
        for q in range(x+50, end-80, 105):
            tubelight(d, q, 249, 31, WHITE if q%2 else AMBER)
        for q in (x+46, end-78):
            p.poly([(q, top+12), (q+38, top+12), (q, top+50)], CAST)
    switchyard(m)
    # Relay standard and an oil-fed clock, independent of the buried contact.
    room(m, 'works', 82, 151, 54, 235, ('rack', 32, 74), tubes=(96,))
    room(m, 'lab', 385, 540, 45, 141, ('scopes', 54), ('sink', 36), ('cab', 26), tubes=(402, 482))
    deck(m, [(384, 141), (550, 141)], 10)
    post(p, 374, 28, 235, 10, CAST, False)
    stock.beat(p, 397, 235)
    stock.pair(p, 472, 235, 45, 52, 'water', 'quicklime-block')
    tubelight(d, 423, 151)
    post(p, 820, 76, 235, 14, CAST, False)
    # This is the only broad uninterrupted floor over the falling charge.
    deck(m, [(2, 300), (WIDTH-2, 300)], 21, plate=CAST)
    truss(p, 8, WIDTH-10, 321, 21, 32, CAST)
    for x, floor in [(60, 840), (684, 716), (1674, 678)]:
        way_down(m, x, x+28, 300, 44, to=floor, hang=True)
    # An inspection basket over the spill. It hangs off the mast and
    # is separated from the flow and the crane behind.
    p.rect(713, 681, 4, 30, SCORED)
    deck(m, [(670, 710), (717, 710)], 8, plate=CAST)
    overlook(m, 670, 710, 1, t=8)
    post(p, 16, 320, 504, 9, CAST, False)
    post(p, 1710, 320, 1338, 14, CAST, False)
    # An armoured jamb at the top of the turbine. The east and west
    # galleries end here. Keep all of this load off the smoke stack.
    post(p, 1030, 0, 350, 24, CAST, False)
    for y in (262, 280):
        p.rect(1030, y, 24, 4, HAZ)
    bulkhead(d, 1022, 258, AMBER)
    bulkhead(d, 1062, 258, AMBER)
    # Long-span braces leave the inspection landing and the mast free.
    for x, end in [(104, 120), (1224, 1252), (1618, 1642)]:
        foot = 420 if x == 104 else 668
        post(p, x, 339, foot, end-x, CAST, False)
        p.poly([(x-42, 341), (end+42, 341), (end, 386), (x, 386)], CAST)
    # Clearance above both loaded roofs. The long walk hangs on its own frame.
    post(p, 92, 404, 954, 10, CAST, False)
    p.rect(92, 418, 28, 6, CAST)
    post(p, 1110, 336, 674, 22, CAST, False)
    # Bone-white sampler on one side of the gap, the warm rebuild shop on the other.
    room(m, 'lab', 698, 1016, 86, 235, ('mill', 66, 75), ('desk', 42), tubes=(724, 860, 947))
    # Grow a quartz blank for the arm, and foam the maintenance wick in the oil locker.
    for x, y in ((790, 572), (1514, 203)):
        p.rect(x, y, 48, 32, WELD).rect(x+3, y+3, 42, 26, 0)
    p.rect(793, 575, 42, 26, 'crystal-solution').rect(814, 600, 1, 1, 'quartz-crystal')
    p.rect(1517, 224, 42, 8, 'oil').rect(1536, 209, 4, 23, 'wick-fibre')
    for q in (9, 24, 39):
        p.rect(1514+q, 206, 1, 1, 'reactive-foam')
    arm(d, 904, 90, [(904, 97), (876, 132), (919, 178)], t=12)
    # Morph-gel casting sockets under the arm. The two end pins inhibit setting.
    p.rect(850, 210, 132, 25, WELD).rect(850, 210, 132, 2, LIP)
    for x in range(858, 980, 11):
        for y in (217, 227):
            p.rect(x, y, 1, 1, 'morph-gel').rect(x+1, y, 1, 1, 'nano-feed')
            if x in (858, 979):
                p.rect(x-1, y, 1, 1, 'inhibitor-cell')
    room(m, 'works', 1146, 1364, 48, 235, ('mill', 72, 66), ('valves', 42, 76), tubes=(1182, 1302))
    crane(d, 1150, 1352, 68, 1300, 72)
    stock.skins(p, 1291, 235)
    room(m, 'works', 1370, 1624, 46, 138, ('desk', 60), ('hatch', 26), ('rack', 48), tubes=(1402, 1542))
    post(p, 1362, 40, 235, 10, CAST, False)
    deck(m, [(1372, 138), (1636, 138)], 9)
    cylinder(b, 1420, 235, 63, 70, BRASS, 10, bands=(.33, .8))
    manifold(d, 1520, 235, 88, 58)
    tubelight(d, 1442, 149, 44, AMBER)


def pressure_frame(m):
    """Only the primary causal geometry is shared with Domino Run.
    The narrow exchange tower, service trench and vaults share a new hanging roof.
    The return signal from the cold mould passes through the east pier.
    """
    p, d, b = m.P, m.D, m.B
    p.rect(2, 954, WIDTH-4, 70, SEAM).rect(2, 954, WIDTH-4, 2, LIP)
    post(p, 104, 52, 954, 16, CAST, False)
    post(p, 322, 52, 954, 18, CAST, False)
    post(p, 450, 320, 1006, 36, CAST, False)
    p.rect(104, 52, 236, 14, CAST).rect(92, 52, 248, 2, LIP)
    p.rect(120, 118, 18, 10, CAST).rect(300, 118, 26, 10, CAST)
    for y, a, c in ((226, 184, 248), (320, 190, 242), (404, 190, 242)):
        deck(m, [(120, y), (a, y)], 12)
        deck(m, [(c, y), (326, y)], 12)
    p.rect(120, 500, 206, 38, SEAM).rect(120, 536, 206, 2, INK)
    for x in (146, 262):
        post(p, x, 538, 954, 36, CAST, False)
    for y in (604, 706, 830):
        deck(m, [(120, y), (326, y)], 14)
    for y in (400, 500, 604, 706, 830):
        deck(m, [(340, y), (450, y)], 14)
    p.rect(486, 894, 50, 12, CAST)
    post(p, 872, 650, 954, 24, CAST, False)
    p.rect(996, 674, 30, 280, CAST)
    deck(m, [(786, 834), (996, 834)], 12)
    # Fire deck, shield and stack. The steam catcher is in the path of the plume.
    p.rect(1160, 294, 512, 20, CAST).rect(1160, 294, 512, 1, LIP)
    truss(p, 1160, 1668, 314, 20, 24)
    p.line([(1172, 334), (1224, 386)], CAST, 8)
    p.rect(1504, 466, 114, 26, CAST).rect(1504, 466, 114, 1, LIP)
    post(p, 1618, 334, 954, 24, CAST, False)
    p.poly([(1550, 334), (1650, 334), (1642, 390), (1618, 390)], CAST)
    p.rect(1536, 332, 28, 134, CAST)
    p.rect(1504, 334, 32, 66, CAST)
    p.rect(1464, 314, 176, 36, CAST)
    p.rect(1436, 314, 182, 20, CAST).poly([(1530, 492), (1618, 492), (1618, 580)], CAST)
    p.rect(1393, 26, 52, 290, 'firebrick').rect(1402, 26, 34, 310, 0)
    for y in range(48, 290, 46):
        p.rect(1391, y, 11, 5, SCORED).rect(1436, y, 11, 5, SCORED)
    p.rect(1120, 784, 104, 14, spine.LIGHT_)
    for y in (640, 786):
        deck(m, [(1272, y), (1290, y)], 12)
    # Integral bunker ribs. The falling mass bears on the chute cheeks
    # as well as the contacts. Cradle the whole chute on the buried footing.
    for x in (168, 242):
        p.rect(x, 226, 22, 190, CAST)
        p.rect(x+2, 228, 4, 188, SCORED)
    p.rect(154, 227, 30, 189, CAST).rect(248, 227, 28, 189, CAST)
    # The tray is open on both sides below the glazing. Do not extend
    # either rib into the final ninety rows containing the four-cell gap.
    spine.feed(m)
    p.rect(154, 500, 144, 38, CAST)
    p.rect(182, 538, 80, 416, CAST)
    p.rect(186, 548, 72, 52, 0).rect(186, 630, 72, 76, 0)
    p.rect(186, 726, 72, 104, 0).rect(186, 864, 72, 90, 0)
    spine.water(m)
    # A deep nose here throttles the bypass. Keep the original throat clear.
    p.rect(606, 699, 86, 17, CAST)
    spine.heat(m)
    spine.recovery(m)
    stock.hot(p)
    stock.under(p)
    stock.relay(p)
    stock.thaw(p, 192, 954)
    stock.stack(p, 190, 830, 64, [('ablative-tile', 5), ('frost-block', 26), ('mesh-concrete', 6)])
    stock.vat(p, 198, 706, 48, 66, 'alloy-filings', window='filings-grate')
    stock.pair(p, 252, 404, 32, 44, 'brine', 'quicklime-block')
    # Return water wakes the lime works. A wetted float reads actual arrival.
    p.rect(1026, 936, 198, 18, 'glazed-lining').rect(1078, 920, 108, 16, 'hydraulic-lime')
    p.rect(1186, 934, 38, 2, 'float-switch').rect(1186, 936, 38, 4, 'signal-lamp@lamp-green')
    dress.signals(m)
    spine.line(m)
    # Either tripped plate can call for cooling. Route through the solid
    # base so neither steam nor a fragment in the mould can sever the lead.
    spine.cable(p, [(1315, 892), (1315, 928), (1624, 928), (1624, 920)])
    p.rect(1387, 104, 15, 4, 'smoke-eye')
    spine.cable(p, [(1386, 105), (1347, 105), (1347, 146)])
    p.rect(1300, 146, 47, 34, 'powered-louvre').rect(1300, 180, 48, 4, CAST)
    p.rect(1348, 174, 45, 10, CAST)
    dress.tower(m)
    dress.relay(m)
    dress.basin(m)
    # This gantry is outside the pressure vessel behind the fall.
    m.F.a[321:471, 620:1160] = b.a[321:471, 620:1160]
    b.a[321:471, 620:1160] = 0
    dress.foundry(m)
    dress.trim(m)


def build(m):
    # The foundry has its own change of datum, at the underside of the hanging concourse.
    steel = Map('cast', '', WIDTH, 1024, version=2)
    pressure_frame(steel)
    for layer in 'PDBF':
        getattr(m, layer).a[OFFSET:] = getattr(steel, layer).a
    loft(m)
    p, b, d = m.P, m.B, m.D
    # Vertical access down the west side of the starter. Only the short steps carry.
    for y in range(392, 980, 33):
        ledge(p, 104, y, -1)
    for y in (504, 610, 704, 788):
        deck(m, [(14, y), (53, y)], 9)
        post(p, 16, y, 1338, 9, CAST, False)
    deck(m, [(8, 963), (104, 963)], 12)
    for y in (450, 610, 840, 1050, 1280):
        tubelight(d, 32, y, 23, AMBER)

    # The receiving side of the mould is a wet, bright airlock.
    for y in (690, 828, 972, 1110, 1236):
        deck(m, [(1642, y), (1680, y)], 9)
        tubelight(d, 1651, y+10, 24, WHITE)
        rack(b, 1646, y, 2, 62, y)
    ladder(d, 1694, 670, 1338)
    for y in range(704, 1320, 31):
        ledge(p, 1642, y, 1)
    # The jib lives above a clear heat break, on its own two legs.
    p.rect(770, 572, 20, 32, CAST)
    # A raked turbine overlooks the fall, and a high inspection gantry hangs
    # from the roof, well above the catch and cut off from its load path.
    for x in (768, 1036):
        post(p, x, 340, 604, 10, CAST, False)
    deck(m, [(730, 604), (1100, 604)], 12, plate=CAST)
    room(m, 'works', 784, 1036, 440, 604, ('xfmr', 44), ('desk', 42), tubes=(812, 960))
    for r, mat in ((68, INK), (63, SCORED), (56, INK), (49, SEAM), (25, OXIDE), (21, INK), (14, BRASS[-2])):
        b.ell(958, 516, r, r, mat)
    for j in range(12):
        a = j*np.pi/6
        def point(r, off=0):
            return round(958+r*np.cos(a+off)), round(516+r*np.sin(a+off))
        d.line([point(28), point(47, .25)], LIP, 3)
    exchange(m)
    pilot(m)
    # Run the two branches on the finished stock. Mesh accepts a corner
    # pulse but two structural parts touching at a corner are independent.
    spine.cable(p, [(326, 889), (326, 906), (84, 906), (84, 1010), (0, 1010)])
    spine.cable(p, [(1624, 1150), (WIDTH-1, 1150)])
    for x, y in ((70, 1010), (1667, 1150), (1726, 1150)):
        p.rect(x, y, 1, 1, 0).rect(x, y-1, 2, 1, 'memory-mesh')
    for x, y in ((30, 1011), (50, 1011), (1650, 1151), (1694, 1151)):
        p.rect(x, y, 15, 3, 'signal-lamp@lamp-amber')
        d.rect(x-2, y-4, 19, 10, WELD)
    tubelight(d, 808, 527, 24, WHITE)
    trunk(b, [(970, 450), (970, 414), (1020, 364), (1152, 364), (1190, 402), (1190, 672)], 25, COPPER)
    for x, y, w in ((348, 362, 68), (780, 618, 40), (1024, 618, 42), (1238, 687, 44)):
        tubelight(d, x, y, w, AMBER)
    m.lights.extend([light('spot', 216, 630, 270, spread=120, reach=74, strength=1.5,
                           colour='fff4e4', name='Hopper shoe'),
                     light('spot', 566, 502, 74, spread=58, reach=640, falloff=.35,
                           soft=.6, strength=1.9, colour='dfeef2', name='Fall'),
                     light('spot', 1420, 880, 90, spread=55, reach=440, falloff=.45,
                           colour='ffcd95', strength=1.9, name='Pour')])

def exchange(m):
    """Counterflow heat exchangers and the service crane above the open water.
    The swing of the hook and the pipes stay behind both flow paths.
    """
    p, d, b = m.P, m.D, m.B
    # Deep angled return from below the cold store to the two knock-out drums.
    for x, height in ((1484, 190), (1552, 214)):
        cylinder(b, x, 678, 61, height, VESSEL, 24, 8, (.2, .7, .85))
        tube(b, [(x+28, 678-height+3), (x+28, 397), (x-12, 357),
                 (x-120, 357)], 13, STEEL, collar=40)
        d.rect(x+8, 560, 8, 69, INK).rect(x+10, 568, 3, 58, 'copper')
        for y in range(568, 632, 10):
            d.rect(x+14, y, 4, 1, YEL)
        pendant(d, x+30, 345, 69)
    for y in (398, 510, 621):
        b.rect(1248, y, 354, 5, SCORED).rect(1248, y, 354, 1, LIP)
    tube(b, [(1609, 924), (1609, 704), (1574, 669), (1574, 619)], 16, COPPER, collar=47)
    for x in (1274, 1458, 1600):
        tubelight(d, x, 687, 40, AMBER)
    # A dark arch gives the water a silhouette. Leave the shaft free of
    # traversable-looking ledges. A screen of steam pipes sits well behind.
    panels(b, 630, 738, 392, 270, 'industrial-brick@brick-soot', INK, 98, 45)
    for x in (660, 735, 960):
        tube(b, [(x, 740), (x, 1020)], 23, DARK, collar=70)
    trunk(b, [(606, 742), (697, 742), (794, 839), (1000, 839), (1060, 779),
              (1060, 632), (1204, 488)], 27, COPPER, every=46)
    crane(d, 782, 1060, 722, 892, 150)
    for x in (661, 805, 980):
        pendant(d, x, 717, 34, WHITE if x == 661 else AMBER)
    tube(b, [(663, 340), (663, 406), (594, 475), (593, 590)], 13, COPPER, collar=47)
    bezel(b, 581, 584, 24, 15, 4, 3, VESSEL, INK)
    panels(b, 752, 346, 296, 94, 'cladding-panel@cladding-slate', INK, 62)
    cylinder(b, 782, 439, 46, 71, BRASS, 8, bands=(.2, .75))
    pump(b, 845, 439, 68, 52)
    tube(b, [(802, 367), (802, 353), (879, 353), (879, 388)], 8, STEEL)
    tubelight(d, 851, 345, 42, AMBER)
    tubelight(d, 944, 440, 32, AMBER)
    # Housings in the head of the high bridge. Two different processes can
    # be examined through the same slot. A tube across the seams carries nothing.
    for x in (94, 441, 900, 1380, 1634):
        b.rect(x, 249, 44, 51, SEAM).rect(x+9, 256, 26, 44, INK)
        b.rect(x+14, 264, 16, 28, SCORED).rect(x+14, 264, 16, 2, LIP)
    for x in (982, 1202):
        tubelight(d, x, 250, 29, WHITE)
    for x in (740, 990, 1466):
        cables(b, [(x, 264), (x+85, 264), (x+105, 284)], 3)
    b.rect(136, 29, 198, 2, SCORED)
    for x in (220, 328):
        tubelight(d, x, 30, 27, WHITE)
    for x in (56, 422, 820, 1100, 1392):
        bulkhead(d, x, 322)
    # Trays and nacelles along the lime return and the shaded glass screen.
    for x in (1062, 1176):
        tubelight(d, x, 1230, 28, AMBER)
    for x, y in ((1343, 909), (1584, 909), (1370, 1082), (1555, 1082)):
        pendant(d, x, y, 18, AMBER)
    for x in (1355, 1565):
        tube(b, [(x, 887), (x, 1075), (x-16, 1091), (x-16, 1186)], 14, DARK, collar=61)
    # No orange backing in the discharge. Use fixed end caps on the old
    # valve wheels so the working shoe is the only handle here.
    d.rect(196, 598, 40, 28, INK)
    for x, centre in ((170, 158), (248, 275)):
        bezel(d, centre-11, 585, 23, 23, 6, 4, VESSEL, INK)
        ball(d, centre, 596, 6, 6, DARK)
        d.rect(x, 598, 14, 11, WELD).rect(x, 599, 14, 2, LIP)
    # A glowing centre used to suggest an intact link even if the middle
    # was erased. Keep the cool ceramic ends around the actual conductor.
    for y in (854, 860):
        d.rect(396, y, 41, 3, INK)
        for x in (396, 428):
            d.rect(x, y, 9, 2, CYAN)
    # Recess the spill trip and the cold return. Their live material faces
    # and the mouth of the mould are left clear.
    for x in (1332, 1446):
        d.rect(x, 1261, 6, 23, INK)
        for y in (1264, 1272, 1280):
            d.rect(x, y, 6, 1, LIP)
    # Hang a cool work light from the same back rail as the warm one.
    # No horizontal join across the gate on Play.
    b.rect(1121, 1242, 89, 6, WELD).rect(1121, 1242, 89, 1, LIP)
    for x in (1124, 1139):
        d.rect(x, 1247, 2, 12, SCORED)
    tubelight(d, 1124, 1258, 16, WHITE)
    # Cover the movement joint, but keep the steel out of Play.
    tube(d, [(65, 906), (113, 906)], 6, COPPER)
    tube(d, [(1650, 1146), (1728, 1146)], 5, BRASS)
