"""Greenglass headworks, west end. Coordinates local to the port keel.

The high water main comes from the east. Below the wreck the assay instead
works on brine from a finite etch. The catch for the big spill has no outlet.
"""
import hashlib
import json
import zlib

from ship import (REPO, Map, np, deck, pier, post, truss, knee, tube, tubelight,
                  sourlight, panels, ladder, lift, cables, room, fill, way_down,
                  still, pump, cylinder, handwheel, pilot, manifold, pendant, lab,
                  CHEQUER, CAST, COPPER, STEEL, DARK, BRASS, VESSEL, GLOW, BLACK,
                  INK, SEAM, SOOT, WELD, LIP, SCORED, SIGNAL, HAZ, CLEAR, OXIDE,
                  SHEET, TILE, BONE, WHITE, AMBER, GREEN, YEL)
from lights import light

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
    for k, p in zip(('scripted', 'effects', 'background'), (west.D, west.B, west.F)):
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
        way_down(m, x, x+29, top, 13, bottom, hang=True)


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
    for x in (355, 397, 439, 481, 523, 565, 607, 649, 691):
        tube(f, [(x, 9), (x, 66)], 23, STEEL if x%3 else BRASS, collar=36)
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
        tube(m.F, [(x,83),(x,220)], 16, COPPER, collar=62)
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
    p.rect(448,858,126,7,CAST)
    p.rect(448,865,126,230,LINER).rect(454,871,114,218,0)
    p.rect(454,911,114,7,LINER).rect(487,911,46,7,'chemical-glass')
    p.rect(454,894,114,17,'acid')
    p.rect(454,958,114,4,LINER).rect(479,958,58,4,'rusted-steel')
    p.rect(454,1004,114,3,LINER).rect(482,1004,52,3,'steel-plate@steel-burnt')
    p.rect(454,1079,114,10,'soda-ash')
    p.rect(461,1089,100,1,'copper-laminate')
    p.rect(453,1058,1,31,'copper-laminate').rect(568,1058,1,31,'sea-cement')
    p.rect(508,1086,1,1,'brine-probe')
    p.rect(448,1095,126,26,CAST).rect(448,1095,126,2,LIP)
    d.rect(495,918,26,5,SIGNAL).rect(502,923,12,2,HAZ)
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
    p.rect(444,982,4,34,GOLD)
    pump(d,361,1061,46,30)
    manifold(d,360,1106,60,35)
    tubelight(d, 360, 856, 32)
    tubelight(d, 582, 852, 26)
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
    # Dropping the loose salt first delays the wash. It is a finite charge,
    # held over the same open chute, not a separate demonstration box.
    p.rect(772,977,54,5,CAST).rect(778,982,5,38,CAST).rect(818,982,5,38,CAST)
    p.rect(783,996,35,18,'salt')
    p.rect(783,1014,35,6,SIGNAL).rect(783,1016,35,2,HAZ)
    p.rect(779,1204,9,41,CAST)
    p.rect(772,1186,130,18,CAST).line([(773,1256),(856,1198)],CAST,12)
    p.rect(772,1328,164,14,CAST).rect(772,1321,164,7,LINER)
    for x in range(772,925,29):
        post(p,x,1342,1384,15,CAST,False)
    p.rect(932,1056,7,274,LINER).rect(772,1246,6,75,LINER)
    p.rect(828,1314,20,7,'swell-clay')
    p.rect(798,1321,64,1,'copper-laminate')
    p.rect(862,1321,40,1,'sea-cement')
    post(p,920,918,1384,12,CAST,False)
    p.rect(920,1316,1,1,'float-switch').rect(921,1316,21,1,MESH)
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
    for x,y in ((957,1061),(957,1113),(792,1092)):
        tubelight(d,x,y,22,AMBER)
    d.rect(931,994,93,22,INK).rect(931,1000,92,13,SCORED)
    cables(b,[(938,990),(1024,990)],3)
    handwheel(d,960,1010,8)
    tubelight(d,847,969,32)
    handwheel(d,880,969,8)
    d.rect(815,1055,23,2,YEL).rect(815,1058,23,2,OXIDE)
    for y in (1018,1040):
        d.rect(845,y,16,2,SHEET)
    for y in (1202,1226,1250,1274,1298):
        d.rect(922,y,6,2,SHEET)
    tubelight(d,823,1203,30,WHITE)
    tubelight(d,954,1210,32,AMBER)
    cylinder(d,959,1302,28,69,COPPER,12,bands=(.2,.8))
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
    for x in (757,906):
        post(p,x,500,918,14,CAST,False)
    post(p,757,918,1384,17,CAST,False)
    post(p,1004,300,1384,16,CAST,False)
    for y in (615,726,829,918):
        deck(m,[(771,y),(1004,y)],13,plate=CAST)
    deck(m,[(906,480),(1004,480)],13,plate=CAST)
    service(m,920,1004,[300,480,615,726,829,918])
    service(m,771,906,[615,726,829,918])
    way_down(m,775,805,478,22,615,hang=True)
    deck(m,[(350,842),(740,842)],13,plate=CAST)
    way_down(m,625,655,842,13,1121,hang=True)
    deck(m,[(350,1121),(740,1121)],13,plate=CAST)
    way_down(m,536,566,1121,13,1190,hang=True)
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
    for y in (302,478,918,1110):
        d.rect(747,y,20,4,SHEET).rect(747,y+2,20,1,INK)
    for y in (780,792):
        tube(d,[(706,y),(790,y)],8,COPPER,collar=26)
    assay(m)
    launder(m)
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
