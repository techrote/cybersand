"""The author's reference grids. Every pocket waits for one trigger, so each can be run and reset by itself.
standard(): ordinary fire, water, heat and powder, three to a row: it works, its limit, it should not work.
advanced(): one trigger first, then causal chains: source > carrier > sense or gate > actuator > result, each with an interrupted and an exhausted arm."""
from lab_core import *
import grid_expand as X, grid_react as R, grid_fire as Q
W, C, V = 'working', 'control', 'variant'; S = (72, 40); B = (168, 104); F = 34
def g(role, cap, draw, gate, *stages, size=S, extra=()):
    """gate = (x, y, w, h, material) painted by the user; stages = (name, (x, y, w, h), material, at least n[, not before])"""
    p = Pocket(role, cap, draw, size); p.gate = gate; p.stages = list(stages); p.extra = list(extra); return p
ALL = (0, 0, 72, 40)
def row(key, title, note, *ps): return Exp(key, title, 'full', list(ps), note)
d = X.d
def standard():
    beam = lambda **k: Q.beam(src=None, **k); lit = (4, 24, 8, 12, 'fire'); far = (44, 16, 24, 10)
    line = lambda m, n=40: d((6, 20, n, 1, m), (6+n, 19, 6, 3, 'gunpowder'), (5+n, 22, 8, 1, 'wall'), (12+n, 19, 1, 3, 'wall'), (1, 23, 6, 1, 'wall'), (1, 17, 6, 1, 'wall'), (1, 17, 1, 7, 'wall'))
    hole = lambda m: d((0, 18, 20, 2, 'wall'), (53, 18, 19, 2, 'wall'), (20, 18, 15, 2, m), (38, 18, 15, 2, m), (30, 5, 14, 2, 'thatch'))
    funnel = lambda m, top: d((10, 6, 1, 14, 'wall'), (50, 6, 1, 14, 'wall'), (11, 18, 39, 2, m), *([(11, 10, 39, 8, top)] if top else []))
    wire = lambda n, m='metal': lambda c: c.rect(0, 24, 72, 16, 'wall').rect(5, 23, n, 1, m).rect(5+n, 24, 12, 8, 'water').rect(5+n, 23, 12, 1, 'water')
    spark = (2, 23, 3, 1, 'spark')
    E = [
    row('A1', 'light a beam from below', 'Fire walks a beam by touch. Eight empty cells stop it. Damp wood refuses it.',
        g(W, 'BURNS TO THE END', beam(), lit, ('it carries', far, 'wood*', 8)), g(V, 'A GAP OF 8 HOLDS', beam(cut=8), lit, ('near half burns', (12, 16, 24, 10), 'wood*', 8)), g(C, 'WET IN THE MIDDLE', lambda c: (beam()(c), c.rect(36, 14, 12, 6, 'water').rect(34, 12, 2, 8, 'wall').rect(48, 12, 2, 8, 'wall')), lit, ('far end burns', (52, 16, 16, 10), 'wood*', 1))),
    row('A2', 'fuel sets the pace', 'The same flame under three fuels. Compare when the far end lights.', *[g(W, tag(m), beam(m=m), lit, ('far end lights', far, m+'*', 4)) for m in ('cardboard', 'wood', 'oak-log')]),
    row('A3', 'three ways to carry fire to powder', 'Quick-match arrives at once. Wood takes seconds and may light what it passes. Slow-match keeps time and shows no flame until it arrives.',
        *[g(W, tag(m), line(m), (2, 18, 4, 5, 'fire'), ('powder goes', (46, 16, 8, 6), 'fire', 3)) for m in ('quick-match', 'wood', 'slow-match')]),
    row('A4', 'put it out', 'The beam is already burning. Pour from above. Smother-sand leaves no puddle; plain sand does nothing.',
        *[g(r, tag(m), lambda c: (fl(c), c.rect(4, 28, 64, 4, 'wood').rect(4, 32, 8, 2, 'lava')), (14, 18, 54, 6, m), ('most is saved', (30, 26, 38, 6), k, 60, 2200)) for r, m, k in ((W, 'water', 'wood'), (W, 'smother-sand', 'wood'), (C, 'sand', 'wood'))]),
    row('A5', 'a hole between fire and thatch', 'Swell-board closes its own hole when a flame reaches it. Red-brick leaves the hole open.',
        g(W, 'SWELL-BOARD 200', hole('swell-board'), (26, 28, 20, 6, 'fire'), ('hole closes', (34, 14, 5, 10), 'fire-char', 10), ('thatch survives', (28, 4, 18, 6), 'thatch', 28, 900)), g(C, 'RED-BRICK 43', hole('red-brick'), (26, 28, 20, 6, 'fire'), ('thatch survives', (28, 4, 18, 6), 'thatch', 28, 900)), g(V, 'WATER CLEARS CHAR', d((10, 24, 50, 8, 'fire-char'), (8, 10, 2, 24, 'wall'), (60, 10, 2, 24, 'wall')), (10, 14, 50, 9, 'water'), ('char is gone', (10, 26, 50, 8), 'water', 120))),
    row('A6', 'slow beds', 'Coal creeps and is spent. Peat smoulders half a minute a cell and relights what touches it. A wet seam stops coal.',
        g(W, 'COAL 27', lambda c: c.rect(4, 32, 64, 8, 'coal'), (4, 22, 10, 10, 'fire'), ('embers reach the end', (56, 30, 14, 10), 'coal*', 3)), g(W, 'PEAT 202 THEN WOOD', d((20, 28, 24, 6, 'peat-block'), (44, 28, 20, 4, 'wood')), (12, 24, 8, 10, 'fire'), ('peat holds fire', (20, 26, 24, 8), 'peat-block*', 30), ('wood lights late', (46, 26, 18, 8), 'wood*', 6)), g(C, 'WET SEAM', lambda c: c.rect(4, 32, 64, 8, 'coal').rect(36, 30, 8, 10, 'water'), (4, 22, 10, 10, 'fire'), ('embers reach the end', (56, 30, 14, 10), 'coal*', 1))),
    row('A7', 'water 3 against soft walls', 'A wall slumps and opens. The same clay as a floor seals under one layer of paste. Brick holds.',
        *[g(r, cap, dr, gt, ('water gets past', reg, 'water', 40)) for r, cap, dr, gt, reg in ((W, 'ADOBE WALL', lambda c: c.rect(0, 38, 56, 2, 'wall').rect(24, 10, 3, 28, 'adobe-brick'), (0, 14, 24, 24, 'water'), (28, 0, 44, 38)), (C, 'ADOBE FLOOR', funnel('adobe-brick', None), (11, 8, 39, 10, 'water'), (0, 20, 72, 14)), (C, 'BRICK WALL', lambda c: c.rect(0, 38, 56, 2, 'wall').rect(24, 10, 3, 28, 'red-brick'), (0, 14, 24, 24, 'water'), (28, 0, 44, 38)))]),
    row('A8', 'a plug that must be kept damp', 'Swollen-clay holds a tank for as long as water touches it. Left dry it crumbles after about half a minute and drops its load, so a drained pond opens its own gate.',
        *[g(r, cap, d((10, 6, 1, 16, 'wall'), (50, 6, 1, 16, 'wall'), (10, 20, 41, 2, 'wall'), (27, 19, 7, 3, m)), (11, 11, 39, 8, w), st) for r, cap, m, w, st in ((W, 'WET: IT HOLDS', 'swollen-clay', 'water', ('tank is still full', (11, 6, 39, 14), 'water', 250, 2000)), (W, 'DRY: IT LETS GO', 'swollen-clay', 'sand', ('sand drops', (0, 24, 72, 10), 'sand', 30)), (C, 'BRICK NEVER DOES', 'red-brick', 'sand', ('sand drops', (0, 24, 72, 10), 'sand', 1)))]),
    row('A9', 'acid 12', 'Acid eats metal and almost everything else. Glazed-lining is the exception. Soda-ash turns acid into brine.',
        g(W, 'METAL 28', d((10, 24, 40, 10, 'metal')), (14, 16, 32, 8, 'acid'), ('metal is eaten', ALL, 'rust', 10)), g(C, 'GLAZED-LINING 210', d((10, 24, 40, 10, 'glazed-lining')), (14, 16, 32, 8, 'acid'), ('acid eats it', (10, 24, 40, 10), 'empty', 1)), g(V, 'SODA-ASH 211', d((10, 28, 40, 6, 'acid'), (9, 10, 1, 24, 'glazed-lining'), (50, 10, 1, 24, 'glazed-lining'), (10, 33, 40, 1, 'glazed-lining')), (10, 14, 40, 5, 'soda-ash'), ('brine is left', ALL, 'brine', 120))),
    row('A10', 'stored heat and stored cold', 'Hearthstone takes heat in, passes it along and boils what it touches after the fire is gone. Chill-stone skins lava until its cold is spent.',
        g(W, 'HEARTHSTONE 204', d((34, 28, 16, 6, 'hearthstone'), (50, 22, 14, 12, 'water'), (49, 22, 1, 6, 'wall'), (64, 20, 1, 14, 'wall')), (24, 26, 10, 8, 'lava'), ('heat crosses', (46, 26, 4, 8), 'hearthstone*', 20), ('water boils', ALL, 'steam', 10)), g(C, 'RED-BRICK 43', d((34, 28, 16, 6, 'red-brick'), (50, 22, 14, 12, 'water'), (49, 22, 1, 6, 'wall'), (64, 20, 1, 14, 'wall')), (24, 26, 10, 8, 'lava'), ('water boils', ALL, 'steam', 1)), g(W, 'CHILL-STONE 205', d((30, 24, 6, 10, 'chill-stone')), (10, 26, 20, 8, 'lava'), ('stone skin', ALL, 'stone', 10))),
    row('A11', 'solid, loose and solid again', 'Molten glass sets in about 15 seconds. Fusible-plate drops its load under any flame and sets where it lands. Lava melts swept-up cullet.',
        g(W, 'MOLTEN GLASS 36', d((14, 24, 1, 10, 'wall'), (56, 24, 1, 10, 'wall')), (15, 28, 41, 5, 'molten-glass'), ('it sets', ALL, 'glass', 150)), g(W, 'FUSIBLE-PLATE 206', d((20, 6, 1, 14, 'wall'), (50, 6, 1, 14, 'wall'), (21, 18, 29, 2, 'fusible-plate'), (21, 10, 29, 8, 'sand')), (24, 20, 22, 6, 'fire'), ('sand drops', (0, 26, 72, 8), 'sand', 100), ('plate sets below', (0, 20, 72, 14), 'fusible-plate', 20)), g(W, 'CULLET 213', d((14, 26, 1, 8, 'wall'), (56, 26, 1, 8, 'wall'), (15, 30, 41, 4, 'lava')), (18, 18, 34, 5, 'cullet'), ('it melts', ALL, 'molten-glass', 40))),
    row('A12', 'metal 28 as a wire', 'A spark fades by about two units a cell: 12 cells still boil water, 48 do not. Other metals carry nothing.',
        g(W, '12 CELLS', wire(12), spark, ('water boils', ALL, 'steam', 1)), g(C, '48 CELLS', wire(48), spark, ('water boils', ALL, 'steam', 1)), g(C, 'WROUGHT-IRON 50', wire(16, 'wrought-iron'), spark, ('water boils', ALL, 'steam', 1))),
    row('A13', 'sieves and vents', 'Powder-sieve passes grain and holds liquid. Gas-vent passes gas and holds flame.',
        g(W, 'SAND THROUGH SIEVE 208', funnel('powder-sieve', None), (11, 8, 39, 8, 'sand'), ('sand comes through', (0, 20, 72, 14), 'sand', 200)), g(C, 'WATER ON SIEVE 208', funnel('powder-sieve', None), (11, 8, 39, 8, 'water'), ('water comes through', (0, 20, 72, 14), 'water', 1)), g(W, 'SMOKE THROUGH VENT 209', d((10, 16, 1, 18, 'wall'), (50, 16, 1, 18, 'wall'), (11, 16, 39, 2, 'gas-vent')), (11, 26, 39, 8, 'smoke'), ('smoke climbs out', (0, 0, 72, 16), 'smoke', 60))),
    row('A14', 'one spark, one wall', 'Shatter-panel cracks from end to end at a touch and falls as cullet. Glass does not care.',
        g(W, 'SHATTER-PANEL 212', d((30, 4, 2, 30, 'shatter-panel'), (4, 14, 26, 20, 'sand')), (32, 20, 2, 1, 'spark'), ('wall falls', ALL, 'cullet', 50), ('sand runs out', (34, 10, 38, 24), 'sand', 12)), g(C, 'GLASS 35', d((30, 4, 3, 30, 'glass'), (4, 14, 26, 20, 'sand')), (33, 20, 2, 1, 'spark'), ('sand runs out', (34, 10, 38, 24), 'sand', 1)), g(C, 'A GAP STOPS THE CRACK', d((30, 4, 3, 12, 'shatter-panel'), (30, 18, 3, 16, 'shatter-panel')), (33, 8, 2, 1, 'spark'), ('upper half falls', ALL, 'cullet', 30), ('lower half falls', ALL, 'cullet', 70))),
    ]
    return Grid('Standard', 'STANDARD REACTION GRID', 768, E, ticks=2400)
def fl(c): return c.rect(0, F, 72, 6, 'wall')
# ---- advanced: single triggers
def line(m, *ops, n=30): return d((1, 11, 4, 1, 'wall'), (1, 12, 1, 1, 'wall'), (1, 13, 4, 1, 'wall'), (4, 12, n, 1, m), *ops)
KEY = (2, 12, 2, 1, 'spark'); LAMP = 'signal-lamp'
# ---- advanced: chains. Floor of a chain pocket
G = 96
def floor(c): return c.rect(0, G, B[0], B[1]-G, 'wall')
def alarm(cut=0, tank=22):
    """fire > thermo-cell > synaptech > shutter > water > fire out"""
    def f(c):
        floor(c); c.rect(8, G-6, 74, 6, 'wood').rect(8, G-8, 10, 2, 'thatch')
        c.rect(40, G-7, 1, 1, 'thermo-cell').rect(40, 20, 1, G-27, 'synaptech').rect(40, 19, 26, 1, 'synaptech')
        if cut: c.rect(40, 50, 1, cut, 'empty')
        c.rect(66, 18, 24, 2, 'shutter-cell').rect(65, 20, 1, 24, 'wall').rect(90, 14, 2, 30, 'wall')
        # the shutter hangs in a slot and holds the tank to its right
        c.rect(66, 18, 24, 2, 'empty').rect(66, 19, 1, 1, 'shutter-cell').rect(66, 20, 1, 24, 'shutter-slat').rect(67, 43, 24, 2, 'wall').rect(66, 44, 1, 1, 'wall')
        if tank: c.rect(67, 43-tank, 23, tank, 'water')
        c.rect(65, 20, 1, 24, 'empty').rect(30, 46, 37, 1, 'wall').rect(30, 46, 6, 1, 'empty')
        if not cut: c.rect(40, 46, 1, 1, 'synaptech')      # the wire passes through the shelf
    return f
def rainkey(fuse=1, sand=8, plate='fusible-plate'):
    """water > moist-cell > delay-cell > glow-plug > slow-match > fusible-plate > sand > load-cell > lamp"""
    def f(c):
        floor(c); c.rect(4, 40, 2, 14, 'wall').rect(18, 40, 2, 14, 'wall').rect(4, 54, 16, 2, 'wall').rect(12, 53, 1, 1, 'moist-cell').rect(12, 54, 1, 3, 'synaptech').rect(12, 57, 12, 1, 'synaptech')
        c.rect(24, 57, 10, 1, 'delay-cell').rect(34, 57, 4, 1, 'synaptech').rect(38, 57, 1, 1, 'glow-plug').rect(39, 57, 24, 1, 'slow-match')
        if not fuse: c.rect(48, 57, 3, 1, 'empty')
        c.rect(63, 52, 2, 6, 'wall').rect(63, 34, 2, 18, 'wall').rect(90, 34, 2, 24, 'wall').rect(63, 57, 1, 1, 'slow-match').rect(64, 57, 1, 1, 'slow-match').rect(65, 57, 1, 1, 'slow-match').rect(66, 57, 23, 1, 'quick-match').rect(65, 54, 25, 2, plate).rect(65, 56, 25, 1, 'empty')
        c.rect(66, 56, 23, 1, 'empty')
        if sand: c.rect(65, 54-sand, 25, sand, 'sand')
        c.rect(78, G-1, 1, 1, 'load-cell').rect(79, G-1, 30, 1, 'empty').rect(78, G, 1, 1, 'synaptech').rect(78, G+1, 40, 1, 'synaptech').rect(118, G-4, 1, 6, 'synaptech').rect(119, G-10, 14, 8, LAMP+'@lamp-green')
    return f
def twokeys(right=True, reed=True):
    """two sparks > pair-cell > auger > brine > desalt-reed > clean water > thirst-moss"""
    def f(c):
        floor(c); c.rect(4, 10, 40, 1, 'synaptech').rect(44, 10, 1, 4, 'pair-cell').rect(45, 10, 40, 1, 'synaptech').rect(43, 14, 3, 2, 'auger-head')
        c.rect(1, 9, 4, 1, 'wall').rect(1, 11, 4, 1, 'wall').rect(1, 10, 1, 1, 'wall').rect(84, 9, 4, 1, 'wall').rect(84, 11, 4, 1, 'wall').rect(87, 10, 1, 1, 'wall')
        # a cistern of brine with a plug of earth in its floor, right under the bits
        c.rect(26, 16, 2, 20, 'wall').rect(60, 16, 2, 20, 'wall').rect(28, 34, 32, 2, 'wall').rect(42, 32, 5, 4, 'packed-earth').rect(28, 18, 32, 14, 'brine').rect(28, 32, 14, 2, 'wall').rect(47, 32, 13, 2, 'wall')
        c.rect(43, 16, 3, 16, 'packed-earth')
        c.rect(24, G-16, 2, 16, 'wall').rect(62, G-10, 74, 10, 'red-brick').rect(84, G-34, 2, 24, 'red-brick').rect(83, G-11, 1, 1, 'thirst-moss')
        if reed:
            for x in range(27, 58, 4): c.rect(x, G-8, 1, 8, 'desalt-reed')
    return f
def boiler(vent='gas-vent', kettle=8):
    """peat > hearthstone > steam > vent > chill-stone > rain > moist-cell > lamp"""
    def f(c):
        y = G-34                                               # the vent; its right wall ends level with it, so rain runs off to the right
        floor(c); c.rect(14, G-8, 28, 8, 'peat-block').rect(8, G-10, 4, 10, 'wall').rect(12, G-10, 2, 2, 'wall').rect(14, G-14, 28, 6, 'hearthstone').rect(42, y, 2, 34, 'wall').rect(12, y-18, 2, 26, 'wall').rect(12, y+8, 2, 16, 'wall')
        if kettle: c.rect(14, G-14-kettle, 28, kettle, 'water')
        c.rect(14, y, 28, 2, vent).rect(12, y-20, 58, 2, 'wall').rect(14, y-18, 54, 3, 'chill-stone').rect(68, y-18, 2, 30, 'wall')
        c.rect(44, y, 8, 2, 'wall').rect(50, y, 2, 12, 'wall').rect(52, y+10, 18, 2, 'wall').rect(52, y+10, 18, 1, 'moist-cell').rect(52, y+11, 18, 1, 'synaptech').rect(60, y+11, 1, 6, 'synaptech').rect(60, y+16, 40, 1, 'synaptech').rect(100, y+10, 14, 8, LAMP+'@lamp-amber')
    return f
def web(silk=1, bank=1):
    """silkling lays a bridge > sand rests on it > fire cuts it > load-cell > charge-bank > metal > powder"""
    def f(c):
        floor(c); c.rect(0, 40, 24, 3, 'wall').rect(64, 40, 24, 3, 'wall').rect(24, 40, 40, 1, 'silk') if silk else c.rect(0, 40, 24, 3, 'wall').rect(64, 40, 24, 3, 'wall')
        c.rect(22, 20, 2, 20, 'wall').rect(64, 20, 2, 20, 'wall').rect(26, 30, 36, 10, 'sand') if silk else None
        c.rect(44, G-1, 1, 1, 'load-cell').rect(44, G, 1, 1, 'synaptech').rect(44, G+1, 50, 1, 'synaptech').rect(94, G-3, 1, 5, 'synaptech')
        c.rect(95, G-3, 2, 2, 'charge-bank' if bank else 'synaptech').rect(97, G-3, 20, 1, 'metal').rect(97, G-2, 20, 2, 'wall').rect(117, G-7, 12, 6, 'gunpowder').rect(117, G-1, 14, 1, 'wall').rect(129, G-8, 2, 8, 'wall')
    return f
def advanced():
    tank = ((0, 13, 24, 21, 'water'), (24, 13, 1, 21, 'shutter-slat'))
    def b(r, cap, draw, gate, *st, extra=()):
        def lasting(c):                                  # the wire ends in a memory-mesh, so a chain's lamp is still lit when you look
            draw(c); lampy = c.a & 255 == ID[LAMP]; near = np.zeros_like(lampy)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1): near |= np.roll(lampy, (dy, dx), (0, 1))
            c.a[near & (c.a == ID['synaptech'])] = ID['memory-mesh']
        return g(r, cap, lasting, gate, *st, size=B, extra=extra)
    lampbox = lambda sensor: d((30, F-1, 1, 1, sensor), (30, F, 1, 2, 'synaptech'), (31, F+1, 20, 1, 'synaptech'), (51, F-6, 1, 8, 'synaptech'), (52, F-8, 10, 8, LAMP))
    lit = ('lamp lights', (50, 20, 16, 16), LAMP+'*', 40)
    E = [
    row('B1', 'a sense, a wire and a lamp', 'Each sense gives one pulse for one arrival and ignores everything else.',
        g(W, 'WATER ON MOIST-CELL 224', lampbox('moist-cell'), (12, 20, 18, 12, 'water'), lit), g(W, 'FIRE ON THERMO-CELL 225', lampbox('thermo-cell'), (24, 27, 6, 7, 'fire'), lit), g(W, 'SAND ON LOAD-CELL 226', lampbox('load-cell'), (24, 12, 12, 4, 'sand'), lit)),
    row('B2', 'the wrong thing arrives', 'The same three senses, each given what another one wants.',
        g(C, 'SAND ON MOIST-CELL', lampbox('moist-cell'), (24, 12, 12, 4, 'sand'), lit), g(C, 'SMOKE ON THERMO-CELL', lampbox('thermo-cell'), (24, 27, 6, 7, 'smoke'), lit), g(C, 'WATER ON LOAD-CELL', lampbox('load-cell'), (12, 20, 18, 12, 'water'), lit)),
    row('B3', 'three carriers, one lamp', 'Synaptech arrives at once. Delay-cell takes about half a second a cell. A cut line never arrives.',
        g(W, 'SYNAPTECH 146', line('synaptech', (34, 8, 10, 8, LAMP)), KEY, ('lamp lights', ALL, LAMP+'*', 40)), g(W, 'DELAY-CELL 222', line('delay-cell', (34, 8, 10, 8, LAMP)), KEY, ('lamp lights', ALL, LAMP+'*', 40)), g(C, 'CUT', line('synaptech', (34, 8, 10, 8, LAMP), (18, 12, 2, 1, 'empty')), KEY, ('lamp lights', ALL, LAMP+'*', 1))),
    row('B4', 'pair-cell 223 wants both sides', 'The left note lasts about two seconds. The right pulse must land inside it.',
        g(W, 'BOTH', pairbox(True), (4, 12, 2, 1, 'spark'), ('lamp lights', ALL, LAMP+'*', 40)), g(C, 'ONE SIDE ONLY', pairbox(False), (4, 12, 2, 1, 'spark'), ('lamp lights', ALL, LAMP+'*', 1)), g(C, 'TOO LATE: 12 DELAY-CELLS', pairbox(True, 12), (4, 12, 2, 1, 'spark'), ('lamp lights', ALL, LAMP+'*', 1))),
    row('B5', 'signal in, something happens', 'Shutter lets the tank go. Glow-plug lights a flame. Auger digs its shaft and ends as a metal bit.',
        g(W, 'SHUTTER-CELL 228', line('synaptech', (24, 12, 1, 1, 'shutter-cell'), *tank, n=20), KEY, ('tank drains', (26, 0, 46, 34), 'water', 100)), g(W, 'GLOW-PLUG 227', line('synaptech', (24, 12, 1, 1, 'glow-plug'), (25, 11, 30, 3, 'wood'), n=20), KEY, ('wood lights', ALL, 'wood*', 20)), g(W, 'AUGER-HEAD 230', line('synaptech', (24, 12, 2, 1, 'auger-head'), (16, 16, 30, 18, 'packed-earth'), n=20), KEY, ('digs down', (16, 16, 30, 18), 'metal', 1))),
    row('B6', 'held back, and made stronger', 'An inhibitor-cell keeps a plug dark. Synaptech gives metal nothing; a charge-bank turns the same signal into power, four times before it needs sparks again.',
        g(C, 'INHIBITED PLUG', line('synaptech', (24, 12, 1, 1, 'glow-plug'), (24, 11, 1, 1, 'inhibitor-cell'), (25, 11, 30, 3, 'wood'), n=20), KEY, ('wood lights', ALL, 'wood*', 1)), g(W, 'CHARGE-BANK 232 TO METAL', line('synaptech', (24, 12, 1, 1, 'charge-bank'), (25, 12, 16, 1, 'metal'), (41, 12, 12, 8, 'water'), (25, 13, 16, 7, 'wall'), (41, 20, 13, 1, 'wall'), (53, 10, 1, 10, 'wall'), n=20), KEY, ('water boils', ALL, 'steam', 1)), g(C, 'SYNAPTECH TO METAL', line('synaptech', (25, 12, 16, 1, 'metal'), (41, 12, 12, 8, 'water'), (25, 13, 16, 7, 'wall'), (41, 20, 13, 1, 'wall'), (53, 10, 1, 10, 'wall'), n=21), KEY, ('water boils', ALL, 'steam', 1))),
    row('B7', 'living parts', 'Moss needs water before it moves. Ember-bloom sleeps until fire and then eats ash. A silkling needs a wall to start from.',
        g(W, 'THIRST-MOSS 216', d((34, 26, 30, 8, 'red-brick'), (9, 20, 1, 14, 'wall'), (34, 25, 1, 1, 'thirst-moss')), (10, 26, 24, 8, 'water'), ('moss spreads', ALL, 'thirst-moss', 16)), g(W, 'EMBER-BLOOM 217', d((31, 24, 20, 10, 'ash'), (28, 24, 3, 9, 'ash'), (30, 33, 1, 1, 'ember-bloom')), (24, 28, 6, 6, 'fire'), ('bloom opens', ALL, 'ember-bloom', 30)), g(W, 'SILKLING 219', d((0, 20, 16, 14, 'wall'), (56, 20, 16, 14, 'wall')), (16, 20, 1, 1, 'silkling'), ('bridge is laid', ALL, 'silk', 40))),
    Exp('C1', 'ALARM: fire > thermo-cell > synaptech > shutter > water > fire out', 'full', [b(W, 'THE ROOM IS SAVED', alarm(), FA, *SA), b(C, 'WIRE CUT', alarm(cut=3), FA, *SA), b(C, 'TANK EMPTY', alarm(tank=0), FA, *SA)], 'The first flame to reach the sense opens the tank above it.'),
    Exp('C2', 'RAIN KEY: water > moist > delay > plug > fuse > plate > sand > load > lamp', 'full', [b(W, 'NINE PARTS, ONE POUR', rainkey(), FR, *SR), b(C, 'FUSE BROKEN', rainkey(fuse=0), FR, *SR), b(C, 'STEEL UNDER THE HOPPER', rainkey(plate='steel-plate'), FR, *SR)], 'Every stage hands on something different: liquid, pulse, wait, flame, time, heat, weight, pulse, light.'),
    Exp('C3', 'TWO KEYS: pulses > pair-cell > auger > brine > reeds > water > moss', 'full', [b(W, 'BOTH KEYS', twokeys(), FK, *SK, extra=[(85, 10, 2, 1, 'spark')]), b(C, 'LEFT KEY ONLY', twokeys(), FK, *SK), b(C, 'NO REEDS: ONLY BRINE', twokeys(reed=False), FK, *SK, extra=[(85, 10, 2, 1, 'spark')])], 'Paint both ends of the line. The shaft lets brine down, the reeds clean it, and moss drinks what is left.'),
    Exp('C4', 'STILL: peat > hearthstone > steam > vent > chill-stone > rain > moist > lamp', 'full', [b(W, 'RAIN AFTER FIRE', boiler(), FB, *SB), b(C, 'VENT BRICKED UP', boiler('red-brick'), FB, *SB), b(C, 'KETTLE DRY', boiler(kettle=0), FB, *SB)], 'Steam passes the vent, meets the cold ceiling and falls as rain on the far side of the wall.'),
    Exp('C5', 'WEB: flame > silk > sand > load-cell > charge-bank > metal > powder', 'full', [b(W, 'THE WEB LETS GO', web(), FW, *SW), b(C, 'NO BANK: A SIGNAL IS NOT POWER', web(bank=0), FW, *SW), b(C, 'NOTHING ON THE WEB', web(silk=0), FW, *SW)], 'Silk holds the sand until a flame touches it. The weight becomes a signal; the bank makes the signal strong enough to light powder.'),
    ]
    return Grid('Advanced', 'ADVANCED REACTION GRID', 1088, E, ticks=2400)
def pairbox(right, delay=0):
    n = 14
    def f(c):
        fl(c); c.rect(3, 11, 3, 1, 'wall').rect(3, 12, 1, 1, 'wall').rect(3, 13, 3, 1, 'wall').rect(6, 12, 28, 1, 'synaptech').rect(34, 12, 1, 3, 'pair-cell').rect(34, 15, 1, 3, 'synaptech').rect(28, 18, 14, 8, LAMP)
        if right: c.rect(12, 5, 1, 7, 'synaptech').rect(12, 5, 40, 1, 'synaptech').rect(51, 6, 1, 7, 'synaptech').rect(35, 12, 17, 1, 'synaptech')
        if delay: c.rect(20, 5, delay, 1, 'delay-cell')
    return f
FA = (8, G-14, 10, 6, 'fire'); SA = [('fire takes hold', (8, G-8, 30, 8), 'wood*', 12), ('tank opens', (30, 47, 60, 44), 'water', 30), ('floor is saved', (8, G-6, 74, 6), 'wood', 120, 2100)]
FR = (6, 28, 12, 8, 'water'); SR = [('fuse is lit', (39, 55, 26, 4), 'slow-match*', 1), ('plate lets go', (65, 60, 26, 36), 'sand', 60), ('lamp lights', (118, G-12, 16, 12), LAMP+'*', 60)]
FK = (2, 10, 2, 1, 'spark'); SK = [('shaft is cut', (38, 37, 14, 40), 'brine', 2), ('brine is cleaned', (26, G-16, 36, 16), 'water', 60), ('moss climbs', (70, G-40, 40, 40), 'thirst-moss', 12)]
FB = (12, G-8, 2, 8, 'lava'); SB = [('peat glows', (14, G-8, 40, 8), 'peat-block*', 20), ('steam passes the vent', (14, G-49, 28, 15), 'steam', 1), ('rain gathers', (52, G-34, 16, 11), 'water', 4), ('lamp lights', (98, G-26, 18, 12), LAMP+'*', 60)]
FW = (30, 41, 28, 3, 'fire'); SW = [('sand falls', (24, 50, 40, 46), 'sand', 100), ('powder goes', (112, G-14, 20, 14), 'fire', 6)]
def armed(g, only=None):
    """the grid with its triggers painted: all of them, or one pocket's"""
    import copy
    a = g.a.copy()
    for i in g.index:
        if only and i['pocket'] != only: continue
        for x, y, w, h, m in (i['p'].gate, *i['p'].extra): a[i['y']+y:i['y']+y+h, i['x']+x:i['x']+x+w] = ID[m]
    q = copy.copy(g); q.a = a; q.bytes = a.astype('<u2').tobytes(); q.sha = hashlib.sha256(q.bytes).hexdigest(); return q
def report(g, fr):
    import grid_mech
    ok = True
    for i in g.index:
        st = grid_mech.stages(fr, i); done = [t is not None for _, t in st]; good = all(done) if i['p'].role != 'control' else not all(done)
        ok &= good; print(f"{'ok  ' if good else 'BAD '} {i['pocket']:5}{i['p'].role[0]} {i['p'].caption[:34]:34}", '; '.join(f'{n} {t if t is not None else "-"}' for n, t in st))
    return ok
if __name__ == '__main__':                               # grid_full.py standard|advanced OUT [dx dy] [KEYS]
    import sys
    a = sys.argv[1:]; g_ = dict(standard=standard, advanced=advanced)[a[0]]()
    if a[-1] == 'solo':                                  # one pocket per run, as the guide's Run button does; writes the stage ticks
        import grid_mech; grid_mech.armed = armed; fr, _ = grid_mech.solo(g_, [*range(0, g_.ticks, 12), g_.ticks], Path(a[1]), 2); ok = report(g_, fr)
        (Path(a[1])/'stages.json').write_text(json.dumps({i['pocket']: grid_mech.stages(fr, i) for i in g_.index})); sys.exit(0 if ok else 1)
    if len(a) > 4: g_ = Grid(g_.name, g_.title, 1088 if a[0] == 'advanced' else 768, [e for e in g_.exps if e.key in a[4].split(',')], ticks=g_.ticks)
    if len(a) > 3 and (int(a[2]) or int(a[3])): g_ = g_.shifted(int(a[2]), int(a[3]))
    q = armed(g_); fr, log = lab(q, [*range(0, g_.ticks, 12), g_.ticks], Path(a[1]), 4); print(g_.w, g_.h, log.split('ms_per_tick=')[1].split()[0], 'ms/tick'); sys.exit(0 if report(g_, fr) else 1)
