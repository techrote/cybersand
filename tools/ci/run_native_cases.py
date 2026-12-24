#!/usr/bin/env python3
"""Run a native test binary's registered cases side by side, reporting as one serial run.

The binary lists its registry; every name then runs in its own process with the caller's
environment and sanitizer options. Output appears whole and in registry order, followed by
the same totals a serial run prints, so readers of the log need no change. The first
failure stops new cases, and any case that does not report exactly one pass is a failure.
Nothing is retried: a race or sanitizer report seen only under load is still a failure.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import os
import re
import subprocess
import sys
import threading

# These assert that real worker threads took part, so they get the machine to themselves.
ALONE = frozenset({"worker activity publication and observer independence"})
SUMMARY = re.compile(r"^1 tests passed\n", re.M)
ORACLE = re.compile(r"^physical hash oracle: (\d+) production hashes compared with "
                    r"the per-byte oracle in this run, 0 differences\n", re.M)


def registry(binary: str) -> list[str]:
    text = subprocess.run([binary, "--list"], check=True, capture_output=True, text=True).stdout
    return ORACLE.sub("", text).splitlines()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary")
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    args = parser.parse_args()
    names = registry(args.binary)
    if not names or len(names) != len(set(names)):
        print("[fail] native case registry is empty or ambiguous")
        return 1
    stop = threading.Event()

    def run(name: str):
        if stop.is_set():
            return None
        process = subprocess.run([args.binary, "--exact", name], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        text = process.stdout.decode("utf-8", "replace")
        good = (process.returncode == 0 and len(SUMMARY.findall(text)) == 1
                and re.findall(r"^\[pass\] (.+)$", text, re.M) == [name])
        if not good:
            stop.set()
        return process.returncode, good, text

    passed = hashes = oracles = 0
    alone = {name: run(name) for name in names if name in ALONE}
    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        futures = {name: pool.submit(run, name) for name in names if name not in alone}
        for name in names:
            result = alone[name] if name in alone else futures[name].result()
            if result is None:
                continue
            returncode, good, text = result
            for count in ORACLE.findall(text):
                hashes += int(count)
                oracles += 1
            sys.stdout.write(ORACLE.sub("", SUMMARY.sub("", text)))
            if not good:
                print(f"[fail] {name}: process exit {returncode}")
            sys.stdout.flush()
            passed += good
    if passed != len(names):
        print(f"{len(names) - passed} of {len(names)} native cases failed or did not run")
        return 1
    print(f"{passed} tests passed")
    if oracles:
        print(f"physical hash oracle: {hashes} production hashes compared with "
              "the per-byte oracle in this run, 0 differences")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
