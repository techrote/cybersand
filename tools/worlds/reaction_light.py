"""reaction_light.py FOLDER   the sample canvases for fire, vapour, crust, acid, the clad and hot stock and the placed lights.
They are ordinary layered starts. Open one in the Workbench, press P and watch it: most of what they show only happens live."""
import sys
from kit import *
HOT = 'lava'
def bay(m, x, y, w, h, back='concrete', roof=True, open_=0):
    m.B.rect(x, y, w, h, back); m.P.rect(x, y+h-6, w, 6, 'refractory-tile' if 'refractory-tile' in ID else 'concrete').rect(x, y, 5, h, 'concrete').rect(x+w-5, y, 5, h, 'concrete')
    if roof: m.P.rect(x, y, w-open_, 6, 'concrete')
def fires(key='sheet-fires', newest=999):
    """newest leaves out later stock, so that the same canvas opens on an older build"""
    had = lambda names: [q for q in names if ID.get(q, 9999) <= newest]
    m = Map(key, 'Sample sheet: fire and vapour', 1024, 512, version=2); m.fog = 0.; m.par = 0.; m.lighting = dict(relief=1, light=1, shadow=.8, ambient=.55, mirror=.8, foliage=.8, surface=1); m.view = [0, 0, 1024, 512]
    P = m.P; y, h = 40, 200
    bay(m, 10, y, 190, h, roof=False); [P.rect(60+k*4, y+h-6-12*(k+1), 90-k*8, 12, 'oak-timber') for k in range(5)]; P.rect(75, y+h-76, 60, 6, 'fire')                 # open bonfire
    bay(m, 210, y, 190, h, 'red-brick', open_=40); P.rect(230, y+h-46, 90, 40, 'oak-timber').rect(230, y+h-52, 90, 6, 'fire')                                                  # under a ceiling with one way out
    bay(m, 410, y, 190, h, roof=False); P.rect(430, y+h-36, 150, 30, 'oak-timber').rect(430, y+h-44, 150, 8, 'fire').rect(470, y+20, 70, 26, 'water').rect(465, y+16, 5, 30, 'steel-plate')  # water dropped on it
    bay(m, 610, y, 190, h, 'steel-plate', roof=False); P.rect(620, y+h-40, 170, 34, HOT).rect(690, y+30, 34, 60, 'water')                                                   # a splash on melt
    bay(m, 810, y, 200, h, 'glazed-tile' if 'glazed-tile' in ID else 'concrete', open_=0); P.rect(820, y+h-30, 180, 24, HOT); P.rect(840, y+24, 140, 60, 'water')          # a sustained quench in a closed room
    y, h = 280, 200
    bay(m, 10, y, 390, h, 'concrete', roof=False); names = ['red-brick', 'concrete', 'marble', 'granite-block', 'glass', 'steel-plate', 'copper-pipe', 'enamel-steel', 'gold-leaf', 'rust', 'oak-timber', 'glazed-lining']
    for k, n in enumerate(had(names)): P.rect(20+k*31, y+100, 28, 94, n)
    P.rect(18, y+84, 372, 16, 'acid')
    bay(m, 410, y, 390, h, 'red-brick', roof=False); names = ['ladle-lining', 'refractory-tile', 'enamel-steel', 'cladding-panel', 'cladding-core', 'lagged-pipe', 'condenser-fin', 'steel-plate', 'concrete', 'shade-glass', 'sentry-plate', 'powered-louvre']
    for k, n in enumerate(had(names)): P.rect(420+k*31, y+100, 28, 94, n)
    P.rect(418, y+88, 372, 12, HOT)
    bay(m, 810, y, 200, h, 'cobblestone'); [P.rect(820+k*6, y+h-6-8*(k+1), 180-k*12, 8, 'coal') for k in range(4)]; P.rect(850, y+h-44, 100, 6, 'fire')
    m.P.rect(990, 500, 34, 12, 'concrete'); m.actor('reference_barrel', 1006, 490); return m
def stock():
    m = Map('sheet-stock', 'Sample sheet: new stock and finishes', 1024, 512, version=2); m.fog = 0.; m.par = 0.; m.lighting = dict(relief=1, light=1, shadow=.8, ambient=.55, mirror=.8, foliage=.8, surface=1); m.view = [0, 0, 1024, 512]
    m.B.rect(0, 0, 1024, 512, 'concrete'); import finishes
    names = [n for n in ('lava-crust', 'cladding-panel', 'cladding-core', 'ladle-lining', 'enamel-steel', 'condenser-fin', 'lagged-pipe', 'powered-louvre', 'shade-glass', 'sentry-plate', 'sentry-tripped', 'steel-plate', 'red-brick', 'concrete', 'glass', 'rust')]
    for k, n in enumerate(names): m.P.rect(12+(k % 8)*126, 20+(k//8)*110, 110, 90, n)
    rows = [r for r in finishes.ROWS if r[0] >= 116]
    for k, r in enumerate(rows): n = next(q['name'] for q in MAT if q['id'] == r[2]); m.P.rect(12+(k % 8)*126, 250+(k//8)*90, 110, 72, f'{n}@{r[1]}')
    m.P.rect(990, 500, 34, 12, 'concrete'); m.actor('reference_barrel', 1006, 490); return m
SHEETS = [fires, stock]
if __name__ == '__main__':
    for s in SHEETS: m = s(); print(m.key, write(m, sys.argv[1]))
