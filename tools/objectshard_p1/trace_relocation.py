#!/usr/bin/env python3
"""Frozen readout of the P1 relocation-decision diagnostic matrix (2026-12-18).

usage: trace_relocation.py RUNDIR > readout.json

RUNDIR holds one receipt per arm of docs/audits/objectshard-p1-relocation-
2026-12-18/diag-arms.json (probe_object_shard_p1_rubble.gd with
trace_relocations). Diagnostic only: it scores nothing and grants nothing.

Per arm:
  ejected          any native witness row with fewer than 4 path rubble cells
                   (the K7 floor) within the 4 traced lift intervals
  first_eject      the first such row (solver step)
  eject_moves      relocation rows of that segment whose source is a path
                   cell (row 165/166, x 248..263): source, destination, signed
                   normal, distance, chain axis, alignment |axis . normal|
  near_tangential  every ejecting move has alignment < 0.05 at distance 8
                   (the opt-in contact-arrest reach)
  pose_held        pose arms only: cargo rotation at the first post-fork native
                   row within 5e-4 rad of the requested rotation
Interpretation (fixed before any run):
  angle_necessary  fs ejects; fs_pose_mc held its pose and does not eject
  spin_necessary   fs ejects; fs_despin does not eject
  angle_sufficient mc_pose_fs held its pose and ejects
  spin_sufficient  mc_spin ejects
  correction_site  "relocation_law" if fs's ejecting move is near-tangential;
                   else "coupled_landing" if spin is necessary; else "hold"
"""
import json, sys
from pathlib import Path

FLOOR = 4


def path_cell(x, y):
    return y in (165, 166) and 248 <= x <= 263


def arm(path):
    d = json.loads(path.read_text())
    ev = d.get("evidence", d)
    cfg = ev.get("config", {})
    native = [w for w in ev.get("witness", []) if w.get("phase") == "native"]
    out = {"classification": ev.get("classification"), "fork_pose_set": ev.get("fork_pose_set"),
           "fork_spin_command": ev.get("fork_spin_command"), "native_rows": len(native)}
    out["rotation_trace"] = [[w["solver"], round(w["c_pose"][2], 7), round(w["c_v"][2], 6), w.get("rubble_cells")]
                             for w in native if "c_pose" in w]
    if "fork_cargo_pose" in cfg and native and "c_pose" in native[0]:
        out["pose_held"] = abs(native[0]["c_pose"][2] - float(cfg["fork_cargo_pose"][2])) <= 5e-4
    moves = []
    for w in native:
        rel = [m for m in w.get("relocations", []) if path_cell(m[1], m[2])]
        if rel:
            moves.append({"solver": w["solver"], "count": len(rel),
                          "deltas": sorted({(m[3] - m[1], m[4] - m[2]) for m in rel}),
                          "normals": sorted({(round(m[5], 6), round(m[6], 6)) for m in rel})})
    out["path_moves"] = moves
    eject = next((w for w in native if int(w.get("rubble_cells", 99)) < FLOOR), None)
    out["ejected"] = eject is not None
    out["min_path_cells"] = min((int(w.get("rubble_cells", 99)) for w in native), default=None)
    if eject is not None:
        out["first_eject"] = eject["solver"]
        em = []
        for m in eject.get("relocations", []):
            if not path_cell(m[1], m[2]):
                continue
            dx, dy = m[3] - m[1], m[4] - m[2]
            dist = max(abs(dx), abs(dy))
            ax = ((dx > 0) - (dx < 0), (dy > 0) - (dy < 0))
            em.append({"serial": m[0], "from": [m[1], m[2]], "to": [m[3], m[4]], "normal": [m[5], m[6]],
                       "fraction": m[7], "impulse": [m[8], m[9]], "owner": m[10], "distance": dist,
                       "axis": ax, "alignment": abs(ax[0] * m[5] + ax[1] * m[6])})
        out["eject_moves"] = em
        out["eject_responses"] = eject.get("responses", [])
        out["eject_cargo_pose"] = eject.get("c_pose")
        prev = [w for w in native if w["solver"] < eject["solver"]]
        out["pre_eject_cargo_pose"] = prev[-1].get("c_pose") if prev else ev.get("fork", {}).get("cargo")
        out["pre_eject_cargo_v"] = prev[-1].get("c_v") if prev else None
        out["near_tangential"] = bool(em) and all(m["alignment"] < 0.05 and m["distance"] == 8 for m in em)
    return out


def main():
    run = Path(sys.argv[1])
    arms = {p.stem: arm(p) for p in sorted(run.glob("*.json"))
            if not p.name.endswith(".args.json") and p.name not in ("run-summary.json", "readout.json")}
    g = lambda a, k: arms.get(a, {}).get(k)
    fs_ej = bool(g("fs", "ejected"))
    interp = {
        "angle_necessary": fs_ej and bool(g("fs_pose_mc", "pose_held")) and not g("fs_pose_mc", "ejected"),
        "spin_necessary": fs_ej and not g("fs_despin", "ejected"),
        "angle_sufficient": bool(g("mc_pose_fs", "pose_held")) and bool(g("mc_pose_fs", "ejected")),
        "spin_sufficient": bool(g("mc_spin", "ejected")),
        "mechanism_near_tangential": bool(g("fs", "near_tangential")),
    }
    interp["correction_site"] = ("relocation_law" if interp["mechanism_near_tangential"] else
                                 "coupled_landing" if interp["spin_necessary"] else "hold")
    print(json.dumps({"schema": "cybersand.p1-relocation-trace.v1", "run": str(run), "arms": arms,
                      "interpretation": interp}, indent=1))


if __name__ == "__main__":
    main()
