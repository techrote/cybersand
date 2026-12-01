#!/usr/bin/env python3
"""Summarize complete campaign evidence without masking qualification failures."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import subprocess
import sys
import runtime

ARCHITECTURES = ("raycast", "wheels", "bogie", "continuous", "articulated")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    expected = ["source-manifest.json", "qualification.json"] + [
        f"{model}-repeat-{repeat}.json"
        for model in ARCHITECTURES for repeat in (1, 2)]
    missing = [name for name in expected if not (args.input / name).is_file()]
    if missing:
        print("TRACK_LAB_COMPARISON_SKIPPED " + json.dumps({
            "reason": "complete source-bound campaign set is unavailable",
            "missing": missing, "qualification_status_unchanged": True}, sort_keys=True),
            flush=True)
        return 0
    command = [sys.executable, str(Path(__file__).with_name("compare.py")),
               "--input", str(args.input), "--output", str(args.output), "--console-receipt"]
    try:
        return subprocess.run(command, check=False,
                              timeout=runtime.allowance("operation_seconds")).returncode
    except subprocess.TimeoutExpired:
        print("TRACK_LAB_COMPARISON_FAILURE " + json.dumps({
            "reason": "comparison process exceeded its operation allowance",
            "qualification_status_unchanged": True}, sort_keys=True), flush=True)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
