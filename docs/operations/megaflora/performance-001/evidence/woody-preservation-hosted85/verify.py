#!/usr/bin/env python3
"""Independently decode and compare every retained woody capture/state file."""
from __future__ import annotations

import gzip
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_json(path: Path):
    return json.loads(path.read_text())


def inspect(directory: Path) -> dict[str, bytes]:
    inventory = read_json(directory / "snapshot-inventory.json")
    decoded = {}
    for name, row in inventory.items():
        packed = (directory / row["retained_as"]).read_bytes()
        if sha(packed) != row["retained_sha256"]:
            raise ValueError("Compressed identity changed: " + str(directory / name))
        data = gzip.decompress(packed)
        if len(data) != row["bytes"] or sha(data) != row["sha256"]:
            raise ValueError("Original identity changed: " + str(directory / name))
        decoded[name] = data
    return decoded


def semantic_observation(row: dict) -> dict:
    return {key: value for key, value in row.items()
            if key != "native_seconds" and not key.startswith("cumulative_tick_")}


def main() -> None:
    report = read_json(ROOT / "report.json")
    if report["status"] != "passed" or report["workers"] != 1 or report["ticks"] != 32768:
        raise ValueError("Original qualified woody scope changed")
    for name, field in (("apparatus.cpp", "observer_apparatus_sha256"),
                        ("original-woody-fixture.cpp", "original_fixture_sha256"),
                        ("apparatus/woody_preservation.py", "driver_sha256"),
                        ("apparatus/compare.py", "shared_compare_sha256"),
                        ("apparatus/preservation.py", "shared_preservation_sha256")):
        if sha((ROOT / name).read_bytes()) != report[field]:
            raise ValueError("Apparatus identity changed: " + name)
    result = dict(schema="cybersand.megaflora-performance.woody-preservation-verification.v1",
                  passed=True, file_pairs=0, semantic_observation_pairs=0, specimens=[])
    for specimen in report["specimens"]:
        name = specimen["name"]
        left = inspect(ROOT / "runs" / name / "control")
        right = inspect(ROOT / "runs" / name / "candidate")
        if left.keys() != right.keys() or len(left) != 21:
            raise ValueError("Incomplete original captures: " + name)
        for filename in left:
            if left[filename] != right[filename]:
                raise ValueError("Full byte mismatch: " + name + "/" + filename)
        observations = specimen["observations"]
        for a, b in zip(observations["control"], observations["candidate"], strict=True):
            if semantic_observation(a) != semantic_observation(b):
                raise ValueError("Non-timing observation mismatch: " + name)
            result["semantic_observation_pairs"] += 1
        final = observations["candidate"][-1]
        for field in ("cells", "aerial_height"):
            if final[field] != specimen["original_fixture"][field]:
                raise ValueError("Historical morphology changed: " + name + "/" + field)
        result["file_pairs"] += len(left)
        result["specimens"].append(dict(name=name, file_pairs=len(left),
            cells=final["cells"], aerial_height=final["aerial_height"],
            content_hash=final["content_hash"], active_blocks=final["active_blocks"]))
    print(json.dumps(result, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
