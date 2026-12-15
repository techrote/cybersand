#!/usr/bin/env python3
"""Run the packaged live Flight Lab independently of the eight layout captures."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

from gate_records import live_rendered_result, reject_errors

PREFIX = "PIXELFLYERS_LIVE_LAB_RESULT "
SCHEMA = "pixelflyers-live-lab-rendered-v1"
CAPTURES = {"live-telemetry", "live-history", "reset-telemetry"}
SOURCE_PATHS = (
    "tests/pixelflyers/test_flight_lab_live_rendered.gd",
    "tests/pixelflyers/test_flight_rendered.gd",
    "scripts/main.gd",
    "scripts/pixelflyers/workbench_flight.gd",
    "scripts/pixelflyers/flight_lab_panel.gd",
    "scripts/pixelflyers/lab_experiments.gd",
)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main(args):
    source = os.environ.get("CYBERSAND_SOURCE_REVISION", "")
    if re.fullmatch(r"[0-9a-f]{40}", source) is None:
        raise ValueError("Explicit exact source revision is required")
    args.output.mkdir(parents=True, exist_ok=False)
    source_before = {name: sha(args.project/name) for name in SOURCE_PATHS}
    native_name = "cybersand_native.windows.x86_64.dll" if os.name == "nt" else "libcybersand_native.linux.x86_64.so"
    native = args.project/"addons/cybersand_native/bin"/native_name
    native_before = sha(native)
    log = args.output/"live-rendered.log"
    env = os.environ | {"PIXELFLYERS_LIVE_RENDERED_EVIDENCE": str(args.output.resolve())}
    command = [str(args.godot.resolve()), "--path", str(args.project.resolve()),
               "--rendering-method", "gl_compatibility", "--rendering-driver",
               "opengl3_angle" if os.name == "nt" else "opengl3", "--render-thread", "safe",
               "--audio-driver", "Dummy", "--script",
               "res://tests/pixelflyers/test_flight_lab_live_rendered.gd", "--", "--pixelflyers"]
    begun = time.monotonic()
    with log.open("w", encoding="utf-8") as stream:
        process = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT,
                                 env=env, timeout=240)
    text = log.read_text(encoding="utf-8", errors="replace")
    if process.returncode:
        print(text[-131072:])
        raise ValueError("Live rendered Flight Lab failed; original log retained")
    reject_errors(text)
    receipt = json.loads((args.output/"receipt.json").read_text(encoding="utf-8"))
    if live_rendered_result(text, expected_display="Windows" if os.name == "nt" else "X11") != receipt:
        raise ValueError("Live rendered terminal record differs from its receipt")
    if receipt.get("schema") != SCHEMA or receipt.get("passed") is not True or receipt.get("failures") != []:
        raise ValueError("Live rendered semantic assertions did not pass")
    if receipt.get("source_commit") != source or receipt.get("checks", 0) < 40:
        raise ValueError("Live rendered source or assertion count missing")
    if receipt.get("native_sha256") != native_before or receipt.get("native_sha256_start") != native_before or sha(native) != native_before:
        raise ValueError("Native runtime identity drifted")
    version = receipt.get("context", {}).get("version", {})
    if [version.get(key) for key in ("major", "minor", "patch")] != [4, 7, 0] or version.get("status") != "stable":
        raise ValueError("Authoritative live renderer requires pinned Godot 4.7 stable")
    if receipt.get("context", {}).get("display") == "headless":
        raise ValueError("Live renderer did not use an actual display")
    frames = receipt.get("captures", [])
    if len(frames) != 3 or {item.get("name") for item in frames} != CAPTURES:
        raise ValueError("Unexpected live rendered capture set")
    for item in frames:
        path = args.output/(item["name"]+".png")
        if item.get("width", 0) < 400 or item.get("height", 0) < 400 or item.get("sampled_colors", 0) < 16 \
                or item.get("sha256") != sha(path) or item.get("publication", {}).get("valid") is not True:
            raise ValueError("Live rendered capture or submitted publication is invalid")
    source_after = {name: sha(args.project/name) for name in SOURCE_PATHS}
    if source_before != source_after:
        raise ValueError("Live rendered source changed while running")
    result = {"schema": "pixelflyers-live-lab-verification-v1", "passed": True,
              "wall_seconds": round(time.monotonic()-begun, 6), "source_commit": source,
              "native_sha256": native_before, "test_sha256": source_before[SOURCE_PATHS[0]],
              "base_test_sha256": source_before[SOURCE_PATHS[1]],
              "source_sha256": source_before, "log_sha256": sha(log),
              "receipt_sha256": sha(args.output/"receipt.json"), "context": receipt["context"]}
    (args.output/"verified.json").write_text(json.dumps(result, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(result))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "project", "output"):
        parser.add_argument("--"+name, type=Path, required=True)
    main(parser.parse_args())
