#!/usr/bin/env python3
"""Recheck immutable hosted bytes and original receipt semantics; run no app."""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path, PurePosixPath
import stat
import subprocess
import tempfile
import zipfile

SOURCE = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
TREE = "b73f3d399a52b0877a0cd9c9733215dea3058cfc"
ARTIFACTS = {
    "windows-build": (15671616836, 11430645, "d3953805fd50d014350143474dfdcd91323912579db300cd0d9bc6eae781e5b5"),
    "linux-build": (15671474633, 2328295, "95e15ea91ccb843a5d3a30a6b4dd45925ad74e5039728d3b6e8e2f5e3d4b4595"),
    "windows-legacy": (15672348330, 9632088, "e79a022968994d3085deb4f2f9ae280cd20dda451af1aace8975a810853bb173"),
}


def require(value, message):
    if not value:
        raise ValueError(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--downloads", required=True, type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    root = args.source_root.resolve(strict=True)
    for expression, expected in (("HEAD", SOURCE), ("HEAD^{tree}", TREE)):
        observed = subprocess.check_output(["git", "-C", str(root), "rev-parse", expression], text=True).strip()
        require(observed == expected, "Use the exact qualified application source and tree")
    spec = importlib.util.spec_from_file_location("frozen_legacy_qualification", root / "tools/material_convergence/legacy_app.py")
    require(spec is not None and spec.loader is not None, "Missing frozen legacy validator")
    legacy = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(legacy)
    with tempfile.TemporaryDirectory(prefix="CyberSand Independent Receipt Review ") as temporary:
        expanded = Path(temporary)
        archives = []
        for name, (artifact_id, size, expected) in ARTIFACTS.items():
            path = args.downloads / (name + ".zip")
            require(path.is_file() and not path.is_symlink() and path.stat().st_size == size, "Missing or aliased original ZIP: " + name)
            with path.open("rb") as stream:
                require(hashlib.file_digest(stream, "sha256").hexdigest() == expected, "Original ZIP digest differs: " + name)
            with zipfile.ZipFile(path) as archive:
                names = set()
                for entry in archive.infolist():
                    member = PurePosixPath(entry.filename)
                    require(not member.is_absolute() and ".." not in member.parts and "\\" not in entry.filename and
                            ":" not in entry.filename and entry.filename not in names and
                            not stat.S_ISLNK(entry.external_attr >> 16), "Unsafe or duplicate ZIP member")
                    names.add(entry.filename)
                require(archive.testzip() is None, "Original ZIP CRC differs")
                archive.extractall(expanded / name)
            archives.append({"artifact_id": artifact_id, "name": name, "bytes": size, "sha256": expected})
        candidates = {}
        for platform, path in (("windows", expanded / "windows-build"),
                               ("linux", expanded / "linux-build/build/renaissance-linux")):
            candidate = legacy.custody.verify(root, path, platform)
            require(candidate["run_id"] == "47004333542" and candidate["run_attempt"] == "1" and
                    candidate["toolchain_drift"] is False, "Candidate producer identity or toolchain differs")
            candidates[platform] = candidate
        execution = legacy.verify_execution(expanded / "windows-legacy/legacy-botanical", candidates["windows"],
            "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c")
        result = {"source_commit": SOURCE, "source_tree": TREE, "run_id": 47004333542, "run_attempt": 1,
                  "archives": archives, "native_sha256": {key: value["native_sha256"] for key, value in candidates.items()},
                  "legacy_platform": "windows", "legacy_status": execution["status"], "legacy_scenes": len(execution["completion"]["landscapes"]),
                  "legacy_captures": len(execution["required_frames"]), "legacy_checks": execution["completion"]["checks"],
                  "target_execution_repeated": False, "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    if args.output:
        with args.output.open("x", encoding="utf-8") as stream:
            stream.write(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result))


if __name__ == "__main__":
    main()
