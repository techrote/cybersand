"""Grid 5: showcases. Each one is built around things grids 1 to 4 measured, opens paused, and has one user trigger.
`breaks` are single-change versions the test runs headless, so every "break it" claim is measured too."""
from core import *
from grid_mech import gated, armed, stages
S = (232, 144)
def show(cap, draw, gate, st, breaks=()):
    p = gated('working', cap, draw, gate, st); p.w, p.h = S; p.breaks = list(breaks); return p
def glyphs(c, x, y, s, m, k):
    for ch in s:
        for i, col in enumerate(FONT[ch]):
            for j in range(7):
                if col >> j & 1: c.rect(x+i*k, y+j*k, k, k, m)
        x += 7*k
# X1 delay lines spell a word
def sign(swap=None):
    def d(c):
        c.rect(0, 23, 3, 2, 'wall')
        x = 3
        for n in range(3):
            tap = 16+72*n
            c.rect(x, 22, tap+13-x, 1, 'synaptech').rect(tap, 22, 1, 38, 'synaptech')
            x = tap+12
            if n < 2:                                   # a folded delay line, one empty cell between folds
                for k in range(10): c.rect(x+4*k, 22, 1, 30, 'synaptech')
                for k in range(9): c.rect(x+4*k, 51 if k % 2 == 0 else 22, 5, 1, 'synaptech')
                x += 36; c.rect(x, 22, 72*(n+1)+16-x, 1, 'synaptech')
            glyphs(c, 14+72*n, 60, 'RUN'[n], 'memory-mesh', 6)
        if swap: c.rect(tap-10, 22, 2, 1, swap)
    return d
# X2 megaflora floating on a still solution wait for a crystal to grow up to them
WAIT = ['lantern-bloom', 'broad-oak', 'fern-bracken', 'weeping-willow', 'giant-redwood']
def garden(bath='crystal-solution'):
    def d(c):
        c.rect(0, 124, 232, 20, bath)
        for k, m in enumerate(WAIT): c.dot(24+46*k, 123, m)
    return d
# X3 kelp grows a curtain that holds the reservoir
def dam(kelp=True):
    def d(c):
        c.rect(0, 40, 80, 4, 'wall').rect(72, 8, 4, 36, 'wall').rect(0, 40, 3, 4, 'magnesium-plate').rect(0, 12, 72, 28, 'water')
        c.rect(0, 88, 76, 4, 'wall').rect(36, 78, 4, 10, 'glass').rect(72, 78, 4, 66, 'wall').rect(76, 128, 156, 16, 'wall').rect(100, 120, 120, 8, 'sodium')
        if kelp: c.dot(38, 77, 'tide-kelp')
    return d
# X4 ice gives the weaver a hard edge, the weaver paves to a sleeping tree
def road(moat='water'):
    def d(c):
        c.rect(0, 120, 232, 24, 'steel-plate').rect(76, 120, 50, 6, 'empty').rect(76, 126, 50, 5, moat).dot(70, 119, 'edge-weaver').rect(60, 118, 9, 2, 'steel-plate').dot(134, 118, 'giant-redwood')
    return d
# X5 grey goo eats the shutter from inside the tank, brine marks the hull
def tide(guard=False):
    def d(c):
        c.rect(40, 6, 4, 42, 'wall').rect(180, 6, 4, 42, 'wall').rect(44, 44, 136, 4, 'wall').rect(100, 44, 12, 4, 'wood').rect(44, 24, 136, 20, 'brine')
        if guard: c.rect(100, 43, 12, 1, 'inhibitor-cell')
        for k in range(14): c.rect(20+3*k, 100+2*k, 172-6*k, 2, 'bare-iron')     # hull
        c.rect(102, 70, 8, 30, 'bare-iron').rect(70, 80, 72, 5, 'bare-iron')
    return d
# X6 one crystal painted into a still solution
def geode():
    def d(c):
        c.rect(0, 0, 232, 144, 'obsidian').disc(116, 72, 66, 'crystal-solution')
    return d
# X7 a signal kept alive by a pile of loose granules after its source is spent
def echo():
    def d(c):
        c.rect(0, 101, 232, 4, 'glass').dot(9, 100, 'pulse-cell').rect(10, 100, 66, 1, 'synaptech').rect(80, 100, 67, 1, 'synaptech')
        c.rect(146, 58, 1, 43, 'synaptech'); glyphs(c, 147, 58, 'ON', 'memory-mesh', 5)
    return d
# X8 rockets write any material they touched before launch
LOADS = ['neon-cyan', 'quartz-crystal', 'neon-magenta', 'ice', 'neon-amber', 'led-white', 'uranium-glass']
def loom(loads=LOADS):
    def d(c):
        for k in range(22):
            x = 10+10*k
            c.rect(x-2, 73, 4, 1, 'wall').dot(x-2, 72, 'wall').dot(x+1, 72, 'wall').dot(x-1, 72, loads[k*3 % len(loads)]).dot(x, 72, 'rocket')
    return d
def build():
    L = lambda n: (14+72*n, 60, 30, 42)
    E = [
    Exp('X1', 'RUN: one spark, three delay lines', 'showcase', [show('SPARK 34 STARTS IT', sign(), (0, 20, 3, 3, 'spark'),
        [('R lights', L(0), 'memory-mesh*', 60), ('U lights', L(1), 'memory-mesh*', 60), ('N lights', L(2), 'memory-mesh*', 60)], [('two carrier cells swapped for copper 53', sign('copper'), 2)])], ''),
    Exp('X2', 'THE CRYSTAL GARDEN: roots wake when the ground reaches them', 'showcase', [show('PAINT QUARTZ-CRYSTAL 122', garden(), (2, 132, 2, 2, 'quartz-crystal'),
        [('crystal takes hold', (0, 124, 40, 20), 'quartz-crystal', 100)]+[(f'{m} wakes', (24+46*k-23, 4, 46, 119), m, 20) for k, m in enumerate(WAIT)], [('brine 24 instead of crystal-solution 161', garden('brine'), 0)])], ''),
    Exp('X3', 'THE LIVING DAM: kelp 151 grows a curtain that holds a reservoir', 'showcase', [show('FIRE 6 OPENS THE TANK', dam(), (0, 44, 3, 6, 'fire'),
        [('water arrives', (0, 60, 36, 28), 'water', 100), ('kelp wakes', (0, 44, 80, 34), 'tide-kelp', 5), ('curtain reaches the roof', (30, 44, 50, 3), 'tide-kelp', 1), ('reservoir held at 2000', (0, 44, 44, 44), 'water', 1000, 2000)], [('no kelp: sodium floods', dam(False), 1)])], ''),
    Exp('X4', 'THE ICE ROAD: ice 9, then a weaver 164, then a tree', 'showcase', [show('PAINT ICE 9 IN THE MOAT', road(), (78, 128, 2, 2, 'ice'),
        [('ice takes hold', (76, 120, 50, 11), 'ice', 40), ('weaver is on the ice', (90, 120, 30, 11), 'scar-tissue', 5), ('weaver reaches the far bank', (127, 112, 12, 8), 'scar-tissue', 3), ('giant-redwood wakes', (80, 0, 110, 119), 'giant-redwood', 20)], [('brine 24 moat', road('brine'), 1)])], ''),
    Exp('X5', 'THE RUST LINE: goo 149 lets the sea in, iron keeps the mark', 'showcase', [show('GREY-GOO 149 ON THE SHUTTER', tide(), (101, 40, 10, 4, 'grey-goo'),
        [('goo eats the shutter', (100, 44, 12, 4), 'grey-goo', 6), ('brine escapes', (0, 48, 232, 96), 'brine', 100), ('hull rusts', (0, 60, 232, 84), 'rusted-steel', 60)], [('inhibitor-cell 148 over the shutter', tide(True), 1)])], ''),
    Exp('X6', 'THE GEODE: one seed turns the whole chamber', 'showcase', [show('PAINT QUARTZ-CRYSTAL 122', geode(), (115, 71, 2, 2, 'quartz-crystal'),
        [(f'{n} cells of crystal', (50, 6, 132, 132), 'quartz-crystal', n) for n in (50, 400, 1500, 4000)], [('glass 35 seed', geode(), 0, 'glass')])], ''),
    Exp('X7', 'THE ECHO: granules 138 keep ringing after the source is spent', 'showcase', [show('DROP CONDUCTIVE-GRANULES 138', echo(), (76, 80, 4, 6, 'conductive-granules'),
        [('gap closed', (81, 100, 60, 1), 'synaptech*', 1), ('ON lights', (147, 58, 70, 35), 'memory-mesh*', 150), ('still ringing at 2000', (10, 90, 136, 11), 'synaptech*', 1, 2000)], [('sand 2 dropped', echo(), 0, 'sand')])], ''),
    Exp('X8', 'THE LOOM: rockets 17 write whatever they touch', 'showcase', [show('MOLTEN-GLASS 36 RAIN', loom(), (0, 56, 232, 1, 'molten-glass'),
        [('rockets write neon-cyan', (0, 0, 232, 144), 'neon-cyan', 20), ('quartz strands', (0, 0, 232, 144), 'quartz-crystal', 20), ('ice strands', (0, 0, 232, 144), 'ice', 20), ('neon-amber strands', (0, 0, 232, 144), 'neon-amber', 20), ('strands still hang at 2000', (0, 0, 232, 144), 'neon-cyan', 40, 2000)], [('rockets carry nothing', loom(['wall']), 1)])], ''),
    ]
    for e in E: e.rules = ['show.'+e.key.lower()]
    return Grid('Showcases', 'REACTION ATLAS 5 SHOWCASES', 1024, E, ticks=2400)
