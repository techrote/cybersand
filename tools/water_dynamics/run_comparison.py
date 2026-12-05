#!/usr/bin/env python3
"""Sequential, fail-closed native comparison; no synthetic timing receipts."""
import argparse
import csv
import itertools
import json
from pathlib import Path
import subprocess

PROFILES = {
    "fm": ["variant=fm", "ballistic=0", "facerel=0"],
    "pf": ["variant=2", "ballistic=0", "facerel=0"],
    "pf_bulk": ["variant=b2", "pour=0", "inertia=0", "ballistic=0", "facerel=0"],
    "pf_pour": ["variant=b2", "pour=8", "inertia=0", "ballistic=1", "bcap=4096", "facerel=0"],
    "pf_inertia": ["variant=b2", "pour=8", "inertia=1", "ballistic=1", "bcap=32768", "facerel=0"],
    "wave": ["variant=wavegame"],
    "wave_fast": ["variant=wavefast"],
    "pf_heavy": ["variant=b2", "pour=0", "inertia=1", "ballistic=0", "facerel=0"],
    "pf_industrial": ["variant=b2", "pour=24", "inertia=0", "ballistic=1", "bcap=4096", "facerel=0"],
    "pf_high": ["variant=b2", "pour=16", "inertia=1", "ballistic=1", "bcap=32768", "facerel=0"],
    "wave_balanced": ["variant=wavebalanced"],
}
ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "native/bench/data/water_dynamics"
SCENES = sorted(p.stem for p in DATA.glob("*-canvas.txt"))

def records(stdout, kind):
    return [dict(token.split("=", 1) for token in line.split()[1:])
            for line in stdout.splitlines() if line.startswith(kind + " ")]

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("bench", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--scene", choices=SCENES, nargs="+", default=SCENES)
    p.add_argument("--profile", choices=PROFILES, nargs="+", default=list(PROFILES))
    p.add_argument("--workers", type=int, nargs="+", default=[1, 4, 6])
    p.add_argument("--ticks", type=int, default=600)
    p.add_argument("--warmup", type=int, default=60)
    p.add_argument("--hydro", type=int, default=60, help="Separate behavior lane interval; 0 disables")
    p.add_argument("--repeat", type=int, default=2)
    p.add_argument("--fine", type=int, choices=[0, 1], nargs="+", default=[0])
    p.add_argument("--timeout", type=float, default=600)
    a = p.parse_args()
    if (a.ticks <= 0 or a.warmup < 0 or a.hydro < 0 or a.repeat < 1 or a.timeout <= 0
            or any(not 1 <= n <= 32 for n in a.workers)):
        p.error("invalid bounds")
    bench = a.bench.resolve(strict=True)
    out = a.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    lanes = ["performance"] + (["behavior"] if a.hydro else [])
    failures = 0
    with (out / "register.jsonl").open("w", encoding="utf-8") as register:
        for scene, workers, fine, repeat, lane in itertools.product(a.scene, a.workers, a.fine, range(a.repeat), lanes):
            # Alternating profile order controls simple run-order bias.
            order = a.profile if repeat % 2 == 0 else list(reversed(a.profile))
            for profile in order:
                key = f"{scene}-{workers}w-f{fine}-r{repeat}-{lane}-{profile}"
                csv_path = out / (key + ".csv")
                hydro = a.hydro if lane == "behavior" else 0
                cmd = [str(bench), scene, f"data={DATA}", f"workers={workers}", f"fine={fine}",
                       f"ticks={a.ticks}", f"warmup={a.warmup}", f"hydro={hydro}", f"verify={hydro}",
                       f"csv={csv_path}", "ledger=1", "gas=0", *PROFILES[profile]]
                row = dict(key=key, command=cmd, profile=profile, scene=scene, workers=workers,
                           fine=fine, repeat=repeat, lane=lane, status="FAIL")
                try:
                    result = subprocess.run(cmd, capture_output=True, text=True, timeout=a.timeout)
                    (out / (key + ".stdout")).write_text(result.stdout, encoding="utf-8")
                    (out / (key + ".stderr")).write_text(result.stderr, encoding="utf-8")
                    rr = records(result.stdout, "RESULT")
                    hh = records(result.stdout, "HYDRO")
                    row.update(exit_code=result.returncode, result=rr, hydro=hh)
                    with csv_path.open(newline="", encoding="utf-8") as stream:
                        ticks = list(csv.DictReader(stream))
                    total = a.ticks + a.warmup
                    expected = [0] + list(range(hydro, total + 1, hydro)) if hydro else []
                    if hydro and expected[-1] != total:
                        expected.append(total)
                    if result.returncode == 0 and len(rr) == 1 and len(ticks) == total and \
                            [int(t["tick"]) for t in ticks] == list(range(1, total+1)) and \
                            [int(h["tick"]) for h in hh] == expected:
                        row["status"] = "EXECUTED"
                except (OSError, ValueError, subprocess.TimeoutExpired) as error:
                    row["error"] = repr(error)
                failures += row["status"] != "EXECUTED"
                register.write(json.dumps(row) + "\n")
                register.flush()
    return int(failures != 0)

if __name__ == "__main__":
    raise SystemExit(main())
