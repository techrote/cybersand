#!/usr/bin/env python3
"""P1 withdrawal release readout and gate v2 (frozen 2026-12-18 before any run).

usage: readout_release.py DIR_S8 DIR_S4 DIR_S1 DIR_SHARED
Each DIR_S* holds wd_on, wd_sham, wd_off, wd_free of release-arms-s{8,4,1}.json;
DIR_SHARED the same arms with shared60 (Rapier and grains both at 60).
W0-W5: adjudicate_withdraw.py unchanged on each substep directory.
Per arm, rows = native witness rows after the withdrawal; grains = traced M5
cells with x in the cargo's x-range at withdrawal ([cx0, cx1)).
  actual_gap   first row where the receiver's actual top exceeds the bottom of
               every grain (grain_y + 1): the receiver no longer touches them.
  vacancy      first row where no grain has the receiver's mask in the cell
               directly below it (positive-area raster vacated).
  release      first row where the cargo bottom is >= 0.01 below its value
               at the withdrawal.
  clear_gap    first row where every grain is >= 1.0 cell above the
               receiver's actual top and none has the receiver mask below.
W6 wd_on: clear_gap exists and the coupling ledger total never changes from
   the withdrawal to the last row.
W7 wd_on and wd_free: release == vacancy (released at the earliest legal row;
   never before the receiver leaves the row).
W7v2 (checker fix, separate commit): release == vacancy_v2, the first row where
   the receiver's actual top reaches the grains' original row + 2, and until then
   every grain in that row has the receiver's own mask id (from before the
   withdrawal) directly below it.
W8 every coupled withdrawal arm: the same 8 grain serials in every row and no
   grain moves up or more than 8 cells in one row.
W9 measurement only (no pass label): cargo vy at release against free fall
   g_r t and the stack value (m_C g_r + 8 g_n)/(m_C + 8) t, with t the time
   from the withdrawal; cargo position lag at release against the stack.
"""
import io, contextlib, json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import adjudicate_withdraw as aw  # noqa: E402


def load(d, a):
    p = Path(d) / f"{a}.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def arm(r):
    s = int(r["withdraw_solver"]); seg = int(r["config"].get("segments", 8))
    rid = r["ids"]["receiver"]
    rows = [w for w in r["witness"] if w.get("phase") == "native" and int(w["solver"]) > s]
    w0 = next(w for w in reversed(r["witness"]) if w.get("phase") == "native" and int(w["solver"]) <= s)
    cx0, cx1 = int(w0["c_x"][0]), int(w0["c_x"][1]) + 1
    cb0 = float(w0["c_bottom"])
    def grains(w):
        return [g for g in w.get("rubble_motion", []) if cx0 <= int(g[0]) < cx1]
    out = {"segments": seg, "rows": len(rows), "withdraw_solver": s}
    def first(pred):
        return next((i for i, w in enumerate(rows) if pred(w)), None)
    out["actual_gap"] = first(lambda w: grains(w) and all(float(w["r_top"]) > int(g[1]) + 1 for g in grains(w)))
    out["vacancy"] = first(lambda w: grains(w) and all(int(g[4]) != rid for g in grains(w)))
    # W7 checker v2 (separate fix, 2026-12-18): g[4] is a rigid MASK id, never
    # the receiver's shard id, so the frozen "vacancy" above is always row 0.
    # The receiver's mask id is the one under the grains before withdrawal;
    # positive-area rasterisation vacates the support row (grain row + 1)
    # exactly when the receiver's actual top reaches grain row + 2.
    row0 = min((int(g[1]) for g in grains(w0)), default=None)
    masks0 = {int(g[4]) for g in grains(w0)}
    out["receiver_mask_id"] = next(iter(masks0)) if len(masks0) == 1 else None
    out["vacancy_v2"] = first(lambda w: row0 is not None and float(w["r_top"]) >= row0 + 2)
    vac = out["vacancy_v2"]
    out["mask_consistent_before_vacancy"] = (out["receiver_mask_id"] not in (None, 0) and vac is not None and all(
        all(int(g[4]) == out["receiver_mask_id"] for g in grains(w) if int(g[1]) == row0) for w in rows[:vac]))
    out["release"] = first(lambda w: float(w["c_bottom"]) >= cb0 + 0.01)
    out["clear_gap"] = first(lambda w: grains(w) and all(float(w["r_top"]) - (int(g[1]) + 1) >= 1.0 and int(g[4]) != rid for g in grains(w)))
    ledger = [int(w.get("pairs", -1)) for w in rows]
    out["ledger"] = {"withdraw": int(r.get("withdraw_ledger_total", -1)), "release": ledger[out["release"]] if out["release"] is not None else None,
                     "clear_gap": ledger[out["clear_gap"]] if out["clear_gap"] is not None else None, "end": ledger[-1] if ledger else None}
    serials0 = sorted(g[3] for g in grains(w0))
    allg = lambda w: {g[3]: int(g[1]) for g in w.get("rubble_motion", [])}
    custody_ok, max_step, prev = True, 0, {g[3]: int(g[1]) for g in grains(w0)}
    for w in rows:
        cur = allg(w)
        if not set(serials0) <= set(cur): custody_ok = False; break
        for k in serials0:
            d = cur[k] - prev[k]; max_step = max(max_step, abs(d))
            if d < 0: custody_ok = False
        prev = {k: cur[k] for k in serials0}
    out["custody"] = {"serials": len(serials0), "intact": custody_ok and len(serials0) == 8, "max_row_step": max_step}
    g_r = float(r["gravity"][1]); g_n = 60.0; mC = 32.0
    if out["release"] is not None:
        w = rows[out["release"]]; t = (out["release"] + 1) / (seg * 60.0)
        stack = (mC * g_r + 8 * g_n) / (mC + 8)
        out["W9"] = {"t": t, "cargo_vy": float(w["c_v"][1]), "free_fall_vy": g_r * t, "stack_vy": stack * t,
                     "cargo_drop": float(w["c_bottom"]) - cb0, "stack_drop": 0.5 * stack * t * t,
                     "hold_rows": out["release"], "rtop_at_release": float(w["r_top"])}
    return out


def main(s8, s4, s1, shared):
    dirs = {8: s8, 4: s4, 1: s1}
    res = {"substeps": {}, "shared": {}}
    ck = {}
    for seg, d in dirs.items():
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            aw.main(d)
        w05 = json.loads(buf.getvalue())
        arms = {a: arm(load(d, a)) for a in ("wd_on", "wd_free", "wd_sham", "wd_off")}
        res["substeps"][seg] = {"W0_W5": w05, "arms": arms}
        on, fr = arms["wd_on"], arms["wd_free"]
        ck[f"W0_W5_s{seg}"] = w05["result"] == "PASS"
        ck[f"W6_clear_gap_flat_ledger_s{seg}"] = on["clear_gap"] is not None and on["ledger"]["withdraw"] == on["ledger"]["end"]
        ck[f"W7_earliest_legal_release_s{seg}"] = all(x["release"] is not None and x["release"] == x["vacancy"] for x in (on, fr))
        ck[f"W7v2_earliest_legal_release_s{seg}"] = all(x["release"] is not None and x["release"] == x["vacancy_v2"]
                                                       and x["mask_consistent_before_vacancy"] for x in (on, fr))
        ck[f"W8_grain_custody_s{seg}"] = all(arms[a]["custody"]["intact"] and arms[a]["custody"]["max_row_step"] <= 8 for a in ("wd_on", "wd_free", "wd_sham"))
    for a in ("wd_on", "wd_free", "wd_sham", "wd_off"):
        r = load(shared, a)
        res["shared"][a] = arm(r) if r and "withdraw_solver" in r else {"classification": r.get("classification") if r else None}
    failed = [k for k, v in ck.items() if not v]
    print(json.dumps({"result": "PASS" if not failed else "HOLD", "failed": failed, "checks": ck, "readout": res}, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:5])
