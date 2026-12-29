#!/usr/bin/env python3
"""P1 transit prototype readout (s8 wd_free). Read-only.

usage: readout_transit.py RUN_DIR [STOCK_REFERENCE_JSON]

RUN_DIR holds wd_free_t1 (transit on at the fork), wd_free_t0 (switch set off at the
fork) and wd_free_stock (no transit key). STOCK_REFERENCE_JSON: the unchanged-DLL
epic-q-s8/wd_free.json, for off parity.

Per accepted native row after the withdrawal (t1):
  cargo final bottom and whether it moved (rewound motion never counts);
  committed transit records (serial, anchor, drop) from the probe's status;
  footprint top per grain = anchor_y + drop (anchor_y alone where a grain has no
  record matching its current anchor); footprint gap = min over the cargo's columns
  of footprint top - cargo bottom at that column (the cargo's bottom edge from its
  lowest point and rotation); down-positive, < -0.05 means penetration;
  conservation: the fork's 8 serials, one cell each, every row; every transit record
  matches its serial's lane anchor cell.
Checks:
  P0 off parity: t0 and stock witness rows equal the reference (all fields of the
     reference row; new fields only may be added).
  M1 cargo moves (accepted native bottom) before the stock first move.
  C1 conservation every row; C2 records consistent with anchors.
  G1 footprint gap never below -0.05 (no penetration) and report its maximum.
  L1 W3v2 (no load after a verified clear gap) and W4v2 from witness_w3w4_v2.
"""
import importlib.util, json, math, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("w2", HERE.parent / "witness_w3w4_v2.py")
W2 = importlib.util.module_from_spec(spec); spec.loader.exec_module(W2)
TOUCH = 0.05


def load(p):
    return json.loads(Path(p).read_text(encoding="utf-8"))


def native_after(d):
    s = int(d["withdraw_solver"])
    nat = [w for w in d["witness"] if w.get("phase") == "native"]
    fork = [w for w in nat if int(w["solver"]) <= s][-1]
    return fork, [w for w in nat if int(w["solver"]) > s]


def parity(ref, run):
    a = [w for w in ref["witness"]]; b = [w for w in run["witness"]]
    if len(a) != len(b):
        return False, f"rows {len(a)} vs {len(b)}"
    for i, (x, y) in enumerate(zip(a, b)):
        for k, v in x.items():
            if y.get(k) != v:
                return False, f"witness[{i}].{k}"
    return True, None


def first_move(d):
    fork, rows = native_after(d)
    c0 = float(fork["c_bottom"])
    for w in rows:
        if float(w["c_bottom"]) - c0 > 1e-6:
            return int(w["solver"])
    return None


def analyse_on(d):
    fork, rows = native_after(d)
    c0 = float(fork["c_bottom"])
    cx0, cx1 = int(fork["c_x"][0]), int(fork["c_x"][1]) + 1
    base = sorted(str(x[3]) for x in fork.get("rubble_motion", []))
    out, bad_c, bad_rec, gmax, gmin = [], [], [], None, None
    for w in rows:
        grains = w.get("rubble_motion", [])
        serials = [str(x[3]) for x in grains]; cells = [(int(x[0]), int(x[1])) for x in grains]
        if sorted(serials) != base or len(set(cells)) != len(cells):
            bad_c.append(int(w["solver"]))
        anchor = {str(x[3]): (int(x[0]), int(x[1])) for x in grains}
        recs = (w.get("transit") or {}).get("records", [])
        drop, stale = {}, 0
        for r in recs:
            ser, x, y, dr = str(int(r[0])), int(r[1]), int(r[2]), float(r[3])
            if anchor.get(ser) != (x, y):
                # Committed before this tick's stock lane relocation; ended at the
                # next staging and rejected by every consumer's anchor/witness check.
                stale += 1; bad_rec.append((int(w["solver"]), ser)); continue
            drop[ser] = dr
        under = [x for x in grains if cx0 <= int(x[0]) < cx1]
        top = min((int(x[1]) + drop.get(str(x[3]), 0.0) for x in under), default=None)
        cb = float(w["c_bottom"])
        # The witness gives the cargo's lowest point; a tilted cargo is lower on the
        # side its rotation tips down (y-down, +rotation: right side). Per column:
        rot = float(w["c_pose"][2]); xl, xr = float(w["c_x"][0]), float(w["c_x"][1])
        low_x = xr if rot > 0 else xl
        col_gaps = [int(x[1]) + drop.get(str(x[3]), 0.0) - (cb - abs(math.tan(rot)) * abs(low_x - (int(x[0]) + .5)))
                    for x in under if xl <= int(x[0]) + .5 <= xr]
        gap = min(col_gaps) if col_gaps else ((top - cb) if top is not None else None)
        rx0, rx1 = int(w["r_x"][0]), int(w["r_x"][1]) + 1
        above = [x for x in grains if rx0 <= int(x[0]) < rx1]
        lowest = max((int(x[1]) + 1 + drop.get(str(x[3]), 0.0) for x in above), default=None)
        r_top = float(w["r_top"])
        clear = (lowest is None or r_top - lowest >= TOUCH) and r_top - cb >= TOUCH
        if gap is not None:
            gmax = gap if gmax is None else max(gmax, gap)
            gmin = gap if gmin is None else min(gmin, gap)
        st = w.get("transit") or {}
        out.append({"solver": int(w["solver"]), "c_bottom": cb, "d_cargo": cb - c0, "footprint_top": top,
                    "footprint_gap": gap, "records": len(recs), "max_drop": max(drop.values(), default=0.0),
                    "commits": st.get("commits"), "discards": st.get("discards"), "guard": st.get("guard_admissions"),
                    "hits": st.get("footprint_hits"), "pairs": w.get("pairs"), "receipt": w.get("receipt_reason"),
                    "stale_records": stale, "receiver_clear_of_footprints": clear,
                    "direct": sum(abs(float(v)) for v in w.get("direct_impulse", [0, 0]))})
    first_clear = next((i for i, r in enumerate(out) if r["receiver_clear_of_footprints"]), None)
    w3t = None
    if first_clear is not None:
        after = out[first_clear:]
        w3t = {"clear_solver": after[0]["solver"], "ledger_growth": after[-1]["pairs"] - after[0]["pairs"],
               "direct_after": sum(r["direct"] for r in after[1:])}
        w3t["pass"] = w3t["ledger_growth"] == 0 and w3t["direct_after"] == 0
    stale_rows = sorted({s for s, _ in bad_rec})
    return out, {"C1_conservation": not bad_c, "C1_first_bad": bad_c[:3],
                 "C2_stale_record_rows": stale_rows, "C2_stale_records": len(bad_rec),
                 "W3t_clear_gap_no_load": w3t, "G1_no_penetration": gmin is None or gmin >= -TOUCH,
                 "footprint_gap_min": gmin, "footprint_gap_max": gmax}


def main(run, ref=None):
    run = Path(run)
    on, t0, stock = (load(run / f"{n}.json") for n in ("wd_free_t1", "wd_free_t0", "wd_free_stock"))
    rep = {"version": "transit-readout-v1", "classification": {n: load(run / f"{n}.json").get("classification") for n in ("wd_free_t1", "wd_free_t0", "wd_free_stock")},
           "transit_set": on.get("transit_set"), "transit_set_t0": t0.get("transit_set")}
    if ref:
        r = load(ref)
        rep["P0_parity_t0"], rep["P0_parity_t0_where"] = parity(r, t0)
        rep["P0_parity_stock"], rep["P0_parity_stock_where"] = parity(r, stock)
    rows, checks = analyse_on(on)
    rep.update(checks)
    rep["first_move_stock"] = first_move(stock); rep["first_move_t1"] = first_move(on)
    rep["M1_moves_before_stock"] = rep["first_move_t1"] is not None and (rep["first_move_stock"] is None or rep["first_move_t1"] < rep["first_move_stock"])
    for name, d in (("t1", on), ("stock", stock)):
        a = W2.analyse(run / f"wd_free_{'t1' if name == 't1' else 'stock'}.json")
        rep[f"W4v2_{name}"] = a["W4v2"]; rep[f"W3v2_{name}"] = a["W3v2"]
    rep["rows_t1"] = rows
    print(json.dumps(rep, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:3])
