"""What does each character direction really change?

    python3 tools/water_renaissance/directions.py OUT [--bin build/wave_witness] [--starts 0-1] [--only glug,spray]

Runs wave_witness at -100, -50, 0, 50 and 100 of one direction at a time, on the scenes
where that direction should show, and prints the measures a player would notice. A
direction is good when its own measures move steadily from end to end and the others
stay near the base law.
"""
import argparse
import concurrent.futures
import os
from pathlib import Path
import statistics
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).parent))
import witness  # noqa: E402

LEVELS = (-100, -50, 0, 50, 100)
# direction: (scene, measures)
WATCH = {
    "life": (("tank", ("crest", "return", "crest_tick", "rough")), ("splash", ("crest", "rough", "teeth"))),
    "flow": (("glug9", ("half_tick", "flow_p50", "pulse_rate")), ("ledge", ("half_tick", "flow_p50", "reach_p95", "air"))),
    "spray": (("ledge", ("reach_p50", "reach_p95", "blobs", "air", "curtain_run", "half_tick")), ("pools", ("blobs", "reach_p95", "wet_rows"))),
    "glug": (("glug9", ("pulse_rate", "pulse_trough", "pulse_crest", "beads", "blobs", "wet_rows", "half_tick")),
             ("chain", ("pulse_rate", "pulse_trough", "pulse_crest", "pause_share", "beads", "half_tick")),
             ("lowhead", ("pulse_rate", "pulse_trough", "pulse_crest", "beads"))),
    "rest": (("splash", ("crest", "return", "moving_end", "uneven_end")), ("puddle", ("moving_end", "uneven_end"))),
}


def run(binary, out, scene, direction, level, start):
    name = f"{scene}.{direction}{level:+d}.p{start}"
    csv, dist = out / f"{name}.csv", out / f"{name}.dist"
    if not csv.exists():
        command = [binary, scene, f"perturb={start}", f"csv={csv}.part", f"dist={dist}", f"c.{direction}={level}"]
        subprocess.run(command, check=True, stdout=subprocess.DEVNULL)
        os.replace(f"{csv}.part", csv)
    return witness.measures(scene, witness.Run(csv))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--bin", default="build/wave_witness")
    parser.add_argument("--starts", default="0-1")
    parser.add_argument("--only", default=",".join(WATCH))
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    first, _, last = args.starts.partition("-")
    starts = range(int(first), int(last or first) + 1)
    jobs = {}
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        for direction in args.only.split(","):
            for scene, _ in WATCH[direction]:
                for level in LEVELS:
                    if direction == "rest" and level < 0:
                        continue
                    for start in starts:
                        jobs[direction, scene, level, start] = pool.submit(run, args.bin, args.out, scene, direction, level, start)
    for direction in args.only.split(","):
        for scene, names in WATCH[direction]:
            levels = [v for v in LEVELS if (direction, scene, v, starts[0]) in jobs]
            print(f"\n{direction} on {scene}\n{'':16}" + "".join(f"{v:>10}" for v in levels))
            for name in names:
                row = [statistics.median(jobs[direction, scene, v, s].result().get(name, float("nan")) for s in starts) for v in levels]
                print(f"{name:16}" + "".join(f"{v:10.3f}" for v in row))


if __name__ == "__main__":
    main()
