"""The shipped Material kit: reusable tiles and stamps made only of ordinary paint values.
  kit.py            write godot/data/material_kit/*.json      kit.py --check   fail if they are stale
  kit.py try OUT    run the working stamps headless           kit.py sheet OUT photograph every item, tiles repeated, in the real Workbench
A `use` line is the item's constraint and is shown in the picker."""
import json, re, sys
from rooms import *
KIT = Path(__file__).resolve().parents[2]/'godot/data/material_kit'
def grid(w, h): a = np.zeros((h, w), np.uint16); return a, Canvas(a)
def _t(name, w, h, use):
    def wrap(f): a, c = grid(w, h); f(c); ITEMS.append((name, True, use, a)); return f
    return wrap
def _s(name, w, h, use):
    def wrap(f): a, c = grid(w, h); f(c); ITEMS.append((name, False, use, a)); return f
    return wrap
ITEMS = []
@_t('Board-marked wall', 48, 48, 'Tall plain walls. One tile is 48 x 48; end on a full tile or a column. Leave the lit face to one side only.')
def _(c): c.rect(0, 0, 48, 48, BOARD).rect(0, 47, 48, 1, SOOT).rect(47, 0, 1, 48, SOOT); [c.rect(x, y, 2, 2, SOOT) for x in (11, 35) for y in (12, 35)]
@_t('Matte plate wall', 48, 32, 'Goes behind machinery and pipes. It recedes, so do not put it where the player must see an edge.')
def _(c): c.rect(0, 0, 48, 32, MATTE).rect(0, 0, 48, 1, SOOT).rect(0, 0, 1, 32, SOOT); [c.rect(x, y, 1, 1, EDGE) for x in (3, 45) for y in (3, 29)]
@_t('Sooted brick, glazed course', 48, 48, 'Furnaces and chimneys. One glazed course every 48 cells; drag it one tile high for a single trim line.')
def _(c): c.rect(0, 0, 48, 48, KILN).rect(0, 0, 48, 6, GLAZE)
@_t('Rock with dressed lip', 48, 40, 'Ground the player walks on. Drag exactly one tile high: the pale lip marks the walking line.')
def _(c):
    c.rect(0, 0, 48, 40, ROCK).rect(0, 0, 48, 3, DRESS); hs = [5, 6, 8, 9, 7, 5, 4, 6, 9, 11, 10, 8, 7, 9, 8, 6]
    for i, h in enumerate(hs): c.rect(i*3, 40-h, 3, h, DEEP)
@_t('Oak deck on posts', 40, 48, 'A floor over open space. One tile high. It burns, and cutting the posts drops it.')
def _(c): c.rect(0, 0, 40, 6, SILVER).rect(0, 6, 40, 2, TAR).rect(17, 8, 6, 40, TAR)
@_t('Banded catwalk', 48, 12, 'Upper walkways. One tile high. Hang lamps and pipes from it, not walls.')
def _(c): c.rect(0, 0, 48, 6, BAND).rect(0, 6, 48, 2, MATTE); [c.rect(20+k, 8, 1, 4-k, MATTE).rect(27-k, 8, 1, 4-k, MATTE) for k in range(4)]
@_t('Moss fringe', 48, 8, 'A few cells of green on a ledge or damp corner. One tile high; keep it off whole floors. Needs no water.')
def _(c):
    rng = np.random.default_rng(11)
    for x in range(0, 48, 2): h = int(rng.integers(1, 7)); c.rect(x, 8-h, 2, h, MOSS); rng.random() < .16 and c.rect(x, 8-h, 1, 1, FLOWER)
@_t('Ribbed glazing', 64, 40, 'Large windows and greenhouse walls. Hides what is behind it. Close the left end with one more bar.')
def _(c): c.rect(0, 0, 64, 40, FLAKE).rect(3, 3, 61, 34, FLUTE)
@_s('Rimmed window', 62, 44, 'One per wall. The bone frame carries it on dark or light walls, so do not add a second frame.')
def _(c): c.rect(0, 0, 62, 44, BONE).rect(3, 3, 56, 38, PANE).rect(3, 21, 56, 2, BONE).rect(30, 3, 2, 38, BONE)
@_s('Amber door light', 46, 60, 'Marks a lived-in place. At most two in a room, or nothing looks warm.')
def _(c): c.rect(0, 0, 46, 60, TAR).rect(3, 3, 40, 54, AMBER)
@_s('Column and footing', 14, 88, 'Carries a catwalk 88 cells up. Space them 60 to 100 cells apart.')
def _(c): c.rect(3, 0, 8, 80, MATTE).rect(0, 80, 14, 8, OXIDE)
@_s('Kiln arch', 78, 72, 'A dark mouth with a pale ring for a real fire. Put fuel on the hearth; the smoke needs a hole above.')
def _(c):
    c.rect(0, 0, 78, 72, KILN).rect(0, 0, 78, 5, GLAZE).disc(39, 39, 29, 'empty').rect(10, 39, 59, 33, 'empty')
    for a in range(0, 181, 4): x, y = round(39+31*np.cos(np.radians(a))), round(39-31*np.sin(np.radians(a))); c.rect(x-1, y-1, 3, 3, LIME)
    c.rect(10, 68, 59, 4, 'hearthstone').rect(33, 0, 12, 12, 'empty')
@_s('Dressed steps', 32, 48, 'Climbs 48 cells to the right. Flip H for the other hand. Each step is 6 high, which a walker can take.')
def _(c): [c.rect(k*4, 42-k*6, 32-k*4, 6, DRESS) for k in range(8)]
@_s('Bone machine casing', 58, 52, 'The one bright object on a dark wall. A second one beside it weakens both.')
def _(c): c.rect(0, 6, 58, 46, SOOT).rect(6, 14, 46, 38, BONE).rect(12, 20, 34, 12, SCORED).rect(6, 48, 46, 4, OXIDE).rect(18, 0, 22, 14, EDGE)
@_s('Lamp that stays lit', 9, 14, 'Join a signal wire to the bottom cell. A pulse latches the mesh and the lamp stays on until an Inhibitor touches the mesh.')
def _(c): c.rect(0, 0, 9, 8, MATTE).rect(1, 1, 7, 6, LA).rect(4, 7, 1, 1, MESH).rect(4, 8, 1, 6, SYN)
@_s('Lamp that blinks', 9, 14, 'Join a signal wire to the bottom cell. Each pulse lights it for about three seconds.')
def _(c): c.rect(0, 0, 9, 8, MATTE).rect(1, 1, 7, 6, LR).rect(4, 7, 1, 7, SYN)
@_s('Fire sense plate', 12, 7, 'The red cell on the right end must touch the flame or burning fuel. Wire leaves on the left. One pulse each time fire arrives.')
def _(c): c.rect(0, 0, 12, 7, MATTE).rect(0, 3, 11, 1, SYN).rect(11, 3, 1, 1, 'thermo-cell')
@_s('Weighing plate', 40, 12, 'Powder on the middle, or a vehicle or runner passing just above, sends one pulse down the wire below. Liquid does not count.')
def _(c): c.rect(0, 0, 2, 7, SILVER).rect(38, 0, 2, 7, SILVER).rect(0, 3, 40, 4, SILVER).rect(20, 3, 1, 1, 'load-cell').rect(20, 4, 1, 8, SYN).rect(2, 7, 6, 5, TAR).rect(32, 7, 6, 5, TAR)
@_s('Shutter, 16 wide', 24, 46, 'Hangs up to 40 cells of slats. Each pulse on the top wire opens or closes it. Needs clear space below the head.')
def _(c): c.rect(0, 0, 24, 6, BAND).rect(0, 6, 4, 40, MATTE).rect(20, 6, 4, 40, MATTE).rect(4, 5, 16, 1, 'shutter-cell').rect(4, 6, 16, 40, 'shutter-slat').rect(11, 0, 1, 5, SYN)
@_s('Pulse burner', 22, 12, 'A pulse on the left wire fires the plug and lights the peat. Twelve charges; peat burns for a long time.')
def _(c): c.rect(0, 8, 22, 4, SOOT).rect(0, 7, 6, 1, SYN).rect(6, 7, 1, 1, 'glow-plug').rect(7, 5, 13, 3, 'peat-block').rect(20, 2, 2, 6, SOOT)
PALE_, SHEET = 'reinforced-concrete@concrete-worn', 'steel-plate@steel-matte'
@_t('Hung deck', 32, 14, 'A floor over open air. One tile high. The pale lip is what you stand on; finish each end with a Deck end. It needs a hanger or a wall, or it falls when loose.')
def _(c): c.rect(0, 0, 32, 14, SOOT).rect(0, 0, 32, 3, PALE_).rect(0, 12, 32, 2, SHEET).rect(31, 3, 1, 9, SHEET)
@_s('Deck end', 5, 14, 'Caps a Hung deck. Stripes and a lamp say: the floor stops here. Flip H for the other side.')
def _(c): c.rect(0, 0, 5, 14, 'hazard-stripe').rect(3, 4, 2, 3, 'neon-amber')
@_s('Bulkhead, 34 clear', 16, 74, 'A doorway with 34 cells of real headroom under the stripe: Scout needs 19, a buggy 20, Wisp 11. Stand its foot on the floor line. Check with Clearance.')
def _(c): c.rect(0, 0, 16, 40, SHEET).rect(0, 35, 16, 5, 'hazard-stripe').rect(0, 73, 1, 1, SHEET).rect(15, 73, 1, 1, SHEET)
@_s('Hop step, 8 high', 64, 10, 'The tallest step Gyrocrate takes on a wound hop. Give it 150 cells of level run before and room to roll after.')
def _(c): c.rect(0, 0, 64, 10, SOOT).rect(0, 0, 64, 3, PALE_).rect(0, 0, 3, 4, 'hazard-stripe')
@_s('Haul slope, climbs right', 144, 56, 'Rises 40 in 144: about the steepest Scout climbs. One cell a step at 3 in 8 stalls it. Flip H for the other hand.')
def _(c):
    for x in range(144): u = x/143; y = round(40*(1-(u*u*(3-2*u)*.35+u*.65))); c.rect(x, y, 1, 16, SOOT).rect(x, y, 1, 3, PALE_)
@_s('Flooded dip', 288, 60, 'A road that holds water, 36 deep. Set the top row level with the road each side. Drain it with a pump intake on the flat part and it can be driven.')
def _(c):
    for x in range(288):
        u = min(x/110, (287-x)/110, 1.); d = round(40*(u*u*(3-2*u)*.35+u*.65)); c.rect(x, d, 1, 16, SOOT).rect(x, d, 1, 3, PALE_); d > 4 and c.rect(x, 4, 1, d-4, 'water')
@_s('Flood door header', 60, 24, 'Hang it over the middle of a Flooded dip and put a valve 2 wide and 32 tall in the slot. Link the valve to a dry sill.')
def _(c): c.rect(0, 0, 60, 8, SHEET).rect(0, 0, 60, 3, PALE_).rect(22, 8, 16, 16, SHEET).rect(22, 19, 16, 5, 'hazard-stripe').rect(26, 10, 8, 7, LR)
def pack(a):
    left, rects = a.astype(int).copy(), []; H, W = a.shape
    for y in range(H):
        x = 0
        while x < W:
            v = left[y, x]
            if not v: x += 1; continue
            w = 1
            while x+w < W and left[y, x+w] == v: w += 1
            h = 1
            while y+h < H and (left[y+h, x:x+w] == v).all(): h += 1
            left[y:y+h, x:x+w] = 0; rects.append([x, y, w, h, int(v)]); x += w
    return rects
def files():
    for name, tile, use, a in ITEMS:
        assert len(name) <= 48 and len(use) <= 240, name
        yield KIT/(('tile-' if tile else 'stamp-')+re.sub('[^a-z0-9]+', '-', name.lower()).strip('-')+'.json'), json.dumps(dict(format='cybersand-material-stamp', version=1, looks=1 if (a > 255).any() else 0, name=name, use=use, tile=tile, size=[a.shape[1], a.shape[0]], rects=pack(a)), separators=(',', ':'))+'\n'
def item(name): return next(a for n, _, _, a in ITEMS if n == name)
def put(a, name, x, y):
    s = item(name); d = a[y:y+s.shape[0], x:x+s.shape[1]]; d[s > 0] = s[s > 0]
def trial(out):
    """each working stamp joined to the next: weight > shutter; fire > steady lamp and blinking lamp; pulse > burner"""
    r = Room('Kit-Trial', ''); a, c = r.a, r.c; c.rect(0, 236, CW, 20, 'wall'); put(a, 'Weighing plate', 40, 60); put(a, 'Shutter, 16 wide', 140, 90)
    wire(c, (60, 72), (60, 80), (151, 80), (151, 90))
    c.rect(160, 100, 40, 2, 'wall').rect(198, 70, 2, 32, 'wall')
    put(a, 'Pulse burner', 240, 200); wire(c, (151, 80), (230, 80), (230, 207), (240, 207)); put(a, 'Fire sense plate', 264, 196); a[196:203, 264:276] = a[196:203, 264:276][:, ::-1]; c.rect(260, 202, 2, 6, 'peat-block').rect(262, 199, 2, 9, 'peat-block')
    put(a, 'Lamp that stays lit', 300, 150); put(a, 'Lamp that blinks', 330, 150); wire(c, (276, 199), (304, 199), (304, 163)); wire(c, (304, 199), (334, 199), (334, 163))
    r.triggers = {'pour sand on the plate': (52, 40, 20, 8, 'sand')}
    slat = (144, 110, 16, 20); got = []
    for shift in ((0, 0), (13, 7), (50, 61)):
        r.stages = [('peat lights', (246, 200, 18, 10), 'peat-block*', 20), ('steady lamp', (300, 150, 9, 8), 'signal-lamp*', 40), ('blinking lamp', (330, 150, 9, 8), 'signal-lamp*', 40)]
        fr, g, ms = run(r, Path(out)/f'kit{shift[0]}', shift=shift, ticks=2400); dx, dy = shift
        n = lambda f, b, m: int((f[b[1]+dy:b[1]+dy+b[3], b[0]+dx:b[0]+dx+b[2], 0] == ID[m]).sum()); lit = lambda f, x: int((f[150+dy:158+dy, x+dx:x+dx+9][..., 1] > 80).sum())
        got.append((g, n(fr[0][1], slat, 'shutter-slat'), n(fr[-1][1], slat, 'shutter-slat'), lit(fr[-1][1], 300), min(lit(f, 330) for t, f in fr if t > g[2][1])))
    ok = all(all(t for _, t in g) and s0 == 320 and s1 == 0 and keep >= 40 and gone == 0 for g, s0, s1, keep, gone in got); print('ok' if ok else 'BAD', got); return ok
def layout():
    """every item once, tiles repeated, on an empty canvas"""
    a = np.zeros((512, 512), np.uint16); x = y = 8; row = 0
    for name, tile, use, s in ITEMS:
        t = np.tile(s, (1 if s.shape[0] <= 12 or 'one tile high' in use.lower() else 2, 2)) if tile else s; h, w = t.shape
        if x+w > 504: x, y, row = 8, y+row+8, 0
        a[y:y+h, x:x+w] = t; x += w+8; row = max(row, h)
    return a
def sheet(out):
    import verify_finish as v
    print(v.photograph(out, 'Kit', layout(), [dict(view=[0, 0, 512, 288], tick=0, name='kit')]))
if __name__ == '__main__':
    mode = sys.argv[1] if len(sys.argv) > 1 else ''
    if mode == 'try': sys.exit(0 if trial(sys.argv[2]) else 1)
    if mode == 'sheet': sheet(sys.argv[2]); sys.exit(0)
    want = dict(files()); have = set(KIT.glob('*.json')); bad = [p.name for p, t in want.items() if not p.exists() or p.read_text('utf8') != t]+[p.name for p in have-set(want)]
    if mode == '--check': print('stale:' if bad else 'kit current', *bad); sys.exit(1 if bad else 0)
    KIT.mkdir(parents=True, exist_ok=True); [p.write_text(t, 'utf8', newline='\n') for p, t in want.items()]; print(len(want), 'items')
