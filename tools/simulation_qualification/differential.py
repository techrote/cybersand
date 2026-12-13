#!/usr/bin/env python3
"""Eight-channel per-tick simulation differential oracle.

Fixture source: research closure c87b18e870c2428c1216dc3d5ba8f721c97fb833.

Usage: differential.py <baseline engine_bench> <candidate engine_bench> [--verify <verify build>]
                      [--out results.jsonl] [--only substring]

Every case runs the unmodified baseline (independent control: it contains none
of the candidate's classification) and the candidate with identical arguments,
each writing a hash after every tick from construction (cold start included).
The first diverging tick, if any, is reported. A verify build (candidate with
CYBERSAND_WAVE_VERIFY_NOWET: full computation plus claim checks that terminate
on a false certificate) also runs every case and must exit 0 with baseline
hashes. Candidate worker-count variants compare against the 6-worker baseline.
"""
import argparse, hashlib, json, os, re, subprocess, sys, tempfile
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

# (name, workload, side, ticks, extra flags, env)
from cases import CASES, WIDE_CASES, WORKER_VARIANTS, WIDE_WORKER_VARIANTS


def read_trace(path, ticks):
    rows = []
    for index, line in enumerate(Path(path).read_text(encoding="utf-8").splitlines(), 1):
        fields = line.split()
        if len(fields) != 9 or fields[0] != str(index):
            raise ValueError(f"invalid tick/channel count at line {index}")
        if not all(re.fullmatch(r"[0-9a-f]{16}", fields[k]) for k in (1, 2, 3, 4, 6, 7)):
            raise ValueError(f"invalid digest at tick {index}")
        activity = fields[8].split("/")
        if not fields[5].isdecimal() or len(activity) != 5 or not all(v.isdecimal() for v in activity):
            raise ValueError(f"invalid quantity/activity at tick {index}")
        rows.append(" ".join(fields[1:]))
    if len(rows) != ticks:
        raise ValueError(f"expected {ticks} ticks, observed {len(rows)}")
    return rows


def run(exe, case, workers, tag, tmp):
    name, workload, side, ticks, flags, overrides = case
    trace = os.path.join(tmp, f"{name}.{tag}.w{workers}.txt")
    env = {k: v for k, v in os.environ.items() if not k.startswith("ENGINE_BENCH_")}
    env.update({"ENGINE_BENCH_PJT": "2", **overrides})
    command = [exe, workload, str(side), str(workers), "0", str(ticks), *flags, "--hash-trace", trace]
    try:
        proc = subprocess.run(command, capture_output=True, text=True, env=env, timeout=3600)
        Path(trace + ".log").write_text(proc.stdout + proc.stderr, encoding="utf-8")
        if proc.returncode != 0:
            return proc.returncode, [], proc.stderr[-1200:]
        return 0, read_trace(trace, ticks), proc.stderr[-1200:]
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        return 1, [], str(error)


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
    ap.add_argument("--trace-dir", type=Path, help="preserve bounded raw traces and process logs for CI evidence")
    ap.add_argument("--jobs", type=int, default=1)
    ap.add_argument("--set", default="all", choices=["wave", "wide", "all"])
    args = ap.parse_args()
    global WORKER_VARIANTS
    pool_cases = {"wave": CASES, "wide": WIDE_CASES, "all": CASES + WIDE_CASES}[args.set]
    if args.set == "wide":
        WORKER_VARIANTS = WIDE_WORKER_VARIANTS
    elif args.set == "all":
        WORKER_VARIANTS = WORKER_VARIANTS + WIDE_WORKER_VARIANTS
    cases = [c for c in pool_cases if args.only in c[0]]
    if not cases or args.jobs < 1:
        ap.error("require a nonempty case selection and positive job count")
    paths = [args.baseline, args.candidate] + ([args.verify] if args.verify else [])
    identities = {path: hashlib.sha256(Path(path).read_bytes()).hexdigest() for path in paths}
    tmp = str(args.trace_dir) if args.trace_dir else tempfile.mkdtemp(prefix="simulation_oracle_")
    Path(tmp).mkdir(parents=True, exist_ok=True)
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
        base_rc, base, base_err = table[(c[0], "base", 6)]
        for (name, tag, workers), (rc, hashes, err) in table.items():
            if name != c[0] or tag == "base":
                continue
            div = first_divergence(base, hashes)
            ok = base_rc == 0 and rc == 0 and div is None and len(base) == c[3]
            failed += not ok
            row = {"case": name, "build": tag, "workers": workers, "ticks": len(hashes), "exit": rc,
                   "baseline_exit": base_rc, "first_divergent_tick": div, "parity": ok,
                   "executable_sha256": identities, "configuration": {"parallel_job_threshold": 2, "overrides": c[5]},
                   "final_hash": hashes[-1].split()[0] if hashes else None, "channels": len(hashes[-1].split()) if hashes else 0}
            if not ok:
                row["stderr_tail"] = err
                row["baseline_stderr_tail"] = base_err
            rows.append(row)
            print(json.dumps(row))
    if args.out:
        with open(args.out, "w") as f:
            for row in rows:
                f.write(json.dumps(row) + "\n")
    print(f"cases {len(cases)} comparisons {len(rows)} failed {failed}")
    for path, expected in identities.items():
        if hashlib.sha256(Path(path).read_bytes()).hexdigest() != expected:
            raise RuntimeError("executable changed during qualification: " + path)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
