"""Greenglass headworks, west end. Coordinates local to the port keel.

The east sends separate wash and recovery signals. Below the wreck either
an acid etch or a brine bypass can trip the oil seal and the ash hopper.
The catch for the big spill has no outlet.
"""
import hashlib
import json
import zlib

if __name__ == '__main__':
    import sys
    from pathlib import Path
    tools = Path(__file__).resolve().parents[1]
    sys.path[:0] = [str(tools/'salt_choir'), str(tools/'matterworks')]

from ship import (REPO, Map, np, deck, post, truss, knee, tube, tubelight,
                  sourlight, panels, lift, cables, room, fill, way_down,
                  still, pump, cylinder, handwheel, manifold, pendant, lab,
                  CHEQUER, CAST, COPPER, STEEL, DARK, BRASS, VESSEL, GLOW, BLACK,
                  INK, SEAM, SOOT, WELD, LIP, SCORED, SIGNAL, HAZ, OXIDE,
                  SHEET, WHITE, AMBER, GREEN, YEL)

LINER = 'glazed-lining'
GOLD = 'signal-lamp@lamp-amber'
MESH = 'memory-mesh'


def landmarks(m):
    """Lift three pieces of the actual editable V2 stock, retaining their finishes."""
    src = REPO/'godot/data/exemplar_maps/greenglass'
    doc = json.loads(src.with_suffix('.json').read_text('utf8'))
    raw = zlib.decompress(src.with_suffix('.play').read_bytes())
    assert hashlib.sha256(raw).hexdigest() == '772684069b3ec97f055b99f48bf5ff97203feaae25dadf055f51e238b9c2c876'
    west = Map('', '', 2048, 1024, version=2)
    a = np.frombuffer(raw, np.uint8).reshape(1024, 2048, 3).astype(np.uint32)
    west.P.a[:] = a[:,:,0] + (a[:,:,1] << 8) + (a[:,:,2] << 16)
    for k, p in zip(('scripted', 'effects'), (west.D, west.B)):
        for x, y, w, h, colour in doc['planes'][k]:
            p.a[y:y+h, x:x+w] = colour
    # An octagonal room open through both girders, the inspection gallery
    # on its own legs, and the acid cell relocated under the stripping plant.
    for x, y, w, h, left, top, lamps in (
            (832, 212, 418, 461, 336, 300, (2, 3)),
            (1236, 304, 163, 200, 757, 300, (0,)),
            (1236, 767, 163, 233, 496, 1151, ())):
        for orig, dest in zip((west.P, west.D, west.B), (m.P, m.D, m.B)):
            dest.a[top:top+h, left:left+w] = orig.a[y:y+h, x:x+w]
        for i in lamps:
            lamp = doc['lights'][i]
            lamp['at'] = [lamp['at'][0]+left-x, lamp['at'][1]+top-y]
            m.lights.append(lamp)


def service(m, x0, x1, floors):
    """Put holds under an alternating series of real holes in the slabs."""
    for i, (top, bottom) in enumerate(zip(floors, floors[1:])):
        x = x0+8 if i%2 == 0 else x1-41
        way_down(m, x, x+29, top, 13, bottom-4 if top == 726 else bottom, hang=True)


def drumhouse(m):
    p, d, b, f = m.P, m.D, m.B, m.F
    # A broadside stepped twice for the two lift motors and an air scrubber.
    # The narrow upper crosswalk hangs separately from the roof.
    f.rect(0, 185, 1024, 1199, SOOT).rect(108, 88, 646, 98, SOOT).rect(336, 0, 418, 90, SOOT)
    for x in range(16, 1024, 26):
        tube(f, [(x, 190), (x, 1384)], 12 if x%4 else 16,
             (BLACK, DARK, VESSEL, DARK, COPPER)[(x//22)%5], collar=222)
    for y in (256, 820, 1220):
        tube(f, [(0, y), (1024, y)], 16, DARK, collar=122)
    for x, y, w in ((0, 180, 124), (110, 88, 245), (336, 66, 418), (736, 180, 288)):
        p.rect(x,y,w,16,CAST).rect(x,y,w,2,LIP).rect(x,y+12,w,4,INK)
        truss(p,x,x+w,y+16,15,32)
    for x, start in ((2,180), (110,88), (238,88), (336,0), (736,0)):
        post(p, x, start, 236, 18, CAST, False)
    p.rect(0,220,754,18,CAST).rect(0,220,754,2,SHEET)
    # Each top beam delivers its load to the outer hull or the two top stays.
    post(p, 662, 0, 220, 18, CAST, False)
    p.rect(348, 0, 388, 10, CAST)
    # The return stubs are close enough to read against their header.
    # Keep them on the same wall so panning cannot detach the ends.
    b.rect(354,10,382,56,INK)
    for x in (374, 412, 483, 514, 586, 629, 700):
        tube(b, [(x,10),(x,66)], 22, STEEL if x%2 else BRASS, collar=0)
        d.rect(x-13,31,26,4,SCORED).rect(x-13,31,26,1,SHEET)
    for x in (365,491,683):
        tubelight(d,x,10,31,AMBER)
    # Load the eaves visually with a low stepped return plenum.
    b.rect(754,140,216,40,SOOT).rect(754,140,216,4,LIP)
    b.rect(754,162,216,13,INK).rect(754,162,216,2,SCORED)
    b.rect(751,118,112,24,WELD).rect(751,118,112,3,LIP)
    for x in (766,810,854,898,942):
        d.rect(x,145,18,32,SCORED).rect(x+3,148,12,26,INK)
        d.rect(x+5,152,8,16,'bronze').rect(x+5,156,8,2,AMBER)
    tubelight(d,786,210,40)
    for x in (152,190,264,304):
        cylinder(b, x, 220, 25, 87, STEEL, 12, bands=(.25,.6,.84))
        d.rect(x+8, 160, 7, 36, INK).rect(x+9, 162, 5, 32, GREEN)
    tubelight(d, 152, 119, 46)
    lab(m,355,102,307,118, tubes=(368,436,520,586))
    deck(m, [(354,160),(662,160)], 8, rail=None)
    fill(m, 364, 160, ('slide',32), ('bench',68), ('spin',34), ('sink',42), ('scopes',42), ('cab',28,42))
    fill(m, 376, 220, ('cab',24,38), ('bench',74), ('spin',38), ('bench',64), ('cab',27,45))
    tubelight(d, 420, 168, 64)
    tubelight(d, 548, 168, 64)
    for x in (686, 710):
        tube(b, [(x,83),(x,220)], 16, COPPER, collar=0)
    deck(m, [(0,300), (110,300)], 13)
    deck(m, [(238,300), (336,300)], 13)
    deck(m, [(920,300), (1024,300)], 13)
    for x, y in ((20,240),(276,240),(382,240),(482,240),(598,240),(712,240),(866,212),(944,212)):
        tubelight(d,x,y,30,AMBER if x<320 or x>754 else WHITE)
    lab(m,354,238,382,62,tubes=(378,465,560,662))
    fill(m,356,300,('rack',32),('scopes',50),('slide',32),('sink',30),('bench',78),('spin',28),('cab',32,44))
    for x in (110,238):
        post(p,x,300,1384,18,CAST,False)
    # The hoist roofs drop off two real cables. Brackets support the floors.
    for x in (128,183):
        lift(m, x, 238, 1060, (), 55)
        # The chain teeth are deep in the shaft. The guides, lamps,
        # counterweights and cars stay attached to this wall.
        f.a[238:1060,x+20:x+34] = b.a[238:1060,x+20:x+34]
        b.rect(x+20,238,14,822,0)
        p.rect(x, 300, 55, 8, CHEQUER).rect(x+7, 246, 40, 6, SCORED)
        p.rect(x+24, 238, 5, 8, 'copper').rect(x+25, 238, 2, 8, LIP)
        d.rect(x+12, 253, 30, 2, AMBER)
        b.rect(x+6, 252, 42, 48, 'cladding-panel@cladding-sodium')
    knee(p,128,308,26,1)
    knee(p,238,308,26,-1)
    for x,y in ((130,712),(186,518)):
        b.rect(x, y-48, 48, 47, 'cladding-panel@cladding-slate')
        d.rect(x, y-48, 48, 3, LIP).rect(x, y-3, 48, 3, SCORED)
        for q in (x,x+44):
            d.rect(q,y-46,4,43,'bronze')
    for x, r in ((22,VESSEL),(52,STEEL),(82,DARK)):
        tube(d,[(x,200),(x,1084)],22,r,collar=87,
             parts=((146,310,GLOW),(380,456,GLOW),(622,870,GLOW)))
    for y in (410, 528, 656, 748, 886, 984):
        deck(m, [(0,y),(110,y)], 12)
    service(m,0,110,[300,410,528,656,748,886,984,1090])
    # Narrow access galleries on the other side of the lifts.
    for y in (418, 526, 635, 746, 858, 990):
        deck(m, [(256,y),(336,y)], 12)
        pendant(d,276 if y%2 else 314,y+12,10)
    service(m,256,336,[300,418,526,635,746,858,990,1090])
    for x,y in ((261,418),(305,526),(262,635),(300,746),(268,858),(300,990)):
        cylinder(b,x,y,30,62,BRASS if y%2 else VESSEL,12,bands=(.4,.7))
    for y in (1090,1194,1290):
        deck(m, [(0,y),(336,y)], 12)
    for x in (0,128,256):
        service(m,x,x+109 if x<256 else 336,[1090,1194,1290,1384])
    room(m,'works',130,236,1106,1194,('pump',46),c=0)
    room(m,'lab',130,236,1208,1290,('cab',26,46),('sink',40),c=0)
    room(m,'works',130,236,1307,1384,('stores',82),c=0)
    room(m,'works',8,108,1307,1384,('stores',58),c=0)
    for y in (1090,1194,1290):
        for x in (268,39):
            tubelight(d,x,y+13,23,WHITE if y==1090 else AMBER)
    tube(m.F, [(62,1102),(62,1302)], 28, COPPER, collar=54)
    tube(m.F, [(301,1102),(301,1382)], 28, VESSEL, collar=54)
    cables(b, [(0,1074),(336,1074)],4)
    for y in (354,590,834):
        for x in (136,192):
            d.rect(x,y,38,2,INK).rect(x+2,y+2,34,1,AMBER)
            b.rect(x,y-18,38,16,SCORED).rect(x+2,y-16,34,12,INK)
            for a in range(x+6,x+34,6):
                b.rect(a,y-16,2,12,'bronze')
    for x in (156,212):
        cylinder(d,x-14,1090,28,26,STEEL,bands=(.4,.8))
    return m


def assay(m):
    """A ruptured acid sample eats its corrodible floor. Brine formed
    in the base bed goes dark green at the contact line and trips a seal."""
    p,b,d = m.P,m.B,m.D
    panels(b,350,852,257,264,'industrial-brick@brick-glazed',INK,42,36)
    lab(m,354,766,260,76)
    fill(m,367,842,('bench',48),('hood',36,42),('slide',32),('sink',34),('cab',20,34))
    # Two openings separated by a service stair. The etching bath and
    # steel gauze are both inside the lined thimble, outside the pier.
    # Keep the lid independent of the upper gallery. A pair of outer webs
    # carries it when the shutter and the glass are both open.
    p.rect(444,858,6,263,CAST).rect(574,858,7,263,CAST)
    p.rect(448,858,126,7,CAST)
    p.rect(448,865,126,230,LINER).rect(454,871,114,218,0)
    p.rect(454,911,114,7,LINER).rect(487,911,38,7,'chemical-glass')
    p.rect(454,894,71,17,'acid')
    # A service charge of brine can prime the lower assay without opening
    # the acid. Keep the vulnerable curtain on the dry side of the divider.
    p.rect(525,870,5,48,LINER).rect(530,873,38,38,'brine')
    p.rect(545,871,6,1,'shutter-cell').rect(545,872,6,46,'shutter-slat')
    p.rect(454,958,114,4,LINER).rect(479,958,58,4,'rusted-steel')
    p.rect(454,1004,114,3,LINER).rect(482,1004,52,3,'steel-plate@steel-burnt')
    p.rect(544,958,14,4,0).rect(562,1004,6,3,0)
    p.rect(568,938,1,57,'bare-iron')
    p.rect(454,1079,114,10,'soda-ash')
    p.rect(461,1089,100,1,'copper-laminate')
    p.rect(453,1058,1,31,'copper-laminate').rect(568,1058,1,31,'sea-cement')
    p.rect(508,1086,1,1,'brine-probe')
    p.rect(448,1095,126,26,CAST).rect(448,1095,126,2,LIP)
    # Keep the discharge visible between the two service jaws. Recess the
    # reflective wall behind each of the two steel membranes.
    for y in (958, 1004):
        b.rect(479,y-6,58,15,INK)
    d.rect(542,918,18,4,WELD).rect(545,918,12,1,LIP)
    for x in (458,544):
        sourlight(d, x, 872, 20)
    # An oil gasket on the downslope. The shutter opens to the left and is
    # carried from the ceiling. No platform depends on the curtain remaining.
    p.rect(350,871,85,9,CAST).rect(430,880,5,75,LINER)
    p.rect(379,880,6,39,LINER).rect(379,950,51,5,LINER)
    p.rect(385,904,45,46,'oil').rect(379,918,6,1,'shutter-cell')
    p.rect(379,919,6,31,'shutter-slat')
    p.rect(350,988,90,16,CAST).rect(350,988,90,3,LIP)
    post(p,426,1004,1121,14,CAST,False)
    p.rect(350,954,5,34,LINER).rect(433,954,5,34,LINER)
    p.rect(355,984,78,4,'oilcloth')
    p.line([(508,1087),(508,1093),(443,1093),(443,885),(382,885),(382,917)],MESH)
    p.rect(453,1077,1,1,'brine-probe').rect(444,1077,9,1,MESH)
    p.rect(444,982,4,34,GOLD)
    # A separate return runs under the ladder wells within the existing
    # keel, leaving the two open hatches above it unobstructed. Step across
    # each structural seam on a diagonal to avoid a face contact.
    p.line([(548,870),(548,865),(571,865),(571,1124),(651,1124),
            (651,1390),(748,1390),(748,922),(754,922)],MESH)
    p.line([(755,921),(1013,921),(1013,850),(1021,850)],MESH)
    p.rect(1022,849,1,1,MESH).rect(1023,849,1,2,MESH)
    # Only arrival of oil at the far wall of the seal pan releases the
    # powder. Keep both shoulders of the breakable plate for hand dosing.
    p.rect(433,982,1,1,'oil-float')
    p.line([(434,982),(436,982),(436,1130),(628,1130),(628,1185)],MESH)
    p.rect(626,1186,4,1,'shutter-cell').rect(626,1187,4,47,'shutter-slat')
    pump(d,361,1061,46,30)
    manifold(d,360,1106,60,35)
    tubelight(d, 360, 856, 32)
    tubelight(d, 384, 880, 40, AMBER)
    tubelight(d, 582, 855, 26)
    tubelight(d, 462, 1015, 20, AMBER)
    tubelight(d, 372, 1004, 30, AMBER)
    for y in (922,1002,1080):
        still(b,584,y,22,57)
    room(m,'works',678,737,852,1000,('drum',34,106,BRASS,6),c=0)
    return m


def launder(m):
    """Water from a shutter, optional salt, a dirty bed, then a lower catch.
    A separately breakable brine head above the east pit salts its own bed.
    """
    p,b,d = m.P,m.B,m.D
    panels(b,771,918,232,466,'steel-plate@steel-teal',INK,58,64)
    for x in (780,820,894,972):
        b.rect(x,935,6,412,INK).rect(x+1,935,2,412,SCORED)
    for x in (786,926):
        tubelight(d,x,930,44)
        d.rect(x-4,930,4,31,SCORED).rect(x+44,930,4,31,SCORED)
    # Catch the upper gallery on its own full-height piers. Walkways on
    # the east side have an open hatch out to the motor access throat.
    p.rect(772,968,156,14,CAST).rect(772,968,156,2,LIP)
    p.rect(920,982,8,75,LINER).rect(842,982,8,29,LINER)
    p.rect(842,1050,86,7,LINER).rect(842,1011,8,1,'shutter-cell')
    p.rect(842,1012,8,38,'shutter-slat').rect(850,985,70,65,'water')
    p.rect(774,1040,8,146,LINER)
    p.rect(774,1178,128,8,LINER)
    p.rect(895,1161,7,17,LINER)
    p.rect(782,1169,113,9,'toxic-sludge')
    p.rect(799,1178,92,1,'hydraulic-lime')
    p.rect(782,1178,16,1,'drench-pad')
    # A small salt dose can enter the wash. It is a finite charge,
    # held over the same open chute, not a separate demonstration box.
    p.rect(772,977,54,5,CAST).rect(778,982,5,38,CAST).rect(818,982,5,38,CAST)
    p.rect(783,996,35,18,'salt')
    p.rect(783,1014,35,6,SIGNAL).rect(783,1016,35,2,HAZ)
    p.rect(777,1204,18,42,CAST)
    p.rect(772,1186,130,18,CAST).line([(773,1256),(856,1198)],CAST,12)
    # Keep the clay one block above the slab. Across a strain-block
    # boundary its weak contact must not carry the high gallery as well.
    p.rect(772,1320,164,22,CAST)
    for x in range(772,925,29):
        post(p,x,1342,1384,15,CAST,False)
    p.rect(932,1056,7,274,LINER).rect(772,1246,6,75,LINER)
    p.rect(828,1313,20,7,'swell-clay')
    p.rect(916,1299,4,21,'copper-laminate')
    post(p,920,918,1384,12,CAST,False)
    p.rect(916,1316,1,1,'float-switch').rect(917,1316,25,1,MESH)
    p.rect(942,1314,12,5,'signal-lamp@lamp-green')
    # A diagonal jump passes the pulse across the seam without a load path.
    # Overhead routing leaves the whole water column free below the lid.
    p.line([(845,1010),(845,975),(925,975),(925,1010),(1021,1010)],MESH)
    p.rect(1022,1009,1,1,MESH).rect(1023,1009,1,2,MESH)
    for x in (935,972,1007):
        p.rect(x,1006,11,4,GOLD)
    # A separate inlet and much smaller brine reserve. The two receivers
    # can be connected by hand. The upper break point is at (970,1109).
    p.rect(944,1054,60,6,CAST).rect(944,1060,5,120,LINER)
    p.rect(994,1060,5,120,LINER).rect(949,1106,45,6,SIGNAL)
    p.rect(955,1108,33,2,HAZ).rect(949,1084,45,22,'brine')
    p.rect(949,1178,45,8,LINER).rect(949,1169,45,9,'toxic-sludge')
    p.rect(948,1116,1,50,'copper-laminate').rect(994,1120,1,46,'foam-concrete')
    p.rect(949,1186,57,8,CAST)
    for x,y in ((957,1061),(792,1092)):
        tubelight(d,x,y,22,AMBER)
    d.rect(931,994,93,22,INK).rect(931,1000,92,13,SCORED)
    cables(b,[(938,990),(1024,990)],3)
    handwheel(d,960,1010,8)
    tubelight(d,858,982,43)
    # The flush gate is on the left. No fake control over the solid lintel.
    d.rect(833,1010,9,42,INK).rect(834,1011,2,40,SCORED)
    for y in (1012,1046):
        d.rect(833,y,9,3,SHEET)
    d.rect(815,1055,23,2,YEL).rect(815,1058,23,2,OXIDE)
    for y in (1018,1040):
        d.rect(845,y,16,2,SHEET)
    for y in (1202,1226,1250,1274,1298):
        d.rect(922,y,6,2,SHEET)
    tubelight(d,826,1208,40,WHITE)
    tubelight(d,865,1342,31,AMBER)
    tubelight(d,882,1083,24,AMBER)
    d.rect(892,1057,4,26,SCORED).rect(892,1057,1,26,SHEET)
    tubelight(d,954,1210,32,AMBER)
    # Close the dead space above the pump with a strapped accumulator.
    d.rect(952,1226,42,89,INK).rect(956,1229,34,82,WELD)
    cylinder(d,959,1302,28,69,VESSEL,12,bands=(.2,.8))
    for y in (1246,1288):
        d.rect(953,y,40,4,BRASS[1]).rect(953,y,40,1,LIP)
    tube(d,[(973,1302),(973,1321),(998,1321),(998,1353)],6,DARK)
    pump(d,946,1384,47)
    return m


def build(m):
    p,b,d = m.P,m.B,m.D
    p.rect(0,1384,1024,24,SEAM).rect(0,1384,1024,2,LIP)
    drumhouse(m)
    landmarks(m)
    # Full-height structural isolation between the viewport and the
    # suspended filter. Everything touching the seam above the keel is art.
    for x in (336,740):
        post(p,x,761,1384,14,CAST,False)
    post(p,496,1134,1151,14,CAST,False)
    post(p,645,1134,1151,14,CAST,False)
    p.rect(628,1326,13,4,LINER)
    for x in (757,906):
        post(p,x,500,918,14,CAST,False)
    post(p,757,918,1384,17,CAST,False)
    post(p,1004,300,1384,16,CAST,False)
    for y in (615,726,829,918):
        deck(m,[(771,y),(1004,y)],13,plate=CAST)
    deck(m,[(906,480),(1004,480)],13,plate=CAST)
    service(m,920,1004,[300,480,615,726,829,918])
    service(m,771,906,[615,726,829,918])
    way_down(m,775,805,478,22,608,hang=True)
    deck(m,[(350,842),(740,842)],13,plate=CAST)
    way_down(m,625,655,842,13,1121,hang=True)
    deck(m,[(350,1121),(740,1121)],13,plate=CAST)
    way_down(m,378,408,1121,13,1244,hang=True)
    for y in (1244,1316):
        deck(m,[(350,y),(496,y)],12)
    service(m,350,496,[1244,1316,1384])
    way_down(m,688,718,1121,13,1384,hang=True)
    for y in (1147,1285):
        tube(m.F,[(659,y),(742,y)],13,COPPER,collar=38)
    for y in (1059,1142,1211,1324):
        pendant(d,675,y,8)
    room(m,'lab',358,487,1148,1244,('slide',26),('bench',60),c=0)
    room(m,'works',358,487,1256,1316,('rack',34),('desk',58),c=0)
    room(m,'works',354,487,1330,1384,('desk',48),('cab',30,38),c=0)

    tube(m.F,[(665,868),(665,1046)],16,COPPER,collar=54)
    for x in (789,834,878):
        cylinder(d,x-14,615,31,101,VESSEL,14,bands=(.25,.48,.72))
        d.rect(x-3,556,7,34,INK).rect(x-2,557,5,32,'acid')
        sourlight(d,x-10,502,18)
    for x in (797,861):
        tube(m.F, [(x,486),(x,920)], 27, DARK, collar=68)
    room(m,'cell',779,902,638,726,('still',32,46),('hood',44),c=0)
    room(m,'lab',775,901,742,829,('slide',34),('sink',42),c=0)
    room(m,'works',777,901,842,918,('desk',50),('cab',26,42),c=0)
    tube(m.F,[(996,313),(996,792),(960,828),(960,918)],22,COPPER,collar=52)
    for y in (314,493,628,739,842):
        tubelight(d,935,y,24,AMBER)
        d.rect(973,y+22,5,24,INK).rect(974,y+24,3,20,'copper')
    for y in (302,478,918,1110):
        d.rect(747,y,20,4,SHEET).rect(747,y+2,20,1,INK)
    for y in (780,792):
        tube(d,[(706,y),(790,y)],8,COPPER,collar=26)
    launder(m)
    # Lay the return through the launder's post after the post is in place.
    assay(m)
    # Clear the painted collar below the seal. A ladder behind the ash
    # discharge read as an access shaft inside a sealed catchment.
    d.rect(542,1325,21,9,INK)
    b.rect(609,1257,32,64,'industrial-brick@brick-glazed')
    return m


def check_acid():
    """Headless gate comparison on the engine used by the joined map.

    Run with SALT_PLAYER set as for Matterworks. Each separated vessel
    uses the 800-cell charge and 24 × 6 gate of ACAC AcidGateWitness.
    """
    import bench
    from ship import ID, Plane
    p = Plane(512,512,version=2)
    names = ('copper','chemical-glass','wall','steel-plate','rusted-steel','glazed-lining','enamel-steel','metal')
    gates = [(name,43+i%4*114,28+i//4*112) for i,name in enumerate(names)]
    for name,x,y in gates:
        p.rect(x,y,68,78,'wall').rect(x+4,y+4,60,70,0)
        p.rect(x+4,y+36,60,6,'wall').rect(x+22,y+36,24,6,name)
        p.rect(x+9,y+20,50,16,'acid')
    for tick,frame in bench.run(p.a,[0,16,64,180,800]):
        a = bench.material(frame)
        for name,x,y in gates:
            plate = (a[y+36:y+42,x+22:x+46] == ID[name]).sum()
            below = (a[y+42:y+74,x+4:x+64] == ID['acid']).sum()
            print(tick,name,plate,below)


def west_crop():
    """Stub each external lead on the east edge of the headless crop."""
    from ship import ID
    local = Map('', '', 1024, 1408, version=2)
    local.lights = []
    build(local)
    crop = np.zeros((576,768), dtype=np.uint32)
    crop[:,:704] = local.P.a[832:,320:]
    for y in (850,1010):
        crop[y-832,704:744] = ID[MESH]
    return crop


def check_recovery():
    """Compare brine priming, the same start with a severed return and
    independent chemical etching. Every trial manually opens the big sump.
    The ash outlet receives no edits in any trial.
    """
    import bench
    from ship import ID
    crop = west_crop()
    power = (100,717,18,3,1,'spark')
    spill = (100,227,484,10,11,'empty')
    modes = {
        'prime': [power, spill],
        'cut-return': [(96,225,298,6,1,'empty'), power, spill],
        'etch': [(100,182,78,12,9,'empty'), spill],
    }
    for mode, edits in modes.items():
        for tick,frame in bench.run(crop,[0,80,600,1750,2300,3000,3800,4200,5000],edits):
            a = bench.material(frame)
            def count(x,y,w,h,name):
                return int((a[y-832:y-832+h,x-320:x-320+w] == ID[name]).sum())
            row = dict(primer=count(530,871,38,47,'brine'),
                       rust=count(479,958,58,4,'rusted-steel'),
                       plate=count(482,1004,52,3,'steel-plate'),
                       patina=count(453,1058,116,32,'verdigris-copper'),
                       tar=count(355,984,78,4,'tar-block'),
                       ash=count(510,1257,135,121,'soda-ash'),
                       prop=count(596,1218,4,160,'copper'),
                       acid=count(510,1257,135,121,'acid'),
                       lining=count(510,1257,135,127,LINER))
            print(mode,tick,row)
            if tick == 0:
                initial = row
            if tick == 600:
                assert row['prop'] < initial['prop'] and row['ash'] == 0
                exposed = row
            if tick == 5000:
                assert row['lining'] == initial['lining'] and row['tar'] > 0
                if mode == 'etch':
                    assert row['primer'] == initial['primer']
                    assert row['rust'] < initial['rust'] and row['plate'] < initial['plate']
                else:
                    assert row['primer'] == 0 and row['patina'] > 0
                if mode == 'cut-return':
                    assert row['ash'] == 0
                else:
                    assert row['ash'] > 0 and row['acid'] < exposed['acid']


def check_wash():
    """Native material test, no mechanical owner. Compare water arrival,
    salt dosing, a cut input, and independent hand releases in this geometry.
    These are test edits on a cropped plane. No runtime controller is shipped.
    """
    import bench
    from ship import ID
    crop = west_crop()
    power = (100,717,178,3,1,'spark')
    modes = {
        'wash+assay': [power, (100,182,78,12,9,'empty'), (100,227,484,10,11,'empty'),
                       (1650,304,395,9,10,'empty'), (100,646,272,9,10,'empty')],
        'salt': [(86,475,181,10,9,'empty'), power],
        'open-circuit': [(96,690,178,4,1,'empty'), power],
    }
    ticks = [0,80,360,420,480,560,770,980,1280,1650,2300]
    for mode, edits in modes.items():
        for tick,frame in bench.run(crop,ticks,edits):
            a = bench.material(frame)
            wash = a[118:,454:620]
            base = a[366:500,454:620]
            assay = a[:288,:270]
            spill = a[300:560,175:340]
            brine = a[278:350,620:]
            def count(region, name):
                return int((region == ID[name]).sum())
            row = dict(sludge=count(wash,'toxic-sludge'), saltwater=count(wash,'brine'),
                       lime=count(wash,'hydraulic-lime'), catch=count(base,'water'),
                       seal=count(base,'swollen-clay'), control=count(brine,'toxic-sludge'),
                       brine_arrived=count(brine,'brine'), patina=count(assay,'verdigris-copper'),
                       tar=count(assay,'tar-block'), assay_acid=count(assay,'acid'),
                       sump_acid=count(spill,'acid'), prop=count(spill,'copper'),
                       lining=count(spill,LINER))
            print(mode, tick, row)
            if tick == 0:
                untouched = row
            if tick == 80 or mode == 'open-circuit':
                assert row == untouched, (mode, tick, row)
            if tick == 1650:
                before_ash = row
            if tick == 2300 and mode != 'open-circuit':
                assert row['sludge'] == 0 and row['catch'] > 0 and row['seal'] > 0
                assert row['control'] == untouched['control']
                if mode == 'salt':
                    assert row['saltwater'] > 0 and row['tar'] == 0
                else:
                    assert row['brine_arrived'] > 0 and row['patina'] > 0 and row['tar'] > 0
                    assert row['prop'] < untouched['prop'] and row['lining'] == untouched['lining']
                    assert row['sump_acid'] < before_ash['sump_acid']


if __name__ == '__main__':
    check_acid()
    check_wash()
    check_recovery()
