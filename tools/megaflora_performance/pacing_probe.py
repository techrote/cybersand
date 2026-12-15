"""Run the headless worker-pacing probe under CPU contention (diagnostic only).

`pacing_probe.gd` reproduces only the Workbench worker's pacing arithmetic:
16,667 us deadlines, 250 us `CyberNativeCellWorld.precise_delay_usec` polls and
debt dropped beyond `MAX_BACKLOG_TICKS` (3) intervals. CPU-bound GDScript hog
threads stand in for software-rasterizer threads. It is a scheduler witness,
not a CyberSand World, renderer or regression-case measurement, and it never
qualifies or relabels the graphical case.

    python tools/megaflora_performance/pacing_probe.py --godot <Godot 4.7 binary> \
        --output build/pacing-probe.jsonl

Each variant is one fresh headless process restricted to `--cpus` logical CPUs.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROBE = Path(__file__).resolve().with_name("pacing_probe.gd")
VARIANTS = (
    {"hogs": 0, "priority": "normal"},
    {"hogs": 4, "priority": "normal"},
    {"hogs": 8, "priority": "normal"},
    {"hogs": 8, "priority": "high"},
    {"hogs": 8, "priority": "normal", "backlog": 12},
)


def _restrict(pid: int, cpus: int) -> None:
    mask = (1 << cpus) - 1
    if sys.platform == "win32":
        import ctypes
        kernel = ctypes.windll.kernel32
        handle = kernel.OpenProcess(0x0200 | 0x0400, False, pid)  # SET_INFORMATION | QUERY_INFORMATION
        if not handle or not kernel.SetProcessAffinityMask(handle, mask):
            raise OSError("SetProcessAffinityMask failed")
        kernel.CloseHandle(handle)
    else:
        os.sched_setaffinity(pid, set(range(cpus)))


def run_variant(godot: str, variant: dict, cpus: int, seconds: float) -> dict:
    env = dict(os.environ, PROBE_HOGS=str(variant["hogs"]), PROBE_PRIORITY=variant["priority"],
               PROBE_SECONDS=str(seconds))
    env.pop("PROBE_BACKLOG", None)
    if "backlog" in variant:
        env["PROBE_BACKLOG"] = str(variant["backlog"])
    command = [godot, "--headless", "--path", str(ROOT / "godot"), "--script", PROBE.as_posix()]
    process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, text=True)
    _restrict(process.pid, cpus)
    output, _ = process.communicate(timeout=seconds + 120)
    for line in output.splitlines():
        if line.startswith("PACING_PROBE "):
            result = json.loads(line[len("PACING_PROBE "):])
            result["cpus"] = cpus
            return result
    return {"error": "no PACING_PROBE line", "returncode": process.returncode, "variant": variant,
            "tail": output.splitlines()[-20:]}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--godot", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--cpus", type=int, default=4)
    parser.add_argument("--seconds", type=float, default=20.0)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    failed = False
    with args.output.open("a", encoding="utf-8") as handle:
        for variant in VARIANTS:
            result = run_variant(args.godot, variant, args.cpus, args.seconds)
            failed = failed or "error" in result
            handle.write(json.dumps(result, sort_keys=True) + "\n")
            print(json.dumps(result, sort_keys=True), flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
