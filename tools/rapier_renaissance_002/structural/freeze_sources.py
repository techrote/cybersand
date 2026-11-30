#!/usr/bin/env python3
"""Refresh the portable research-only frozen source bundle from exact Git refs."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

BASELINE = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
BRIDGE = "eac25f8f8994ec4d2f52a35862a5ca18b6f1f275"
FILES = [(BRIDGE, "godot/scripts/" + name) for name in [
    "object_shard_physics_bridge.gd", "object_shard_motion_recovery.gd",
    "object_shard_constraint_geometry.gd"]] + [(BASELINE, "godot/addons/godot-rapier2d/" + name) for name in [
    "godot-rapier2d.gdextension", "runtime-provenance.linux.json", "runtime-provenance.windows.json"]]
FILES += [(BRIDGE, path) for path in ["native/src/object_shard.cpp",
    "native/include/cybersand/object_shard.hpp", "native/include/cybersand/precision_storage.hpp",
    "native/include/cybersand/material.hpp", "native/include/cybersand/interaction_rules.hpp"]]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source-repo", type=Path, required=True)
    args = p.parse_args()
    root = Path(__file__).resolve().parent / "frozen"
    entries = []
    for ref, path in FILES:
        raw = subprocess.run(["git", "-C", str(args.source_repo), "show", f"{ref}:{path}"],
                             check=True, capture_output=True).stdout
        target = root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)
        entries.append({"source": ref, "path": path, "bytes": len(raw),
                        "sha256": hashlib.sha256(raw).hexdigest(),
                        "git_blob_sha1": hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()})
    (root / "manifest.json").write_text(json.dumps({"schema": "cybersand.rr002.frozen.v1",
        "baseline": BASELINE, "bridge": BRIDGE, "files": entries,
        "scope": "Verbatim application source only; no runtime binaries or production changes."}, indent=2) + "\n")
    print(json.dumps({"frozen_files": len(entries), "manifest": str(root / "manifest.json")}))


if __name__ == "__main__":
    main()
