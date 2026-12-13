#!/usr/bin/env python3
"""Run balanced exact-source native comparisons; never report them as FPS."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import time


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def summary(values):
    ordered = sorted(values)
    import math
    return {"count": len(values), "mean": statistics.mean(values),
            **{f"p{p}": ordered[math.ceil(len(values) * p / 100) - 1]
               for p in (50, 95, 99)}, "worst": ordered[-1]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--fixtures", default="empty,settled,sand_water,water_wave")
    parser.add_argument("--sides", default="512,1024")
    parser.add_argument("--workers", default="1,4")
    parser.add_argument("--samples", type=int, default=180)
    parser.add_argument("--warmup", type=int, default=20)
    parser.add_argument("--projection", choices=("none", "dirty", "full"), default="dirty")
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--rounds", type=int, default=2)
    args = parser.parse_args()
    if min(args.samples, args.rounds, args.timeout) < 1 or args.warmup < 0:
        parser.error("positive samples/rounds/timeout and nonnegative warmup required")
    manifest = json.loads(args.manifest.read_text())
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    script = Path(__file__).with_name("native_frontier.gd")
    engine_sha = sha256(args.godot)
    if engine_sha != manifest["engine_sha256"]:
        raise SystemExit("Engine identity differs from manifest")
    projects = {}
    for arm in manifest["arms"]:
        if sha256(arm["binary"]) != arm["binary_sha256"]:
            raise SystemExit("Native binary identity differs: " + arm["name"])
        project = output / "projects" / arm["name"]
        project.mkdir(parents=True)
        (project / ".godot").mkdir()
        suffix = ".dll" if os.name == "nt" else ".so"
        shutil.copy2(arm["binary"], project / ("native" + suffix))
        shutil.copy2(script, project / "native_frontier.gd")
        (project / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="007 Native Frontier"\n'
            '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        (project / "native.gdextension").write_text(
            '[configuration]\nentry_symbol="cybersand_native_library_init"\n'
            'compatibility_minimum="4.7"\nreloadable=false\n[libraries]\n'
            'linux.debug.x86_64="res://native.so"\nlinux.release.x86_64="res://native.so"\n'
            'windows.debug.x86_64="res://native.dll"\nwindows.release.x86_64="res://native.dll"\n')
        (project / ".godot" / "extension_list.cfg").write_text('res://native.gdextension\n')
        projects[arm["name"]] = project
    records = []
    for fixture in args.fixtures.split(","):
        for side in map(int, args.sides.split(",")):
            for workers in map(int, args.workers.split(",")):
                for repetition in range(args.rounds):
                    arms = manifest["arms"] if repetition % 2 == 0 else list(reversed(manifest["arms"]))
                    for arm in arms:
                        name = f'{fixture}-{side}-w{workers}-r{repetition}-{arm["name"]}'
                        request = {"fixture": fixture, "side": side, "workers": workers,
                                   "samples": args.samples, "warmup": args.warmup,
                                   "projection": args.projection, "arm": arm,
                                   "repetition": repetition, "output": str(output / (name + ".json"))}
                        request_path = output / (name + ".request.json")
                        request_path.write_text(json.dumps(request, indent=2) + "\n")
                        environment = os.environ.copy()
                        environment["CYBERSAND_007_NATIVE_REQUEST"] = str(request_path)
                        command = [str(args.godot.resolve()), "--headless", "--path",
                                   str(projects[arm["name"]]), "--script", "res://native_frontier.gd"]
                        started = time.monotonic()
                        with (output / (name + ".log")).open("wb") as log:
                            try:
                                process = subprocess.run(command, env=environment, stdout=log,
                                                         stderr=subprocess.STDOUT, timeout=args.timeout)
                                returncode = process.returncode
                            except subprocess.TimeoutExpired:
                                returncode = 124
                        record = {"name": name, "command": command, "returncode": returncode,
                                  "elapsed_seconds": time.monotonic() - started, "request": request}
                        if returncode == 0 and Path(request["output"]).is_file():
                            raw = json.loads(Path(request["output"]).read_text())
                            rows = raw["measured_rows"]
                            record["statistics_usec"] = {
                                key: summary([row[key] for row in rows])
                                for key in ("call_usec", "native_usec", "projection_usec")}
                            record["work"] = {key: sum(row[key] for row in rows)
                                              for key in ("moves", "scanned", "scheduler_jobs", "parallel_phases")}
                            record["state"] = {key: raw[key] for key in (
                                "initial_material_sha256", "initial_state_hash", "terminal_material_sha256",
                                "terminal_state_hash", "completed_ticks", "attempted_ticks", "failed")}
                            record["raw_sha256"] = sha256(request["output"])
                        records.append(record)
                        (output / "summary.json").write_text(json.dumps({
                            "schema": "cybersand.007.native-frontier-summary.v1",
                            "engine_sha256": engine_sha, "script_sha256": sha256(script),
                            "runner_sha256": sha256(__file__), "manifest": manifest,
                            "gameplay_fps_measured": False, "records": records}, indent=2) + "\n")
                        print(json.dumps({"name": name, "returncode": returncode,
                                          "seconds": record["elapsed_seconds"]}), flush=True)
                        if returncode != 0:
                            raise SystemExit(returncode)


if __name__ == "__main__":
    main()
