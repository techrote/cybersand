"""ADAPTIVE-SPILL-HYDRODYNAMICS-001 metrics on the owner's water-silly tank.

Native frames: bench framedir PGM (0 Empty, 1 solid, 2..255 Water mass) +
.parcels (x y quantity in cells/mass units). Salva frames: salva_NNNN.txt
(header: steps native_ticks count seconds; then particle x y).
Depth profiles use column Water *quantity* (cells) above the floor, so a ragged
surface does not count as a wall. One native tick = one Salva step = 1/60 s.
"""
import glob, os, re, sys, json
import numpy as np

S = os.path.dirname(os.path.abspath(__file__))
LATTICE = 64.0          # cells per Salva particle as admitted (spacing 8)
PARTICLE_VOLUME = 51.2  # Salva's own particle volume (3.2 r^2, r = 4)


def read_pgm(path):
    with open(path, 'rb') as f:
        data = f.read()
    parts = data.split(b'\n', 3)
    w, h = map(int, parts[1].split())
    return np.frombuffer(parts[3], dtype=np.uint8).reshape(h, w)


def geometry(pgm):
    solid = pgm == 1
    h, w = solid.shape
    floor = np.full(w, -1)
    for x in range(250, min(w, 1200)):
        col = np.nonzero(solid[330:460, x])[0]
        if col.size:
            floor[x] = 330 + col[0]
    # Lip: left end of the longest run of floor columns.
    xs = np.nonzero(floor >= 0)[0]
    runs, start = [], xs[0]
    for a, b in zip(xs, xs[1:]):
        if b != a + 1:
            runs.append((start, a)); start = b
    runs.append((start, xs[-1]))
    lip, right = max(runs, key=lambda r: r[1] - r[0])
    # Right wall: tank interior ends where the floor column becomes a tall wall.
    for x in range(right, lip, -1):
        if solid[200:floor[x], x].sum() > 50:
            right = x
        else:
            break
    return dict(lip=int(lip), right=int(right), floor=floor)


def native_frame(pgm, g):
    water = np.where(pgm >= 2, (pgm.astype(np.float64) - 2) / 253.0, 0.0)
    lip, right, floor = g['lip'], g['right'], g['floor']
    depth = np.zeros(right - lip)
    for i, x in enumerate(range(lip, right)):
        depth[i] = water[:floor[x], x].sum()
    return depth, water


def salva_frame(points, g):
    lip, right, floor = g['lip'], g['right'], g['floor']
    depth = np.zeros(right - lip)
    if len(points):
        x = points[:, 0].astype(int); y = points[:, 1]
        ok = (x >= lip) & (x < right)
        for xi, yi in zip(x[ok], y[ok]):
            if yi < floor[xi]:
                # spread one particle's lattice volume over an 8-wide bin
                lo = max(lip, xi - 4); hi = min(right, xi + 4)
                depth[lo - lip:hi - lip] += LATTICE / (hi - lo)
    return depth


def profile_metrics(depth):
    # smooth over 8 columns so cell or particle granularity does not dominate
    k = np.ones(8) / 8
    d = np.convolve(depth, k, mode='same')
    up = d[64:128].mean() if len(d) > 128 else float('nan')
    brink = d[2:10].mean()
    return dict(volume=float(depth.sum()), upstream_depth=float(up), brink_depth=float(brink),
                R=float(brink / up) if up > 1 else float('nan'),
                drawdown=float(up - brink),
                step=float(max(0.0, (d[8:40] - d[0:32]).max())) if len(d) > 40 else float('nan'))


def throw(points, g):
    """Furthest horizontal reach beyond the lip at 40 and 120 rows below lip level."""
    lip = g['lip']; ly = g['floor'][lip]
    out = {}
    for drop in (40, 120):
        band = points[(points[:, 1] >= ly + drop - 4) & (points[:, 1] < ly + drop + 4) & (points[:, 0] < lip)] if len(points) else points
        out[f'reach{drop}'] = float((lip - band[:, 0]).max()) if len(band) else 0.0
    return out


def native_points(water, parcels_path):
    ys, xs = np.nonzero(water > 0.25)
    pts = np.stack([xs, ys], axis=1).astype(float) if len(xs) else np.zeros((0, 2))
    if os.path.exists(parcels_path) and os.path.getsize(parcels_path):
        par = np.loadtxt(parcels_path, ndmin=2)[:, :2]
        pts = np.vstack([pts, par])
    return pts


def series_native(d, g):
    rows = []
    for path in sorted(glob.glob(os.path.join(d, 'native_*.pgm'))):
        t = int(re.search(r'(\d+)\.pgm$', path).group(1))
        pgm = read_pgm(path)
        depth, water = native_frame(pgm, g)
        m = profile_metrics(depth)
        m.update(throw(native_points(water, path[:-4] + '.parcels'), g))
        m['t'] = t
        rows.append(m)
    return rows


def series_salva(d, g):
    rows = []
    tracer = []
    for path in sorted(glob.glob(os.path.join(d, 'salva_*.txt'))):
        with open(path) as f:
            head = f.readline().split()
        pts = np.loadtxt(path, skiprows=1, ndmin=2) if os.path.getsize(path) > 40 else np.zeros((0, 2))
        steps = int(head[0])
        tracer.append((steps, pts[-1, 1] if len(pts) else float('nan')))
        m = profile_metrics(salva_frame(pts[:-1], g))
        m.update(throw(pts[:-1], g))
        m['t'] = steps
        rows.append(m)
    # free-fall tracer: fit y = y0 + v0 t + 0.5 a t^2 over the first 20 steps
    tr = np.array([p for p in tracer if p[0] <= 20])
    accel = float(2 * np.polyfit(tr[:, 0], tr[:, 1], 2)[0]) if len(tr) >= 3 else float('nan')
    return rows, accel


if __name__ == '__main__':
    base = read_pgm(sorted(glob.glob(os.path.join(S, 'nat', 'cur_vb2_p8', 'native_*.pgm')))[0])
    g = geometry(base)
    print('geometry lip', g['lip'], 'floor_at_lip', g['floor'][g['lip']], 'right', g['right'])
    result = {'geometry': {'lip': g['lip'], 'right': g['right'], 'floor_at_lip': int(g['floor'][g['lip']])}}
    for name in sorted(os.listdir(os.path.join(S, 'nat'))):
        result[name] = series_native(os.path.join(S, 'nat', name), g)
    if os.path.isdir(os.path.join(S, 'salva')):
        rows, accel = series_salva(os.path.join(S, 'salva'), g)
        result['salva'] = rows
        result['salva_gravity_cells_per_step2'] = accel
    json.dump(result, open(os.path.join(S, 'spill_metrics.json'), 'w'), indent=1)
    for name, rows in result.items():
        if not isinstance(rows, list):
            print(name, rows); continue
        print('==', name)
        for m in rows:
            if m['t'] % 150 == 0 or m['t'] in (60, 90):
                print(f"t={m['t']:5d} vol={m['volume']:8.0f} up={m['upstream_depth']:6.1f} brink={m['brink_depth']:6.1f} "
                      f"R={m['R']:.2f} step={m['step']:5.1f} reach40={m['reach40']:5.0f} reach120={m['reach120']:5.0f}")
