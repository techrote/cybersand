#!/usr/bin/env python3
"""Recover selected original transaction costs; do not create new timing claims."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import statistics
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import inspect_hosted_campaigns as original

SOURCE = "9c80df0d4db2a2ce9b74885b5ee097030e82531f"
PROFILES = ("w1-vehicle", "w4-vehicle", "w1-population_0", "w4-population_0")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require(value, reason):
    if not value:
        raise ValueError(reason)


def inspect(directory):
    summary = json.loads((directory / "summary.json").read_text())
    require(summary["source"]["head"] == SOURCE and summary["ok"] and summary["complete"]
            and not summary["source_drift"] and summary["repetitions"] == 4,
            "original exact-source campaign is incomplete or different")
    records, profiles = [], {}
    for key in PROFILES:
        rows = [row for row in summary["rows"] if row["profile_key"] == key]
        require(len(rows) == 8 and {(row["configuration"], row["attempt"]) for row in rows}
                == {(role, attempt) for role in ("current-legacy", "current-owned") for attempt in range(4)},
                "selected original process population differs")
        phase_costs = {}
        for row in rows:
            case = row["config"]
            path = directory / ("block-%02d-%s" % (row["block"], row["configuration"])) \
                   / ("w%d" % case["workers"]) / ("%s-r%02d" % (case["id"], row["attempt"]))
            receipt = json.loads((path / "attempt.json").read_text())
            require(all(row.get(k) == v for k, v in receipt.items())
                    and json.loads((path / "config.json").read_text()) == case,
                    "original attempt/configuration receipt changed")
            require(row["returncode"] == 0 and row["status"] == "pass" and not row.get("timed_out")
                    and row["timeout_seconds"] == 120 and case["warmup"] == 60 and case["steps"] == 180,
                    "original process completion or workload changed")
            for name in ("result", "stdout", "stderr"):
                require(sha(path / (name + (".json" if name == "result" else ".txt"))) == row[name + "_sha256"],
                        "original bytes changed: " + name)
            result = json.loads((path / "result.json").read_text())
            original.inspect_workload_result(result, row, (path / "stdout.txt").read_text(),
                                             (path / "stderr.txt").read_text())
            require(result["completed_ticks"] == result["manual_steps"] == 240,
                    "original native/mechanical semantic work differs")
            costs = phase_costs.setdefault(row["configuration"], [])
            costs.append({"semantic_ticks_s": 180e6 / sum(sample[5] for sample in result["timings"]),
                          "median_us": {name: statistics.median(sample[index] for sample in result["timings"])
                                        for index, name in enumerate(original.TIMING_COLUMNS) if name.endswith("_us")}})
            records.append({"path": path.relative_to(directory).as_posix(), "profile": key,
                            "configuration": row["configuration"], "attempt": row["attempt"],
                            "attempt_sha256": sha(path / "attempt.json"),
                            "result_sha256": row["result_sha256"], "stdout_sha256": row["stdout_sha256"],
                            "stderr_sha256": row["stderr_sha256"], "trace_sha256": row["trace_sha256"]})
        require(len({row["trace_sha256"] for row in rows}) == 1,
                "paired original physical trajectories differ")
        paired = {role: {"semantic_ticks_s": statistics.median(row["semantic_ticks_s"] for row in values),
                         "phase_median_us": {name: statistics.median(row["median_us"][name] for row in values)
                                             for name in values[0]["median_us"]}}
                  for role, values in phase_costs.items()}
        ratio = paired["current-owned"]["semantic_ticks_s"] / paired["current-legacy"]["semantic_ticks_s"]
        require(ratio == summary["pairs"][key]["semantic_throughput_ratio"], "original ratio differs")
        profiles[key] = {"original_ratio": ratio, "configurations": paired, "physical_trace_exact": True}
    return {"source": SOURCE, "source_tree": summary["source"]["tree"],
            "original_summary_sha256": sha(directory / "summary.json"), "profiles": profiles,
            "original_processes": records, "original_native_ticks": 240 * len(records),
            "measured_transactions": 180 * len(records), "host_contention_controlled": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    value = {"schema": "cybersand.cumulative-recovery.original-owned-legacy-cost.v1",
             "scope": "Independent original T2 vehicle/empty-control readback; no fresh executions",
             "reader_sha256": sha(Path(__file__)), "platforms": {
                 platform: inspect(args.evidence_root / ("T2-owned-legacy-" + platform))
                 for platform in ("linux", "windows")},
             "interpretation": "Selected vehicle medians localize the deficit to owner/command bridge work. Native ticks and solver space steps are similar across routes; empty population has no adverse ratio. These observations do not identify a specific redundant implementation operation or close the original38-profile performance requirement.",
             "disposition": "Draft/HOLD", "physical_owner_acceptance": False}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n")
    print(json.dumps({"status": "passed", "original_processes": 64, "new_executions": 0,
                      "output": str(args.output), "sha256": sha(args.output)}))
