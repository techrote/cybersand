#!/usr/bin/env python3
"""Verify the frontier's actual compiled inputs and complete native Git tree."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("--variant", choices=("v2", "v3", "adopted_default"), required=True)
    parser.add_argument("--manifest", type=Path, default=Path(__file__).with_name("source-identities.json"))
    args = parser.parse_args()
    expected = json.loads(args.manifest.read_text())["variants"][args.variant]
    mismatches = []
    for name, digest in expected["inputs"].items():
        path = args.checkout / name
        if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            mismatches.append(name)
    if mismatches:
        raise SystemExit("Source input mismatch: " + ", ".join(mismatches))
    tree = subprocess.run(["git", "rev-parse", "HEAD:native"], cwd=args.checkout,
                          capture_output=True, text=True)
    if tree.returncode != 0 or tree.stdout.strip() != expected["native_git_tree"]:
        raise SystemExit("Inputs match, but the complete native Git tree differs")
    print(json.dumps({"status": "passed", "variant": args.variant,
                      "inputs": len(expected["inputs"]), "native_git_tree": tree.stdout.strip(),
                      "public_native_alias": expected["public_native_alias"],
                      "timing_defines": expected["timing_defines"]}, sort_keys=True))


if __name__ == "__main__":
    main()
