#!/usr/bin/env python3
"""Authenticate one explicitly requested cumulative qualification commit."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
BRANCH = "integration/mainline-convergence-002"
WORKFLOW = ".github/workflows/mainline-convergence-qualification.yml"
REQUEST = ".github/mainline-convergence-qualification-request.json"
REQUIRED_ANCESTORS = {
    "accepted_main": "7b991938a2b66e3d82e062873eac654eada02282",
    "native_donor": "dcb3d450e14232cea143ff8b2227b9e9f2792c05",
    "admission_donor": "485cb89e7e50bdddb7681abfc6b271ed430cfc84",
}
VALUE = {
    "schema": "mainline-convergence-qualification-request-v1",
    "family": "mainline-convergence-002",
    "intent": "qualify-cumulative-source",
    "scope": "full-native-godot-invariants-differential-msvc-performance",
}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise RuntimeError(message)


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args],
                                   text=True, stderr=subprocess.PIPE, timeout=60).strip()


def request_value(parent: str, sequence: int) -> dict:
    require(re.fullmatch(r"[0-9a-f]{40}", parent) is not None, "Expected full source-parent SHA")
    require(type(sequence) is int and sequence > 0, "Request sequence must be a positive integer")
    return dict(VALUE, expected_parent=parent, request_sequence=sequence)


def check(source: str) -> dict:
    require(re.fullmatch(r"[0-9a-f]{40}", source) is not None, "Expected full source SHA")
    expected_environment = {
        "GITHUB_REPOSITORY": "techrote/cybersand",
        "GITHUB_EVENT_NAME": "push",
        "GITHUB_REF": "refs/heads/" + BRANCH,
        "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + WORKFLOW + "@refs/heads/" + BRANCH,
        "GITHUB_SHA": source,
    }
    for name, expected in expected_environment.items():
        require(os.environ.get(name) == expected, "Qualification context differs: " + name)
    require(git("rev-parse", "HEAD") == source, "Checkout differs from qualification source")
    require(not git("status", "--porcelain", "--untracked-files=no"), "Tracked qualification inputs are dirty")
    value = json.loads(git("show", source + ":" + REQUEST))
    require(isinstance(value, dict) and set(value) == set(VALUE) | {"expected_parent", "request_sequence"},
            "Unexpected qualification request fields")
    expected = request_value(value.get("expected_parent", ""), value.get("request_sequence"))
    require(value == expected, "Qualification request differs from the registered full scope")
    parents = git("show", "-s", "--format=%P", source).split()
    require(parents == [value["expected_parent"]], "Qualification request is not a child of its frozen source")
    changed = git("diff-tree", "--no-commit-id", "--name-only", "-r", source).splitlines()
    require(changed == [REQUEST], "Qualification request commit changed inputs beyond its request")
    previous = subprocess.run(["git", "-C", str(ROOT), "show", parents[0] + ":" + REQUEST],
                              capture_output=True, text=True, timeout=60)
    if previous.returncode == 0:
        old = json.loads(previous.stdout)
        require(type(old.get("request_sequence")) is int
                and value["request_sequence"] == old["request_sequence"] + 1,
                "Qualification request sequence must advance exactly once")
    else:
        require(value["request_sequence"] == 1, "Initial qualification request sequence must be one")
    for role, ancestor in REQUIRED_ANCESTORS.items():
        reachable = subprocess.run(["git", "-C", str(ROOT), "merge-base", "--is-ancestor", ancestor, source],
                                   capture_output=True, text=True, timeout=60)
        require(reachable.returncode == 0, "Missing history-preserving source ancestor: " + role)
    return {
        "schema": "mainline-convergence-qualification-admission-v1",
        "source_sha": source, "source_tree": git("rev-parse", source + "^{tree}"),
        "implementation_parent": parents[0], "request": value,
        "required_ancestors": REQUIRED_ANCESTORS,
        "qualification_status": "admitted-not-executed",
        "owner_acceptance": "HOLD",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    create = commands.add_parser("request")
    create.add_argument("--parent", required=True)
    create.add_argument("--sequence", type=int, required=True)
    create.add_argument("--output", type=Path, required=True)
    verify = commands.add_parser("check")
    verify.add_argument("--source-sha", required=True)
    verify.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    value = request_value(args.parent, args.sequence) if args.command == "request" else check(args.source_sha)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps(value, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
