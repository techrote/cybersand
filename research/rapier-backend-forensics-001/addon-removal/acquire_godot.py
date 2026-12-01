#!/usr/bin/env python3
"""Acquire the exact Godot executable used by the original addon controls."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

URL = "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_linux.x86_64.zip"
ZIP_SHA = "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c"
BINARY = "Godot_v4.7-stable_linux.x86_64"
BINARY_SHA = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    archive = args.output / "godot.zip"
    subprocess.run(["curl", "--fail", "--location", "--retry", "2", "--connect-timeout", "30",
                    "--max-time", "300", "--output", str(archive), URL], timeout=1000, check=True)
    if sha(archive) != ZIP_SHA:
        raise SystemExit("Godot archive identity mismatch")
    with zipfile.ZipFile(archive) as package:
        with package.open(BINARY) as src, (args.output / BINARY).open("wb") as dest:
            while block := src.read(1024 * 1024):
                dest.write(block)
    binary = args.output / BINARY
    if sha(binary) != BINARY_SHA:
        raise SystemExit("Godot executable identity mismatch")
    binary.chmod(0o755)
    (args.output / "acquisition.json").write_text(json.dumps({
        "url": URL, "archive_sha256": ZIP_SHA, "binary_sha256": BINARY_SHA,
        "binary_bytes": binary.stat().st_size,
    }, indent=2) + "\n")
    print(json.dumps({"binary": str(binary), "sha256": BINARY_SHA}))


if __name__ == "__main__":
    main()
