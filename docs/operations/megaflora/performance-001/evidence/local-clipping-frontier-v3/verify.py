#!/usr/bin/env python3
"""Decode retained local clipping evidence without compiling the simulation."""
from __future__ import annotations

import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import struct
import tarfile

ROOT = Path(__file__).resolve().parent
CHECKPOINTS = ("before-clip", "after-removal", "response-1", "response-2",
               "response-16", "response-64", "response-256", "response-1024", "response-4096")
EXPECTED = {name + suffix for name in CHECKPOINTS for suffix in (".cyps", ".cells")}


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_json(path: Path):
    return json.loads(path.read_text())


def snapshots(directory: Path) -> dict[str, bytes]:
    inventory = read_json(directory / "snapshot-inventory.json")
    if set(inventory) != EXPECTED:
        raise ValueError("Missing physical/canonical clipping checkpoints")
    decoded = {}
    for name, row in inventory.items():
        packed = (directory / row["retained_as"]).read_bytes()
        if digest(packed) != row["retained_sha256"]:
            raise ValueError("Compressed identity changed: " + name)
        raw = gzip.decompress(packed)
        if len(raw) != row["bytes"] or digest(raw) != row["sha256"]:
            raise ValueError("Original identity changed: " + name)
        decoded[name] = raw
    decoded["response.csv"] = (directory / "response.csv").read_bytes()
    return decoded


def cells(data: bytes) -> list[tuple[int, int, int, int]]:
    if data[:5] != b"CYMP1" or struct.unpack_from("<II", data, 5) != (192, 256):
        raise ValueError("Canonical dimensions changed")
    if len(data) != 13 + 192 * 256 * 6:
        raise ValueError("Canonical cell window is incomplete")
    return list(struct.iter_unpack("<BHBh", data[13:]))


def roots(frame):
    return {index: (material, state_a >> 8, state_b) for index, (material, state_a, state_b, _) in enumerate(frame)
            if 167 <= material <= 197 and state_b & 7 == 1}


def energy(frame) -> int:
    return sum(a & 255 for material, a, _, _ in frame if 167 <= material <= 197)


def main() -> None:
    report = read_json(ROOT / "report.json")
    if report["status"] != "passed" or report["recipe"]["workers"] != [1, 4]:
        raise ValueError("Completed one/four-worker evidence is required")
    sources = report["source_inputs"]
    if sources["control"]["commit"] != "867b31fcb3bee9a7b092e74641e30053fe1bb27a" or sources["candidate"]["commit"] != "ab9dd37d955fdf3fd2b5eff61655ad5e54823ac7":
        raise ValueError("Exact qualified source identity changed")
    for role in ("control", "candidate"):
        with tarfile.open(ROOT / ("native-source-" + role + ".tar.gz")) as archive:
            members = archive.getmembers()
            expected = sources[role]["inputs"]
            if len(members) != len(expected) or {member.name for member in members} != set(expected):
                raise ValueError("Complete original native source inventory is required")
            for member in members:
                if not member.isfile() or digest(archive.extractfile(member).read()) != expected[member.name]:
                    raise ValueError("Original native source bytes changed: " + member.name)
    for name, field in (("apparatus.cpp", "apparatus_sha256"),
                        ("apparatus/local_clipping.py", "driver_sha256"),
                        ("apparatus/compare.py", "shared_compare_sha256")):
        if digest((ROOT / name).read_bytes()) != report[field]:
            raise ValueError("Apparatus changed: " + name)
    decoded = {name: snapshots(ROOT / "runs" / name)
               for name in ("control-w1", "candidate-w1", "control-w4", "candidate-w4")}
    baseline = decoded["control-w1"]
    for name, current in decoded.items():
        if current != baseline:
            raise ValueError("Exact full-state/response mismatch: " + name)
    independent = read_json(ROOT / "independent-review-all-workers.json")
    if independent["status"] != "passed" or len(independent["files"]) != 19:
        raise ValueError("Independent review is incomplete")
    for row in independent["files"]:
        if digest(baseline[row["path"]]) != row["sha256"]:
            raise ValueError("Fresh build differs from independent reviewed bytes")
    frames = {name: cells(baseline[name + ".cells"]) for name in CHECKPOINTS}
    before, removed, repaired, final = [frames[name] for name in
                                       ("before-clip", "after-removal", "response-1", "response-4096")]
    index = 219 * 192 + 96
    changed = [i for i, (a, b) in enumerate(zip(before, removed, strict=True)) if a != b]
    if changed != [index] or before[index][0] != 167 or removed[index][0] != 0 or repaired[index][0] != 167:
        raise ValueError("Exactly one actual Oak erasure and recolonisation is required")
    for frame in frames.values():
        if roots(frame) != roots(before):
            raise ValueError("Root position/species/structure/development changed")
    credit = dict(before=energy(before), erased=before[index][1] & 255, final=energy(final))
    credit["spent"] = credit["before"] - credit["erased"] - credit["final"]
    if credit != dict(before=29420, erased=16, final=29403, spent=1):
        raise ValueError("Independent finite-credit ledger changed")
    rows = list(csv.DictReader(io.StringIO(baseline["response.csv"].decode())))
    if [int(row["tick"]) for row in rows] != list(range(1, 4097)):
        raise ValueError("Incomplete response interval")
    rest_start = 1 + max(int(row["tick"]) for row in rows if int(row["visited"]) or int(row["active_blocks"]))
    visits = sum(int(row["visited"]) for row in rows)
    peak = max(int(row["active_blocks"]) for row in rows)
    if (rest_start, visits, peak) != (29, 47615, 12):
        raise ValueError("Complete response work changed")
    print(json.dumps(dict(passed=True, runs=4, exact_files_per_pair=19,
                          source_pairs=2, worker_pairs=2, finite_credit=credit,
                          repair_tick=1, returned_rest_tick=rest_start,
                          response_visits=visits, peak_active_blocks=peak,
                          all_roots_structurally_preserved=True), indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
