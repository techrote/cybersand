"""Grid 2B: all 31 megaflora species. Fed, starved and unanchored roots."""
from lab_core import *
P = Pocket
AQ = {'giant-kelp', 'floating-fern', 'fan-coral', 'water-lily', 'spiral-coral'}
FUNGI = {'myco-network', 'tower-fungus', 'shelf-fungus', 'puffball-colony'}
SPECIES = [NAME[i] for i in range(167, 198)]
def fed(m, food=8, soil='packed-earth'):
    def d(c):
        w, h = c.w, c.h; x = w//2; g = h-food
        if m == 'hanging-epiphyte':
            c.rect(0, 0, w, 3, 'wood').rect(x-4, 3, 4, 1, 'packed-earth').rect(x-16, 0, 32, 3, 'packed-earth' if soil == 'packed-earth' else 'wood').dot(x, 3, m)
            if soil != 'packed-earth': c.rect(x-4, 3, 4, 1, 'wood')
            return
        if m == 'water-lily':
            c.rect(0, h-10, w, 10, 'water').dot(x, h-11, m)
            if soil == 'packed-earth': c.dot(x-1, h-11, 'nano-feed').dot(x+1, h-11, 'nano-feed')
            return
        c.rect(0, g, w, food, soil)
        if m == 'floating-fern': c.rect(0, g-2, w, 2, 'water').rect(x-2, g-2, 5, 2, soil).dot(x, g-3, m); return
        if m in AQ: c.rect(0, 12, w, g-12, 'water')
        if m == 'marsh-reed': c.dot(x+1, g-1, 'water').dot(x+2, g-1, 'wall')
        if m == 'climbing-vine': c.rect(x+1, 6, 1, g-6, 'wall')
        c.dot(x, g-1, m)
    return d
def loose(m):
    def d(c):
        if m in AQ: c.rect(0, 6, c.w, c.h-6, 'water')
        c.dot(c.w//2, c.h//2, m)
    return d
def build():
    E = []
    for n, m in enumerate(SPECIES, 1):
        E.append(Exp(f'F{n:02d}', tag(m), 'flora', [
            P('working', 'ON PACKED-EARTH 56' if m != 'water-lily' else 'WITH NANO-FEED 139', fed(m), (104, 120)),
            P('control', 'ON GLASS 35' if m not in ('water-lily', 'hanging-epiphyte') else 'NOT FED', fed(m, 8, 'glass'), (52, 120)),
            P('variant', 'NO ANCHOR', loose(m), (40, 120))], '', [f'megaflora.{m}'], 2400))
    m = 'broad-oak'
    def plus(*q):
        def d(c):
            fed(m)(c)
            for r in q: c.rect(*r)
        return d
    E.append(Exp('F32', 'broad-oak 167 interrupted', 'flora', [
        P('variant', '6 EARTH CELLS ONLY', lambda c: (fed(m, 8, 'glass')(c), c.rect(28, 112, 6, 1, 'packed-earth')), (64, 120)),
        P('variant', 'LOW CEILING', plus((0, 84, 64, 2, 'wall')), (64, 120)),
        P('variant', 'INHIBITOR-CELL 148', plus((31, 111, 1, 1, 'inhibitor-cell')), (64, 120)),
        P('variant', 'LAVA IN REACH', plus((8, 70, 48, 2, 'wall'), (8, 66, 48, 4, 'lava'), (8, 62, 2, 4, 'wall'), (54, 62, 2, 4, 'wall')), (64, 120)),
        P('variant', 'ACID 12 FALLS LATE', plus((10, 4, 44, 6, 'marble'), (10, 1, 44, 3, 'acid'), (8, 0, 2, 10, 'wall'), (54, 0, 2, 10, 'wall')), (64, 120))], '', ['megaflora.interrupt'], 2400))
    return Grid('Flora', 'REACTION ATLAS 2B MEGAFLORA', 2240, E, ticks=2400)
