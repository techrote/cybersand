#!/usr/bin/env python3
"""Regenerate the committed per-case scheduling estimates from original shard receipts.

Download the shard artifacts of one or more complete successful runs, then:
  python tools/ci/refresh_godot_case_seconds.py --root DOWNLOADED_RUN [--root ANOTHER_RUN]
Estimates only balance shards. They never change a watchdog, a verdict or which cases run.
"""

import argparse
import json
from pathlib import Path
import statistics

import godot_scheduling as scheduling

RECEIPTS = {"timings.json": "linux", "windows-execution.json": "windows"}


def collect(roots: list[Path]) -> tuple[dict, list[str]]:
    samples: dict[str, dict[str, list[float]]] = {"linux": {}, "windows": {}}
    runs = set()
    for root in roots:
        for name, platform in RECEIPTS.items():
            for path in sorted(root.rglob(name)):
                report = json.loads(path.read_text(encoding="utf-8"))
                if report.get("status") != "passed" or report.get("completed") is not True:
                    raise ValueError(f"Only complete passing shards supply estimates: {path}")
                runs.add(str(report["run_id"] if platform == "windows" else report["identity"]["run_id"]))
                for row in report["results"]:
                    if row["role"] == "case":
                        samples[platform].setdefault(row["name"], []).append(row["seconds"])
    if not all(samples.values()):
        raise ValueError("Both platforms need original shard receipts")
    return {platform: {name: max(0.1, round(statistics.median(values), 1)) for name, values in sorted(cases.items())}
            for platform, cases in samples.items()}, sorted(runs)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--root", type=Path, action="append", required=True)
    parser.add_argument("--output", type=Path, default=scheduling.CASE_SECONDS)
    args = parser.parse_args()
    seconds, runs = collect(args.root)
    document = {"schema": scheduling.CASE_SECONDS_SCHEMA, "source_runs": runs, "seconds": seconds}
    args.output.write_text(json.dumps(document, indent=1, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    for platform, cases in seconds.items():
        print(f"{platform}: {len(cases)} cases, {sum(cases.values()) / 60:.0f} minutes, longest {max(cases, key=cases.get)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
