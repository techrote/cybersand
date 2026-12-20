#!/usr/bin/env python3
"""Mirrored torque gate (frozen 2026-12-18 before running torque-arms.json).
usage: readout_torque.py RUNDIR
Apparatus: two raised grains reflected with the world (proved mirrored at zero
drive by check_mirror_fixture.py on apparatus-check-arms.json, P0/M0).
Over 8 drive intervals (0, -14976) at +-3 about the receiver COM:
  d_theta_R = receiver rotation(end) - rotation(fork)   (actual displacement)
  d_theta_C = cargo rotation(end) - rotation(fork)
  dL_R      = I_R (omega_end - omega_fork)               (stored, reported only)
T1 mirrored pair (rub_P_pos vs rub_M_neg, and rub_P_neg vs rub_M_pos): opposite
   signed d_theta_R, min/max magnitude >= 0.75, and |d_theta_R| >= 1e-3 and
   >= 10x the larger centred |d_theta_R| (rub_P_0, rub_M_0).
T2 the same for the cargo (d_theta_C), so the load turns with its support.
Controls (reported; their own expectation in brackets): empty +-3 [opposite,
turns], direct +-3 [opposite, receiver and cargo turn together], shadow-only
(coupling off, support reaction Shadow) +-3 [reported].
PASS needs T1 and T2 on both pairs."""
import json, sys
from pathlib import Path


def main(d):
    R = {p.stem: json.loads(p.read_text()) for p in Path(d).glob("*.json") if not p.stem.endswith(".args") and p.stem not in ("run-summary", "readout")}
    m = {}
    for k, r in R.items():
        if not r.get("post"):
            m[k] = {"classification": r.get("classification")}; continue
        f, e = r["fork"], r["post"][-1]
        m[k] = {"classification": r.get("classification"),
                "d_theta_R": e["receiver"]["rotation"] - f["receiver"]["rotation"],
                "d_theta_C": e["cargo"]["rotation"] - f["cargo"]["rotation"] if r["config"].get("loaded", True) else None,
                "dL_R": float(e["receiver"]["inertia"]) * (float(e["receiver"]["omega"]) - float(f["receiver"]["omega"]))}
    cen = max(abs(m.get(k, {}).get("d_theta_R") or 0) for k in ("rub_P_0", "rub_M_0"))
    def pair(a, b, key):
        x, y = m.get(a, {}).get(key), m.get(b, {}).get(key)
        if x is None or y is None: return {"ok": False, "values": [x, y]}
        mag = (min(abs(x), abs(y)) / max(abs(x), abs(y))) if max(abs(x), abs(y)) else 0
        return {"values": [x, y], "ratio": mag, "ok": x * y < 0 and mag >= 0.75 and min(abs(x), abs(y)) >= max(1e-3, 10 * cen)}
    out = {"arms": m, "centred_max": cen}
    out["T1"] = {p: pair(*p.split("|"), "d_theta_R") for p in ("rub_P_pos|rub_M_neg", "rub_P_neg|rub_M_pos")}
    out["T2"] = {p: pair(*p.split("|"), "d_theta_C") for p in ("rub_P_pos|rub_M_neg", "rub_P_neg|rub_M_pos")}
    out["controls"] = {c: [m.get(a, {}).get("d_theta_R") for a in (f"{c}_pos" if c != "shadow" else "shadow_P_pos", f"{c}_neg" if c != "shadow" else "shadow_M_neg")]
                       for c in ("empty", "dir", "shadow")}
    out["result"] = "PASS" if all(v["ok"] for v in out["T1"].values()) and all(v["ok"] for v in out["T2"].values()) else "FAIL"
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
