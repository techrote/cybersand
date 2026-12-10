#!/usr/bin/env python3
"""Execute B/C/C/B original controls on one host without relabelling runtimes.

This establishes balanced same-host control execution, not a performance claim.
Application throughput requires the independent equal-work evidence reducer.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time

from original_routes import BASELINE, configuration, git, request_matrix, require


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument("--baseline-root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--route", choices=("step",), required=True)
    parser.add_argument("--platform", choices=("windows", "linux"), required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--request", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    root, baseline, output = args.root.resolve(), args.baseline_root.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    require(not baseline.exists(), "Use a new isolated baseline checkout")
    require(git(root, "rev-parse", "HEAD").decode().strip() == args.expected_source, "Candidate head drift")
    env = {**os.environ, "GIT_LFS_SKIP_SMUDGE": "1"}
    subprocess.run(["git", "-C", str(root), "worktree", "add", "--detach", str(baseline), BASELINE],
                   check=True, env=env, timeout=300)
    paths = ("godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
             "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll") \
        if args.platform == "windows" else (
             "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
             "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    for path in paths:
        require(git(root, "show", "HEAD:" + path) == git(baseline, "show", "HEAD:" + path),
                "B and candidate retained runtime pointers differ")
        shutil.copy2(root / path, baseline / path)
    script = Path(__file__).resolve().with_name("run_originals.py")
    request_bytes = args.request.read_bytes() if args.request else None
    request = json.loads(request_bytes) if request_bytes is not None else None
    if request is not None:
        request_matrix(request)
    candidate_configuration = configuration(request.get("configuration", {}) if request is not None else {})
    configs = {}
    for label, value in (("B", {}), ("C", candidate_configuration)):
        configs[label] = output / (label + "-configuration.json")
        configs[label].write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")
    report = {"schema": "cybersand.006c.balanced-originals.v1", "status": "running", "order": ["B", "C", "C", "B"],
              "route": args.route, "host": {"node": platform.node(), "platform": platform.platform(),
                                           "processor": platform.processor(), "machine": platform.machine(),
                                           "run_id": os.environ.get("GITHUB_RUN_ID"), "job": os.environ.get("GITHUB_JOB")},
              "baseline": BASELINE, "candidate": args.expected_source,
              "configuration": {"B": {}, "C": candidate_configuration},
              "request_sha256": hashlib.sha256(request_bytes).hexdigest() if request_bytes is not None else None,
              "observer_sha256": hashlib.sha256(script.read_bytes()).hexdigest(),
              "arms": [], "performance_claim": False,
              "scope": "Same-host balanced original control execution; neither GPU timing nor equal-work application acceleration is inferred."}
    def save():
        (output / "balanced-originals.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    save()
    for ordinal, label in enumerate(report["order"]):
        app_root = baseline if label == "B" else root
        source = BASELINE if label == "B" else args.expected_source
        arm = output / f"{ordinal:02d}-{label}"
        command = [sys.executable, str(script), "--root", str(app_root), "--expected-source", source,
                   "--route", args.route, "--platform", args.platform, "--godot-archive", str(args.godot_archive.resolve()),
                   "--output", str(arm), "--configuration", str(configs[label])]
        if args.godot:
            command += ["--godot", str(args.godot.resolve())]
        start = time.monotonic()
        with (output / f"{ordinal:02d}-{label}.log").open("w", encoding="utf-8") as log:
            completed = subprocess.run(command, cwd=app_root, env=env, stdout=log, stderr=subprocess.STDOUT,
                                       timeout=14400, check=False)
        receipt = arm / "original-observer.json"
        evidence = json.loads(receipt.read_text(encoding="utf-8")) if receipt.is_file() else None
        report["arms"].append({"ordinal": ordinal, "label": label, "source": source, "command": command,
                               "returncode": completed.returncode, "seconds": time.monotonic() - start,
                               "receipt": str(receipt), "receipt_sha256": hashlib.sha256(receipt.read_bytes()).hexdigest() if receipt.is_file() else None,
                               "status": evidence.get("status") if evidence else "missing"})
        save()
    report["status"] = "passed" if all(arm["returncode"] == 0 and arm["status"] == "passed" for arm in report["arms"]) else "failed"
    save()
    print(json.dumps({"status": report["status"], "route": args.route, "order": report["order"], "performance_claim": False}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
