"""UPDRAFT: the flyers' annex. A cliff aerodrome over a sea of cloud, three wide hoops out and home, and room to be bad at it.
Every machine that leaves the ground is on the Ride list: PixelFlyers, the original fleet, the 4LY drones, rotor and jet rigs."""
from joins import *
from overhang import dusk
W, H = 2048, 1024; APRON = 640
FLYERS = [('pxf_helix', 'Twin open rotors and a sand hopper. W lifts, A and D lean, V drops.'), ('pxf_albatross', 'Long glider wing. Arrives flying: W thrust, A and D pitch. Keep the speed up.'), ('pxf_kestrel', 'Racer. A lot of thrust: brake with the airbrake before the far hoop.'), ('pxf_stratus', 'Heavy and steady, slow to turn.'), ('pxf_atlas', 'Freighter full of sand. V lets it go and the nose comes up.'), ('pxf_nimbus', 'Water bomber. V drops, B scoops from the lake.'), ('pxf_pelican', 'Float plane. Set it down on the lake.'), ('pxf_icarus', 'Laboratory plane with a plaster wing. Keep it away from fire.'), ('pxf_zephyr', 'No engine at all. Trade height for speed.'),
    ('4ly_trainer', 'WASD goes where you point. Let go and it hovers.'), ('4ly_hauler', 'The heavy drone: plan the stop.'), ('4ly_drifter', 'Slides. Lead every turn.'), ('4ly_dart', 'Small and quick.'),
    ('midge', 'Tiny.'), ('needle', 'Thin and fast.'), ('kestrel', 'W lifts, S scatters seed.'), ('afterglow', 'Long and low.'), ('surveyor', 'One big eye.'), ('cartographer', 'Maps as it goes.'), ('observatory', 'A flying telescope house.'), ('scooper', 'Two prongs. Mind the hoops.'),
    ('copter', 'Teetering rotor: hold Shift to steady it.'), ('tandem', 'Long body, two rotors.'), ('tricopter', 'Three pods and an offset cab.'), ('tiltrotor', 'The pods turn, then it goes.'), ('heavylift', 'Four rotors and a swinging load.'), ('needlejet', 'Fast. Recovers slowly.'), ('skimmer', 'Two pivoting jets.'), ('groundeffect', 'Rides a cushion. The low road is for it.'), ('rocketblade', 'A sword with a rocket. Really.'),
    ('astra', 'Short bursts, C changes mode.'), ('luna', 'Little pulses.'), ('qwen', 'C switches between legs and fans.'), ('gemini', 'Space is the left pod, Shift the right. Both to climb.'), ('arcadelander', 'W burns, A and D turn, Shift brakes.'), ('jetbarrel', 'W burns, C stands it up.')]
def cloud(p, x, y, w, seed, m='silk', under='puffball-colony'):
    r = rng(seed); h = w*.16
    for k in range(9): q = r.uniform(-.42, .42); s = 1-abs(q)*1.5; p.ell(x+q*w, y-h*s*.5, w*(.1+.12*s), h*(.35+.6*s), m)
    p.rect(int(x-w*.46), int(y-1), int(w*.92), max(3, int(h*.22)), under); return p
def hoop_gate(m, x, y0, y1, c, t):
    D = m.D; [D.rect(x+k, y, 40, 9, 'steel-plate').rect(x+k, y+(9 if y == y0 else -3), 40, 3, c) for y in (y0, y1) for k in (0,)]; [D.rect(q, y0, 5, y1-y0, OXIDE) for q in (x, x+35)]; [D.rect(q-1, y, 7, 3, c) for q in (x, x+35) for y in range(y0+20, y1-10, 26)]; sign(D, x+20-len(t)*6, y0-24, t, c, 2)
def draw():
    m = Map('updraft', 'Updraft', W, H); P, D, B, V = m.P, m.D, m.B, m.F; m.about = 'P to play. Any flyer: choose one under Ride. Three hoops, out and home.'; m.fog, m.par = .12, .45; m.lighting = dict(relief=1, light=.9, shadow=.7, ambient=.95, mirror=.9, foliage=.8, surface=1, lamps=.8)
    dusk(V, 0, 760, ('lattice-tree', 'lattice-tree', 'living-lattice', 'living-lattice', 'prism-flora', 'soda-ash'), 9, (32, 6)); V.ell(1480, 420, 74, 74, 'silk'); [cloud(V, x, y, w, k) for k, (x, y, w) in enumerate(((240, 150, 260), (700, 250, 360), (1200, 120, 300), (1720, 230, 420), (420, 420, 420), (1050, 470, 380), (1560, 560, 460), (1950, 400, 300)))]
    for k, (t, y) in enumerate((('puffball-colony', 690), ('soda-ash', 730), ('silk', 780))): V.under((y+rough(W, 60+k, 26)).astype(int), t)
    # the cliff and its apron; islands held up by nothing in particular
    cliff = 640+rough(520, 7, 5)*0; P.rect(0, APRON, 500, H-APRON, ROCK); [P.rect(500+k, APRON, 1, max(10, 170-round(k*1.5+8*np.sin(k*.4))), ROCK) for k in range(100)]; P.rect(0, APRON, 600, 4, PALE).rect(0, 0, 8, H, ROCK).rect(W-8, 0, 8, H, ROCK).rect(0, 0, W, 6, SOOT)
    strata(P, APRON+20, H, 4, ROCK, DEEP); D.rect(120, APRON-1, 440, 1, WH); [D.rect(x, APRON-3, 5, 3, AM) for x in range(40, 600, 40)]
    B.rect(14, APRON-112, 200, 112, SHEET); [B.rect(x, APRON-104, 30, 90, SOOT) for x in range(22, 200, 36)]; D.poly([(8, APRON-112), (110, APRON-150), (220, APRON-112)], OXIDE); sign(D, 44, APRON-96, 'UPDRAFT', AM, 3); D.rect(214, APRON-60, 3, 60, 'steel-pipe').rect(217, APRON-60, 26, 9, 'quick-match'); [crate(D, x, APRON, 22, 16, 'painted-steel') for x in (150, 176)]
    for x, y, w, s in ((760, 820, 190, 1), (1290, 700, 150, 2), (1650, 850, 230, 3)):
        r = rng(s); [P.rect(x+k, y, 1, round(12+abs(np.sin(np.pi*k/w))*w*.34+r.uniform(0, 5)), ROCK) for k in range(w)]; P.rect(x, y, w, 3, 'meadow-grass').rect(x+2, y+3, w-4, 3, 'rich-loam'); [tree(D, x+k, y, int(r.integers(34, 60)), s*9+k) for k in range(24, w-20, 58)]; P.rect(x, y, 5, 5, HAZ).rect(x+w-5, y, 5, 5, HAZ)
    # a lake in a hanging bowl for the float plane and the water bomber
    P.rect(980, 880, 300, 60, ROCK).rect(990, 880, 280, 42, 'water'); P.rect(980, 876, 10, 8, PALE).rect(1270, 876, 10, 8, PALE); [cable(D, x, 700, q, 878, 10) for x, q in ((1040, 984), (1220, 1276))]; D.ell(1130, 640, 150, 52, 'paint-bone'.replace('paint-bone', BONE)).ell(1130, 628, 140, 34, 'silk').rect(1050, 690, 160, 16, 'walnut-panel'); [D.rect(x, 694, 9, 6, AM) for x in range(1060, 1200, 18)]; D.poly([(1262, 610), (1300, 578), (1300, 700), (1262, 668)], 'painted-steel@paint-oxide')
    hoop_gate(m, 800, 90, 520, AM, 'OUT'); hoop_gate(m, 1560, 90, 520, CY, 'FAR'); hoop_gate(m, 860, 560, 790, MG, 'HOME') if False else None; hoop_gate(m, 640, 300, 600, 'neon-magenta', 'HOME')
    m.actor('pxf_wisp', 250, 300, assist='attitude'); [m.ride(k, t) for k, t in FLYERS]
    m.step('Out', 800, 100, 40, 420, 'Through the amber hoop, any height.'); m.step('Far', 1560, 100, 40, 420, 'Then the blue one.'); m.step('Home', 640, 312, 40, 286, 'Turn round. Upside down is allowed.'); m.step('Down', 120, APRON-50, 420, 50, 'Back on the apron, however you like.')
    m.fx('haze', 'F', 0, 640, W, 160, (1., 1., 1., .35), 20, 6., .4, (1., 0.)); m.view = [40, 330, 480, 270]; return m
FLY = [dict(fly=[(330, 330), (820, 320, 40), (1240, 300, 60), (1590, 300, 40), (1640, 420, 50), (1200, 480, 70), (820, 470, 50), (650, 460, 40), (420, 500, 50), (360, 618, 20)], limit=1500, speed=150, strict=True, shot='f1'), dict(keys=[], max=240, shot='f2')]
DRIVE = FLY; LEGS = {}
if __name__ == '__main__':
    m = draw(); preview(m, sys.argv[1]); print(write(m, sys.argv[2] if len(sys.argv) > 2 else REPO/'godot/data/exemplar_maps'))
