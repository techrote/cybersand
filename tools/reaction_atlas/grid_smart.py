"""Grid 3: smart matter. The working circuit first, then one dependency removed, cut or swapped at a time."""
from lab_core import *
P = Pocket; W, C, V = 'working', 'control', 'variant'; S = (72, 40); Y = 24
def line(src=None, wire='synaptech', out='memory-mesh', cut=None, n=40, extra=None):
    """source at x=9, carrier x=10.., receiver block at the end; all on a glass sill"""
    def d(c):
        c.rect(0, Y+1, c.w, 4, 'glass')
        if src: c.dot(9, Y, src) if src != 'spark' else c.rect(8, Y, 2, 1, 'spark')
        if wire: c.rect(10, Y, n, 1, wire)
        if cut: c.rect(28, Y, cut, 1, 'empty')
        if out: c.rect(10+n, Y, 6, 1, out)
        if extra: extra(c)
    return d
def pair(a, b, n=1, bx=None, extra=None):
    def d(c):
        c.rect(0, Y+1, c.w, 4, 'glass')
        if a: c.dot(30, Y, a)
        if b: c.rect(31, Y, n, 1, b)
        if extra: extra(c)
    return d
def weaver(floor='steel-plate', gate=False, src=None, feed=0, air=False, inh=False):
    def d(c):
        c.rect(0, 34, c.w, 6, floor)
        x = 10
        c.dot(x, 20 if air else 33, 'edge-weaver')
        if gate: c.rect(2, 33, 8, 1, 'memory-mesh')
        if src: c.dot(1, 33, src)
        if feed: c.rect(12, 34, 58, 1, 'nano-feed')
        if inh: c.dot(9, 32, 'inhibitor-cell')
    return d
def crack(gel, wd, feed=8, wallm='steel-plate', depth=16):
    def d(c):
        c.rect(0, 40-depth-2, c.w, depth+2, wallm)
        for k in range(5):
            x = 6+13*k; y = 40-depth-2
            c.rect(x, y, wd, depth, 'empty').rect(x, y+2, wd, depth-2, gel)
            for j in range(feed):                      # feed grains tucked into side niches beside the gel
                c.dot(x-1, y+3+j*2, 'nano-feed') if j % 2 == 0 else c.dot(x+wd, y+3+j*2, 'nano-feed')
    return d
def pipe(n, feed=True, cut=False, inh=False, end='branchite'):
    """vein along the sill; the receiver is a branchite kept capped until it is spent"""
    def d(c):
        c.rect(0, Y+1, c.w, 4, 'glass')
        if feed: c.rect(6, Y-3, 2, 4, 'nano-feed')
        c.rect(8, Y, n, 1, 'nutrient-vein')
        if cut: c.rect(20, Y, 2, 1, 'empty')
        if inh: c.dot(20, Y-1, 'inhibitor-cell')
        c.dot(8+n, Y, end)
    return d
def goo(food, extra=None):
    def d(c):
        c.rect(0, 28, c.w, 12, food).rect(34, 27, 3, 1, 'grey-goo')
        if extra: extra(c)
    return d
def build():
    inh = lambda x, y=Y-1: (lambda c: c.dot(x, y, 'inhibitor-cell'))
    E = [
    Exp('M01', 'source pulse-cell 147 > carrier synaptech 146 > receiver memory-mesh 165', 'signal', [
        P(W, 'ALL THREE', line('pulse-cell'), S), P(C, 'NO SOURCE', line(None), S), P(V, 'CARRIER CUT', line('pulse-cell', cut=2), S),
        P(V, 'CARRIER SWAPPED FOR COPPER 53', line('pulse-cell', 'copper'), S), P(V, 'INHIBITOR-CELL 148 MIDWAY', line('pulse-cell', extra=inh(30)), S)], '', ['exotic.synaptech', 'exotic.pulse-cell', 'living.memory-mesh', 'exotic.inhibitor-cell'], 900, goal=('memory-mesh*', 6)),
    Exp('M02', 'which sources start synaptech 146', 'signal', [
        P(W, 'SPARK 34', line('spark'), S), P(C, 'FIRE 6', line(None, extra=lambda c: c.rect(4, Y-2, 6, 3, 'fire')), S),
        P(V, 'CHARGED METAL 28', line(None, extra=lambda c: c.rect(6, Y, 4, 1, 'metal').rect(3, Y, 3, 1, 'spark')), S),
        P(V, 'CHARGED GRANULES 138', line(None, extra=lambda c: c.rect(6, Y, 4, 1, 'conductive-granules').rect(3, Y, 3, 1, 'spark')), S), P(V, 'UNCHARGED METAL 28', line('metal'), S)], '', ['exotic.conductive-granules', 'exotic.synaptech'], 600, goal=('memory-mesh*', 6)),
    Exp('M03', 'which receivers synaptech 146 can drive', 'signal', [
        P(W, 'MEMORY-MESH 165', line('pulse-cell'), S), P(C, 'GUNPOWDER 26', line('pulse-cell', out='gunpowder'), S),
        P(V, 'GRANULES 138 THEN MESH', line('pulse-cell', n=30, out=None, extra=lambda c: c.rect(40, Y, 5, 1, 'conductive-granules').rect(45, Y, 6, 1, 'memory-mesh')), S),
        P(V, 'METAL 28 THEN MESH', line('pulse-cell', n=30, out=None, extra=lambda c: c.rect(40, Y, 5, 1, 'metal').rect(45, Y, 6, 1, 'memory-mesh')), S), P(V, 'NANO-SEED 141', line('pulse-cell', out='nano-seed'), S)], '', ['exotic.synaptech'], 900, goal=('memory-mesh*', 6)),
    Exp('M04', 'pulse-cell 147 burns 24 units of fuel', 'signal', [
        P(W, 'FED BY NANO-FEED 139', line('pulse-cell', extra=lambda c: c.rect(6, Y-1, 4, 1, 'nano-feed').rect(6, Y, 3, 1, 'nano-feed')), S), P(C, 'INHIBITED', line('pulse-cell', extra=inh(8, Y)), S),
        P(V, 'NOT FED', line('pulse-cell'), S), P(V, 'ONE FEED CELL', line('pulse-cell', extra=lambda c: c.dot(8, Y, 'nano-feed')), S)], '', ['exotic.pulse-cell'], 3000, goal=('memory-mesh*', 6)),
    Exp('M05', 'memory-mesh 165 latches once', 'signal', [
        P(W, 'SPARK, 40 MESH', line('spark', 'memory-mesh', None), S), P(C, 'NO SPARK', line(None, 'memory-mesh', None), S), P(V, 'GAP OF 2', line('spark', 'memory-mesh', None, cut=2), S),
        P(V, 'INHIBITOR ERASES', line('spark', 'memory-mesh', None, extra=inh(30)), S), P(V, 'FANS OUT', line('spark', 'memory-mesh', None, extra=lambda c: c.rect(20, 10, 1, 14, 'memory-mesh').rect(34, 6, 1, 18, 'memory-mesh').rect(34, 6, 16, 1, 'memory-mesh')), S)], '', ['living.memory-mesh'], 600, goal=('memory-mesh*', 40)),
    Exp('M06', 'edge-weaver 164 paves a hard edge with scar-tissue 145', 'builder', [
        P(W, 'STEEL-PLATE 62', weaver(), S), P(C, 'IN MID AIR', weaver(air=True), S), P(V, 'ON SAND 2', weaver('sand'), S),
        P(V, 'INHIBITED', weaver(inh=True), S), P(V, 'ONE SAND CELL IN FLOOR', lambda c: (weaver()(c), c.dot(40, 34, 'sand')), S)], '', ['living.edge-weaver'], 1600, goal=('scar-tissue', 90)),
    Exp('M07', 'mesh 165 holds the weaver 164 until a pulse arrives', 'builder', [
        P(W, 'PULSE-CELL 147', weaver(gate=True, src='pulse-cell'), S), P(C, 'NO PULSE', weaver(gate=True), S),
        P(V, 'SPARK 34', weaver(gate=True, src='spark'), S), P(V, 'NO MESH AT ALL', weaver(), S)], '', ['living.memory-mesh', 'living.edge-weaver'], 1200, goal=('scar-tissue', 90)),
    Exp('M08', 'nano-seed 141 + nano-feed 139 > branchite 143', 'builder', [
        P(W, 'SEED + 1 FEED', pair('nano-seed', 'nano-feed'), S), P(C, 'SEED ALONE', pair('nano-seed', None), S), P(V, 'FEED 1 CELL AWAY', pair('nano-seed', None, extra=lambda c: c.dot(32, Y, 'nano-feed')), S),
        P(V, 'INHIBITOR-CELL 148', pair('nano-seed', 'nano-feed', extra=inh(29, Y)), S), P(V, 'SHELF OF FEED ABOVE', pair('nano-seed', 'nano-feed', extra=lambda c: c.rect(16, 9, 40, 1, 'nano-feed').rect(16, 10, 40, 1, 'glass-block') and [c.rect(16+3*i, 10, 1, 1, 'nano-feed') for i in range(13)]), S)], '', ['exotic.nano-seed', 'exotic.branchite'], 900, goal=('branchite', 40)),
    Exp('M09', 'morph-gel 142 sets only with feed and two hard anchors', 'builder', [
        P(W, '1 WIDE CRACK, FED', crack('morph-gel', 1), S), P(C, 'NOT FED', crack('morph-gel', 1, 0), S), P(V, '3 WIDE CRACK, FED', crack('morph-gel', 3), S),
        P(V, 'OPEN PUDDLE ON SAND', lambda c: c.rect(0, 30, 72, 10, 'sand').rect(20, 28, 30, 2, 'morph-gel').rect(24, 27, 4, 1, 'nano-feed'), S)], '', ['exotic.morph-gel'], 1400, goal=('branchite', 40)),
    Exp('M10', 'repair-gel 144 bridges a crack with scar-tissue 145', 'builder', [
        P(W, '1 WIDE CRACK, FED', crack('repair-gel', 1), S), P(C, 'NOT FED', crack('repair-gel', 1, 0), S), P(V, '3 WIDE CRACK, FED', crack('repair-gel', 3), S), P(V, '2 FEED PER CRACK', crack('repair-gel', 1, 2), S)], '', ['exotic.repair-gel'], 1200, goal=('scar-tissue', 35)),
    Exp('M11', 'feed 139 > nutrient-vein 166 > spent branchite 143', 'supply', [
        P(W, 'FED VEIN', pipe(40), S), P(C, 'NO FEED', pipe(40, False), S), P(V, 'VEIN CUT', pipe(40, cut=True), S), P(V, 'INHIBITOR-CELL 148', pipe(40, inh=True), S),
        P(V, '108 CELL VEIN', lambda c: (c.rect(6, 8, 2, 3, 'nano-feed'), c.rect(8, 10, 50, 1, 'nutrient-vein').rect(57, 11, 1, 8, 'nutrient-vein').rect(8, 18, 49, 1, 'nutrient-vein').rect(0, 19, 72, 4, 'glass').rect(0, 11, 56, 3, 'glass').dot(7, 18, 'branchite')), S)], '', ['living.nutrient-vein'], 1600, goal=('branchite', 60)),
    Exp('M12', 'grey-goo 149 eats feedstock until its energy is gone', 'consumer', [
        P(W, 'ON WOOD 7', goo('wood'), S), P(C, 'ON RED-BRICK 43', goo('red-brick'), S), P(V, 'INHIBITOR ROW', goo('wood', lambda c: c.rect(30, 26, 12, 1, 'inhibitor-cell')), S),
        P(V, 'GLASS BREAK', goo('wood', lambda c: c.rect(30, 28, 1, 12, 'glass').rect(40, 28, 1, 12, 'glass')), S), P(V, 'ACID 12 POURED ON', goo('wood', lambda c: c.rect(28, 20, 16, 3, 'acid')), S)], '', ['exotic.grey-goo'], 900),
    Exp('M13', 'conductive-granules 138 close a gap when they fall', 'signal', [
        P(W, 'GRANULES 138', line('pulse-cell', cut=4, extra=lambda c: c.rect(28, 6, 4, 6, 'conductive-granules')), S), P(C, 'SAND 2', line('pulse-cell', cut=4, extra=lambda c: c.rect(28, 6, 4, 6, 'sand')), S),
        P(V, 'TOO FEW GRAINS', line('pulse-cell', cut=4, extra=lambda c: c.rect(28, 6, 2, 1, 'conductive-granules')), S), P(V, '16 CELL GAP FILLED', line('pulse-cell', cut=16, extra=lambda c: c.rect(28, 6, 16, 4, 'conductive-granules')), S)], '', ['exotic.conductive-granules'], 900, goal=('memory-mesh*', 6)),
    ]
    return Grid('Smart', 'REACTION ATLAS 3 SMART MATTER', 1280, E, ticks=2600)
