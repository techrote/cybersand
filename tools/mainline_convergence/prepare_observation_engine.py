#!/usr/bin/env python3
"""Extract only the authenticated official Godot archive for an observation job."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import zipfile

from published_runtime import ROOT, digest, require


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--archive", type=Path, required=True)
    args = parser.parse_args()
    sys.path.insert(0, str(ROOT / "tools/ci"))
    import mainline_runtime_publication as profile
    algorithm, expected = ("sha256", profile.engine.GODOT_LINUX_SHA256) if args.platform == "linux" else (
        "sha512", profile.engine.windows.GODOT_SHA512)
    with args.archive.open("rb") as stream:
        actual = hashlib.file_digest(stream, algorithm).hexdigest()
    require(actual == expected, "Observation engine archive differs from the repository pin")
    destination = args.archive.with_suffix("")
    require(not destination.exists(), "Observation engine extraction directory is not fresh")
    with zipfile.ZipFile(args.archive) as archive:
        require(archive.testzip() is None, "Observation engine ZIP CRC failure")
        require(all(not Path(name).is_absolute() and ".." not in Path(name).parts for name in archive.namelist()),
                "Unexpected engine archive path")
        archive.extractall(destination)
    name = "Godot_v4.7-stable_linux.x86_64" if args.platform == "linux" else "Godot_v4.7-stable_win64.exe"
    engine = (destination / name).resolve()
    if args.platform == "linux":
        engine.chmod(0o755)
    expected_binary = {"linux": "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
                       "windows": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"}
    require(digest(engine) == expected_binary[args.platform], "Observation engine binary differs from retained witness pin")
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    require(version == profile.engine.GODOT_VERSION, "Observation engine version differs")
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as output:
        output.write("GODOT_OBSERVATION_ENGINE=" + str(engine) + "\n")
    print(json.dumps({"platform": args.platform, "version": version, "binary_sha256": digest(engine),
                      "archive_hash_algorithm": algorithm, "archive_digest": actual}))


if __name__ == "__main__":
    main()
