#!/usr/bin/env python3
"""P1 mirrored-torque measurement (docs/audits/objectshard-p1-mirror-2026-12-18/PROTOCOL.md).
usage: readout_mirror.py RUNDIR"""
import json, sys
from pathlib import Path


def L(r):
    p = r["post"]; a, b = p[0], p[-1]
    I = float(b["receiver"]["inertia"])
    return I * (float(b["receiver"]["omega"]) - float(r["fork"]["receiver"]["omega"]))


def main(d):
    R = {p.stem: json.loads(p.read_text()) for p in Path(d).glob("*.json") if not p.stem.endswith(".args") and p.stem not in ("run-summary", "readout")}
    out = {}
    for k, r in R.items():
        if "post" not in r or not r["post"]:
            out[k] = {"classification": r.get("classification")}; continue
        off = r.get("applied_offset", [0, 0]); com = r.get("receiver_com_offset", [0, 0])
        rx = float(off[0]) - float(com[0]) if any(off) else 0.0
        n = len(r["post"]); F = -14976.0
        out[k] = {"classification": r.get("classification"), "receiver_dL": L(r),
                  "applied_angular_impulse": rx * F * n / 60.0 / 8.0 if any(off) else 0.0,
                  "receiver_rot_end": r["post"][-1]["receiver"]["rotation"], "cargo_rot_end": r["post"][-1]["cargo"]["rotation"],
                  "fork_cargo_rot": r["fork"]["cargo"]["rotation"]}
    pairs = {}
    for f in ("rub", "dir", "rub_M"):
        pk, nk, ck = (f"{f}_pos", f"{f}_neg", f"{f}_0") if f != "rub_M" else ("rub_pos_M", "rub_neg_M", None)
        if pk in out and nk in out and "receiver_dL" in out[pk] and "receiver_dL" in out[nk]:
            p, q = out[pk]["receiver_dL"], out[nk]["receiver_dL"]
            pairs[f] = {"pos": p, "neg": q, "opposite_sign": p * q < 0, "ratio": min(abs(p), abs(q)) / max(abs(p), abs(q)) if max(abs(p), abs(q)) else None,
                        "centred_over_offcentre": (abs(out[ck]["receiver_dL"]) / max(abs(p), abs(q))) if ck and ck in out and "receiver_dL" in out[ck] and max(abs(p), abs(q)) else None}
    print(json.dumps({"arms": out, "pairs": pairs}, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
