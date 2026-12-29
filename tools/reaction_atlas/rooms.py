"""Three compact authoring rooms, 480 x 270 cells each, drawn as ordinary paint values.
  rooms.py check OUT [room]     run the mechanism, its interruptions and three positions headless
  rooms.py shots OUT [room]     photograph it in the real Workbench
kiln()      palette and surface hierarchy. plain() is the same geometry without one authored look.
cistern()   a mechanism whose fire and water paths cross; either can be interrupted by hand.
garden()    living parts: fire feeds soil, soil feeds growth."""
import sys
from lab_core import *
CW, CH = 512, 512; RW, RH = 480, 270
ROCK, DEEP, DRESS = 'granite-block@granite-faceted', 'granite-block@granite-dark', 'granite-block@granite-dressed'
SOOT, PALE, BOARD = 'reinforced-concrete@concrete-soot', 'reinforced-concrete@concrete-worn', 'reinforced-concrete@concrete-boards'
MATTE, SCORED, EDGE = 'steel-plate@steel-matte', 'steel-plate@steel-scored', 'steel-plate@steel-pale'
KILN, LIME, GLAZE = 'industrial-brick@brick-soot', 'industrial-brick@brick-limewash', 'industrial-brick@brick-glazed'
TAR, SILVER, FLAKE = 'oak-timber@oak-tarred', 'oak-timber@oak-silver', 'oak-timber@oak-painted'
PANE, FLUTE, AMBER = 'dark-glass@glass-rimmed', 'dark-glass@glass-ribbed', 'dark-glass@glass-amber'
OXIDE, BONE, BAND = 'painted-steel@paint-oxide', 'painted-steel@paint-bone', 'painted-steel@paint-banded'
MOSS, FLOWER, DRY = 'moss-wall@moss-deep', 'moss-wall@moss-flowering', 'moss-wall@moss-dry'
LA, LG, LR = 'signal-lamp@lamp-amber', 'signal-lamp@lamp-green', 'signal-lamp@lamp-red'
SYN = 'synaptech'
class Room:
    def __init__(self, name, title): self.name, self.title = name, title; self.a = np.zeros((CH, CW), np.uint16); self.c = Canvas(self.a); self.triggers = {}; self.stages = []; self.stops = {}; self.view = [0, 0, RW, RH]
    def shell(self, left, right, roof, base=236):
        """rock below, quiet dark mass all round, one lit line where feet go"""
        c = self.c; c.rect(0, 0, CW, 12, DEEP).rect(0, 12, 14, CH-12, DEEP).rect(466, 12, CW-466, CH-12, DEEP).rect(0, base, CW, CH-base, ROCK).rect(0, base+16, CW, CH-base-16, DEEP).rect(14, base, 452, 3, DRESS)
        c.rect(14, 12, 452, 8, roof).rect(14, 20, 8, base-20, left).rect(458, 20, 8, base-20, right); rng = np.random.default_rng(7)
        for x in range(0, CW-3, 3): c.rect(x, base+13+int(rng.integers(0, 6)), 3, 6, DEEP)
        return c
def wire(c, *pts): return c.line(list(pts), SYN)
def lamp(c, x, y, m=LA): c.rect(x-1, y-1, 9, 8, MATTE).rect(x, y, 7, 6, m); return c          # finish its wire with MESH and it stays lit
MESH = 'memory-mesh'
def window(c, x, y, w, h, glass=PANE, frame=BONE): return c.rect(x-3, y-3, w+6, h+6, frame).rect(x, y, w, h, glass)
def kiln():
    r = Room('Room-Kiln', 'THE NIGHT KILN'); c = r.shell(LIME, BOARD, MATTE)
    # kiln: dark brick mass, pale throat, one glazed course at eye level
    c.rect(96, 118, 112, 118, KILN).rect(90, 230, 124, 6, DRESS).rect(96, 112, 112, 6, GLAZE).rect(104, 104, 96, 8, KILN)
    c.disc(152, 186, 34, 'empty').rect(118, 186, 69, 44, 'empty')
    for a in range(0, 181, 4):
        x, y = round(152+36*np.cos(np.radians(a))), round(186-36*np.sin(np.radians(a))); c.rect(x-2, y-2, 4, 4, LIME)
    c.rect(118, 226, 69, 4, 'hearthstone').rect(124, 220, 56, 6, 'coal').rect(130, 216, 44, 4, 'peat-block')
    c.rect(136, 20, 34, 84, KILN).rect(144, 20, 18, 130, 'empty').rect(138, 60, 30, 3, GLAZE).rect(144, 20, 18, 2, 'gas-vent')     # flue
    # gantry and deck
    c.rect(22, 92, 74, 6, BAND).rect(22, 98, 74, 2, MATTE).rect(208, 92, 250, 6, BAND).rect(208, 98, 250, 2, MATTE)
    for x in (236, 330, 424): c.rect(x, 100, 8, 88, MATTE).rect(x-3, 180, 14, 8, OXIDE)
    c.rect(232, 188, 226, 6, SILVER)
    for x in range(240, 456, 40): c.rect(x, 194, 6, 42, TAR)
    c.rect(232, 194, 226, 2, TAR)
    for k in range(8): c.rect(212+k*3, 230-k*6, 26-k*3, 6, DRESS)                                                    # steps up to the deck
    # machine: pale casing on a dark wall, so it is the first thing read after the fire
    c.rect(262, 142, 58, 46, SOOT).rect(268, 150, 46, 38, BONE).rect(274, 156, 34, 12, SCORED).rect(268, 184, 46, 4, OXIDE).rect(280, 136, 22, 14, EDGE).rect(286, 100, 10, 36, EDGE)
    window(c, 352, 118, 62, 44); c.rect(352, 139, 62, 2, BONE).rect(382, 118, 2, 44, BONE); window(c, 34, 116, 40, 54, AMBER, TAR)
    # moss where water would sit
    c.rect(22, 232, 60, 4, MOSS); rng = np.random.default_rng(3)
    for x in range(22, 82, 2): h = int(rng.integers(1, 7)); c.rect(x, 236-4-h, 2, h, MOSS if rng.random() < .8 else FLOWER)
    for x in range(400, 458, 2): h = int(rng.integers(0, 5)); c.rect(x, 236-h, 2, h, MOSS) if h else None
    # the kiln tells the room it is lit
    # (one sense beside the peat, one low in the hearth, so the lamps answer twice)
    wire(c, (117, 217), (90, 217), (90, 84), (440, 84)); wire(c, (63, 84), (90, 84)); c.rect(118, 214, 12, 4, SCORED).line([(117, 216), (128, 216)], SYN).rect(129, 216, 1, 1, 'thermo-cell')
    wire(c, (117, 226), (117, 217)); c.rect(118, 225, 1, 1, 'thermo-cell')
    for x in (60, 250, 344, 438): lamp(c, x, 72); wire(c, (x+3, 84), (x+3, 78)); c.rect(x+3, 78, 1, 1, MESH)
    r.triggers = {'light the kiln': (140, 208, 24, 8, 'fire')}
    r.stages = [('peat glows', (120, 210, 66, 14), 'peat-block*', 30), ('coal catches', (120, 218, 66, 10), 'coal*', 20), ('lamps light', (240, 66, 210, 20), 'signal-lamp*', 100)]
    r.stops = {'the sense is walled in': [(128, 214, 2, 4, LIME), (118, 224, 2, 2, LIME)]}
    return r
def cistern():
    """load on the scale > shutter > water down the race > moist-cell > fire path: plug > slow-match > quick-match, which passes UNDER the race >
    fusible gate drops the counterweight > second scale > charge-bank > spark line > powder > brazier > lamps"""
    r = Room('Room-Cistern', 'THE CROSSED CISTERN'); c = r.shell(BOARD, SOOT, MATTE)
    # upper cistern, right
    c.rect(300, 44, 6, 62, SOOT).rect(306, 100, 152, 6, SOOT).rect(306, 78, 152, 22, 'water').rect(300, 40, 6, 6, BAND).rect(299, 58, 1, 1, SCORED)
    c.rect(300, 60, 6, 40, 'empty').rect(302, 58, 1, 2, 'shutter-cell').rect(302, 60, 1, 40, 'shutter-slat').rect(301, 44, 3, 14, SOOT)
    # scale and hopper, top left: the player's first input
    c.rect(40, 74, 66, 4, SILVER).rect(40, 78, 66, 2, TAR).rect(72, 73, 1, 1, 'load-cell').rect(72, 74, 1, 2, SYN); wire(c, (72, 76), (72, 82), (150, 82), (150, 52), (301, 52), (301, 57)); c.rect(301, 52, 1, 6, SYN)
    # race: water runs left along a tiled channel, over the fuse
    c.rect(150, 112, 156, 4, GLAZE).rect(150, 116, 156, 4, SOOT).rect(300, 106, 6, 14, SOOT).rect(146, 98, 4, 22, SOOT).rect(154, 112, 12, 8, 'empty')
    # cross-over: a bung of rock salt over the fuse. Fresh water eats it: wait too long and the race puts the fuse out
    c.rect(232, 112, 6, 4, 'rock-salt-block')
    # lower basin, where the race lands, with the sense
    c.rect(124, 146, 4, 54, SOOT).rect(204, 146, 4, 54, SOOT).rect(124, 196, 84, 4, SOOT).rect(203, 184, 1, 1, 'moist-cell').rect(204, 184, 5, 1, SYN); wire(c, (208, 184), (216, 184), (216, 160)); c.rect(216, 159, 1, 1, 'glow-plug')
    # fire path: up from the plug, right under the race, down to the gate
    c.line([(216, 158), (216, 136), (313, 136), (313, 157), (322, 157)], 'quick-match').line([(216, 158), (216, 147)], 'slow-match')
    c.rect(218, 137, 94, 2, MATTE).rect(226, 120, 2, 16, SOOT).rect(242, 120, 2, 16, SOOT)
    # counterweight over a fusible gate
    c.rect(318, 118, 4, 40, OXIDE).rect(356, 118, 4, 40, OXIDE).rect(322, 154, 34, 2, 'fusible-plate').rect(322, 156, 34, 1, 'quick-match').rect(318, 156, 4, 2, 'empty').rect(318, 157, 4, 1, 'quick-match').rect(331, 128, 25, 26, 'sand').rect(322, 128, 8, 26, OXIDE)
    # second scale, bank, spark line
    c.rect(308, 212, 54, 4, SILVER).rect(306, 200, 2, 16, SILVER).rect(362, 200, 2, 16, SILVER).rect(326, 216, 6, 20, TAR).rect(352, 216, 6, 20, TAR).rect(318, 212, 1, 1, 'load-cell').rect(318, 213, 1, 4, SYN); wire(c, (318, 217), (318, 224), (372, 224)); c.rect(373, 223, 3, 3, 'charge-bank').rect(376, 224, 24, 1, 'metal')
    c.rect(400, 222, 10, 5, 'gunpowder').rect(376, 225, 24, 2, MATTE).rect(398, 227, 14, 3, MATTE).rect(410, 218, 2, 12, MATTE).rect(396, 218, 2, 5, MATTE)
    c.rect(416, 190, 36, 46, SOOT).rect(420, 196, 28, 34, FLUTE).rect(414, 210, 2, 1, 'thermo-cell'); c.rect(403, 208, 11, 6, 'peat-block').rect(402, 206, 1, 9, MATTE).rect(403, 214, 2, 1, MATTE).rect(411, 214, 3, 1, MATTE).rect(410, 215, 2, 3, MATTE); lamp(c, 425, 176, LG); lamp(c, 441, 176, LG); wire(c, (415, 209), (415, 173), (444, 173), (444, 175)); wire(c, (428, 173), (428, 175)); c.rect(428, 175, 1, 1, MESH).rect(444, 175, 1, 1, MESH)
    # tools for interrupting: a sluice board and a heap of smother-sand on the walkway
    c.rect(22, 176, 96, 5, SILVER).rect(22, 181, 96, 2, TAR).rect(40, 183, 6, 53, TAR).rect(100, 183, 6, 53, TAR); lamp(c, 60, 60, LR)
    r.triggers = {'put weight on the scale': (60, 40, 24, 8, 'sand')}
    r.stages = [('cistern opens', (170, 100, 130, 12), 'water', 40), ('basin fills', (128, 160, 76, 36), 'water', 200), ('fuse is lit', (215, 146, 3, 14), 'slow-match*', 1), ('fuse passes under the race', (246, 135, 60, 3), 'fire', 1),
                ('counterweight drops', (322, 160, 40, 52), 'sand', 80), ('charge lights the brazier', (402, 206, 14, 9), 'peat-block*', 6), ('lamps turn green', (424, 174, 26, 10), 'signal-lamp*', 80)]
    r.stops = {'flood the crossing': [(232, 112, 6, 8, 'empty')], 'cut the first wire': [(110, 82, 4, 1, 'empty')], 'empty counterweight': [(331, 128, 25, 26, 'empty')], 'bank replaced by plain wire': [(373, 223, 3, 3, SYN)]}
    return r
def garden():
    r = Room('Room-Garden', 'THE ASH GARDEN'); c = r.shell(LIME, LIME, SILVER)
    # beds
    c.rect(22, 206, 180, 30, DRESS).rect(26, 210, 172, 26, 'spent-loam').rect(28, 204, 168, 6, 'empty')
    for x in (60, 100, 140, 178): c.rect(x, 209, 1, 1, 'branch-vine'); c.rect(x+4, 130, 2, 80, SILVER)
    # thatch blind above the beds: fire turns it into ash that falls on the soil
    c.rect(30, 95, 164, 3, TAR).rect(40, 86, 154, 9, 'thatch').rect(60, 85, 134, 1, 'quick-match').rect(196, 60, 6, 146, LIME)
    for x in (48, 88, 128, 168): c.rect(x-7, 99, 15, 3, DRESS).rect(x-2, 102, 5, 4, DRESS).rect(x, 98, 1, 1, 'ember-bloom')
    # pond and moss bridge, right
    c.rect(214, 196, 4, 40, DRESS).rect(330, 196, 4, 40, DRESS).rect(218, 208, 112, 28, 'water').rect(334, 206, 124, 30, ROCK).rect(334, 203, 124, 3, DRESS).rect(329, 207, 1, 1, 'thirst-moss')
    c.rect(330, 196, 4, 8, 'empty').rect(334, 202, 1, 1, 'thirst-moss')
    # silk loom: the silkling waits behind a door that a pulse opens
    c.rect(214, 120, 40, 6, SILVER).rect(214, 126, 40, 2, TAR).rect(330, 120, 128, 6, SILVER).rect(330, 126, 128, 2, TAR).rect(440, 128, 6, 75, TAR).rect(254, 112, 1, 14, 'shutter-slat').rect(254, 111, 1, 1, 'shutter-cell').rect(250, 111, 4, 1, SILVER).rect(253, 120, 1, 1, 'silkling').rect(244, 112, 8, 8, 'empty')
    c.rect(246, 119, 8, 1, 'empty').rect(252, 119, 1, 1, SILVER).rect(252, 121, 2, 1, SILVER)
    c.rect(196, 90, 1, 1, 'thermo-cell'); wire(c, (197, 90), (206, 90), (206, 106), (253, 106), (253, 110)); window(c, 280, 48, 110, 46, FLUTE, FLAKE); c.rect(333, 48, 3, 46, FLAKE)
    lamp(c, 401, 61, LG); wire(c, (253, 106), (253, 34), (404, 34), (404, 60)); c.rect(404, 60, 1, 1, MESH)
    rng = np.random.default_rng(5)
    for x in range(340, 456, 2): h = int(rng.integers(0, 4)); c.rect(x, 203-h, 2, h, MOSS if rng.random() < .7 else FLOWER) if h else None
    r.triggers = {'light the blind': (30, 98, 10, 5, 'fire')}
    r.stages = [('blind burns', (40, 84, 144, 12), 'fire', 4), ('ash reaches the beds', (26, 196, 172, 20), 'ash', 6), ('soil renews', (26, 206, 172, 30), 'rich-loam', 12), ('ember-blooms open', (26, 40, 172, 62), 'ember-bloom', 40), ('silk crosses', (255, 118, 80, 6), 'silk', 74)]
    r.stops = {'cut a firebreak': [(104, 80, 16, 18, 'empty')], 'close the sense off': [(194, 88, 2, 5, LIME)]}
    return r
ROOMS = dict(kiln=kiln, cistern=cistern, garden=garden)
def plain(a): return a & 255
class Frame:                                              # the lab only needs these
    def __init__(self, a): self.a = a; self.h, self.w = a.shape; self.bytes = a.astype('<u2').tobytes(); self.sha = hashlib.sha256(self.bytes).hexdigest(); self.index = []
def paint(a, *rows):
    a = a.copy()
    for x, y, w, h, m in rows: a[y:y+h, x:x+w] = ID[m]
    return a
def run(r, out, extra=(), shift=(0, 0), ticks=3600, trigger=True):
    a = paint(r.a, *(r.triggers.values() if trigger else ()), *extra); dx, dy = shift
    if dx or dy: b = np.zeros((CH+64, CW+64), np.uint16); b[dy:dy+CH, dx:dx+CW] = a; a = b
    fr, log = lab(Frame(a), [*range(0, ticks, 12), ticks], out, 3); got = []
    for name, (x, y, w, h), m, n in r.stages:
        hit = lambda f: (lambda q: int(((q[..., 0] == ID[m.rstrip('*')]) & ((q[..., 1] > 0) | (m[-1] != '*'))).sum()))(f[y+dy:y+dy+h, x+dx:x+dx+w])
        got.append((name, next((t for t, f in fr if t and hit(f) >= n), None)))
    return fr, got, log.split('ms_per_tick=')[1].split()[0]
def check(r, out):
    from concurrent.futures import ThreadPoolExecutor
    arms = [('as drawn', (), (0, 0), True), ('moved 13,7', (), (13, 7), True), ('moved 50,61', (), (50, 61), True), ('no trigger', (), (0, 0), False)]+[(k, v, (0, 0), True) for k, v in r.stops.items()]
    with ThreadPoolExecutor(3) as ex: res = list(ex.map(lambda k: run(r, Path(out)/f'{r.name}-{k[0]}', k[1][1], k[1][2], trigger=k[1][3]), enumerate(arms)))
    ok = True
    for (name, *_), (fr, got, ms) in zip(arms, res):
        whole = all(t is not None for _, t in got); good = whole if name in ('as drawn', 'moved 13,7', 'moved 50,61') else got[-1][1] is None; ok &= good
        print('ok  ' if good else 'BAD ', r.name, f'{name:28}', '; '.join(f'{n} {"-" if t is None else t}' for n, t in got), f'| {ms} ms/tick')
    return ok, res[0][0]
if __name__ == '__main__':
    mode, out = sys.argv[1], Path(sys.argv[2]); names = sys.argv[3].split(',') if len(sys.argv) > 3 else list(ROOMS); out.mkdir(parents=True, exist_ok=True); ok = True
    for n in names:
        r = ROOMS[n]()
        if mode == 'check': good, fr = check(r, out); ok &= good
        if mode == 'draw':
            from PIL import Image
            Image.fromarray(RGB[r.a[:RH, :RW] & 255]).resize((RW*2, RH*2), 0).save(out/f'{n}.png')
        if mode == 'shots':
            import verify_finish as v
            t = [int(x) for x in sys.argv[4].split(',')] if len(sys.argv) > 4 else [0]
            print(v.photograph(out, r.name, r.a, [dict(view=r.view, tick=k, name=f'{n}-{k:04d}') for k in t], [[0, *g[:4], ID[g[4]]] for g in r.triggers.values()] if len(t) > 1 else []))
    sys.exit(0 if ok else 1)
