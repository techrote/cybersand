#!/usr/bin/env python3
"""P1 phase-2 load readout (diagnostic; protocol in
docs/audits/objectshard-p1-load-2026-12-18/PROTOCOL.md).

usage: readout_load.py DIAG1 DIAG2 FIXDIR
  DIAG1 c8_trace, bg8_trace, bare40     DIAG2 c4_trace, c1_trace, direct40, nodeliver40
  FIXDIR the frozen fix-arms run on the same build (bg8/bg4/bg1 backgrounds)
Window: post intervals 4..40 (post[2] .. post[39]), as adjudicate_coupling.py.

E1 ledger in window contiguous, one per call, cargo/receiver only, fork generations.
E2 (as frozen) every NON-rewind receiver response carries +J n_y of its record.
E2r (role-correct, reported separately because E2's roles were wrong): per native
   tick, the multiset of exchanges seen in responses - owner rewound with arrest
   impulse J, support non-rewind with impulse J*n - equals the multiset of ledger
   records (owner, support, J) within 1e-6 relative; no exchange without a record
   and no record without an exchange.
E3 sum of J (support impulse on the cargo, upward) over the window vs the cargo
   support S = mC g T - dpC.
C1 bg8 has 0 records. C2 direct40 has 0 records and positive direct impulse.
C3 nodeliver40 has 0 records; its bare-subtracted receiver load vs S.
Budget: L = dpR(arm) - dpR(bare40) for each arm (load the receiver carried).
"""
import json, sys
from collections import Counter
from pathlib import Path

W0, W1 = 4, 40


def load(d, a):
    return json.loads((Path(d) / f"{a}.json").read_text(encoding="utf-8"))


def ends(r):
    return r["post"][W0 - 2], r["post"][W1 - 1]


def dp(r, who):
    a, b = ends(r)
    return float(b[who]["mass"]) * (float(b[who]["vy"]) - float(a[who]["vy"]))


def records(r):
    recs = {}
    for p in r["post"]:
        for x in p.get("coupling", {}).get("records", []):
            recs[int(x["serial"])] = x
    for x in r.get("coupling_ledger", []):
        recs.setdefault(int(x["serial"]), x)
    return [recs[k] for k in sorted(recs)]


def window(r):
    a, b = ends(r)
    rows = [w for w in r["witness"] if w.get("phase") == "native" and int(a["solver"]) < int(w["solver"]) <= int(b["solver"])]
    ticks = {int(w["tick"]) for w in rows}
    return rows, ticks


def exactly_once(r):
    rows, ticks = window(r)
    ids = {r["ids"]["cargo"], r["ids"]["receiver"]}
    gens = {r["ids"]["cargo"]: r["fork"]["cargo"]["body_generation"], r["ids"]["receiver"]: r["fork"]["receiver"]["body_generation"]}
    recs = [x for x in records(r) if int(x["tick"]) in ticks]
    serials = [int(x["serial"]) for x in recs]
    calls = [int(x["call"]) for x in recs]
    e1 = (bool(recs) and serials == list(range(serials[0], serials[-1] + 1)) and len(calls) == len(set(calls))
          and all({int(x["a"]), int(x["b"])} == ids and int(x["a_body_generation"]) == gens[int(x["a"])]
                  and int(x["b_body_generation"]) == gens[int(x["b"])] for x in recs))
    rid = r["ids"]["receiver"]
    nonrewind_recv = [q for w in rows for q in w.get("responses", []) if q["id"] == rid and not q["rewind"]]
    one_sided = [x for x in recs if x["kind"] in ("one_sided", 1)]
    e2 = bool(nonrewind_recv) and len(nonrewind_recv) == len(one_sided)
    seen, want = Counter(), Counter()
    for w in rows:
        resp = w.get("responses", [])
        owners = [q for q in resp if q["rewind"] and q["arrest_impulse"] > 0]
        sups = [q for q in resp if not q["rewind"] and (q["impulse"][0] or q["impulse"][1])]
        if len(owners) == 1 and len(sups) == 1 and not w.get("relocations"):
            seen[(int(w["tick"]), owners[0]["id"], sups[0]["id"], round(owners[0]["arrest_impulse"], 6),
                  round(-sups[0]["impulse"][1] if sups[0]["impulse"][1] < 0 else sups[0]["impulse"][1], 6))] += 1
    unmatched_rows = 0
    for x in one_sided:
        j = float(x["impulse"]); n = x["normal"]
        want[(int(x["tick"]), int(x["a"]), int(x["b"]), round(j, 6), round(abs(j * float(n[1])), 6))] += 1
    e2r = seen == want and bool(want)
    return {"records": len(recs), "one_sided": len(one_sided), "pairs": len(recs) - len(one_sided), "E1": e1,
            "E2_as_frozen": e2, "E2_nonrewind_receiver_responses": len(nonrewind_recv),
            "E2r": e2r, "exchanges_seen": sum(seen.values()), "exchanges_recorded": sum(want.values()),
            "seen_minus_recorded": sum((seen - want).values()), "recorded_minus_seen": sum((want - seen).values()),
            "owners": sorted(Counter(int(x["a"]) for x in recs).items()),
            "impulse_sum_upward_on_cargo": sum(float(x["impulse"]) * abs(float(x["normal"][1])) for x in recs)}


def main(d1, d2, fix):
    A = {a: load(d1, a) for a in ("c8_trace", "bg8_trace", "bare40")}
    A.update({a: load(d2, a) for a in ("c4_trace", "c1_trace", "direct40", "nodeliver40")})
    F = {a: load(fix, a) for a in ("bg8", "bg4", "bg1")}
    g = float(A["c8_trace"]["gravity"][1]); T = (W1 - W0 + 1) / 60.0; mC = 32.0
    bare = dp(A["bare40"], "receiver")
    out = {"window": [W0, W1], "arms": {}}
    for a, bg in (("c8_trace", "bg8"), ("c4_trace", "bg4"), ("c1_trace", "bg1")):
        r = A[a]; S = mC * g * T - dp(r, "cargo"); L = dp(r, "receiver") - bare
        eo = exactly_once(r)
        out["arms"][a] = dict(eo, S=S, L_receiver=L, L_over_S=L / S,
                              kappa_frozen=(dp(r, "receiver") - dp(F[bg], "receiver")) / S,
                              L_bg_over_S=(dp(F[bg], "receiver") - bare) / S,
                              E3_sumJ_over_S=eo["impulse_sum_upward_on_cargo"] / S)
    out["arms"]["bg8_trace"] = {"records": len(records(A["bg8_trace"])), "L_receiver": dp(A["bg8_trace"], "receiver") - bare}
    d = A["direct40"]; rows, _ = window(d)
    out["arms"]["direct40"] = {"records": len(records(d)), "direct_rows": sum(int(w.get("direct_contacts", 0)) > 0 for w in rows),
                               "rows": len(rows), "L_receiver": dp(d, "receiver") - bare,
                               "S": mC * g * T - dp(d, "cargo")}
    n = A["nodeliver40"]
    out["arms"]["nodeliver40"] = {"records": len(records(n)), "L_receiver": dp(n, "receiver") - bare,
                                  "S_cargo": mC * g * T - dp(n, "cargo"),
                                  "dyR": float(ends(n)[1]["receiver"]["y"]) - float(ends(n)[0]["receiver"]["y"])}
    c8S = out["arms"]["c8_trace"]["S"]
    out["controls"] = {"C1_clear_gap_no_records": out["arms"]["bg8_trace"]["records"] == 0,
                       "C2_direct_no_records_and_direct_impulse": out["arms"]["direct40"]["records"] == 0 and out["arms"]["direct40"]["direct_rows"] > 0,
                       "C3_no_delivery_no_records_load_below_half_S": out["arms"]["nodeliver40"]["records"] == 0 and out["arms"]["nodeliver40"]["L_receiver"] < 0.5 * c8S}
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:4])
