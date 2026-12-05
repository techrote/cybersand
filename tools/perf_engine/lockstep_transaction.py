#!/usr/bin/env python3
"""Lockstep transaction decomposition from a Workbench pose trace (cybersand-pose-trace-v1 JSONL).

Usage: lockstep_transaction.py <engine-lab-pose-*.jsonl> [...] [--skip-seconds 1]
Per body sample s (one native material tick):
  A publish   Main published sample s: observed_usec of rapier_step(step = s-1)
  B start     worker native_tick(body_sample = s).start_usec
  C complete  native_tick.completed_usec
  D publish   physics_publication(body_sample = s).completed_usec
  E consume   rapier_step(step = s).start_usec (Main callback that consumed s)
Segments: A->B worker start, B->C tick, C->D completion publication, D->E Main
consumption. Callbacks between D and E that still held (rapier_hold) are
"completion not promptly consumed" (case 4). A->B > one callback period with
no other worker activity in between is "published but not observed" (case 2).
Coupling-only steps (native_tick_used not advancing) are counted separately.
"""
import json, statistics, sys


def q(v, p):
    v = sorted(v)
    return round(v[min(len(v) - 1, int(p * (len(v) - 1) + 0.5))] / 1000, 2) if v else None


def analyse(path, skip):
    ev = [json.loads(l) for l in open(path, encoding="utf-8")]
    ev = [e for e in ev if e.get("type") == "event"]
    t_all = [e.get("time_usec", 0) for e in ev if e.get("time_usec")]
    if not t_all:
        return None
    t0 = min(t_all) + skip * 1e6
    steps = {e["step"]: e for e in ev if e.get("event") == "rapier_step"}
    ticks = {e["body_sample"]: e for e in ev if e.get("event") == "native_tick" and e.get("body_sample", -1) >= 0}
    pubs = {}
    for e in ev:
        if e.get("event") == "physics_publication" and e.get("body_sample", -1) >= 0:
            pubs.setdefault(e["body_sample"], e)
    holds = sorted(e["time_usec"] for e in ev if e.get("event") == "rapier_hold" and e.get("reason") == "native_sample")
    other_holds = {}
    for e in ev:
        if e.get("event") == "rapier_hold" and e.get("reason") != "native_sample":
            other_holds[e.get("reason")] = other_holds.get(e.get("reason"), 0) + 1
    seg = {"A->B start": [], "B->C tick": [], "C->D publish": [], "D->E consume": [], "A->E cycle": []}
    held_after_complete = 0
    cycles = 0
    for s, tk in ticks.items():
        prev, cur, pub = steps.get(s - 1), steps.get(s), pubs.get(s)
        if not (prev and cur and pub) or tk["start_usec"] < t0:
            continue
        a, b, c, d, e = prev["observed_usec"], tk["start_usec"], tk["completed_usec"], pub["completed_usec"], cur["start_usec"]
        cycles += 1
        seg["A->B start"].append(b - a); seg["B->C tick"].append(c - b); seg["C->D publish"].append(d - c)
        seg["D->E consume"].append(e - d); seg["A->E cycle"].append(e - a)
        held_after_complete += sum(1 for h in holds if d < h < e)
    span = (max(t_all) - t0) / 1e6
    coupling = sum(1 for st in steps.values() if st.get("start_usec", 0) >= t0 and
                   st.get("native_tick_used", -1) == steps.get(st["step"] - 1, {}).get("native_tick_used", -2))
    out = {"file": path.rsplit("/", 1)[-1], "seconds": round(span, 2),
           "steps_per_s": round(sum(1 for st in steps.values() if st.get("start_usec", 0) >= t0) / span, 1),
           "native_ticks_per_s": round(sum(1 for t in ticks.values() if t["start_usec"] >= t0) / span, 1),
           "coupling_only_steps": coupling, "cycles": cycles,
           "holds_after_completion_published": held_after_complete, "other_holds": other_holds}
    for k, v in seg.items():
        out[k] = {"p10": q(v, .1), "p50": q(v, .5), "p90": q(v, .9), "max": q(v, 1)}
    return out


def main():
    args = sys.argv[1:]
    skip = float(args[args.index("--skip-seconds") + 1]) if "--skip-seconds" in args else 1.0
    for path in [a for a in args if a.endswith(".jsonl")]:
        r = analyse(path, skip)
        if r:
            print(json.dumps(r))


if __name__ == "__main__":
    main()
