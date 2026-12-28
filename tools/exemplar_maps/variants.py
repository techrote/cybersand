"""variants.py   writes the map variants: a stock map, plus what is listed here, and nothing copied from it.
The stock file is only read. A variant may fill closed vessels, stamp rectangles on Play or on a rear layer, and carry its own
lights, backdrops, picture settings and first view. Everything is an ordinary editable start once it is open."""
import json, sys
from pathlib import Path
R = Path(__file__).resolve().parents[2]; sys.path[:0] = [str(R/'tools/exemplar_maps'), str(R/'tools/material_finish'), str(R/'tools/reaction_atlas')]
from lab_core import MAT
import finishes
ID = {m['name']: m['id'] for m in MAT}; LOOK = {r[1]: (r[2], r[0]) for r in finishes.ROWS}
def v(name): return LOOK[name][0] | LOOK[name][1] << 16 if name in LOOK else ID[name]
def light(kind, x, y, aim=90, **o):
    d = dict(kind=kind, name=kind.capitalize(), on=True, at=[x, y], aim=aim, spread=50, reach=360, falloff=.8, soft=.25, strength=1.4, colour='ffd9a0', pattern='none', scale=1, drift=0, length=64, shadows=True, mounted=False)
    d.update(o); return {k: float(q) if isinstance(q, (int, float)) and not isinstance(q, bool) else q for k, q in d.items()}
def sheet(kind, **o):
    d = dict(kind=kind, on=True, front_of='sky', colour='2b3648', source='skyline', seed=1, depth=.7, opacity=1, parallax=1, scale=1, height=0, density=.5, drift=.2); d.update(o)
    return {k: float(q) if k in ('depth', 'opacity', 'parallax', 'scale', 'height', 'density', 'drift') else q for k, q in d.items()}
def box(x, y, w, h, m): return [x, y, w, h, v(m)]
def vessel(x, y, w, h, wall, fluid, full, t=4):
    """an open tank whose floor row ends at y+h"""
    top = y+t+int((h-t)*(1-full)); return [box(x, y, w, h, wall), box(x+t, y, w-2*t, h-t, 'empty'), box(x+t, top, w-2*t, y+h-t-top, fluid)]
LIT = dict(relief=1, light=1, shadow=.8, ambient=.5, mirror=.8, foliage=.8, surface=1, bloom=.45, haze=.2, shafts=.8)
def acidfall():
    f = [dict(material=12, at=[1476, 1005], bounds=[1385, 950, 193, 108], cells=16270), dict(material=12, at=[3420, 668], bounds=[3311, 614, 201, 108], cells=16946)]
    return dict(id='acidfall', based_on='stress5', title='The Last City 5 · acid cascade', fills=f,
        about='The two green rooftop domes hold 33,216 cells of Acid. Press P with Breakable on and watch it eat down through both towers.',
        lights=[light('key', 2048, 40, 68, strength=.45, soft=.35, colour='9fb6ff', name='Moon')],
        backdrops=[sheet('city3d', front_of='background', colour='1c2338', depth=.75, density=.6, seed=5)])
def quenchbay():
    # Two ledges held by the walls, open between them, so letting the water go takes nothing else down.
    B = 836; s = []
    for x, w in ((1085, 140), (1326, 206)): s += [box(x, B, w, 14, 'steel-plate'), box(x, B, w, 2, 'steel-pale'), box(x, B+12, w, 2, 'steel-grease')]
    s += vessel(1176, 790, 46, 46, 'enamel-jade', 'water', .92) + [box(1218, 812, 4, 20, 'paint-signal')]                       # the splash: a wide plug, all of it at once
    s += vessel(1330, 762, 124, 74, 'steel-plate', 'water', .95) + [box(1454, 762, 4, 74, 'cladding-sodium'), box(1330, 816, 4, 14, 'paint-signal')]      # the pour: a narrow throat
    s += [box(1330, 758, 60, 4, 'steel-plate'), box(1398, 758, 60, 4, 'steel-plate'), box(1390, 754, 8, 3, 'paint-hazard'), box(1386, 754, 4, 5, 'steel-plate'), box(1398, 754, 4, 5, 'steel-plate')]   # a lid with a vent: it holds up the wall above the throat
    s += [box(1084, 889, 36, 14, 'oak-timber'), box(1088, 883, 28, 6, 'oak-timber'), box(1090, 878, 24, 5, 'fire')]                    # a fire on the stone deck: its smoke gathers under the ledge
    s += [box(1112, 850, 100, 3, 'condenser-fin'), box(1160, 784, 4, 52, 'lagging-foil'), box(1110, 780, 54, 4, 'cladding-night')]
    s += [box(1122, 922, 6, 8, 'ladle-lining'), box(1488, 922, 12, 8, 'ladle-lining'), box(1078, 897, 5, 6, 'sentry-plate')]
    return dict(id='quenchbay', based_on='caldera', title='Caldera Works · quench bay', stamps=s, view=[1080, 700, 470, 250], lighting=dict(LIT, ambient=.42),
        about='Two water tanks over the melt. Blast the orange plug at 1220,822 with radius 6 for a splash, or 1331,823 for a long pour. Then break the crust.',
        lights=[light('spot', 1200, 742, 100, spread=70, reach=260, strength=1.1, colour='ffb060', name='Tank lamp'),
                light('projector', 1518, 858, 172, spread=26, reach=460, strength=2.0, soft=.12, colour='8fd8ff', pattern='bars', name='Cold beam'),
                light('strip', 1428, 852, 90, spread=170, reach=110, length=160, strength=.5, colour='ffd2a0', name='Ledge strip', mounted=True)],
        backdrops=[sheet('mist', front_of='background', colour='59606e', depth=.5, opacity=.55, drift=.3)])
def shutter():
    # One hanger, and a slab that stands on a toe at its near edge: cut, it drops and falls over away from the lamp.
    s = [box(1803, 568, 3, 10, 'paint-signal'), box(1800, 578, 9, 52, 'aluminium-sheet'), box(1800, 578, 9, 4, 'paint-hazard'), box(1800, 626, 9, 4, 'paint-hazard'), box(1800, 630, 2, 5, 'aluminium-sheet')]
    s += [box(1656, 596, 8, 48, 'steel-matte'), box(1656, 592, 14, 4, 'steel-matte'), box(2050, 584, 6, 60, 'enamel-cream'), box(2056, 584, 4, 60, 'steel-plate')]
    s += [box(1900, 634, 60, 10, 'cladding-slate'), box(1908, 624, 44, 10, 'cladding-slate')]
    rear = [box(1655, 568, 420, 76, 'concrete-seam'), box(1655, 636, 420, 8, 'concrete-oilstain'), *[box(x, 568, 6, 76, 'steel-grease') for x in range(1700, 2070, 60)], box(1655, 574, 420, 5, 'lagging-foil')]
    return dict(id='shutter', based_on='tower-xl', title='Meridian XL · projector and shutter', stamps=s, rear=dict(effects=rear), keep_walls=[[1655, 560, 420, 88]], view=[1640, 556, 450, 100], lighting=dict(LIT, ambient=.4),
        about='A shutter hangs in a cyan beam. Blast its orange hanger at 1804,573 with radius 4. The warm lamp beyond it stays as it is.',
        lights=[light('projector', 1666, 606, 0, spread=34, reach=460, falloff=.35, soft=.06, strength=2.6, colour='4fe9ff', pattern='grid', name='Cyan projector'),
                light('spot', 1985, 572, 105, spread=96, reach=150, soft=.45, strength=1.3, colour='ffab5c', name='Warm fill')])
def shelterlit():
    return dict(id='shelterlit', based_on='bunker', title='Last Shelter · night watch', view=[1040, 200, 1400, 720], lighting=dict(LIT, ambient=.36, haze=.15),
        about='The old shelter by its own lamps: daylight down the sinkhole, an emergency strip in the broken cells, water light on the cavern roof.',
        lights=[light('spot', 1232, 284, 94, spread=26, reach=640, strength=2.0, soft=.6, falloff=.5, colour='cfe0ff', name='Sinkhole daylight'),
                light('strip', 1478, 492, 90, spread=170, reach=120, length=90, strength=.9, colour='ff4a32', name='Emergency strip', mounted=True),
                light('projector', 1420, 906, 278, spread=130, reach=320, strength=1.5, soft=.5, colour='5fc8e0', pattern='caustic', scale=1.5, drift=.35, name='Water light'),
                light('spot', 1668, 622, 80, spread=60, reach=320, strength=1.3, soft=.35, colour='ffc27a', name='Cavern lamp')])
def main():
    bad = 0
    for f in (acidfall, quenchbay, shutter, shelterlit):
        d = f(); text = json.dumps(dict(format='cybersand-exemplar-map-variant', version=1, **d), ensure_ascii=False, separators=(',', ':')).replace(',"', ',\n "')+'\n'; p = R/f"godot/data/exemplar_maps/{d['id']}.json"
        if '--check' in sys.argv: bad |= p.read_text('utf8') != text
        else: p.write_text(text, 'utf8', newline='\n'); print(d['id'], len(text))
    return bad
if __name__ == '__main__': sys.exit(main())
