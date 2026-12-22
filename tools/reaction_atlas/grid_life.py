"""Grid 2A: small plants, spores and critters. Dormant, supplied, exhausted and interrupted cases."""
from lab_core import *
P = Pocket; S = (72, 52); GY = 44        # soil surface
def bed(soil, *what):
    """soil layer with cells planted on top of it; what = (x, material) or (x, y, material)"""
    def d(c):
        if soil: c.rect(0, GY, c.w, c.h-GY, soil)
        for q in what:
            c.dot(q[0], GY-1, q[1]) if len(q) == 2 else c.dot(*q)
    return d
def then(a, b): return lambda c: (a(c), b(c))
def boxed(soil, m):                      # root with every Moore neighbour filled: no room at all
    return then(bed(soil), lambda c: c.rect(34, GY-3, 5, 3, 'glass').dot(36, GY-1, m).rect(34, GY-3, 5, 2, 'glass'))
def vein(m, soil, feed=True, x=30, cut=False):
    """nano-feed 139 pellet > nutrient-vein 166 > the root. A drained root is refilled 32 units at a time."""
    def d(c):
        bed(soil, (x, m))(c)
        c.rect(4, GY-1, x-4, 1, 'nutrient-vein')
        if feed: c.rect(2, GY-3, 2, 3, 'nano-feed')
        if cut: c.rect(14, GY-1, 3, 1, 'empty')
    return d
def cover(gas):
    """The same vine under a gas that vanishes by age: foam within 120 ticks, smoke near 1900."""
    return lambda c: c.rect(0, 0, 72, 44, 'wall').rect(24, 14, 24, 30, gas).rect(0, 44, 72, 8, 'red-brick').dot(36, 43, 'branch-vine')
def lawn(m, xs=range(8, 66, 8)): return [(x, m) for x in xs]
def build():
    W, C, V = 'working', 'control', 'variant'
    E = [
    Exp('L01', 'plant 11 spends 32 energy', 'plant', [
        P(W, 'OPEN AIR', bed('sand', (36, 'plant')), S), P(C, 'NO ROOM', boxed('sand', 'plant'), S),
        P(V, 'IN WATER 3', then(bed('sand', (36, 'plant')), lambda c: c.rect(0, 14, 72, 29, 'water').rect(0, 43, 36, 1, 'water').rect(37, 43, 35, 1, 'water')), S),
        P(V, 'CUT OFF BY FIRE', bed('sand', (36, 'plant'), (30, 42, 'fire'), (31, 42, 'fire'), (32, 42, 'fire'), (33, 42, 'fire')), S)], '', ['int.kernel.plant.growth.v1'], 1200),
    Exp('L02', 'fungus 18 spreads through timber', 'plant', [
        P(W, 'ON WOOD 7', bed('wood', (36, 'fungus')), S), P(C, 'NO ROOM', boxed('red-brick', 'fungus'), S),
        P(V, 'ON RED-BRICK 43', bed('red-brick', (36, 'fungus')), S), P(V, 'MET BY PLANT 11', bed('wood', (30, 'fungus'), (31, 'fungus'), (34, 'plant'), (35, 'plant')), S)], '', ['int.kernel.fungus.growth.v1', 'int.family.biological-growth'], 1200),
    Exp('L03', 'seed 19 germinates on sand, plant or fungus', 'plant', [
        P(W, 'ON SAND 2', bed('sand', *lawn('seed')), S), P(C, 'ON RED-BRICK 43', bed('red-brick', *lawn('seed')), S),
        P(V, 'ON PACKED-EARTH 56', bed('packed-earth', *lawn('seed')), S), P(V, 'FIRE FIRST', then(bed('sand', *lawn('seed')), lambda c: c.rect(0, 38, 72, 5, 'fire')), S)], '', ['int.kernel.seed.germinate.v1'], 900),
    Exp('L04', 'mite 15 eats what is ahead', 'critter', [
        P(W, 'INTO WOOD 7', lambda c: c.rect(0, 44, 72, 8, 'red-brick').rect(30, 41, 40, 3, 'wood').dot(6, 43, 'mite').dot(10, 43, 'mite'), S),
        P(C, 'INTO RED-BRICK 43', lambda c: c.rect(0, 44, 72, 8, 'red-brick').rect(30, 41, 40, 3, 'red-brick').dot(6, 43, 'mite').dot(10, 43, 'mite'), S),
        P(V, 'WATER ACROSS PATH', lambda c: c.rect(0, 44, 72, 8, 'red-brick').rect(20, 44, 6, 3, 'water').rect(30, 41, 40, 3, 'wood').dot(6, 43, 'mite').dot(10, 43, 'mite'), S),
        P(V, 'CROWD OF 25', lambda c: c.rect(0, 44, 72, 8, 'red-brick').rect(30, 41, 40, 3, 'wood').rect(10, 39, 5, 5, 'mite'), S)], '', ['int.kernel.mite.environment.v1'], 1200),
    Exp('L05', 'branch-vine 150 needs only room', 'plant', [
        P(W, 'OPEN AIR', bed('red-brick', (36, 'branch-vine')), S), P(C, 'NO ROOM', boxed('red-brick', 'branch-vine'), S),
        P(V, 'INHIBITOR-CELL 148', bed('red-brick', (36, 'branch-vine'), (35, 'inhibitor-cell')), S), P(V, 'VEIN 166 REFILLS', vein('branch-vine', 'red-brick'), S), P(V, 'VEIN, NO FEED', vein('branch-vine', 'red-brick', False), S),
        P(V, 'FOAM 37 COVER GOES EARLY', cover('foam'), S, ('branch-vine', 40)), P(V, 'SMOKE 4 COVER GOES LATE', cover('smoke'), S, ('branch-vine', 40))], '', ['living.branch-vine'], 1600),
    Exp('L06', 'tide-kelp 151 needs water 3 beside it', 'plant', [
        P(W, 'POOL AT ITS FOOT', then(bed('sand', (33, 'tide-kelp')), lambda c: c.rect(34, GY, 30, 6, 'water')), S), P(C, 'DRY', bed('sand', (33, 'tide-kelp')), S),
        P(V, 'DROWNED, NO AIR', then(lambda c: c.rect(0, 10, 72, 34, 'water'), bed('sand', (33, 'tide-kelp'))), S),
        P(V, 'BRINE 24 AT ITS FOOT', then(bed('sand', (33, 'tide-kelp')), lambda c: c.rect(34, GY, 30, 6, 'brine')), S),
        P(V, 'DROWNED, THEN DRAINED', then(bed('sand', (33, 'tide-kelp')), lambda c: c.rect(34, 40, 6, 4, 'water').rect(40, 36, 2, 8, 'wall').rect(38, 44, 2, 4, 'empty').rect(38, 48, 34, 4, 'empty').rect(36, 48, 2, 4, 'wall')), S)], '', ['living.tide-kelp'], 1600),
    Exp('L07', 'shore-creeper 152 follows a surface', 'plant', [
        P(W, 'ON SAND 2', bed('sand', (12, 'shore-creeper')), S), P(C, 'IN MID AIR', bed('sand', (36, 20, 'shore-creeper')), S),
        P(V, 'STEPS', then(bed('sand', (12, 'shore-creeper')), lambda c: [c.rect(24+8*i, GY-1-i, 48-8*i, 1, 'sandstone-block') for i in range(6)]), S),
        P(V, 'POOL IN THE WAY', then(bed('sand', (12, 'shore-creeper')), lambda c: c.rect(30, GY, 10, 4, 'water')), S)], '', ['living.shore-creeper'], 1600),
    Exp('L08', 'bloom-climber 153 needs a side to hold', 'plant', [
        P(W, 'TRELLIS', then(bed('sand', (33, 'bloom-climber')), lambda c: c.rect(34, 4, 2, 40, 'wood')), S), P(C, 'IN MID AIR', bed('sand', (36, 20, 'bloom-climber')), S),
        P(V, 'SHORT POST', then(bed('sand', (33, 'bloom-climber')), lambda c: c.rect(34, 34, 2, 10, 'wood')), S), P(V, 'NO POST', bed('sand', (33, 'bloom-climber')), S)], '', ['living.bloom-climber'], 1600),
    Exp('L09', 'lumen-coral 154 needs only room', 'plant', [
        P(W, 'OPEN AIR', bed('sand', (36, 'lumen-coral')), S), P(C, 'NO ROOM', boxed('sand', 'lumen-coral'), S),
        P(V, 'LOW CEILING', then(bed('sand', (36, 'lumen-coral')), lambda c: c.rect(0, 34, 72, 2, 'wall')), S), P(V, 'TOXIC-SLUDGE 32 ARRIVES', then(bed('sand', (36, 'lumen-coral')), lambda c: c.rect(10, 8, 20, 6, 'toxic-sludge')), S)], '', ['living.lumen-coral'], 1600),
    Exp('L10', 'mycelium 155 needs organic matter', 'plant', [
        P(W, 'ON PACKED-EARTH 56', bed('packed-earth', (20, 'mycelium')), S), P(C, 'ON RED-BRICK 43', bed('red-brick', (20, 'mycelium')), S),
        P(V, 'ON WOOD 7', bed('wood', (20, 'mycelium')), S), P(V, 'EARTH RUNS OUT', then(bed('red-brick', (20, 'mycelium')), lambda c: c.rect(14, GY, 12, 2, 'packed-earth')), S)], '', ['living.mycelium'], 1600),
    Exp('L11', 'living-spore 156 becomes what the ground decides', 'plant', [
        P(W, 'ON SAND 2', bed('sand', *lawn('living-spore')), S), P(C, 'ON RED-BRICK 43', bed('red-brick', *lawn('living-spore')), S),
        P(V, 'ON WOOD 7', bed('wood', *lawn('living-spore')), S), P(V, 'ON NANO-FEED 139', bed('nano-feed', *lawn('living-spore')), S),
        P(V, 'WATER BESIDE', then(bed('sand', *lawn('living-spore')), lambda c: [c.rect(x+1, GY-1, 7, 1, 'water') for x in range(8, 64, 8)]), S)], '', ['living.living-spore'], 1200),
    Exp('L12', 'nibblebyte 157 grazes living plants', 'critter', [
        P(W, 'BRANCH-VINES', bed('sand', *lawn('branch-vine'), (4, 'nibblebyte'), (68, 'nibblebyte')), S), P(C, 'WOOD POSTS', then(bed('sand', (4, 'nibblebyte'), (68, 'nibblebyte')), lambda c: [c.rect(x, GY-6, 1, 6, 'wood') for x in range(8, 66, 8)]), S),
        P(V, 'LATE, 6 GRAZERS', then(bed('sand', *lawn('branch-vine')), lambda c: [c.dot(x, 4, 'nibblebyte') for x in range(6, 66, 11)]), S), P(V, 'NO GRAZER', bed('sand', *lawn('branch-vine')), S)], '', ['living.nibblebyte'], 2200),
    Exp('L13', 'bloomboing 158 carries bloom-climber 153 pollen', 'critter', [
        P(W, 'FLOWERS + BLOOMBOING', then(bed('sand', *lawn('bloom-climber')), lambda c: [c.dot(x, 40, 'bloomboing') for x in (6, 22, 38, 54)]), S), P(C, 'NO BLOOMBOING', bed('sand', *lawn('bloom-climber')), S),
        P(V, 'NO FLOWERS', then(bed('sand'), lambda c: [c.dot(x, 40, 'bloomboing') for x in (6, 22, 38, 54)]), S), P(V, 'RED-BRICK FLOOR', then(bed('red-brick', *lawn('bloom-climber')), lambda c: [c.dot(x, 40, 'bloomboing') for x in (6, 22, 38, 54)]), S)], '', ['living.bloomboing'], 2200),
    Exp('L14', 'lanternsnail 159 turns waste into nano-feed 139', 'critter', [
        P(W, 'NANO-WASTE 140', then(bed('red-brick', (4, 'lanternsnail'), (68, 'lanternsnail')), lambda c: c.rect(10, 42, 52, 2, 'nano-waste')), S), P(C, 'SAND 2', then(bed('red-brick', (4, 'lanternsnail'), (68, 'lanternsnail')), lambda c: c.rect(10, 42, 52, 2, 'sand')), S),
        P(V, 'ASH 134', then(bed('red-brick', (4, 'lanternsnail'), (68, 'lanternsnail')), lambda c: c.rect(10, 42, 52, 2, 'ash')), S), P(V, '8 WASTE CELLS ONLY', then(bed('red-brick', (4, 'lanternsnail'), (68, 'lanternsnail')), lambda c: c.rect(10, 43, 8, 1, 'nano-waste')), S)], '', ['living.lanternsnail'], 2200),
    Exp('L15', 'coilviper 160 hunts nibblebyte 157 and mite 15', 'critter', [
        P(W, 'NIBBLEBYTES', bed('red-brick', *lawn('nibblebyte', range(12, 66, 8)), (4, 'coilviper')), S), P(C, 'LANTERNSNAILS', bed('red-brick', *lawn('lanternsnail', range(12, 66, 8)), (4, 'coilviper')), S),
        P(V, 'MITES', bed('red-brick', *lawn('mite', range(12, 66, 8)), (4, 'coilviper')), S), P(V, 'SAME LAWN, NO VIPER', bed('sand', *lawn('branch-vine', range(24, 66, 8)), (8, 'nibblebyte'), (12, 'nibblebyte')), S), P(V, 'GUARDS A LAWN', bed('sand', *lawn('branch-vine', range(24, 66, 8)), (4, 'coilviper'), (8, 'nibblebyte'), (12, 'nibblebyte')), S)], '', ['living.coilviper'], 2200),
    ]
    return Grid('Life', 'REACTION ATLAS 2A SMALL LIFE', 1344, E, ticks=2200)
