"""Build one ordinary editable exemplar. Only this module writes the district."""
import sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent/k) for k in ('salt_choir', 'matterworks', 'exemplar_maps', 'reaction_atlas')]
from ship import *
from lights import LIT, save
from loads import loose
import importlib
import json
from plates import pack

HEIGHT = 1408
BAYS = (('containment', 1024), ('foundry', 1728), ('gardens', 1344), ('research', 768))
TITLE = 'Salt Choir · The Living Machine'


def blank(width):
    m = Map('livingmachine', TITLE, width, HEIGHT, version=2)
    m.keep_walls, m.lights = [], []
    return m


def deep(m):
    """The far frame continues through the open shafts. Ribs are in pairs
    with a shadow between, in silhouette where they pass behind the walk."""
    f = m.F
    f.rect(0, 0, m.w, m.h, SOOT)
    r = rng(109)
    for x in range(1028, min(m.w, 2752), 96):
        w = int(r.integers(20, 50))
        f.rect(x, 52, w, 1332, INK).rect(x, 52, 3, 1332, SEAM)
        f.rect(x+6, 52, 5, 1332, SCORED).rect(x+w-6, 52, 5, 1332, SEAM)
        tube(f, [(x+w+10, 64), (x+w+10, 1384)], 13,
             DARK if x%5 else COPPER, collar=int(r.integers(84, 164)))
        for y in range(88, 1380, 210):
            f.rect(x, y, w, 12, SEAM).rect(x, y, w, 2, SCORED)
            if x%7 > 1:
                f.rect(x+16, y+26, w-20, 63, SEAM)
    for y in (332, 1260):
        tube(f, [(1024, y), (min(2752, m.w), y)], 16, DARK, collar=76)
    for x in range(1100, min(m.w, 2752), 524):
        trunk(f, [(x, 1384), (x, 882), (x+72, 810), (x+72, 412),
                  (x+180, 304), (x+180, 162), (x+280, 62)], 26, DARK, every=62)


def splice(m, part, start):
    for k in 'PDBF':
        a = getattr(part, k).a
        view = getattr(m, k).a[:, start:start+part.w]
        np.copyto(view, a, where=a != 0)
    for obj in part.lights:
        x, y = obj['at']
        m.lights.append(dict(obj, at=[x+start, y]))
    for x, y, w, h in part.keep_walls:
        m.keep_walls.append([x+start, y, w, h])


def joins(m, seams):
    # Dress the expansion joints from behind. No metal strip on Play bridging
    # the lift wells. Carry the two single-pixel signal leads through their shoes.
    for x in seams:
        for y in (276, 318):
            tube(m.D, [(x-54, y), (x+54, y)], 7, COPPER, collar=25)
        m.D.rect(x-9, 300, 18, 12, WELD).rect(x-9, 300, 18, 2, LIP)
        tubelight(m.D, x-18, 249, 36)
        for y in (470, 790, 1200):
            trunk(m.B, [(x-48, y-48), (x-16, y-48), (x+22, y-10), (x+50, y-10)], 11, DARK)
    leads = (m.P.a[1384:] & 65535) == ID["memory-mesh"]
    for y, h, mat in [(1384, 24, SEAM), (1386, 3, INK), (1395, 2, SCORED), (1404, 4, INK)]:
        m.P.rect(0, y, m.w, h, mat)
    m.P.a[1384:][leads] = ID["memory-mesh"]


def service_clamps(d):
    """Split brass shoes beside manual releases, in world cells on attached trim.
    Keep the throat dark between the two castings even when the seal is gone.
    The small flush fittings at the roof rack delimit the two eraser widths.
    """
    def pair(x, y, opening, width=7):
        for q, edge in ((x-width, x-2), (x+opening, x+opening)):
            d.rect(q-1, y, width+2, 8, INK).rect(q, y, width, 6, BRASS[1])
            d.rect(q, y, width, 1, SHEET).rect(edge, y+1, 2, 5, YEL)
            d.rect(q+width//2-1, y+2, 2, 2, AMBER)

    pair(1226, 608, 28, 10)    # granule hopper
    pair(1145, 97, 11)         # independent brine pilot
    pair(501, 918, 14)         # assay
    pair(547, 1325, 11)        # lined sump
    pair(624, 1234, 9, 5)      # separate ash service
    pair(4261, 1124, 24)      # hot pot
    pair(4356, 223, 14, 5)    # water over cast sockets
    pair(4342, 243, 12, 5)    # above the backing, clear of the left pier
    pair(795, 1020, 11, 5)    # salt dose
    pair(964, 1112, 13, 5)    # brine comparison


def draw(parts=BAYS):
    m = blank(sum(w for _, w in parts))
    deep(m)
    # Leave space for the Desk controls at one pixel per cell. A taller
    # request can force a half-scale whole-pixel view above the light budget.
    m.view = [894, 454, 1088, 480]
    m.about = ('One ship, two outcomes. Click blasts at 1240,603 radius 14. '
               'Cut the cyan link at 1440,858 first to divert the header to the sump.')
    m.lighting = LIT | dict(ambient=.48, haze=.19, shafts=1., foliage=1.)
    m.fog, m.par = .23, .08
    offset, seams = 0, []
    for module, width in parts:
        section = blank(width)
        importlib.import_module(module).build(section)
        splice(m, section, offset)
        offset += width
        seams.append(offset)
    joins(m, seams[:-1])
    if m.w == 4864:
        service_clamps(m.D)
        # Keep the pulse inside load-bearing stock. A wire across a lift
        # or the wet stairs would also introduce an invisible floor.
        import spine
        spine.cable(m.P, [(2740, 1150), (2740, 1391), (4200, 1391), (4200, 1383)])
        for x in range(2816, 4140, 160):
            m.P.rect(x, 1392, 24, 3, 'signal-lamp@lamp-frost')
            m.D.rect(x-3, 1388, 30, 9, WELD)
    m.lights = [o for o in m.lights if o['name'] != 'Sluice']
    # Reduce embedded flecks on the second wall while drawing. Leave all light
    # sources, Play, fixtures and the immediate trim plane at full resolution.
    b = m.B.a
    for x, y, w, h, v in rects(b):
        if w*h <= 4 and 0 < x < m.w-w and 0 < y < HEIGHT-h:
            border = (b[y-1,x], b[y+h,x], b[y,x-1], b[y,x+w])
            shade = max(border, key=border.count)
            if shade and border.count(shade) >= 2 and v & 65535 not in (ID[AMBER], ID[WHITE], ID[GREEN], ID[CYAN]):
                b[y:y+h,x:x+w] = shade
    return m


def save_district(m):
    """Apply the shared writer, then coalesce its ordered rear stamps."""
    before, _, size = save(m)
    path = REPO/'godot/data/exemplar_maps/livingmachine.json'
    doc = json.loads(path.read_text('utf8'))
    for key, plane in zip(('scripted', 'effects', 'background'), (m.D, m.B, m.F)):
        doc['planes'][key] = pack(doc['planes'][key], plane.a)
    # Alt+1 through Alt+5. Explicitly scoped to this built-in start.
    doc['inspection_views'] = [
        [1086, 18, 332, 244], [330, 838, 694, 552], [2008, 774, 756, 586],
        [2752, 984, 646, 394], [4188, 1020, 650, 370],
    ]
    path.write_text(json.dumps(doc, separators=(',', ':'), ensure_ascii=False)+'\n', 'utf8', newline='\n')
    return before, {k: len(v) for k, v in doc['planes'].items()}, size


if __name__ == '__main__':
    m = draw()
    print('lights', [o['name'] for o in m.lights])
    print('loose', sorted(loose(m), key=lambda q: -q[-1])[:24])

    print(save_district(m))
