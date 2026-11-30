#!/usr/bin/env python3
"""Interleaved A/B(/C...) engine_bench matrix (PERF-ENGINE-001D).

Usage: interleaved_matrix.py --exe name=path [--exe name=path ...] --plan <plan> --reps N --out file.jsonl
Plans (fixed in this file so the measurement configuration is recorded):
  reactive   reactive/thermal fixtures at 1024 and 2048, warm 60, 150 ticks
  small      512 / 1024 workloads at workers 1,2,3,4,6,8,12
  scale      sparse/dense/actor scenes at 2048, 3072, 4096 (harness only)
  actors     game_mixed 2048 with 0,1,2,5,10 bodies, cold and settled
  deferred   react_blast with 0/4/16/64 queued explosions per tick (1024, 2048)
  giga       island 1/4/16 at 8192..24576, bounded core scratch, island-only temperature
  density    island 1..64 at a fixed 16384^2 canvas
  pf         PressureFlow dam/sealed, gas on/off, reference/cached_dormant
Each (case, rep) runs every exe back to back, rotating the order per rep, so
drifting machine state affects all arms alike. One JSON line per run.
"""
import argparse, json, subprocess

PLANS = {
    "reactive": [(w, side, 6, 60, 150, []) for side in (1024, 2048) for w in
                 ("react_acid", "react_lava_water", "react_combustion", "react_layered", "react_compound", "game_react_compound")],
    "small": [(w, side, k, 100, 200, []) for side in (512, 1024) for w in ("sand_rain", "water_dam", "wave_dam", "game_mixed", "react_combustion")
              for k in (1, 2, 3, 4, 6, 8, 12)],
    "scale": [(w, side, 6, 60, 120, extra) for side in (2048, 3072, 4096) for (w, extra) in
              (("settled", []), ("game_mixed", []), ("game_mixed", ["--bodies", "5"]), ("sand_rain", []), ("react_combustion", []))],
    # Native-harness scale-out beyond the Workbench (owner request): fixed-activity islands
    # (1 and 4) in growing static Worlds, Mixed with/without actors, and a short dense burn.
    "huge": [(w, side, 6, warm, ticks, extra, env) for side in (2048, 4096, 6144, 8192, 16384) for (w, warm, ticks, extra, env) in
             (("island", 60, 120, [], {"ENGINE_BENCH_ISLANDS": "1"}), ("island", 60, 120, [], {"ENGINE_BENCH_ISLANDS": "4"}),
              ("game_mixed", 60, 60, ["--bodies", "5"], {}))
             if not (w == "game_mixed" and side > 8192)]
             + [("react_combustion", side, 6, 20, 30, [], {}) for side in (6144, 8192)],
    # 001E deferred-event stress: host-queued explosions per tick (0 = scene only).
    "deferred": [("react_blast", side, 6, 30, 150, ["--blasts", str(n)] if n else [], {}) for side in (1024, 2048) for n in (0, 4, 16, 64)],
    # 001E gigapixel (bounded per-core scratch, temperature reserved only at the islands).
    "giga": [("island", side, 6, 60, 120, [], {"ENGINE_BENCH_ISLANDS": str(k), "ENGINE_BENCH_CORES": "8192", "ENGINE_BENCH_TEMP": "islands"})
             for side in (8192, 16384, 24576) for k in (1, 4, 16)],
    # 001E activity density at a fixed 16384^2 canvas: 1..64 identical islands.
    "density": [("island", 16384, 6, 60, 120, [], {"ENGINE_BENCH_ISLANDS": str(k), "ENGINE_BENCH_CORES": "16384", "ENGINE_BENCH_TEMP": "islands"})
                for k in (1, 4, 16, 36, 64)],
    # 001E PressureFlow: open dam and sealed gas rooms, PF_Gas on/off, reference and cached_dormant.
    "pf": [(w, side, 6, 30, 120, [], {"ENGINE_BENCH_PF_GAS": g, "ENGINE_BENCH_PF_VARIANT": v})
           for (w, side) in (("pf_dam", 512), ("pf_dam", 1024), ("pf_dam", 2048), ("pf_sealed", 1024))
           for g in ("1", "0") for v in ("0", "2")],
    "actors": [("game_mixed", 2048, 6, warm, 120, ["--bodies", str(b)] if b else []) for warm in (0, 250) for b in (0, 1, 2, 5, 10)],
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--exe", action="append", required=True)
    ap.add_argument("--plan", required=True, choices=sorted(PLANS))
    ap.add_argument("--reps", type=int, default=2)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    exes = [e.split("=", 1) for e in a.exe]
    with open(a.out, "w") as out:
        for case in PLANS[a.plan]:
            w, side, workers, warm, ticks, extra = case[:6]
            env = dict(__import__("os").environ, **(case[6] if len(case) > 6 else {}))
            if a.only and a.only not in w:
                continue
            for rep in range(a.reps):
                order = exes[rep % len(exes):] + exes[:rep % len(exes)]
                for name, path in order:
                    cmd = [path, w, str(side), str(workers), str(warm), str(ticks), *extra, "--diag"]
                    p = subprocess.run(cmd, capture_output=True, text=True, timeout=7200, env=env)
                    row = {"variant": name, "rep": rep, "cmd": " ".join(cmd[1:]), "exit": p.returncode,
                           "env": case[6] if len(case) > 6 else {}}
                    for line in p.stdout.splitlines():
                        if line.startswith("{"):
                            row.update(json.loads(line))
                    for line in p.stderr.splitlines():
                        if line.startswith("wave_ms_per_tick"):
                            row["wave"] = line
                        if "failed" in line:
                            row["error"] = line.strip()[:200]
                    out.write(json.dumps(row) + "\n")
                    out.flush()
                    print(name, w, side, workers, warm, " ".join(extra), row.get("tick_p50_ms"), row.get("error", ""), flush=True)


if __name__ == "__main__":
    main()
