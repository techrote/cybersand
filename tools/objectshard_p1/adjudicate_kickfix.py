#!/usr/bin/env python3
"""P1 settled-cargo kick restoration gate (frozen 2026-12-18, before scoring).

usage: adjudicate_kickfix.py NEWDIR REFDIR
NEWDIR: arms of docs/audits/objectshard-p1-kickfix-2026-12-18/arms.json on the
candidate build; REFDIR: the same off arms on DLL 785398b6 (kick-trace-1).
Arms: off_kick, on_kick, off_sham, on_sham (settled stack, no drive, cargo
kick +30 cells/s x mass after 4 intervals) and lift (coupling on, frozen fix
c8 configuration, 40 intervals).
Pass requires ALL of:
  K1 same accepted signed kick: both kicks accepted, identical impulse, same
     cargo/receiver ids, body generations and masses before the kick;
  K2 on_kick cargo-relative dx after 4 intervals >= 0.75 x off_kick's and > 0;
  K3 on_sham cargo-relative |dx| <= 0.05 (no drift from the change);
  K4 rubble retained at rest: every on_sham witness row after the fork has
     rubble cells >= 1 (native rows), gap >= 0.5 and zero contact impulse;
  K5 off parity: off_kick/off_sham post+kick rows bitwise equal to REFDIR;
  K6 lift keeps the load path: every witness row in intervals 4..40 valid as
     in adjudicate_coupling.py and the receiver rises >= 1 cell with the
     cargo within 1.5 cells (no threshold change).
"""
import json
import sys
from pathlib import Path


def load(d, a):
    return json.loads((Path(d) / f"{a}.json").read_text(encoding="utf-8"))


def rel_dx(r):
    kb, ka = r["kick_before"], r["kick_after"][-1]
    return (ka["cargo"]["x"] - kb["cargo"]["x"]) - (ka["receiver"]["x"] - kb["receiver"]["x"])


def rows_ok(rows):
    bad = [w["solver"] for w in rows if int(w.get("direct_contacts", 0)) > 0 or float(w.get("gap", -1)) < 0.5
           or (w["phase"] == "native" and int(w.get("rubble_cells", 0)) < 1)]
    return bad


def main(new, ref):
    N = {a: load(new, a) for a in ("off_kick", "on_kick", "off_sham", "on_sham", "lift")}
    R = {a: load(ref, a) for a in ("off_kick", "off_sham")}
    ck, notes = {}, {}
    def ident(r):
        k = r["kick_before"]
        return (k["cargo"]["id"], k["receiver"]["id"], k["cargo"]["body_generation"], k["receiver"]["body_generation"],
                k["cargo"]["mass"], k["receiver"]["mass"])
    ck["K1_same_accepted_signed_kick"] = (N["off_kick"]["kick_accepted"] and N["on_kick"]["kick_accepted"]
        and ident(N["off_kick"]) == ident(N["on_kick"]) and N["off_kick"]["config"]["kick_cargo"] == N["on_kick"]["config"]["kick_cargo"] > 0)
    dx = {a: rel_dx(N[a]) for a in ("off_kick", "on_kick", "off_sham", "on_sham")}
    notes["cargo_relative_dx"] = dx
    ck["K2_kick_restored"] = dx["on_kick"] > 0 and dx["on_kick"] >= 0.75 * dx["off_kick"]
    ck["K3_sham_no_drift"] = abs(dx["on_sham"]) <= 0.05
    sham_rows = [w for w in N["on_sham"]["witness"] if w["phase"] != "fork"]
    notes["on_sham_violations"] = rows_ok(sham_rows)[:5]
    ck["K4_rubble_retained_at_rest"] = bool(sham_rows) and not rows_ok(sham_rows)
    def strip(r):
        return [(p["receiver"]["y"], p["receiver"]["vy"], p["cargo"]["x"], p["cargo"]["y"], p["cargo"]["vx"], p["cargo"]["vy"])
                for p in r["post"] + r["kick_after"]]
    ck["K5_off_parity"] = all(strip(N[a]) == strip(R[a]) for a in ("off_kick", "off_sham"))
    L = N["lift"]; p = L["post"]; a, b = p[2], p[39]
    lrows = [w for w in L["witness"] if int(a["solver"]) < int(w["solver"]) <= int(b["solver"])]
    dyR, dyC = b["receiver"]["y"] - a["receiver"]["y"], b["cargo"]["y"] - a["cargo"]["y"]
    notes["lift"] = {"dyR": dyR, "dyC": dyC, "violations": rows_ok(lrows)[:5], "rows": len(lrows)}
    ck["K6_lift_load_path_and_carriage"] = bool(lrows) and not rows_ok(lrows) and dyR <= -1.0 and abs(dyC - dyR) <= 1.5
    failed = [k for k, v in ck.items() if not v]
    print(json.dumps({"result": "PASS_KICK_RESTORED" if not failed else "FAIL", "failed": failed, "checks": ck, "notes": notes}, indent=1))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
