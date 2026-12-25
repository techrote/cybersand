"""floors.py [preview.png] : draws the tower floor library as real materials and writes godot/data/collapse/floors.*

A floor is one C-shaped room box, 120 wide: a slab, a room open on its right side, a slab. It stands on two legs in an open
storey. The open side faces the shaft, where Afterimage climbs: 34 cells from floor to floor, and the stack across the shaft
is set 17 lower or higher, so every leap is half a floor. workbench_tower_plan.gd stacks floors, mirrors them for the other
side of a shaft and works out the joints and what each has to carry.
Everything in a room has to be able to fall with it. A material that is hard but cannot come loose would hang in the air
when its floor goes, so only structural kinds, things that flow or crawl, and soft plants are let in. draw() checks that."""
import sys, json, zlib, hashlib
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parents[1]/'exemplar_maps')]
from art import *
OUT = REPO/'godot/data/collapse'; W, BOX, OPEN, T, LEGS, LEG = 120, 40, 28, 6, (0, 64), 8
TALL = 72            # rows above a crown's feet; a floor uses the rows from TALL down
H = TALL+BOX+OPEN; STRUCT = {1, 7, 31, 40, 43, 57, 58, 62, 63, 64, 66, 70, 71, 72}
CAT = json.loads((REPO/'materials/catalogue/catalogue.json').read_text('utf8'))['native']; CAP = {r['id']: r['hard_surface'] for r in CAT['capabilities']}
FALLS = STRUCT | {0} | {m['id'] for m in CAT['materials'] if m['valid'] and (m['movable'] or not CAP[m['id']])}
WARM, COOL, DARK, NIGHT, SIGNAL = 'dark-glass@glass-lit', 'dark-glass@glass-lit-cool', PANE, 'painted-steel@paint-midnight', 'painted-steel@paint-signal'
CLEAR, TILE, BRICK, WOOD, WALL = 'chemical-glass', 'ceramic-tile', 'red-brick', 'wood', 'wall'
R0, F = TALL+T, TALL+BOX-T       # first row of the room, and the row its floor begins
class Look:
    """how one theme builds: slab, its underside line, wall, cladding, window, lamp"""
    def __init__(s, slab=PALE, line=MATTE, wall=BOARD, clad=NIGHT, window=WARM, lamp=WARM): s.slab, s.line, s.wall, s.clad, s.window, s.lamp = slab, line, wall, clad, window, lamp
LOOKS = dict(aqua=Look(CONC, OXIDE, GLAZE, BAND, COOL, COOL), garden=Look(PALE, BAND, LIME, BAND, FLUTE, WARM), lab=Look(TILE, EDGE, LIME, BONE, COOL, COOL), forge=Look(SOOT, OXIDE, KILN, OXIDE, AMBER, AMBER),
             powder=Look(BOARD, SIGNAL, BRICK, SIGNAL, WARM, WARM), cold=Look(EDGE, BONE, BONE, BONE, COOL, COOL), silo=Look(BOARD, SCORED, 'corrugated-steel', 'corrugated-steel', AMBER, AMBER),
             hotel=Look(PALE, BRICK, LIME, OXIDE, WARM, WARM), vault=Look(MATTE, EDGE, SCORED, MATTE, DARK, AMBER), frame=Look(CONC, SIGNAL, EDGE, SIGNAL, 0, WARM), trays=Look(PALE, BAND, BAND, BAND, FLUTE, WARM), chem=Look(TILE, SIGNAL, LIME, BONE, COOL, COOL), freight=Look(CONC, SIGNAL, SCORED, 'corrugated-steel', AMBER, AMBER),
             smart=Look(BONE, EDGE, BONE, BONE, COOL, COOL), hydro=Look(BONE, BAND, GLAZE, BONE, FLUTE, WARM), arms=Look(MATTE, SIGNAL, SCORED, NIGHT, AMBER, AMBER))
class Floor:
    def __init__(s, key, theme, name, hint, kind='floor'): s.key, s.theme, s.name, s.hint, s.kind, s.p, s.k = key, theme, name, hint, kind, Plane(W, H), LOOKS[theme]
    def lamp(s, x, y, w=10, m=None): s.p.rect(x-1, y, 2, 2, MATTE).rect(x-w//2, y+2, w, 3, m or s.k.lamp); return s
    def shell(s):
        p, k = s.p, s.k
        for y in (TALL, F): p.rect(0, y, W, T, k.slab).rect(0, y+T-1, W, 1, k.line)
        p.rect(0, R0, LEG, F-R0, k.wall)
        if k.window: p.rect(3, R0, 5, F-R0, 0).rect(0, R0, 3, F-R0, k.clad).rect(0, R0+5, 3, F-R0-10, k.window).rect(3, R0, 5, 4, k.wall).rect(3, F-5, 5, 5, k.wall)
        p.rect(W-3, TALL, 3, T, k.clad).rect(W-3, F, 3, T, k.clad)
        s.lamp(94, F+T, 12); return s
    def tank(s, x, y, w, h, m, glass=CLEAR, full=1.):
        """an open tank standing on or hung from something; its wall and floor are two thick"""
        d = round((h-3)*full); s.p.rect(x, y, 3, h, glass).rect(x+w-3, y, 3, h, glass).rect(x, y+h-3, w, 3, glass).rect(x+3, y+h-3-d, w-6, d, m); return s
    def shelf(s, x, y, w, n, fill, drop=8, m='steel-grating', post=EDGE):
        s.p.rect(x, y-n*drop, 2, n*drop, post).rect(x+w-2, y-n*drop, 2, n*drop, post)
        for i in range(n):
            q = y-i*drop-2; s.p.rect(x+2, q, w-4, 2, m)
            if fill: s.p.rect(x+4, q-3, w-8, 3, fill if isinstance(fill, str) else fill[i % len(fill)])
        return s
    def table(s, x, y, w=16, h=8, m=WOOD): s.p.rect(x, y-h, w, 2, m).rect(x+1, y-h, 2, h, MATTE).rect(x+w-3, y-h, 2, h, MATTE); return s
FLOORS = []
def floor(key, theme, name, hint): return lambda f: FLOORS.append((Floor(key, theme, name, hint), f)) or f
def crown(key, theme, name, hint): return lambda f: FLOORS.append((Floor(key, theme, name, hint, 'crown'), f)) or f
# ---- Tidehouse: water everywhere, held by glass
@floor('aqua-reef', 'aqua', 'Reef tank', 'A full tank with weed in it. Break the glass and it empties down the shaft.')
def _(s, p): s.tank(8, R0+3, 66, 25, 'water', full=.92); p.rect(11, F-6, 60, 3, 'sand'); [p.rect(x, F-6-h, 2, h, 'giant-kelp') for x, h in ((18, 11), (30, 15), (44, 9), (58, 13))]; p.rect(24, F-9, 9, 6, 'red-brick').rect(48, F-10, 6, 7, GLAZE)
@floor('aqua-shelves', 'aqua', 'Hatchery', 'Six small tanks on racks.')
def _(s, p):
    for x in (12, 42):
        p.rect(x, F-25, 2, 25, EDGE).rect(x+24, F-25, 2, 25, EDGE)
        for y in (F-1, F-13): p.rect(x, y-1, 26, 2, EDGE); s.tank(x+2, y-10, 22, 9, 'water')
    p.rect(74, F-4, 9, 4, GLAZE)
@floor('aqua-pump', 'aqua', 'Pump hall', 'Brine in the sump, pumps on the slab.')
def _(s, p):
    for x in (12, 40): p.rect(x, F-14, 20, 14, BAND).rect(x+3, F-11, 14, 5, EDGE).rect(x+8, R0, 4, F-14-R0, OXIDE)
    p.rect(64, F-7, 3, 7, WALL).rect(8, F-3, 56, 3, 'brine'); p.rect(12, F-14, 20, 14, BAND).rect(15, F-11, 14, 5, EDGE).rect(40, F-14, 20, 14, BAND).rect(43, F-11, 14, 5, EDGE)
@crown('aqua-crown', 'aqua', 'Header tank', 'A roof full of water.')
def _(s, p): s.tank(2, TALL-44, 112, 32, 'water', EDGE, .9); [p.rect(x, TALL-12, 8, 12, OXIDE) for x in (4, 34, 76, 104)]; p.rect(56, TALL-66, 3, 54, OXIDE).rect(50, TALL-66, 15, 4, COOL); p.rect(2, TALL-15, 112, 3, EDGE)
# ---- Glasshouse: soil, soft plants, water
@floor('garden-beds', 'garden', 'Growing beds', 'Moss and fern over wet beds. All of it burns.')
def _(s, p):
    for x, low, high in ((10, 'carpet-moss', 'fern-bracken'), (42, 'plant', 'meadow-grass')): p.rect(x, F-9, 28, 9, BRICK).rect(x+2, F-9, 24, 6, low).rect(x+2, F-11, 24, 2, 'water').rect(x+1, F-12, 1, 3, BRICK).rect(x+26, F-12, 1, 3, BRICK).rect(x+4, F-19, 20, 8, high)
    s.lamp(26, R0, 16, WARM); s.lamp(58, R0, 16, WARM)
@floor('garden-pond', 'garden', 'Lily pond', 'A shallow pond that drains when the slab cracks.')
def _(s, p): p.rect(8, F-12, 62, 12, BRICK).rect(11, F-10, 56, 8, 'water').rect(8, F-13, 3, 1, LIME).rect(67, F-13, 3, 1, LIME); [p.rect(x, F-11, 9, 1, 'water-lily') for x in (15, 32, 50)]; p.rect(20, R0, 3, 9, 'hanging-epiphyte').rect(40, R0, 3, 12, 'hanging-epiphyte').rect(57, R0, 3, 8, 'hanging-epiphyte')
@floor('garden-fungus', 'garden', 'Mushroom cellar', 'Fungus on every shelf, puffballs on the floor.')
def _(s, p): s.shelf(11, F, 26, 3, ('fungus', 'myco-network', 'fungus')); s.shelf(43, F, 26, 3, ('myco-network', 'fungus', 'puffball-colony')); [p.rect(x, F-3, 5, 3, 'puffball-colony') for x in (74, 82)]
@crown('garden-crown', 'garden', 'Palm court', 'A glass roof over a wild garden.')
def _(s, p):
    p.rect(2, TALL-6, 116, 6, BRICK).rect(6, TALL-6, 108, 3, 'carpet-moss').rect(6, TALL-8, 108, 2, 'water')
    for x in range(2, 119, 29): p.rect(x, TALL-40, 2, 36, BAND)
    p.poly([(2, TALL-38), (60, TALL-62), (118, TALL-38), (118, TALL-42), (60, TALL-66), (2, TALL-42)], FLUTE); p.rect(2, TALL-40, 117, 2, BAND); [p.rect(x, TALL-8-h, 9, h, m) for x, h, m in ((12, 16, 'fern-bracken'), (40, 24, 'plant'), (66, 14, 'lantern-bloom'), (98, 20, 'meadow-grass'))]
# ---- Acid Works. Only Wall is safe from acid
@floor('lab-vats', 'lab', 'Acid vats', 'Two vats. What spills eats the legs of the floor below.')
def _(s, p): [s.tank(x, F-19, 26, 19, 'acid', WALL, .85) for x in (11, 42)]; p.rect(8, R0, 62, 3, EDGE).rect(23, R0+3, 3, 3, EDGE).rect(54, R0+3, 3, 3, EDGE)
@floor('lab-sodium', 'lab', 'Sodium store', 'Sodium on a rack over an open tank of water. Do not shake it.')
def _(s, p): s.tank(10, F-9, 58, 9, 'water', TILE, .8); p.rect(12, F-24, 2, 15, EDGE).rect(64, F-24, 2, 15, EDGE).rect(12, F-17, 54, 2, EDGE).rect(18, F-21, 42, 4, 'sodium').rect(14, F-20, 2, 3, EDGE).rect(62, F-20, 2, 3, EDGE)
@floor('lab-sludge', 'lab', 'Waste hold', 'Toxic sludge behind thin glass, fuel gas under the ceiling.')
def _(s, p): s.tank(9, F-15, 60, 15, 'toxic-sludge', CLEAR, .85); p.rect(8, R0, 64, 5, 'fuel-gas').rect(72, R0, 3, 9, TILE)
@crown('lab-crown', 'lab', 'Scrubber', 'The roof tank is acid.')
def _(s, p): s.tank(8, TALL-34, 64, 28, 'acid', WALL, .7); p.rect(12, TALL-6, 8, 6, WALL).rect(60, TALL-6, 8, 6, WALL); p.rect(86, TALL-68, 14, 68, BONE).rect(84, TALL-68, 18, 4, SIGNAL).rect(86, TALL-40, 14, 3, SIGNAL); p.rect(72, TALL-20, 14, 4, EDGE)
# ---- Crucible: lava in Wall, coal and oil beside it
@floor('forge-crucible', 'forge', 'Crucible', 'Lava in a lined pot. Oil next door.')
def _(s, p): s.tank(10, F-17, 34, 17, 'lava', WALL, .75); s.tank(48, F-15, 22, 15, 'oil', MATTE, .85); p.rect(8, R0, 62, 3, OXIDE).rect(25, R0+3, 4, 5, OXIDE)
@floor('forge-coal', 'forge', 'Coal bunker', 'Coal to the ceiling. One spark is enough.')
def _(s, p): p.rect(66, F-20, 4, 20, KILN).rect(8, F-19, 58, 19, 'coal').rect(8, F-22, 20, 3, 'coal'); s.lamp(50, R0, 10)
@floor('forge-press', 'forge', 'Press shop', 'Heavy machines on a thin floor.')
def _(s, p): [p.rect(x, F-24, 24, 24, SCORED).rect(x+4, F-18, 16, 8, 0).rect(x+7, F-18, 10, 4, EDGE).rect(x+4, F-10, 16, 3, OXIDE) for x in (11, 42)]
@crown('forge-crown', 'forge', 'Twin stacks', 'Two chimneys and a slag tank.')
def _(s, p): [p.rect(x, TALL-h, 16, h, KILN).rect(x-2, TALL-h, 20, 4, OXIDE).rect(x, TALL-h//2, 16, 3, OXIDE) for x, h in ((8, 70), (32, 58))]; s.tank(62, TALL-24, 44, 18, 'lava', WALL, .6); p.rect(66, TALL-6, 8, 6, WALL).rect(94, TALL-6, 8, 6, WALL); p.rect(48, TALL-14, 14, 4, OXIDE).rect(24, TALL-30, 8, 3, OXIDE)
# ---- Fireworks: powder, and trails of it from floor to floor
@floor('powder-store', 'powder', 'Powder store', 'Eight kegs and a trail to the shaft.')
def _(s, p):
    for x in (11, 26, 41, 56):
        for y in (F-10, F-21): p.rect(x, y, 13, 10, WOOD).rect(x+2, y+2, 9, 6, 'gunpowder')
        p.rect(x+3, F-11, 7, 1, WOOD)
    p.rect(69, F-1, 48, 1, 'gunpowder')
@floor('powder-bench', 'powder', 'Rocket bench', 'Half-built shells and open powder.')
def _(s, p): p.rect(36, F-2, 80, 2, 'gunpowder'); s.table(12, F, 24); s.table(42, F, 24); p.rect(14, F-11, 20, 3, 'gunpowder').rect(44, F-11, 9, 3, 'gunpowder').rect(56, F-14, 7, 6, 'coal')
@floor('powder-gas', 'powder', 'Gas works', 'A hood full of fuel gas over loose powder.')
def _(s, p): p.rect(66, R0, 4, 17, BRICK).rect(8, R0, 58, 13, 'fuel-gas'); p.rect(12, F-4, 48, 4, 'gunpowder')
@crown('powder-crown', 'powder', 'Mortar rack', 'The finale, pointed at the sky.')
def _(s, p):
    p.rect(4, TALL-6, 112, 6, BOARD)
    for i, x in enumerate(range(10, 104, 16)): h = 24+6*(i % 3); p.rect(x, TALL-6-h, 12, h, OXIDE).rect(x+3, TALL-6-h, 6, h-4, 'gunpowder')
# ---- Cold store: brine, slush, foam; pale steel
@floor('cold-brine', 'cold', 'Brine bath', 'Brine to the knees in every rack.')
def _(s, p): s.tank(10, F-20, 28, 20, 'brine', EDGE, .9); s.tank(42, F-20, 26, 20, 'slush', EDGE, .9)
@floor('cold-salt', 'cold', 'Salt room', 'Salt to the ceiling.')
def _(s, p): p.rect(64, F-24, 4, 24, EDGE).rect(8, F-20, 56, 20, 'salt').rect(12, F-22, 34, 2, 'salt')
@floor('cold-foam', 'cold', 'Panel room', 'Racks packed in foam that eats fire.')
def _(s, p): s.shelf(11, F, 26, 3, 'reactive-foam', post=BONE); s.shelf(43, F, 26, 3, ('slush', 'reactive-foam', 'reactive-foam'), post=BONE)
@crown('cold-crown', 'cold', 'Chiller', 'Fans over a slush tank.')
def _(s, p): s.tank(6, TALL-26, 108, 20, 'slush', EDGE, .85); [p.rect(x, TALL-6, 8, 6, EDGE) for x in (10, 56, 102)]; [p.rect(x, TALL-42, 26, 16, BONE).rect(x+3, TALL-39, 20, 10, DARK) for x in (10, 47, 84)]; p.rect(6, TALL-28, 108, 2, EDGE)
# ---- Granary: everything here pours
@floor('silo-sand', 'silo', 'Sand hopper', 'Sixty tonnes of sand on one slab.')
def _(s, p): p.poly([(8, R0+2), (72, R0+2), (72, F-1), (8, F-1)], 'sand'); p.rect(70, R0, 4, F-R0, SCORED)
@floor('silo-dust', 'silo', 'Flour loft', 'Loose dust. It burns all at once.')
def _(s, p): p.rect(66, F-18, 4, 18, SCORED).rect(8, F-15, 58, 15, 'dust'); s.lamp(36, R0, 10)
@floor('silo-seed', 'silo', 'Seed bank', 'Seeds that sprout where they land in water.')
def _(s, p):
    for x in (10, 30, 50): p.rect(x, F-20, 2, 20, SCORED).rect(x+16, F-20, 2, 20, SCORED).rect(x+2, F-17, 14, 17, 'seed')
@crown('silo-crown', 'silo', 'Twin silos', 'Two full silos on short legs.')
def _(s, p):
    for x, m in ((6, 'sand'), (64, 'coal')): p.rect(x, TALL-60, 50, 48, 'corrugated-steel').rect(x+3, TALL-54, 44, 39, m).rect(x-2, TALL-62, 54, 3, SCORED).rect(x+6, TALL-12, 8, 12, SCORED).rect(x+36, TALL-12, 8, 12, SCORED)
    p.rect(56, TALL-32, 8, 4, SCORED)
# ---- Grand Hotel: furniture and baths
@floor('hotel-suite', 'hotel', 'Suite', 'A bed, a wardrobe and a lamp left on.')
def _(s, p): p.rect(11, F-7, 26, 7, BRICK).rect(11, F-12, 5, 5, WOOD).rect(17, F-9, 20, 2, BONE).rect(44, F-22, 14, 22, WOOD).rect(50, F-21, 1, 20, MATTE); s.table(64, F, 12, 8); p.rect(67, F-13, 6, 5, WARM); s.lamp(26, R0, 14)
@floor('hotel-bath', 'hotel', 'Baths', 'Three full tubs on a tiled floor.')
def _(s, p): p.rect(8, F-2, 74, 2, TILE); [s.tank(x, F-12, 20, 10, 'water', TILE, .85) for x in (11, 35, 59)]; s.lamp(30, R0, 14, COOL)
@floor('hotel-bar', 'hotel', 'Bar', 'Oil lamps, bottles and a lot of wood.')
def _(s, p): p.rect(34, F-10, 30, 10, WOOD).rect(32, F-12, 34, 2, OXIDE); p.rect(9, F-24, 2, 24, WOOD).rect(24, F-24, 2, 24, WOOD); [p.rect(11, F-y, 13, 2, WOOD).rect(12, F-y-4, 3, 4, CLEAR).rect(17, F-y-4, 3, 4, FLUTE) for y in (3, 10, 17)]; [p.rect(x, F-6, 6, 2, BRICK).rect(x+2, F-4, 2, 4, MATTE) for x in (70, 82)]; s.lamp(48, R0, 14)
@crown('hotel-crown', 'hotel', 'Roof pool', 'A pool, a bar and a sign.')
def _(s, p): s.tank(4, TALL-14, 74, 14, 'water', TILE, .85); p.rect(86, TALL-54, 3, 54, MATTE).rect(109, TALL-54, 3, 54, MATTE).rect(76, TALL-3, 34, 3, TILE).rect(82, TALL-56, 34, 20, NIGHT).rect(85, TALL-53, 28, 14, WARM)
# ---- Vault: the heaviest floors there are
@floor('vault-safe', 'vault', 'Strongroom', 'A solid steel safe. It goes through whatever it lands on.')
def _(s, p): p.rect(10, F-26, 58, 26, SCORED).rect(16, F-21, 46, 16, MATTE).rect(20, F-18, 38, 10, AMBER).rect(62, F-16, 4, 6, OXIDE)
@floor('vault-mercury', 'vault', 'Mercury hall', 'Thirteen times as heavy as water, and it runs.')
def _(s, p): s.tank(10, F-12, 58, 12, 'mercury', SCORED, .8); p.rect(8, R0, 62, 4, SCORED)
@floor('vault-boxes', 'vault', 'Deposit boxes', 'A wall of little doors.')
def _(s, p): p.rect(10, F-24, 58, 24, EDGE); [p.rect(x, y, 8, 5, MATTE).rect(x+6, y+2, 1, 1, SIGNAL) for x in range(12, 64, 9) for y in range(F-23, F-3, 6)]
@crown('vault-crown', 'vault', 'Steel dome', 'One piece of steel.')
def _(s, p): p.ell(60, TALL, 52, 36, SCORED).ell(60, TALL, 44, 28, MATTE).ell(60, TALL, 36, 20, SCORED); p.a[TALL:] = 0; p.rect(58, TALL-58, 4, 24, EDGE).rect(54, TALL-60, 12, 3, AMBER)
# ---- Unfinished: bare frame
@floor('frame-bare', 'frame', 'Bare slab', 'Nothing here yet.')
def _(s, p): p.rect(12, F-5, 20, 5, WOOD).rect(14, F-9, 14, 4, WOOD); p.rect(50, F-3, 16, 3, 'steel-grating')
@floor('frame-pour', 'frame', 'Fresh pour', 'Wet cement in its forms. It sets while you are busy.')
def _(s, p): s.tank(10, F-12, 58, 12, 'cement', WOOD, .8); p.rect(8, R0, 5, F-R0-12, EDGE)
@floor('frame-scaffold', 'frame', 'Scaffold', 'Gratings on thin poles.')
def _(s, p): [p.rect(x, R0, 2, F-R0, EDGE) for x in (14, 34, 54)]; p.rect(12, F-12, 46, 2, 'steel-grating').rect(12, F-21, 30, 2, 'steel-grating').rect(38, F-15, 9, 3, WOOD)
@crown('frame-crown', 'frame', 'Tower crane', 'A jib with a concrete block at each end.')
def _(s, p): p.rect(52, TALL-52, 3, 52, SIGNAL).rect(65, TALL-52, 3, 52, SIGNAL); [p.rect(55, y, 10, 2, SIGNAL) for y in range(TALL-50, TALL-4, 11)]; p.rect(2, TALL-57, 116, 5, SIGNAL).rect(6, TALL-52, 16, 12, CONC).rect(100, TALL-52, 2, 16, EDGE).rect(92, TALL-36, 18, 10, CONC)
# ======== the six concept towers. Bunkers are fixed ground under the street, so any material may live in them
def bunker(key, theme, name, hint): return lambda f: FLOORS.append((Floor(key, theme, name, hint, kind='bunker'), f)) or f
def load(key, name, hint): return lambda f: FLOORS.append((Floor(key, 'freight', name, hint, kind='load'), f)) or f
def tray(s, x, y, w, low, high, tall, wet=True):
    """a planted tray hung in a frame, dripped on from a gutter"""
    p = s.p; p.rect(x, y-5, 2, 5, BAND).rect(x+w-2, y-5, 2, 5, BAND).rect(x, y-2, w, 2, BAND).rect(x+2, y-5, w-4, 3, low).rect(x+3, y-5-tall, w-6, tall, high)
    if wet: p.rect(x+2, y-6, w-4, 1, 'water')
def growlight(s, x, y, w, m=None): s.p.rect(x+2, y, 1, 3, MATTE).rect(x+w-3, y, 1, 3, MATTE).rect(x, y+3, w, 2, m or 'dark-glass@glass-lit')
def drum(s, x, y, m, w=9, h=13, body=OXIDE): s.p.rect(x, y-h, w, h, body).rect(x+2, y-h+2, w-4, h-4, m)
# ---- Shattered greenhouse: trays to climb, grow-lights, gutters, and a front that has already given way
@floor('trays-steps', 'trays', 'Climbing trays', 'Three planted trays like stairs. The gutter over them still drips.')
def _(s, p):
    for x, y, a, b, h in ((9, F-17, 'carpet-moss', 'fern-bracken', 4), (33, F-9, 'plant', 'meadow-grass', 5), (57, F, 'carpet-moss', 'fern-bracken', 7)): p.rect(x+2, y, 2, F-y, BAND).rect(x+19, y, 2, F-y, BAND); tray(s, x, y, 23, a, b, h)
    p.rect(8, R0, 74, 2, EDGE).rect(80, R0, 2, 5, EDGE).rect(8, R0+5, 74, 1, EDGE).rect(10, R0+2, 70, 3, 'water').rect(44, R0+5, 1, 1, 0)
@floor('trays-broken', 'trays', 'Broken bay', 'The front is out, the floor is glass, and the weeds have moved in.')
def _(s, p):
    p.rect(0, R0+7, 3, 9, 0).rect(0, R0+19, 3, 4, 0).rect(3, R0, 4, F-R0, BAND); p.rect(9, F-3, 34, 3, 'cullet').rect(12, F-5, 20, 2, 'cullet'); p.rect(46, F-14, 26, 14, 0); tray(s, 46, F, 28, 'carpet-moss', 'meadow-grass', 11)
    for x, h in ((14, 12), (22, 7), (31, 15)): p.rect(x, R0, 4, h, 'hanging-epiphyte')
    p.line([(56, R0), (66, R0+7)], BAND, 2)
@floor('trays-lights', 'trays', 'Propagation', 'Seedlings under lamps, tank and pump alongside.')
def _(s, p):
    for y in (F, F-14): tray(s, 9, y, 40, 'plant', 'meadow-grass', 3); growlight(s, 12, y-14, 34) if y == F else growlight(s, 12, R0, 34)
    p.rect(9, F-16, 2, 16, BAND).rect(47, F-16, 2, 16, BAND); s.tank(53, F-13, 20, 13, 'water', FLUTE); p.rect(61, R0, 3, 12, EDGE); [p.rect(x, R0, 2, F-14-R0, MATTE) for x in (9, 47)]
@crown('trays-crown', 'trays', 'Shattered roof', 'Half the panes are gone. The header tank is not.')
def _(s, p):
    p.rect(2, TALL-6, 116, 6, BRICK).rect(6, TALL-6, 108, 3, 'carpet-moss'); [p.rect(x, TALL-44+(x % 7), 2, 40-(x % 7), BAND) for x in (2, 25, 48, 94, 117)]; p.rect(2, TALL-24, 116, 2, BAND)
    p.line([(3, TALL-42), (40, TALL-60)], BAND, 3); p.line([(40, TALL-60), (52, TALL-54)], BAND, 3); p.line([(94, TALL-41), (117, TALL-38)], BAND, 2)
    [p.rect(x, y, w, h, FLUTE) for x, y, w, h in ((4, TALL-40, 9, 16), (27, TALL-36, 12, 12), (71, TALL-34, 7, 10), (96, TALL-38, 9, 14))]; s.tank(48, TALL-44, 44, 20, 'water', EDGE, .85); [p.rect(x, TALL-6-h, 10, h, m) for x, h, m in ((10, 12, 'fern-bracken'), (34, 15, 'plant'), (74, 10, 'lantern-bloom'), (100, 14, 'meadow-grass'))]
# ---- Chemical works
@floor('chem-reactor', 'chem', 'Batch reactor', 'Acid in a water jacket, sodium in the hopper above. The hopper floor is thin.')
def _(s, p):
    p.rect(14, F-19, 52, 19, WALL).rect(17, F-17, 46, 14, 'water').rect(23, F-16, 34, 11, WALL).rect(26, F-16, 28, 8, 'acid').rect(27, F-5, 3, 2, WALL).rect(50, F-5, 3, 2, WALL); p.rect(28, R0, 3, 7, EDGE).rect(49, R0, 3, 7, EDGE).rect(28, R0+6, 24, 1, 'steel-grating').rect(31, R0+1, 18, 5, 'sodium'); p.rect(68, F-24, 5, 24, BONE).rect(68, F-15, 5, 3, SIGNAL)
@floor('chem-store', 'chem', 'Hazard store', 'Drums of oil, acid, mercury and sludge, side by side. Somebody will be fired.')
def _(s, p):
    for i, (m, b) in enumerate((('oil', OXIDE), ('acid', WALL), ('mercury', SCORED), ('oil', OXIDE), ('toxic-sludge', BAND), ('sodium', BONE))): drum(s, 10+i*11, F, m, 10, 13, b)
    p.rect(9, F-15, 67, 2, 'steel-grating'); [p.rect(x, R0, 2, F-15-R0, EDGE) for x in (9, 74)]; [drum(s, x, F-15, m, 10, 10, b) for x, m, b in ((16, 'coal', OXIDE), (36, 'salt', BONE), (56, 'gunpowder', SIGNAL))]
@floor('chem-gas', 'chem', 'Gas manifold', 'Fuel gas over a pilot furnace, with one wall between them.')
def _(s, p): p.rect(44, R0, 4, 20, TILE).rect(8, R0, 36, 15, 'fuel-gas'); [p.rect(x, F-10, 6, 10, OXIDE).rect(x+2, F-12, 2, 2, EDGE) for x in (10, 20, 30)]; s.tank(50, F-14, 24, 14, 'lava', WALL, .6)
@crown('chem-crown', 'chem', 'Flare stack', 'A gas sphere beside an acid tank.')
def _(s, p): p.ell(30, TALL-30, 24, 22, BONE).ell(30, TALL-30, 20, 18, 'fuel-gas').rect(14, TALL-16, 5, 16, BONE).rect(41, TALL-16, 5, 16, BONE); s.tank(58, TALL-30, 34, 24, 'acid', WALL, .8); p.rect(60, TALL-6, 6, 6, WALL).rect(84, TALL-6, 6, 6, WALL).rect(100, TALL-70, 8, 70, BONE).rect(98, TALL-70, 12, 4, SIGNAL).rect(92, TALL-14, 8, 3, EDGE).rect(52, TALL-26, 6, 3, EDGE)
@bunker('chem-bunker', 'chem', 'Blast bunker', 'Thermite, magnesium and quicklime, each behind firebrick.')
def _(s, p):
    for x, m in ((10, 'thermite-brick'), (32, 'magnesium-plate'), (54, 'quicklime-block')): p.rect(x, F-16, 20, 16, 'firebrick').rect(x+3, F-13, 14, 10, m)
    p.rect(78, F-2, 6, 2, 'hazard-stripe'); p.rect(20, R0, 40, 2, 'copper-pipe').rect(30, R0+2, 2, 6, 'copper-pipe').rect(82, R0, 8, 2, 'neon-amber')
# ---- Freight terminal
@floor('freight-racks', 'freight', 'Container bay', 'Stacked boxes. Every one has something in it.')
def _(s, p): [p.rect(x, y-12, 30, 12, b).rect(x+2, y-10, 26, 8, m) for x, y, b, m in ((10, F, OXIDE, 'coal'), (42, F, BAND, 'salt'), (10, F-12, NIGHT, 'sand'), (42, F-12, 'corrugated-steel', 'dust'))]
@floor('freight-winch', 'freight', 'Winch house', 'Drum, motor and a counterweight that wants to come down.')
def _(s, p): p.ell(28, F-13, 13, 13, SCORED).ell(28, F-13, 8, 8, MATTE).rect(12, F-4, 34, 4, EDGE).rect(50, F-10, 18, 10, SIGNAL).rect(41, F-8, 9, 3, EDGE).rect(56, R0, 3, 5, EDGE).rect(50, R0+4, 16, 9, CONC)
@floor('freight-cab', 'freight', 'Control cab', 'Glass on three sides and a very good view.')
def _(s, p): p.rect(44, F-10, 20, 2, EDGE).rect(46, F-8, 2, 8, EDGE).rect(60, F-8, 2, 8, EDGE).rect(48, F-15, 5, 5, COOL).rect(56, F-15, 5, 5, WARM); p.rect(14, F-22, 14, 22, SIGNAL).rect(16, F-20, 10, 7, DARK).rect(32, F-6, 7, 2, BRICK).rect(34, F-4, 3, 4, MATTE)
@crown('freight-crown', 'freight', 'Luffing jib', 'A long arm with a steel block on the end.')
def _(s, p): p.rect(48, TALL-22, 26, 22, SIGNAL).rect(52, TALL-18, 12, 8, DARK); p.line([(60, TALL-22), (112, TALL-64)], SIGNAL, 5); p.line([(60, TALL-22), (12, TALL-34)], SIGNAL, 4); p.rect(6, TALL-34, 16, 13, CONC).rect(109, TALL-64, 2, 32, EDGE).rect(102, TALL-34, 16, 10, SCORED)
def box(s, body, fill, w=44, h=22): s.p.rect(38, TALL, w, h, body).rect(41, TALL+3, w-6, h-6, fill); [s.p.rect(x, TALL, 1, 3, EDGE) for x in range(42, 80, 6)]
@load('load-coal', 'Coal box', 'A container of coal on two cables.')
def _(s, p): box(s, OXIDE, 'coal')
@load('load-sand', 'Sand box', 'Ballast.')
def _(s, p): box(s, NIGHT, 'sand')
@load('load-water', 'Water tank', 'Open on top. It slops.')
def _(s, p): p.rect(38, TALL, 44, 3, EDGE).rect(38, TALL, 3, 22, CLEAR).rect(79, TALL, 3, 22, CLEAR).rect(38, TALL+19, 44, 3, CLEAR).rect(41, TALL+7, 38, 12, 'water')
@load('load-powder', 'Powder box', 'Do not drop.')
def _(s, p): box(s, SIGNAL, 'gunpowder')
@load('load-ladle', 'Ladle', 'Lava on a hook.')
def _(s, p): p.rect(38, TALL, 44, 3, EDGE).rect(38, TALL, 5, 24, WALL).rect(77, TALL, 5, 24, WALL).rect(38, TALL+20, 44, 5, WALL).rect(43, TALL+9, 34, 11, 'lava')
@load('load-steel', 'Steel coil', 'The heaviest thing on the hook.')
def _(s, p): p.ell(60, TALL+14, 18, 14, SCORED).ell(60, TALL+14, 12, 9, EDGE).ell(60, TALL+14, 5, 4, MATTE).rect(42, TALL, 36, 3, EDGE).rect(56, TALL+2, 8, 4, EDGE)
# ---- Smart materials
@floor('smart-gels', 'smart', 'Gel library', 'Gel that sets, gel that mends, and paste, a tank each.')
def _(s, p): [s.tank(x, F-18, 20, 18, m, CLEAR, .85) for x, m in ((10, 'morph-gel'), (31, 'repair-gel'), (52, 'crystal-solution'))]; p.rect(8, R0, 64, 3, BONE); [p.rect(x, R0+3, 2, 4, EDGE) for x in (19, 40, 61)]
@floor('smart-clay', 'smart', 'Swelling clay', 'Dry clay in a bin under a water tank. Wet, it is twice the size.')
def _(s, p): p.rect(68, F-12, 4, 12, BONE).rect(8, F-9, 60, 9, 'swell-clay'); p.rect(14, R0, 3, 12, CLEAR).rect(59, R0, 3, 12, CLEAR).rect(14, R0+9, 48, 3, CLEAR).rect(17, R0+2, 42, 7, 'water')
@floor('smart-beads', 'smart', 'Bead hoppers', 'Conductive granules and beads that melt together.')
def _(s, p): [p.rect(x, F-20, 2, 20, EDGE).rect(x+18, F-20, 2, 20, EDGE).rect(x+2, F-17, 16, 17, m) for x, m in ((10, 'conductive-granules'), (31, 'fusible-beads'), (52, 'conductive-granules'))]; p.rect(76, F-9, 10, 9, BONE).rect(78, F-7, 6, 4, COOL)
@crown('smart-crown', 'smart', 'Antenna farm', 'Foam tanks and three masts.')
def _(s, p): p.rect(4, TALL-6, 112, 6, BONE); [p.rect(x, TALL-h, 3, h-6, EDGE).rect(x-5, TALL-h, 13, 3, COOL).rect(x-3, TALL-h+10, 9, 2, EDGE) for x, h in ((20, 66), (58, 54), (98, 62))]; [s.tank(x, TALL-24, 26, 18, m, CLEAR, .8) for x, m in ((27, 'morph-gel'), (66, 'reactive-foam'))]
@bunker('smart-shutters', 'smart', 'Shutter hall', 'Pressure plates, delay lines and shutters. Wire something to them.')
def _(s, p):
    p.rect(20, R0, 4, F-R0, 'shutter-slat').rect(18, R0, 8, 2, 'shutter-cell').rect(52, R0, 4, F-R0-10, 'shutter-slat').rect(50, R0, 8, 2, 'shutter-cell'); p.rect(26, R0, 24, 1, 'synaptech').rect(58, R0, 40, 1, 'synaptech').rect(34, R0, 6, 1, 'delay-cell').rect(70, R0, 6, 1, 'delay-cell')
    p.rect(84, F, 12, 1, 'load-cell').rect(9, F-9, 10, 9, 'memory-mesh').rect(11, F-7, 6, 5, 'neon-cyan').rect(30, F-3, 14, 3, 'fusible-plate')
@bunker('smart-colony', 'smart', 'Nano vault', 'Grey goo behind glass, its feed behind more glass.')
def _(s, p): p.rect(9, F-20, 26, 20, 'heat-shield-tile').rect(12, F-17, 20, 14, 0).rect(12, F-11, 20, 8, 'grey-goo').rect(38, F-20, 26, 20, 'heat-shield-tile').rect(41, F-17, 20, 14, 0).rect(41, F-12, 20, 9, 'nano-feed').rect(32, F-14, 3, 7, 'glass-block').rect(38, F-14, 3, 7, 'glass-block').rect(70, R0, 24, 2, 'neon-magenta').rect(70, F-8, 14, 8, 'aluminium-panel').rect(72, F-6, 10, 3, 'neon-cyan')
# ---- Plant lab and hydrofarm
@floor('hydro-channels', 'hydro', 'Nutrient channels', 'Reeds in running gutters, three deep.')
def _(s, p):
    for y, h in ((F, 4), (F-10, 4), (F-20, 2)): p.rect(9, y-5, 62, 5, BONE).rect(11, y-5, 58, 3, 'water').rect(13, y-5-h, 54, h, 'marsh-reed')
    p.rect(69, R0, 3, F-R0-8, EDGE).rect(9, F-24, 2, 24, EDGE)
@floor('hydro-lab', 'hydro', 'Plant lab', 'Specimens under glass, one of them glowing.')
def _(s, p): s.table(10, F, 58, 9, BONE); [p.rect(x, F-20, 14, 11, CLEAR).rect(x+2, F-18, 10, 9, 0).rect(x+2, F-12, 10, 3, m).rect(x+4, F-17, 6, 5, h) for x, m, h in ((12, 'carpet-moss', 'fern-bracken'), (31, 'myco-network', 'fungus'), (50, 'carpet-moss', 'lantern-bloom'))]; growlight(s, 14, R0, 50, COOL)
@crown('hydro-crown', 'hydro', 'Rain collector', 'A funnel over a cistern.')
def _(s, p): p.line([(4, TALL-60), (32, TALL-39)], BONE, 4); p.line([(114, TALL-60), (86, TALL-39)], BONE, 4); s.tank(30, TALL-40, 58, 34, 'water', EDGE, .75); [p.rect(x, TALL-6, 8, 6, EDGE) for x in (32, 78)]; p.rect(28, TALL-42, 4, 6, BONE).rect(86, TALL-42, 6, 6, BONE)
@bunker('hydro-racks', 'hydro', 'Hydrofarm', 'Loam trays under violet lamps, with drip lines.')
def _(s, p):
    for x in (9, 41):
        for y in (F, F-14): p.rect(x, y-5, 28, 5, 'aluminium-panel').rect(x+2, y-5, 24, 3, 'rich-loam').rect(x+2, y-6, 24, 1, 'water').rect(x+3, y-10, 22, 4, 'bamboo-reed' if y == F else 'plant').rect(x+2, y-13 if y == F else R0, 24, 1, 'neon-magenta')
        p.rect(x, F-14, 1, 14, 'aluminium-panel').rect(x+27, F-14, 1, 14, 'aluminium-panel')
    p.rect(74, F-14, 14, 14, 'copper-pipe').rect(76, F-12, 10, 10, 'water')
@bunker('hydro-cistern', 'hydro', 'Cistern', 'Black water, kelp and somebody else in it.')
def _(s, p): p.rect(8, F-16, 72, 16, 'glazed-lining').rect(11, F-14, 66, 11, 'water').rect(11, F-3, 66, 1, 'sand'); [p.rect(x, F-3-h, 2, h, 'giant-kelp') for x, h in ((18, 8), (34, 10), (52, 7), (66, 9))]; p.rect(20, R0, 60, 1, 'neon-cyan').rect(40, F-4, 1, 1, 'lanternsnail')
# ---- Technoweapons
@floor('arms-line', 'arms', 'Shell line', 'Shells on a belt, powder in every one.')
def _(s, p): p.rect(9, F-7, 62, 3, SCORED); [p.rect(x, F-4, 3, 4, MATTE) for x in range(11, 70, 14)]; [p.rect(x, F-17, 8, 10, OXIDE).rect(x+2, F-15, 4, 6, 'gunpowder').rect(x+3, F-19, 2, 2, SIGNAL) for x in range(11, 66, 11)]; p.rect(28, R0, 4, 5, EDGE).rect(24, R0+4, 12, 3, SIGNAL).rect(54, R0, 4, 5, EDGE).rect(50, R0+4, 12, 3, SIGNAL)
@floor('arms-rail', 'arms', 'Rail bench', 'Two long rails, a hot capacitor and a tub of granules.')
def _(s, p): p.rect(8, F-18, 62, 4, SCORED).rect(8, F-11, 62, 4, SCORED).rect(8, F-14, 8, 3, SIGNAL).rect(20, F-12, 9, 1, SIGNAL).rect(28, F-7, 6, 7, MATTE).rect(56, F-7, 6, 7, MATTE).rect(64, F-14, 6, 3, EDGE).rect(38, F-5, 3, 5, EDGE).rect(50, F-5, 3, 5, EDGE).rect(41, F-5, 9, 5, 'conductive-granules')
@floor('arms-magazine', 'arms', 'Magazine', 'Everything the line made this week.')
def _(s, p): p.rect(66, F-18, 5, 18, CONC).rect(8, F-15, 58, 15, 'gunpowder'); p.rect(8, R0, 64, 3, HAZ if False else SIGNAL)
@crown('arms-crown', 'arms', 'Turret', 'A gun the size of the roof.')
def _(s, p): p.rect(10, TALL-8, 100, 8, SCORED).ell(56, TALL-8, 34, 28, MATTE, only=('empty',)).ell(56, TALL-8, 26, 20, 'gunpowder', only=(MATTE,)); p.rect(18, TALL-10, 76, 3, MATTE); p.line([(74, TALL-24), (116, TALL-46)], SCORED, 7); p.line([(106, TALL-41), (117, TALL-47)], SIGNAL, 9); p.rect(30, TALL-50, 3, 28, EDGE).rect(22, TALL-52, 18, 4, COOL); p.a[TALL:] = 0
@bunker('arms-range', 'arms', 'Test range', 'A target, a berm and a charge bank that is not empty.')
def _(s, p): p.rect(8, R0, 6, F-R0, 'carbon-fibre').rect(14, F-14, 10, 14, 'sandbag').rect(24, F-7, 8, 7, 'sandbag').rect(16, F-22, 4, 8, 'bronze'); p.rect(70, F-14, 16, 14, 'zinc-sheet').rect(73, F-11, 10, 8, 'charge-bank').rect(40, R0, 40, 1, 'synaptech').rect(56, R0+1, 6, 2, 'neon-amber')
@bunker('arms-forge', 'arms', 'Thermite cell', 'Thermite beside a slow match. The match goes to the shaft.')
def _(s, p): p.rect(9, F-15, 40, 15, 'firebrick').rect(12, F-12, 34, 9, 'thermite-brick').rect(49, F-1, 60, 1, 'slow-match').rect(46, F-3, 3, 3, 'slow-match'); p.rect(60, F-18, 18, 3, 'carbon-fibre').rect(66, F-15, 6, 3, 'neon-amber').rect(12, R0, 34, 2, 'gold-leaf')
def pieces(k):
    """sizes of the connected parts of a mask"""
    lab, out = np.zeros(k.shape, bool), []
    for y, x in zip(*np.nonzero(k)):
        if lab[y, x]: continue
        st, n = [(y, x)], 0; lab[y, x] = True
        while st:
            v, u = st.pop(); n += 1
            for a, b in ((v-1, u), (v+1, u), (v, u-1), (v, u+1)):
                if 0 <= a < k.shape[0] and 0 <= b < k.shape[1] and k[a, b] and not lab[a, b]: lab[a, b] = True; st.append((a, b))
        out.append(n)
    return sorted(out, reverse=True)
def draw():
    rows, sheet, bad = [], [], []
    for s, f in FLOORS:
        crown, kind = s.kind == 'crown', s.kind; bad_ = lambda t: bad.append(f'{s.key}: {t}')
        if kind == 'floor': s.shell()
        if kind == 'bunker': s.p.rect(0, TALL, W, T, SOOT).rect(0, F, W, T, SOOT).rect(0, F, W, 2, PALE).rect(0, TALL+T-1, W, 1, MATTE).rect(0, R0, LEG, F-R0, SOOT)
        f(s, s.p); a = s.p.a & 255; k = np.isin(a, list(STRUCT)); names = {MAT_NAME[i] for i in np.unique(a) if int(i) not in FALLS}; n = pieces(k)
        if kind != 'bunker' and names: bad_(f'{sorted(names)} would hang in the air')
        if kind != 'bunker' and len(n) != 1: bad_(f'{len(n)} separate parts {n[:5]}')
        if crown and (k[TALL:].any() or not k[TALL-1].any()): bad_(f'a crown stands on row {TALL}')
        if not crown and k[:TALL].any(): bad_(f'begins at row {TALL}')
        ys, xs = np.nonzero(k); box = [int(xs.min()), int(ys.min())-TALL, int(np.ptp(xs)+1), int(np.ptp(ys)+1)]
        if kind == 'bunker' and (box[3] > BOX or (a[TALL+BOX:] != 0).any()): bad_('is deeper than a bunker')
        if kind == 'floor' and np.isin(a[TALL+BOX:, 72:], list(STRUCT))[6:].any(): bad_('something blocks the way in')
        if kind in ('floor', 'bunker') and (a[F-14:F-3, 98:] != 0).any(): bad_('no room to stand at the shaft')
        loose = {MAT_NAME[int(i)]: int(c) for i, c in zip(*np.unique(a, return_counts=True)) if int(i) not in STRUCT | {0}}
        feet = []
        if crown:      # it stands on the ends of its first and last solid run of cells
            on = np.nonzero(k[TALL-1])[0]; runs = np.split(on, np.nonzero(np.diff(on) > 1)[0]+1); a0, b0 = runs[0], runs[-1]; feet = [[int(a0[0]), min(LEG, len(a0))], [int(b0[-1])+1-min(LEG, len(b0)), min(LEG, len(b0))]]
        rows.append(dict(id=s.key, theme=s.theme, name=s.name, hint=s.hint, kind=kind, crown=crown, feet=feet, box=box, mass=int(k.sum()), holds=loose)); sheet.append(s.p.a.copy())
    return rows, np.stack(sheet), bad
MAT_NAME = {m['id']: m['name'] for m in CAT['materials']}
THEMES = [('aqua', 'Tidehouse'), ('garden', 'Glasshouse'), ('lab', 'Acid Works'), ('forge', 'Crucible'), ('powder', 'Fireworks'), ('cold', 'Cold Store'), ('silo', 'Granary'), ('hotel', 'Grand Hotel'), ('vault', 'Vault'), ('frame', 'Unfinished'), ('trays', 'Shattered greenhouse'), ('chem', 'Chemical works'), ('freight', 'Freight terminal'), ('smart', 'Smart materials'), ('hydro', 'Plant lab and hydrofarm'), ('arms', 'Technoweapons')]
if __name__ == '__main__':
    rows, sheet, bad = draw(); print(len(rows), 'floors'); print('\n'.join('  ! '+b for b in bad) or '  every floor is one piece and can fall')
    if len(sys.argv) > 1:
        from PIL import Image
        n = 10; im = np.zeros(((len(rows)+n-1)//n*(H+6), n*(W+6), 3), np.uint8)+18
        for i, a in enumerate(sheet): y, x = i//n*(H+6), i % n*(W+6); im[y:y+H, x:x+W] = np.where((a & 255)[..., None] == 0, 34, np.array(RGB)[a & 255])
        Image.fromarray(im).resize((im.shape[1]*3//2, im.shape[0]*3//2), 0).save(sys.argv[1])
    if bad: sys.exit(1)
    raw = sheet.astype('<u2').tobytes(); (OUT/'floors.play').write_bytes(zlib.compress(raw, 9)); look = json.loads((OUT/'theatre.json').read_text('utf8')).get('looks')
    d = dict(format='cybersand-tower-floors', version=1, cell=[W, H], tall=TALL, box=BOX, open=OPEN, slab=T, legs=list(LEGS), leg=LEG, themes=[dict(id=k, name=n) for k, n in THEMES], floors=rows, **({'looks': look} if look else {}), play=dict(file='floors', bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest()))
    (OUT/'floors.json').write_text(json.dumps(d, separators=(',', ':'))+'\n', 'utf8', newline='\n'); print((OUT/'floors.play').stat().st_size, 'bytes')
