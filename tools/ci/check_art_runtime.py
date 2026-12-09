#!/usr/bin/env python3
"""Admit the actual native/backend pair before launching Art qualification.

This is source and byte custody, not application execution or owner acceptance.
The reciprocal helper keeps its separate consumer and publication requirements.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from check_repository import is_production_provenance, verify_production_provenance, verify_runtime
from qualify_art_traffic_lifetime import verify_runtime as verify_materialized_pair

ROOT = Path(__file__).resolve().parents[2]
PROVENANCE = {
    "linux": "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "windows": "godot/addons/cybersand_native/runtime-provenance.json",
}


def check(root: Path, platform: str) -> dict:
    root = root.resolve()
    # This existing Art verifier checks all recorded native inputs, actual
    # native bytes and the independent committed Rapier LFS pointer. A pointer
    # or nonempty stale executable therefore cannot reach an engine process.
    materialized = verify_materialized_pair(root, platform)
    manifests = {
        "native": PROVENANCE[platform],
        "backend": "godot/addons/godot-rapier2d/runtime-provenance." + platform + ".json",
    }
    identities = {}
    for kind, relative in manifests.items():
        path = root / relative
        manifest = json.loads(path.read_text(encoding="utf-8"))
        if is_production_provenance(manifest):
            errors = verify_production_provenance(root, manifest, platform, kind)
        else:
            errors = verify_runtime(root, manifest)
        if errors:
            raise ValueError("; ".join(errors))
        identities[kind] = {"path": relative,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "build_source": manifest.get("build_commit", manifest.get("source_commit")),
            "runtime_sha256": manifest["sha256"]}
    return {"schema": "cybersand.art-runtime-admission.v1", "status": "passed",
        "platform": platform,
        "source_commit": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip(),
        "source_tree": subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=root, text=True).strip(),
        "materialized_pair": materialized, "provenance": identities,
        "scope": "Current native/backend source and materialized bytes only; application gates remain required",
        "application_qualified": False, "owner_physical_acceptance": False}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--platform", choices=PROVENANCE, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        result = check(args.root, args.platform)
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        result = {"schema": "cybersand.art-runtime-admission.v1", "status": "failed",
            "platform": args.platform, "error": str(error), "application_qualified": False}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps(result, sort_keys=True))
    return int(result["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
