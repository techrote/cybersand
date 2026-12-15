"""Replay the M5-TOWER-CONTINUATION-006 Fragmentation Tower matrix.

Runs godot/tests/probe_object_shard_m5_tower_jam.gd once per combination and
writes one JSON per run plus matrix.json. Observation only: it qualifies
nothing and publishes nothing. Example:

  python tools/m5_tower_continuation/run_matrix.py --godot /path/Godot \\
      --out /tmp/tower-matrix --segments 1 2 4 8 16 --jam 0 1 2 --workers 1 4

Each process gets private XDG/APPDATA directories. --cpus (Linux only) pins
each process with taskset; --parallel bounds concurrent processes.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import itertools
import json
import os
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def run_one(args: argparse.Namespace, segments: int, jam: int, workers: int, slot: int) -> dict:
    label = f"s{segments}-j{jam}-w{workers}" + (f"-g{args.route_gap}" if args.route_gap else "")
    out = pathlib.Path(args.out) / label
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(out / key.lower())
    command = [args.godot, "--headless", "--path", str(ROOT / "godot"), "--script",
               "res://tests/probe_object_shard_m5_tower_jam.gd", "--",
               f"--segments={segments}", f"--jam={jam}", f"--workers={workers}",
               f"--intervals={args.intervals}", f"--route-gap={args.route_gap}", f"--out={out / 'result.json'}"]
    if args.cpus and sys.platform.startswith("linux"):
        cpus = args.cpus[slot % len(args.cpus)]
        command = ["taskset", "-c", cpus] + command
    completed = subprocess.run(command, env=env, capture_output=True, text=True, timeout=args.timeout)
    (out / "log.txt").write_text(completed.stdout + completed.stderr)
    summary = {"label": label, "returncode": completed.returncode}
    for line in completed.stdout.splitlines():
        if line.startswith("PROBE_M5_TOWER_JAM "):
            summary.update(json.loads(line[len("PROBE_M5_TOWER_JAM "):]))
    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--segments", type=int, nargs="+", default=[1, 2, 4, 8, 16])
    parser.add_argument("--jam", type=int, nargs="+", default=[0, 1, 2])
    parser.add_argument("--workers", type=int, nargs="+", default=[1])
    parser.add_argument("--intervals", type=int, default=360)
    parser.add_argument("--route-gap", type=int, default=0)
    parser.add_argument("--parallel", type=int, default=1)
    parser.add_argument("--cpus", nargs="*", default=[], help="taskset CPU lists, one per parallel lane")
    parser.add_argument("--timeout", type=int, default=1800)
    args = parser.parse_args()
    combos = list(itertools.product(args.segments, args.jam, args.workers))
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.parallel)) as pool:
        results = list(pool.map(lambda item: run_one(args, *item[1], item[0]), enumerate(combos)))
    pathlib.Path(args.out, "matrix.json").write_text(json.dumps(results, indent=2))
    for r in results:
        print(f"{r['label']:>12} rc={r.get('returncode')} tick={r.get('tick')} held={r.get('held_tick')} "
              f"arrests={r.get('arrests')} p50={r.get('p50_usec')} p99={r.get('p99_usec')} max={r.get('max_usec')} "
              f"hash={str(r.get('hash'))[:12]} {r.get('predicate', '')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
