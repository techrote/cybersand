"""Real stock on Play for every room the machine does not use. Each pocket is a pair, or a chain, that does something hard when it is broken
into, and is inert until then: nothing here touches the line, the water's path or the bearing walls. Newest materials (IDs 254 to 328) first."""
from spine import *
GLASS, LAM, ENAMEL, LINED = 'retained-glass', 'blast-laminate', 'enamel-steel', 'glazed-lining'

def vat(p, x, f, w, h, what, shell=ENAMEL, t=3, window=GLASS, lid=None):
    """a closed vessel standing on floor row f, with a window in its face to break. Its lid is part of the shell"""
    p.rect(x, f-h, w, h, shell).rect(x+t, f-h+t, w-2*t, h-2*t, what)
    if window: k = max(6, h//3); p.rect(x+w-t, f-h+t+3, t, k, window).rect(x, f-h+t+3, t, k, window)
    if lid: p.rect(x+t, f-h, w-2*t, t, lid)
    return p
def pair(p, x, f, w, h, top, low, part='drop-glass', shell=ENAMEL, **o):
    """one thing over another with a sheet between them: break the sheet and they meet"""
    vat(p, x, f, w, h, low, shell, **o); p.rect(x+3, f-h+3, w-6, (h-6)//2-1, top).rect(x+3, f-h+3+(h-6)//2-1, w-6, 2, part); return p
def charge(p, x, f, w, h, wet='water', window=GLASS, shell='mesh-concrete'):
    """the violent one. Powder over sodium over a glass sheet over a little water, on a thermite sole. Break the sheet or the film: the sodium
    drops in and lights the powder above it, enough at once to go off like a blast in Breakable and open whatever stands beside it"""
    vat(p, x, f, w, h, 'gunpowder', shell, window=None); a, b, c = x+3, f-3, w-6; p.rect(a, b-6, c, 6, 'thermite-brick').rect(a, b-14, c, 8, wet).rect(a, b-16, c, 2, 'drop-glass').rect(a, b-23, c, 7, 'sodium').rect(a, f-h+3, c, max(3, h-3-23-6-3), 'cladding-core')
    p.rect(x, b-26, 3, 20, window).rect(x+w-3, b-26, 3, 20, window); return p
def stack(p, x, f, w, rows):
    """slabs of stock laid flat, bottom first: (material, height)"""
    for m, h in rows: f -= h; p.rect(x, f, w, h, m)
    return p

def tower(p):
    pair(p, 152, 226, 26, 34, 'water', 'sodium', GLASS, GLASS, window=None); stack(p, 124, 226, 22, [('mesh-concrete', 8), ('jacket-cable', 6), ('cladding-core', 10), ('cladding-panel', 4)]); vat(p, 290, 226, 28, 36, 'oil', window=LAM); stack(p, 258, 226, 24, [('bitumen-roll', 8), ('cast-wax', 8)])
    pair(p, 124, 320, 26, 40, 'acid', 'soda-ash', LINED, LINED, window='chemical-glass'); stack(p, 156, 320, 22, [('copper-laminate', 8), ('bare-mesh', 6), ('copper-laminate', 8)])
    pair(p, 252, 320, 30, 48, 'brine', 'quicklime-block'); stack(p, 290, 320, 24, [('brine-seal', 8), ('salt-screen', 4), ('bare-mesh', 8)])
    vat(p, 124, 404, 30, 40, 'oil', 'enamel-steel', window=LAM, lid='ember-screen'); stack(p, 160, 404, 20, [('bitumen-roll', 10), ('cast-wax', 8), ('straw-bale', 8)])
    pair(p, 252, 404, 28, 44, 'water', 'quicklime-block'); stack(p, 286, 404, 28, [('steam-trap', 4), ('condenser-fin', 10), ('steam-bell', 3)])
    # hoist bay and the slots beside the piers: metal on the bottom, frost over it
    thaw(p, 192, 954)
    stack(p, 190, 830, 64, [('ablative-tile', 5), ('frost-block', 26), ('mesh-concrete', 6)]); stack(p, 190, 706, 64, [('mesh-concrete', 5), ('packed-snow', 14), ('frost-block', 14)]); charge(p, 194, 604, 56, 46)
    for f in (604, 706, 830, 954): stack(p, 122, f, 20, [('lagged-pipe', 26), ('steam-trap', 4)]); stack(p, 300, f, 18, [('cable-core', 6), ('jacket-cable', 14), ('mesh-concrete', 6)])
def relay(p):
    stack(p, 350, 400, 20, [('stitch-plate', 6), ('filings-grate', 4), ('alloy-filings', 8)]); vat(p, 410, 400, 32, 34, 'conductive-granules', 'mesh-concrete', window=None)
    # beside the link, where the cut goes: water over sodium behind cracked film. The cut opens it
    pair(p, 402, 500, 28, 24, 'water', 'sodium', GLASS, GLASS, window=None)
    vat(p, 350, 604, 34, 46, 'brine', window='brine-seal'); stack(p, 392, 604, 40, [('salt-screen', 5), ('sea-cement', 10), ('salt-bladder', 8), ('salt-fan', 3)])
    pair(p, 352, 706, 36, 48, 'acid', 'copper-laminate', LINED, LINED, window='chemical-glass'); stack(p, 402, 706, 34, [('shade-glass', 10), ('retained-glass', 10), ('slag-glass', 10)])
    beat(p, 344, 830); stack(p, 408, 830, 34, [('char-board', 10), ('cladding-core', 14), ('cladding-panel', 5)])
    skins(p, 352, 954); stack(p, 424, 954, 22, [('ash-cement', 10), ('slip-grout', 8), ('foam-concrete', 14), ('tempering-clay', 8)])
    p.rect(486, 776, 50, 40, 'foam-concrete'); stack(p, 490, 894, 44, [('fireclay', 14), ('kiln-shelf', 4), ('fireclay', 14)]); vat(p, 490, 1006, 44, 56, 'swell-clay', 'mesh-concrete', window=None)
def under(p):
    charge(p, 794, 834, 34, 60, 'brine'); vat(p, 836, 834, 30, 44, 'oil', window=LAM); vat(p, 902, 834, 40, 62, 'acid', LINED, window='chemical-glass'); stack(p, 950, 834, 38, [('bare-mesh', 10), ('copper-laminate', 12), ('bloom-steel', 8)])
    etch(p, 794, 954)
    thaw(p, 902, 954); stack(p, 964, 954, 28, [('ablative-tile', 6), ('mesh-concrete', 10), ('drench-pad', 8), ('blast-laminate', 10)])
def hot(p):
    """round the pour, where things are meant to go: skins that char, shed, darken or take fire as the metal goes by"""
    for y, h, a, b_ in ((500, 70, 'ablative-tile', 'char-board'), (580, 70, 'fireclay', 'ceramic-fibre'), (660, 60, 'char-board', 'cladding-core'), (730, 60, 'ablative-tile', 'cladding-core')): p.rect(1322, y, 6, h, a)
    for y, h, a in ((600, 50, 'shade-glass'), (656, 50, 'cladding-core'), (712, 50, 'char-board'), (768, 60, 'cladding-core')): p.rect(1610, y, 8, h, a).rect(1606, y+2, 4, h-4, 'cladding-panel' if 'core' in a else a)
    # a rack over the ice, in the spatter: wax, bitumen and brine behind thin film
    for x, m in ((1560, 'cast-wax'), (1580, 'bitumen-roll')): p.rect(x, 832, 14, 14, GLASS).rect(x+2, 834, 10, 12, m)
    vat(p, 1512, 466, 34, 44, 'oil', window=LAM); pair(p, 1556, 466, 34, 50, 'water', 'sodium')
    p.rect(1252, 340, 38, 6, 'mesh-concrete').rect(1254, 420, 34, 54, 'ceramic-fibre').rect(1254, 390, 34, 30, 'cladding-core').rect(1254, 488, 34, 60, 'lagged-pipe'); stack(p, 1274, 640, 14, [('ash-mat', 2), ('flue-stat', 4), ('soot-bed', 20)]); stack(p, 1274, 786, 14, [('kiln-shelf', 6), ('fireclay', 60)]); stack(p, 1274, 954, 14, [('lagged-pipe', 120)])
def cold(p):
    p.rect(1642, 470, 98, 13, 'mesh-concrete').rect(1758, 470, 112, 13, 'mesh-concrete').rect(1642, 470, 98, 2, LIP).rect(1758, 470, 112, 2, LIP); pair(p, 1652, 470, 40, 54, 'water', 'quicklime-block'); stack(p, 1702, 470, 40, [('ablative-tile', 6), ('frost-block', 30), ('condenser-fin', 8)]); pair(p, 1764, 470, 40, 60, 'water', 'quicklime-block', window=LAM); vat(p, 1810, 470, 40, 54, 'acid', LINED, window='chemical-glass'); stack(p, 1856, 470, 20, [('bare-mesh', 10), ('copper-laminate', 14)])
    stack(p, 1648, 610, 26, [('frost-block', 40), ('frost-stat', 3), ('drench-pad', 8)]); pair(p, 1690, 610, 46, 74, 'brine', 'sodium', window=LAM); pair(p, 1768, 610, 44, 92, 'water', 'quicklime-block', 'drop-glass', 'condenser-fin'); vat(p, 1824, 610, 48, 70, 'acid', LINED, window='chemical-glass')
    skins(p, 1652, 740); vat(p, 1723, 740, 16, 50, 'oil', window=LAM); thaw(p, 1774, 740); stack(p, 1840, 740, 34, [('ablative-tile', 6), ('frost-block', 30)])
    pair(p, 1652, 846, 46, 52, 'acid', 'soda-ash', LINED, LINED, window='chemical-glass'); stack(p, 1706, 846, 30, [('copper-laminate', 14), ('bare-mesh', 10), ('stitch-plate', 6)]); pair(p, 1764, 846, 50, 56, 'water', 'sodium'); stack(p, 1824, 846, 46, [('mesh-concrete', 14), ('retained-glass', 12), ('shade-glass', 12)])
    stack(p, 1650, 928, 60, [('thermite-brick', 10), ('char-board', 6), ('straw-bale', 10)]); beat(p, 1764, 928); stack(p, 1824, 928, 42, [('sea-cement', 8), ('foam-concrete', 14), ('slag-glass', 8)])
def fill(m): p = m.P; tower(p); relay(p); under(p); hot(p); cold(p); return m


# ---- staged pieces: small chains, each started by breaking one thing, each ending in something that stays
def etch(p, x, f):
    """acid > copper > heat plate > glass floor > water > quicklime. Break the glass stopper: acid eats down through the copper on to a Sentry
    Plate, which trips for good, lights its lamp and shatters the glass floor beside it, and the water over that slakes the lime. 62 x 62"""
    p.rect(x, f-62, 26, 26, LINED).rect(x+3, f-59, 20, 20, 'acid').rect(x+9, f-39, 8, 3, 'chemical-glass').rect(x, f-36, 3, 36, LINED).rect(x+3, f-14, 20, 14, LINED).rect(x+3, f-18, 20, 4, 'copper-laminate').rect(x+3, f-14, 20, 3, 'sentry-plate')
    p.rect(x+23, f-36, 3, 36, LINED).rect(x+26, f-62, 36, 3, ENAMEL).rect(x+59, f-62, 3, 62, ENAMEL).rect(x+26, f-59, 3, 43, ENAMEL).rect(x+29, f-59, 30, 40, 'water').rect(x+29, f-19, 30, 2, 'drop-glass').rect(x+26, f-16, 3, 16, ENAMEL).rect(x+23, f-12, 7, 1, 'memory-mesh').rect(x+29, f-17, 1, 6, 'memory-mesh').rect(x+29, f-17, 30, 1, 'memory-mesh')
    p.rect(x+29, f-10, 30, 6, 'quicklime-block').rect(x+26, f-4, 36, 4, LINED).rect(x+4, f-10, 12, 4, 'signal-lamp@lamp-red').rect(x+4, f-11, 12, 1, 'memory-mesh'); return p
def thaw(p, x, f):
    """metal > frost > water > sodium. A lined cup of live metal stands on a frost block; break its side and it runs down through the ice, and the melt finds the sodium. 58 x 60"""
    p.rect(x, f-60, 34, 34, FIRE).rect(x+4, f-60, 26, 30, LADLE).rect(x+8, f-54, 18, 20, 'lava').rect(x+4, f-60, 26, 4, FIRE).rect(x+30, f-50, 4, 12, 'fireclay'); p.rect(x, f-26, 34, 26, 'mesh-concrete')
    p.rect(x+34, f-34, 20, 24, 'frost-block').rect(x+34, f-10, 20, 7, 'sodium').rect(x+34, f-3, 24, 3, 'mesh-concrete').rect(x+54, f-60, 4, 60, 'mesh-concrete'); return p
def beat(p, x, f):
    """a relay that has never stopped: Oil Float > Tick Relay > lamps. Break the oil jar and it falls silent. 56 x 40"""
    vat(p, x, f, 20, 30, 'oil', ENAMEL); p.rect(x+17, f-9, 2, 1, 'oil').rect(x+19, f-9, 1, 1, 'oil-float').rect(x+20, f-9, 1, 1, 'tick-relay').rect(x+21, f-9, 34, 1, 'synaptech').rect(x+20, f-8, 36, 8, 'foam-concrete'); [p.rect(x+q, f-14, 8, 5, c) for q, c in ((24, 'signal-lamp@lamp-frost'), (35, 'signal-lamp@lamp-amber'), (46, 'signal-lamp@lamp-green'))]; return p
def skins(p, x, f):
    """a burn that meets five skins in turn: match, straw, foam cladding, char board, ceramic fibre, then thermite if it gets through. 64 x 34"""
    p.rect(x-3, f-34, 3, 34, 'fireclay').rect(x, f-34, 64, 4, 'ablative-tile').rect(x, f-4, 64, 4, 'fireclay'); q = x
    for w, m in ((12, 'sodium'), (8, 'straw-bale'), (6, 'cladding-core'), (6, 'char-board'), (5, 'straw-bale'), (5, 'ceramic-fibre'), (8, 'straw-bale'), (10, 'thermite-brick')): p.rect(q, f-30, w, 26, m); q += w
    p.rect(q, f-34, 4, 34, 'fireclay').rect(x, f-60, 14, 26, GLASS).rect(x+2, f-58, 10, 24, 'water').rect(x+2, f-34, 10, 2, 'water').rect(x+2, f-32, 10, 2, 'drop-glass').rect(x, f-60, 14, 2, 'mesh-concrete'); return p
