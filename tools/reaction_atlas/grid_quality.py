"""The playable evaluator: a standard board (P runs all of it) and chains with one trigger each.
Board rows are success, meaningful limit, honest failure. Chains are A clean, B another arrangement, C interrupted."""
from lab_core import *
from grid_mech import gated, armed, stages, solo
import grid_smart as smart, grid_life as life, grid_state as state, grid_react as react, grid_fire as fire
W, C, V = 'working', 'control', 'variant'; S = (72, 40)
def row(key, title, *three, note=''):
    ps = []
    for role, (cap, draw, size) in zip((W, V, C), [(*q, S)[:3] for q in three]): ps.append(Pocket(role, cap, draw, size))
    return Exp(key, title, 'board', ps, note)
def plate(under, gate='magnesium-plate', wall=False):
    def d(c):
        c.rect(16, 6, 3, 18, 'wall').rect(53, 6, 3, 18, 'wall').rect(19, 22, 34, 2, gate).rect(19, 10, 34, 12, 'sand')
        if wall: c.rect(16, 24, 40, 1, 'wall')
        c.rect(16, 26, 12, 6, under)
        if under == 'lava': c.rect(16, 24, 12, 2, 'lava').rect(14, 32, 16, 2, 'wall').rect(14, 24, 2, 8, 'wall').rect(28, 24, 1, 8, 'wall')
    return d
def bed(m): return lambda c: c.rect(0, 28, 72, 12, m).rect(0, 14, 72, 14, 'water')
def heap(wet=False, src='fire'):
    def d(c):
        c.rect(2, 26, 68, 14, 'coal').rect(2, 20, 12, 6, src)
        if wet: c.rect(36, 26, 8, 14, 'water')
    return d
def tray(d, under='wall'): return lambda c: c.rect(8, 34-d, 56, d, 'molten-glass').rect(6, 20, 2, 14, 'wall').rect(64, 20, 2, 14, 'wall').rect(6, 34, 60, 6, under)
def cover(gas): return lambda c: c.rect(0, 0, 72, 32, 'wall').rect(24, 6, 24, 26, gas).rect(0, 32, 72, 8, 'red-brick').dot(36, 31, 'branch-vine')
def board():
    beam, w = fire.beam, react.wire
    E = [
    row('B1', 'fire 6 on wood 7', ('BURNS TO THE FAR END', beam()), ('A GAP OF 8 HOLDS', beam(cut=8)), ('WET WOOD WILL NOT CARRY IT', lambda c: (beam()(c), c.rect(36, 14, 12, 6, 'water').rect(34, 12, 2, 8, 'wall').rect(48, 12, 2, 8, 'wall')))),
    row('B2', 'the same flame, other fuel', ('CARDBOARD 93 RACES', beam('cardboard')), ('OAK-LOG 83 TAKES ITS TIME', beam('oak-log')), ('CHARRED-TIMBER 90 BARELY', beam('charred-timber'))),
    row('B3', 'coal 27 heap', ('CREEPS THROUGH', heap()), ('STOPS AT WATER 3', heap(True)), ('SMOKE 4 DOES NOTHING', heap(src='smoke'))),
    row('B4', 'magnesium-plate 115 holding sand 2', ('FLAMES HOLD ON AND OPEN IT', plate('fire')), ('THERMITE 116 IGNORES LAVA 8', plate('lava', 'thermite-brick')), ('WALL BETWEEN', plate('fire', wall=True))),
    row('B5', 'water 3 on adobe-brick 102', ('A DAM FAILS', react.dam('adobe-brick'), (56, 40)), ('A FLAT BED ONLY SOFTENS', bed('adobe-brick')), ('RED-BRICK 43 HOLDS', react.dam('red-brick'), (56, 40))),
    row('B6', 'molten-glass 36 poured out', ('SETS FROM THE SKIN IN', tray(8)), ('LAVA 8 UNDER IT KEEPS IT RUNNY', tray(8, 'lava')), ('WATER 3 SETS IT AT ONCE', lambda c: (tray(4)(c), c.rect(8, 22, 56, 6, 'water')))),
    row('B7', 'spark 34 down a metal 28 wire', ('16 CELLS BOIL WATER 3', w(16)), ('48 CELLS IS TOO FAR', w(48)), ('WROUGHT-IRON 50 IS DEAD', w(16, m='wrought-iron'))),
    row('B8', 'branch-vine 150 waiting', ('FOAM 37 LEAVES, IT GROWS', cover('foam')), ('SMOKE 4 LEAVES LATE, IT STILL GROWS', cover('smoke')), ('INHIBITOR-CELL 148 HOLDS IT', lambda c: c.rect(0, 32, 72, 8, 'red-brick').dot(36, 31, 'branch-vine').dot(35, 31, 'inhibitor-cell'))),
    row('B9', 'repair-gel 144 with nano-feed 139 on top', ('3 WIDE CLOSES', react.heaped(3)), ('7 WIDE IS TOO FAR', react.heaped(7)), ('NO FEED', smart.crack('repair-gel', 3, 0))),
    row('B10', 'nutrient-vein 166 feeding branchite 143', ('OVER 100 CELLS', lambda c: (c.rect(6, 8, 2, 3, 'nano-feed'), c.rect(8, 10, 50, 1, 'nutrient-vein').rect(57, 11, 1, 8, 'nutrient-vein').rect(8, 18, 49, 1, 'nutrient-vein').rect(0, 19, 72, 4, 'glass').rect(0, 11, 56, 3, 'glass').dot(7, 18, 'branchite'))), ('CUT, ITS OWN RESERVE ONLY', smart.pipe(40, cut=True)), ('NO FEED', smart.pipe(40, False))),
    row('B11', 'aerogel 137 under an oil 16 spill', ('DRINKS ALL OF IT, THEN SETS', state.floor('aerogel', 10, 'oil', 6)), ('TOO MUCH OIL', state.floor('aerogel', 3, 'oil', 14)), ('WATER 3 SITS ON TOP', state.floor('aerogel', 10, 'water', 6))),
    row('B12', 'grey-goo 149 on wood 7', ('EATS A HOLE, THEN DIES', smart.goo('wood')), ('INHIBITOR-CELL 148 STOPS IT', smart.goo('wood', lambda c: c.rect(30, 26, 12, 1, 'inhibitor-cell'))), ('RED-BRICK 43 IS NOT FOOD', smart.goo('red-brick'))),
    ]
    return Grid('Board', 'REACTION BOARD', 1024, E, ticks=2400)
# ---- chains
F = 100                                                    # floor
def sprinkler(plug='phosphor-panel', tank=16):
    """a burning beam opens a tank above itself before it can reach the powder store"""
    def d(c):
        c.rect(40, 60, 90, 4, 'wood').rect(48, 64, 1, 10, 'wall').rect(38, 74, 12, 2, 'wall').rect(38, 64, 2, 10, 'wall')
        c.rect(74, 32, 3, 26, 'wall').rect(95, 32, 3, 26, 'wall').rect(77, 56, 18, 2, plug)
        if tank: c.rect(77, 56-tank, 18, tank, 'water')
        c.rect(126, 64, 32, 3, 'wall').rect(130, 58, 14, 6, 'gunpowder').rect(144, 40, 2, 24, 'phosphor-panel').rect(146, 40, 12, 24, 'sand').rect(158, 36, 2, 31, 'wall')
    return d
SP = [('beam burns', (50, 58, 20, 8), 'wood*', 10), ('water breaks out', (70, 58, 32, 50), 'water', 20), ('beam is out and charred', (50, 58, 80, 8), 'charred-timber', 4), ('powder store survives', (128, 40, 18, 24), 'gunpowder', 60, 1900)]
SPB = [('beam burns', (50, 58, 20, 8), 'wood*', 10), ('fire reaches the store', (126, 40, 18, 24), 'fire', 10), ('panel burns, sand slides in', (126, 44, 18, 20), 'sand', 40)]
def lock(plug='adobe-brick', bedm='sodium', fuse='magnesium-plate'):
    """water softens a clay wall, runs onto sodium, whose fire climbs a fuse and opens a brine tank"""
    def d(c):
        c.rect(4, 30, 30, 3, 'wall').rect(17, 12, 3, 18, 'wall').rect(27, 20, 3, 10, plug).rect(27, 12, 3, 8, 'wall')
        c.rect(0, F, 168, 12, 'red-brick').rect(20, F-8, 3, 8, 'wall').rect(62, F-24, 3, 24, 'wall').rect(23, F-3, 39, 3, bedm)
        c.rect(52, 40, 3, F-52, fuse).rect(48, 14, 3, 28, 'wall').rect(88, 14, 3, 28, 'wall').rect(51, 40, 37, 2, fuse).rect(51, 16, 37, 24, 'brine')
        c.rect(110, F-6, 3, 6, 'wall')
    return d
LK = [('clay wall gives way', (30, 20, 30, 78), 'water', 6), ('sodium lights', (23, 50, 39, 50), 'fire', 10), ('fuse climbs', (46, 42, 14, 24), 'fire', 6), ('brine tank opens', (44, 44, 60, 56), 'brine', 100)]
def primer(n=24, cut=0):
    """spark, metal wire, powder charge, hopper floor, sand fills the pit just before the creeper gets there"""
    def d(c):
        c.rect(0, F-20, 168, 32, 'packed-earth').rect(99, F-20, 4, 4, 'empty').dot(32, F-21, 'shore-creeper')
        c.rect(91, 26, 3, 19, 'wall').rect(109, 26, 3, 20, 'wall').rect(94, 40, 15, 5, 'sand')
        for j in range(1, 7): c.rect(94, 38+j, j, 1, 'wall').rect(109-j, 38+j, j, 1, 'wall')     # funnel to a throat 3 wide
        c.rect(99, 45, 4, 1, 'phosphor-panel').rect(103, 45, 7, 1, 'wall').rect(95, 45, 4, 1, 'gunpowder').rect(94, 46, 6, 1, 'wall')
        c.rect(95-n, 45, n, 1, 'metal').rect(95-n, 46, n, 2, 'wall')
        if cut: c.rect(82, 45, cut, 1, 'empty')
    return d
PR = [('charge goes off', (90, 26, 24, 30), 'fire', 2), ('sand fills the pit', (99, F-20, 4, 4), 'sand', 16), ('creeper crosses the mound', (99, F-28, 5, 8), 'shore-creeper', 4), ('creeper on the far side', (110, F-22, 50, 2), 'shore-creeper', 8)]
def clock(n=48, wet=False, plug='magnesium-plate'):
    """a coal trough is a slow fuse; its far end burns out the plug of a tank, and the brine wakes a dry kelp"""
    def d(c):
        x = 98-n
        c.rect(x-2, 66, n+4, 2, 'wall').rect(x-2, 56, 2, 10, 'wall').rect(x, 62, n, 4, 'coal')
        if wet: c.rect(x+n//2, 58, 6, 8, 'water').rect(x+n//2-1, 58, 1, 4, 'wall').rect(x+n//2+6, 58, 1, 4, 'wall')
        c.rect(84, 30, 3, 30, 'wall').rect(109, 30, 3, 42, 'wall').rect(87, 57, 7, 3, 'wall').rect(94, 57, 15, 3, plug).rect(87, 38, 22, 19, 'brine')
        c.rect(98, 62, 2, 6, 'wall').rect(0, F, 168, 12, 'red-brick').rect(86, F-10, 3, 10, 'wall').rect(122, F-10, 3, 10, 'wall').dot(106, F-9, 'tide-kelp').rect(105, F-8, 3, 8, 'glass')
    return d
CK = [('coal is lit', (50, 56, 46, 10), 'coal*', 8), ('plug burns out', (94, 60, 15, 30), 'brine', 6), ('basin fills', (89, F-10, 33, 10), 'brine', 100), ('kelp wakes', (86, 40, 40, 60), 'tide-kelp', 12)]
def rain(wire=8, port=True, m='metal'):
    """spark, wire, boiler plate, steam over the wall, rain, a dry kelp wakes"""
    def d(c):
        k = 20; e = k+wire
        c.rect(0, F, 168, 12, 'red-brick').rect(k-6, F-1, wire+34, 1, m).rect(e, F-9, 2, 8, 'wall').rect(e+26, F-34, 3, 34, 'wall').rect(e+2, F-7, 24, 6, 'water')
        for j in range(44): c.rect(e-2+j, F-44-j//4, 1, 3, 'glass')     # the lid slopes up over the wall
        c.rect(e-2, F-44, 2, 36, 'glass').rect(e+42, F-55, 3, 30, 'glass')
        if not port: c.rect(e+26, F-52, 3, 20, 'wall')
        x = e+29
        for j in range(6): c.rect(x, F-26+j, 6-j, 1, 'glass').rect(x+13-6+j, F-26+j, 6-j, 1, 'glass')
        c.rect(x, F-20, 13, 2, 'glass').rect(x+6, F-26, 1, 6, 'glass').dot(x+6, F-27, 'tide-kelp')
    return d
RN = [('kettle boils', (20, 40, 34, 52), 'steam', 20), ('steam over the wall', (57, 40, 13, 36), 'steam', 2), ('rain gathers', (57, F-32, 13, 7), 'water', 6), ('kelp wakes', (40, 20, 60, 78), 'tide-kelp', 12)]
CH = (168, 112)
def chains():
    fire1, water1 = (40, 64, 8, 10, 'fire'), (20, 22, 7, 8, 'water')
    g = gated
    E = [Exp('C1', 'THE SPRINKLER: a burning beam opens the tank above it', 'chain', [g(W, 'PHOSPHOR 127 PLUG: SAVED', sprinkler(), fire1, SP), g(V, 'CARDBOARD 93 PLUG IS WET: LOST', sprinkler('cardboard'), fire1, SPB), g(C, 'DRY TANK', sprinkler(tank=0), fire1, SP)], '', ['q.c1']),
        Exp('C2', 'THE CLAY LOCK: water, clay, sodium, fuse, brine', 'chain', [g(W, 'ADOBE-BRICK 102 WALL', lock(), water1, LK), g(V, 'RAMMED-EARTH 109 WALL', lock('rammed-earth'), water1, LK), g(C, 'RED-BRICK 43 WALL', lock('red-brick'), water1, LK)], '', ['q.c2']),
        Exp('C3', 'THE PRIMER: spark, wire, charge, sand, creeper 152', 'chain', [g(W, '24 CELL WIRE', primer(), (70, 44, 3, 1, 'spark'), PR), g(V, '10 CELL WIRE', primer(10), (84, 44, 3, 1, 'spark'), PR), g(C, 'WIRE CUT', primer(cut=2), (70, 44, 3, 1, 'spark'), PR)], '', ['q.c3']),
        Exp('C4', 'THE COAL CLOCK: coal, plug, brine, kelp 151', 'chain', [g(W, '48 CELLS OF COAL', clock(), (50, 56, 6, 6, 'fire'), CK), g(V, '24 CELLS: HALF THE WAIT', clock(24), (74, 56, 6, 6, 'fire'), CK), g(C, 'WET COAL HALFWAY', clock(wet=True), (50, 56, 6, 6, 'fire'), CK)], '', ['q.c4']),
        Exp('C5', 'THE RAINMAKER: spark, wire, steam, rain, kelp 151', 'chain', [g(W, 'OPEN PORT', rain(), (14, F-2, 6, 1, 'spark'), RN), g(V, 'NO WIRE, PLATE LIT DIRECTLY', rain(0), (14, F-2, 5, 1, 'spark'), [(n, (r[0]-8, *r[1:]), *q) for n, r, *q in RN]), g(C, 'PORT CLOSED', rain(port=False), (14, F-2, 6, 1, 'spark'), RN)], '', ['q.c5'])]
    return Grid('Chains', 'REACTION CHAINS', 1088, E, ticks=2400)
