#!/usr/bin/env python3
"""SC-2 sub-cell withdrawal comparison (frozen 2026-12-18 before the SC-2 build).
usage: readout_subcell.py SA1_S8 SA1_S4 SA1_S1 SC2_S8 SC2_S4 SC2_S1
Each directory holds wd_on, wd_sham, wd_off, wd_free (release-arms-s* for SA-1,
subcell-release-s* for SC-2) traced with grain q (trace entry index 5).
Rows: native witness rows after the withdrawal, until the receiver leaves the
support row (vacancy_v2). Grains under the cargo's x-range at withdrawal.
  grain true top  = q_y/256 - 0.5           (cell box offset by the lane q)
  follow gap      = cargo bottom - min grain true top  (>0: cargo above grains)
  overlap         = most negative follow gap (penetration of a grain's true box)
  stack error     = (cb0 + 0.5 a_s t^2) - cargo bottom, a_s = (32 g_r + 8*60)/40
Per arm (wd_on, wd_free) and substep: max stack error and max follow gap during
the hold, minimum follow gap, cargo vy and stack vy at vacancy_v2, ledger at
withdrawal / vacancy / end, grain serials, and the row grains first leave row0.
SC-2 PASS (withdrawal) needs at every substep, both arms:
  G1 no overlap: minimum follow gap >= -0.01;
  G2 hang reduced: SC-2 max stack error < SA-1 max stack error;
  G3 grain custody: same 8 serials every row; no grain below row0 before
     vacancy_v2 (grains never enter the receiver's row early);
  G4 no load after withdrawal: ledger constant from withdrawal to the end;
plus W0-W2 and W5 of adjudicate_withdraw.py and W6/W8 of readout_release.py.
W3/W4 (original thresholds) and W7v2 are reported as they fall."""
import io, contextlib, json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import adjudicate_withdraw as aw  # noqa: E402
import readout_release as rr  # noqa: E402


def load(d, a):
    return json.loads((Path(d) / f"{a}.json").read_text(encoding="utf-8"))


def measure(r):
    s = int(r["withdraw_solver"]); seg = int(r["config"].get("segments", 8))
    rows = [w for w in r["witness"] if w.get("phase") == "native" and int(w["solver"]) > s]
    w0 = next(w for w in reversed(r["witness"]) if w.get("phase") == "native" and int(w["solver"]) <= s)
    cx0, cx1 = int(w0["c_x"][0]), int(w0["c_x"][1]) + 1; cb0 = float(w0["c_bottom"])
    under = lambda w: [g for g in w.get("rubble_motion", []) if cx0 <= int(g[0]) < cx1]
    row0 = min(int(g[1]) for g in under(w0)); serials = sorted(g[3] for g in under(w0))
    vac = next((i for i, w in enumerate(rows) if float(w["r_top"]) >= row0 + 2), len(rows) - 1)
    g_r = float(r["gravity"][1]); a_s = (32 * g_r + 8 * 60.0) / 40
    errs, gaps, early = [], [], False
    for i, w in enumerate(rows[:vac + 1]):
        t = (i + 1) / (seg * 60.0)
        gs = under(w)
        tops = [float(g[5][1]) / 256.0 - 0.5 for g in gs if len(g) > 5 and g[5]]
        if tops: gaps.append(float(w["c_bottom"]) - min(tops))
        errs.append(cb0 + 0.5 * a_s * t * t - float(w["c_bottom"]))
        if i < vac and any(int(g[1]) > row0 for g in gs): early = True
    custody = all(sorted(g[3] for g in w.get("rubble_motion", []) if g[3] in serials) == serials for w in rows)
    led = [int(w.get("pairs", -1)) for w in rows]
    t_v = (vac + 1) / (seg * 60.0)
    return {"hold_rows": vac, "max_stack_error": max(errs) if errs else None, "max_follow_gap": max(gaps) if gaps else None,
            "min_follow_gap": min(gaps) if gaps else None, "q_traced": bool(gaps),
            "cargo_vy_at_vacancy": float(rows[vac]["c_v"][1]), "stack_vy_at_vacancy": a_s * t_v,
            "cargo_drop_at_vacancy": float(rows[vac]["c_bottom"]) - cb0, "stack_drop_at_vacancy": 0.5 * a_s * t_v * t_v,
            "ledger": [int(r.get("withdraw_ledger_total", -1)), led[vac], led[-1]], "grains": len(serials),
            "custody": custody and len(serials) == 8, "grains_enter_early": early}


def main(*dirs):
    sa, sc = dirs[:3], dirs[3:]
    out = {"sa1": {}, "sc2": {}, "checks": {}}
    for seg, a, c in zip((8, 4, 1), sa, sc):
        for name, d in (("sa1", a), ("sc2", c)):
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                aw.main(d)
            w05 = json.loads(buf.getvalue())
            arms = {x: measure(load(d, x)) for x in ("wd_on", "wd_free")}
            rel = {x: rr.arm(load(d, x)) for x in ("wd_on", "wd_free", "wd_sham")}
            out[name][seg] = {"W0_W5": {"result": w05["result"], "failed": w05["failed"], "checks": w05["checks"]},
                              "arms": arms, "W6": rel["wd_on"]["clear_gap"] is not None and rel["wd_on"]["ledger"]["withdraw"] == rel["wd_on"]["ledger"]["end"],
                              "W7v2": all(rel[x]["release"] == rel[x]["vacancy_v2"] and rel[x]["mask_consistent_before_vacancy"] for x in ("wd_on", "wd_free")),
                              "W8": all(rel[x]["custody"]["intact"] for x in ("wd_on", "wd_free", "wd_sham"))}
        A, C = out["sa1"][seg]["arms"], out["sc2"][seg]["arms"]; W = out["sc2"][seg]["W0_W5"]["checks"]
        ck = out["checks"]
        ck[f"G1_no_overlap_s{seg}"] = all(C[x]["q_traced"] and C[x]["min_follow_gap"] >= -0.01 for x in C)
        ck[f"G2_hang_reduced_s{seg}"] = all(C[x]["max_stack_error"] < A[x]["max_stack_error"] for x in C)
        ck[f"G3_grain_custody_s{seg}"] = all(C[x]["custody"] and not C[x]["grains_enter_early"] for x in C)
        ck[f"G4_no_load_after_withdrawal_s{seg}"] = all(C[x]["ledger"][0] == C[x]["ledger"][2] for x in C)
        ck[f"W0_W2_W5_s{seg}"] = all(W[k] for k in W if not k.startswith(("W3", "W4")))
        ck[f"W6_s{seg}"] = out["sc2"][seg]["W6"]; ck[f"W8_s{seg}"] = out["sc2"][seg]["W8"]
    failed = [k for k, v in out["checks"].items() if not v]
    out["result"] = "PASS" if not failed else "HOLD"; out["failed"] = failed
    print(json.dumps(out, indent=1, default=str))


if __name__ == "__main__":
    main(*sys.argv[1:7])
