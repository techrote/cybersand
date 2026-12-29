#!/usr/bin/env python3
"""Held-out validation of the sign-corrected empty-machine load metric
(frozen 2026-12-18 before running kappa-heldout-arms.json; tuned on the 8-grain,
2x-drive fixture, held out on 6 grains and a 2.5x drive at 8 and 1 substeps).
usage: readout_kappa_heldout.py RUNDIR
Window post intervals 4..40; y down; T = 37/60; grains unit mass at native g 60.
  S       = m_C g T - dpC                      (cargo support)
  L_x     = dpR(x) - dpR(bare)                 (load on the receiver)
  R_x     = N g_n T - sum_k (v_end - v_start)   (grain load, N traced grains,
            v = 15 qy / 64)
  kappa_frozen  = (dpR(c) - dpR(bg)) / S       (the frozen gate's formula)
  kappa_matched = (L_c - R_c) / S
  closure_bg    = L_bg / R_bg                  (validity: in [0.85, 1.15])
  kappa_direct  = L_dir / S_dir                (validity: in [0.85, 1.15])
The metric is VALID on this fixture only if both validity checks hold at both
substep counts. kappa_matched is then reported beside kappa_frozen; neither
replaces the frozen 0.85 gate without owner approval."""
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
    w = next((x for x in r["witness"] if x.get("phase") == "native" and int(x["solver"]) == int(row["solver"])), None)
    return None if w is None else {g[3]: 15.0 * float(g[2][1]) / 64.0 for g in w.get("rubble_motion", [])}


def R(r):
    a, b = ends(r); ga, gb = grains(r, a), grains(r, b); T = (W1 - W0 + 1) / 60.0
    if not ga or not gb or set(ga) != set(gb):
        return None, {"traced": False}
    n = len(ga); dpr = sum(gb[k] - ga[k] for k in ga)
    return n * 60.0 * T - dpr, {"traced": True, "grains": n, "weight": n * 60.0 * T, "dp": dpr}


def main(d, substeps=(8, 1)):
    out, valid = {}, True
    for s in substeps:
        bare, bg, c, dr = (load(d, f"{a}_s{s}") for a in ("bare", "bg", "c", "dir"))
        g = float(c["gravity"][1]); T = (W1 - W0 + 1) / 60.0
        S = 32.0 * g * T - dp(c, "cargo"); Sd = 32.0 * g * T - dp(dr, "cargo")
        Lc, Lb, Ld = (dp(x, "receiver") - dp(bare, "receiver") for x in (c, bg, dr))
        Rc, ic = R(c); Rb, ib = R(bg)
        o = {"S": S, "kappa_frozen": (dp(c, "receiver") - dp(bg, "receiver")) / S, "grains_c": ic, "grains_bg": ib,
             "kappa_direct": Ld / Sd, "L_c_over_S": Lc / S, "L_bg_over_S": Lb / S}
        o["kappa_matched"] = (Lc - Rc) / S if Rc is not None else None
        o["closure_bg"] = Lb / Rb if Rb else None
        o["valid"] = (o["closure_bg"] is not None and 0.85 <= o["closure_bg"] <= 1.15 and 0.85 <= o["kappa_direct"] <= 1.15)
        o["kappa_frozen_gate_0.85"] = "PASS" if 0.85 <= o["kappa_frozen"] <= 1.15 else "FAIL"
        valid = valid and o["valid"]; out[f"s{s}"] = o
    out["metric_valid_on_heldout"] = valid
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    # Optional second argument (v2, final candidate): comma-separated substeps.
    main(sys.argv[1], tuple(int(x) for x in sys.argv[2].split(",")) if len(sys.argv) > 2 else (8, 1))
