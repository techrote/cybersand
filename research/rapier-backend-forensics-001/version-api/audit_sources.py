#!/usr/bin/env python3
"""Compare published crate source to independently checked-out upstream tags."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


def digest(data):
    return hashlib.sha256(data).hexdigest()


def audit(cargo_home, checkout, name, version):
    package = next((cargo_home / "registry/src").glob(f"*/{name}-{version}"))
    archive = next((cargo_home / "registry/cache").glob(f"*/{name}-{version}.crate"))
    entries = []
    missing, changed = [], []
    for file in sorted((package / "src").rglob("*")):
        if not file.is_file():
            continue
        relative = file.relative_to(package)
        counterpart = checkout / relative
        entries.append([relative.as_posix(), digest(file.read_bytes())])
        if not counterpart.is_file():
            missing.append(relative.as_posix())
        elif file.read_bytes() != counterpart.read_bytes():
            changed.append(relative.as_posix())
    original_manifest = (package / "Cargo.toml.orig").read_text()
    tag_manifest = (checkout / "crates" / name / "Cargo.toml").read_text()
    return {"crate":name, "version":version, "crate_archive_sha256":digest(archive.read_bytes()),
            "published_vcs_metadata":json.loads((package / ".cargo_vcs_info.json").read_text()),
            "checkout_head":subprocess.check_output(["git","-C",str(checkout),"rev-parse","HEAD"],text=True).strip(),
            "compared_files":len(entries), "missing_from_tag":missing, "different_from_tag":changed,
            "source_inventory_sha256":digest(json.dumps(entries,separators=(",",":")).encode()),
            "cargo_toml_orig_matches_tag":original_manifest == tag_manifest,
            "cargo_toml_orig_matches_after_packaging_lib_path_normalization":
                original_manifest == tag_manifest.replace('path = "../../src/lib.rs"', 'path = "src/lib.rs"')}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cargo-home", type=Path, required=True)
    parser.add_argument("--rapier", type=Path, required=True)
    parser.add_argument("--parry", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = {"scope":"Published src trees and original crate manifests against checked-out tags; generated manifests and ancillary packaging may differ.",
              "packages":[audit(args.cargo_home,args.rapier,"rapier2d","0.36.1"),
                          audit(args.cargo_home,args.parry,"parry2d","0.31.1")]}
    args.output.write_text(json.dumps(result,indent=2) + "\n")
    print(json.dumps(result,indent=2))
