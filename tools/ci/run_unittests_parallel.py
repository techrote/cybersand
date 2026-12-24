#!/usr/bin/env python3
"""Run one directory's discovered unittests side by side, a test class per process.

Same discovery, tests and verdicts as `python -m unittest discover`; only the waiting
overlaps. A class with a class or module fixture stays whole; a long one without is
divided. `--shard 2/3` runs one deterministic share, so jobs can split a directory.
Every test of the share must be reported exactly once, or the run fails.
"""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import json
import math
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
        if isinstance(test, unittest.loader._FailedTest):
            # Loading the module again in its own process reports the real import error.
            groups[test._testMethodName] = [test._testMethodName]
            continue
        groups.setdefault(test.id().rsplit(".", 1)[0], []).append(test.id())
    return groups


UNKNOWN_SECONDS = 1.0


def indivisible(name: str) -> bool:
    module, _, attribute = name.rpartition(".")
    loaded = sys.modules.get(module)
    kind = getattr(loaded, attribute, None)
    if not isinstance(kind, type) or not issubclass(kind, unittest.TestCase):
        return True
    return (hasattr(loaded, "setUpModule") or hasattr(loaded, "tearDownModule")
            or kind.setUpClass.__func__ is not unittest.TestCase.setUpClass.__func__
            or kind.tearDownClass.__func__ is not unittest.TestCase.tearDownClass.__func__)


def plan(groups: dict[str, list[str]], seconds: dict[str, float], count: int, piece: float = 90.0) -> list[list[tuple]]:
    """Deal (expected seconds, class, tests) to equal shards, longest first."""
    pieces = []
    for name, tests in groups.items():
        cost = seconds.get(name, UNKNOWN_SECONDS)
        parts = 1 if indivisible(name) else max(1, min(len(tests), math.ceil(cost / piece)))
        pieces += [(cost / parts, name, tests[part::parts]) for part in range(parts)]
    shards: list[list[tuple]] = [[] for _ in range(count)]
    for item in sorted(pieces, key=lambda item: (-item[0], item[1], item[2])):
        min(shards, key=lambda shard: sum(other[0] for other in shard)).append(item)
    return shards


class Recorder(unittest.TextTestResult):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.started = []

    def startTest(self, test):
        super().startTest(test)
        failed_import = isinstance(test, unittest.loader._FailedTest)
        self.started.append(test._testMethodName if failed_import else test.id())


def child(directory: Path, names: list[str], receipt: Path) -> int:
    sys.path.insert(0, str(directory))
    suite = unittest.defaultTestLoader.loadTestsFromNames(names)
    result = unittest.TextTestRunner(verbosity=1, resultclass=Recorder).run(suite)
    receipt.write_text(json.dumps({"ran": result.started, "ok": result.wasSuccessful(), "skipped": len(result.skipped)}))
    return 0 if result.wasSuccessful() else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--pattern", default="test_*.py")
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    parser.add_argument("--seconds", type=Path, help="Measured seconds per class, for balance only")
    parser.add_argument("--shard", default="1/1", help="Share to run, as N/COUNT")
    parser.add_argument("--child", nargs="+", help=argparse.SUPPRESS)
    parser.add_argument("--receipt", type=Path, help=argparse.SUPPRESS)
    args = parser.parse_args()
    directory = args.directory.resolve()
    if args.child:
        return child(directory, args.child, args.receipt)

    groups = discover(directory, args.pattern)
    if not groups:
        print("No tests were discovered")
        return 1
    index, count = map(int, args.shard.split("/"))
    if not 1 <= index <= count:
        parser.error("--shard must be N/COUNT with 1 <= N <= COUNT")
    seconds = json.loads(args.seconds.read_text(encoding="utf-8"))["seconds"] if args.seconds else {}
    order = plan(groups, seconds, count)[index - 1]
    failed, ran, skipped = [], Counter(), 0

    def run(item: tuple):
        _cost, name, tests = item
        with tempfile.TemporaryDirectory(prefix="unittest-receipt-") as temporary:
            receipt = Path(temporary) / "result.json"
            started = time.monotonic()
            process = subprocess.run([sys.executable, __file__, str(args.directory), "--receipt", str(receipt), "--child", *tests],
                                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            result = json.loads(receipt.read_text()) if receipt.is_file() else {"ran": [], "ok": False, "skipped": 0}
            return name, time.monotonic() - started, process, result

    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        for future in [pool.submit(run, item) for item in order]:
            name, seconds, process, result = future.result()
            ok = process.returncode == 0 and result["ok"]
            print(f"{'ok  ' if ok else 'FAIL'} {name}: {len(result['ran'])} tests in {seconds:.1f}s", flush=True)
            if not ok:
                failed.append(name)
                print(process.stdout.decode("utf-8", "replace"), flush=True)
            ran.update(result["ran"])
            skipped += result["skipped"]
    expected = Counter(test for _cost, _name, tests in order for test in tests)
    missing = sorted((expected - ran) + (ran - expected))
    if missing:
        print("Not run exactly once: " + ", ".join(missing))
    print(f"Ran {sum(ran.values())} of {sum(expected.values())} assigned tests in {len(order)} processes, "
          f"share {args.shard} of {sum(map(len, groups.values()))} discovered; {skipped} skipped; {len(failed)} failed")
    return int(bool(failed or missing))


if __name__ == "__main__":
    raise SystemExit(main())
