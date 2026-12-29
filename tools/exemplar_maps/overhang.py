"""OVERHANG: a city hung between two pylons over a drowned turbine hall. One relay, four machines, one real pump.
Gyrocrate rolls down from the crown > Rescue takes the canal to the power house > its circuit starts the pump, the haul road drains
and its water fills the header tank > Scout drives the road, the full tank opens the freight gate > Wisp climbs home and lights the crown."""
from joins import *
W, H = 1280, 1984; SEA, BED = 1836, 1912; ROAD, DIP = 1640, 40
PH = 890                                                       # the power house eye
UP = 1562                                                     # freight deck
TANK = (906, 1352, 170, 86)                                    # header tank: inside x, y, w, h
def pylon(m, x, w):
    m.P.rect(x, 0, w, H, SOOT).rect(x, 0, 3, H, SHEET).rect(x+w-3, 0, 3, H, SHEET)
    for y in range(30, H, 96): m.P.rect(x, y, w, 6, BOARD).rect(x+w//2-3, y+30, 6, 26, 'wrought-iron').rect(x+w//2-1, y+33, 2, 20, (AM, 'neon-magenta')[(y//96) % 2])
def dusk(f, y0, y1, tones, seed=5, step=(16, 5)):
    """a sky of real materials: each band breaks up into the next instead of ending in a line"""
    r = rng(seed); n = len(tones)-1; a, b = step
    for y in range(y0, y1, b):
        q = (y-y0)/(y1-y0)*n; k = min(int(q), n-1); u = q-k; f.rect(0, y, f.w, b, tones[k] if u < .5 else tones[k+1]); t = u if u < .5 else 1-u
        if t > .16:
            for x in range(0, f.w, a):
                if r.random() < (t-.16)*1.3: f.rect(x, y, a, b, tones[k+1] if u < .5 else tones[k])
    return f
def city(f, base, seed, lo, hi, m, w=(26, 78), lit=.1, glow=('glow-plug', 'brass-panel'), neon=0., edge=None):
    """a far block of towers: stepped tops, masts, a few small windows. The nearer the darker"""
    r = rng(seed); x = -20
    while x < f.w:
        ww = int(r.integers(*w)); h = int(r.integers(lo, hi)); y = base-h; f.rect(x, y, ww, h, m); c = ww
        for _ in range(int(r.integers(0, 4))): d = int(r.integers(3, 9)); c -= 2*d; hh = int(r.integers(8, 26)); y -= hh; c > 6 and f.rect(x+(ww-c)//2, y, c, base-y, m)
        if r.random() < .4: f.rect(x+ww//2, y-int(r.integers(14, 50)), 2, 50, m)
        if edge: f.rect(x, base-h, 1, h, edge)
        for j in range(base-h+8, base, 9):
            for i in range(x+4, x+ww-4, 6):
                if r.random() < lit: f.rect(i, j, 2, 3, glow[int(r.integers(len(glow)))])
        if r.random() < neon: f.rect(x+int(r.integers(4, max(ww-6, 5))), base-h+14, 2, int(r.integers(26, 80)), (MG, CY, AM)[int(r.integers(3))])
        x += ww+int(r.integers(-6, 12))
    return f
def vista(m):
    F = m.F; dusk(F, 0, 1080, ('obsidian', 'coal', 'wet-asphalt', 'wet-asphalt', 'memory-mesh', 'myco-network', 'tower-fungus', 'fan-coral', 'fusible-beads', 'shelf-fungus'))
    F.ell(860, 800, 120, 120, 'shelf-fungus').ell(860, 800, 108, 108, 'silkling'); [F.rect(730, 806+k*17, 260, 3+k*2, ('tower-fungus', 'fan-coral', 'fan-coral', 'fusible-beads', 'fusible-beads', 'shelf-fungus')[k]) for k in range(6)]
    r = rng(3); [F.rect(int(r.integers(W)), int(r.integers(10, 330)), 1, 1, 'aluminium-panel') for _ in range(170)]
    for y, x, w in ((610, 120, 420), (640, 60, 300), (700, 420, 330), (560, 700, 380), (742, 900, 300)): F.rect(x, y, w, 4, 'myco-network').rect(x+40, y+4, w-90, 3, 'memory-mesh')          # long flat clouds
    city(F, 1100, 11, 120, 330, 'myco-network', lit=.0); city(F, 1160, 12, 160, 360, 'memory-mesh', lit=.05); city(F, 1240, 13, 170, 420, 'fire-char', w=(30, 90), lit=.10, neon=.12); city(F, 1330, 14, 160, 330, 'coal', w=(40, 110), lit=.13, neon=.3); F.rect(0, 1320, W, H, 'wet-asphalt')
    [cable(F, x, y, x+q, y+z, 60, 'wrought-iron', 2) for x, y, q, z in ((-20, 250, 700, 90), (500, 330, 820, -90))]
def canal(m):
    """the drowned hall: arches, dead turbines, the power house"""
    P, D, B, F = m.P, m.D, m.B, m.F; P.rect(0, BED, W, H-BED, DEEP).rect(0, BED, W, 4, DRESS); k = P.a == 0; k[:SEA] = False; k[BED:] = False; P.mask(k, 'water')
    B.rect(34, 1700, W-68, BED-1700, 'verdigris-copper'); B.rect(34, 1700, W-68, 212, DRESS)
    for x in range(60, W-120, 168): B.poly([(x, 1912), (x, 1780), (x+20, 1744), (x+58, 1722), (x+96, 1744), (x+116, 1780), (x+116, 1912)], DEEP); B.rect(x+128, 1712, 20, 200, BOARD).rect(x+126, 1706, 24, 7, PALE).rect(x+133, 1740, 10, 3, CY)
    for x, r_ in ((352, 40), (580, 46), (1080, 42)): B.ell(x, 1838, r_+10, r_+10, 'wrought-iron').ell(x, 1838, r_, r_, 'steel-plate').ell(x, 1838, r_-7, r_-7, 'wrought-iron'); [B.line([(x, 1838), (round(x+(r_-9)*np.cos(a)), round(1838+(r_-9)*np.sin(a)))], 'verdigris-copper', 7) for a in np.arange(9)*2*np.pi/9]; B.ell(x, 1838, 9, 9, 'brass-panel')
    # west quay and its steps; the boat waits beside it
    P.rect(34, 1822, 196, BED-1822, SOOT).rect(34, 1822, 196, 3, PALE).rect(222, 1822, 8, 90, BOARD); P.rect(222, 1812, 8, 15, HAZ).rect(228, 1826, 2, 3, AM); bunker(D, 48, 1822, 74, 44, 3, 'DOCK', CY); [crate(D, q, 1822, 20, 14, 'verdigris-copper') for q in (150, 172)]; rail(D, 130, 1822, 90, 'wrought-iron')
    # three low bridges: a boat clears them, a leaping one does not
    for x in (440, 660): P.rect(x, 1776, 62, 16, SOOT).rect(x, 1776, 62, 3, LIP2).rect(x, 1788, 62, 4, HAZ); D.rect(x+6, 1792, 8, 120, BOARD).rect(x+48, 1792, 8, 120, BOARD); D.rect(x+22, 1794, 18, 3, AM); hang(m, (x+10, x+50), 1776, 1696)
    # power house on its island: an eye in the roof sees the hull and the circuit wakes
    a = PH-80; P.rect(a, 1764, 150, 14, SHEET).rect(a, 1764, 150, 3, LIP); D.rect(a+6, 1778, 6, 134, OXIDE).rect(a+138, 1778, 6, 134, OXIDE); eye(P, PH, 1778); B.rect(a-10, 1700, 170, 212, KILN); turbine(D, a+12, 1764, 56, 50, AM); turbine(D, a+90, 1764, 52, 46, AM)
    P.rect(1196, 1822, 50, 90, SOOT).rect(1196, 1822, 50, 3, PALE).rect(1196, 1822, 6, 5, HAZ).rect(1196, 1826, 2, 3, AM)
    # sunk lamps, weed
    [D.rect(x, BED-3, 26, 3, CY) for x in range(260, 1040, 130)]; vines(D, 250, 1030, 1792, 7, ms=('tide-kelp', 'giant-kelp', 'spiral-coral'), long=26, every=60) if False else None
def haul(m):
    """garage, drowned road, one long climb to the freight deck; the crate's second run crosses above"""
    P, D, B = m.P, m.D, m.B; x0, x1 = 206, 642; floor = ROAD+DIP
    B.rect(34, 1540, 1206, 104, SOOT); [B.rect(x, 1550, 44, 84, SHEET) for x in range(44, 1230, 56)]
    P.rect(34, ROAD, x0-34, 16, SOOT).rect(34, ROAD, x0-34, 3, PALE); trough(m, x0, x1, ROAD, DIP, 146); P.rect(x1, ROAD, 22, 16, SOOT).rect(x1, ROAD, 22, 3, PALE); slope(m, 664, ROAD, 944, UP, 16); P.rect(944, UP, 302, 18, SOOT).rect(944, UP, 302, 3, PALE)
    P.rect(452, floor, 44, 2, 'water').rect(452, floor+2, 44, 2, SHEET)                       # the pump's intake, a gutter on the far side
    [hoop(m, x, ROAD+6, 52) for x in range(230, 634, 50)]; hang(m, (232, 332, 532, 632), ROAD+6, 1470); hang(m, (720, 820), 1610, 1330, False)
    # flood door: it holds the near pool back while the pump empties the far one; its interlock lifts it when that sill is dry, and the rest comes through
    P.rect(416, 1590, 16, ROAD+8-1590, SHEET).rect(416, ROAD+1, 16, 5, HAZ).rect(310, 1584, 230, 10, SHEET).rect(310, 1584, 230, 3, LIP2).rect(420, 1604, 8, 8, LR); D.rect(412, ROAD+6, 3, DIP-6, OXIDE).rect(433, ROAD+6, 3, DIP-6, OXIDE); sign(D, 444, 1602, 'FLOOD DOOR', AM, 2); P.rect(423, ROAD+8, 2, 32, CONC)
    # garage
    B.rect(78, 1548, 128, 92, KILN); [door(D, x, ROAD, 26, 34, haz=True) for x in (96, 150)]; P.rect(78, 1536, 130, 12, SOOT).rect(78, 1536, 130, 3, LIP2).rect(192, 1548, 14, 36, SHEET).rect(192, 1580, 14, 5, HAZ); [lampstrip(D, x, 1549, 34, AM) for x in (92, 146)]; sign(D, 100, 1562, 'HAUL', AM, 3); hang(m, (84, 200), 1536, 1480, False)
    # the crate's way down: landing, second run, a shaft beside the garage, a grid that tracks could bridge
    P.rect(690, 1316, 250, 16, SOOT).rect(690, 1316, 250, 3, PALE).rect(934, 1266, 6, 52, SHEET).rect(934, 1266, 6, 5, HAZ); slope(m, 690, 1316, 108, 1482, 14); P.rect(100, 1482, 8, 14, HAZ).rect(100, 1486, 2, 3, AM); hang(m, (300, 480, 660, 822), 1330, 1226, False)
    for x in range(150, 690, 78): y = round(1482-(x-108)*166/582); D.rect(x, y-30, 2, 30, 'wrought-iron').rect(x-4, y-32, 10, 3, AM); D.poly([(x, y+14), (x+16, y+9), (x+12, y+27), (x+4, y+27)], OXIDE)
    P.rect(34, ROAD, 36, 16, 0).rect(70, ROAD, 6, 16, HAZ).rect(70, ROAD+4, 2, 3, CY); lampstrip(D, 42, ROAD+18, 26, CY); P.rect(34, 1716, 120, 12, SOOT).rect(34, 1716, 120, 3, PALE).rect(149, 1716, 5, 12, HAZ).rect(152, 1720, 2, 3, CY); sign(D, 84, 1690, 'DOCK', CY, 1); [D.rect(47, y, 16, 2, CY) for y in range(1506, 1636, 18)]
def tank(m):
    """header tank: what leaves the road arrives here, and its float opens the freight gate"""
    P, D, B = m.P, m.D, m.B; x, y, w, h = TANK; P.rect(x-8, y-10, 8, h+18, 'glass').rect(x+w, y-10, 8, h+18, 'glass').rect(x-10, y+h, w+20, 10, SHEET).rect(x-10, y+h+8, w+20, 3, OXIDE).rect(x-10, y-14, w+20, 5, SHEET); P.rect(x+w//2-4, y-14, 9, 5, 0)
    B.rect(x-30, y-60, w+60, h+110, SHEET); [B.rect(x+k, y, 2, h, 'dark-glass') for k in range(8, w, 20)]; [D.rect(x+w+9, y+k, 5, 1, AM) for k in range(4, h, 8)]; D.rect(x+w+9, y+h-45, 14, 2, LA)
    pipe(D, [(462, 1690), (462, 1728), (878, 1728), (878, y-36), (x+w//2, y-36), (x+w//2, y-14)], 'copper-pipe', 9); hang(m, (x-4, x+w+2), y-10, 1010)
    [D.rect(q, y+h+11, 6, 16, OXIDE) for q in (x, x+w-6)]; sign(D, x+44, y-46, 'HEADER', CY, 2)
    # freight gate
    bulkhead(m, 954, UP, 32, 14, UP-106, m_=SHEET); P.rect(960, UP-32, 2, 32, CONC); sign(D, 896, UP-66, 'GATE', AM, 2); P.rect(958, UP-60, 6, 8, LR)
def freight(m):
    """the market at the top of the road, and the hangar"""
    P, D, B = m.P, m.D, m.B; room(B, D, 970, UP-92, 116, 92, 'market', 9, wall=SOOT, panel='signal-lamp'); P.rect(954, UP-106, 138, 10, SOOT).rect(954, UP-106, 138, 3, LIP2); [lampstrip(D, x, UP-95, 30, MG) for x in (990, 1040)]
    # hangar: an eye in the market roof sees the hull below and lifts the curtain between the pad and the open shaft
    P.rect(1088, 1436, 72, 14, SHEET).rect(1088, 1436, 72, 3, LIP2).rect(1084, 1436, 16, 32, SHEET); B.rect(1092, 1448, 148, 114, SHEET); shutter(P, 1150, 1460, 4, UP-1460); P.rect(1142, 1448, 20, 6, SHEET)
    eye(P, 1030, UP-96); wire(P, (1030, UP-99), (1030, UP-102), (1092, UP-102), (1092, 1443), (1152, 1443), (1152, 1454)); D.rect(1156, 1454, 3, UP-1454, OXIDE)
    D.rect(1102, UP-3, 40, 3, HAZ); sign(D, 1104, 1486, 'WISP', CY, 2); D.rect(1170, UP-3, 60, 3, HAZ)
def works(m):
    """flywheel hall and the two ways into it"""
    P, D, B = m.P, m.D, m.B; B.rect(110, 560, 800, 204, KILN); [B.rect(x, 572, 56, 180, SOOT) for x in range(124, 890, 78)]; P.rect(100, 548, 14, 216, SOOT).rect(906, 440, 14, 324, SOOT).rect(906, 440, 14, 5, HAZ).rect(100, 756, 460, 16, SOOT).rect(100, 756, 460, 3, PALE).rect(622, 756, 298, 16, SOOT).rect(622, 756, 298, 3, PALE)
    P.rect(555, 756, 5, 16, HAZ).rect(622, 756, 5, 16, HAZ).rect(558, 760, 2, 3, AM).rect(622, 760, 2, 3, AM)
    gear(B, 520, 668, 74, RUST); gear(B, 636, 716, 34, 'brass-panel'); gear(B, 402, 724, 30, OXIDE); fan(D, 820, 610, 26); fan(D, 180, 610, 26); bundle(D, 120, 900, 552, 2, 4); [lampstrip(D, x, 570, 40, AM) for x in (240, 440, 700)]
    deck(m, 236, 596, 236, 12); deck(m, 738, 610, 162, 12, ends='left'); hang(m, (250, 460), 596, 548); hang(m, (752, 880), 610, 548); D.rect(560, 772, 62, 3, HAZ); [crate(D, x, 756, 24, 18, 'rusted-steel') for x in (150, 176, 860)]; sign(D, 300, 640, 'WORKS 4', AM, 3); rail(D, 640, 756, 210, 'wrought-iron')
def crown(m):
    P, D, B = m.P, m.D, m.B; cable(D, 20, 40, 640, 40, 34, 'steel-plate', 6); cable(D, 640, 40, 1262, 40, 34, 'steel-plate', 6); [D.rect(x, 78 if 180 < x < 1100 else 60, 2, 120, 'cable-bundle') for x in range(120, 1200, 90)]
    # arrival terrace, mast and its dark sign
    B.rect(462, 214, 270, 142, SOOT); window_grid(B, 474, 226, 246, 118, 8, p=.42); deck(m, 440, 352, 300, 16); hang(m, (452, 728), 352, 84); D.rect(588, 120, 8, 232, OXIDE); [D.line([(588, 340-k), (595, 326-k)], EDGE, 1) for k in range(0, 200, 14)]; [catwalk(m, 560, q, 66) for q in (300, 240)]; bunker(D, 660, 352, 66, 46, 6, 'CROWN', MG); lampstrip(D, 480, 338, 30, AM)
    # west terraces: small drops, one gap over the street
    deck(m, 316, 376, 118, 14); hang(m, (330, 420), 376, 90); deck(m, 120, 384, 158, 14); hang(m, (130, 268), 384, 80); B.rect(116, 290, 170, 96, KILN); window_grid(B, 126, 298, 150, 78, 21, p=.5); sign(D, 150, 330, 'NOODLE', MG, 3); rail(D, 126, 384, 146, 'wrought-iron')
    # the hanging market
    P.rect(34, 452, 396, 16, SOOT).rect(34, 452, 396, 3, PALE).rect(425, 452, 5, 16, HAZ).rect(428, 456, 2, 3, AM); room(B, D, 40, 392, 380, 60, 'market', 14, wall='swollen-clay', panel=SOOT); string(D, 44, 396, 424, 396, 12, (AM, MG, CY), 22); hang(m, (120, 280, 420), 452, 398, False)
    P.rect(404, 508, 180, 16, SOOT).rect(404, 508, 180, 3, PALE).rect(404, 508, 5, 16, HAZ).rect(404, 512, 2, 3, AM); terrace(m, 584, 508, 1, 124, 8); P.rect(703, 500, 5, 14, HAZ).rect(706, 504, 2, 3, AM); hang(m, (416, 560, 690), 508, 372, False)
    B.rect(436, 420, 260, 90, 'swollen-clay'); window_grid(B, 446, 428, 240, 70, 33, p=.35, lit=(MG, AM, 'wax-block')); sign(D, 470, 452, 'ARCADE', CY, 3); [crate(D, x, 508, 18, 13, 'walnut-panel') for x in (430, 450)]
    # home pad: its plate runs power back to the mast, and the dark sign over the crown lights for good
    deck(m, 790, 236, 190, 14, edge=CY); hang(m, (800, 968), 236, 84); D.rect(812, 233, 146, 3, HAZ); sign(D, 860, 262, 'HOME', CY, 2)
    q = neon(P, 500, 128, 'OVERHANG', LA, 4); P.rect(494, 124, 196, 3, OXIDE).rect(494, q+1, 200, 3, OXIDE); [D.rect(x, q+2, 4, 60, OXIDE) for x in (520, 660)]; plate(P, 886, 236); [lamp(P, x, 252, LG, 9, 5, top=True) for x in (800, 836, 930, 962)]; tube(P, (966, 244), (756, 244), (756, q), (692, q)); wire(P, (886, 238), (886, 244)); [wire(P, (x+4, 244), (x+4, 250)) for x in (800, 836, 930, 962)]; wire(P, (694, q), (690, q))
def gallery_(m):
    """open decks under the works, then the long run down"""
    P, D, B = m.P, m.D, m.B; deck(m, 470, 852, 240, 14); hang(m, (484, 698), 852, 772); deck(m, 316, 926, 190, 14); hang(m, (330, 494), 926, 866); deck(m, 130, 1000, 220, 14); hang(m, (144, 336), 1000, 940); P.rect(34, 1076, 190, 14, SOOT).rect(34, 1076, 190, 3, PALE); slope(m, 224, 1076, 690, 1206, 14); P.rect(690, 1206, 30, 14, SOOT).rect(690, 1206, 30, 3, PALE).rect(715, 1206, 5, 14, HAZ).rect(718, 1210, 2, 3, AM)
    for x in range(250, 690, 76): y = round(1076+(x-224)*130/466); D.rect(x, y-30, 2, 30, 'wrought-iron').rect(x-4, y-32, 10, 3, CY); D.poly([(x, y+14), (x+16, y+18), (x+12, y+30), (x+4, y+30)], OXIDE)
    B.rect(120, 880, 250, 122, SHEET); window_grid(B, 130, 890, 230, 100, 41, p=.3); sign(D, 160, 960, 'LINE 7', AM, 2); hang(m, (300, 480, 660), 1190, 1090, False); servers(D, 40, 1076, 4, 40); sign(D, 60, 1016, 'RUN', CY, 3)
def exterior(m):
    """the wind side: hanging flats, balconies, one tight short cut"""
    P, D, B = m.P, m.D, m.B; tower(m, 968, 330, 78, 640, 51); hang(m, (980, 1030), 330, 84, False); tower(m, 1004, 700, 74, 1010, 52, cols=(CY, 'led-white', MG)); hang(m, (1014, 1066), 700, 640, False)
    for x, y, w in ((1186, 1090, 60), (1078, 900, 62), (1176, 720, 70), (1046, 520, 64)): deck(m, x, y, w, 12, edge=MG, ends='left' if x > 1150 else 'right'); rail(D, x+4, y, w-8, 'wrought-iron'); D.rect(x+14, y-20, 14, 20, SHEET).rect(x+16, y-18, 10, 12, AM)
    [string(D, 1046, y, 1244, y-26, 16, (AM, MG), 20) for y in (980, 640, 420)]; deck(m, 1090, 1270, 66, 12, edge=MG, ends='right'); rail(D, 1094, 1270, 58, 'wrought-iron'); sign(D, 1130, 1356, 'CLIMB', CY, 2); billboard(D, 1090, 780, 92, 40, 'SKY', MG, 4, 5); billboard(D, 1130, 560, 100, 36, 'AIR', CY, 4, 6)
def circuit(m):
    """power house eye > rising main > pump lamp. Every step is a cell that can be cut"""
    P = m.P; y = 1700; top = 1622; P.rect(PH-8, top-2, 16, 144, SHEET); P.rect(182, y-1, PH-182, 3, SHEET)
    wire(P, (PH, 1775), (PH, top+8)); wire(P, (PH, y), (184, y)); lamp(P, PH-4, top, LG, 9, 7)
    [lamp(P, x-4, y+2, LG, 9, 5, top=True) for x in range(200, PH-40, 68)]                       # power runs home along the road, lamp by lamp
def draw():
    m = Map('overhang', 'Overhang', W, H); m.about = 'P to play. Roll down with A and D. Four machines, one relay: the Course hands you the next.'; m.fog, m.par = .28, .4; m.lighting = dict(relief=1, light=1.15, shadow=.8, ambient=.5, mirror=.85, foliage=.8, surface=1, lamps=1)
    vista(m); canal(m); haul(m); tank(m); works(m); gallery_(m); crown(m); exterior(m); freight(m); circuit(m); pylon(m, 0, 34); pylon(m, 1246, 34)
    x, y, w, h = TANK; m.equipment = dict(version=1, valves=[[423, ROAD+8, 2, 32], [960, UP-32, 2, 32]], drain=[452, ROAD+DIP, 44, 2, 32], nozzle=[x+w//2, y+3, 90., 1., 8], supply=0, pump=True, pipe_capacity=20000,
        links=[dict(when='lit', at=[PH-4, 1622, 9, 7], do='drain'), dict(when='lit', at=[PH-4, 1622, 9, 7], do='nozzle'), dict(when='dry', at=[430, ROAD+DIP-6, 16, 4], do='valve 0'), dict(when='wet', at=[x+4, y+h-46, 16, 4], do='valve 1')])
    m.actor('gyrocrate', 640, 346); m.actor('pixelboat_rescue', 330, SEA-6); m.actor('pixeltank_scout_virtual', 136, ROAD-13); m.actor('pxf_wisp', 1119, UP-6, assist='attitude')
    S = lambda label, x, y, w, h, brief, actor=1, action='mark', target=0: m.step(label, x, y, w, h, brief, action, actor, target)
    # the first three are bands right across the city: whichever way the crate falls, it passes them, so no line down can strand the Course
    S('Off the terrace', 34, 404, 1212, 50, 'A rolls left. Hold Space to wind up, Shift hops. D back along the street.'); S('Through the works', 34, 690, 1212, 70, 'Either way in. Drop through the lit hatch.'); S('The long run', 34, 1130, 1212, 80, 'Let it roll.'); S('Mind the flood', 34, 1560, 44, 70, 'The haul road is drowned and its door is shut. Down the shaft.')
    S('Take the boat', 156, 1766, 74, 58, 'Along the quay to the water.', 1, 'pilot', 2); S('Wake the power house', PH, 1796, 60, 64, 'W ahead. The eye in the roof is looking for a hull.', 2, 'pilot', 3); S('Drive the drained road', 560, 1590, 90, 60, 'Watch the water fall. The door lifts when its sill is dry.', 3); S('Open the hangar', 1010, UP-48, 44, 46, 'Up the hill. The gate waits for a full header tank.', 3, 'pilot', 4); S('Bring it home', 800, 160, 170, 74, 'Climb the wind side and land on the pad.', 4)
    m.fx('rain', 'F', 0, 0, W, 1000, (.6, .7, .95, .45), 90, 60., .5, (.12, 1.)); m.fx('haze', 'B', 34, 1690, 1200, 160, (.3, .85, .85, .3), 14, 6., .4, (1., 0.)); m.fx('haze', 'B', 110, 640, 800, 120, (1., .6, .3, .3), 12, 6., .35, (-1., 0.)); m.fx('machinery', 'B', 300, 600, 420, 150, (1., .7, .3, .6), 24, 14., .5, (.1, -1.)); m.fx('beacon', 'D', 100, 90, 1100, 40, (1., .25, .3, .9), 6, 2., .6, (0., 1.)); m.fx('steam', 'D', 880, 1100, 220, 60, (.8, .9, 1., .4), 14, 12., .4, (0., -1.))
    m.view = [400, 190, 480, 270]; return m
_k = lambda k, until, t=600, **q: dict(keys=k, until=until, max=t, must=True, **q)
GYRO = [_k(['A'], 'x<240', 900, shot='g1'), _k(['D'], 'x>460', 700, shot='g2'), _k(['D', 'Space'], 'x>640', 900, tap={'Shift': [80, 10]}), _k(['D'], 'x>726', 500, shot='g3'), _k(['A'], 'x<600&y>780', 900, shot='g4'), _k(['A'], 'x<120&y>1050', 900, shot='g5'), _k(['D'], 'y>1290', 1500, shot='g6'), _k(['A'], 'y>1700', 1800, shot='g7'), _k(['D'], 'step>=5', 700, shot='g8')]
BOAT = [_k(['W'], 'step>=6', 1500, actor=2, shot='b1')]
SCOUT = [dict(keys=[], max=120, actor=3, shot='s0'), dict(keys=['D'], until='x>560', max=1500, must=True, shot='s1'), _k(['D'], 'step>=8', 1800, shot='s3')]
WISP = [dict(keys=[], actor=4, max=150, shot='w0'), dict(actor=4, fly=[(1119, 1530), (1206, 1520, 9), (1206, 1400), (1200, 1290), (1200, 1200), (1130, 1130), (1130, 1040), (1190, 980), (1200, 860), (1120, 790), (1120, 640), (1180, 560), (1160, 420), (1100, 260), (1000, 170), (885, 180), (885, 216, 12)], limit=700, strict=True, shot='w1'), dict(keys=[], max=200, shot='w2')]
DRIVE = GYRO+BOAT+SCOUT+WISP
# untouched: nobody wakes the power house, so the road must stay drowned and both doors shut
# the lines nobody planned: off the wrong side of the crown, back off the street, past the gallery
_w = lambda k, until, t=600, **q: dict(keys=k, until=until, max=t, **q)
DOWN = [_w(['A'], 'x<120&y>1050', 900), _w(['D'], 'y>1290', 1500), _w(['A'], 'y>1700', 1800), _w(['D'], 'step>=5', 700, shot='end')]
WRONG = dict(wrongside=(None, [_w(['D'], 'y>590', 500, shot='w1'), _w(['A'], 'y>780', 900, shot='w2')]+DOWN), backoff=(None, GYRO[:2]+[_w(['A'], 'x<400&y>560', 600, shot='w1'), _w(['D'], 'y>780', 700, shot='w2')]+DOWN), overshoot=(None, GYRO[:4]+[_w(['A'], 'x<600&y>780', 900), _w(['D'], 'y>1290', 900, shot='w1'), _w(['A'], 'y>1700', 1800, shot='w2'), _w(['D'], 'step>=5', 700, shot='end')]))
WRONG['wild'] = (None, [_w(['A'], 'x<470', 300), _w(['D', 'Space'], 'x>690', 500), _w(['D', 'Shift'], 'y>560', 400, shot='w1'), _w(['A'], 'y>780', 900, shot='w2')]+DOWN)      # wound up and hopped off the east edge at full tilt
LEGS = dict(WRONG, untouched=((640, 346), [dict(pilot=3, keys=['D'], max=1500, shot='u1')]), gyro=(None, GYRO), road=((640, 346), [dict(pilot=2, keys=['W'], until='x>905', max=400), dict(pilot=3, keys=['D'], until='x>560', max=1500, must=True, shot='s1'), _k(['D'], 'x>1026', 1200, shot='s3'), dict(keys=['S'], max=60), dict(pilot=4, **WISP[0]), *WISP[1:]], dict(spawns={'2': [840, SEA-6]}, restore=True)))
if __name__ == '__main__':
    m = draw(); preview(m, sys.argv[1]); print(write(m, sys.argv[2] if len(sys.argv) > 2 else REPO/'godot/data/exemplar_maps')); wiring(m)
