#!/usr/bin/env python3
"""Compare every boundary/epoch witness tick with an independent accepted core."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess


def run(directory, executable, arguments, ticks, columns, log):
    command = [str(directory / executable), *map(str, arguments)]
    row = {"command": command, "returncode": None}
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=600)
        log.write_text(result.stdout + result.stderr, encoding="utf-8")
        row["returncode"] = result.returncode
        lines = result.stdout.splitlines()
        if result.returncode != 0:
            raise ValueError("witness failed: " + result.stderr[-1200:])
        if len(lines) != ticks:
            raise ValueError(f"expected {ticks} rows, observed {len(lines)}")
        trace = []
        for tick, line in enumerate(lines, 1):
            fields = line.split()
            if (len(fields) != columns + 1 or fields[0] != str(tick)
                    or not all(re.fullmatch(r"[0-9a-f]{16}", value) for value in fields[1:])):
                raise ValueError(f"invalid witness row at tick {tick}")
            trace.append(fields[1:])
        row["trace_sha256"] = hashlib.sha256(result.stdout.encode()).hexdigest()
        return row, trace
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        row["error"] = str(error)
        return row, []


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("verify", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    logs = args.out.with_suffix("")
    logs.mkdir(exist_ok=True)
    failed = 0
    paths = [(tag, directory.resolve()) for tag, directory in
             (("baseline", args.baseline), ("candidate", args.candidate), ("verify", args.verify))]
    identities = {str(directory / exe): hashlib.sha256((directory / exe).read_bytes()).hexdigest()
                  for _, directory in paths for exe in ("test_epoch_wrap", "test_wave_mask_extremes")}
    with args.out.open("w", encoding="utf-8") as stream:
        for workers in (1, 4, 12):
            cases = [("limits", "test_wave_mask_extremes", [120, workers], 120, 2)]
            cases += [("epoch-" + mode, "test_epoch_wrap", [800, workers, mode], 800, 1)
                      for mode in ("dense", "sparse", "small", "none")]
            for name, executable, arguments, ticks, columns in cases:
                results = {tag: run(directory, executable, arguments, ticks, columns,
                                   logs / f"{name}-{workers}-{tag}.log") for tag, directory in paths}
                baseline = results["baseline"][1]
                for tag in ("candidate", "verify"):
                    trace = results[tag][1]
                    divergence = next((i + 1 for i, pair in enumerate(zip(baseline, trace)) if pair[0] != pair[1]), None)
                    passed = len(baseline) == ticks and len(trace) == ticks and divergence is None
                    failed += not passed
                    row = {"case": name, "workers": workers, "build": tag, "passed": passed,
                           "ticks": len(trace), "first_divergent_tick": divergence,
                           "baseline": results["baseline"][0], "result": results[tag][0],
                           "executable_sha256": identities}
                    stream.write(json.dumps(row) + "\n")
                    stream.flush()
                    print(json.dumps(row), flush=True)
    for path, expected in identities.items():
        if hashlib.sha256(Path(path).read_bytes()).hexdigest() != expected:
            raise RuntimeError("witness binary changed during execution: " + path)
    return int(failed != 0)


if __name__ == "__main__":
    raise SystemExit(main())
