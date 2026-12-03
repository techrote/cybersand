#!/usr/bin/env python3
"""Acquire and authenticate the pinned official graphical qualification engine."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import zipfile
import common as c

ARCHIVES = {
    "linux": ("linux.x86_64", "sha256", "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c"),
    "windows": ("win64.exe", "sha512", "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9"),
}
WINDOWS_ENGINE = "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"
WINDOWS_CONSOLE = "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    target = c.platform()
    suffix, algorithm, expected = ARCHIVES[target]
    name = "Godot_v4.7-stable_" + suffix
    archive = output / (name + ".zip")
    subprocess.run(["curl.exe" if os.name == "nt" else "curl", "--fail", "--location", "--retry", "3",
                    "--connect-timeout", "30", "--max-time", "600", "--output", str(archive),
                    "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/" + archive.name],
                   check=True, timeout=900)
    with archive.open("rb") as stream:
        c.need(hashlib.file_digest(stream, algorithm).hexdigest() == expected, "Official engine archive identity differs")
    entries = {"Godot_v4.7-stable_linux.x86_64"} if target == "linux" else {
        "Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe"}
    with zipfile.ZipFile(archive) as bundle:
        c.need(set(bundle.namelist()) == entries and bundle.testzip() is None, "Unexpected official engine archive")
        bundle.extractall(output / "engine")
    engine = output / "engine" / name
    wrapper = engine
    if target == "linux":
        engine.chmod(0o755)
    else:
        wrapper = output / "engine/Godot_v4.7-stable_win64_console.exe"
        c.need(c.digest(engine) == WINDOWS_ENGINE and c.digest(wrapper) == WINDOWS_CONSOLE, "Pinned Windows executables differ")
    c.need(subprocess.check_output([str(wrapper), "--version"], text=True, timeout=30).strip() == c.VERSION,
           "Pinned engine version differs")
    record = {"platform": target, "version": c.VERSION, "engine": str(engine), "engine_sha256": c.digest(engine),
              "wrapper": str(wrapper), "archive": str(archive), "archive_algorithm": algorithm,
              "archive_digest": expected, "retained_runtime": c.runtime(c.ROOT, target)}
    c.write_json(output / "ENGINE.json", record)
    if os.environ.get("GITHUB_ENV"):
        with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as stream:
            # Direct Popen of the actual engine preserves PID-based process RSS.
            # The console wrapper is reserved for the installed owner launcher.
            for key, value in {"GODOT_EXE": engine, "GODOT_CONSOLE": wrapper, "GODOT_ARCHIVE": archive}.items():
                stream.write(key + "=" + str(value) + "\n")
    print(json.dumps(record), flush=True)


if __name__ == "__main__":
    main()
