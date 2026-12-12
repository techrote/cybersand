#!/usr/bin/env python3
"""Sequential, fail-closed native comparison; no synthetic timing receipts."""
import argparse
import csv
import itertools
import hashlib
import json
import math
import re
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
# Additional benchmark-only points; the default eleven-profile campaign stays unchanged.
REFERENCE_PROFILES = list(PROFILES)
PROFILES.update({
    "wave_budget256_large": ["variant=wavebalanced256", "bcap=32768"],
    "wave_budget256_small": ["variant=wavebalanced256", "bcap=4096"],
    "pf_inertia12": ["variant=b2", "pour=12", "inertia=1", "ballistic=1", "bcap=32768", "facerel=0"],
})
ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "native/bench/data/water_dynamics"
SCENES = sorted(p.stem for p in DATA.glob("*-canvas.txt"))
# Fixed authored source regions (x,y,width,height). A mass decrease is net
# drawdown within a region, not flux through an individual face.
PROBES = {
    "lip-006": (8, 0, 232, 224),
    "gorge-006": (8, 0, 562, 224),
    "reservoir-006": (8, 0, 944, 720),
    "spillway-006": (8, 0, 442, 350),
    "floodplain-006": (8, 0, 452, 1016),
    "coast-006": (8, 0, 1016, 1016),
    "river-006": (8, 0, 632, 210),
    "cavern-006": (8, 148, 592, 372),
    "oil-006": (8, 0, 496, 1016),
    "mountain-006": (8, 0, 272, 180),
    "canal-006": (8, 0, 492, 1016),
}

def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def profile_matches(config, profile):
    if len(config) != 1:
        return False
    c = {k: int(v) for k, v in config[0].items()}
    wave = profile.startswith("wave")
    bulk = profile.startswith("pf_")
    pour = {"pf_pour": 8, "pf_inertia": 8, "pf_industrial": 24, "pf_high": 16, "pf_inertia12": 12}.get(profile, 0)
    inertia = profile in ("pf_inertia", "pf_heavy", "pf_high", "pf_inertia12")
    if (c["wave"] != wave or c["pressure"] != profile.startswith("pf")
            or c["bulk"] != bulk or c["pour"] != pour or c["inertia"] != inertia
            or c["ballistic"] != (wave or pour > 0) or c["face"] != 0):
        return False
    if wave:
        rounds, coast, speed, budget, capacity = {
            "wave": (2, 32, 256, 128, 4096),
            "wave_fast": (3, 256, 512, 1024, 32768),
            "wave_balanced": (2, 128, 384, 512, 32768),
            "wave_budget256_large": (2, 128, 384, 256, 32768),
            "wave_budget256_small": (2, 128, 384, 256, 4096),
        }[profile]
        return c["spill"] == 1 and (c["rounds"], c["coast"], c["speed"], c["budget"], c["capacity"]) == (
            rounds, coast, speed, budget, capacity)
    if pour:
        return c["capacity"] == (32768 if inertia else 4096)
    return True

def validated(result, hydro, ticks, total, expected_hydro, scene, workers, fine, samples):
    if len(result) != 1 or len(ticks) != total:
        return False
    row = result[0]
    if (row.get("scene") != scene or int(row["workers"]) != workers or int(row["fine"]) != fine
            or int(row["ticks"]) != samples or not re.fullmatch("[0-9a-f]{16}", row["final_hash"])):
        return False
    times = [float(row[k]) for k in ("p50_ms", "p95_ms", "p99_ms", "max_ms")]
    if not all(math.isfinite(t) and t > 0 for t in times) or times != sorted(times):
        return False
    if [int(t["tick"]) for t in ticks] != list(range(1, total+1)):
        return False
    if [int(h["tick"]) for h in hydro] != expected_hydro:
        return False
    for h in hydro:
        if (int(h["visible"]) + int(h["overfill"]) + int(h["ballistic"])
                != int(h["produced"]) - int(h["consumed"])):
            return False
    return True

def records(stdout, kind):
    return [dict(token.split("=", 1) for token in line.split()[1:])
            for line in stdout.splitlines() if line.startswith(kind + " ")]

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("bench", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--scene", choices=SCENES, nargs="+", default=SCENES)
    p.add_argument("--profile", choices=PROFILES, nargs="+", default=REFERENCE_PROFILES)
    p.add_argument("--scale", type=int, choices=[1,2], default=1, help="Native-only authored geometry magnification")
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
    if any(len(items) != len(set(items)) for items in (a.scene, a.profile, a.workers, a.fine)):
        p.error("duplicate matrix selection")
    bench = a.bench.resolve(strict=True)
    out = a.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    source = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
    identity = {"source": source, "bench_sha256": sha256(bench), "scale": a.scale,
                "scene_sha256": {scene: sha256(DATA / (scene + ".txt")) for scene in a.scene}}
    (out / "identity.json").write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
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
                       f"csv={csv_path}", "ledger=1", "gas=0", "campaign=1", f"scale={a.scale}", *PROFILES[profile]]
                probe = PROBES[scene.removesuffix("-canvas")]
                cmd += [f"probe_{key}={value}" for key, value in zip(("x", "y", "w", "h"), probe)]
                row = dict(key=key, command=cmd, profile=profile, scene=scene, workers=workers, scale=a.scale,
                           fine=fine, repeat=repeat, lane=lane, status="FAIL")
                try:
                    result = subprocess.run(cmd, capture_output=True, text=True, timeout=a.timeout)
                    (out / (key + ".stdout")).write_text(result.stdout, encoding="utf-8")
                    (out / (key + ".stderr")).write_text(result.stderr, encoding="utf-8")
                    rr = records(result.stdout, "RESULT")
                    hh = records(result.stdout, "HYDRO")
                    cc = records(result.stdout, "CONFIG")
                    row.update(exit_code=result.returncode, result=rr, hydro=hh, config=cc)
                    with csv_path.open(newline="", encoding="utf-8") as stream:
                        ticks = list(csv.DictReader(stream))
                    total = a.ticks + a.warmup
                    expected = [0] + list(range(hydro, total + 1, hydro)) if hydro else []
                    if hydro and expected[-1] != total:
                        expected.append(total)
                    dims = [int(n)*a.scale for n in (DATA / (scene + ".txt")).read_text().splitlines()[0].split()]
                    if (result.returncode == 0 and len(rr) == 1 and [int(rr[0]["w"]), int(rr[0]["h"])] == dims
                            and profile_matches(cc, profile)
                            and validated(rr, hh, ticks, total, expected, scene, workers, fine, a.ticks)):
                        row["status"] = "EXECUTED"
                except (OSError, KeyError, ValueError, subprocess.TimeoutExpired) as error:
                    row["error"] = repr(error)
                failures += row["status"] != "EXECUTED"
                register.write(json.dumps(row) + "\n")
                register.flush()
    return int(failures != 0)

if __name__ == "__main__":
    raise SystemExit(main())
