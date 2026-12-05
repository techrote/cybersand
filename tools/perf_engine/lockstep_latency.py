#!/usr/bin/env python3
"""Lockstep latency decomposition for a window after a spawn admission.

Usage: lockstep_latency.py <segment-0.jsonl> [--request N] [--from S] [--to S]
For step rows in [admission+from, admission+to) of request N (default: the last
request with a window of at least `to` seconds) reports percentiles of:
  start lateness  native_start_lateness_usec (sample published -> worker began)
  tick            native_completed_usec - native_started_usec
  completion->step  step usec - native_completed_usec (Main observed and stepped)
  step gap        gap_usec
and the count of hold rows per physics frame in the window.
"""
import json, sys
sys.path.insert(0, __file__.rsplit("/", 1)[0].rsplit("\\", 1)[0])
from spawn_timeline import load  # noqa: E402


def q(values, p):
    values = sorted(values)
    return values[min(len(values) - 1, int(p * (len(values) - 1) + 0.5))] / 1000 if values else None


def main():
    args = sys.argv[1:]
    get = lambda k, d: float(args[args.index(k) + 1]) if k in args else d
    path = args[0]
    rows = load(path)
    spawns = [r for r in rows if r["type"] == "spawn"]
    installed = {r["request_serial"]: r["usec"] for r in spawns if r["phase"] == "owner_installed"}
    t_from, t_to = get("--from", 6.0), get("--to", 12.0)
    starts = {}
    for r in spawns:
        starts.setdefault(r["request_serial"], r["usec"])
    request = int(get("--request", -1))
    if request < 0:
        ok = [s for s, t in installed.items()
              if min([u for u in starts.values() if u > t] or [10**18]) - t >= t_to * 1e6]
        request = max(ok) if ok else max(installed)
    t0 = installed[request]
    a, z = t0 + t_from * 1e6, t0 + t_to * 1e6
    steps = [r for r in rows if r["type"] == "step" and a <= r["usec"] < z]
    holds = [r for r in rows if r["type"] == "hold" and a <= r["usec"] < z]
    late = [r["native_start_lateness_usec"] for r in steps if isinstance(r.get("native_start_lateness_usec"), int) and r["native_start_lateness_usec"] >= 0]
    tick = [r["native_completed_usec"] - r["native_started_usec"] for r in steps
            if isinstance(r.get("native_started_usec"), int) and r["native_started_usec"] > 0 and r["native_completed_usec"] > 0]
    obs = [r["usec"] - r["native_completed_usec"] for r in steps if isinstance(r.get("native_completed_usec"), int) and r["native_completed_usec"] > 0]
    gaps = [r["gap_usec"] for r in steps if isinstance(r.get("gap_usec"), int)]
    span = (z - a) / 1e6
    print(f"request {request} window {t_from}-{t_to}s steps/s {len(steps) / span:.1f} holds/s {len(holds) / span:.1f}")
    for name, v in (("start lateness", late), ("tick", tick), ("completion->step", obs), ("step gap", gaps)):
        print(f"  {name:17s} n={len(v):4d} p50 {q(v, .5)} p95 {q(v, .95)} max {q(v, 1.0)} ms")


if __name__ == "__main__":
    main()
