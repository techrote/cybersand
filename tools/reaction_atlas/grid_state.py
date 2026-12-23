"""Grid 1C: what a material does because of its own state, heat, neighbours or time."""
from lab_core import *
P = Pocket
def slab(m, src, sh=12, gap=0, ns=12):
    """target shelf over a rising/hot source"""
    def d(c):
        c.rect(4, 14, 48, sh, m)
        if gap: c.rect(0, 14+sh, c.w, 2, 'wall')
        if src: c.rect(4, 14+sh+gap, 48, ns, src)
    return d
def floor(m, h, top=None, th=8, sep=False):
    def d(c):
        c.rect(0, c.h-h, c.w, h, m)
        g = 2 if sep else 0
        if sep: c.rect(0, c.h-h-2, c.w, 2, 'wall')
        if top: c.rect(0, c.h-h-g-th, c.w, th, top)
    return d
def trail(m, hot, gap=0):
    def d(c):
        c.rect(6, c.h-2, c.w-6, 2, m)
        if gap: c.rect(26, c.h-2, gap, 2, 'empty')
        if hot: c.rect(0, c.h-6, 6, 6, hot)
    return d
FUELS = [m['name'] for m in MAT if m['kernel'] == 'Combustible' and m['name'] != 'cured-resin']
def fuel(m): return lambda c: c.rect(4, 6, c.w-8, 6, m).rect(0, 12, c.w, 6, 'lava').rect(0, 18, c.w, 2, 'wall')
def grid_drops(m, extra=None):
    def d(c):
        for x in range(4, c.w-3, 6):                    # one-cell cups keep each drop separate
            c.rect(x-1, 20, 3, 3, 'wall').dot(x, 21, m).dot(x, 20, 'empty')
            if extra: c.dot(x, 20, extra)
    return d
def wire(m, n, spark=True, cut=0):
    def d(c):
        c.rect(0, 24, c.w, 16, 'wall').rect(4, 23, n, 1, m)
        if cut: c.rect(8, 23, cut, 1, 'empty')
        if spark: c.dot(3, 21, 'cloner').rect(2, 22, 3, 1, 'spark')
        c.rect(4+n, 24, c.w-6-n, 10, 'water').rect(4+n, 23, c.w-6-n, 1, 'water')
    return d
def cloner(m, second=None, touch=True):
    def d(c):
        c.rect(27, 10, 2, 2, 'cloner')
        if m: c.rect(27, 8 if touch else 2, 2, 2, m)
        if second: c.rect(27, 12, 2, 2, second)
    return d
def rockets(hot, payload=None, n=5):
    def d(c):
        c.rect(0, c.h-4, c.w, 4, 'wall')
        for i in range(n):
            x = 10+i*(c.w-20)//max(n-1, 1)
            c.rect(x-2, c.h-7, 5, 3, 'wall').rect(x-1, c.h-7, 3, 2, 'empty').dot(x, c.h-6, 'rocket')
            if payload: c.dot(x-1, c.h-6, payload).dot(x+1, c.h-6, payload)
            if hot: c.dot(x, c.h-7, hot)
    return d
def gas(m, src, where):
    def d(c):
        c.rect(8, 14, 40, 10, m)
        if src: c.rect(22, 34 if where == 'floor' else 1, 12, 5, src)
    return d
def crystal(seed, h=30, heat=False, mid=False):
    def d(c):
        c.rect(0, c.h-h, c.w, h, 'crystal-solution')
        if seed: c.rect(27, c.h-(h//2 if mid else 1), 2, 1, seed)
        if heat: c.rect(0, c.h-6, c.w, 6, 'lava').rect(24, c.h-7, 8, 1, seed)
    return d
def lamp(oil=True, cut=False, flame=True):
    def d(c):
        c.rect(12, 32, 32, 8, 'wall').rect(14, 32, 28, 6, 'oil' if oil else 'empty')
        c.rect(27, 8, 2, 29, 'wick-fibre')
        if cut: c.rect(27, 20, 2, 2, 'empty')
    return d
def foam(size, wet=False, hot=False):
    def d(c):
        if size: c.rect(c.w//2-size, c.h//2-size, 2*size, 2*size, 'wall').rect(c.w//2-size+2, c.h//2-size+2, 2*size-4, 2*size-4, 'empty')
        c.dot(c.w//2, c.h//2, 'reactive-foam')
        if wet: c.rect(0, c.h//2+1, c.w, c.h-c.h//2-1, 'water')
        if hot: c.rect(0, c.h//2+1, c.w, 6, 'lava').rect(0, c.h//2+7, c.w, 2, 'wall')
    return d
def build():
    S = (56, 40)
    E = [
    Exp('S01', 'steam 22 condenses to water 3 by age', 'kernel', [
        P('working', 'STEAM', slab('steam', None)), P('control', 'SMOKE INSTEAD', slab('smoke', None)),
        P('variant', 'THIN STEAM', slab('steam', None, 2)), P('variant', 'OVER LAVA', slab('steam', 'lava', 6, 0, 6))],
        '', ['int.kernel.steam.condense.v1'], 600),
    Exp('S02', 'fire 6 lives 240 ticks unless fed', 'kernel', [
        P('working', 'UNDER WAX', slab('wax-block', 'fire', 6)), P('control', 'FIRE ALONE', slab('empty', 'fire', 6)),
        P('variant', 'UNDER WOOD', slab('wood', 'fire', 6)), P('variant', 'ON WATER', floor('water', 6, 'fire', 6))],
        '', ['int.kernel.fire.ignite-smoke.v1'], 1200),
    Exp('S03', 'wood 7 burning', 'kernel', [
        P('working', 'FIRE BED', slab('wood', 'fire', 2)), P('control', 'SMOKE BED', slab('wood', 'smoke', 2)),
        P('variant', 'FIRE, WET BACK', lambda c: (slab('wood', 'fire', 2)(c), c.rect(4, 10, 48, 4, 'water').rect(2, 8, 2, 8, 'wall').rect(52, 8, 2, 8, 'wall'))),
        P('variant', 'LAVA BED', lambda c: c.rect(0, 30, 56, 2, 'wood').rect(0, 32, 56, 8, 'lava')),
        P('variant', 'BEAM LIT AT ONE END', lambda c: c.rect(4, 20, 48, 4, 'wood').rect(4, 24, 8, 12, 'fire')),
        P('variant', 'SLATS IN FIRE', lambda c: ([c.rect(4, 6+4*i, 48, 2, 'wood') for i in range(6)], [c.rect(4, 8+4*i, 48, 2, 'fire') for i in range(6)]))],
        '', ['int.kernel.combustible.burn.v1'], 1800),
    Exp('S04', 'the twenty burnable solids on lava 8, last pocket is red-brick 43 as control', 'family',
        [P('working', tag(f), fuel(f), (52, 20)) for f in FUELS]+[P('control', tag('red-brick'), fuel('red-brick'), (52, 20))],
        '', ['int.family.combustible-kernel'], 1800, 7),
    Exp('S05', 'gunpowder 26 trail', 'kernel', [
        P('working', 'FIRE LIT', trail('gunpowder', 'fire')), P('control', 'SMOKE LIT', trail('gunpowder', 'smoke')),
        P('variant', 'GAP OF 1', trail('gunpowder', 'fire', 1)), P('variant', 'GAP OF 12', trail('gunpowder', 'fire', 12))],
        '', ['int.kernel.gunpowder.hot-ignite.v1'], 600),
    Exp('S06', 'coal 27 embers', 'kernel', [
        P('working', 'FIRE ON TOP', floor('coal', 12, 'fire')), P('control', 'SMOKE ON TOP', floor('coal', 12, 'smoke')),
        P('variant', 'WATER QUENCH', lambda c: c.rect(0, 26, 40, 14, 'coal').rect(40, 24, 16, 16, 'water').rect(0, 18, 20, 8, 'fire')),
        P('variant', 'LAVA BED', lambda c: c.rect(0, 28, 56, 4, 'coal').rect(0, 32, 56, 8, 'lava'))],
        '', ['int.kernel.coal.burn.v1'], 1200),
    Exp('S07', 'oil 16 burning', 'kernel', [
        P('working', 'FIRE ON TOP', floor('oil', 10, 'fire')), P('control', 'SMOKE ON TOP', floor('oil', 10, 'smoke')),
        P('variant', 'SLICK ON WATER', lambda c: c.rect(0, 26, 56, 14, 'water').rect(0, 23, 56, 3, 'oil').rect(20, 15, 16, 8, 'fire')),
        P('variant', 'ONE SPARK', lambda c: c.rect(0, 30, 56, 10, 'oil').rect(28, 29, 1, 1, 'spark'))],
        '', ['oil.burn'], 900),
    Exp('S08', 'dust 14 flash', 'kernel', [
        P('working', 'FIRE ON TOP', floor('dust', 10, 'fire')), P('control', 'SMOKE ON TOP', floor('dust', 10, 'smoke')),
        P('variant', 'THIN TRAIL', trail('dust', 'fire')), P('variant', 'GAP OF 3', trail('dust', 'fire', 3))],
        '', ['dust.flash'], 600),
    Exp('S09', 'spark 34 charges metal 28, end boils water 3', 'kernel', [
        P('working', '4 CELL WIRE', wire('metal', 4)), P('control', 'NO SPARK', wire('metal', 4, False)),
        P('variant', '16 CELL WIRE', wire('metal', 16)), P('variant', 'WROUGHT-IRON 50', wire('wrought-iron', 4)),
        P('variant', 'CUT WIRE', wire('metal', 8, True, 2))],
        '', ['int.kernel.spark.charge-ignite.v1', 'int.kernel.metal.charge.v1', 'int.family.conductive-base-metal'], 900),
    Exp('S10', 'cement 30 curing to concrete 31', 'kernel', [
        P('working', 'OPEN AIR', floor('cement', 4)), P('control', 'SEALED NO AIR', lambda c: c.rect(0, 30, 56, 2, 'wall').rect(0, 32, 56, 8, 'cement')),
        P('variant', 'UNDER WATER', floor('cement', 4, 'water', 6)), P('variant', 'DEEP POUR', floor('cement', 24)),
        P('variant', 'ON CONCRETE SEALED', lambda c: c.rect(0, 28, 56, 2, 'wall').rect(0, 30, 56, 4, 'cement').rect(0, 34, 56, 6, 'concrete'))],
        '', ['int.kernel.cement.cure.v1'], 2400),
    Exp('S11', 'molten-glass 36 cooling to glass 35', 'kernel', [
        P('working', 'SINGLE DROPS', grid_drops('molten-glass')), P('control', 'POOL STAYS HOT', floor('molten-glass', 12)),
        P('variant', 'DROPS BY LAVA', grid_drops('molten-glass', 'lava')), P('variant', 'POOL + WATER', floor('molten-glass', 6, 'water', 8))],
        '', ['int.kernel.molten-glass.cool.v1'], 1200),
    Exp('S12', 'lava 8 lights only burnables', 'kernel', [
        P('working', 'ON WOOD', floor('wood', 8, 'lava', 4)), P('control', 'ON RED-BRICK', floor('red-brick', 8, 'lava', 4)),
        P('variant', 'ON ICE', floor('ice', 8, 'lava', 4)), P('variant', 'SHELF ABOVE', lambda c: c.rect(4, 20, 48, 6, 'wood').rect(0, 34, 56, 6, 'lava'))],
        '', ['int.kernel.lava.contact.v1', 'int.family.hot-source'], 1800),
    Exp('S13', 'ice 9 freezing and melting', 'kernel', [
        P('working', 'IN WATER 3', lambda c: c.rect(0, 20, 56, 20, 'water').rect(20, 28, 16, 8, 'ice')),
        P('control', 'IN BRINE 24', lambda c: c.rect(0, 20, 56, 20, 'brine').rect(20, 28, 16, 8, 'ice')),
        P('variant', 'NEAR FIRE', slab('ice', 'fire', 10, 0, 8)), P('variant', 'SCATTERED SEEDS', lambda c: (c.rect(0, 20, 56, 20, 'water'), [c.rect(4+8*i, 24+j*6, 2, 2, 'ice') for i in range(7) for j in range(3)]))],
        '', ['int.kernel.ice.phase.v1', 'int.family.aqueous-contact'], 2400),
    Exp('S14', 'acid 12 strength is finite', 'kernel', [
        P('working', 'ON RED-BRICK 43', floor('red-brick', 16, 'acid', 1)), P('control', 'ON WALL 1', floor('wall', 16, 'acid', 1)),
        P('variant', '8 DEEP', floor('red-brick', 16, 'acid', 8)), P('variant', 'THIN PLATE', lambda c: c.rect(0, 24, 56, 1, 'red-brick').rect(0, 23, 56, 1, 'acid').rect(0, 34, 56, 6, 'marble'))],
        '', ['int.kernel.acid.corrosion.v1'], 1200),
    Exp('S15', 'cloner 5 copies its first neighbour', 'kernel', [
        P('working', 'WATER TOUCHING', cloner('water')), P('control', 'NOTHING THERE', cloner(None)),
        P('variant', 'LAVA TOUCHING', cloner('lava')), P('variant', 'WATER THEN SAND', cloner('water', 'sand')),
        P('variant', 'WATER FALLS PAST', lambda c: c.rect(27, 20, 2, 2, 'cloner').rect(25, 1, 2, 2, 'water'))],
        '', ['int.kernel.cloner.capture-emit.v1', 'int.family.special-agent'], 900),
    Exp('S16', 'rocket 17 launches when hot, leaves its payload', 'kernel', [
        P('working', 'FIRE, SAND 2', rockets('fire'), (72, 56)), P('control', 'SMOKE', rockets('smoke'), (72, 56)),
        P('variant', 'LOADED OIL 16', rockets('fire', 'oil'), (72, 56)), P('variant', 'LOADED WATER 3', rockets('spark', 'water'), (72, 56))],
        '', ['int.kernel.rocket.trigger.v1'], 600),
    Exp('S17', 'foam 37 vanishes by age', 'kernel', [
        P('working', 'FOAM', slab('foam', None)), P('control', 'STEAM INSTEAD', slab('steam', None)),
        P('variant', 'THIN FOAM', slab('foam', None, 2)), P('variant', 'REFILLED BY ACID', lambda c: c.rect(0, 28, 56, 12, 'marble').rect(0, 24, 56, 4, 'acid'))],
        '', ['int.kernel.foam.lifecycle.v1'], 600),
    Exp('S18', 'fuel-gas 132 rises, needs heat', 'exotic', [
        P('working', 'HOT GLASS ON TOP', lambda c: c.rect(8, 14, 40, 10, 'fuel-gas').rect(20, 6, 16, 1, 'wall').rect(22, 2, 12, 4, 'molten-glass')),
        P('control', 'NO HEAT', gas('fuel-gas', None, '')),
        P('variant', 'LAVA ON FLOOR', lambda c: c.rect(8, 6, 40, 10, 'fuel-gas').rect(0, 36, 56, 4, 'lava')),
        P('variant', 'FIRE BELOW', gas('fuel-gas', 'fire', 'floor'))],
        '', ['exotic.fuel-gas'], 600),
    Exp('S19', 'flammable-vapour 133 sinks and expires', 'exotic', [
        P('working', 'LAVA ON FLOOR', lambda c: c.rect(8, 6, 40, 10, 'flammable-vapour').rect(20, 36, 16, 4, 'lava')),
        P('control', 'NO HEAT', gas('flammable-vapour', None, '')),
        P('variant', 'HEAT ON CEILING', lambda c: c.rect(8, 14, 40, 10, 'flammable-vapour').rect(20, 6, 16, 1, 'wall').rect(22, 2, 12, 4, 'molten-glass'))],
        '', ['exotic.flammable-vapour'], 1600),
    Exp('S20', 'resin 135 curing to cured-resin 136', 'exotic', [
        P('working', 'RESIN', floor('resin', 8)), P('control', 'OIL 16', floor('oil', 8)),
        P('variant', 'CURED CORE', lambda c: c.rect(0, 32, 56, 8, 'resin').rect(27, 32, 2, 8, 'cured-resin')), P('variant', 'FIRE FIRST', floor('resin', 8, 'fire', 6))],
        '', ['exotic.resin'], 600),
    Exp('S21', 'aerogel 137 soaks oil 16', 'exotic', [
        P('working', 'OIL ON TOP', floor('aerogel', 10, 'oil', 6)), P('control', 'WATER ON TOP', floor('aerogel', 10, 'water', 6)),
        P('variant', 'TOO MUCH OIL', floor('aerogel', 3, 'oil', 14)), P('variant', 'VAPOUR 133', floor('aerogel', 10, 'flammable-vapour', 6)), P('variant', 'FIRE', floor('aerogel', 10, 'fire', 6))],
        '', ['exotic.aerogel'], 900),
    Exp('S22', 'crystal-solution 161 grows quartz-crystal 122', 'artistic', [
        P('working', 'QUARTZ SEED', crystal('quartz-crystal')), P('control', 'GLASS SEED', crystal('glass')),
        P('variant', 'SEED MIDWAY', crystal('quartz-crystal', 30, False, True)), P('variant', 'SHALLOW', crystal('quartz-crystal', 6)),
        P('variant', 'THIN ON LAVA', lambda c: c.rect(0, 30, 56, 10, 'lava').rect(0, 29, 56, 1, 'crystal-solution').rect(27, 29, 2, 1, 'quartz-crystal'))],
        '', ['artistic.crystal-solution'], 2400),
    Exp('S23', 'wick-fibre 162 lifts oil 16', 'artistic', [
        P('working', 'OIL CUP', lamp()), P('control', 'EMPTY CUP', lamp(False)), P('variant', 'CUT WICK', lamp(True, True)),
        P('variant', 'LIT AT TOP', lambda c: (lamp()(c), c.rect(24, 6, 8, 2, 'fire')))],
        '', ['artistic.wick-fibre'], 1200),
    Exp('S24', 'reactive-foam 163 sets to aerogel 137', 'artistic', [
        P('working', 'OPEN', foam(0)), P('control', 'NO ROOM', foam(3)), P('variant', 'ON WATER', foam(0, True)), P('variant', 'SMALL ROOM', foam(5)), P('variant', 'ON LAVA', foam(0, False, True))],
        '', ['artistic.reactive-foam'], 600),
    ]
    return Grid('States', 'REACTION ATLAS 1C HEAT, TIME, STATE', 1408, E, ticks=2400)
