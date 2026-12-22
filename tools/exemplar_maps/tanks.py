"""SLAGLINE: three decks of dead motorway, live foundry and hive drain. Right, then left, then right.
glass checkpoint > cast road > burning barricade // quenched lava > acid door > shutter lock // silk curtains > flood gate > extraction"""
from art import *
L1, L2, L3, RX, LX = 300, 580, 850, 1500, 500
def gantry(m, x0, x1, deck, h=92, name=''):
    y = deck-h; m.D.rect(x0+4, y, 7, h, OXIDE).rect(x1-11, y, 7, h, OXIDE); [m.D.line([(x0+8, y+k), (x0+8+18, y+k-18)], OXIDE, 2) for k in (24,)]
    m.P.rect(x0, y, x1-x0, 10, MATTE).rect(x0, y, x1-x0, 2, EDGE); [m.D.line([(x, y+10), (x+10, y)], EDGE, 1) for x in range(x0+4, x1-10, 14)]
    return y+5
def deck(P, x, y, w, t=16): slab(P, x, y, w, t, seam=64); [P.rect(k, y+t, 30, 4, MATTE) for k in range(x+20, x+w-30, 128)]; return P
def wreck(d, x, y, seed):
    r = rng(seed); c = ('painted-steel', 'rusted-steel', OXIDE, BONE)[seed % 4]; d.poly([(x, y-5), (x+3, y-13), (x+14, y-15), (x+21, y-24), (x+44, y-24), (x+53, y-14), (x+66, y-12), (x+68, y-5)], c).poly([(x+24, y-22), (x+31, y-22), (x+31, y-15), (x+19, y-15)], 'dark-glass').poly([(x+34, y-22), (x+43, y-22), (x+49, y-15), (x+34, y-15)], 'dark-glass')
    for k in (14, 53): d.ell(x+k, y-5, 6, 6, 'tar-block').ell(x+k, y-5, 2, 2, 'steel-plate')
    return d.rect(x+66, y-11, 2, 3, AM if seed % 3 else 'wrought-iron')
def drop(P, x0, x1, y, d, top):
    """a glass landing that lets go: d=1 when the wall is on the right. The gauge fires a plug at its edge"""
    g = x1-40 if d > 0 else x0+40; P.rect(x0, y, x1-x0, 3, 'shatter-panel'); w = x1-3 if d > 0 else x0+2
    P.rect(x0 if d < 0 else x1-60, top, 60, 8, MATTE); gauge(P, g, top+8, y-34); wire(P, (g, top+7), (g, top+4), (w, top+4), (w, y+1)); P.rect(w, y+2, 1, 1, 'glow-plug')
def draw():
    m = Map('slagline', 'Slagline', 2048, 1024); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. D drives right, A left, hold S to brake. Three decks: right, left, right.'; m.fog, m.par = .32, .3
    # ---- vista: burning skyline over the motorway, rock below
    F.rect(0, 0, 2048, 1024, DEEP); F.rect(0, 0, 2048, 330, 'synaptech')
    for k, t in enumerate(('memory-mesh', 'broad-oak', 'giant-redwood', 'shelf-fungus')): F.rect(0, 150+k*38, 2048, 180, t)
    F.ell(1360, 250, 90, 90, 'wax-block'); skyline(F, 330, 31, 60, 170, 'broad-oak', lit=.03, neon=False); skyline(F, 340, 32, 70, 230, 'fire-char', lit=.07); skyline(F, 350, 33, 40, 150, SOOT, lit=.14)
    P.rect(0, 0, 14, 1024, DEEP).rect(2034, 0, 14, 1024, DEEP).rect(0, 990, 2048, 34, DEEP)
    # ================= DECK 1
    deck(P, 14, L1, 746); deck(P, 850, L1, RX-850); P.rect(752, L1+16, 106, 8, BOARD).rect(752, L1, 8, 24, BOARD).rect(850, L1, 8, 24, BOARD)
    [column(D, x, L1+16, 154, 22, BOARD) for x in range(70, RX, 190)]; rail(D, 14, L1, 740, 'steel-plate'); rail(D, 858, L1, RX-870, 'steel-plate')
    for k, x in enumerate((150, 540, 640, 960, 1080, 1420)): wreck(D, x, L1, k+3)
    for x in range(100, RX, 210): D.rect(x, L1-70, 3, 70, 'steel-pipe').rect(x, L1-72, 26, 3, 'steel-pipe').rect(x+18, L1-69, 10, 3, AM)
    for x, t, c, k in ((40, 'E-9 SLAGLINE', CY, 2), (1110, 'TOLL', AM, 3), (1400, 'EXIT 9 LEVEL -1', MG, 2)): sign(D, x, L1-112, t, c, k); D.rect(x+20, L1-90, 4, 90, 'steel-pipe')
    B.rect(560, 90, 150, 210, SOOT); window_grid(B, 566, 96, 138, 200, 4, p=.4); sign(B, 580, 110, 'KAIDA', MG, 4); B.rect(1240, 60, 130, 240, SOOT); window_grid(B, 1246, 66, 118, 230, 6, lit=(AM, 'wax-block'), p=.35); sign(B, 1256, 84, 'ORE+', CY, 4); B.rect(1540, 110, 180, 190, MATTE); window_grid(B, 1546, 116, 168, 180, 7, p=.3)
    # glass checkpoint: crack it, the pieces fall through a sieve in the road
    y = gantry(m, 230, 480, L1); gauge(P, 270, y+5, L1-34); P.rect(440, L1-82, 5, 82, 'shatter-panel'); wire(P, (270, y+4), (270, y), (438, y), (438, y+12)); P.rect(439, y+12, 1, 1, 'glow-plug'); P.rect(424, L1, 40, 4, 'powder-sieve').rect(424, L1+4, 40, 12, 'powder-sieve'); sign(D, 330, L1-78, 'CHECKPOINT', LR if False else MG, 1); lamp(P, 300, y+8, LR, top=True); wire(P, (304, y+6), (304, y))
    P.rect(424, L1+150, 40, 0+1, SOOT)
    # cast road: a hopper of fusible plate melts into the gap and sets
    y = gantry(m, 600, 880, L1, 100); gauge(P, 640, y+5, L1-34); P.rect(756, y+10, 4, 18, OXIDE).rect(850, y+10, 4, 18, OXIDE).rect(760, y+8, 90, 15, 'fusible-plate').rect(760, y+23, 90, 1, 'quick-match').rect(755, y+23, 5, 1, 'quick-match'); wire(P, (640, y+4), (640, y), (754, y), (754, y+22)); P.rect(754, y+23, 1, 1, 'glow-plug'); sign(D, 660, y+22, 'CASTING', AM, 1); D.rect(760, L1-6, 90, 2, HAZ)
    # barricade
    y = gantry(m, 1160, 1420, L1); gauge(P, 1200, y+5, L1-34); [P.rect(1360+k*12, L1-60+6*k, 5, 60-6*k, 'thatch') for k in range(3)]; P.rect(1356, L1-44, 34, 4, 'pine-planks').rect(1356, L1-20, 34, 4, 'pine-planks'); wire(P, (1200, y+4), (1200, y), (1352, y), (1352, y+11)); P.rect(1352, y+12, 1, 1, 'glow-plug').rect(1352, y+13, 1, L1-y-18, 'quick-match'); [P.rect(1353, q, 7, 1, 'quick-match') for q in (L1-52, L1-32, L1-10)]
    # ramps down on the right
    ramp(P, RX, L1, 1900, L1+96, 16, ease=110); drop(P, 1900, 2034, L1+96, 1, L1+30); spine(B, 1990, 40, 34, 430); sign(D, 1680, L1-50, 'FOUNDRY', AM, 4); D.rect(1700, L1-14, 4, 60, 'steel-pipe').rect(1830, L1-14, 4, 90, 'steel-pipe')
    # ================= DECK 2: foundry, right to left
    top = 456+rough(1700, 40, 10); P.rect(LX, L2, RX-LX, 16, SOOT).rect(LX, L2, RX-LX, 4, PALE); P.rect(14, 452, RX-14, 14, SOOT).rect(14, 464, RX-14, 3, OXIDE)
    B.rect(14, 316, RX-14, 136, KILN); [room(B, D, x, 330, w, 122, k, x) for x, w, k in ((30, 190, 'store'), (240, 200, 'control'), (470, 230, 'lab'), (730, 190, 'doors'), (950, 220, 'store'), (1200, 270, 'garden'))]
    B.rect(14, 466, RX-14, 116, KILN); [B.rect(x, 474, 60, 106, SOOT) for x in range(40, RX-60, 96)]; [fan(D, x, 512, 24) for x in (360, 660, 1010, 1440)]; pipe(D, [(320, 484), (1180, 484)], t=9); pipe(D, [(560, 484), (560, 540), (700, 540), (700, 580)], t=8); pipe(D, [(1200, 470), (1200, 500), (RX, 500)], 'steel-pipe', 10, 'aluminium-panel')
    for x in (560, 830, 1150): D.rect(x, 520, 54, 60, 'firebrick').rect(x+5, 528, 44, 44, 'broad-oak').ell(x+27, 556, 18, 14, 'shelf-fungus').ell(x+27, 560, 11, 8, 'wax-block').rect(x-4, 514, 62, 6, 'wrought-iron').rect(x+18, 470, 18, 44, 'wrought-iron')
    for x in range(330, RX-30, 92): lampstrip(D, x, 467, 30, 'wax-block')
    # a shallow run of lava across the road: enough water turns it to stone right through
    P.rect(1234, L2, 110, 30, SOOT).rect(1240, L2+1, 98, 4, 'lava').rect(1240, L2, 98, 1, 0).rect(1240, L2+5, 98, 25, 'firebrick'); gauge(P, 1420, 467, L2-34); P.rect(1234, 474, 5, 34, MATTE).rect(1339, 474, 5, 34, MATTE).rect(1239, 490, 100, 16, 'water').rect(1234, 506, 50, 3, MATTE).rect(1294, 506, 50, 3, MATTE)
    P.rect(1284, 474, 10, 1, 'shutter-cell').rect(1284, 475, 10, 34, 'shutter-slat'); wire(P, (1420, 466), (1420, 460), (1289, 460), (1289, 473)); sign(D, 1374, 520, 'QUENCH', CY, 2); m.fx('steam', 'D', 1234, 480, 110, 100, (1., .8, .6, .5), 14, 16., .4, (0., -1.))
    # speed lock: two gauges feed a pair-cell, so the door only lifts for a tank that is moving
    P.rect(960, 467, 34, 10, BAND).rect(974, 477, 6, 1, 'shutter-cell').rect(974, 478, 6, L2-478, 'shutter-slat').rect(977, 466, 1, 11, SYN); gauge(P, 1110, 467, L2-34); gauge(P, 1050, 467, L2-34)
    P.rect(1056, 456, 40, 10, MATTE).rect(1080, 460, 1, 3, 'pair-cell'); wire(P, (1110, 466), (1110, 461), (1081, 461)); wire(P, (1050, 466), (1050, 461), (1079, 461)); wire(P, (1080, 459), (1080, 454), (977, 454), (977, 466)); sign(D, 1024, 508, 'KEEP MOVING', AM, 1); lamp(P, 1000, 482, LA, top=True); wire(P, (1004, 480), (1004, 454))
    # shutter lock with a green lamp
    P.rect(690, 467, 30, 10, BAND); P.rect(702, 477, 5, 1, 'shutter-cell').rect(702, 478, 5, L2-478, 'shutter-slat').rect(704, 466, 1, 11, SYN); gauge(P, 780, 467, L2-34); wire(P, (780, 466), (780, 460), (704, 460), (704, 466)); lamp(P, 730, 480, LG, top=True); wire(P, (734, 478), (734, 460)); sign(D, 600, 520, 'LEVEL -2', MG, 2)
    # ramps down on the left
    spine(B, 20, 470, 34, 280); sign(D, 74, L2+148, 'D >', AM, 2)
    # ================= DECK 3: the hive under the drain
    P.rect(LX, L3, 2034-LX, 140, DEEP).rect(LX, L3, 2034-LX, 5, DRESS); ceil = 646+rough(2034-LX, 51, 26); [P.rect(LX+i, L2+16, 1, max(1, int(c)-L2-16), DEEP) for i, c in enumerate(ceil) if LX+i < RX]
    ramp(P, 146, L2+176, LX, L3, 160, DRESS, DEEP, ease=110); ramp(P, LX, L2, 146, L2+96, 16, ease=110); drop(P, 14, 146, L2+96, -1, L2+30); P.rect(14, L2+176, 134, 160, DEEP).rect(14, L2+176, 134, 4, PALE); P.rect(14, L3+60, LX, 140, DEEP)
    ramp(P, 1900, L1+176, RX, L2, 90, PALE, DEEP, ease=110); P.rect(1900, L1+176, 134, 200, DEEP).rect(1900, L1+176, 134, 4, PALE); sign(D, 1960, L1+148, '< A', AM, 2); P.rect(RX, L2+16, 534, 40, DEEP)
    stalactites(D, 510, 2030, 640, 52, DEEP, long=80, w=20, every=40); B.rect(14, 600, 2020, 260, 'ember-bloom') if False else None
    for k in range(16): x = 540+k*96; web(D, x, 650, x+rng(k).integers(-60, 90), L3, k, n=2, t=6)
    F.rect(0, 640, 2048, 240, 'shore-creeper') if False else F.rect(0, 590, 2048, 300, 'rich-loam'); [F.ell(x, 780+(x*7) % 50, 170, 90, 'swollen-clay').ell(x+20, 800+(x*7) % 50, 110, 56, 'giant-redwood').ell(x+30, 820, 50, 26, 'shelf-fungus') for x in range(160, 2040, 370)]; web(F, 100, 590, 600, 880, 77, 'swollen-clay', 6, 9, 'giant-redwood'); web(F, 1100, 590, 1700, 880, 78, 'swollen-clay', 7, 9, 'giant-redwood'); F.over(660+rough(2048, 55, 60), 'fire-char') if False else None
    for x, n, s in ((560, 1, 30), (700, 5, 26), (1010, 2, 40), (1230, 4, 24), (1700, 5, 32), (1890, 2, 46)): eggs(D, x, L3, n, x, s)
    for k in range(12): r = rng(k+70); eggs(D, int(r.integers(360, 2000)), int(r.integers(690, 740)), 1, k, 22)
    skull(D, 1590, L3-20, 210); ribs(D, 1610, L3, 9, 120); vines(D, 520, 2020, 655, 61, ('scar-tissue', 'ember-bloom', 'tower-fungus') if False else ('ember-bloom', 'inhibitor-cell', 'tower-fungus'), 90, 20)
    # silk curtains, burnt by a pulse
    for k, x in enumerate((620, 640, 660)): P.rect(x, 690, 2, L3-690, 'silk')
    P.rect(520, 676, 170, 14, DEEP).rect(520, 688, 170, 3, OXIDE); P.rect(520, 640, 170, 40, DEEP); gauge(P, 540, 691, L3-34); wire(P, (540, 690), (540, 684), (617, 684), (617, 700)); P.rect(618, 700, 1, 1, 'glow-plug').rect(619, 700, 1, 1, 'quick-match'); [P.rect(x+2, 700, 18, 1, 'quick-match') for x in (620, 640)]
    for x in range(560, 700, 24): P.rect(x, L3-1, 1, 1, 'ember-bloom')
    # flood gate: a cistern lets go behind and under you
    P.rect(1040, 600, 260, 74, DEEP).rect(1040, 674, 260, 4, BOARD); P.rect(1046, 676, 6, 60, BOARD).rect(1288, 676, 6, 60, BOARD).rect(1052, 730, 100, 6, BOARD).rect(1172, 730, 116, 6, BOARD).rect(1052, 684, 236, 46, 'water'); P.rect(1152, 684, 20, 0+1, 'shutter-cell').rect(1152, 685, 20, 51, 'shutter-slat').rect(1162, 674, 1, 10, SYN); P.rect(1300, 640, 48, 37, DEEP); gauge(P, 1330, 677, L3-34); wire(P, (1330, 676), (1330, 660), (1162, 660), (1162, 683)); [P.rect(1320+k*3, L3, 1, 14, 'powder-sieve') for k in range(0)]
    # extraction
    P.rect(1820, 640, 200, 40, DEEP).rect(1820, 678, 200, 4, BAND); P.rect(1838, 721, 190, 3, MATTE); y = neon(P, 1844, 700, 'EXTRACTION', LA, 3); gauge(P, 1826, 682, L3-34); wire(P, (1826, 681), (1826, 670), (1838, 670), (1838, y), (1843, y)); [door(D, x, L3, 40, 60, haz=True) for x in (1950, 1995)]
    m.actor('pixeltank_scout_virtual', 90, L1-20); m.actor('pixeltank_amphibian_virtual', 1960, L3-22) if False else None
    m.step('Break the checkpoint', 500, L1-60, 60, 60, 'Roll under the gauge. The glass goes.'); m.step('Cross the cast road', 880, L1-60, 60, 60, 'Wait for the plate to pour and set, then cross.'); m.step('Burn through', 1450, L1-60, 60, 60, 'Trip the gauge, back off, let it burn.'); m.step('Drop to the foundry', 1910, L1+148, 120, 28, 'Stop on the glass. It lets go. Then left with A.')
    m.step('Quench the spill', 1160, L2-60, 60, 60, 'Let the water turn the lava to stone, then cross.'); m.step('Beat the speed lock', 880, L2-60, 60, 60, 'Two gauges, one door. It opens only if you keep moving.'); m.step('Open the lock', 620, L2-60, 60, 60, 'The shutter lifts for you.'); m.step('Down to the drain', 20, L2+148, 120, 28, 'Stop on the glass again, then right with D.')
    m.step('Burn the silk', 720, L3-60, 60, 60, 'One pulse and the curtains are gone.'); m.step('Outrun the cistern', 1380, L3-60, 60, 60, 'It empties behind you.'); m.step('Extraction', 1900, L3-60, 60, 60, 'Out.')
    m.fx('rain', 'F', 0, 0, 2048, 330, (.6, .7, .9, .5), 90, 60., .5, (.2, 1.)); m.fx('haze', 'B', 300, 470, 1400, 110, (1., .5, .2, .3), 14, 6., .35, (1., 0.)); m.fx('haze', 'B', 330, 700, 1700, 140, (.9, .3, .4, .3), 14, 5., .35, (-1., 0.)); m.fx('machinery', 'B', 400, 470, 900, 100, (1., .7, .3, .5), 14, 10., .4, (0., 1.)); m.fx('beacon', 'D', 230, 200, 1200, 20, (1., .3, .2, .8), 6, 2., .6, (0., 1.))
    m.view = [14, 90, 480, 270]; return m
A = [dict(keys=['D'], until='x>300', max=500), dict(keys=[], max=200, shot='t1'), dict(keys=['D'], until='x>650', max=900), dict(keys=['S'], max=700, shot='t2'), dict(keys=['D'], until='x>1215', max=1200), dict(keys=['S'], max=900, shot='t3')]
B_ = [dict(keys=['D'], until='x>1985', max=1500), dict(keys=['S'], max=360, shot='t4'), dict(keys=['A'], until='x<1405', max=1200), dict(keys=['S'], max=700, shot='t5'), dict(keys=['A'], until='x<950', max=1500, shot='t6'), dict(keys=['A'], until='x<760', max=600, shot='t7')]
C_ = [dict(keys=['A'], until='x<56', max=1500), dict(keys=['S'], max=360, shot='t75'), dict(keys=['D'], until='x>560', max=1200), dict(keys=['S'], max=150, shot='t8'), dict(keys=['D'], until='x>1400', max=1500, shot='t9'), dict(keys=['D'], until='x>1960', max=1200), dict(keys=['S'], max=300, shot='t10')]
DRIVE = A+B_+C_
LEGS = dict(e=((1440, L2-24), [dict(keys=['A'], until='x<1405', max=300), dict(keys=['S'], max=700, shot='t5'), dict(keys=['A'], until='x<950', max=1200, shot='t6'), dict(keys=['A'], until='x<720', max=600, shot='t7')]), d=((420, L3-60), [dict(keys=['D'], until='x>565', max=600), dict(keys=['S'], max=200, shot='t8'), dict(keys=['D'], until='x>1400', max=1500, shot='t9'), dict(keys=['D'], until='x>1960', max=1200), dict(keys=['S'], max=300, shot='t10')]), a=((90, 280), A+[dict(keys=['D'], until='x>1500', max=900)]), b=((1450, 280), B_), c=((860, L2-20), C_))
