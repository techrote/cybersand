"""STACK NINE: seven galleries, one above the other, joined by shafts. Up and out.
sump gate > silk veil > sand curtains > glass over lava > burning garden and its sprinklers > data hall > skylight > rooftops"""
from art import *
W, H = 1280, 2048; X0, X1 = 40, 1240
LV = [1930, 1690, 1450, 1210, 970, 730]                         # gallery floors, bottom up; each is about 150 high
def draw():
    m = Map('stack', 'Stack Nine', W, H); P, D, B, F = m.P, m.D, m.B, m.F; m.about = 'P to play. W thrust, A and D lean, Shift brace. Follow the striped sensors upward.'; m.fog, m.par = .3, .35
    # ---- vista: open sky on top, the hollow core of the tower below
    F.rect(0, 0, W, H, DEEP); F.rect(0, 0, W, 600, SYN); [F.rect(0, 190+k*60, W, 200, t) for k, t in enumerate(('memory-mesh', 'lattice-tree', 'myco-network'))]; F.ell(300, 210, 120, 120, 'puffball-colony').ell(262, 190, 100, 100, SYN)
    skyline(F, 560, 91, 160, 420, 'memory-mesh', lit=.03, wmin=50, wmax=110, neon=False); skyline(F, 580, 92, 100, 330, 'fire-char', lit=.1); skyline(F, 600, 93, 60, 220, SOOT, lit=.16)
    P.rect(0, 560, W, H-560, DEEP); r = rng(4)
    for y in range(600, H, 60):                                     # the rock is a building: floors, cables and rooms you never enter
        for x in range(0, W, 90):
            if r.random() < .3: P.rect(x+10, y+10, 60, 34, KILN if r.random() < .5 else SOOT)
    def hall(k, back, panel, x0=X0, x1=X1, h=150):
        y = LV[k]; P.rect(x0, y-h, x1-x0, h, 0); B.rect(x0, y-h, x1-x0, h, back); [B.rect(x+6, y-h+10, 70, h-20, panel) for x in range(x0, x1-60, 88)]
        P.rect(x0, y, x1-x0, 10, SOOT).rect(x0, y, x1-x0, 4, PALE).rect(x0, y-h-6, x1-x0, 6, SOOT); return y
    def shaft(x0, x1, y0, y1, back=MATTE):
        P.rect(x0, y0, x1-x0, y1-y0, 0); B.rect(x0, y0, x1-x0, y1-y0, back); [B.rect(x0+6, y, x1-x0-12, 3, 'steel-grating') for y in range(y0+8, y1, 26)]; [D.rect(x, y0, 4, y1-y0, 'steel-pipe') for x in (x0+4, x1-8)]
    for k in range(6): hall(k, (KILN, SOOT, 'ember-bloom', KILN, MATTE, SOOT)[k], (SOOT, KILN, 'swollen-clay', SOOT, SOOT, 'signal-lamp')[k])
    shaft(1130, X1, LV[1]-150, LV[0]-140); shaft(X0, 150, LV[2]-150, LV[1]-140); shaft(1130, X1, LV[3]-150, LV[2]-140); shaft(X0, 150, LV[4]-150, LV[3]-140); shaft(1130, X1, LV[5]-150, LV[4]-140); shaft(X0, 170, 540, LV[5]-140)
    def duct(x, y, w=70, h=52, top=150):
        """a low throat: the lane narrows to h so its sensor cannot miss"""
        P.rect(x, y-top, w, top-h, SOOT).rect(x, y-h-6, w, 6, HAZ); gauge_x = x+w//2; P.rect(gauge_x, y-h-1, 1, 1, 'load-cell').rect(gauge_x, y-h-top//3, 1, top//3-1, SYN); return gauge_x, y-h-top//3
    # ================= 0 SUMP: launch pad over black water, right
    y = LV[0]; P.rect(260, y-4, 330, 44, BOARD).rect(268, y-4, 314, 34, 'water'); room(B, D, X0, y-150, 200, 150, 'doors', 1, wall=KILN, panel=SOOT); sign(D, 60, y-120, 'STACK 9', CY, 4); D.rect(70, y-3, 90, 3, HAZ); pipe(D, [(280, y-150), (280, y-60), (560, y-60), (560, y-150)], t=10); fan(D, 420, y-104, 28); [crate(D, 190+k*24, y, 22, 16+k*2) for k in range(3)]; vat(D, 640, y, 60, 110, 2); [lampstrip(D, x, y-149, 40) for x in range(120, 1100, 130)]
    x, t = duct(740, y); P.rect(984, y-150, 30, 76, SOOT).rect(980, y-74, 38, 8, BAND).rect(996, y-66, 6, 1, 'shutter-cell').rect(996, y-65, 6, 65, 'shutter-slat').rect(998, y-153, 1, 87, SYN); wire(P, (x, t), (x, y-153), (998, y-153)); lamp(P, 940, y-140, LG, top=True); wire(P, (944, y-142), (944, y-153)); vines(D, 1020, 1120, y-150, 7, long=60)
    # ================= 1 DRAIN: silk veils, left
    y = LV[1]; [web(D, q, y-150, q+rng(q).integers(-50, 50), y, q, n=2, t=5) for q in range(220, 1100, 130)]; [eggs(D, q, y, 3, q, 22) for q in (240, 520, 900)]; [lampstrip(D, x, y-149, 40, 'wax-block') for x in range(200, 1100, 180)]
    x, t = duct(960, y)
    for k in range(4): P.rect(780-k*40, y-150, 2, 150, 'silk')
    wire(P, (x, t), (x, y-153), (790, y-153), (790, y-141)); P.rect(790, y-140, 1, 1, 'glow-plug').rect(782, y-139, 8, 1, 'quick-match'); [P.rect(742-k*40, y-139, 38, 1, 'quick-match') for k in range(3)]; [P.rect(q, y-1, 1, 1, 'ember-bloom') for q in range(640, 800, 30)]
    # ================= 2 HIVE: hoppers pour across the lane, right
    y = LV[2]; F.rect(0, y-150, W, 150, 'rich-loam'); [web(D, q, y-150, q+rng(q).integers(-80, 80), y, q+9, n=2, t=8) for q in range(180, 1120, 110)]; [eggs(D, q, y, 4, q+5, 34) for q in (200, 480, 760, 1000)]; skull(D, 960, y-16, 200); vines(D, 160, 1120, y-150, 12, ('ember-bloom', 'inhibitor-cell', 'tower-fungus'), 80, 18)
    x, t = duct(220, y); wire(P, (x, t), (x, y-206), (800, y-206))
    for k, q in enumerate((420, 640, 860)):
        P.rect(q-40, y-200, 80, 50, SOOT).rect(q-34, y-196, 68, 40, 'sand').rect(q-34, y-156, 68, 6, SOOT).rect(q-5, y-196, 10, 1, 'shutter-cell').rect(q-5, y-195, 10, 45, 'shutter-slat').rect(q, y-206, 1, 10, SYN)
        if k: P.rect(q-90, y-206, 4, 1, 'delay-cell')
    wire(P, (800, y-206), (860, y-206))
    # ================= 3 FURNACE: a glass wall over lava, left
    y = LV[3]; P.rect(240, y-2, 820, 28, SOOT).rect(250, y-2, 800, 18, 'lava').rect(250, y-2, 800, 6, 0); [D.rect(q, y-120, 70, 60, 'firebrick').rect(q+6, y-112, 58, 44, 'broad-oak').ell(q+35, y-82, 24, 16, 'shelf-fungus').ell(q+35, y-78, 14, 9, 'wax-block') for q in (300, 620, 900)]; pipe(D, [(200, y-136), (1100, y-136)], t=10); m.fx('haze', 'B', 240, y-120, 820, 110, (1., .45, .15, .4), 16, 9., .5, (0., -1.)); m.fx('machinery', 'B', 260, y-140, 780, 130, (1., .7, .3, .6), 18, 14., .5, (0., -1.))
    x, t = duct(1062, y); P.rect(560, y-150, 6, 154, 'shatter-panel').rect(554, y-150, 18, 6, HAZ); wire(P, (x, t), (x, y-153), (574, y-153), (574, y-143)); P.rect(568, y-142, 6, 1, 0).rect(574, y-142, 1, 1, 'glow-plug').rect(567, y-142, 7, 1, 'quick-match'); P.rect(566, y-142, 1, 1, 0)
    P.rect(330, y-196, 110, 40, SOOT).rect(336, y-192, 98, 30, 'water').rect(336, y-162, 98, 6, SOOT).rect(380, y-192, 10, 1, 'shutter-cell').rect(380, y-191, 10, 41, 'shutter-slat'); wire(P, (574, y-153), (500, y-153), (500, y-194), (385, y-194), (385, y-193))
    # ================= 4 GARDEN: it is burning; the roof tanks answer, right
    y = LV[4]; room(B, D, 160, y-150, 960, 150, 'garden', 31, wall=SOOT, panel=MATTE); P.rect(150, y-4, 980, 4, 'rich-loam')
    for q in range(400, 1060, 44): P.rect(q, y-5, 1, 1, ('ember-bloom', 'bloom-climber', 'ember-bloom')[(q//44) % 3])
    P.rect(150, y-4, 980, 1, MOSS)
    x, t = duct(170, y); P.rect(420, y-60, 610, 3, 'oak-timber').rect(420, y-66, 610, 6, 'thatch'); [P.rect(q, y-57, 4, 53, SILVER) for q in range(430, 1040, 115)]; wire(P, (x, t), (x, y-153), (416, y-153), (416, y-120)); P.rect(416, y-119, 1, 1, 'glow-plug').rect(416, y-118, 1, 52, 'quick-match').rect(417, y-67, 60, 1, 'quick-match')
    for k, q in enumerate((520, 700, 880)):
        P.rect(q-50, y-200, 100, 46, SOOT).rect(q-44, y-196, 88, 36, 'water').rect(q-5, y-196, 10, 1, 'shutter-cell').rect(q-5, y-195, 10, 45, 'shutter-slat').rect(q, y-206, 1, 10, SYN)
    wire(P, (440, y-153), (440, y-206), (880, y-206)); wire(P, (416, y-153), (440, y-153)); [P.rect(q, y-206, 9, 1, 'delay-cell') for q in (450, 600, 780)]
    # ================= 5 DATA HALL: every rack answers, left
    y = LV[5]; [servers(D, q, y, 5, 90) for q in range(200, 1080, 150)]; [screen(D, q+92, y-120, 46, 30, q, CY if q % 2 else MG) for q in range(200, 1000, 150)]; x, t = duct(1062, y); wire(P, (x, t), (x, y-153), (230, y-153)); P.rect(230, y-124, 830, 2, MATTE)
    for k, word in enumerate(('EXIT', 'IS', 'UP')): q = 860-k*230; yy = neon(P, q, y-144, word, (LR, LA, LG)[k], 2); wire(P, (q-4, y-153), (q-4, yy), (q-1, yy)); [lamp(P, q+80+j*16, y-142, LA, 7, 5, top=True) for j in range(4)]; [wire(P, (q+83+j*16, y-144), (q+83+j*16, y-153)) for j in range(4)]
    # skylight: a pulse from the same sensor cracks the roof
    P.rect(X0, 540, 130, 20, 0).rect(X0, 548, 130, 5, 'shatter-panel'); P.rect(230, y-153, 1, 1, SYN); wire(P, (230, y-153), (180, y-153), (180, 556)); P.rect(172, 556, 9, 1, SYN); P.rect(170, 556, 2, 1, SYN).rect(169, 555, 1, 1, 'glow-plug')
    # ================= 6 ROOFTOPS in the rain
    slab(P, 0, 560, X0, 14); slab(P, 170, 552, W-170, 14); wire(P, (180, y-153), (180, 556), (170, 556)); P.rect(169, 555, 1, 1, 'glow-plug')
    for q, w, h, s in ((230, 170, 120, 1), (470, 130, 210, 2), (690, 190, 150, 3)): P.rect(q, 552-h, w, h, SOOT).rect(q-4, 552-h, w+8, 5, PALE); [P.rect(i, j, 6, 8, (PANE, 'neon-amber', PANE, 'neon-cyan', PANE)[(i*3+j) % 5]) for j in range(560-h, 540, 18) for i in range(q+8, q+w-10, 16)]; D.rect(q+w//3, 552-h-50, 3, 50, 'steel-plate').rect(q+w//3-9, 552-h-40, 21, 2, 'steel-plate').rect(q+w//3-1, 552-h-53, 5, 4, 'neon-magenta')
    sign(D, 246, 460, 'HOTEL', MG, 3); sign(D, 484, 370, 'SYN', CY, 5); sign(D, 712, 430, 'RAMEN 24H', AM, 2); [cable(D, a, b, c, d, 26) for a, b, c, d in ((400, 432, 470, 350), (600, 342, 690, 402), (880, 402, 980, 330))]
    P.rect(980, 330, 220, 12, SOOT).rect(980, 330, 220, 4, PALE); [P.rect(q, 342, 10, 210, MATTE) for q in (1000, 1170)]; D.rect(1030, 327, 120, 3, HAZ); plate(P, 1090, 330); P.rect(1090, 332, 1, 6, SYN); wire(P, (1090, 338), (1206, 338), (1206, 250)); P.rect(984, 246, 230, 3, MATTE); yy = neon(P, 990, 224, 'STACK NINE', LG, 3); wire(P, (1206, 250), (1206, yy), (1170, yy)); P.rect(1210, 249, 4, 81, MATTE); D.rect(984, 249, 4, 81, MATTE)
    for q in (1000, 1184): P.rect(q-6, 236-26, 13, 3, MATTE) if False else None
    # ---- actors, course
    m.actor('pxf_wisp', 115, LV[0]-24, assist='attitude'); m.actor('pxf_kestrel', 850, 552-30) if False else None
    S = lambda k, x, label, brief: m.step(label, x-45, LV[k]-140, 90, 136, brief)
    S(0, 1070, 'Lift out of the sump', 'Through the striped throat. The gate opens for you.'); S(1, 560, 'Through the veil', 'The silk burns. Let it clear.'); S(2, 1010, 'Under the hoppers', 'Three loads of sand, one after another. Time them.'); S(3, 300, 'Break the glass', 'Over the lava. The wall cracks from the top.')
    S(4, 1080, 'Cross the garden', 'It is on fire and the roof is about to answer.'); S(5, 300, 'Read the racks', 'Follow the lights left.'); m.step('Out through the roof', 60, 440, 200, 90, 'The skylight is gone. Climb.'); m.step('Land on the pad', 1040, 270, 110, 60, 'Green means home.')
    m.fx('rain', 'F', 0, 0, W, 560, (.6, .75, .95, .5), 90, 62., .55, (.15, 1.)); m.fx('haze', 'B', X0, LV[1]-150, 1200, 150, (.6, .3, .8, .3), 12, 6., .35, (1., 0.)); m.fx('beacon', 'D', 200, 300, 900, 40, (1., .2, .3, .9), 6, 2., .7, (0., 1.)); m.fx('steam', 'D', 260, LV[0]-60, 330, 60, (.7, .9, 1., .5), 16, 12., .4, (0., -1.))
    m.view = [X0-10, LV[0]-200, 480, 270]; return m
FLY = [(115, 1850), (560, 1850), (740, 1902, 20), (840, 1898, 20), (930, 1898, 24), (1010, 1898, 24), (1080, 1880), (1185, 1830), (1185, 1610), (1060, 1650), (995, 1662, 20), (930, 1660, 20)]
A = [dict(fly=FLY, limit=1200, shot='f1'), dict(fly=[(890, 1600, 40)]*1, limit=300), dict(fly=[(700, 1610), (560, 1610), (95, 1610), (95, 1380), (180, 1420), (255, 1422, 20), (320, 1420, 20)], shot='f2')]
C_ = [dict(fly=[(370, 1360), (1010, 1400), (1185, 1380), (1185, 1140), (1140, 1178), (1097, 1182, 20), (1020, 1180, 20)], shot='f3'), dict(fly=[(700, 1130, 40), (300, 1130), (95, 1140), (95, 900), (150, 938), (205, 942, 20), (280, 930, 20)], shot='f4')]
D_ = [dict(fly=[(330, 870), (1080, 870), (1185, 860), (1185, 660), (1140, 698), (1097, 702, 20), (1020, 700, 20)], shot='f5'), dict(fly=[(800, 660), (300, 670), (105, 660), (105, 500), (130, 410), (260, 300), (620, 280), (940, 270), (1090, 286, 18)], shot='f6'), dict(keys=[], max=200, shot='f7')]
DRIVE = A+C_+D_
LEGS = dict(d=((620, 270), [dict(fly=[(620, 280), (940, 280), (1090, 292, 20)], limit=900), dict(keys=[], max=240, shot='f7')]), a=((115, 1900), A), b=((340, 1400), C_), c=((180, 930), [dict(fly=[(330, 870)], limit=600)]+D_))
