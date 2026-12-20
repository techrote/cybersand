#!/usr/bin/env python3
"""Versioned W3/W4 withdrawal witness v2 (P1 epic, 2026-12-19). Read-only.

usage: witness_w3w4_v2.py RUN_DIR [RUN_DIR ...]  (each holds wd_on/wd_sham/wd_off/wd_free[/wd_nograin].json)

The frozen gate (adjudicate_withdraw.py) is NOT changed; its W3/W4 verdicts stay
FAIL. This witness answers the same physical questions with measurements that
do not depend on the grid aperture or on the lane's sub-cell accumulator q.

Coordinates are down-positive (Godot y grows downwards).

Time: only accepted native rows count. Elapsed t after the withdrawal is
  (accepted native rows since the withdrawal) / (60 * segments).
Motion classes per accepted row (cargo):
  submitted  = Rapier's raw solver-phase pose differs from the previous final pose
  accepted   = native receipt committed (row present, interval accepted)
  moved      = final native pose differs from the previous final pose (> 1e-6)
  arrested   = native response for the cargo with rewind or arrest impulse
  rewound    = submitted but not moved (rewind true)
Only final (native) poses count as displacement; rewound motion never does.

W4v2 positional hang (independent of W3):
  displacements since the fork (the last native row before the withdrawal), so a
  static resting offset (e.g. the 0.057 arrest gap at 1 substep) is not a hang:
     d_support(t) = r_top(t) - r_top(fork)        receiver ACTUAL top
     d_ref(t)     = min(d_support(t), 0.5 g t^2)  rest on the support or fall freely
                                                  (grains, when present, transmit it)
     d_cargo(t)   = c_bottom(t) - c_bottom(fork)  final native pose only
     deficit(t)   = d_ref(t) - d_cargo(t)         > 0: the cargo hangs
  v0 = 0 (the stack is at rest at the withdrawal): conservative, the smallest
  expected fall.
  W4v2_abs PASS iff deficit <= TOUCH (0.05) on every accepted row of the horizon.
  W4v2_rel (attribution only, not a pass label for W4): coupled-arm max deficit
  minus the coupling-off control's max deficit (same build, same withdrawal).

W3v2 contact clear gap (independent of grains in the path aperture):
  clear row = first accepted row after the withdrawal at which the receiver's
  actual top is at least TOUCH below the grain layer's bottom, taken as the
  lower of its authoritative cell and its physical reference
  (max(cell_top, grain_top0 + d_ref) + 1; never the lane q) and below the cargo bottom, AND no grain
  above the receiver still has the receiver's mask in the cell below it.
  From the clear row on the coupling ledger ("pairs") must be flat, and every
  segment that begins clear (rows after the clear row) must carry zero direct
  impulse; the clear row's own receipt covers the contact before it cleared. W3v2 PASS iff a clear row exists and no load follows it.
  Liveness controls: the sham must never clear and must keep loading; the
  no-grain arm must clear.

Also reported, for comparison only: the lane q top (q_y/256 - 0.5) of the
highest grain under the cargo, which the 2026-12-19 matched sham shows to be an
accumulator (equal in the supported sham and the withdrawal arm), not a pose.
"""
import json, sys
from pathlib import Path

TOUCH = 0.05
VERSION = "w3w4-witness-v2"


def rows(d):
    s = int(d["withdraw_solver"])
    nat = [w for w in d["witness"] if w.get("phase") == "native"]
    sol = {int(w["solver"]): w for w in d["witness"] if w.get("phase") == "solver"}
    fork = [w for w in nat if int(w["solver"]) <= s][-1]
    return s, fork, [w for w in nat if int(w["solver"]) > s], sol


def analyse(path):
    d = json.loads(Path(path).read_text(encoding="utf-8"))
    seg = int(d["config"]["segments"]); g = float(d["gravity"][1]); cid = int(d["ids"]["cargo"])
    s, fork, nat, sol = rows(d)
    accepted_intervals = all(bool(p["interval"].get("accepted")) for p in d["post"])
    cx0, cx1 = int(fork["c_x"][0]), int(fork["c_x"][1]) + 1
    rx0, rx1 = int(fork["r_x"][0]), int(fork["r_x"][1]) + 1
    c0 = float(fork["c_bottom"]); r0 = float(fork["r_top"])
    under0 = [x for x in fork.get("rubble_motion", []) if cx0 <= int(x[0]) < cx1]
    grain_top0 = min(int(x[1]) for x in under0) if under0 else None
    receiver_mask = None
    if fork.get("rubble_motion"):
        receiver_mask = max(set(int(x[4]) for x in fork["rubble_motion"]), key=[int(x[4]) for x in fork["rubble_motion"]].count)
    out_rows, prev = [], fork
    clear_row = None; n = 0
    for w in nat:
        if w.get("receipt_reason", "").find("committed") < 0:
            continue
        n += 1; t = n / (60.0 * seg)
        ff = 0.5 * g * t * t
        r_top = float(w["r_top"]); cb = float(w["c_bottom"])
        grains = w.get("rubble_motion", [])
        under = [x for x in grains if cx0 <= int(x[0]) < cx1]
        d_support = r_top - r0                      # receiver actual top displacement since the fork
        d_ref = min(d_support, ff)                  # rest on the support or fall freely
        d_c = cb - c0                               # cargo final displacement since the fork
        deficit = d_ref - d_c
        if under:
            gt_ref = grain_top0 + d_ref if grain_top0 is not None else None
            cell_top = min(int(x[1]) for x in under)
            q_top = min(float(x[5][1]) / 256.0 - 0.5 for x in under) if all(len(x) > 5 and x[5] for x in under) else None
        else:
            gt_ref = None; cell_top = None; q_top = None
        cref = c0 + d_ref
        rs = sol.get(int(w["solver"]))
        resp = [q for q in w.get("responses", []) if int(q["id"]) == cid]
        moved = abs(cb - float(prev["c_bottom"])) > 1e-6
        submitted = rs is not None and abs(float(rs["c_bottom"]) - float(prev["c_bottom"])) > 1e-6
        rewound = any(bool(q.get("rewind")) for q in resp)
        arrested = rewound or any(float(q.get("arrest_impulse", 0.0)) != 0.0 for q in resp)
        # contact clear: receiver below the grain layer's physical bottom and the cargo
        # the lower of the authoritative grain cell and the physical reference
        layer_bottom = (max(gt_ref, cell_top) + 1.0) if (under and gt_ref is not None) else None
        above_r = [x for x in grains if rx0 <= int(x[0]) < rx1]
        mask_under = any(receiver_mask is not None and int(x[4]) == receiver_mask for x in above_r)
        sep = (r_top - layer_bottom) if layer_bottom is not None else (r_top - cb)
        is_clear = sep >= TOUCH and (r_top - cb) >= TOUCH and not mask_under
        if is_clear and clear_row is None:
            clear_row = len(out_rows)
        out_rows.append({"solver": int(w["solver"]), "t": round(t, 6), "r_top": r_top, "c_bottom": cb,
                         "c_bottom_raw": float(rs["c_bottom"]) if rs else None,
                         "cargo_vy_raw": float(resp[0]["before"][1]) if resp else float(w["c_v"][1]),
                         "cargo_vy_final": float(resp[0]["after"][1]) if resp else float(w["c_v"][1]),
                         "submitted": submitted, "moved": moved, "arrested": arrested, "rewound": rewound and not moved,
                         "grain_cell_top": cell_top, "grain_q_top": q_top, "grain_top_ref": gt_ref,
                         "cargo_ref": cref, "deficit": deficit, "receiver_sep": sep, "receiver_mask_under_grain": mask_under,
                         "clear": is_clear, "pairs": int(w.get("pairs", -1)), "direct_impulse": w.get("direct_impulse", [0, 0])})
        prev = w
    horizon_ok = accepted_intervals and n == len(nat) and n > 0
    dmax = max((r["deficit"] for r in out_rows), default=None)
    first_hang = next((r for r in out_rows if r["deficit"] > TOUCH), None)
    if clear_row is not None:
        after = out_rows[clear_row:]
        load_after = after[-1]["pairs"] - after[0]["pairs"]
        # segments that BEGIN clear: the clear row's own receipt covers contact before it cleared
        direct_after = sum(abs(float(v)) for r in after[1:] for v in r["direct_impulse"])
    else:
        load_after = direct_after = None
    return {"arm": Path(path).stem, "segments": seg, "withdraw_solver": s, "accepted_rows": n,
            "native_rows": len(nat), "horizon_complete": horizon_ok,
            "fork_grains_under_cargo": sorted([int(x[0]), int(x[1])] for x in under0),
            "fork": {"c_bottom": c0, "r_top": float(fork["r_top"]), "grain_cell_top": grain_top0, "pairs": int(fork.get("pairs", -1))},
            "W4v2": {"max_deficit": dmax, "first_hang_row": first_hang and {k: first_hang[k] for k in ("solver", "t", "deficit", "c_bottom", "cargo_ref", "r_top")},
                     "rows_hanging": sum(r["deficit"] > TOUCH for r in out_rows),
                     "rows_rewound": sum(r["rewound"] for r in out_rows), "rows_moved": sum(r["moved"] for r in out_rows),
                     "cargo_displacement": out_rows[-1]["c_bottom"] - c0 if out_rows else None,
                     "pass_abs": bool(horizon_ok and dmax is not None and dmax <= TOUCH)},
            "W3v2": {"clear_row": out_rows[clear_row]["solver"] if clear_row is not None else None,
                     "clear_t": out_rows[clear_row]["t"] if clear_row is not None else None,
                     "ledger_growth_after_clear": load_after, "direct_impulse_after_clear": direct_after,
                     "ledger_total_growth": (out_rows[-1]["pairs"] - int(fork.get("pairs", -1))) if out_rows else None,
                     "pass": bool(horizon_ok and clear_row is not None and load_after == 0 and direct_after == 0)},
            "rows": out_rows}


def main(dirs):
    report = {"version": VERSION, "touch": TOUCH, "runs": {}}
    for dd in dirs:
        arms = {}
        for name in ("wd_on", "wd_sham", "wd_off", "wd_free", "wd_nograin"):
            p = Path(dd) / f"{name}.json"
            if p.exists():
                arms[name] = analyse(p)
        on, off, sham, ng = (arms.get(k) for k in ("wd_on", "wd_off", "wd_sham", "wd_nograin"))
        checks = {
            "sham_never_clears": sham is not None and sham["W3v2"]["clear_row"] is None,
            "sham_keeps_loading": sham is not None and (sham["W3v2"]["ledger_total_growth"] or 0) > 0,
            "sham_no_false_hang": sham is not None and sham["W4v2"]["pass_abs"],
            "nograin_clears": ng is None or ng["W3v2"]["clear_row"] is not None,
            "nograin_no_hang": ng is None or ng["W4v2"]["pass_abs"],
        }
        rel = None
        matched = bool(on and off and on["fork_grains_under_cargo"] == off["fork_grains_under_cargo"] and on["fork_grains_under_cargo"])
        if matched:
            rel = on["W4v2"]["max_deficit"] - off["W4v2"]["max_deficit"]
        report["runs"][str(dd)] = {"controls_valid": all(checks.values()), "controls": checks,
                                   "W4v2_rel_on_minus_off": rel, "off_control_matched": matched,
                                   "arms": {k: {kk: v[kk] for kk in v if kk != "rows"} for k, v in arms.items()},
                                   "rows": {k: v["rows"] for k, v in arms.items()}}
    return report


if __name__ == "__main__":
    rep = main([a for a in sys.argv[1:] if not a.startswith("--")])
    full = "--rows" in sys.argv
    if not full:
        for r in rep["runs"].values():
            r.pop("rows")
    print(json.dumps(rep, indent=1))
