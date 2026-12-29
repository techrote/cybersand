"""Reaction holdouts: everything except fire, in directions, sizes and orders that no tuning run has seen."""
from lab_core import *
from grid_react import rk, score, W, C, V                      # noqa: F401
S = (72, 56)
def over(top, m, hole=0): return lambda c: (c.rect(10, 6, 2, 34, 'wall').rect(60, 6, 2, 34, 'wall').rect(12, 22, 48, 3, m).rect(12, 8, 48, 14, top), c.rect(34, 22, hole, 3, 'empty') if hole else None)
def under(liq, m): return lambda c: c.rect(10, 20, 2, 34, 'wall').rect(60, 20, 2, 34, 'wall').rect(10, 52, 52, 2, 'wall').rect(12, 30, 48, 22, liq).rect(12, 26, 48, 4, m)
def wallp(liq, m, th): return lambda c: c.rect(0, 50, 72, 6, 'wall').rect(30, 14, th, 36, m).rect(0, 20, 30, 30, liq)
def trick(m): return lambda c: c.rect(0, 50, 72, 6, 'wall').rect(30, 30, 12, 20, m).rect(34, 4, 2, 6, 'water')
def pour(m, n): return dict(edits=[(120*k, 34, 4, 3, 5, m) for k in range(1, n)])
SOFT = ('chalk-block', 'adobe-brick', 'raw-clay', 'gypsum-board', 'rammed-earth', 'rock-salt-block', 'quicklime-block', 'sugar-glass')
def mixture(c):
    """acid, water and lava reach one trough that holds chalk, clay and metal"""
    c.rect(0, 50, 72, 6, 'wall').rect(0, 20, 2, 30, 'wall').rect(70, 20, 2, 30, 'wall').rect(6, 42, 16, 8, 'chalk-block').rect(28, 42, 16, 8, 'raw-clay').rect(50, 42, 16, 8, 'metal')
    c.rect(8, 10, 12, 8, 'acid').rect(30, 10, 12, 8, 'water').rect(52, 10, 12, 8, 'lava')
def build():
    E = [
    Exp('V01', 'water 3 standing on a floor 3 thick', 'wet', [rk(V, tag(m), over('water', m), ('water', 0, 30, 72, 26), 60, S) for m in SOFT], '', columns=8),
    Exp('V02', 'water 3 under a ceiling 4 thick', 'wet', [rk(V, tag(m), under('water', m), '-'+m, 40, S) for m in SOFT], '', columns=8),
    Exp('V03', 'walls 1, 6 and 12 thick', 'wet', [rk(V, f'{m.split("-")[0]} {n}', wallp('water', m, n), ('water', 30+n, 0, 42-n, 56), 40, S) for m in ('adobe-brick', 'chalk-block', 'rammed-earth') for n in (1, 6, 12)], '', columns=9),
    Exp('V04', 'small repeated pours', 'wet', [rk(V, tag(m), trick(m), '-'+m, 60, S, **pour('water', 12)) for m in ('adobe-brick', 'chalk-block', 'raw-clay', 'rock-salt-block')], ''),
    Exp('V05', 'acid 12 and brine 24 in thin and thick contact', 'wet', [rk(V, 'ACID ON METAL WALL 4', wallp('acid', 'metal', 4), '-metal', 100, S), rk(V, 'ACID ON MARBLE WALL 4', wallp('acid', 'marble', 4), '-marble', 100, S), rk(V, 'ACID CEILING', under('acid', 'metal'), '-metal', 60, S), rk(V, 'BRINE ON IRON WALL 4', wallp('brine', 'bare-iron', 4), 'rusted-steel', 30, S)], ''),
    Exp('V06', 'freezing and melting', 'heat', [rk(V, 'ICE FROM ONE CELL', lambda c: (over('water', 'glass')(c), c.dot(36, 21, 'ice')), 'ice', 400, S), rk(V, 'ICE CEILING OVER FIRE', lambda c: c.rect(0, 0, 72, 6, 'ice').rect(20, 44, 32, 8, 'fire').rect(0, 52, 72, 4, 'wall'), '-ice', 100, S), rk(V, 'STEAM COOLS UNDER A LID', lambda c: c.rect(0, 0, 72, 4, 'wall').rect(0, 52, 72, 4, 'wall').rect(10, 30, 52, 10, 'steam'), 'water', 100, S)], ''),
    Exp('V07', 'curing', 'heat', [rk(V, 'CEMENT 4 DEEP', lambda c: c.rect(0, 50, 72, 6, 'wall').rect(4, 46, 64, 4, 'cement'), 'concrete', 200, S), rk(V, 'CEMENT 20 DEEP', lambda c: c.rect(0, 50, 72, 6, 'wall').rect(4, 20, 2, 30, 'wall').rect(66, 20, 2, 30, 'wall').rect(6, 30, 60, 20, 'cement'), 'concrete', 1000, S), rk(V, 'CEMENT UNDER WATER', lambda c: c.rect(0, 50, 72, 6, 'wall').rect(4, 20, 2, 30, 'wall').rect(66, 20, 2, 30, 'wall').rect(6, 42, 60, 8, 'cement').rect(6, 30, 60, 12, 'water'), 'concrete', 400, S), rk(V, 'RESIN 8 DEEP', lambda c: c.rect(0, 50, 72, 6, 'wall').rect(4, 40, 2, 10, 'wall').rect(66, 40, 2, 10, 'wall').rect(6, 42, 60, 8, 'resin'), 'cured-resin', 400, S)], ''),
    Exp('V08', 'three reagents, one trough', 'wet', [rk(V, 'CHALK', mixture, '-chalk-block', 60, S), rk(V, 'CLAY', mixture, '-raw-clay', 20, S), rk(V, 'METAL', mixture, '-metal', 20, S), rk(V, 'WATER LEFT', mixture, 'water', 60, S)], ''),
    Exp('V09', 'metal 28 in other directions', 'power', [rk(V, 'UP 24', lambda c: c.rect(36, 20, 1, 24, 'metal').rect(35, 44, 3, 1, 'spark').rect(34, 45, 5, 1, 'wall').rect(28, 10, 18, 9, 'water').rect(27, 8, 1, 12, 'wall').rect(46, 8, 1, 12, 'wall').rect(28, 19, 8, 1, 'wall').rect(37, 19, 9, 1, 'wall').dot(36, 19, 'metal'), 'steam', 1, S), rk(V, 'STAIR 24', lambda c: ([c.dot(26+k, 40-k//2, 'metal') for k in range(24)], c.rect(24, 40, 2, 1, 'spark').rect(50, 24, 10, 6, 'gunpowder').rect(50, 30, 12, 1, 'wall')), '-gunpowder', 20, S), rk(V, 'SPARKED 5 TIMES', lambda c: c.rect(6, 30, 24, 1, 'metal').rect(30, 30, 12, 8, 'water').rect(6, 31, 24, 8, 'wall').rect(30, 38, 13, 1, 'wall').rect(42, 26, 1, 12, 'wall'), 'steam', 6, S, edits=[(200*k, 4, 30, 2, 1, 'spark') for k in range(1, 6)])], ''),
    Exp('V10', 'plants with supply cut and returned', 'life', [rk(V, 'KELP DRAINED AT 60, WET AT 900', lambda c: c.rect(0, 50, 72, 6, 'sand').rect(30, 44, 20, 6, 'water').rect(29, 40, 1, 10, 'glass').rect(50, 40, 1, 10, 'glass').rect(29, 40, 1, 3, 'empty').dot(29, 43, 'tide-kelp').rect(29, 44, 1, 6, 'glass'), 'tide-kelp', 40, S, edits=[(60, 30, 40, 20, 10, 'empty'), (900, 30, 42, 20, 8, 'water')]), rk(V, 'VINE CUT AT 200', lambda c: c.rect(0, 50, 72, 6, 'packed-earth').dot(36, 49, 'branch-vine'), 'branch-vine', 60, S, edits=[(200, 20, 34, 32, 4, 'empty')]), rk(V, 'SEED ON SAND', lambda c: c.rect(0, 50, 72, 6, 'sand').rect(20, 40, 6, 2, 'seed'), 'plant', 40, S), rk(V, 'FUNGUS ON WOOD', lambda c: c.rect(10, 30, 50, 8, 'wood').dot(36, 29, 'fungus'), 'fungus', 20, S)], ''),
    ]
    return Grid('Hold', 'REACTION HOLDOUTS', 1408, E, ticks=2400)
