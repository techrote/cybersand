#!/usr/bin/env python3
"""Alternating, bounded synchronous World retirement and native RSS measurements."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--max-side", type=int, choices=(4096, 8192, 16384), default=8192)
    parser.add_argument("--reps", type=int, choices=(1, 2, 3, 4, 5), default=3)
    args = parser.parse_args()
    binaries = {"baseline": args.baseline.resolve(), "candidate": args.candidate.resolve()}
    identities = {role: hashlib.sha256(path.read_bytes()).hexdigest() for role, path in binaries.items()}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    failed = False
    with args.out.open("w", encoding="utf-8") as stream:
        for side in (4096, 8192, 16384):
            if side > args.max_side:
                continue
            for temperature in (False, True):
                for active in (False, True):
                    for repeat in range(args.reps):
                        for role in (list(binaries) if repeat % 2 == 0 else list(reversed(binaries))):
                            command = [str(binaries[role]), "--side", str(side), "--workers", "4",
                                       "--ticks", "32", "--cores", "8192", "--diag"]
                            if temperature:
                                command.append("--temp")
                            if active:
                                command.append("--active")
                            row = {"variant": role, "repeat": repeat, "command": command,
                                   "executable_sha256": identities[role], "passed": False}
                            try:
                                result = subprocess.run(command, capture_output=True, text=True, timeout=300)
                                row["exit"] = result.returncode
                                values = [json.loads(line) for line in result.stdout.splitlines() if line.startswith("{")]
                                if result.returncode != 0 or len(values) != 1:
                                    raise ValueError(f"exit={result.returncode}; rows={len(values)}; {result.stderr[-1200:]}")
                                row.update(values[0])
                                if row["completed_ticks"] != row["requested_ticks"]:
                                    raise ValueError("World did not complete its requested semantic ticks")
                                row["passed"] = True
                            except (OSError, ValueError, subprocess.TimeoutExpired) as error:
                                row["error"] = str(error)
                                failed = True
                            stream.write(json.dumps(row, sort_keys=True) + "\n")
                            stream.flush()
                            print(role, side, temperature, active, row.get("destroy_ms"), row["passed"], flush=True)
    for role, path in binaries.items():
        if hashlib.sha256(path.read_bytes()).hexdigest() != identities[role]:
            raise RuntimeError("binary changed during lifecycle measurement")
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
