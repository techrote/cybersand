#!/usr/bin/env python3
"""Verify the tested SHA has its complete genuine parent graph after checkout.

Pinned actions/checkout fetches all branch and tag histories for fetch-depth=0.
Use an explicit tested SHA and fetch-depth=2147483647 instead: this is Git's
INFINITE_DEPTH, also used internally by --unshallow, while the action selects
only that SHA. This reader refuses a shallow or incomplete result. It does not
replace material compatibility's original ancestry and historical-blob checks.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import time

INFINITE_DEPTH = 2147483647
SCHEMA = "cybersand-checkout-history-v1"
GIT_LOCATION_VARIABLES = frozenset(("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR",
    "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_NAMESPACE", "GIT_SHALLOW_FILE",
    "GIT_REPLACE_REF_BASE", "GIT_GRAFT_FILE"))


def verify(root: Path, source_sha: str, *, allowance_seconds: float = 30) -> dict:
    if not isinstance(source_sha, str) or not re.fullmatch(r"[0-9a-f]{40}", source_sha):
        raise ValueError("An exact lowercase tested commit SHA is required")
    if type(allowance_seconds) not in (int, float) or not math.isfinite(allowance_seconds) \
            or allowance_seconds <= 0:
        raise ValueError("A finite positive checkout-verification allowance is required")
    root = root.resolve()
    until = time.monotonic() + allowance_seconds
    environment = {key: value for key, value in os.environ.items() if key not in GIT_LOCATION_VARIABLES}

    def git(*arguments):
        remaining = until - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("Checkout verification exhausted its shared allowance")
        try:
            return subprocess.check_output(["git", "--no-replace-objects", "-C", str(root), *arguments],
                env=environment, timeout=remaining, stderr=subprocess.PIPE).decode("utf-8").strip()
        except subprocess.CalledProcessError as error:
            # Do not retain user-configured remote URLs or authentication data.
            raise ValueError("Git could not verify the requested checkout history") from error

    if Path(git("rev-parse", "--show-toplevel")).resolve() != root:
        raise ValueError("Checkout verification root is not the repository root")
    if git("rev-parse", "HEAD") != source_sha:
        raise ValueError("Checkout differs from the exact tested source (a PR API head is not its merge SHA)")
    if git("rev-parse", "--is-shallow-repository") != "false":
        raise ValueError("Complete retained ancestry is required; checkout is shallow")
    if git("for-each-ref", "--format=%(refname)", "refs/replace"):
        raise ValueError("Replacement refs cannot establish original source ancestry")
    grafts = Path(git("rev-parse", "--git-path", "info/grafts"))
    grafts = grafts if grafts.is_absolute() else root / grafts
    if grafts.exists() and grafts.read_bytes().strip():
        raise ValueError("Grafts cannot establish original source ancestry")
    tree = git("rev-parse", "HEAD^{tree}")
    if not re.fullmatch(r"[0-9a-f]{40}", tree):
        raise ValueError("Invalid tested source tree")
    graph = {}
    for line in git("rev-list", "--parents", "HEAD").splitlines():
        fields = line.split()
        if not fields or any(not re.fullmatch(r"[0-9a-f]{40}", field) for field in fields) \
                or fields[0] in graph:
            raise ValueError("Invalid or duplicate source parent graph")
        graph[fields[0]] = fields[1:]
    if source_sha not in graph or any(parent not in graph for parents in graph.values() for parent in parents):
        raise ValueError("Tested source parent graph is incomplete")
    topology = json.dumps(graph, sort_keys=True, separators=(",", ":")).encode("ascii")
    return {"schema": SCHEMA, "status": "passed", "source_sha": source_sha, "source_tree": tree,
        "shallow": False, "complete_parent_graph": True, "reachable_commits": len(graph),
        "merge_commits": sum(len(parents) > 1 for parents in graph.values()),
        "parent_graph_sha256": hashlib.sha256(topology).hexdigest(),
        "git_version": git("--version"), "allowance_seconds": allowance_seconds,
        "scope": "Checkout identity and complete parent graph; original historical-input guards still execute"}


def verify_to_file(root: Path, source_sha: str, output: Path, *, allowance_seconds: float = 30) -> dict:
    """Retain one immutable receipt; propagate failure to the owning runner."""
    output.parent.mkdir(parents=True, exist_ok=True)
    # Existing source evidence is immutable, including an earlier failure.
    with output.open("x", encoding="utf-8") as handle:
        try:
            report = verify(root, source_sha, allowance_seconds=allowance_seconds)
        except (OSError, ValueError, subprocess.SubprocessError) as error:
            report = {"schema": SCHEMA, "status": "failed", "source_sha": source_sha,
                      "error": str(error)}
            handle.write(json.dumps(report, sort_keys=True, indent=2) + "\n")
            raise
        handle.write(json.dumps(report, sort_keys=True, indent=2) + "\n")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--allowance-seconds", type=float, default=30)
    args = parser.parse_args()
    try:
        report = verify_to_file(args.root, args.source_sha, args.output,
                                allowance_seconds=args.allowance_seconds)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print("CHECKOUT_HISTORY failed: " + str(error))
        return 1
    print("CHECKOUT_HISTORY " + json.dumps(report, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
