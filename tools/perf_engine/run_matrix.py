#!/usr/bin/env python3
"""PERF-ENGINE-001 matrix runner: executes engine_bench combinations, appends JSONL.

Usage:
  run_matrix.py <engine_bench exe> <out.jsonl> screen
  run_matrix.py <engine_bench exe> <out.jsonl> scaling <workload> <side> <warmup> <ticks> [--fine]
  run_matrix.py <engine_bench exe> <out.jsonl> repeat <workload> <side> <workers> <warmup> <ticks> <n> [extra...]
Each line gains "phase" and "run" labels. Keep the machine otherwise idle.
"""
import json, subprocess, sys

WORKLOADS = ["sand_rain", "water_dam", "wave_dam", "pf_dam", "waterwall", "mixed_owner",
             "mixed_owner_plain", "dense_mixed", "fire", "settled", "brine_inertial"]


def run(exe, out, args, labels):
    result = subprocess.run([exe] + [str(a) for a in args], capture_output=True, text=True, timeout=3600)
    line = result.stdout.strip().splitlines()[-1] if result.stdout.strip() else ""
    try:
        row = json.loads(line)
    except json.JSONDecodeError:
        row = {"error": (result.stderr or line)[-400:], "args": [str(a) for a in args]}
    row.update(labels)
    with open(out, "a", encoding="utf-8") as f:
        f.write(json.dumps(row) + "\n")
    print(json.dumps({k: row.get(k) for k in ("workload", "side", "workers", "phase", "ticks_per_s", "tick_p95_ms", "visited_per_tick", "error")}), flush=True)


def main():
    exe, out, mode = sys.argv[1], sys.argv[2], sys.argv[3]
    if mode == "screen":
        for side in (512, 1024, 2048):
            for name in WORKLOADS:
                run(exe, out, [name, side, 6, 10, 60], {"phase": "early", "run": "screen"})
                run(exe, out, [name, side, 6, 400, 60], {"phase": "late", "run": "screen"})
    elif mode == "scaling":
        name, side, warm, ticks = sys.argv[4], int(sys.argv[5]), int(sys.argv[6]), int(sys.argv[7])
        extra = sys.argv[8:]
        for workers in (1, 2, 3, 4, 6, 8, 12):
            run(exe, out, [name, side, workers, warm, ticks] + extra, {"phase": f"w{warm}", "run": "scaling"})
    elif mode == "repeat":
        name, side, workers, warm, ticks, n = sys.argv[4], int(sys.argv[5]), int(sys.argv[6]), int(sys.argv[7]), int(sys.argv[8]), int(sys.argv[9])
        extra = sys.argv[10:]
        for i in range(n):
            run(exe, out, [name, side, workers, warm, ticks] + extra, {"phase": f"w{warm}", "run": f"repeat{i}"})


if __name__ == "__main__":
    main()
