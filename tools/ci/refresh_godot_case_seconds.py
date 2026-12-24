#!/usr/bin/env python3
"""Regenerate the committed per-case scheduling estimates from original shard artifacts.

Save the shard artifact zips of one or more complete passing runs unopened, then:
  python tools/ci/refresh_godot_case_seconds.py --root RUN_A_ZIPS [--root RUN_B_ZIPS]
Estimates only balance shards. They never change a watchdog, a verdict or which cases run.
"""

import argparse
from collections import Counter
import json
from pathlib import Path
import statistics
import zipfile

import artifact_log_chunks
import godot_scheduling as scheduling

RECEIPTS = {"timings.json": "linux", "windows-execution.json": "windows"}


def owner(path: str, names: set[str]) -> str | None:
    """The case whose log or artifact directory holds this archive member."""
    for part in path.split("/"):
        for suffix in (".", "-artifacts"):
            name = part.split(suffix, 1)[0]
            if name != part and name in names:
                return name
    return None


def read_shard(path: Path) -> tuple[str, str, dict[str, dict], Counter]:
    with zipfile.ZipFile(path) as archive:
        members = archive.infolist()
        found = [member for member in members if member.filename.rsplit("/", 1)[-1] in RECEIPTS]
        if len(found) != 1:
            raise ValueError(f"Expected one shard receipt: {path}")
        report = json.loads(archive.read(found[0]))
        platform = RECEIPTS[found[0].filename.rsplit("/", 1)[-1]]
        if report.get("status") != "passed" or report.get("completed") is not True:
            raise ValueError(f"Only complete passing shards supply estimates: {path}")
        # A reused row belongs to the attempt that executed it, not to this one.
        rows = {row["name"]: row for row in report["results"]
                if row["role"] == "case" and "reused_from_attempt" not in row}
        sizes: Counter = Counter()
        for member in members:
            sizes[owner(member.filename, set(rows))] += member.file_size
            # A log too large for one upload travels in parts that only the manifest names.
            if member.filename.rsplit("/", 1)[-1] == artifact_log_chunks.MANIFEST:
                for log in json.loads(archive.read(member))["logs"]:
                    sizes[owner(log["path"], set(rows))] += log["bytes"]
    run = report["run_id"] if platform == "windows" else report["identity"]["run_id"]
    return platform, str(run), rows, sizes


def collect(roots: list[Path]) -> dict:
    seconds: dict = {platform: {} for platform in RECEIPTS.values()}
    evidence: dict = {platform: {} for platform in RECEIPTS.values()}
    cores: dict[str, float] = {}
    committed, alone = scheduling.lane_estimates()
    alone = set(alone)
    runs = set()
    for root in roots:
        for path in sorted(root.glob("*.zip")):
            platform, run, shard, sizes = read_shard(path)
            runs.add(run)
            for name, row in shard.items():
                seconds[platform].setdefault(name, []).append(row["seconds"])
                # Only Linux observes a process's processor time. A child compiler is not in it.
                busy = (row.get("resources") or {}).get("cpu_seconds")
                if busy and row["seconds"] >= 5 and not row.get("overlapped"):  # Sharing hides real demand.
                    cores[name] = max(cores.get(name, 0), busy / row["seconds"])
                if row.get("overlapped_attempt"):
                    alone.add(name)
                evidence[platform].setdefault(name, []).append(sizes[name] / 2**20)
    if not all(seconds.values()):
        raise ValueError("Both platforms need original shard receipts")
    # Time balances on the typical run; evidence must fit on the largest one.
    return {"schema": scheduling.CASE_SECONDS_SCHEMA, "source_runs": sorted(runs),
            "lanes": {name: value for name, value in sorted({**{
                name: value for name, value in committed.items() if name in seconds["linux"] and name not in cores},
                **{name: round(value * 2) / 2 for name, value in cores.items() if value >= 1.25}}.items())},
            "alone": sorted(alone),
            "seconds": {platform: {name: max(0.1, round(statistics.median(values), 1)) for name, values in cases.items()}
                        for platform, cases in seconds.items()},
            "evidence_mb": {platform: {name: round(max(values), 1) for name, values in cases.items()
                                       if max(values) > scheduling.UNKNOWN_EVIDENCE_MB}
                            for platform, cases in evidence.items()}}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--root", type=Path, action="append", required=True, help="Directory of shard artifact zips")
    parser.add_argument("--output", type=Path, default=scheduling.CASE_SECONDS)
    args = parser.parse_args()
    document = collect(args.root)
    args.output.write_text(json.dumps(document, indent=1, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    for platform, cases in document["seconds"].items():
        large = document["evidence_mb"][platform]
        print(f"{platform}: {len(cases)} cases, {sum(cases.values()) / 60:.0f} minutes, {sum(large.values()):.0f} MiB of "
              f"evidence, longest {max(cases, key=cases.get)}, largest {max(large, key=large.get, default='none')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
