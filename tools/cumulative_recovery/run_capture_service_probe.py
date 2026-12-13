#!/usr/bin/env python3
"""Retain one bounded local Linux capture-service experiment and actual exit."""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import resource
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]

def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--label", required=True)
    a = p.parse_args()
    if not a.label.replace("-", "").isalnum():
        p.error("A plain unique experiment label is required")
    a.output.mkdir(parents=True, exist_ok=True)
    log = a.output / (a.label + ".log")
    receipt = a.output / (a.label + "-process.json")
    if log.exists() or receipt.exists():
        p.error("Original experiment outputs must not be overwritten")
    paths = ["godot/tests/probe_recovery_capture_service.gd", "godot/scripts/simulation_worker.gd",
             "godot/scripts/workbench_paint_editor_executor.gd", "godot/tests/test_art_undo.gd",
             "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
             "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"]
    inputs = {name: digest(ROOT / name) for name in paths}
    command = ["taskset", "-c", "0-4", str(a.godot.resolve()), "--headless", "--audio-driver", "Dummy",
               "--path", str(ROOT / "godot"), "--script", "res://tests/probe_recovery_capture_service.gd"]
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    started = time.monotonic()
    value = {"label": a.label, "command": command, "timeout_seconds": 180, "timed_out": False,
             "started_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
             "source_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
             "inputs_before": inputs, "engine_sha256": digest(a.godot),
             "scope": "Local headless causal experiment on five selected CPUs; no hosted or physical acceptance"}
    with log.open("xb") as stream:
        try:
            child = subprocess.run(command, env=dict(os.environ, GODOT_SILENCE_ROOT_WARNING="1", ART_UNDO_WORKERS="1"),
                                   stdout=stream, stderr=subprocess.STDOUT, timeout=180)
            value["returncode"] = child.returncode
        except subprocess.TimeoutExpired:
            value.update(timed_out=True, returncode=None)
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    value.update(wall_seconds=time.monotonic()-started, cpu_user_seconds=after.ru_utime-before.ru_utime,
                 cpu_system_seconds=after.ru_stime-before.ru_stime, log_sha256=digest(log),
                 inputs_after={name: digest(ROOT / name) for name in paths})
    value["immutable_inputs"] = value["inputs_before"] == value["inputs_after"]
    receipt.write_text(json.dumps(value, indent=2, sort_keys=True)+"\n")
    print(json.dumps({key: value[key] for key in ("label", "returncode", "timed_out", "wall_seconds", "immutable_inputs")}))
    return 124 if value["timed_out"] else value["returncode"] if value["immutable_inputs"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
