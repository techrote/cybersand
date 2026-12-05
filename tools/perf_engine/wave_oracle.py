#!/usr/bin/env python3
"""PERF-ENGINE-001 differential Wave oracle: per-tick physical_state_hash parity.

Usage: wave_oracle.py <baseline engine_bench> <candidate engine_bench> [--verify <verify build>]
                      [--out results.jsonl] [--only substring]

Every case runs the unmodified baseline (independent control: it contains none
of the candidate's classification) and the candidate with identical arguments,
each writing a hash after every tick from construction (cold start included).
The first diverging tick, if any, is reported. A verify build (candidate with
CYBERSAND_WAVE_VERIFY_NOWET: full computation plus claim checks that terminate
on a false certificate) also runs every case and must exit 0 with baseline
hashes. Candidate worker-count variants compare against the 6-worker baseline.
"""
import argparse, json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

# (name, workload, side, ticks, extra flags, env)
CASES = [
    ("mixed2048_bodies5", "game_mixed", 2048, 300, ["--bodies", "5"], {}),
    ("mixed2048_bodies5_moving", "game_mixed", 2048, 300, ["--bodies", "5", "--move-bodies"], {}),
    ("mixed2048_nobodies", "game_mixed", 2048, 300, [], {}),
    ("mixed2048_region_clip", "game_mixed", 2048, 240, ["--bodies", "5", "--region", "300", "200", "1500", "1700"], {}),
    ("mixed1024_drip", "game_mixed", 1024, 300, ["--bodies", "3", "--drip"], {}),
    ("adversary1024_all", "game_adversary", 1024, 400, ["--bodies", "3", "--move-bodies", "--drip"], {}),
    ("adversary2048", "game_adversary", 2048, 300, [], {}),
    ("adversary1024_plainwave", "wave_adversary", 1024, 300, ["--bodies", "2"], {}),
    ("adversary1024_region", "game_adversary", 1024, 300, ["--bodies", "3", "--region", "130", "130", "900", "900"], {}),
    ("adversary1024_sleep1", "game_adversary", 1024, 300, ["--bodies", "3", "--drip"], {"ENGINE_BENCH_SLEEP_AFTER": "1"}),
    ("adversary1024_sleepmax", "game_adversary", 1024, 300, ["--bodies", "3"], {"ENGINE_BENCH_SLEEP_AFTER": "3600"}),
    ("adversary1024_wake0", "game_adversary", 1024, 300, ["--bodies", "3"], {"ENGINE_BENCH_WAKE_PEAK": "0"}),
    ("adversary1024_wakemax", "game_adversary", 1024, 300, ["--bodies", "3", "--drip"], {"ENGINE_BENCH_WAKE_PEAK": "65535"}),
    ("adversary1024_substeps1", "game_adversary", 1024, 300, ["--bodies", "3"], {"ENGINE_BENCH_SUBSTEPS": "1"}),
    ("adversary1024_substeps8", "game_adversary", 1024, 200, ["--bodies", "3", "--move-bodies"], {"ENGINE_BENCH_SUBSTEPS": "8"}),
    ("mixed2048_relocate_mask", "game_mixed", 2048, 260, ["--bodies", "5", "--relocate"], {}),
    ("adversary1024_relocate_moving", "game_adversary", 1024, 300, ["--bodies", "3", "--relocate", "--move-bodies", "--drip"], {}),
    ("wave512_dam", "wave_dam", 512, 400, [], {}),
    ("wave512_dam_bodies", "wave_dam", 512, 400, ["--bodies", "2", "--move-bodies"], {}),
    ("waterwall1024_bodies", "waterwall", 1024, 300, ["--bodies", "3"], {}),
    ("mixed_owner1024", "mixed_owner", 1024, 300, ["--bodies", "2"], {}),
    ("game_dam1024_moving", "game_dam", 1024, 300, ["--bodies", "4", "--move-bodies"], {}),
]
# 001E "wide" set: non-Wave candidates (ST1, EP1v2, LW1/LW2, LC1) on ordinary,
# PressureFlow, reactive, deferred-event and large sparse Worlds, with sleep/wake
# cycles, region clipping and >256-tick epoch wraps.
WIDE_CASES = [
    ("island4096_sleepwake", "island", 4096, 800, [], {"ENGINE_BENCH_ISLANDS": "2"}),
    ("island4096_region", "island", 4096, 400, ["--region", "1000", "2000", "3900", "4096"], {"ENGINE_BENCH_ISLANDS": "2"}),
    ("island2048_sleep1", "island", 2048, 400, [], {"ENGINE_BENCH_SLEEP_AFTER": "1"}),
    ("water512", "water_dam", 512, 400, [], {}),
    ("pf512", "pf_dam", 512, 300, [], {}),
    ("pf1024_region", "pf_dam", 1024, 300, ["--region", "100", "100", "900", "1000"], {}),
    ("pf1024_bodies", "pf_dam", 1024, 300, ["--bodies", "3", "--move-bodies", "--drip"], {}),
    ("pf2048", "pf_dam", 2048, 200, [], {}),
    ("pf512_gas0", "pf_dam", 512, 300, [], {"ENGINE_BENCH_PF_GAS": "0"}),
    ("pf_sealed1024_gas1", "pf_sealed", 1024, 200, [], {"ENGINE_BENCH_PF_GAS": "1"}),
    ("pf_sealed1024_gas0", "pf_sealed", 1024, 200, [], {"ENGINE_BENCH_PF_GAS": "0"}),
    ("pf_sealed1024_cached", "pf_sealed", 1024, 200, [], {"ENGINE_BENCH_PF_GAS": "1", "ENGINE_BENCH_PF_VARIANT": "1"}),
    ("pf_sealed1024_dormant", "pf_sealed", 1024, 200, ["--bodies", "2", "--move-bodies"], {"ENGINE_BENCH_PF_GAS": "1", "ENGINE_BENCH_PF_VARIANT": "2"}),
    ("pf_sealed512_gas0_dormant", "pf_sealed", 512, 300, [], {"ENGINE_BENCH_PF_GAS": "0", "ENGINE_BENCH_PF_VARIANT": "2"}),
    ("sand1024", "sand_rain", 1024, 300, [], {}),
    ("react_combustion1024", "react_combustion", 1024, 300, [], {}),
    ("react_layered1024", "react_layered", 1024, 300, [], {}),
    ("react_compound1024", "react_compound", 1024, 300, [], {}),
    ("react_lava_water1024", "react_lava_water", 1024, 300, [], {}),
    ("react_acid1024", "react_acid", 1024, 300, [], {}),
    ("game_react_compound1024", "game_react_compound", 1024, 300, ["--bodies", "3", "--move-bodies"], {}),
    ("blast1024_8", "react_blast", 1024, 300, ["--blasts", "8"], {}),
    ("blast2048_32", "react_blast", 2048, 300, ["--blasts", "32"], {}),
    ("brine512", "brine_inertial", 512, 300, [], {}),
    ("mixed2048_bodies5_wide", "game_mixed", 2048, 300, ["--bodies", "5", "--move-bodies"], {}),
]
WIDE_WORKER_VARIANTS = [("island4096_sleepwake", 1), ("blast2048_32", 12), ("pf512", 1), ("pf_sealed1024_gas1", 1), ("react_compound1024", 3), ("water512", 2)]
WORKER_VARIANTS = [("mixed2048_bodies5", 1), ("mixed2048_bodies5", 3), ("adversary1024_all", 1), ("adversary1024_all", 12)]


def run(exe, case, workers, tag, tmp):
    name, workload, side, ticks, flags, env = case
    trace = os.path.join(tmp, f"{name}.{tag}.w{workers}.txt")
    e = dict(os.environ, **env)
    proc = subprocess.run([exe, workload, str(side), str(workers), "0", str(ticks), *flags, "--hash-trace", trace],
                          capture_output=True, text=True, env=e, timeout=3600)
    hashes = []
    if os.path.exists(trace):
        # Every channel after the tick index is compared (physical hash first).
        hashes = [" ".join(line.split()[1:]) for line in open(trace) if line.strip()]
    return proc.returncode, hashes, proc.stderr[-400:]


CHANNELS = ["physical", "state", "projection_pressure_variant", "projection_quiescent", "water_quantity",
            "body_forces", "render_dirty", "activity"]


def first_divergence(a, b):
    for i, (x, y) in enumerate(zip(a, b)):
        if x != y:
            diff = [CHANNELS[k] if k < len(CHANNELS) else str(k) for k, (u, v) in enumerate(zip(x.split(), y.split())) if u != v]
            print(f"  divergence at tick {i + 1}: {diff}", file=sys.stderr)
            return i + 1
    return None if len(a) == len(b) else min(len(a), len(b)) + 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("baseline"); ap.add_argument("candidate")
    ap.add_argument("--verify"); ap.add_argument("--out"); ap.add_argument("--only", default="")
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--set", default="wave", choices=["wave", "wide", "all"])
    args = ap.parse_args()
    global WORKER_VARIANTS
    pool_cases = {"wave": CASES, "wide": WIDE_CASES, "all": CASES + WIDE_CASES}[args.set]
    if args.set == "wide":
        WORKER_VARIANTS = WIDE_WORKER_VARIANTS
    elif args.set == "all":
        WORKER_VARIANTS = WORKER_VARIANTS + WIDE_WORKER_VARIANTS
    cases = [c for c in pool_cases if args.only in c[0]]
    tmp = tempfile.mkdtemp(prefix="wave_oracle_")
    jobs = []
    for c in cases:
        jobs.append((c, args.baseline, 6, "base"))
        jobs.append((c, args.candidate, 6, "cand"))
        if args.verify:
            jobs.append((c, args.verify, 6, "verify"))
    for name, workers in WORKER_VARIANTS:
        for c in cases:
            if c[0] == name:
                jobs.append((c, args.candidate, workers, "cand"))
    with ThreadPoolExecutor(args.jobs) as pool:
        results = list(pool.map(lambda j: (j, run(j[1], j[0], j[2], j[3], tmp)), jobs))
    table = {}
    for (c, _, workers, tag), r in results:
        table[(c[0], tag, workers)] = r
    rows, failed = [], 0
    for c in cases:
        base_rc, base, _ = table[(c[0], "base", 6)]
        for (name, tag, workers), (rc, hashes, err) in table.items():
            if name != c[0] or tag == "base":
                continue
            div = first_divergence(base, hashes)
            ok = base_rc == 0 and rc == 0 and div is None and len(base) == c[3]
            failed += not ok
            row = {"case": name, "build": tag, "workers": workers, "ticks": len(hashes), "exit": rc,
                   "baseline_exit": base_rc, "first_divergent_tick": div, "parity": ok,
                   "final_hash": hashes[-1].split()[0] if hashes else None, "channels": len(hashes[-1].split()) if hashes else 0}
            if not ok:
                row["stderr_tail"] = err
            rows.append(row)
            print(json.dumps(row))
    if args.out:
        with open(args.out, "w") as f:
            for row in rows:
                f.write(json.dumps(row) + "\n")
    print(f"cases {len(cases)} comparisons {len(rows)} failed {failed}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
