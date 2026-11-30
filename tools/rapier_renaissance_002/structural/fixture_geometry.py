"""Independent exact cell union and mass oracle for the structural instrument."""
from __future__ import annotations
import hashlib
import math

PARTITIONS = {1: (1, 1), 4: (2, 2), 16: (4, 4), 64: (8, 8), 256: (16, 16), 512: (32, 16)}


def rectangles(count):
    columns, rows = PARTITIONS[count]
    width, height = 32 // columns, 16 // rows
    return [[x * width, y * height, width, height] for y in range(rows) for x in range(columns)]


def row_cover(mask):
    """Exact source-style equal horizontal runs merged across adjacent rows."""
    result, previous = [], {}
    for y, row in enumerate(mask):
        current = {}
        x = 0
        while x < len(row):
            if not row[x]:
                x += 1
                continue
            left = x
            while x < len(row) and row[x]:
                x += 1
            key = (left, x-left)
            if key in previous:
                index = previous[key]
                result[index][3] += 1
            else:
                index = len(result)
                result.append([left, y, x-left, 1])
            current[key] = index
        previous = current
    return result


def fixture(count, family):
    if family == "partitioned_solid":
        before = rectangles(count)
        return before, subtract_cell(before), [32,16]
    if family == "cargo_frame":
        assert count == 4
        mask = [[x in (0,31) or y in (0,15) for x in range(32)] for y in range(16)]
        before = row_cover(mask)
        assert len(before) == 4
        return before, [r[:] for r in before], [32,16]
    width, height, holes = {64:(32,8,14),256:(64,16,30),512:(64,32,30)}[count]
    mask = [[not (y % 2 and x % 2 and 1 <= x < holes*2) for x in range(width)] for y in range(height)]
    before = row_cover(mask)
    assert len(before) == count
    if family == "cargo_shift":return before,[r[:] for r in before],[width,height]
    mask[0][0] = False
    after = row_cover(mask)
    return before, after, [width,height]


def subtract_cell(cover, cx=0, cy=0):
    result = []
    for x, y, width, height in cover:
        if not (x <= cx < x + width and y <= cy < y + height):
            result.append([x, y, width, height])
            continue
        for candidate in [[x, y, width, cy-y], [x, cy+1, width, y+height-cy-1],
                          [x, cy, cx-x, 1], [cx+1, cy, x+width-cx-1, 1]]:
            if candidate[2] and candidate[3]:
                result.append(candidate)
    return result


def erosion_sequence(count, family, edits):
    """Exact canonical publications for a connected plate's local top-edge erosion.

    These are physics-only publications. Native admission remains an independently
    measured layer; no caller is permitted to bypass its authoritative owner.
    """
    before, _, dimensions = fixture(count,family)
    width,height = dimensions
    mask = [[False]*width for _ in range(height)]
    for x,y,w,h in before:
        for cy in range(y,y+h):
            for cx in range(x,x+w):mask[cy][cx]=True
    result=[]
    for at in range(edits):
        assert at<width and mask[0][at]
        mask[0][at]=False
        cover=row_cover(mask)
        assert len(cover)<=512, "sequence must retain the existing M4 shape ceiling"
        result.append({"rectangles":cover,"oracle":oracle(cover,*dimensions),"erased_cell":[at,0]})
    return result


def cargo_cells(family="cargo_shift"):
    if family == "cargo_frame":
        return [[15,1],[16,1]], [[15,14],[16,14]]
    assert family == "cargo_shift"
    before=[[x,1] for x in range(1,60,2)]+[[1,3],[3,3]]
    return before,[[x,32-y] for x,y in before]


def oracle(cover, width=32, height=16, extra_mass_cells=None):
    occupancy = [0] * (width * height)
    for x, y, w, h in cover:
        assert w > 0 and h > 0 and 0 <= x < x+w <= width and 0 <= y < y+h <= height
        for cy in range(y, y+h):
            for cx in range(x, x+w):
                occupancy[cy*width+cx] += 1
    assert max(occupancy, default=0) <= 1, "overlapping rectangles are not an equivalent partition"
    cells = [(at % width + .5, at // width + .5) for at, n in enumerate(occupancy) if n]
    extra_mass_cells=extra_mass_cells or []
    assert len({tuple(p) for p in extra_mass_cells})==len(extra_mass_cells)
    for x,y in extra_mass_cells:
        assert 0<=x<width and 0<=y<height and occupancy[y*width+x]==0
        cells.append((x+.5,y+.5))
    mass = len(cells)
    com = [math.fsum(c[k] for c in cells)/mass for k in [0, 1]]
    inertia = math.fsum((x-com[0])**2 + (y-com[1])**2 + 1/6 for x, y in cells)
    return {"mass": mass, "com": com, "inertia": inertia, "union_sha256": hashlib.sha256(bytes(occupancy)).hexdigest(),
            "bounds": [width, height], "rectangle_count": len(cover), "unit_cell_inertia": 1/6,
            "mass_extra_cells":extra_mass_cells}
