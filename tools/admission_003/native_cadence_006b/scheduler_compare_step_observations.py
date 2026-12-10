#!/usr/bin/env python3
"""Compare four separately authenticated paused-Step observations in ABBA order.

This calls the strict value reader first. Process, native producer, source tree
and same-host custody remain the campaign runner's responsibility. This is an
opt-in wait-mode ablation using one application/observer source, not a B binary
versus candidate-binary comparison or original graphical fixture admission.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path


READER = Path(__file__).with_name("scheduler_read_step_boundaries.py")
spec = importlib.util.spec_from_file_location("paused_step_reader", READER)
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)


def compare_readbacks(readbacks, mode):
    reader.require(mode in ("native_inner_poll", "interruptible_sliced_deadline"), "Unknown ablation mode")
    reader.require(len(readbacks) == 4 and [r["mode"] for r in readbacks] == ["published_poll", mode, mode, "published_poll"]
                   and [r["requested_arm"] for r in readbacks] == ["reference", "candidate", "candidate", "reference"],
                   "Observations are not a complete ABBA mode comparison")
    reader.require(len({r["execution_id"] for r in readbacks}) == 4, "A process execution was reused in the comparison")
    common = ("source_revision", "observer_source_revision", "probe_sha256", "worker_observer_sha256",
              "engine", "platform", "display_server")
    reader.require(all(all(r[key] == readbacks[0][key] for key in common) for r in readbacks),
                   "Ablation application/observer/engine/platform input differs")
    reader.require(len({r["actual_work_identity_sha256"] for r in readbacks}) == 1,
                   "Actual physical inputs/work/participation differ; comparison refused")
    comparisons = []
    for phase_index in range(2):
        phases = [r["phases"][phase_index] for r in readbacks]
        reader.require(len({p["actual_steps"] for p in phases}) == 1, "Unequal Step counts")
        metrics = {}
        for key in phases[0]["timing"]:
            a = (phases[0]["timing"][key]["mean"]+phases[3]["timing"][key]["mean"])/2
            b = (phases[1]["timing"][key]["mean"]+phases[2]["timing"][key]["mean"])/2
            metrics[key] = {"reference_mean": a, "candidate_mean": b,
                "candidate_vs_reference_percent": (b/a-1)*100 if a else None,
                "p95_by_arm": [p["timing"][key]["p95"] for p in phases],
                "p99_by_arm": [p["timing"][key]["p99"] for p in phases]}
        comparisons.append({"fixture": phases[0]["fixture"], "steps_per_arm": phases[0]["actual_steps"], "metrics": metrics})
    return {"schema": "cybersand.006b.paused-step-abba-readback.v1", "status": "passed",
            "mode": mode, "order": ["A1", "B1", "B2", "A2"],
            **{key: readbacks[0][key] for key in common},
            "actual_work_identity_sha256": readbacks[0]["actual_work_identity_sha256"],
            "comparisons": comparisons, "arms": [{"label": label, "execution_id": result["execution_id"],
                 "phases": result["phases"], "joined_candidate_waits": result["joined_candidate_waits"],
                 "shutdown_usec": result["shutdown_usec"]}
                for label, result in zip(("A1", "B1", "B2", "A2"), readbacks)],
            "source_process_native_and_host_custody_proved_by_this_reader": False,
            "production_selection": False, "original_mature_acceptance": False,
            "scope": "Four strict additive Step value readbacks with equal physical work and unchanged observer. External source/native/process/same-host custody still required. UI ACK remains an observation interval. Observer image hashing affects between-request phases, CPU and frames. No significance or production benefit inferred from percentages."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=("native_inner_poll", "interruptible_sliced_deadline"), required=True)
    for name in ("reference-first", "candidate-first", "candidate-second", "reference-last"):
        parser.add_argument("--"+name, type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    paths = [getattr(args, key) for key in ("reference_first", "candidate_first", "candidate_second", "reference_last")]
    result = compare_readbacks([reader.read(path, args.expected_source) for path in paths], args.mode)
    sha = lambda path: hashlib.sha256(path.read_bytes()).hexdigest()
    result["reader_sha256"] = sha(READER)
    result["comparison_source_sha256"] = sha(Path(__file__))
    result["raw_inputs"] = [{"path": str(path), "sha256": sha(path)} for path in paths]
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({key: result[key] for key in ("status", "mode", "actual_work_identity_sha256")}))


if __name__ == "__main__":
    main()
