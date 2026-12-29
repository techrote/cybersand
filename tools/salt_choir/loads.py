"""loads.py MODULE   which solids on Play have no touching path to the edge of the canvas. Breakable would drop them at once.
Fluids and grains do not carry. A path through a corner does not count, because Breakable joins only faces that touch."""
import importlib, sys
from scipy import ndimage
from ship import np, MAT


BEARS = [q['id'] for q in MAT if q['valid'] and q['state'] == 'Solid' and not q['movable'] and q['kernel'] not in ('Megaflora', 'Cloner')]          # structural_supported() in material_mechanical_compat.hpp


def loose(m):
    a = m.P.a & 65535; solid = np.isin(a, BEARS); lab, n = ndimage.label(solid)
    held = set(np.unique(np.concatenate((lab[0], lab[-1], lab[:, 0], lab[:, -1])))); return [(int(b[1].start), int(b[0].start), int(b[1].stop-b[1].start), int(b[0].stop-b[0].start), int((lab[b] == i+1).sum())) for i, b in enumerate(ndimage.find_objects(lab)) if i+1 not in held]


def settle(m, most=400):
    """crumbs left by cutting one shape out of another go behind, onto the dressing. Anything larger is a drawing fault"""
    a = m.P.a & 65535; solid = np.isin(a, BEARS); lab, n = ndimage.label(solid); held = set(np.unique(np.concatenate((lab[0], lab[-1], lab[:, 0], lab[:, -1]))))
    for i, b in enumerate(ndimage.find_objects(lab)):
        k = lab[b] == i+1
        if i+1 not in held and k.sum() <= most: v = m.D.a[b]; v[k] = m.P.a[b][k]; w = m.P.a[b]; w[k] = 0
    left = loose(m); assert not left, left; return m


def spills(m, fluids=('water', 'acid', 'brine', 'toxic-sludge')):
    """open cells beside or under a fluid on Play: where it would run as soon as the map runs"""
    from ship import ID
    a = m.P.a & 65535; wet = np.isin(a, [ID[f] for f in fluids]); air = a == 0; out = air & (np.roll(wet, 1, 0) | np.roll(wet, 1, 1) | np.roll(wet, -1, 1)); return [(int(x), int(y)) for y, x in np.argwhere(out)][:12]


if __name__ == '__main__':
    m = importlib.import_module(sys.argv[1]).draw(); q = sorted(loose(m), key=lambda r: -r[4]); print(len(q), 'loose pieces'); [print('  x %d y %d  %d x %d  %d cells' % r) for r in q[:40]]; print('spills', spills(m)); sys.exit(bool(q))
