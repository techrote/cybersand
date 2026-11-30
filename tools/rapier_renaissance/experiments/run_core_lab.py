#!/usr/bin/env python3
"""Record a separately built, pinned Rapier core executable and its measured run."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import subprocess
import time

from run_godot_lab import HERE, ROOT, command_output, host_identity, identity


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--parameters", type=Path, required=True)
    parser.add_argument("--build-manifest", type=Path, required=True,
                        help="Successful build_core_lab.py receipt binding source and executable")
    parser.add_argument("--variant", required=True)
    parser.add_argument("--repeats", type=int, default=1)
    parser.add_argument("--timeout", type=float, default=180)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.binary = args.binary.resolve()
    args.parameters = args.parameters.resolve()
    parameters = json.loads(args.parameters.read_text())
    build = json.loads(args.build_manifest.read_text())
    binary = identity(args.binary)
    if (build.get("returncode") != 0 or not build.get("source_unchanged") or
            binary["sha256"] != build.get("binary", {}).get("sha256") or
            binary["size"] != build.get("binary", {}).get("size")):
        raise ValueError("Executable does not match a successful unchanged-source build receipt")
    receipt = {"schema_version": 1, "experiment": "RAPIER-RENAISSANCE-001", "status": "Draft/HOLD",
               "source_head": command_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"]),
               "variant": args.variant, "binary": binary, "input": identity(args.parameters),
               "build_manifest": identity(args.build_manifest), "build": build,
               "runner": identity(Path(__file__)),
               "host": host_identity(), "parameters": parameters, "runs": []}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    for trial in range(args.repeats):
        start = time.perf_counter()
        started_utc = datetime.now(timezone.utc).isoformat()
        timed_out = False
        try:
            result = subprocess.run([str(args.binary), str(args.parameters)], capture_output=True,
                                    text=True, timeout=args.timeout, check=False)
            returncode, stdout, stderr = result.returncode, result.stdout, result.stderr
        except subprocess.TimeoutExpired as error:
            timed_out, returncode = True, None
            stdout = error.stdout.decode(errors="replace") if isinstance(error.stdout, bytes) else (error.stdout or "")
            stderr = error.stderr.decode(errors="replace") if isinstance(error.stderr, bytes) else (error.stderr or "")
        parsed = None
        parse_error = None
        try:
            parsed = json.loads(stdout)
        except (ValueError, TypeError) as error:
            parse_error = str(error)
        record = {"trial": trial, "started_utc": started_utc, "timed_out": timed_out,
                  "returncode": returncode, "watchdog_seconds": args.timeout,
                  "wall_seconds": time.perf_counter() - start, "result": parsed,
                  "stdout_unparsed": stdout if parsed is None else None,
                  "parse_error": parse_error, "stderr": stderr}
        receipt["runs"].append(record)
        args.output.write_text(json.dumps(receipt, indent=2, allow_nan=False) + "\n")
        print(json.dumps({"variant": args.variant, "case": parameters.get("case"),
                          "trial": trial, "returncode": returncode, "timed_out": timed_out,
                          "wall_seconds": record["wall_seconds"]}), flush=True)
    changed = []
    for name, path in [("binary", args.binary), ("input", args.parameters),
                       ("build_manifest", args.build_manifest), ("runner", Path(__file__))]:
        if identity(path) != receipt[name]: changed.append(name)
    receipt["custody"] = {"changed_inputs": changed, "valid": not changed}
    args.output.write_text(json.dumps(receipt, indent=2, allow_nan=False) + "\n")
    return int(bool(changed) or any(run["returncode"] != 0 or run["result"] is None for run in receipt["runs"]))


if __name__ == "__main__":
    raise SystemExit(main())
