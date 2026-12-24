#!/usr/bin/env python3
"""Run one directory's discovered unittests side by side, a test class per process.

Same discovery, tests and verdicts as `python -m unittest discover`; only the waiting
overlaps. Classes keep their own setUpClass and run in their module's source order.
Every discovered test must be reported exactly once, or the run fails.
"""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest


def flatten(suite):
    for item in suite:
        if isinstance(item, unittest.TestSuite):
            yield from flatten(item)
        else:
            yield item


def discover(directory: Path, pattern: str) -> dict[str, list[str]]:
    """Test IDs by class. A module that fails to import is one failing test, as in unittest."""
    groups: dict[str, list[str]] = {}
    for test in flatten(unittest.defaultTestLoader.discover(str(directory), pattern=pattern)):
        groups.setdefault(test.id().rsplit(".", 1)[0], []).append(test.id())
    return groups


class Recorder(unittest.TextTestResult):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.started = []

    def startTest(self, test):
        super().startTest(test)
        self.started.append(test.id())


def child(directory: Path, name: str, receipt: Path) -> int:
    sys.path.insert(0, str(directory))
    suite = unittest.defaultTestLoader.loadTestsFromName(name)
    result = unittest.TextTestRunner(verbosity=1, resultclass=Recorder).run(suite)
    receipt.write_text(json.dumps({"ran": result.started, "ok": result.wasSuccessful(), "skipped": len(result.skipped)}))
    return 0 if result.wasSuccessful() else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--pattern", default="test_*.py")
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    parser.add_argument("--first", action="append", default=[], help="Class to start first because it is known to be long")
    parser.add_argument("--child", help=argparse.SUPPRESS)
    parser.add_argument("--receipt", type=Path, help=argparse.SUPPRESS)
    args = parser.parse_args()
    directory = args.directory.resolve()
    if args.child:
        return child(directory, args.child, args.receipt)

    groups = discover(directory, args.pattern)
    if not groups:
        print("No tests were discovered")
        return 1
    order = sorted(groups, key=lambda name: (name not in args.first, -len(groups[name]), name))
    failed, ran, skipped = [], Counter(), 0

    def run(name: str):
        with tempfile.TemporaryDirectory(prefix="unittest-receipt-") as temporary:
            receipt = Path(temporary) / "result.json"
            started = time.monotonic()
            process = subprocess.run([sys.executable, __file__, str(args.directory), "--child", name, "--receipt", str(receipt)],
                                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            result = json.loads(receipt.read_text()) if receipt.is_file() else {"ran": [], "ok": False, "skipped": 0}
            return name, time.monotonic() - started, process, result

    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        for future in [pool.submit(run, name) for name in order]:
            name, seconds, process, result = future.result()
            ok = process.returncode == 0 and result["ok"]
            print(f"{'ok  ' if ok else 'FAIL'} {name}: {len(result['ran'])} tests in {seconds:.1f}s", flush=True)
            if not ok:
                failed.append(name)
                print(process.stdout.decode("utf-8", "replace"), flush=True)
            ran.update(result["ran"])
            skipped += result["skipped"]
    expected = Counter(test for tests in groups.values() for test in tests)
    missing = sorted((expected - ran) + (ran - expected))
    if missing:
        print("Not run exactly once: " + ", ".join(missing))
    print(f"Ran {sum(ran.values())} of {sum(expected.values())} discovered tests in {len(groups)} classes; "
          f"{skipped} skipped; {len(failed)} classes failed")
    return int(bool(failed or missing))


if __name__ == "__main__":
    raise SystemExit(main())
