"""site.py [preview.png] : draws Demolition Shift, one Play plane of real materials, and writes godot/data/demolition/shift.json.
Rock never breaks. Painted steel holds things up and can be cut. Concrete and brick are the loads it holds.
A loose piece may span at most 16384 cells of bounding box, so the plug and its longest stump stay under that.
Sizes follow measured play: the tracked Scout climbs a 10 cell step and stops at 12, takes a 16 degree ramp flat out,
and rolls if it drops more than about 30 cells, so every level change is a ramp, a loose plank or the cage."""
import json, sys
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'exemplar_maps')]
from art import *
OUT = REPO/'godot/data/demolition/shift.json'; W, H = 1024, 576
ROAD, STEEL, LOAD, CAP, DECK, PLANK, IRON = 'gabion', 'painted-steel', 'red-brick', 'concrete', 'steel-plate', 'wood', 'wrought-iron'
R1, L1, R2 = 220, 280, 440                                                       # direct road, lower drift, long wall
S = dict(marks=[], keep=[], ways=[], zones={}, blast=[], pace=46)
def mark(key, x, y, name, hint='', **k): S['marks'].append(dict(id=key, at=[int(x), int(y)], name=name, hint=hint, **k))
def keep(key, name, x, y, w, h): S['keep'].append(dict(id=key, name=name, region=[int(v) for v in (x, y, w, h)]))
def way(key, name, x0, x1, y): S['ways'].append(dict(id=key, name=name, x=[int(x0), int(x1)], y=int(y)))
def field(seed, sx, sy):
    r = rng(seed); g = r.random((int(H/sy)+3, int(W/sx)+3)); y, x = np.mgrid[0:H, 0:W]; u, v = x/sx, y/sy; i, j = v.astype(int), u.astype(int); a, b = v-i, u-j; a, b = a*a*(3-2*a), b*b*(3-2*b)
    return (g[i, j]*(1-b)+g[i, j+1]*b)*(1-a)+(g[i+1, j]*(1-b)+g[i+1, j+1]*b)*a
def rock(p):
    """bedded rock: long dark layers with a few warm ones, never a single flat field"""
    y = np.arange(H)[:, None]; f = field(3, 170, 46)*.6+field(4, 48, 15)*.3+field(5, 13, 5)*.1; band = (f*9+y/33) % 4
    for k, m in enumerate(('basalt-columns', 'obsidian', 'basalt-columns', 'basalt-columns')): p.a[(band >= k) & (band < k+1)] = ID[m]
    p.a[np.abs(band-2.96) < .04] = ID['rammed-earth']
def cave(p, x0, x1, floor, roof, seed, amp=9):
    """the roof steps in blocks: every ledge is a collider the physics reads back each turn"""
    c = roof+rough(x1-x0, seed, amp); c = np.repeat(c[::16], 16)[:x1-x0]//5*5
    for i in range(x1-x0): p.rect(x0+i, c[i], 1, floor-c[i], 0)
def road(p, x0, x1, y): p.rect(x0, y, x1-x0, 3, ROAD).rect(x0, y+3, x1-x0, 2, IRON)
def fall(i, n, d): return round(d*min(max(i/n, 0), 1))
def lamp(p, x, y, m='neon-amber'): p.rect(x-7, y-4, 15, 4, IRON).rect(x-5, y, 11, 3, m)
def board(p, x, y, t, m='neon-amber', k=2):
    """metal letters lit by a strip beside them: letters made of neon bloom until nobody can read them"""
    w = len(t)*6*k+10; p.rect(x-6, y-6, w, 7*k+12, 'obsidian').text(x, y, t, 'aluminium-panel', k); p.rect(x-6, y-9, w, 2, m)
def post(p, x, y0, y1, w=7, bolt=0):
    """a member hung from rock; the rock bolt ties it to the edge of the site, so it stays put until it is cut"""
    p.rect(x, y0, w, y1-y0, STEEL).rect(x-3, y0, w+6, 4, STEEL)
    if bolt is not None: p.rect(x+w//2, min(bolt, y0), 2, abs(y0-bolt), STEEL)
def draw():
    p = Plane(W, H); rock(p)
    # ---- 1: ramped trench, and the plug that is cut to its shape
    cave(p, 34, 717, R1, 96, 1); road(p, 34, 717, R1)
    x0, n, x1 = 150, 215, 377; drop = L1-R1
    for i in range(n): y = R1+fall(i, n, drop); p.rect(x0+i, R1, 1, y-R1, 0).rect(x0+i, y, 1, 4, ROAD)
    p.rect(x0+n, R1, x1-x0-n, drop, 0).rect(x0+n, L1, x1-x0-n, 4, ROAD)
    top, a, b = 128, x0+30, x1-3
    def plug(t):
        for x in range(a, b): d = min(fall(x-4-x0, n, drop)-4, 50); p.rect(x, t, 1, max(d, 5), LOAD).rect(x, t, 1, 4, CAP)
        for x in range(a+18, b-8, 36): p.rect(x, t+4, 2, max(min(fall(x-4-x0, n, drop)-10, 44), 1), CAP)
    p.rect(238, 90, 56, 11, 'basalt-columns'); plug(top); post(p, 262, 100, top, 8); mark('plug', 266, top-3, 'Plug post', 'One cut drops the whole plug into the trench. Cut low: a tall stump will block the road.')
    keep('plug', 'The plug', a, top, b-a, 40); way('direct', 'Direct road', 120, 700, R1)
    # ---- 2: lower drift under the road: sump, deck on two links, the core, the way out under a loose plank
    cave(p, x1, 646, L1, 240, 4, 2); road(p, x1, 645, L1); p.rect(x1, R1, 340, 3, ROAD).rect(x1, R1+3, 340, 2, IRON)
    s0, sn, s1 = 446, 92, 550
    for i in range(sn): y = L1+fall(i, sn, 26); p.rect(s0+i, L1, 1, y-L1, 0).rect(s0+i, y, 1, 4, ROAD)
    p.rect(s0+sn, L1, s1-s0-sn, 26, 0).rect(s0+sn, L1+26, s1-s0-sn, 4, ROAD)
    for k in range(3): p.rect(s0-14+k*5, 249-k*2, s1-s0+28-k*10, 2, DECK)
    for x, key, nm in ((s0-2, 'link-a', 'Near link'), (s1-3, 'link-b', 'Far link')): post(p, x, 226, 245, 5, None); mark(key, x+2, 243, nm, 'Cut both links and the deck drops over the sump.')
    way('drift', 'Lower drift', 385, 630, L1); p.rect(600, L1, 45, 3, 'hazard-stripe')
    # the core stands on a loose shelf over the lane: park under it, burn the shelf, and it drops onto the deck
    p.rect(392, 230, 24, 22, 0).rect(388, 230, 4, 18, IRON).rect(416, 230, 4, 18, IRON).rect(390, 246, 5, 2, IRON).rect(413, 246, 5, 2, IRON).rect(392, 243, 24, 3, STEEL); mark('shelf', 404, 244, 'Core shelf', 'Park under it first. The core rides on your deck.')
    g0, g1, gn = 717, 860, 215
    for i in range(gn): x = g1-gn+i; y = L1-fall(i, gn, drop); q = 240-max(0, x-650)//9*2 if x < g0 else 110+(x//24 % 3)*4; p.rect(x, q, 1, y-q, 0).rect(x, y, 1, 4, ROAD)
    p.rect(g0-8, R1, 8, 3, 0).rect(g1, R1, 9, 3, 0); cave(p, g1, 998, R1, 110, 5); road(p, g1+9, 922, R1); p.rect(872, R1, 44, 3, 'hazard-stripe'); p.rect(g0-7, R1, g1-g0+15, 3, PLANK)
    mark('plank', (g0+g1)//2, R1+1, 'Loose plank', 'It carries the direct road. Cut it to come up out of the drift.')
    # ---- 3: the spill: too tall for tracks until its step comes down, an easy hop for a wound-up crate
    p.rect(536, R1-14, 48, 14, 'red-brick').rect(536, R1-14, 48, 3, CAP).rect(478, 128, 50, 8, CAP); post(p, 500, 86, 128, 6)
    mark('step', 503, 126, 'Step post', 'Drops a step in front of the spill.'); keep('step', 'Spill step', 478, 128, 50, 8)
    # ---- 4: the cage down to the long wall
    c0, c1 = 922, 996; p.rect(c0, R1, c1-c0, R2-R1+8, 0); p.rect(c0+2, R1, c1-c0-4, 8, CAP); post(p, c1-10, 84, R1, 8); p.rect(c1-13, 84, 14, 26, 'cobblestone'); p.rect(c1-10, 84, 8, R1-84, STEEL)
    mark('cage', c1-6, R1-46, 'Cage post', 'Drive on until you touch the post, then cut it and ride down.', aboard=[c0+18, R1-60, c1-c0-18, 64]); S['zones']['cage'] = [c0, R1-40, c1-c0, 48]
    # ---- 5: the long wall. Charges on a timed fuse take the roof slabs behind you, and the keystone ahead of you into the pit
    cave(p, 40, c1, R2, 334, 8, 6); road(p, 40, c0, R2); p.rect(c0, R2+8, c1-c0, 3, IRON)
    p.rect(0, 322, 860, 2, STEEL); pit = (366, 68, 28)
    for x in (842, 736, 630, 524): p.rect(x-44, 356, 88, 9, CAP); p.rect(x-36, 354, 72, 2, 'red-brick'); post(p, x-3, 330, 356, 6, 322); S['blast'].append(dict(at=[x, 344], clear=x))
    p.rect(pit[0], R2, pit[1], pit[2], 0).rect(pit[0], R2+pit[2], pit[1], 3, IRON); p.rect(pit[0]+2, 356, pit[1]-4, pit[2], LOAD).rect(pit[0]+2, 356, pit[1]-4, 4, CAP); post(p, pit[0]+pit[1]//2-4, 330, 356, 8, 322)
    S['blast'].append(dict(at=[pit[0]+pit[1]//2, 352], ahead=pit[0]+pit[1]+185)); p.rect(214, 356, 80, 9, CAP); post(p, 250, 330, 356, 6, 322); S['blast'].append(dict(at=[253, 344], clear=253, slack=75))
    way('wall', 'Long wall', 150, 900, R2)
    S['zones'].update(start=[40, 150, 90, 70], fuse=[c0-70, R2-70, 60, 70], out=[44, R2-80, 80, 80], lift=[600, L1-40, 46, 40], high=[872, R1-46, 44, 46]); S['spawn'] = dict(pilot=[92, R1], core=[404, 243])
    # ---- light and signs
    for x in (70, 180, 230, 302, 400, 484, 524, 610, 690): lamp(p, x, 104)
    for x, y in ((420, 244), (580, 244)): lamp(p, x, y, 'neon-cyan')
    for x in (800, 900, 968): lamp(p, x, 122, 'neon-amber')
    for x in (900, 790, 683, 577, 460, 320, 180, 84): lamp(p, x, 344, 'neon-magenta' if x > 330 else 'neon-amber' if x > 100 else 'led-white')
    board(p, 44, 58, 'SHIFT 7'); board(p, 330, 58, 'DIRECT ROAD', 'led-white'); board(p, 598, 295, 'LOW LIFT', 'neon-cyan', 1); board(p, 384, 295, 'CORE', 'neon-cyan', 1); board(p, 852, 240, 'HIGH LIFT', 'neon-cyan', 1); board(p, 888, 74, 'CAGE', 'led-white', 2)
    board(p, 640, 470, 'BLASTING - KEEP MOVING', 'neon-magenta', 2); board(p, 56, 470, 'CLOCK OUT', 'led-white', 1)
    jam = Plane(W, H); jam.a[:] = p.a; q, p = p, jam; p.rect(a-4, 108, b-a+8, 92, 0); plug(R1-2); p.rect(263, R1-2-26, 6, 26, STEEL)
    return q, jam
JOBS = [dict(id='core', name='Core run', ride='pixeltank_scout_virtual', brief='Load the core, carry it over the sump and up to the high lift. The low lift is the safe way out. Keep the plug hanging.', goals=['core', 'plug', 'out']),
        dict(id='road', name='Clear the road', ride='stuntbuggy', brief='Open the direct road and clock out. Fastest wins; drop what you like.', goals=['direct', 'out'], medals=[45, 60, 90]),
        dict(id='jam', name='Jammed road', ride='trialsbike', brief='Last shift cut the plug high. Free the road and clock out.', goals=['direct', 'out'], medals=[50, 65, 95], jam=True)]
RIDES = [('pixeltank_scout_virtual', 40, 'Scout: tap or hold D for a crawl, keep holding and it cruises, hold past the red and it launches. Shift keeps it in crawl. S stops it dead. If the load goes, point at it and press V for the winch.'),
         ('gyrocrate', 42, 'Gyrocrate: hold Space to wind the flywheel. It shoves whatever it leans on and keeps shoving after you let go. Steer against it to grind it down, or Shift to spend it on a hop.'),
         ('stuntbuggy', 62, 'Loose Cannon: goes anywhere, at any speed you can hold. W and S drive; the longer you hold, the harder it goes. A and D pitch it. The tyres climb walls. Shift stops it. On its roof, hold A or D to flip back.'),
         ('trialsbike', 44, 'Trials Rat: the best climber. Hold Space to load the hop, let go to spend it; the last bit of charge throws it over backwards. A and D pitch it, and right it when it is down.'),
         ('pixeltank_centipede_virtual', 40, 'Centipede: two hulls on a hinge. Bends over broken ground, and the back half keeps coming when the front stops.'),
         ('acrobat', 70, 'Afterimage: runs, double jumps and climbs out of anything.'), ('arcadelander', 70, 'Vector Rush: fly the gap, then still ride the cage or drop the shaft.'), ('jetbarrel', 60, 'Barrel Rocket: a heavy jet. The bypass is easy; the landing is not.'),
         ('winchbug', 25, 'Winchbug: aim and Space to hook, Z to reel in. Hauls itself over a jam.'), ('magpie', 30, 'Magpie: hold Shift to clamp, Space to lunge. Walks up a rubble face.'),
         ('bellows', 40, 'Bellows: Shift to inhale, Space to shove off along the mouse.'), ('springjack', 34, 'Springjack: hold Shift to load the pogo, Space to spend it.'), ('skatesail', 60, 'Skatesail: quick on the flat, no climber.')]
if __name__ == '__main__':
    p, jam = draw(); OUT.parent.mkdir(exist_ok=True, parents=True); sheets = {}
    for name, plane in (('shift', p), ('shift-jam', jam)): raw = plane.a.astype('<u2').tobytes(); (OUT.parent/f'{name}.play').write_bytes(zlib.compress(raw, 9)); sheets[name] = dict(bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest())
    d = dict(format='cybersand-demolition-shift', version=1, id='shift', title='Demolition Shift', extent=[W, H], lighting=dict(ambient=.62, light=1.35, relief=1.1, shadow=.8), jobs=JOBS, rides=[dict(model=m, pace=v, note=t) for m, v, t in RIDES], **S, play=sheets)
    OUT.write_text(json.dumps(d, separators=(',', ':'))+'\n', 'utf8', newline='\n'); print({k.name: k.stat().st_size for k in sorted(OUT.parent.glob('shift*'))})
    if len(sys.argv) > 1:
        from PIL import Image
        Image.fromarray(RGB[p.a & 255]).resize((W*2, H*2), 0).save(sys.argv[1])
