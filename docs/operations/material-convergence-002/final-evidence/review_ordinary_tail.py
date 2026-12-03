"""Replay the frozen campaign's adverse tail without trimming original samples."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics
import subprocess
import zipfile

SOURCE = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
ARCHIVE_SHA256 = "f5b587879908fd479c8ddd5738770a34a2ff70c008af3ec6b54fb93b24e13105"
EXPECTED_MEMBERS = {
    "accepted-source.txt", "baseline-build.log", "candidate-build.log",
    "candidate-source.txt", "performance.json", "performance.runs.jsonl",
    "probe-binaries.sha256",
}


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def review(archive: Path, checkout: Path) -> dict:
    data = archive.read_bytes()
    assert len(data) == 184311 and digest(data) == ARCHIVE_SHA256
    with zipfile.ZipFile(archive) as bundle:
        assert set(bundle.namelist()) == EXPECTED_MEMBERS
        assert len(bundle.namelist()) == len(EXPECTED_MEMBERS)
        assert bundle.testzip() is None
        payloads = {name: bundle.read(name) for name in EXPECTED_MEMBERS}
    assert payloads["candidate-source.txt"].decode().strip() == SOURCE
    report = json.loads(payloads["performance.json"])
    runs = [json.loads(line) for line in payloads["performance.runs.jsonl"].splitlines()]
    assert report["candidate_source"] == SOURCE and len(runs) == 108
    assert report["completed"] is True and report["disposition"] == "HOLD_FOR_TAIL_REVIEW"
    assert report["mandatory_numeric_and_identity_gates_pass"] is True
    selected = [row for row in runs if (row["scene"], row["side"], row["workers"]) == ("active_liquids", 512, 4)]
    assert len(selected) == 6
    assert {(row["role"], row["repeat"]) for row in selected} == {
        (role, repeat) for role in ("baseline", "candidate") for repeat in range(3)
    }
    reviewed = []
    for row in selected:
        assert row["warmup_ticks"] == row["first_tick"] == 32
        assert row["last_tick"] == 160 and row["semantic_ticks"] == 128
        assert row["observed_workers"] == 4 and row["living_cells"] == 0
        intervals = row["tick_ms"]
        assert len(intervals) == 128 and all(math.isfinite(x) and x >= 0 for x in intervals)
        p99 = sorted(intervals)[math.ceil(0.99 * len(intervals)) - 1]
        assert math.isclose(p99, row["p99_tick_ms"], rel_tol=1e-12)
        assert math.isclose(sum(intervals), row["elapsed_ms"], rel_tol=1e-9)
        ranked = sorted(enumerate(intervals, row["first_tick"] + 1), key=lambda pair: pair[1], reverse=True)
        reviewed.append({
            "role": row["role"], "repeat": row["repeat"],
            "p99_tick_ms": p99, "worst_tick_ms": max(intervals),
            "five_slowest_ticks": [{"native_tick": tick, "milliseconds": ms} for tick, ms in ranked[:5]],
            "p99_native_ticks": [tick for tick, ms in ranked if ms == p99],
            "observed_workers": row["observed_workers"], "living_cells": row["living_cells"],
            "visited_cells": row["visited_cells"], "moved_cells": row["moved_cells"],
            "scheduled_cores": row["scheduled_cores"],
            "setup_tuple_digest": row["setup_tuple_digest"], "final_tuple_digest": row["final_tuple_digest"],
        })
    work_keys = ("visited_cells", "moved_cells", "scheduled_cores", "setup_tuple_digest", "final_tuple_digest")
    assert all(len({row[key] for row in selected}) == 1 for key in work_keys)
    controls = [row["p99_tick_ms"] for row in selected if row["role"] == "baseline"]
    candidates = [row["p99_tick_ms"] for row in selected if row["role"] == "candidate"]
    ratio = statistics.median(candidates) / statistics.median(controls)
    groups = [row for row in report["groups"] if row.get("tail_review_required", False)]
    assert len(groups) == 1 and (groups[0]["scene"], groups[0]["side"], groups[0]["workers"]) == ("active_liquids", 512, 4)
    assert math.isclose(ratio, groups[0]["p99_tail_ratio"], rel_tol=1e-12)
    source_paths = ("native/include/cybersand/world.hpp", "native/src/world.cpp", "tools/material_renaissance/publication.py")
    sources = {path: subprocess.check_output(["git", "-C", str(checkout), "show", SOURCE + ":" + path]) for path in source_paths}
    header = sources[source_paths[0]].decode()
    world = sources[source_paths[1]].decode()
    assert "std::uint8_t update_epoch_ = 0;" in header
    assert "update_epoch_ = static_cast<std::uint8_t>(update_epoch_ + 1U);" in world
    assert "const bool epoch_wrapped = update_epoch_ == 0;" in world
    begin_tick = world[world.index("void World::begin_tick(TickStats& stats)"):]
    assert begin_tick.index("update_epoch_ = 1;") < begin_tick.index("stats.tick = tick_index_;")
    # This literal counter model corresponds to the inspected source above.
    # It is a causal exclusion for the original observed window, not a timing simulation.
    epoch = 0
    wraps = []
    for tick in range(1, 512):
        epoch = (epoch + 1) & 255
        if epoch == 0:
            wraps.append(tick)
            epoch = 1
    assert wraps == [256, 511]
    wraps_in_window = [tick for tick in wraps if 32 < tick <= 160]
    assert not wraps_in_window
    return {
        "schema": "cybersand.material-convergence.ordinary-tail-causal-review.v1",
        "source_commit": SOURCE,
        "run_id": 47004333542, "run_attempt": 1, "job_id": 143906277549,
        "artifact": {"id": 15672553848, "size_bytes": len(data), "sha256": digest(data)},
        "payload_hashes": {name: digest(value) for name, value in sorted(payloads.items())},
        "source_hashes": {name: digest(value) for name, value in sources.items()},
        "case": {"scene": "active_liquids", "side": 512, "requested_workers": 4,
                 "actual_workers": 4, "warmup_ticks": 32, "first_observed_native_tick": 33,
                 "last_observed_native_tick": 160, "observed_ticks_per_process": 128,
                 "processes": 6, "original_intervals": 768},
        "hardware": report["hardware"], "original_limits": report["limits"],
        "minimum_registered_median_retention": min(row["throughput_retention"] for row in report["groups"] if row["unchanged_default_workload"]),
        "p99_ratio": ratio, "all_candidate_repeat_p99_exceed_all_baseline_repeat_p99": min(candidates) > max(controls),
        "complete_native_work_and_tuple_identity": True,
        "epoch_wrap_model": {"initial_epoch": 0, "first_wrap_tick": 256, "later_wrap_period": 255,
                             "wraps_in_observed_window": wraps_in_window,
                             "scope": "Counter model of the inspected frozen source; no epoch rollover occurs in this failing window."},
        "process_observations": reviewed,
        "disposition": "HOLD_FOR_TAIL_REVIEW",
        "causality": {
            "excluded": ["Epoch rollover in the observed window", "Different counted native work", "Botanical population in this ordinary workload"],
            "not_established": ["Cache or branch behaviour", "Memory bandwidth", "Operating-system scheduling", "CPU frequency or shared-host contention"],
            "sample_policy": "All original processes and all128 intervals per process retained; no trimming, new warmup, threshold change or tail waiver.",
        },
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", required=True, type=Path)
    parser.add_argument("--checkout", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    result = review(args.archive, args.checkout)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({key: result[key] for key in ("source_commit", "p99_ratio", "disposition")}))


if __name__ == "__main__":
    main()
