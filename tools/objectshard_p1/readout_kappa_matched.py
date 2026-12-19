#!/usr/bin/env python3
"""Matched empty-machine kappa readout (load PROTOCOL addendum 2).
usage: readout_kappa_matched.py RUNDIR"""
import json, sys
from pathlib import Path
W0, W1 = 4, 40


def load(d, a):
    return json.loads((Path(d) / f"{a}.json").read_text(encoding="utf-8"))


def ends(r):
    return r["post"][W0 - 2], r["post"][W1 - 1]


def dp(r, who):
    a, b = ends(r)
    return float(b[who]["mass"]) * (float(b[who]["vy"]) - float(a[who]["vy"]))


def grains(r, row):
    s = int(row["solver"])
    w = next((x for x in r["witness"] if x.get("phase") == "native" and int(x["solver"]) == s), None)
    if w is None:
        return None
    return {g[3]: 15.0 * float(g[2][1]) / 64.0 for g in w.get("rubble_motion", [])}


def rubble(r):
    a, b = ends(r)
    ga, gb = grains(r, a), grains(r, b)
    T = (W1 - W0 + 1) / 60.0
    if not ga or not gb or len(ga) != 8 or set(ga) != set(gb):
        return {"traced": False, "start": len(ga or {}), "end": len(gb or {})}
    dpr = sum(gb[k] - ga[k] for k in ga)
    return {"traced": True, "weight": 8 * 60.0 * T, "dp": dpr, "R": 8 * 60.0 * T + dpr}


def main(d):
    out = {}
    for s in (8, 4, 1):
        bare, bg, c = load(d, f"bare_s{s}"), load(d, f"bg_s{s}"), load(d, f"c_s{s}")
        g = float(c["gravity"][1]); T = (W1 - W0 + 1) / 60.0
        S = 32.0 * g * T - dp(c, "cargo")
        Larm = dp(c, "receiver") - dp(bare, "receiver"); Lbg = dp(bg, "receiver") - dp(bare, "receiver")
        Ra, Rb = rubble(c), rubble(bg)
        o = {"S": S, "L_arm_over_S": Larm / S, "L_bg_over_S": Lbg / S, "kappa_frozen_style": (Larm - Lbg) / S,
             "rubble_arm": Ra, "rubble_bg": Rb}
        if Ra.get("traced"):
            o["kappa_matched"] = (Larm - Ra["R"]) / S
        if Rb.get("traced"):
            o["closure_bg"] = Lbg / Rb["R"] if Rb["R"] else None
        # Reported separately after the run: with y down the grains' load on
        # the receiver is weight - dp (the frozen W + dp has the wrong sign).
        if Ra.get("traced") and Rb.get("traced"):
            ra, rb = Ra["weight"] - Ra["dp"], Rb["weight"] - Rb["dp"]
            o["sign_corrected"] = {"R_arm": ra, "R_bg": rb, "kappa_matched": (Larm - ra) / S, "closure_bg": Lbg / rb}
        out[f"s{s}"] = o
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
