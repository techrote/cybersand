"""BLACKWATER NINE: a flooded canal city, by boat, left to right.
dock gate > lit quay > lock surge > sodium drop > burning barricade > glass sea wall > harbour sign"""
from art import *
UP, LOW, BED = 520, 620, 600                                    # upper water, lower water before the surge, upper bed
def draw():
    m = Map('blackwater', 'Blackwater Nine', 2048, 1024); P, D, B, F = m.P, m.D, m.B, m.F
    m.about = 'P to play, W ahead, S astern. Keep up speed at the lock.'; m.fog, m.par = .34, .3
    # ---- far vista: a drowned hall of rock with a city hung inside it
    from overhang import dusk, city                                 # calm skies and stepped towers, shared with the city map
    dusk(F, 0, 660, ('obsidian', 'coal', 'wet-asphalt', 'memory-mesh', 'lattice-tree', 'lantern-bloom'), 21); F.ell(1330, 330, 78, 78, 'puffball-colony').ell(1330, 330, 70, 70, 'soda-ash'); [F.rect(1220, 338+k*17, 230, 3+k, ('memory-mesh', 'lattice-tree')[k % 2]) for k in range(4)]
    city(F, 640, 31, 90, 300, 'memory-mesh', lit=.03); city(F, 680, 32, 70, 230, 'fire-char', lit=.08, neon=.10); city(F, 720, 33, 40, 150, 'coal', w=(40, 110), lit=.10, neon=.2); F.rect(0, 700, 2048, 324, 'coal')
    F.rect(905, 90, 34, 560, 'living-lattice'); [F.rect(905+k*5, 90+(k*37) % 60, 2, 520, ('puffball-colony', 'prism-flora')[k % 2]) for k in range(7)]
    # ---- Play rock: ceiling, bed, ends
    top = 86+rough(2048, 3, 34); top[760:1000] -= 40; P.over(top, DEEP); D.over(top+7, ROCK); stalactites(D, 60, 2000, top, 8, DEEP, long=90, w=18, every=44); vines(D, 40, 700, 92, 5, long=80, every=26); vines(D, 1120, 1690, 96, 6, long=110, every=22)
    bed = np.full(2048, 640.); bed[:800] = 604+rough(800, 7, 9); n = np.arange(2048)
    bed[800:862] = 548; bed[862:1100] = 548+(n[862:1100]-862)*(112/238); bed[1100:1700] = 800+rough(600, 9, 40); s = np.clip((n[1100:1190]-1100)/90, 0, 1); bed[1100:1190] = 660+(bed[1100:1190]-660)*s
    bed[1700:2048] = 668+rough(348, 12, 5); P.under(bed, ROCK); P.under(bed+16, DEEP); P.rect(0, 0, 26, 1024, DEEP).rect(2024, 0, 24, 1024, DEEP)
    P.rect(26, BED+4, 774, 8, BOARD).rect(26, BED+4, 774, 3, PALE).rect(26, 556, 14, 60, BOARD); [P.rect(x, BED+12, 16, 26, SOOT) for x in range(60, 790, 90)]
    # water
    k = (P.a == 0); yy, xx = np.mgrid[0:1024, 0:2048]; P.mask(k & (yy >= UP) & (xx < 846), 'water'); P.mask(k & (yy >= LOW) & (xx >= 1010) & (xx < 1700), 'water')
    # ---- 1 DRYDOCK
    slab(P, 26, 392, 330, 14); slab(P, 26, 508, 74, 12); P.rect(92, 520, 8, 84, SOOT); column(P, 336, 406, 66, 20); P.rect(336, 562, 20, 42, BOARD).rect(336, 562, 20, 4, PALE)
    room(B, D, 26, 406, 330, 100, 'doors', 3, wall=KILN, panel=SOOT); sign(D, 120, 424, 'DRYDOCK 7', AM, 3); lampstrip(D, 60, 408, 60); lampstrip(D, 250, 408, 60); rail(D, 26, 392, 330); rail(D, 26, 508, 74); ladder(D, 84, 508, 90); crate(D, 34, 508, 24, 18); crate(D, 34, 490, 20, 14, 'rusted-steel'); crate(D, 60, 508, 20, 16, 'painted-steel')
    pipe(D, [(300, 406), (300, 470), (26, 470)], t=9); [cable(D, x, 406, x+70, 406, 16) for x in range(120, 300, 60)]
    shutter(P, 344, 484, 5, 46); P.rect(336, 477, 22, 7, BAND).rect(344, 483, 5, 1, 'shutter-cell').rect(346, 471, 1, 12, SYN)
    gauge(P, 250, 398, 494); wire(P, (250, 398), (346, 398), (346, 476)); lamp(P, 356, 440, LG); wire(P, (346, 448), (360, 448))
    # ---- 2 NEON MARKET
    slab(P, 372, 392, 430, 14); room(B, D, 372, 406, 428, 92, 'market', 6, wall=SOOT, panel=TAR); slab(D, 372, 498, 428, 10); rail(D, 372, 392, 428); [column(D, x, 508, 100, 14, SOOT) for x in range(400, 800, 78)]
    room(B, D, 372, 300, 200, 92, 'control', 4); slab(D, 366, 290, 212, 10); room(B, D, 372, 206, 150, 84, 'lab', 9); slab(D, 366, 196, 162, 10); room(B, D, 600, 288, 200, 104, 'garden', 5, wall=SOOT, panel=MATTE); slab(D, 594, 278, 212, 10); spine(B, 574, 140, 26, 252); sign(D, 640, 210, 'NOODLES', MG, 4); sign(D, 630, 250, 'NIGHT SHIFT', CY, 2); rail(D, 366, 290, 90); rail(D, 594, 278, 212); D.rect(690, 150, 3, 58, 'steel-plate').rect(680, 160, 22, 2, 'steel-plate')
    [cable(D, a, 400, b, 402, 22) for a, b in ((380, 470), (470, 580), (580, 690), (690, 800))]; [D.rect(x, 418+(x*7) % 9, 6, 9, (AM, MG, CY)[x % 3]) for x in range(392, 796, 23)]
    gauge(P, 459, 398, 494); wire(P, (459, 398), (386, 398), (386, 384))
    P.rect(376, 372, 430, 3, MATTE); wire(P, (386, 384), (386, 371)); wire(P, (386, 371), (800, 371)); y = neon(P, 470, 340, 'MARKET', LA, 4); wire(P, (478, y+1), (478, 371))
    for x in range(420, 800, 74):                                    # braziers the pulse lights in turn
        P.rect(x-6, 388, 14, 4, OXIDE).rect(x-5, 382, 12, 6, 'peat-block').rect(x-6, 380, 1, 8, OXIDE).rect(x+7, 380, 1, 8, OXIDE).rect(x, 372, 1, 8, SYN).rect(x, 380, 1, 1, 'glow-plug').rect(x, 381, 1, 1, 0)
    # ---- 3 THE LOCK
    P.rect(800, 548, 62, 12, BOARD).rect(800, 548, 62, 4, PALE); P.rect(826, 392, 44, 80, SOOT).rect(820, 392, 56, 8, PALE).rect(822, 466, 52, 8, BAND); slab(P, 802, 392, 24, 14); P.rect(843, 474, 6, 1, 'shutter-cell').rect(843, 475, 6, 73, 'shutter-slat'); P.rect(846, 458, 1, 16, SYN)
    sign(D, 790, 432, 'LOCK', CY, 2) if False else None; [D.rect(876+k*3, 560+round(k*1.42)-34, 1, 34, 'painted-steel@paint-oxide') for k in range(0, 72, 5)]
    gauge(P, 780, 398, 494); wire(P, (780, 398), (846, 398), (846, 458)); lamp(P, 850, 430, LR); wire(P, (846, 438), (854, 438))
    # chute cheeks, gantry and the hall over it
    B.rect(876, 200, 220, 330, SOOT); [B.rect(884+k*54, 214, 46, 300, MATTE) for k in range(4)]; [fan(D, 912+k*76, 290, 30) for k in range(3)]; pipe(D, [(876, 350), (1096, 350)], 'steel-pipe', 12, 'aluminium-panel'); pipe(D, [(990, 350), (990, 470), (1096, 470)], t=9); slab(D, 876, 380, 220, 10); rail(D, 876, 380, 220); sign(D, 930, 232, 'SLUICE 9', AM, 3); [lampstrip(D, 890+k*70, 394, 34, AM) for k in range(3)]
    # ---- 4 DROWNED QUARTER: ruins stand in the lower canal, tops well under the keel
    for x, w, h, s in ((1210, 46, 120, 1), (1282, 30, 90, 2), (1360, 60, 150, 3), (1466, 34, 100, 4), (1530, 54, 130, 5), (1622, 36, 96, 6)):
        t = max(800-h, round(668+w*.9)); P.rect(x, t, w, int(bed[x:x+w].max())-t, KILN if s % 2 else SOOT); P.poly([(x-4, t), (x+w/2, t-w*.9), (x+w+4, t)], SOOT if s % 2 else MATTE); P.rect(x-5, t, w+10, 5, PALE)
        for j in range(t+12, 800, 22): [P.rect(i, j, 6, 12, ('uranium-glass', 'neon-cyan', PANE)[(i+j) % 3]) for i in range(x+6, x+w-8, 13)]
    for x in range(1200, 1690, 34): P.rect(x, int(bed[x])-3, 2, 3, MOSS); P.rect(x+9, int(bed[x+9])-1, 1, 1, 'tide-kelp') if x % 68 == 0 else None
    slab(P, 1100, 440, 600, 14); rail(D, 1100, 440, 600); [column(P, x, 454, 40, 16) for x in (1110, 1270, 1420, 1580, 1676)]
    room(B, D, 1104, 338, 180, 102, 'lab', 14); slab(D, 1098, 328, 192, 10); room(B, D, 1290, 300, 210, 140, 'garden', 15, wall=SOOT, panel=MATTE); slab(D, 1284, 290, 222, 10); room(B, D, 1506, 338, 190, 102, 'control', 16); slab(D, 1500, 328, 202, 10); room(B, D, 1110, 230, 120, 98, 'store', 17); slab(D, 1104, 220, 132, 10); rail(D, 1098, 328, 140); rail(D, 1284, 290, 222); rail(D, 1500, 328, 202)
    vat(D, 1590, 328, 80, 150, 8); vat(D, 1520, 328, 34, 70, 9, thing='small'); vat(D, 1560, 328, 22, 60, 10, thing='small'); sign(D, 1320, 262, 'DEEP CLINIC', CY, 2); sign(D, 1130, 196, 'KELP CO', LG if False else 'branchite', 3); spine(B, 1240, 130, 40, 208)
    for x in range(1112, 1690, 64): lampstrip(D, x, 456, 26, ('led-white', 'neon-cyan')[x % 2]); D.rect(x+30, 460, 2, 30+(x*3) % 40, 'cable-bundle')
    # ---- scenery of the lower canal: an old embankment, its boathouses, what the tide left. None of it is Play
    B.rect(1100, 508, 596, 300, 'slate'); B.rect(1100, 508, 596, 5, DRESS); B.rect(1100, 604, 596, 18, 'mossy-cobblestone').rect(1100, 622, 596, 200, 'verdigris-copper')
    for x in range(1116, 1660, 116): B.poly([(x, 660), (x, 560), (x+14, 538), (x+42, 526), (x+70, 538), (x+84, 560), (x+84, 660)], DEEP); B.rect(x+30, 548, 24, 3, (AM, CY)[(x//116) % 2]).rect(x+92, 530, 14, 90, BOARD).rect(x+90, 526, 18, 5, PALE)
    def moored(x, w, c): D.poly([(x, 612), (x+w, 612), (x+w-8, 626), (x+6, 626)], c).rect(x+2, 609, w-4, 3, BONE).rect(x+w//3, 598, w//4, 11, SHEET_).rect(x+w//3+2, 600, w//4-4, 5, 'dark-glass').rect(x+w//3+w//8, 586, 1, 12, 'steel-pipe'); D.rect(x+w//3+w//8-1, 584, 3, 3, AM)
    SHEET_ = 'steel-plate@steel-matte'; moored(1236, 62, 'painted-steel'); moored(1400, 50, OXIDE); moored(1590, 70, 'verdigris-copper')
    for x in range(1190, 1690, 88): D.rect(x, 594, 4, 30, 'oak-timber').rect(x-1, 592, 6, 3, BONE).rect(x, 612, 4, 12, MOSS)                                       # mooring posts, green to the tide line
    for x in range(400, 800, 78): D.rect(x-1, 512, 16, 10, MOSS)
    [D.rect(x, 596, 20, 3, CY) for x in range(420, 780, 120)]; [D.rect(x, int(bed[x])-4, 18, 3, (CY, 'branchite')[x % 2]) for x in range(1201, 1680, 95)]                    # lamps on the bed
    B.rect(1726, 454, 298, 220, 'slate').rect(1726, 454, 298, 5, DRESS).rect(1726, 640, 298, 30, 'mossy-cobblestone'); [B.rect(x, 540, 34, 60, DEEP).rect(x+4, 546, 26, 3, AM) for x in range(1750, 2000, 62)]
    # sodium hopper drops behind you
    gauge(P, 1226, 446, 581); wire(P, (1226, 446), (1172, 446), (1172, 500), (1168, 500))
    P.rect(1130, 454, 4, 34, OXIDE).rect(1164, 454, 4, 34, OXIDE).rect(1134, 484, 30, 2, 'fusible-plate').rect(1134, 460, 30, 24, 'sodium').rect(1134, 486, 30, 1, 'quick-match').rect(1164, 486, 4, 1, 'quick-match').rect(1168, 486, 1, 13, 'quick-match').rect(1168, 499, 1, 1, 'glow-plug').rect(1168, 500, 1, 1, SYN); sign(D, 1112, 506, 'NA+', LR if False else MG, 2)
    # barricade of thatch and board hung across the canal; the plate lights it
    P.rect(1452, 454, 60, 6, SOOT).rect(1476, 460, 10, 128, 'thatch').rect(1474, 500, 14, 4, 'oak-timber').rect(1474, 540, 14, 4, 'oak-timber').rect(1474, 576, 14, 4, 'oak-timber')
    gauge(P, 1372, 446, 581); wire(P, (1372, 446), (1450, 446), (1450, 500), (1470, 500)); P.rect(1471, 500, 1, 1, 'glow-plug'); P.rect(1471, 548, 1, 1, 'glow-plug'); wire(P, (1450, 500), (1450, 548), (1470, 548)); wire(P, (1450, 548), (1450, 582), (1470, 582)); P.rect(1471, 582, 1, 1, 'glow-plug'); sign(D, 1380, 470, 'CLOSED', MG, 2)
    # ---- 5 THE SEA WALL and harbour
    P.rect(1690, 392, 30, 120, SOOT).rect(1684, 392, 42, 8, PALE).rect(1684, 504, 42, 8, BAND).rect(1700, 512, 5, 160, 'shatter-panel').rect(1694, 660, 22, 30, BOARD); D.rect(1692, 512, 4, 150, 'steel-plate').rect(1709, 512, 4, 150, 'steel-plate')
    gauge(P, 1640, 446, 581); wire(P, (1640, 446), (1702, 446), (1702, 500)); P.rect(1699, 500, 1, 31, SYN); wire(P, (1702, 500), (1699, 500)); P.rect(1699, 530, 1, 1, 'glow-plug')
    slab(P, 1726, 440, 300, 14); rail(D, 1726, 440, 300); room(B, D, 1726, 338, 298, 102, 'store', 20); slab(D, 1720, 328, 304, 10); room(B, D, 1726, 240, 200, 88, 'control', 21); slab(D, 1720, 230, 212, 10); rail(D, 1720, 328, 304); rail(D, 1720, 230, 212); spine(B, 1930, 140, 40, 188); column(P, 2004, 454, 206, 14); slab(P, 1940, 588, 84, 12); rail(D, 1940, 588, 84); ladder(D, 1950, 454, 134); [crate(D, 1960+k*22, 588, 20, 16) for k in range(2)]
    [cable(D, x, 454, x+60, 454, 18) for x in range(1740, 1960, 60)]; [lampstrip(D, x, 456, 30, AM) for x in range(1744, 1980, 62)]
    P.rect(1734, 516, 226, 3, MATTE); y = neon(P, 1740, 494, 'SAFE HARBOUR', LG, 3); gauge(P, 1972, 446, 581); wire(P, (1972, 446), (1734, 446), (1734, y), (1739, y)); wire(P, (1734, 480), (1920, 480))
    for x in (1790, 1850, 1910): P.rect(x-7, 470, 15, 3, MATTE).rect(x-7, 462, 2, 8, MATTE).rect(x+6, 462, 2, 8, MATTE).rect(x-4, 465, 9, 5, 'gunpowder').rect(x, 479, 1, 1, SYN).rect(x, 473, 1, 6, SYN).rect(x, 470, 1, 3, 'glow-plug')
    # ---- actors, course, air
    m.actor('pixelboat_rescue', 150, 511); m.actor('pixelboat_tug', 1990-150, 500) if False else None
    m.step('Leave Drydock 7', 370, 470, 60, 60, 'Pass under the striped gauge. It opens the dock.'); m.step('Light the market', 560, 470, 60, 60, 'The next gauge lights the quay.'); m.step('Ride the lock', 1120, 540, 80, 90, 'Full ahead. The gate opens as you reach it.')
    m.step('Outrun the sodium', 1290, 560, 60, 60, 'That hopper is for you. Keep moving.'); m.step('Burn the barricade', 1530, 560, 60, 60, 'Pass the gauge, then hold off while it burns.'); m.step('Break the sea wall', 1740, 560, 60, 110, 'One spark and the glass lets go.'); m.step('Safe harbour', 1940, 560, 56, 100, 'Home. Look up.')
    m.fx('rain', 'F', 0, 90, 2048, 460, (.5, .75, .95, .5), 90, 60., .5, (.12, 1.)); m.fx('haze', 'B', 0, 430, 860, 100, (.3, .85, .9, .3), 12, 6., .35, (1., 0.)); m.fx('haze', 'B', 1100, 500, 600, 110, (.85, .3, .8, .3), 12, 7., .35, (-1., 0.)); m.fx('steam', 'D', 876, 470, 220, 120, (.8, .95, 1., .5), 30, 16., .5, (0., -1.)); m.fx('light_shaft', 'F', 860, 90, 260, 500, (.4, .8, 1., .4), 4, 3., .5, (0., 1.))
    m.view = [20, 350, 480, 270]; return m
DRIVE = [dict(keys=['W'], until='x>330', max=700, shot='d1'), dict(keys=['W'], until='x>560', max=900, shot='d2'), dict(keys=['W'], until='x>860', max=900, shot='d3'), dict(keys=['W'], until='x>1130', max=600, shot='d4'),
         dict(keys=['W'], until='x>1300', max=600, shot='d5'), dict(keys=['W'], until='x>1560', max=1800, shot='d6'), dict(keys=['W'], until='x>1760', max=1200, shot='d7'), dict(keys=['W'], until='step>=7', max=900), dict(keys=[], max=300, shot='d8')]
_look = lambda name, view, t=700: [dict(keys=[], max=t, shot=name, view=view)]
LEGS = dict(gate=((250, 511), _look('b1', [200, 380, 480, 270], 500)), quay=((459, 511), _look('b2', [360, 300, 480, 270])), lock=((780, 511), _look('b3', [700, 400, 480, 270], 420)), sodium=((1226, 606), _look('b4', [1020, 420, 480, 270], 420)), barrier=((1372, 606), _look('b5', [1240, 420, 480, 270], 900)), wall=((1640, 606), _look('b6', [1520, 420, 480, 270], 420)))
if __name__ == '__main__':
    m = draw(); preview(m, sys.argv[1]); print(write(m, REPO/'godot/data/exemplar_maps'))
