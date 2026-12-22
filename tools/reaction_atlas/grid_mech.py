"""Grid 4: multi-step mechanisms. The save opens paused with every trigger gate empty.
gate = (x, y, w, h, material) is painted by the user (or by the test), never by the save.
stages = ordered (name, (x, y, w, h), material, at least n cells) read from native cells."""
from lab_core import *
import copy
P = Pocket; W, C, V = 'working', 'control', 'variant'; S = (168, 112)
def gated(role, cap, draw, gate, stages=()): p = P(role, cap, draw, S); p.gate = gate; p.stages = list(stages); return p
# K1 fire > fuse > magnesium gate > water > sodium > rising fire > second fuse > thermite > lava > glass > ice
def k1(fuse_gap=0, bed='sodium', tank=34):
    def d(c):
        c.rect(0, 44, 60, 3, 'wall').rect(60, 0, 3, 42, 'wall').rect(60, 44, 3, 68, 'wall').rect(6, 42, 57, 2, 'gunpowder')
        if fuse_gap: c.rect(30, 42, fuse_gap, 2, 'empty')
        c.rect(76, 0, 3, 100, 'wall').rect(63, 40, 13, 3, 'magnesium-plate')
        if tank: c.rect(63, 40-tank, 13, tank, 'water')
        c.rect(84, 106, 26, 6, bed).rect(110, 70, 3, 42, 'wall')                 # bed stands clear of the falling water
        c.rect(110, 70, 31, 3, 'wall').rect(107, 68, 28, 2, 'gunpowder').rect(107, 70, 3, 22, 'gunpowder')   # this powder drops and heaps on the bed
        c.rect(135, 48, 3, 20, 'wall').rect(135, 70, 3, 42, 'wall').rect(162, 48, 3, 64, 'wall')
        c.rect(138, 58, 24, 8, 'thermite-brick').rect(135, 68, 3, 2, 'gunpowder').rect(138, 66, 24, 2, 'gunpowder').rect(138, 68, 24, 3, 'glass-block')
        c.rect(138, 100, 24, 12, 'ice')
    return d
S1 = [('fuse reaches the gate', (50, 34, 10, 10), 'fire', 1), ('water falls', (63, 50, 13, 48), 'water', 8), ('sodium bed lights', (79, 60, 31, 52), 'fire', 8),
      ('second fuse burns', (114, 48, 20, 22), 'fire', 1), ('thermite runs as lava', (138, 48, 24, 24), 'lava', 3), ('lava through the glass', (138, 74, 24, 38), 'lava', 4), ('ice melts', (138, 74, 24, 38), 'water', 20)]
# K2 one spark, two paths. signal > mesh > weaver plugs the drain. gunpowder > rising fire > magnesium > flood.
def k2(cut=0, soft=False, tank=18, start=29, slot=36):
    def d(c):
        c.rect(0, 0, 44, 23, 'wall').rect(0, 0, 41, 20, 'empty').rect(0, 20-tank, 41, tank, 'water').rect(0, 20, 2, 3, 'water').rect(0, 23, 7, 1, 'water').rect(0, 24, 7, 1, 'magnesium-plate')
        c.rect(7, 23, 3, 69, 'wall').rect(2, 30, 5, 62, 'wall').rect(0, 25, 7, 5, 'gunpowder').rect(0, 30, 2, 70, 'gunpowder').dot(2, 98, 'gunpowder').dot(2, 99, 'gunpowder')
        c.rect(0, 100, 101, 4, 'wall').rect(100, 95, 3, 17, 'wall').rect(slot, 100, 1, 4, 'empty')
        c.rect(3, 96, 1, 4, 'synaptech').rect(3, 99, start-11, 1, 'synaptech').rect(start-8, 99, 8, 1, 'memory-mesh').dot(start, 99, 'edge-weaver')
        if cut: c.rect(12, 99, cut, 1, 'empty')
        if soft: c.dot(start+3, 100, 'sand')
        c.rect(103, 106, 65, 6, 'sodium').rect(112, 60, 40, 6, 'phosphor-panel')
    return d
def s2(start=29, slot=36): return [('mesh latched', (start-11, 99, 11, 1), 'memory-mesh*', 1), ('drain plugged', (slot, 100, 1, 4), 'scar-tissue', 3), ('gate opens', (0, 31, 2, 60), 'water', 1), ('basin holds', (10, 97, 90, 3), 'water', 120),
      ('spills over the lip', (103, 80, 20, 32), 'water', 1), ('sodium lights', (103, 70, 65, 42), 'fire', 8), ('sign burns', (112, 40, 40, 30), 'smoke', 20)]
# K3 fire > phosphor door > nibblebytes > vine becomes nano-waste > lanternsnails > nano-feed > nano-seed > branchite
def k3(door='phosphor-panel', crew='nibblebyte', snails=8):
    def d(c):
        c.rect(0, 90, 168, 22, 'packed-earth').rect(0, 71, 32, 3, 'wall').rect(0, 62, 30, 3, 'wall')
        c.rect(30, 62, 11, 3, 'wall').rect(40, 65, 1, 6, 'wall').rect(30, 65, 2, 6, door)
        for k in range(9): c.dot(1+2*k, 70, crew)
        for x in range(56, 160, 12): c.dot(x, 89, 'branch-vine')
        for x in range(45, 166, 4): c.dot(x, 90, 'nano-seed')
        for k in range(snails): c.dot(50+14*k, 89, 'lanternsnail')
    return d
S3 = [('door burns out', (30, 65, 2, 6), 'empty', 4), ('walkers leave the cage', (32, 66, 136, 30), 'nibblebyte', 1), ('vine turned to waste', (42, 0, 126, 88), 'nano-waste', 1), ('snails make feed', (40, 0, 128, 91), 'nano-feed', 1), ('nano-seed wakes', (40, 0, 128, 91), 'branchite', 1), ('branchite tower', (40, 0, 128, 91), 'branchite', 12)]
# K4 fire > thermite > lava > boiler > steam > port > condenser > rain > sodium
def k4(cap=False, bed='sodium', kettle=20):
    def d(c):
        c.rect(0, 40, 60, 3, 'wall').rect(24, 40, 20, 3, 'empty').rect(24, 22, 20, 9, 'thermite-brick').rect(21, 22, 3, 18, 'wall').rect(44, 22, 3, 18, 'wall')
        c.rect(60, 0, 3, 112, 'wall').rect(60, 2, 3, 14, 'glass' if cap else 'empty')
        c.rect(63, 88, 105, 3, 'wall').rect(63, 82, 105, 6, bed)
        if kettle: c.rect(0, 112-kettle, 60, kettle, 'water')
    return d
S4 = [('thermite runs as lava', (24, 22, 20, 70), 'lava', 20), ('kettle boils', (0, 43, 60, 69), 'steam', 20), ('condensate through the port', (63, 0, 105, 80), 'water', 1), ('bed lights', (63, 40, 105, 48), 'fire', 8)]
def build():
    f1, f2, f3, f4 = (0, 40, 6, 4, 'fire'), (0, 95, 3, 3, 'spark'), None, (24, 31, 20, 8, 'fire')
    f3 = (32, 65, 8, 6, 'fire')
    E = [Exp('K1', 'fire > fuse > magnesium gate > water > sodium > second fuse > thermite > glass > ice', 'chain', [
        gated(W, 'FULL CHAIN', k1(), f1, S1), gated(C, 'INTERRUPTED: FUSE GAP 16', k1(16), f1, S1),
        gated(V, 'MISROUTED: SAND BED', k1(bed='sand'), f1, S1), gated(V, 'EXHAUSTED: TANK ALREADY DRY', k1(tank=0), f1, S1)], '', ['chain.k1'], 1800, 2),
        Exp('K2', 'spark > signal > weaver plugs the drain, spark > fuse > flood > overflow > sodium > phosphor', 'chain', [
        gated(W, 'FULL CHAIN', k2(), f2, s2()), gated(C, 'INTERRUPTED: CARRIER CUT', k2(cut=2), f2, s2()),
        gated(V, 'MISROUTED: SAND CELL STOPS WEAVER', k2(soft=True), f2, s2()), gated(V, 'EXHAUSTED: SHALLOW TANK', k2(tank=3), f2, s2())], '', ['chain.k2'], 1800, 2),
        Exp('K3', 'fire > phosphor door > nibblebyte > nano-waste > lanternsnail > nano-feed > nano-seed > branchite', 'chain', [
        gated(W, 'FULL CHAIN', k3(), f3, S3), gated(C, 'INTERRUPTED: WALL DOOR', k3('wall'), f3, S3),
        gated(V, 'MISROUTED: BLOOMBOINGS', k3(crew='bloomboing'), f3, S3), gated(V, 'EXHAUSTED: NO SNAILS', k3(snails=0), f3, S3)], '', ['chain.k3'], 1800, 2),
        Exp('K4', 'fire > thermite > lava > boiler > steam > port > rain > sodium', 'chain', [
        gated(W, 'FULL CHAIN', k4(), f4, S4), gated(C, 'INTERRUPTED: PORT GLAZED', k4(cap=True), f4, S4),
        gated(V, 'MISROUTED: SAND BED', k4(bed='sand'), f4, S4), gated(V, 'EXHAUSTED: DRY KETTLE', k4(kettle=0), f4, S4)], '', ['chain.k4'], 1800, 2)]
    return Grid('Mechanisms', 'REACTION ATLAS 4 MECHANISMS', 1472, E, ticks=1800)
def armed(g, only=None):
    """The same grid with gates painted (all, or one pocket's), for headless measurement."""
    a = g.a.copy()
    for i in g.index:
        if only and i['pocket'] != only: continue
        x, y, w, h, m = i['p'].gate; a[i['y']+y:i['y']+y+h, i['x']+x:i['x']+x+w] = ID[m]
    q = copy.copy(g); q.a = a; q.bytes = a.astype('<u2').tobytes(); q.sha = hashlib.sha256(q.bytes).hexdigest(); return q
def stages(fr, i):
    out = []
    for name, (x, y, w, h), m, n, *late in i['p'].stages:
        def hit(f):
            q = f[i['y']+y:i['y']+y+h, i['x']+x:i['x']+x+w]; k = q[..., 0] == (0 if m == 'empty' else ID[m.rstrip('*')])
            return int((k & (q[..., 1] > 0)).sum() if m.endswith('*') else k.sum())      # * counts lit cells only
        t = [t for t, f in fr if t >= max(1, *late, 1) and hit(f) >= n]
        out.append((name, t[0] if t else None))
    return out
def solo(g, ticks, out, workers=2):
    """Trigger one pocket per run, as a user does, and join the pockets into one set of frames.
    Wave Flow Water shares its scheduling across the whole World, so triggering all gates together
    changes the exact course of a wet chain although no material crosses a shell."""
    from concurrent.futures import ThreadPoolExecutor
    run = lambda i: (lambda q: (*lab(q, ticks, Path(out)/i['pocket'], workers), ENERGY[q.sha]))(armed(g, i['pocket']))
    with ThreadPoolExecutor(4 if workers < 3 else 2) as ex: got = list(ex.map(run, g.index))
    fr = [(t, f.copy()) for t, f in got[0][0]]; en = []
    for i, (part, _, e) in zip(g.index, got):
        s = np.s_[i['y']-T:i['y']+i['h']+T, i['x']-T:i['x']+i['w']+T]
        for (_, a), (_, b) in zip(fr, part): a[s] = b[s]
        en.append(e[(e[:, 0] >= i['x']) & (e[:, 0] < i['x']+i['w']) & (e[:, 1] >= i['y']) & (e[:, 1] < i['y']+i['h'])])
    ENERGY[armed(g).sha] = np.concatenate(en); return fr, got[0][1]
