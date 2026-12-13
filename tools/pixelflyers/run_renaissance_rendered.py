#!/usr/bin/env python3
"""Verify six actual rendered expedition witnesses without weakening the old gallery."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
from gate_records import reject_errors

ROUTES = ("alpine_soaring", "canyon_descent", "thermal_archipelago",
          "storm_corridor", "industrial_airlift", "mountain_wave")
PREFIX = "PIXELFLYERS_RENAISSANCE_RESULT "

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def require(condition, message):
    if not condition:
        raise ValueError(message)

def main(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    source = os.environ["CYBERSAND_SOURCE_REVISION"]
    env = os.environ | {"PIXELFLYERS_RENAISSANCE_EVIDENCE": str(output)}
    command = [str(args.godot.resolve()), "--path", str(project), "--rendering-method",
               "gl_compatibility", "--rendering-driver", "opengl3_angle" if os.name == "nt" else "opengl3",
               "--render-thread", "safe", "--audio-driver", "Dummy",
               "--script", "res://tests/pixelflyers/test_renaissance_rendered.gd", "--", "--pixelflyers"]
    log = output / "rendered.log"
    with log.open("w", encoding="utf-8") as stream:
        result = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, env=env, timeout=1500)
    text = log.read_text(encoding="utf-8", errors="replace")
    require(result.returncode == 0, "Actual gallery failed; original log retained")
    reject_errors(text)
    records = [json.loads(line[len(PREFIX):]) for line in text.splitlines() if line.startswith(PREFIX)]
    receipt = json.loads((output / "receipt.json").read_text(encoding="utf-8"))
    require(records == [receipt], "Terminal and retained receipt differ")
    native = "cybersand_native.windows.x86_64.dll" if os.name == "nt" else "libcybersand_native.linux.x86_64.so"
    require(receipt["passed"] is True and receipt["schema"] == "pixelflyers-renaissance-gallery-v1"
            and receipt["source_commit"] == source
            and receipt["native_sha256"] == sha(project / "addons/cybersand_native/bin" / native), "Source or runtime identity differs")
    require(tuple(row["environment"] for row in receipt["principal_runs"]) == ROUTES, "Route population differs")
    require(tuple(row["environment"] for row in receipt["weather"]) == ROUTES, "Weather population differs")
    require(tuple(row["name"] for row in receipt["captures"]) == tuple(x+"-principal" for x in ROUTES), "Capture population differs")
    for image in receipt["captures"]:
        require(image["width"] >= 400 and image["height"] >= 400 and image["sampled_colors"] >= 16
                and image["publication"]["valid"] is True
                and image["sha256"] == sha(output / (image["name"]+".png")), "Actual capture differs")
    for row in receipt["principal_runs"]:
        require(row["physical_steps"] >= 60 and row["native_steps"] > 0 and row["paused"], "Coupled progress or pause witness missing")
    for row in receipt["weather"]:
        require(row["seconds"] > 0 and row["cloud_steps"] > 0 and row["force_valid"] is True, "Weather or force witness missing")
    verified = {"passed": True, "source_commit": source, "native_sha256": receipt["native_sha256"],
                "test_sha256": sha(project / "tests/pixelflyers/test_renaissance_rendered.gd"),
                "log_sha256": sha(log), "receipt_sha256": sha(output / "receipt.json")}
    (output / "verified.json").write_text(json.dumps(verified, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(verified))

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("godot", "project", "output"):
        parser.add_argument("--"+key, type=Path, required=True)
    main(parser.parse_args())
