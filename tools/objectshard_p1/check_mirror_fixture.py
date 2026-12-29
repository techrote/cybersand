#!/usr/bin/env python3
"""Zero-drive mirrored-fixture check (frozen 2026-12-18 before running).
usage: check_mirror_fixture.py RUNDIR   (fixture-check-arms.json: P0/M0, P1/M1)
A pair (P, M) is a mirrored fork only if, at the fork:
  tilt:    |rot_P + rot_M| <= 0.1 * max(|rot_P|, |rot_M|, 1e-4)
  com:     |(comx_P - 256) + (comx_M - 256)| <= 0.01 (cargo and receiver, from
           the Rapier AABB centres)
  contact: over the zero-drive post rows, the multiset of cargo arrest source
           cells of P reflected about x = 256 (x -> 511 - x) equals M's.
Only a pair passing all three may be used for the torque gate."""
import json, sys
from collections import Counter
from pathlib import Path


def load(d, a):
    return json.loads((Path(d) / f"{a}.json").read_text(encoding="utf-8"))


def fork(r):
    w = next(x for x in r["witness"] if x.get("phase") == "fork")
    return {"cargo_rot": r["fork"]["cargo"]["rotation"], "cargo_comx": (w["c_x"][0] + w["c_x"][1]) / 2 - 256,
            "recv_comx": (w["r_x"][0] + w["r_x"][1]) / 2 - 256, "cargo_omega": r["fork"]["cargo"]["omega"]}


def sources(r):
    cid = r["ids"]["cargo"]
    return Counter(tuple(q["arrest_source"]) for w in r["witness"] if w.get("phase") == "native"
                   for q in w.get("responses", []) if q["id"] == cid and q["rewind"])


def main(d):
    out = {}
    for p, m in (("P0", "M0"), ("P1", "M1")):
        P, M = load(d, p), load(d, m); fp, fm = fork(P), fork(M)
        sp, sm = sources(P), sources(M)
        refl = Counter({(511 - x, y): n for (x, y), n in sp.items()})
        tilt = abs(fp["cargo_rot"] + fm["cargo_rot"]) <= 0.1 * max(abs(fp["cargo_rot"]), abs(fm["cargo_rot"]), 1e-4)
        com = abs(fp["cargo_comx"] + fm["cargo_comx"]) <= 0.01 and abs(fp["recv_comx"] + fm["recv_comx"]) <= 0.01
        contact = refl == sm and bool(sp)
        out[f"{p}/{m}"] = {"P": fp, "M": fm, "P_sources": {str(k): v for k, v in sp.items()},
                           "M_sources": {str(k): v for k, v in sm.items()},
                           "tilt_mirrored": tilt, "com_mirrored": com, "contact_mirrored": contact,
                           "mirrored_fork": tilt and com and contact}
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
