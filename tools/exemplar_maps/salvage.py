"""SALVAGE YARD: the ground annex. A flat road every machine can finish, and above it one station for each kind of trick:
the bounce shelf, the roller steps, the hook beam, the climbing wall, the dig bank, the drop. Take the high line if yours can."""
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
    m = Map('salvage', 'Salvage Yard', W, H); P, D, B, V = m.P, m.D, m.B, m.F; m.about = 'P to play. Pick any ground machine under Ride. The road is flat; the high line is for show-offs.'; m.fog, m.par = .3, .35; m.lighting = dict(relief=1, light=1.1, shadow=.8, ambient=.6, mirror=.8, foliage=.8, surface=1, lamps=1)
    dusk(V, 0, 460, ('memory-mesh', 'myco-network', 'tower-fungus', 'fan-coral', 'fusible-beads', 'shelf-fungus'), 8); V.ell(1300, 380, 80, 80, 'silkling'); city(V, 470, 31, 40, 150, 'memory-mesh', lit=.02); [crane(V, x, 470, h, r_, 'fire-char', 60) for x, h, r_ in ((300, 250, 160), (900, 300, -180), (1640, 270, 170))]; V.rect(0, 460, W, H, 'fire-char')
    P.rect(0, F, W, H-F, 'packed-earth').rect(0, F, W, 3, PALE).rect(0, F+3, W, 10, SOOT).rect(0, 0, 8, H, SOOT).rect(W-8, 0, 8, H, SOOT); [heap(m, x, w, h, k) for k, (x, w, h) in enumerate(((150, 150, 50), (560, 120, 40), (1010, 170, 60), (1560, 180, 70), (1800, 120, 46)))]
    [D.rect(x, F-96, 4, 96, 'steel-pipe').rect(x-8, F-99, 20, 4, 'steel-plate').rect(x-6, F-95, 16, 3, AM) for x in range(60, W-40, 214)]; B.rect(14, F-120, 120, 120, 'corrugated-steel'); sign(D, 26, F-104, 'SALVAGE', AM, 2); door(D, 50, F, 34, 44, haz=True); m.D.rect(16, F-124, 118, 5, OXIDE)
    # bounce shelf, high enough to pass under
    deck(m, 250, F-36, 90, 9, edge=CY, under=False); hang(m, (260, 330), F-36, F-150, False); sign(D, 266, F-60, 'BOUNCE', CY, 1)
    # roller steps: rises of four, long runs, off the far end
    x = 440
    for k in range(3): P.rect(x+k*64, F-4*(k+1), 64+(20 if k == 2 else 0), 4*(k+1), SOOT).rect(x+k*64, F-4*(k+1), 64+(20 if k == 2 else 0), 3, PALE).rect(x+k*64, F-4*(k+1), 3, 4, HAZ)
    P.rect(652, F-12, 60, 12, SOOT); [P.rect(652+k, F-12, 1, round(12*k/60), 0) or P.rect(652+k, F-12+round(12*k/60), 1, 3, PALE) for k in range(60)]; sign(D, 500, F-60, 'ROLL', AM, 1)
    # hook beam
    P.rect(760, F-66, 230, 8, SHEET).rect(760, F-66, 230, 2, LIP2).rect(760, F-60, 230, 2, HAZ); hang(m, (770, 870, 976), F-66, 60, False); sign(D, 850, F-90, 'HOOK', MG, 1); D.rect(772, F-58, 206, 2, AM)
    # climbing walls either side of an open chimney; the road goes underneath
    P.rect(1080, F-128, 12, 98, BOARD).rect(1128, F-150, 12, 120, BOARD).rect(1080, F-30, 12, 4, HAZ).rect(1128, F-30, 12, 4, HAZ); deck(m, 1140, F-150, 90, 10, edge=CY); deck(m, 1040, F-128, 40, 10, edge=CY, under=False); [P.rect(1077, y, 3, 3, BONE).rect(1092, y+12, 3, 3, BONE).rect(1125, y, 3, 3, BONE) for y in range(F-120, F-36, 26)]; sign(D, 1156, F-176, 'CLIMB', CY, 1); hang(m, (1150, 1220), F-150, 60, False); D.rect(1084, F-26, 3, 26, OXIDE).rect(1132, F-26, 3, 26, OXIDE)
    # dig bank: loose sand behind boards, a tunnel for a borer, a hump for everyone else
    for k in range(150): h = round(9*np.sin(np.pi*k/150)**1.2); P.rect(1290+k, F-h, 1, h, 'sand')
    sign(D, 1340, F-56, 'DIG', AM, 1)
    # the drop: up the ramp, off the edge, soft landing
    slope(m, 1500, F, 1640, F-38, 38); P.rect(1640, F-38, 40, 38, SOOT).rect(1640, F-38, 40, 3, PALE).rect(1675, F-38, 5, 12, HAZ); P.rect(1690, F-5, 50, 5, 'sandbag'); sign(D, 1620, F-74, 'DROP', MG, 1)
    m.actor('springjack', 120, F-14); [m.ride(k, t) for k, t in RIDES]
    for t, x, b in (('Bounce shelf', 330, 'Over it or under it.'), ('Roller steps', 660, 'Three low steps.'), ('Hook beam', 960, 'Swing it or walk it.'), ('Climb or pass', 1180, 'Up the chimney if you grip.'), ('Dig bank', 1420, 'Through it, over it.'), ('The drop', 1760, 'Off the edge.'), ('Yard gate', 1900, 'Done. Try another machine.')): m.step(t, x, F-190, 30, 192, b)
    m.fx('haze', 'B', 8, F-90, W-16, 80, (1., .7, .4, .3), 18, 6., .35, (1., 0.)); m.fx('machinery', 'B', 1000, F-80, 300, 80, (1., .7, .3, .6), 12, 12., .4, (.1, -1.)); m.view = [0, F-216, 480, 270]; return m
_k = lambda k, until, t=600, **q: dict(keys=k, until=until, max=t, must=True, **q)
DRIVE = [_k(['D'], 'step>=7', 3600, tap={'Space': [40, 22]}, shot='s1')]; LEGS = {}
if __name__ == '__main__':
    m = draw(); preview(m, sys.argv[1]); print(write(m, sys.argv[2] if len(sys.argv) > 2 else REPO/'godot/data/exemplar_maps'))
