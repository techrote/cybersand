#!/usr/bin/env python3
"""Build four frozen native controls using one current qualification harness."""
import argparse
from pathlib import Path
import subprocess
import sys

import mainline_convergence_request as request
import mainline_control_manifest as manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--cxx", required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--worktree-root", type=Path, required=True)
    parser.add_argument("--include-verify", action="store_true")
    args = parser.parse_args()
    request.require(request.git("rev-parse", "HEAD") == args.source_sha, "Harness checkout differs from request")
    args.out.mkdir(parents=True, exist_ok=True)
    args.worktree_root.mkdir(parents=True, exist_ok=True)
    sources = dict(request.REQUIRED_ANCESTORS, cumulative=args.source_sha)
    for role, source in sources.items():
        directory = (args.worktree_root / role).resolve()
        request.require(not directory.exists(), "Control source directory is not fresh: " + str(directory))
        subprocess.run(["git", "worktree", "add", "--no-checkout", "--detach", str(directory), source],
                       cwd=request.ROOT, check=True, timeout=300)
        subprocess.run(["git", "-C", str(directory), "sparse-checkout", "set", "--no-cone", "/native/"],
                       check=True, timeout=300)
        subprocess.run(["git", "-C", str(directory), "checkout", "--detach", source],
                       check=True, timeout=300)
        with (args.out / (role + ".log")).open("w", encoding="utf-8") as output:
            subprocess.run([sys.executable, str(request.ROOT / "tools/simulation_qualification/build.py"),
                "--source-root", str(directory), "--out", str(args.out / role),
                "--cxx", args.cxx, "--target-platform", args.platform, "--mode", "release",
                "--targets", "engine_bench", "world_lifecycle", "test_epoch_wrap", "test_wave_mask_extremes"],
                cwd=request.ROOT, stdout=output, stderr=subprocess.STDOUT, check=True, timeout=3600)
    if args.include_verify:
        with (args.out / "verify.log").open("w", encoding="utf-8") as output:
            subprocess.run([sys.executable, str(request.ROOT / "tools/simulation_qualification/build.py"),
                "--out", str(args.out / "cumulative_verify"), "--cxx", args.cxx,
                "--target-platform", args.platform, "--mode", "verify",
                "--targets", "engine_bench", "test_epoch_wrap", "test_wave_mask_extremes"],
                cwd=request.ROOT, stdout=output, stderr=subprocess.STDOUT, check=True, timeout=3600)
    value = manifest.verify(args.out, args.source_sha, args.platform, args.include_verify)
    import json
    (args.out / "identity.json").write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
