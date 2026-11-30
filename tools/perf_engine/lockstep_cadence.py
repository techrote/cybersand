#!/usr/bin/env python3
"""Steady-state lockstep cadence from a PUBPRES owner-gameplay recording.

Usage: lockstep_cadence.py <segment-0.jsonl> [<segment...>]
Reads the committed spawn witness's recording (recording on). Reports, outside
admission windows (spawn rows +-1 s), the physics-frame hold reasons, step gaps,
in-game native tick duration (native_started -> native_completed), sample
hand-off latency and Rapier solver/flush time, and the upload cadence.
"""
import collections, json, statistics, sys


def load(path):
    lines = open(path, encoding="utf-8").read().splitlines()
    fields = json.loads(lines[1])["fields"]
    rows = []
    for line in lines[2:]:
        if not line.startswith("["):
            continue
        values = json.loads(line)
        kind = values[0]
        names = fields.get(kind)
        if names:
            rows.append(dict(zip(names, values)))
    return rows


def q(values, p):
    values = sorted(v for v in values if v is not None)
    if not values:
        return None
    return values[min(len(values) - 1, int(p * (len(values) - 1) + 0.5))]


def report(path):
    rows = load(path)
    spawns = [r["usec"] for r in rows if r["type"] == "spawn"]
    def quiet(t):
        return all(abs(t - s) > 1_000_000 for s in spawns)
    steps = [r for r in rows if r["type"] == "step" and quiet(r["usec"])]
    holds = [r for r in rows if r["type"] == "hold" and quiet(r["usec"])]
    uploads = [r for r in rows if r["type"] == "upload" and quiet(r["completed_usec"])]
    draws = [r for r in rows if r["type"] == "draw" and quiet(r["usec"])]
    stamps = [r.get("usec", r.get("completed_usec")) for r in rows if isinstance(r.get("usec", r.get("completed_usec")), int)]
    span = (max(stamps) - min(stamps)) / 1e6
    quiet_s = sum(1 for _ in draws) / 60.0
    native = [r["native_completed_usec"] - r["native_started_usec"] for r in steps
              if isinstance(r.get("native_started_usec"), int) and isinstance(r.get("native_completed_usec"), int)
              and r["native_started_usec"] > 0 and r["native_completed_usec"] > r["native_started_usec"]]
    gaps = [r["gap_usec"] for r in steps if isinstance(r.get("gap_usec"), int)]
    solver = [r["solver_usec"] for r in steps if isinstance(r.get("solver_usec"), int)]
    flush = [r["flush_usec"] for r in steps if isinstance(r.get("flush_usec"), int)]
    handoff = [r["worker_handoff_usec"] for r in steps if isinstance(r.get("worker_handoff_usec"), int) and r["worker_handoff_usec"] >= 0]
    ticks = sorted({r["native_tick"] for r in steps if isinstance(r.get("native_tick"), int)})
    print(f"== {path}")
    print(f"  recording {span:.1f}s; quiet draws {len(draws)}; quiet steps {len(steps)}; holds {len(holds)}; uploads {len(uploads)}")
    print("  hold reasons:", collections.Counter(h["reason"] for h in holds).most_common(8))
    fmt = lambda v: "-" if v is None else f"{v/1000:.2f}"
    for name, values in (("step gap", gaps), ("native tick (in game)", native), ("worker handoff", handoff),
                         ("rapier solver", solver), ("rapier flush", flush)):
        print(f"  {name:24} n={len(values):5} p50 {fmt(q(values,.5))} p95 {fmt(q(values,.95))} max {fmt(q(values,1))} ms")
    if steps:
        t0, t1 = steps[0]["usec"], steps[-1]["usec"]
        n_ticks = len({r['native_tick'] for r in steps})
        print(f"  quiet step rate ~{len(steps)/max((t1-t0)/1e6,1e-9):.1f}/s over windows; distinct native ticks seen {n_ticks}")


for p in sys.argv[1:]:
    report(p)
