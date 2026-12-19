#!/usr/bin/env python3
"""Matched-arm report for PUBPRES spawn-witness outputs (PERF-ENGINE-001C 2x2).

Usage: matrix_report.py <arm-output-dir> [...]   (each contains <scene>-on/)
Per arm, over every admitted spawn request with a >= 12 s window:
  cold     = seconds 0-3 after admission, settled = seconds 6-12
  native tick ms p50/p95/max (native_completed - native_started of step rows)
  physical steps/s and native ticks/s, hold reasons/s
  draws/s and draw gaps > 33.4 ms per second
plus mean CPU core equivalents and peak RSS for the whole process (witness samplers).
"""
import glob, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spawn_timeline import load  # noqa: E402


def q(v, p):
    v = sorted(v)
    return round(v[min(len(v) - 1, int(p * (len(v) - 1) + 0.5))] / 1000, 2) if v else None


def window(rows, a, z):
    steps = [r for r in rows if r["type"] == "step" and a <= r["usec"] < z]
    ticks = {}
    for r in steps:
        if isinstance(r.get("native_started_usec"), int) and r["native_started_usec"] > 0 and r["native_completed_usec"] > 0:
            ticks[r["native_started_usec"]] = r["native_completed_usec"] - r["native_started_usec"]
    holds = {}
    for r in rows:
        if r["type"] == "hold" and a <= r["usec"] < z:
            holds[r["reason"]] = holds.get(r["reason"], 0) + 1
    draws = sorted(r["usec"] for r in rows if r["type"] == "draw" and a <= r["usec"] < z)
    gaps = [y - x for x, y in zip(draws, draws[1:])]
    span = (z - a) / 1e6
    return {"steps_per_s": len(steps) / span, "native_ticks_per_s": len(ticks) / span, "tick_ms": list(ticks.values()),
            "holds_per_s": {k: v / span for k, v in holds.items()}, "draws_per_s": len(draws) / span,
            "long_draw_gaps_per_s": sum(g > 33_400 for g in gaps) / span}


def arm(path):
    seg = glob.glob(os.path.join(path, "*-on", "profile", "**", "segment-0.jsonl"), recursive=True)
    if not seg:
        return {"arm": os.path.basename(path), "error": "no recording"}
    rows = load(seg[0])
    spawns = [r for r in rows if r["type"] == "spawn"]
    starts = {}
    for r in spawns:
        starts.setdefault(r["request_serial"], r["usec"])
    end = max(r.get("usec", 0) or 0 for r in rows)
    out = {"arm": os.path.basename(path), "requests": 0}
    agg = {"cold": [], "settled": []}
    for serial, t0 in sorted((r["request_serial"], r["usec"]) for r in spawns if r["phase"] == "owner_installed"):
        later = [u for u in starts.values() if u > t0]
        if (min(later) if later else end) - t0 < 12e6:
            continue
        out["requests"] += 1
        agg["cold"].append(window(rows, t0, t0 + 3e6))
        agg["settled"].append(window(rows, t0 + 6e6, t0 + 12e6))
    for k, ws in agg.items():
        if not ws:
            continue
        ticks = [t for w in ws for t in w["tick_ms"]]
        hold = {}
        for w in ws:
            for r, v in w["holds_per_s"].items():
                hold[r] = hold.get(r, 0) + v / len(ws)
        out[k] = {"steps_per_s": round(sum(w["steps_per_s"] for w in ws) / len(ws), 1),
                  "native_ticks_per_s": round(sum(w["native_ticks_per_s"] for w in ws) / len(ws), 1),
                  "tick_ms_p50": q(ticks, .5), "tick_ms_p95": q(ticks, .95), "tick_ms_max": q(ticks, 1),
                  "holds_per_s": {r: round(v, 1) for r, v in hold.items()},
                  "draws_per_s": round(sum(w["draws_per_s"] for w in ws) / len(ws), 1),
                  "long_draw_gaps_per_s": round(sum(w["long_draw_gaps_per_s"] for w in ws) / len(ws), 2)}
    try:
        cpu = json.load(open(glob.glob(os.path.join(path, "*-on", "process-cpu.json"))[0]))["summary"]
        mem = json.load(open(glob.glob(os.path.join(path, "*-on", "process-memory.json"))[0]))
        out["cpu_core_equivalents_mean"] = round(cpu["mean_cpu_core_equivalents"], 2)
        out["peak_rss_mb"] = round(max(m.get("peak_rss_bytes") or 0 for m in mem) / 2**20, 1)
    except (IndexError, KeyError, OSError, ValueError):
        pass
    return out


if __name__ == "__main__":
    for p in sys.argv[1:]:
        print(json.dumps(arm(p)))
