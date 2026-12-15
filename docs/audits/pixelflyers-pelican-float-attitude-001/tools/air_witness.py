"""Independent hydrostatic witness for the Pelican (no simulator forces used).
From the report's actual structure cells (48x24 grid, material id != 0 is solid)
and the rig's actual mass and local COM (from the logged coupling rows), find the
quasi-static equilibrium of a 2D body floating on a flat Water surface whose
buoyancy is rho*g*(submerged solid area) - the model's own displaced-solid law
(no trapped air). Equilibrium: submerged area = m/rho, and the centre of buoyancy
lies on the vertical through the COM. Godot axes: y down, positive angle clockwise.
Grid-to-body mapping is tested against the snapshot collision rectangles."""
import json, math, sys
RHO = 0.02; SUB = 4
def load(path, case):
    r = json.load(open(path)); c = [x for x in r["cases"] if x["id"] == case][0]
    s = c["current_structure"]; w, h = int(s["size"][0]), int(s["size"][1]); cells = s["cells"]
    if isinstance(cells, str): cells = json.loads(cells)  # PackedByteArray serialised as text
    rects = s["collision_rects"]
    if isinstance(rects, str): s["collision_rects"] = rects = json.loads(rects.replace("(", "[").replace(")", "]"))
    i = {k: n for n, k in enumerate(c["history_columns"])}; row = c["history"][400]
    return c, s, w, h, cells, row[i["mass"]], (row[i["local_com_x"]], row[i["local_com_y"]])
def points(s, w, h, cells, ox, oy):
    P = []
    for r in range(h):
        for q in range(w):
            if cells[r*w+q] == 0: continue
            for a in range(SUB):
                for b in range(SUB):
                    P.append((q - ox + (a+.5)/SUB, r - oy + (b+.5)/SUB))
    return P
def check_mapping(s, w, h, cells, ox, oy):
    # every collision rectangle must cover only solid cells under the mapping
    bad = 0
    for rc in s["collision_rects"]:
        cx, cy = rc["center"]; sx, sy = rc["size"]
        for x in range(int(cx-sx/2), int(cx+sx/2)):
            for y in range(int(cy-sy/2), int(cy+sy/2)):
                q, r = x+ox, y+oy
                if not (0 <= q < w and 0 <= r < h) or cells[r*w+q] == 0: bad += 1
    return bad
def equilibrium(P, m, com, dA):
    target = m/RHO
    best = None
    for k in range(-1570, 1571, 2):
        th = k/1000; c, sn = math.cos(th), math.sin(th)
        # world-relative coords with COM at origin, rotated
        W = [((x-com[0])*c-(y-com[1])*sn, (x-com[0])*sn+(y-com[1])*c) for x, y in P]
        ys = sorted(p[1] for p in W)  # y down: submerged = y > surface
        n = int(round(target/dA)); n = min(n, len(ys))
        if n <= 0: continue
        surf = ys[len(ys)-n]
        sub = [p for p in W if p[1] >= surf]
        xb = sum(p[0] for p in sub)/len(sub)
        mom = xb  # buoyancy (upward) at xb about COM: torque sign ~ -xb in y-down/clockwise frame
        if best is not None and best[1]*mom < 0:
            # zero crossing between previous and current angle; check stability (righting: dmom/dth < 0 => restoring)
            yield (th, best[1], mom, surf)
        best = (th, mom)
if __name__ == "__main__":
    path = sys.argv[1]
    for case in ["intact_float", "damaged_float", "heavy_ballast"]:
        c, s, w, h, cells, m, com = load(path, case)
        for ox, oy in [(24, 12)]:
            bad = check_mapping(s, w, h, cells, ox, oy)
            P = points(s, w, h, cells, ox, oy); dA = 1/(SUB*SUB)
            eqs = [(round(th, 3), "stable" if m1 > m0 else "unstable") for th, m0, m1, surf in equilibrium(P, m, com, dA)]
            print(f"{case:14} m={m:.3f} com=({com[0]:.2f},{com[1]:.2f}) solid={len(P)*dA:.0f} need={m/RHO:.0f} mapping_bad={bad} equilibria(rad)={eqs}")
