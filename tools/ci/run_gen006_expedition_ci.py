#!/usr/bin/env python3
"""Verify retained native inputs before real GEN-006 expedition execution."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import zipfile
from run_windows_godot_regressions import native_input_paths, GODOT_SHA512, GODOT_VERSION
from check_repository import verify_rapier_overrides

ROOT = Path(__file__).resolve().parents[2]


def sha(path, algorithm="sha256"):
    return hashlib.new(algorithm, path.read_bytes()).hexdigest()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--archive", type=Path, required=True)
    p.add_argument("--engine-dir", type=Path, required=True)
    p.add_argument("--receipt", type=Path, required=True)
    args = p.parse_args()
    platform = "windows" if os.name == "nt" else "linux"
    expected = "cybersand_native.windows.x86_64.dll" if platform == "windows" else "libcybersand_native.linux.x86_64.so"
    provenance = ROOT / "godot/addons/cybersand_native" / ("runtime-provenance.json" if platform == "windows" else "runtime-provenance.linux.json")
    manifest = json.loads(provenance.read_text(encoding="utf-8"))
    artifact = ROOT / "godot/addons/cybersand_native/bin" / expected
    require(manifest.get("schema_version") == 1 and manifest.get("artifact") == artifact.relative_to(ROOT).as_posix(),
            "Incorrect retained runtime provenance")
    paths = native_input_paths(ROOT)
    actual = {path: hashlib.sha256((ROOT / path).read_bytes().replace(b"\r\n", b"\n")).hexdigest() for path in paths}
    require(bool(paths) and actual == manifest.get("source_inputs"), "Retained runtime native source inputs differ; rebuild required")
    require(sha(artifact) == manifest["sha256"] and artifact.stat().st_size == manifest["size"],
            "Retained runtime bytes differ from provenance")
    require(subprocess.check_output(["git", "diff", "--quiet", "HEAD", "--", *sorted(paths)], cwd=ROOT) == b"",
            "Native source changed relative to checkout")
    rapier = json.loads((ROOT / "godot/third_party/rapier2d.lock.json").read_text(encoding="utf-8"))
    errors = verify_rapier_overrides(ROOT, rapier)
    require(not errors, "Selected Rapier provenance differs: " + "; ".join(errors))
    if platform == "windows":
        require(sha(args.archive, "sha512") == GODOT_SHA512, "Pinned Windows Godot archive mismatch")
        executable = "Godot_v4.7-stable_win64.exe"
    else:
        editor = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text(encoding="utf-8"))["editor"]
        require(sha(args.archive) == editor["sha256"] and args.archive.stat().st_size == editor["size"],
                "Pinned Linux Godot archive mismatch")
        executable = "Godot_v4.7-stable_linux.x86_64"
    args.engine_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(args.archive) as bundle:
        require(bundle.testzip() is None, "Godot archive corrupt")
        bundle.extractall(args.engine_dir)
    engine = args.engine_dir / executable
    if platform == "linux":
        engine.chmod(0o755)
    version = subprocess.check_output([str(engine.resolve()), "--version"], text=True, timeout=30).strip()
    require(version == GODOT_VERSION, "Unexpected engine version")
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    require(source == os.environ.get("GITHUB_SHA", source), "Unexpected checked-out source")
    receipt = {"schema": "gen006-retained-runtime-reuse-v1", "platform": platform,
               "application_source": source, "native_build_commit": manifest["build_commit"],
               "native_source_commit": manifest["source_commit"], "native_source_inputs": actual,
               "native_sha256": sha(artifact), "native_bytes": artifact.stat().st_size,
               "godot_version": version, "godot_sha256": sha(engine),
               "provenance_sha256": sha(provenance), "new_native_build": False}
    args.receipt.parent.mkdir(parents=True, exist_ok=True)
    args.receipt.write_text(json.dumps(receipt, indent=2, sort_keys=True)+"\n", encoding="utf-8")
    print(json.dumps({k:v for k,v in receipt.items() if k!="native_source_inputs"}))


if __name__ == "__main__":
    main()
