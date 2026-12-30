"""Lossless packing for ordered Workbench wall stamps.

Join parallel strips under later fittings. Only overdraw cells on this same
plane whose final paint is still to come. Empty space remains empty. No
foreground, material, finish, depth, attachment or lighting changes.
"""
from collections import defaultdict
import numpy as np


def pack(stamps, raster):
    free = raster != 0
    rows = defaultdict(list)
    cols = defaultdict(list)
    for i, (x, y, w, h, paint) in enumerate(stamps):
        rows[y, h, paint].append((x, w, i))
        cols[x, w, paint].append((y, h, i))
    # Adjacent neighbours of equal height or width, including strips
    # separated by another paint. Longer strips have first choice.
    nxt = {}
    for axis, groups in enumerate((rows, cols)):
        for group in groups.values():
            group.sort()
            for (_, _, a), (_, _, b) in zip(group, group[1:]):
                nxt[a, axis, 1] = b
                nxt[b, axis, -1] = a

    spare = 16*1024*1024 - int(free.sum())
    todo = set(range(len(stamps)))
    out = []
    for i in sorted(todo, key=lambda k: -stamps[k][2]*stamps[k][3]):
        if i not in todo:
            continue
        best = [i]
        cost = 0
        for axis in (0, 1):
            line = [i]
            extra = 0
            for step in (1, -1):
                a = i
                while (b := nxt.get((a, axis, step))) in todo:
                    first, last = (stamps[a], stamps[b]) if step == 1 else (stamps[b], stamps[a])
                    start = first[axis]+first[axis+2]
                    end = last[axis]
                    if end-start > 96:
                        break
                    x, y, w, h, _ = first
                    gap = free[y:y+h, start:end] if axis == 0 else free[start:end, x:x+w]
                    if extra+gap.size > spare or not gap.all():
                        break
                    line.append(b)
                    extra += gap.size
                    a = b
            if len(line) > len(best) or (len(line) == len(best) and extra < cost):
                best, cost = line, extra
        x0, y0, w, h, paint = stamps[i]
        x1, y1 = x0+w, y0+h
        for j in best:
            x, y, w, h, _ = stamps[j]
            free[y:y+h, x:x+w] = False
            todo.remove(j)
            x0, y0 = min(x0, x), min(y0, y)
            x1, y1 = max(x1, x+w), max(y1, y+h)
        out.append([x0, y0, x1-x0, y1-y0, paint])
        spare -= cost

    restored = np.zeros_like(raster)
    for x, y, w, h, v in out:
        restored[y:y+h, x:x+w] = v
    np.testing.assert_array_equal(restored, raster)
    return out
