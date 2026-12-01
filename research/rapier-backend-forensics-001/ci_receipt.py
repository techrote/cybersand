#!/usr/bin/env python3
"""Bind a hosted research run to source, toolchain and bounded runner identity."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lane", required=True,
                        choices=["version-api", "kernel-parallelism", "platform-capability", "addon-removal"])
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    here = Path(__file__).resolve().parent
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    expected = os.environ.get("GITHUB_SHA")
    if expected and source != expected:
        raise SystemExit(f"Checkout {source} does not match requested source {expected}")
    files = [p for p in (here / args.lane).rglob("*") if p.is_file()
             and "__pycache__" not in p.parts and "target" not in p.parts]
    files.append(Path(__file__).resolve())
    report = {
        "schema": "rapier-backend-forensics-hosted-provenance/v1",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "lane": args.lane, "source_commit": source,
        "source_tree": subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=root, text=True).strip(),
        "host": platform.platform(), "machine": platform.machine(),
        "python": sys.version, "logical_cpus": os.cpu_count(),
        "environment": {k: os.environ[k] for k in [
            "GITHUB_REPOSITORY", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_WORKFLOW",
            "GITHUB_WORKFLOW_REF", "GITHUB_WORKFLOW_SHA", "RUNNER_OS", "RUNNER_ARCH",
            "ImageOS", "ImageVersion", "RUSTUP_TOOLCHAIN", "CARGO_BUILD_JOBS",
            "CARGO_PROFILE_RELEASE_OPT_LEVEL", "CARGO_PROFILE_RELEASE_DEBUG",
            "CARGO_PROFILE_RELEASE_CODEGEN_UNITS", "CARGO_PROFILE_RELEASE_LTO",
        ] if k in os.environ},
        "source_sha256": {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                          for p in sorted(files)},
        "scope": "Hosted raw-core or isolated addon research; no production or physical-owner acceptance",
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"source_commit": source, "lane": args.lane, "files": len(files)}))


if __name__ == "__main__":
    main()
