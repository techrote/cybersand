"""Play the same scenes with two native libraries on Windows and compare them.

    python run.py ROOT GODOT_DIR OUT CASE... [--sides Main,Cand] [--reverse]
                  [--workers N] [--ledger] [--uncapped] [--hz N] [--ticks N] [--hold COMMAND]

ROOT holds one folder per side, each with a runnable `godot` project: the same
scripts, one library each. CASE is a Busy Worlds case of tools/destruction
(flood, shutter, shelter, spillway, water, ...) or an owner canvas (silly, adv,
adv2). One fresh process per sample. OUT gets the raw record of every run.
--hold names a command that prints `held` once it owns the machine and lets go
when its input closes; the whole command is measured inside it.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DLL = "addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
DATA = ROOT / "native/bench/data/pf_renaissance"
CANVAS = {"silly": str(DATA / "water-silly-canvas.txt"), "adv": str(DATA / "water-silly-adv-canvas.txt"),
          "adv2": "claude-922-original"}
VIDEO = ["--rendering-method", "forward_plus", "--rendering-driver", "vulkan", "--windowed",
         "--resolution", "1920x1080", "--audio-driver", "Dummy"]
GAME = ["--desk", "--pilot-by-instance", "--lighting", "--picture=balanced"]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def play(args, side, case, label):
    project = args.root / side / "godot"
    profile = args.root / "Profiles" / side
    env = {k: v for k, v in os.environ.items() if not k.startswith("CYBERSAND_")}
    for key, folder in (("APPDATA", "Data"), ("LOCALAPPDATA", "Local"), ("TEMP", "Temp"), ("TMP", "Temp")):
        (profile / folder).mkdir(parents=True, exist_ok=True)
        env[key] = str(profile / folder)
    out = args.out / label
    out.mkdir(parents=True, exist_ok=True)
    env.update(CYBERSAND_MATERIAL_PUBLICATION="blit", CYBERSAND_SOURCE_REVISION=side, PHOTOS="0",
               LIVE=args.live or "", UNCAPPED=str(int(args.uncapped)), LEDGER=str(int(args.ledger)), CASCADE_WORKERS=str(args.workers), CASCADE=case, CASCADE_OUT=str(out))
    result = out / (case + ".json")
    script = HERE / ("live_law.gd" if args.live else "capture_state.gd")
    if case in CANVAS:
        script = HERE / "canvas.gd"
        env.update(CANVAS=CANVAS[case], HZ=str(args.hz), TICKS=str(args.ticks), OUT=str(result))
    began = time.time()
    with (out / (case + ".log")).open("wb") as log:
        code = subprocess.run([str(args.engine / "Godot_v4.7-stable_win64_console.exe"), "--path", str(project), *VIDEO,
                               "--script", str(script), "--", *GAME], env=env, stdout=log, stderr=subprocess.STDOUT,
                              timeout=600).returncode
    text = (out / (case + ".log")).read_text("utf8", "replace")
    if code or not result.exists() or " ERROR:" in text or text.startswith("ERROR:"):
        raise SystemExit(f"{side} {case} exit {code}: see {out / (case + '.log')}")
    row = json.loads(result.read_text("utf8"))
    print(f"{side:6} {case:9} {time.time() - began:5.1f} s", flush=True)
    return row


def quantile(values, q):
    values = sorted(values)
    return values[max(0, -(-len(values) * q // 1).__int__() - 1)] if values else 0.0


def canvas_summary(row):
    frames = row["frames"]
    gaps = [(b[0] - a[0]) / 1000 for a, b in zip(frames, frames[1:])]
    seconds = (frames[-1][0] - frames[0][0]) / 1e6
    done = frames[-1][1] - frames[0][1]
    worst = None
    end = 0
    for first in frames:
        while end < len(frames) and frames[end][0] - first[0] < 1e6:
            end += 1
        if end == len(frames):
            break
        rate = (frames[end][1] - first[1]) * 1e6 / (frames[end][0] - first[0])
        worst = rate if worst is None else min(worst, rate)
    return {"completed_per_second": done / seconds, "draws_per_second": len(gaps) / seconds,
            "pictures_per_second": sum(a[2] != b[2] for a, b in zip(frames, frames[1:])) / seconds,
            "p95": quantile(gaps, .95), "p99": quantile(gaps, .99), "worst_second_tps": worst, "state": row["state"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("root", type=Path)
    parser.add_argument("engine", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("cases", nargs="+")
    parser.add_argument("--sides", default="Main,Cand")
    parser.add_argument("--reverse", action="store_true")
    parser.add_argument("--workers", type=int, default=0)
    parser.add_argument("--hz", type=int, default=60)
    parser.add_argument("--ticks", type=int, default=900)
    parser.add_argument("--ledger", action="store_true")
    parser.add_argument("--uncapped", action="store_true", help="Busy Worlds cases without display or clock limits")
    parser.add_argument("--live", choices=("off", "ramp", "once"), help="change the Water law during the flood")
    parser.add_argument("--hold")
    args = parser.parse_args()
    for name in ("root", "engine", "out"):
        setattr(args, name, getattr(args, name).resolve())
    sides = args.sides.split(",")
    if args.reverse:
        sides.reverse()
    args.out.mkdir(parents=True, exist_ok=True)
    binding = {side: {"native": sha(args.root / side / "godot" / DLL), "rapier": sha(args.root / side / "godot" / RAPIER)}
               for side in sides}
    failed = False
    holder = None
    if args.hold:
        holder = subprocess.Popen(args.hold, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        while (line := holder.stdout.readline()) and b"held" not in line:
            pass
    for case in args.cases:
        label = time.strftime("%H%M%S") + "-" + ("rev" if args.reverse else "fwd") + ("-ledger" if args.ledger else "") + \
            ("-uncapped" if args.uncapped else "") + (f"-live-{args.live}" if args.live else "") + (f"-w{args.workers}" if args.workers else "") + (f"-hz{args.hz}" if case in CANVAS else "")
        rows = {side: play(args, side, case, f"{label}/{side}") for side in sides}
        summary = {side: canvas_summary(row) if case in CANVAS else row["summary"] for side, row in rows.items()}
        census = [[[r[0], *r[2:]] for r in row["turns"]] + row["releases"] if case not in CANVAS else 0 for row in rows.values()]
        for s in summary.values():  # how often the drawn World itself is a new one
            s.setdefault("pictures_per_second", s.get("world_serial_changes", 0) * s["draws_per_second"] / max(1, s.get("frames", 1)))
        same = len({s["state"]["hash"] for s in summary.values()}) == 1 and all(c == census[0] for c in census)
        failed |= not same
        for side in sides:
            s, row = summary[side], rows[side]
            print(f"  {side:5} w{row['workers']}  {s['completed_per_second']:6.1f} turns/s  p95 {s['p95']:5.1f}  p99 {s['p99']:5.1f}  "
                  f"worst s {s['worst_second_tps'] or 0:5.1f}  {s['draws_per_second']:5.1f} fps  {s['pictures_per_second']:5.1f} pictures/s  tick {s['state']['tick']}  {s['state']['hash']}")
        print("  SAME" if same else "  DIFFERENT", case, label, flush=True)
        with (args.out / "summary.jsonl").open("a", encoding="utf8") as log:
            log.write(json.dumps({"case": case, "label": label, "same": same, "binding": binding, "summary": summary}) + "\n")
    if holder:
        holder.stdin.close()
        holder.wait(20)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
