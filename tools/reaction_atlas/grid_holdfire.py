"""Fire holdouts: arrangements that no tuning run has seen. Thickness, direction, scale, interrupted supply, repeats and crowding."""
from lab_core import *
from grid_fire import pk, W, C, V
S = (72, 56)
def up(m, th=2, top=False):                                    # a post lit at its foot, or at its head
    return lambda c: (c.rect(34, 6, th, 44, m), c.rect(28, 2 if top else 46, 6, 6, 'fire').rect(27, 2 if top else 44, 1, 8, 'wall'), c.rect(27, 0, 14, 1, 'wall') if top == 2 else None)
def slope(m, down=False):
    def d(c):
        for k in range(44): c.rect(12+k, 48-k, 3, 2, m)
        c.rect(6, 44, 6, 8, 'fire') if not down else c.rect(56, 2, 8, 5, 'fire')
    return d
def bar(m, th, w=64, x=4, y=24): return lambda c: c.rect(x, y, w, th, m).rect(x, y+th, 6, 8, 'fire').rect(x+6, y+th, 1, 8, 'wall')
def ceiling(m): return lambda c: c.rect(0, 0, 72, 4, m).rect(0, 4, 8, 8, 'fire').rect(8, 4, 1, 8, 'wall')
def slats(m, n): return lambda c: [c.rect(10+6*k, 14, 2, 30, m) for k in range(n)]+[c.rect(8, 44, 40, 2, m), c.rect(8, 46, 8, 6, 'fire')]
def shelves(m): return lambda c: [c.rect(6+(k % 2)*20, 10+10*k, 40, 2, m) for k in range(4)]+[c.rect(6, 48, 40, 2, m), c.rect(6, 42, 6, 6, 'fire')]
def tee(c): c.rect(4, 28, 64, 3, 'wood').rect(34, 4, 3, 24, 'wood').rect(34, 31, 3, 22, 'wood').rect(4, 31, 6, 8, 'fire')
def mixed(c):
    """one room, one flame, four claims on it: timber, a coal bin, a wet corner and a plastic panel"""
    c.rect(0, 52, 72, 4, 'red-brick').rect(4, 12, 64, 2, 'oak-timber').rect(6, 14, 2, 38, 'wood').rect(64, 14, 2, 38, 'wood').rect(30, 40, 16, 12, 'coal').rect(48, 14, 2, 26, 'acrylic-sheet')
    c.rect(8, 44, 6, 8, 'fire').rect(52, 46, 12, 6, 'water').rect(50, 44, 2, 8, 'red-brick').rect(14, 50, 16, 2, 'cardboard')
FED = (4, 28, 6, 8)
def build():
    E = [
    Exp('U01', 'thickness of a wood 7 beam', 'fire', [pk(V, f'{n} THICK', bar('wood', n), size=S) for n in (1, 2, 3, 8, 16)], ''),
    Exp('U02', 'which way a wood 7 post burns', 'fire', [pk(V, 'UP', up('wood'), size=S), pk(V, 'DOWN, OPEN AIR', up('wood', top=True), size=S), pk(V, 'DOWN, UNDER A CAP', up('wood', top=2), size=S), pk(V, 'UP A SLOPE', slope('wood'), size=S), pk(V, 'DOWN A SLOPE', slope('wood', True), size=S), pk(V, 'ALONG A CEILING', ceiling('wood'), size=S)], ''),
    Exp('U03', 'the same posts one cell wide', 'fire', [pk(V, tag(m)+(' DOWN' if t else ''), up(m, 1, t), (m,), S) for m in ('wood', 'oak-timber', 'bamboo', 'cardboard') for t in (0, 1)], '', columns=4),
    Exp('U04', 'open frames', 'fire', [pk(V, 'SLATS', slats('wood', 6), size=S), pk(V, 'SHELVES 8 APART', shelves('wood'), size=S), pk(V, 'A CROSS', tee, size=S)], ''),
    Exp('U05', 'supply interrupted and repeated', 'fire', [pk(V, 'FLAME GONE AT 12', bar('wood', 4), size=S, edits=[(12, *FED, 'empty')]), pk(V, 'WET FROM BELOW AT 200, FLAME AT 600', bar('wood', 4), size=S, edits=[(200, *FED, 'water'), (600, *FED, 'fire')]),
        pk(V, 'DOUSED, THEN 3 TRIGGERS', bar('wood', 4), size=S, edits=[(300, 4, 12, 64, 6, 'water'), (700, *FED, 'fire'), (1000, *FED, 'fire'), (1300, *FED, 'fire')]), pk(V, 'CUT AT 200', bar('wood', 4), size=S, edits=[(200, 40, 20, 12, 12, 'empty')])], ''),
    Exp('U06', 'other timber on end', 'fire', [pk(V, tag(m), up(m), (m,), S) for m in ('pine-planks', 'birch-log', 'oak-log', 'plywood', 'driftwood', 'cedar-shingles', 'wicker', 'paper-screen')], '', columns=4),
    Exp('U07', 'one room, four claims on one flame', 'fire', [pk(V, 'MIXED ROOM: TIMBER', mixed, ('oak-timber', 'wood'), S), pk(V, 'MIXED ROOM: COAL', mixed, ('coal',), S), pk(V, 'MIXED ROOM: ACRYLIC', mixed, ('acrylic-sheet',), S)], ''),
    ]
    return Grid('Holdfire', 'FIRE HOLDOUTS', 1408, E, ticks=2400)
