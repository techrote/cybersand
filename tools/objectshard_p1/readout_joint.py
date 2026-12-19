#!/usr/bin/env python3
"""P1 x fine-rubble joint readout (frozen 2026-12-18 before any joint run).
usage: readout_joint.py JOINT_DIR CHIPS_DIR
JOINT_DIR: joint-arms.json on the disposable integration build (P1 candidate
merged into codex/m5-inertial-chips). CHIPS_DIR: the *_off and *_chips arms
on the chips-branch build alone (stock). Scenario: a necked RedBrick source
above the P1 stack is cut and one fractured piece released (native debris, or
inertial chips with material grip) before stepping; it falls on the stack and
settles; then lift (3x drive), signed kick, or floor withdrawal. Combos: off,
p1 (coupling 1), chips, both.
J1 custody/conservation, every joint arm: motion serials unique at every
   census; World RedBrick count unchanged from after-release to fork to end;
   chip flags reach the released cells (chips == released count > 0 with
   chips on, 0 otherwise; grip == chips).
J2 stock restore: on the joint build, *_off and *_chips arms equal the chips
   build's arms row for row (post, kick_after, witness), i.e. P1 code is
   inert with coupling off.
J3 P1 with fracture debris (joint *_p1 and *_both): lift - every native
   witness row in post 4..40 has rubble >= 1, gap >= 0.5, no direct impulse,
   and dyR <= -1, |dyC - dyR| <= 1.5; kick - cargo-relative dx > 0.5;
   withdrawal - removal committed, receiver dy >= 2, cargo dy >= 1, coupling
   ledger constant after the withdrawal.
J4 (reported) chips change the outcome: *_chips differs from *_off.
A joint PASS does not waive any standalone P1 HOLD."""
import json, sys
from pathlib import Path


def load(d, a):
    p = Path(d) / f"{a}.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def j1(r):
    c = [r.get(k, {}) for k in ("census_after_release", "census_fork", "census_end")]
    if not all(c): return False, "missing census"
    chips_on = bool(r["config"].get("inertial_chips", False))
    released = c[0]["motion"] - r["census_before_release"]["motion"]
    ok = (all(x.get("motion_unique") for x in c + [r["census_before_release"]]) and
          c[0]["world_redbrick"] == c[1]["world_redbrick"] == c[2]["world_redbrick"] and
          ((c[0]["chips"] == released > 0 and c[0]["grip"] == c[0]["chips"]) if chips_on else c[0]["chips"] == 0))
    return ok, {"released": released, "census": c}


def rows(r):
    return [r.get(k) for k in ("post", "kick_after", "witness")]


def dy(r, who, k):
    return float(r["post"][-1][who]["y"]) - float(r["post"][k][who]["y"])


def main(jd, cd):
    J = {p.stem: json.loads(p.read_text()) for p in Path(jd).glob("*.json") if not p.stem.endswith(".args") and p.stem not in ("run-summary", "readout")}
    out = {"arms": {}, "checks": {}}
    for k, r in sorted(J.items()):
        ok, info = j1(r)
        out["arms"][k] = {"classification": r.get("classification"), "J1": ok, "J1_info": info}
    out["checks"]["J1_custody_all_arms"] = all(v["J1"] and v["classification"] == "RECORDED_NOT_ADJUDICATED" for v in out["arms"].values())
    stock = {}
    for k in J:
        if k.endswith(("_off", "_chips")):
            c = load(cd, k)
            stock[k] = c is not None and rows(c) == rows(J[k])
    out["stock_equal"] = stock
    out["checks"]["J2_stock_restore"] = bool(stock) and all(stock.values())
    j3 = {}
    for c in ("p1", "both"):
        L = J.get(f"lift_{c}")
        if L and L.get("post"):
            a, b = L["post"][2], L["post"][39]
            wr = [w for w in L["witness"] if w["phase"] == "native" and int(a["solver"]) < int(w["solver"]) <= int(b["solver"])]
            bad = [w["solver"] for w in wr if int(w.get("direct_contacts", 0)) > 0 or float(w["gap"]) < 0.5 or int(w.get("rubble_cells", 0)) < 1]
            dR = float(b["receiver"]["y"]) - float(a["receiver"]["y"]); dC = float(b["cargo"]["y"]) - float(a["cargo"]["y"])
            j3[f"lift_{c}"] = {"ok": bool(wr) and not bad and dR <= -1 and abs(dC - dR) <= 1.5, "dyR": dR, "dyC": dC, "violations": bad[:5]}
        else: j3[f"lift_{c}"] = {"ok": False}
        K = J.get(f"kick_{c}")
        if K and K.get("kick_before"):
            kb, ka = K["kick_before"], K["kick_after"][-1]
            dx = (ka["cargo"]["x"] - kb["cargo"]["x"]) - (ka["receiver"]["x"] - kb["receiver"]["x"])
            j3[f"kick_{c}"] = {"ok": dx > 0.5, "dx": dx}
        else: j3[f"kick_{c}"] = {"ok": False}
        W = J.get(f"wd_{c}")
        if W and W.get("post") and W.get("withdraw", {}).get("committed"):
            k = int(W["config"]["withdraw_at"]) - 1; s = int(W["withdraw_solver"])
            led = [int(w.get("pairs", -1)) for w in W["witness"] if w.get("phase") == "native" and int(w["solver"]) > s]
            j3[f"wd_{c}"] = {"ok": dy(W, "receiver", k) >= 2 and dy(W, "cargo", k) >= 1 and bool(led) and len(set(led)) == 1,
                             "dyR": dy(W, "receiver", k), "dyC": dy(W, "cargo", k), "ledger": [led[0], led[-1]] if led else None}
        else: j3[f"wd_{c}"] = {"ok": False}
    out["J3"] = j3
    out["checks"]["J3_p1_with_fracture_debris"] = all(v["ok"] for v in j3.values())
    out["J4_chips_change_outcome"] = {s: rows(J.get(f"{s}_chips") or {}) != rows(J.get(f"{s}_off") or {}) for s in ("lift", "kick", "wd")}
    failed = [k for k, v in out["checks"].items() if not v]
    out["result"] = "PASS" if not failed else "FAIL"; out["failed"] = failed
    print(json.dumps(out, indent=1, default=str))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
