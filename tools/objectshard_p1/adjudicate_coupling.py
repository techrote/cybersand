#!/usr/bin/env python3
"""P1 rubble coupling (opt-in fix) qualification adjudicator, frozen before scoring.

usage: adjudicate_coupling.py FIXDIR CALDIR
FIXDIR: arms from docs/audits/objectshard-p1-rubble-2026-12-18/fix-arms.json
CALDIR: the calibration receipts (c05ff00d) for off-mode parity.

Window: post intervals W0..W1 (start sample post[W0-2], end post[W1-1]).
Transfer (each coupled arm, against its background rubble-only arm with the
same segments/offset; Godot y down, drive up):
  * load path valid in every windowed witness row (native rubble cells >= 1,
    shape gap >= 0.5, zero cargo->receiver contact impulse);
  * kappa = (dpR(arm)-dpR(bg)) / (mC g T - dpC) in KAPPA;
  * receiver actually rises >= RISE cells; cargo carried: |dyC - dyR| <= CARRY;
  * velocity jitter: mean |vC-vR| over window samples <= JITTER (max reported);
  * exact-once: at most one coupling record per accepted call, contiguous
    serials, only cargo/receiver ids with their fork body generations, zero
    energy refusals.
Mirror: background-subtracted angular impulse about the declared COM reverses
within 25%. Retry: refused while a movable seal is live, readback 0, drained,
retry accepted, readback 1. Off parity: coupling 0 on the new build equals
the calibration receipts in every post row (receiver/cargo y, vy) and witness.
Remobilisation: the cargo kick moves the cargo >= 1 cell relative to the
receiver within 4 intervals, compared with the same kick with coupling off.
"""
import json
import sys
from pathlib import Path

W0, W1 = 4, 40
KAPPA = (0.85, 1.15)
RISE = 1.0
CARRY = 1.5
JITTER = 3.0
MIRROR_TOL = 0.25
COUPLED = {"c8": "bg8", "c4": "bg4", "c1": "bg1", "c_pos3": "bg_pos3", "c_neg3": "bg_neg3",
           "c_shadow": "bg8", "c_deliver": "bg8", "c_retry": "bg8"}
PARITY = {"off_awake": "awake", "off_plain": "plain_sealed", "off_deliver_start": "deliver_start"}


def load(d, a):
    p = Path(d) / f"{a}.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def ends(r, w1=W1):
    p = r["post"]
    return p[W0 - 2], p[w1 - 1]


def dp(r, who):
    a, b = ends(r)
    return float(b[who]["mass"]) * (float(b[who]["vy"]) - float(a[who]["vy"]))


def path(r):
    a, b = ends(r)
    rows = [w for w in r["witness"] if int(a["solver"]) < int(w.get("solver", -1)) <= int(b["solver"])]
    bad = [(k, w["solver"]) for w in rows for k, v in (("direct", int(w.get("direct_contacts", 0)) > 0),
            ("gap", float(w.get("gap", -1)) < 0.5), ("rubble", w["phase"] == "native" and int(w.get("rubble_cells", 0)) < 1)) if v]
    return {"rows": len(rows), "violations": len(bad), "first": bad[:3], "valid": bool(rows) and not bad}


def ledger(r):
    recs = {}
    for row in r["post"]:
        for x in row.get("coupling", {}).get("records", []):
            recs[int(x["serial"])] = x
    # Input format only: compact committed receipts carry the same records
    # deduplicated by serial (the raw receipts repeat the 64-entry ring).
    for x in r.get("coupling_ledger", []):
        recs.setdefault(int(x["serial"]), x)
    serials = sorted(recs)
    calls = [int(recs[s]["call"]) for s in serials]
    ids = {r["ids"]["cargo"], r["ids"]["receiver"]}
    gens = {r["ids"]["cargo"]: r["fork"]["cargo"]["body_generation"], r["ids"]["receiver"]: r["fork"]["receiver"]["body_generation"]}
    ok_ids = all({int(x["a"]), int(x["b"])} == ids and int(x["a_body_generation"]) == gens[int(x["a"])]
                 and int(x["b_body_generation"]) == gens[int(x["b"])] for x in recs.values())
    final = r["post"][-1].get("coupling", {})
    return {"records": len(recs), "first_serial": serials[0] if serials else None, "last_serial": serials[-1] if serials else None,
            "contiguous": serials == list(range(serials[0], serials[-1] + 1)) if serials else False,
            "one_per_call": len(calls) == len(set(calls)), "ids_and_generations": ok_ids,
            "energy_refusals": int(final.get("energy_refusals", -1)), "total": int(final.get("total", -1)),
            "kinds": sorted({x["kind"] for x in recs.values()}),
            "impulse_sum": sum(float(x["impulse"]) for x in recs.values())}


def transfer(r, bg):
    a, b = ends(r)
    g = float(r["gravity"][1]); T = (W1 - W0 + 1) / 60.0
    mC = float(b["cargo"]["mass"])
    dR, dC = dp(r, "receiver"), dp(r, "cargo")
    kappa = (dR - dp(bg, "receiver")) / (mC * g * T - dC)
    dyR = float(b["receiver"]["y"]) - float(a["receiver"]["y"])
    dyC = float(b["cargo"]["y"]) - float(a["cargo"]["y"])
    samples = r["post"][W0 - 2:W1]
    jit = [abs(float(s["cargo"]["vy"]) - float(s["receiver"]["vy"])) for s in samples]
    lp, led = path(r), ledger(r)
    m = {"kappa": kappa, "dpR": dR, "dpC": dC, "dyR": dyR, "dyC": dyC, "jitter_mean": sum(jit) / len(jit),
         "jitter_max": max(jit), "load_path": lp, "ledger": led}
    m["pass"] = (lp["valid"] and KAPPA[0] <= kappa <= KAPPA[1] and dyR <= -RISE and abs(dyC - dyR) <= CARRY
                 and m["jitter_mean"] <= JITTER and led["one_per_call"] and led["contiguous"] and led["ids_and_generations"]
                 and led["energy_refusals"] == 0)
    return m


def ang(r):
    a, b = ends(r)
    return float(b["receiver"]["inertia"]) * (float(b["receiver"]["omega"]) - float(a["receiver"]["omega"]))


def main(fix, cal):
    out = {"arms": {}, "checks": {}, "notes": {}}
    R = {p.stem: json.loads(p.read_text(encoding="utf-8")) for p in Path(fix).glob("*.json")
         if not p.stem.endswith(".args") and p.stem not in ("run-summary", "adjudication")}
    ck = out["checks"]
    ck["all_recorded"] = all(v.get("classification") == "RECORDED_NOT_ADJUDICATED" for v in R.values())
    ck["same_runtime_and_probe"] = len({(v["native_sha"], v["rapier_sha"], v["probe_sha"], v["source"]) for v in R.values()}) == 1
    for arm, bg in COUPLED.items():
        if arm in R and bg in R:
            m = transfer(R[arm], R[bg]); out["arms"][arm] = m
            ck[f"{arm}_transfer"] = m["pass"]
    p, n = ang(R["c_pos3"]) - ang(R["bg_pos3"]), ang(R["c_neg3"]) - ang(R["bg_neg3"])
    out["notes"]["mirror"] = [p, n]
    ck["mirror_reverses"] = p * n < 0 and abs(abs(p) - abs(n)) <= MIRROR_TOL * max(abs(p), abs(n))
    rt = R["c_retry"]
    ck["retry_refused_then_accepted"] = (not rt["coupling_set"].get("accepted") and rt["coupling_set"].get("reason") == "rubble_coupling_transition_pending"
        and int(rt["coupling_set"].get("mode", -1)) == 0 and bool(rt.get("coupling_retry", {}).get("accepted")) and int(rt["coupling_readback"]) == 1)
    par = {}
    for a, c in PARITY.items():
        x, y = R.get(a), load(cal, c)
        same = x is not None and y is not None and len(x["post"]) == len(y["post"]) and all(
            (p1["receiver"]["y"], p1["receiver"]["vy"], p1["cargo"]["y"], p1["cargo"]["vy"]) ==
            (p2["receiver"]["y"], p2["receiver"]["vy"], p2["cargo"]["y"], p2["cargo"]["vy"]) for p1, p2 in zip(x["post"], y["post"])) \
            and [(w["solver"], w["gap"], w.get("rubble_cells")) for w in x["witness"]] == [(w["solver"], w["gap"], w.get("rubble_cells")) for w in y["witness"]]
        par[a] = same; ck[f"{a}_off_parity"] = same
    kick = {}
    for a in ("c_kick", "off_kick"):
        r = R[a]; kb, ka = r["kick_before"], r["kick_after"][-1]
        kick[a] = (float(ka["cargo"]["x"]) - float(kb["cargo"]["x"])) - (float(ka["receiver"]["x"]) - float(kb["receiver"]["x"]))
    out["notes"]["kick_relative_dx"] = kick
    ck["remobilisation"] = kick["c_kick"] >= 1.0
    out["notes"]["remobilisation_off_control_passes"] = kick["off_kick"] >= 1.0
    failed = [k for k, v in ck.items() if not v]
    out["result"] = "PASS_RUBBLE_COUPLING" if not failed else "FAIL"
    out["failed"] = failed
    print(json.dumps(out, indent=1, default=str))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
