"""SALVAGE YARD: the ground annex. First a flat road every machine can manage, with a shelf, a beam and a
chimney above it for the ones that bounce, swing or grip. Then a slope with three drops, a sand bank and a jump."""
from joins import *
from overhang import dusk, city
W, H, F = 1984, 576, 440
RIDES = [('springjack', 'Hold Shift to brace, then Space. The bounce shelf is yours.'), ('gyrocrate', 'Space winds, Shift hops. Roller steps.'), ('bellows', 'Shift inhales, Space shoves the way you point. C sulks.'), ('winchbug', 'Point up at the beam and press Space. X and Z reel.'), ('magpie', 'Space lunges from any grip, Shift holds.'), ('skatesail', 'D to build speed, Shift opens the sail, Space pops.'),
    ('runner', 'Space jumps.'), ('scout', 'Jumps twice and glides.'), ('crawler', 'Slow and sure.'), ('scrabbler', 'Three legs, one big lunge.'), ('ripper', 'Space cuts and kicks.'), ('digger', 'Point at the bank and hold Space.'), ('pouncer', 'Hold Space to coil, let go to leap.'), ('dropbot', 'Grips walls, dives on C.'), ('walljumper', 'Lunge from wall to wall.'), ('clamberer', 'Folds over ledges.'), ('swinger', 'Hook the beam.'), ('lineshank', 'A blade on a line: hook the beam to move at all.'), ('rocketjumper', 'Point down and press Space.'),
    ('claude', 'Follows the contour.'), ('bonsai', 'Small, coils, leaps.'), ('jev', 'Bursts and bounces: hold Shift for the rebound.'), ('monowheel', 'The cab swings inside the wheel.'), ('inchworm', 'Three joints, no hurry.'), ('pendulum', 'The weight does the work.'), ('rocker', 'Long arms over rubble.'), ('hammerhead', 'Brace on Shift, swing on Space.'), ('gyrosled', 'Fast and top heavy.'), ('gyrocube', 'Hold Shift and roll up the wall.'), ('stuntbuggy', 'W and S drive.'), ('trialsbike', 'W and S drive, Space hops.'), ('acrobat', 'All of it.'),
    ('pixeltank_scout_virtual', 'A and D drive, S brakes.'), ('pixeltank_scout', 'The earlier belt.'), ('pixeltank_proteus_virtual', 'A and D drive.'), ('pixeltank_amphibian_virtual', 'It floats too.'), ('pixeltank_mammoth_virtual', 'Big gun, bigger tracks.'), ('pixeltank_centipede_virtual', 'Two hulls.'), ('pixeltank_terraformer_virtual', 'Has a blade.'), ('pixeltank_grading_dozer_virtual', 'Has a better blade.'), ('pixeltank_front_loader_virtual', 'Boom, stick, bucket.'), ('pixeltank_excavator_virtual', 'Long reach. Slow.'), ('pixeltank_precision_excavator_virtual', 'Small reach. Slow.'), ('pixeltank_atlas_virtual', 'Crane. Very slow.'), ('pixeltank_recovery_crawler_virtual', 'Winch and feet.')]
def heap(m, x, w, h, seed):
    D = m.D; r = rng(seed)
    for k in range(int(w*h/40)):
        q = r.uniform(-1, 1); y = F-r.uniform(0, 1)*h*(1-abs(q)**1.6); a, b = int(r.integers(6, 22)), int(r.integers(4, 12)); D.rect(int(x+w/2+q*w/2-a/2), int(y-b), a, b, ('rusted-steel', 'painted-steel', OXIDE, 'wrought-iron', 'corrugated-steel', BONE)[int(r.integers(6))])
    return m
def draw():
    m = Map('salvage', 'Salvage Yard', W, H); P, D, B, V = m.P, m.D, m.B, m.F; m.about = 'P to play. Pick any ground machine under Ride. Flat road first, then it stops being kind.'; m.fog, m.par = .3, .35; m.lighting = dict(relief=1, light=1.1, shadow=.8, ambient=.6, mirror=.8, foliage=.8, surface=1, lamps=1)
    dusk(V, 0, 460, ('memory-mesh', 'myco-network', 'tower-fungus', 'fan-coral', 'fusible-beads', 'shelf-fungus'), 8); V.ell(1300, 380, 80, 80, 'silkling'); city(V, 470, 31, 40, 150, 'memory-mesh', lit=.02); [crane(V, x, 470, h, r_, 'fire-char', 60) for x, h, r_ in ((300, 250, 160), (900, 300, -180), (1640, 270, 170))]; V.rect(0, 460, W, H, 'fire-char')
    P.rect(0, F, W, H-F, 'packed-earth').rect(0, F, W, 3, PALE).rect(0, F+3, W, 10, SOOT).rect(0, 0, 8, H, SOOT).rect(W-8, 0, 8, H, SOOT); [heap(m, x, w, h, k) for k, (x, w, h) in enumerate(((150, 150, 50), (560, 120, 40), (1010, 170, 60), (1560, 180, 70), (1800, 120, 46)))]
    [D.rect(x, F-96, 4, 96, 'steel-pipe').rect(x-8, F-99, 20, 4, 'steel-plate').rect(x-6, F-95, 16, 3, AM) for x in range(60, W-40, 214)]; B.rect(14, F-120, 120, 120, 'corrugated-steel'); sign(D, 26, F-104, 'SALVAGE', AM, 2); door(D, 50, F, 34, 44, haz=True); m.D.rect(16, F-124, 118, 5, OXIDE)
    # the plain road: nothing on it. Overhead, a bounce shelf, a hook beam and a chimney for those who grip
    deck(m, 250, F-46, 90, 9, edge=CY, under=False); hang(m, (260, 330), F-46, F-150, False); sign(D, 266, F-72, 'BOUNCE', CY, 1)
    P.rect(420, F-66, 230, 8, SHEET).rect(420, F-66, 230, 2, LIP2).rect(420, F-60, 230, 2, HAZ); hang(m, (430, 530, 636), F-66, 60, False); sign(D, 510, F-90, 'HOOK', MG, 1); D.rect(432, F-58, 206, 2, AM)
    c = 780; P.rect(c, F-128, 12, 98, BOARD).rect(c+48, F-150, 12, 120, BOARD).rect(c, F-30, 12, 4, HAZ).rect(c+48, F-30, 12, 4, HAZ); deck(m, c+60, F-150, 90, 10, edge=CY); deck(m, c-40, F-128, 40, 10, edge=CY, under=False); [P.rect(c-3, y, 3, 3, BONE).rect(c+12, y+12, 3, 3, BONE).rect(c+45, y, 3, 3, BONE) for y in range(F-120, F-36, 26)]; sign(D, c+76, F-176, 'CLIMB', CY, 1); hang(m, (c+70, c+140), F-150, 60, False); D.rect(c+4, F-26, 3, 26, OXIDE).rect(c+52, F-26, 3, 26, OXIDE)
    # past the arch it stops being plain. A long slope, then three drops of eight for wheels and crates
    slope(m, 1060, F, 1170, F-24, 26, ease=30); P.rect(1170, F-24, 40, 24, SOOT).rect(1170, F-24, 40, 3, PALE); x = 1210
    for k in range(3): h = 24-8*(k+1); P.rect(x+k*50, F-h, 50, max(h, 0), SOOT); h and P.rect(x+k*50, F-h, 50, 3, PALE); P.rect(x+k*50-4, F-h-8, 4, 5, HAZ)
    sign(D, 1150, F-72, 'ROLL', AM, 1)
    # dig bank: loose sand, a tunnel for a borer, a hump for everyone else
    for k in range(150): h = round(12*np.sin(np.pi*k/150)); P.rect(1400+k, F-h, 1, h, 'sand')
    sign(D, 1450, F-56, 'DIG', AM, 1)
    slope(m, 1590, F, 1710, F-32, 34); P.rect(1710, F-32, 36, 32, SOOT).rect(1710, F-32, 36, 3, PALE).rect(1741, F-32, 5, 12, HAZ); P.rect(1756, F-5, 50, 5, 'sandbag'); sign(D, 1696, F-70, 'DROP', MG, 1)
    m.actor('springjack', 120, F-14); [m.ride(k, t) for k, t in RIDES]
    for t, x, b in (('Under the shelf', 350, 'Under it, or over it if you bounce.'), ('Under the beam', 660, 'Walk it or swing it.'), ('Under the chimney', 960, 'Up the inside if you grip.'), ('Roller steps', 1360, 'Up the slope, down three drops.'), ('Dig bank', 1556, 'Through it, over it.'), ('The drop', 1820, 'Off the edge.'), ('Yard gate', 1910, 'Done. Try another machine.')): m.step(t, x, F-190, 30, 192, b)
    m.fx('haze', 'B', 8, F-90, W-16, 80, (1., .7, .4, .3), 18, 6., .35, (1., 0.)); m.fx('machinery', 'B', 1000, F-80, 300, 80, (1., .7, .3, .6), 12, 12., .4, (.1, -1.)); m.view = [0, F-216, 480, 270]; return m
_k = lambda k, until, t=600, **q: dict(keys=k, until=until, max=t, must=True, **q)
DRIVE = [_k(['D'], 'step>=7', 3600, tap={'Space': [40, 22]}, shot='s1')]; LEGS = {}
if __name__ == '__main__':
    m = draw(); preview(m, sys.argv[1]); print(write(m, sys.argv[2] if len(sys.argv) > 2 else REPO/'godot/data/exemplar_maps'))
