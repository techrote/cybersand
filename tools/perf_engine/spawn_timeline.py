#!/usr/bin/env python3
"""Per-second timeline after each spawn admission in a PUBPRES gameplay recording.

Usage: spawn_timeline.py <segment-0.jsonl> [--bins 12] [--json]
For every spawn request with an `owner_installed` row (admission), splits the
interval up to the next request (or the end of the recording) into 1 s bins and
reports physical steps/s (step rows), native ticks/s (advance of the step rows'
native_tick), draws/s, the largest draw gap and draw gaps > 33.4 ms. The mean
over requests per bin separates the post-spawn warm-up from settled cadence.
"""
import json, sys


def load(path):
    lines = open(path, encoding="utf-8").read().splitlines()
    fields = json.loads(lines[1])["fields"]
    rows = []
    for line in lines[2:]:
        if line.startswith("["):
            values = json.loads(line)
            names = fields.get(values[0])
            if names:
                rows.append(dict(zip(names, values)))
    return rows


def timeline(path, bins=12):
    rows = load(path)
    spawns = [r for r in rows if r["type"] == "spawn"]
    starts = {}
    for r in spawns:
        starts.setdefault(r["request_serial"], r["usec"])
    installed = {r["request_serial"]: r["usec"] for r in spawns if r["phase"] == "owner_installed"}
    end_of_recording = max(r.get("usec", 0) or 0 for r in rows)
    steps = [r for r in rows if r["type"] == "step"]
    draws = sorted(r["usec"] for r in rows if r["type"] == "draw")
    out = []
    for serial, t0 in sorted(installed.items(), key=lambda kv: kv[1]):
        later = [u for s, u in starts.items() if u > t0]
        t_end = min(later) if later else end_of_recording
        per = []
        for b in range(bins):
            a, z = t0 + b * 1_000_000, t0 + (b + 1) * 1_000_000
            if z > t_end:
                break
            st = [r for r in steps if a <= r["usec"] < z]
            ticks = [r["native_tick"] for r in st if isinstance(r.get("native_tick"), int) and r["native_tick"] >= 0]
            dr = [u for u in draws if a <= u < z]
            gaps = [y - x for x, y in zip(dr, dr[1:])]
            per.append({"bin": b, "steps": len(st), "native_ticks": (max(ticks) - min(ticks)) if len(ticks) > 1 else 0,
                        "draws": len(dr), "max_draw_gap_ms": round(max(gaps) / 1000, 1) if gaps else None,
                        "draw_gaps_over_33ms": sum(g > 33_400 for g in gaps)})
        out.append({"request": serial, "admitted_usec": t0, "window_s": round((t_end - t0) / 1e6, 2), "bins": per})
    return out


def main():
    args = sys.argv[1:]
    bins = int(args[args.index("--bins") + 1]) if "--bins" in args else 12
    paths = [a for i, a in enumerate(args) if not a.startswith("--") and (i == 0 or args[i - 1] != "--bins")]
    for path in paths:
        result = timeline(path, bins)
        if "--json" in args:
            print(json.dumps({"path": path, "requests": result}))
            continue
        print(path)
        for req in result:
            cells = " ".join(f"{b['steps']:>3}/{b['native_ticks']:>3}/{b['draws']:>3}" for b in req["bins"])
            print(f"  req {req['request']:>2} window {req['window_s']:>5}s  steps/ticks/draws per s: {cells}")
        width = max((len(r["bins"]) for r in result), default=0)
        mean = []
        for b in range(width):
            vals = [r["bins"][b] for r in result if len(r["bins"]) > b]
            mean.append(f"{sum(v['steps'] for v in vals) / len(vals):5.1f}/{sum(v['native_ticks'] for v in vals) / len(vals):5.1f}")
        print("  mean steps/ticks by second:", " ".join(mean))


if __name__ == "__main__":
    main()
