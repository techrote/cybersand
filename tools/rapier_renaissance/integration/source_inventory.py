#!/usr/bin/env python3
"""Inventory physics API call sites from an immutable Git revision.

This is lexical source evidence, not executed call counts or a profiler.
It reads committed production scripts without checking out another branch.
"""
from __future__ import annotations

import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess


def git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *args])


def inventory(root: Path, ref: str) -> dict:
    commit = git(root, "rev-parse", f"{ref}^{{commit}}").decode().strip()
    tree = git(root, "rev-parse", f"{ref}^{{tree}}").decode().strip()
    paths = git(root, "ls-tree", "-r", "--name-only", commit, "godot/scripts").decode().splitlines()
    files, calls = [], []
    ordinary = re.compile(r"\bPhysicsServer2D\.(\w+)\s*\(")
    extension = re.compile(r"ClassDB\.class_call_static\s*\(\s*([^,]+),\s*&?\"([^\"]+)\"", re.S)
    for path in paths:
        if not path.endswith(".gd"):
            continue
        raw = git(root, "show", f"{commit}:{path}")
        source = raw.decode("utf-8")
        found = []
        for match in ordinary.finditer(source):
            found.append((match.start(), "PhysicsServer2D", match.group(1)))
        for match in extension.finditer(source):
            # Retain the actual receiver expression; do not assume every
            # ClassDB call targets Rapier merely because it is in a script.
            found.append((match.start(), match.group(1).strip(), match.group(2)))
        if not found:
            continue
        files.append({"path": path, "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)})
        for offset, receiver, method in sorted(found):
            preceding = source[:offset]
            functions = re.findall(r"^(?:static )?func\s+(\w+)\s*\(", preceding, re.M)
            calls.append({"path": path, "line": preceding.count("\n") + 1,
                          "function": functions[-1] if functions else "<top-level>",
                          "receiver": receiver, "method": method})
    method_counts = Counter(f"{x['receiver']}.{x['method']}" for x in calls)
    return {
        "schema": 1, "kind": "lexical_source_inventory", "ref": ref,
        "commit": commit, "tree": tree, "generated_utc": datetime.now(timezone.utc).isoformat(),
        "files": files, "call_sites": calls, "method_call_sites": dict(sorted(method_counts.items())),
        "limitations": [
            "Static call sites are not runtime frequency, cost or reachability.",
            "Regex inventory may include commented examples and omits dynamically named calls.",
            "Only godot/scripts/*.gd production paths are scanned; native and upstream internals are separate.",
            "A direct-state object exposes additional properties/methods beyond the listed server calls.",
        ],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument("--ref", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = inventory(args.repo.resolve(), args.ref)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"commit": result["commit"], "files": len(result["files"]),
                      "call_sites": len(result["call_sites"]), "output": str(args.output)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
