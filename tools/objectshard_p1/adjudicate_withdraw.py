#!/usr/bin/env python3
"""P1 phase 3: support withdrawal under load (frozen 2026-12-18 before any run).

usage: adjudicate_withdraw.py RUNDIR   (arms of withdraw-arms.json, one build)
The coupled stack (cargo on 8 rubble cells on the receiver) rests on the floor.
At post interval 4, before stepping, the floor support group is withdrawn
(gallery support removal, native receipt), then the receiver is pulled down at
2x its weight (wd_on, wd_off, wd_sham) or left to fall (wd_free).

W0 one build/probe; every arm RECORDED_NOT_ADJUDICATED (no held interval).
W1 wd_on/wd_off/wd_free: removal committed with a native receipt, and the
   floor cells under the receiver (x 248..263, y 170..171) hold no Wall before
   the next step.
W2 wd_on falls on accepted steps: receiver dy >= 2 and cargo dy >= 1 from the
   withdrawal to the last post row.
W3 wd_on no stale load: verified gap = first native row after withdrawal with
   0 rubble cells in the cargo-receiver path and shape gap >= 1.0. It exists,
   and from that row on the coupling ledger total never increases.
W4 wd_on the cargo is not held after the verified gap: its vy (y down) rises by
   at least 0.5 g dt over the remaining post rows.
W5 wd_sham: removal committed, receiver and cargo |dy| <= 0.05, load path held
   in every row (rubble >= 1, gap >= 0.5, no direct impulse), and the ledger
   keeps growing (resting load still delivered).
Reported only: wd_off and wd_free kinematics and ledger.
"""
import json, sys
from pathlib import Path


def load(d, a):
    return json.loads((Path(d) / f"{a}.json").read_text(encoding="utf-8"))


def after(r):
    s = int(r.get("withdraw_solver", 1 << 60))
    return [w for w in r.get("witness", []) if w.get("phase") == "native" and int(w["solver"]) > s]


def dy(r, who):
    k = int(r["config"]["withdraw_at"])
    return float(r["post"][-1][who]["y"]) - float(r["post"][k - 1][who]["y"])


def floor_clear(r):
    g = r.get("withdraw_gap", {})
    return bool(r.get("withdraw", {}).get("committed")) and g.get("wall_count", 1) == 0


def main(d):
    A = {a: load(d, a) for a in ("wd_on", "wd_off", "wd_sham", "wd_free")}
    ck, notes = {}, {}
    ck["W0_one_build_all_recorded"] = (len({(r["native_sha"], r["probe_sha"]) for r in A.values()}) == 1
                                       and all(r.get("classification") == "RECORDED_NOT_ADJUDICATED" for r in A.values()))
    ck["W1_removal_committed_floor_clear"] = all(floor_clear(A[a]) for a in ("wd_on", "wd_off", "wd_free"))
    on = A["wd_on"]
    notes["dy"] = {a: {"receiver": dy(r, "receiver"), "cargo": dy(r, "cargo")} for a, r in A.items() if "post" in r}
    ck["W2_falls_on_accepted_steps"] = notes["dy"]["wd_on"]["receiver"] >= 2 and notes["dy"]["wd_on"]["cargo"] >= 1
    rows = after(on)
    gap_i = next((i for i, w in enumerate(rows) if int(w.get("rubble_cells", 1)) == 0 and float(w["gap"]) >= 1.0), None)
    notes["verified_gap_solver"] = rows[gap_i]["solver"] if gap_i is not None else None
    if gap_i is not None:
        totals = [int(w.get("pairs", -1)) for w in rows[gap_i:]]
        notes["ledger_at_gap_and_end"] = [totals[0], totals[-1]]
        ck["W3_no_load_after_verified_gap"] = all(t == totals[0] for t in totals)
        g = float(on["gravity"][1]); vy = [float(w["c_v"][1]) for w in rows[gap_i:]]
        dt = (len(vy) - 1) / (8 * 60.0)
        notes["cargo_dvy_after_gap"] = [vy[-1] - vy[0], 0.5 * g * dt]
        ck["W4_cargo_not_held"] = len(vy) > 8 and vy[-1] - vy[0] >= 0.5 * g * dt
    else:
        ck["W3_no_load_after_verified_gap"] = False; ck["W4_cargo_not_held"] = False
    sh = A["wd_sham"]; srows = after(sh)
    bad = [w["solver"] for w in srows if int(w.get("rubble_cells", 0)) < 1 or float(w["gap"]) < 0.5 or int(w.get("direct_contacts", 0)) > 0]
    t0 = int(sh.get("withdraw_ledger_total", -1)); t1 = int(srows[-1].get("pairs", -1)) if srows else -1
    notes["sham"] = {"violations": bad[:5], "ledger": [t0, t1]}
    ck["W5_sham_holds"] = (bool(sh.get("withdraw", {}).get("committed")) and abs(notes["dy"]["wd_sham"]["receiver"]) <= 0.05
                           and abs(notes["dy"]["wd_sham"]["cargo"]) <= 0.05 and bool(srows) and not bad and t1 > t0 >= 0)
    for a in ("wd_off", "wd_free"):
        r = A[a]; rr = after(r)
        notes[a] = {"ledger_end": int(rr[-1].get("pairs", -1)) if rr else None, "min_cells": min((int(w.get("rubble_cells", 0)) for w in rr), default=None),
                    "direct_rows": sum(int(w.get("direct_contacts", 0)) > 0 for w in rr)}
    failed = [k for k, v in ck.items() if not v]
    print(json.dumps({"result": "PASS" if not failed else "FAIL", "failed": failed, "checks": ck, "notes": notes}, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
