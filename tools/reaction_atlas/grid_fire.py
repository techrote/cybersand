"""Fire bench: does fuel catch, carry fire past the flames that lit it, get used up, and stop where it should?
Pocket extras: fuel = materials counted as fuel; edits = [(tick, x, y, w, h, material)] applied while running."""
from lab_core import *
W, C, V = 'working', 'control', 'variant'; B = (72, 40)
def pk(role, cap, draw, fuel=('wood',), size=B, edits=()):
    p = Pocket(role, cap, draw, size); p.fuel = tuple(fuel); p.edits = list(edits); return p
def beam(m='wood', cut=0, plug=None, th=4, at=40, src='fire', x0=4, w=64):
    """beam lit from below at its left end; a cut or a plug sits past the flames"""
    def d(c):
        c.rect(x0, 20, w, th, m)
        if cut: c.rect(at, 20, cut, th, plug or 'empty')
        if src: c.rect(x0, 20+th, 8, 12, src)
        c.rect(x0+8, 20+th, 1, 12, 'wall')                 # flames stay under the end they light
    return d
def bed(m, src='fire', sep=0, n=12):
    def d(c):
        c.rect(12, 12, 48, 2, m)
        if sep: c.rect(0, 14, c.w, 2, 'wall')
        c.rect(12, 14+2*bool(sep), 48, n, src)
    return d
def side(m): return lambda c: c.rect(24, 8, 4, 32, m).rect(12, 28, 12, 12, 'fire').rect(11, 27, 1, 13, 'wall')
def block(m): return lambda c: c.rect(18, 8, 36, 24, m).rect(28, 32, 16, 8, 'fire')
def lava(m): return lambda c: c.rect(8, 28, 56, 4, m).rect(0, 32, 72, 6, 'lava').rect(0, 38, 72, 2, 'wall')
def frame(m):
    def d(c):                                              # a two-storey hut: posts, floors, a stair and a loose store of planks
        c.rect(0, 38, 72, 2, 'packed-earth')
        for x in (12, 34, 58): c.rect(x, 8, 2, 30, m)
        for y in (8, 23): c.rect(12, y, 48, 2, m)
        for k in range(12): c.rect(38+k, 37-k, 3, 1, m)
        c.rect(16, 34, 10, 4, 'fire')
    return d
def coalbed(src): return lambda c: c.rect(4, 32, 64, 8, 'coal').rect(4, 22, 10, 10, src) and None
END = (4, 24, 8, 12)
def build():
    E = [
    Exp('Q01', 'ways to light wood 7', 'fire', [
        pk(W, 'LIT AT ONE END', beam()), pk(C, 'SMOKE INSTEAD', beam(src='smoke')), pk(C, 'WALL BETWEEN', bed('wood', sep=1)),
        pk(V, 'FLAME BED', bed('wood')), pk(V, 'LIT FROM THE SIDE', side('wood')), pk(V, 'SOLID BLOCK', block('wood')), pk(V, 'HUT', frame('wood'))], ''),
    Exp('Q02', 'how long the flame touches', 'fire', [
        pk(W, 'GONE AT 30', beam(), edits=[(30, *END, 'empty')]), pk(V, 'GONE AT 120', beam(), edits=[(120, *END, 'empty')]),
        pk(V, 'RENEWED FOR 600', beam(), edits=[(t, *END, 'fire') for t in range(120, 601, 120)]),
        pk(V, 'ONE SPARK', lambda c: c.rect(4, 20, 64, 4, 'wood').dot(8, 24, 'spark')),
        pk(C, 'RED-BRICK', beam('red-brick'), ('red-brick',))], ''),
    Exp('Q03', 'gaps and firebreaks in the beam', 'fire', [pk(V, f'GAP {n}', beam(cut=n)) for n in (1, 2, 4, 8, 16)]
        +[pk(V, 'BRICK 2', beam(cut=2, plug='red-brick')), pk(V, 'BRICK 6', beam(cut=6, plug='red-brick'))], ''),
    Exp('Q04', 'putting it out', 'fire', [
        pk(W, 'WET MIDDLE', lambda c: (beam()(c), c.rect(36, 14, 12, 6, 'water').rect(34, 12, 2, 8, 'wall').rect(48, 12, 2, 8, 'wall'))),
        pk(V, 'WATER POURED AT 400', beam(), edits=[(400, 4, 4, 64, 8, 'water')]), pk(V, 'BRINE POURED AT 400', beam(), edits=[(400, 4, 4, 64, 8, 'brine')]),
        pk(V, 'FEW DROPS AT 400', beam(), edits=[(400, 10+12*k, 8, 2, 2, 'water') for k in range(5)])], ''),
    Exp('Q05', 'the same end-lit beam in other fuels', 'fire', [pk(V, tag(m), beam(m), (m,)) for m in
        ('cardboard', 'thatch', 'oak-timber', 'oak-log', 'charred-timber', 'cork', 'moss-wall', 'tar-block', 'cured-resin', 'magnesium-plate', 'phosphor-panel', 'wax-block')], '', columns=6),
    Exp('Q06', 'lava 8 under fuel', 'fire', [pk(V if m != 'red-brick' else C, tag(m), lava(m), (m,)) for m in ('wood', 'cardboard', 'oak-log', 'tar-block', 'coal', 'red-brick')], ''),
    Exp('Q07', 'coal 27', 'fire', [pk(W, 'LIT AT ONE END', coalbed('fire'), ('coal',)), pk(C, 'SMOKE', coalbed('smoke'), ('coal',)),
        pk(V, 'SOLID TAR BLOCK', block('tar-block'), ('tar-block',)), pk(V, 'CARDBOARD HUT', frame('cardboard'), ('cardboard',)), pk(V, 'OAK-LOG HUT', frame('oak-log'), ('oak-log',))], ''),
    ]
    return Grid('Fire', 'FIRE BENCH', 1408, E, ticks=2400)
