"""Reaction bench for everything except Fire. watch = (material, optional x, y, w, h); '-m' counts what was lost, 'm*' counts lit or charged cells.
first = tick the watched number first moved, goal = tick it reached the pocket's goal, peak and end = highest and last value."""
from lab_core import *
import grid_life as life, grid_smart as smart, grid_state as state
from grid_contact import arrange
W, C, V = 'working', 'control', 'variant'
WET = ('chalk-block', 'adobe-brick', 'raw-clay', 'rock-salt-block', 'gypsum-board', 'quicklime-block', 'rammed-earth', 'bare-iron', 'sugar-glass')
def rk(role, cap, draw, watch, goal, size=(56, 40), edits=()):
    p = Pocket(role, cap, draw, size); p.watch = watch if isinstance(watch, tuple) else (watch,); p.want = goal; p.edits = list(edits); return p
def dam(m, th=3): return lambda c: c.rect(0, 38, 56, 2, 'wall').rect(24, 10, th, 28, m).rect(0, 14, 24, 24, 'water')
def wire(n, end='water', m='metal', cut=0):
    def d(c):
        c.rect(0, 24, c.w, 16, 'wall').rect(4, 23, n, 1, m).rect(2, 22, 3, 1, 'spark')
        if cut: c.rect(8, 23, cut, 1, 'empty')
        c.rect(4+n, 24, 12, 8, end).rect(4+n, 23, 12, 1, end) if end != 'memory-mesh' else c.rect(4+n, 23, 6, 1, end)
    return d
def heaped(n):
    def d(c):
        smart.crack('repair-gel', n, 0)(c)
        for k in range(5): c.rect(6+13*k, 40-16-8, n, 8, 'nano-feed')
    return d
def score(fr, i):
    p = i['p']; m, *r = p.watch
    if m == 'seal':                                        # cracks with one unbroken row of scar from side to side
        v = []
        for t, f in fr:
            a = f[i['y']:i['y']+i['h'], i['x']:i['x']+i['w'], 0] == ID['scar-tissue']
            v.append((t, sum(any(a[q, k:k+r[0]].all() for q in range(22, 40)) for k in range(6, 71, 13))))
        return dict(want=p.want, first=next((t for t, n in v if n), None), goal=next((t for t, n in v if n >= p.want), None), peak=max(n for _, n in v), last=v[-1][1], moved=0, end={})
    x, y, w, h = r or (0, 0, i['w'], i['h']); s = np.s_[i['y']+y:i['y']+y+h, i['x']+x:i['x']+x+w]
    lost, lit = m[0] == '-', m[-1] == '*'; k = ID[m.strip('-*')]; v = []
    for t, f in fr:
        q = f[s]; n = int(((q[..., 0] == k) & ((q[..., 1] > 0) | (not lit))).sum()); v.append((t, n))
    if lost: v = [(t, v[0][1]-n) for t, n in v]
    whole = np.s_[i['y']:i['y']+i['h'], i['x']:i['x']+i['w']]
    return dict(want=p.want, first=next((t for t, n in v if n != v[0][1]), None), goal=next((t for t, n in v if n >= p.want), None), peak=max(n for _, n in v), last=v[-1][1],
                moved=max([b for (_, a), (b, c) in zip(v, v[1:]) if a != c], default=0), end={a: b for a, b in counts(fr[-1][1][whole][..., 0]).items() if a != 'wall'})
def then(*a): return lambda c: [f(c) for f in a]
def build():
    L, S = life, (72, 52); GY = L.GY; hot = lambda c: c.rect(0, 34, 56, 6, 'lava')
    glass = lambda d, extra=None: then(lambda c: c.rect(0, 40-d-6, 56, d, 'molten-glass').rect(0, 34, 56, 6, extra or 'wall'))
    sm = lambda d: d
    oil = lambda n, a=10: state.floor('aerogel', a, 'oil', n)
    E = [
    Exp('R01', 'water 3 resting on it', 'wet', [rk(W, tag(m), arrange('water', m, 12, 12), '-'+m, 60) for m in WET]+[rk(C, 'ADOBE, WALLED OFF', arrange('water', 'adobe-brick', 12, 12, True), '-adobe-brick', 60), rk(C, tag('red-brick'), arrange('water', 'red-brick', 12, 12), '-red-brick', 60)], '', columns=11),
    Exp('R02', 'a dam 3 thick holding water 3', 'wet', [rk(W, tag(m), dam(m), ('water', 28, 0, 28, 38), 40) for m in WET]+[rk(C, tag('red-brick'), dam('red-brick'), ('water', 28, 0, 28, 38), 40)], '', columns=11),
    Exp('R03', 'water 3 taken away at tick 60', 'wet', [rk(V, tag(m), arrange('water', m, 12, 12), '-'+m, 60, edits=[(60, 0, 0, 56, 28, 'empty')]) for m in ('adobe-brick', 'rock-salt-block', 'sugar-glass')], ''),
    Exp('R04', 'reactions that already worked', 'wet', [rk(C, 'SALT', arrange('water', 'salt', 12, 12), 'brine', 100), rk(C, 'SLUDGE', arrange('water', 'toxic-sludge', 12, 12), '-toxic-sludge', 200),
        rk(C, 'SODIUM', arrange('water', 'sodium', 12, 12), '-sodium', 200), rk(C, 'LAVA', arrange('lava', 'water', 12, 12), 'stone', 20), rk(C, 'BRINE ON IRON', arrange('brine', 'bare-iron', 12, 12), 'rusted-steel', 50)], ''),
    Exp('R10', 'molten-glass 36 setting', 'heat', [rk(W, 'DROPS', state.grid_drops('molten-glass'), 'glass', 8), rk(W, 'POOL 12 DEEP', glass(12), 'glass', 600), rk(V, 'PUDDLE 3 DEEP', glass(3), 'glass', 160),
        rk(C, 'POOL ON LAVA', glass(12, 'lava'), 'glass', 600), rk(V, 'LAVA GONE AT 600', glass(12, 'lava'), 'glass', 600, edits=[(600, 0, 34, 56, 6, 'stone')]), rk(V, 'POOL + WATER', state.floor('molten-glass', 6, 'water', 8), 'glass', 200)], ''),
    Exp('R20', 'metal 28 wire to water 3', 'power', [rk(W if n < 30 else V, f'{n} CELLS', wire(n), 'steam', 1, (72, 40)) for n in (4, 8, 16, 24, 32, 48)]
        +[rk(C, 'CUT', wire(16, cut=2), 'steam', 1, (72, 40)), rk(C, 'WROUGHT-IRON', wire(4, m='wrought-iron'), 'steam', 1, (72, 40))], ''),
    Exp('R21', 'metal 28 wire to other loads', 'power', [rk(V, '24 TO MESH', wire(24, 'memory-mesh'), 'memory-mesh*', 6, (72, 40)), rk(V, '16 TO GUNPOWDER', wire(16, 'gunpowder'), '-gunpowder', 60, (72, 40)), rk(V, '16 TO OIL', wire(16, 'oil'), '-oil', 60, (72, 40)),
        rk(V, 'PLATE 30x8', lambda c: c.rect(4, 16, 30, 8, 'metal').dot(3, 20, 'spark').rect(34, 16, 10, 8, 'water').rect(0, 24, 72, 2, 'wall').rect(44, 10, 2, 16, 'wall'), 'steam', 1, (72, 40)),
        rk(C, 'SYNAPTECH TO GUNPOWDER', smart.line('pulse-cell', out='gunpowder'), '-gunpowder', 1, (72, 40)), rk(C, 'SYNAPTECH TO METAL', smart.line('pulse-cell', out='metal'), 'metal*', 1, (72, 40))], ''),
    Exp('R30', 'branch-vine 150 and its room', 'life', [rk(W, 'OPEN AIR', L.bed('red-brick', (36, 'branch-vine')), 'branch-vine', 40, S), rk(C, 'NO ROOM', L.boxed('red-brick', 'branch-vine'), 'branch-vine', 2, S),
        rk(V, 'OPENED AT 800', L.boxed('red-brick', 'branch-vine'), 'branch-vine', 40, S, [(800, 34, GY-3, 5, 2, 'empty')]), rk(V, 'INHIBITOR', L.bed('red-brick', (36, 'branch-vine'), (35, 'inhibitor-cell')), 'branch-vine', 40, S),
        rk(V, 'INHIBITOR OFF AT 800', L.bed('red-brick', (36, 'branch-vine'), (35, 'inhibitor-cell')), 'branch-vine', 40, S, [(800, 35, GY-1, 1, 1, 'empty')]), rk(V, 'FOAM COVER', L.cover('foam'), 'branch-vine', 40, S), rk(V, 'SMOKE COVER', L.cover('smoke'), 'branch-vine', 40, S),
        rk(V, 'REFILLED BY VEIN', L.vein('branch-vine', 'red-brick'), 'branch-vine', 140, S)], ''),
    Exp('R31', 'tide-kelp 151 and shore-creeper 152', 'life', [rk(W, 'KELP AT POOL', then(L.bed('sand', (33, 'tide-kelp')), lambda c: c.rect(34, GY, 30, 6, 'water')), 'tide-kelp', 40, S), rk(C, 'KELP DRY', L.bed('sand', (33, 'tide-kelp')), 'tide-kelp', 2, S),
        rk(V, 'KELP WATERED AT 800', L.bed('sand', (33, 'tide-kelp')), 'tide-kelp', 40, S, [(800, 34, GY, 30, 6, 'water')]), rk(V, 'KELP DROWNED', then(lambda c: c.rect(0, 10, 72, 34, 'water'), L.bed('sand', (33, 'tide-kelp'))), 'tide-kelp', 2, S),
        rk(W, 'CREEPER', L.bed('sand', (12, 'shore-creeper')), 'shore-creeper', 60, S), rk(C, 'CREEPER IN AIR', L.bed('sand', (36, 20, 'shore-creeper')), 'shore-creeper', 2, S), rk(V, 'CREEPER AT A POOL', then(L.bed('packed-earth', (12, 'shore-creeper')), lambda c: c.rect(30, GY, 10, 4, 'water')), 'shore-creeper', 60, S),
        rk(V, 'POOL FILLED AT 800', then(L.bed('packed-earth', (12, 'shore-creeper')), lambda c: c.rect(30, GY, 10, 4, 'water')), 'shore-creeper', 60, S, [(800, 30, GY, 10, 4, 'glass')])], ''),
    Exp('R34', 'shore-creeper 152 on uneven ground', 'life', [rk(W, 'OVER A MOUND', then(L.bed('packed-earth', (12, 'shore-creeper')), lambda c: [c.rect(24+j, GY-1-j, 16-2*j, 1, 'sand') for j in range(5)]), ('shore-creeper', 42, 0, 30, 44), 12, S), rk(V, 'DOWN A STAIR', then(lambda c: [c.rect(0, 30+j, 20+5*j, 22-j, 'packed-earth') for j in range(10)], lambda c: c.dot(6, 29, 'shore-creeper')), ('shore-creeper', 40, 0, 32, 52), 8, S),
        rk(C, 'PIT 3 WIDE', then(L.bed('packed-earth', (12, 'shore-creeper')), lambda c: c.rect(30, GY, 3, 6, 'empty')), ('shore-creeper', 34, 0, 38, 52), 1, S)], ''),
    Exp('R32', 'climber 153, coral 154, mycelium 155', 'life', [rk(W, 'CLIMBER', then(L.bed('sand', (33, 'bloom-climber')), lambda c: c.rect(34, 4, 2, 40, 'wood')), 'bloom-climber', 40, S), rk(W, 'CORAL', L.bed('sand', (36, 'lumen-coral')), 'lumen-coral', 60, S),
        rk(C, 'CORAL OPENED AT 800', L.boxed('sand', 'lumen-coral'), 'lumen-coral', 2, S, [(800, 34, GY-3, 5, 2, 'empty')]), rk(W, 'MYCELIUM', L.bed('packed-earth', (20, 'mycelium')), 'mycelium', 40, S), rk(C, 'MYCELIUM UNFED', L.bed('red-brick', (20, 'mycelium')), 'mycelium', 2, S),
        rk(V, 'FED AT 800', L.bed('red-brick', (20, 'mycelium')), 'mycelium', 20, S, [(800, 12, GY, 50, 2, 'packed-earth')]), rk(V, 'FED AT 2100', L.bed('red-brick', (20, 'mycelium')), 'mycelium', 2, S, [(2100, 12, GY, 50, 2, 'packed-earth')])], ''),
    Exp('R33', 'bloomboing 158, nibblebyte 157', 'life', [rk(W, 'FLOWERS + BLOOMBOING', then(L.bed('sand', *L.lawn('bloom-climber')), lambda c: [c.dot(x, 40, 'bloomboing') for x in (6, 22, 38, 54)]), 'bloom-climber', 400, S), rk(C, 'NO BLOOMBOING', L.bed('sand', *L.lawn('bloom-climber')), 'bloom-climber', 400, S),
        rk(V, 'BRICK FLOOR', then(L.bed('red-brick', *L.lawn('bloom-climber')), lambda c: [c.dot(x, 40, 'bloomboing') for x in (6, 22, 38, 54)]), 'bloom-climber', 400, S), rk(C, 'BRICK, NO BLOOMBOING', L.bed('red-brick', *L.lawn('bloom-climber')), 'bloom-climber', 400, S),
        rk(V, 'VINES GRAZED', L.bed('sand', *L.lawn('branch-vine'), (4, 'nibblebyte'), (68, 'nibblebyte')), 'branch-vine', 200, S), rk(C, 'NOT GRAZED', L.bed('sand', *L.lawn('branch-vine')), 'branch-vine', 200, S)], ''),
    Exp('R40', 'repair-gel 144 across a crack', 'smart', [rk(W, '1 WIDE', smart.crack('repair-gel', 1), ('seal', 1), 5, (72, 40)), rk(C, '1 WIDE, NOT FED', smart.crack('repair-gel', 1, 0), ('seal', 1), 5, (72, 40)), rk(V, '3 WIDE, FEED IN NICHES', smart.crack('repair-gel', 3), ('seal', 3), 5, (72, 40)),
        *[rk(V if n < 7 else C, f'{n} WIDE, FEED ON TOP', heaped(n), ('seal', n), 5, (72, 40)) for n in (1, 3, 5, 7)], rk(C, '3 WIDE, INHIBITED', lambda c: (heaped(3)(c), [c.rect(6+13*k, 24, 3, 1, 'inhibitor-cell') for k in range(5)]), ('seal', 3), 5, (72, 40)), rk(C, 'MORPH 1 WIDE', smart.crack('morph-gel', 1), 'branchite', 40, (72, 40))], ''),
    Exp('R41', 'grey-goo 149', 'smart', [rk(W, 'ON WOOD', smart.goo('wood'), '-wood', 60, (72, 40)), rk(C, 'ON RED-BRICK', smart.goo('red-brick'), '-red-brick', 1, (72, 40)), rk(V, 'INHIBITOR ROW', smart.goo('wood', lambda c: c.rect(30, 26, 12, 1, 'inhibitor-cell')), '-wood', 60, (72, 40)),
        rk(V, 'PLANK DOOR', lambda c: c.rect(0, 30, 72, 10, 'wall').rect(34, 12, 4, 18, 'wood').rect(0, 10, 72, 2, 'wall').rect(33, 27, 1, 3, 'grey-goo'), '-wood', 60, (72, 40)), rk(V, 'ACID', smart.goo('wood', lambda c: c.rect(28, 20, 16, 3, 'acid')), '-wood', 60, (72, 40))], ''),
    Exp('R42', 'nutrient-vein 166', 'smart', [rk(W, '40 CELLS', smart.pipe(40), 'branchite', 60, (72, 40)), rk(C, 'NO FEED', smart.pipe(40, False), 'branchite', 60, (72, 40)), rk(C, 'CUT', smart.pipe(40, cut=True), 'branchite', 60, (72, 40)), rk(C, 'INHIBITOR', smart.pipe(40, inh=True), 'branchite', 60, (72, 40)),
        rk(V, '107 CELLS', lambda c: (c.rect(6, 8, 2, 3, 'nano-feed'), c.rect(8, 10, 50, 1, 'nutrient-vein').rect(57, 11, 1, 8, 'nutrient-vein').rect(8, 18, 49, 1, 'nutrient-vein').rect(0, 19, 72, 4, 'glass').rect(0, 11, 56, 3, 'glass').dot(7, 18, 'branchite')), 'branchite', 60, (72, 40))], ''),
    Exp('R44', 'memory-mesh 165: latch, inhibit, release, retrigger', 'smart', [rk(W, 'SPARKED AGAIN AT 700', smart.line('spark', 'memory-mesh', None), 'memory-mesh*', 40, (72, 40), [(300, 10, 23, 40, 1, 'inhibitor-cell'), (500, 10, 23, 40, 1, 'empty'), (700, 8, 24, 2, 1, 'spark')]),
        rk(C, 'INHIBITOR LEFT ON', smart.line('spark', 'memory-mesh', None), 'memory-mesh*', 40, (72, 40), [(300, 10, 23, 40, 1, 'inhibitor-cell'), (700, 8, 24, 2, 1, 'spark')]), rk(C, 'NEVER RESET', smart.line('spark', 'memory-mesh', None), 'memory-mesh*', 40, (72, 40), [(700, 8, 24, 2, 1, 'spark')])], ''),
    Exp('R43', 'aerogel 137 and oil 16', 'smart', [rk(W, 'OIL 6 ON 10', oil(6), '-oil', 300), rk(C, 'WATER ON TOP', state.floor('aerogel', 10, 'water', 6), '-aerogel', 1), rk(V, 'TOO MUCH OIL', oil(14, 3), '-oil', 160), rk(V, 'VAPOUR', state.floor('aerogel', 10, 'flammable-vapour', 6), '-aerogel', 200)], ''),
    ]
    return Grid('React', 'REACTION BENCH', 1408, E, ticks=2400)
