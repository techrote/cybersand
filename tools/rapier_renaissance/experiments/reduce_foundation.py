#!/usr/bin/env python3
"""Reduce completed foundation receipts without executing a physics runtime.

Exact equality means equality of the recorded observables on this host. It does
not establish general determinism, full physical equivalence, or owner approval.
"""
from __future__ import annotations

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import statistics


META = {"schema_version", "experiment", "case", "parameters", "godot", "layer",
        "thread_environment", "thread_name_counts", "thread_override_supported",
        "failures", "step_us"}
REPORTING = {"final_base_contacts", "tail_base_normal_impulse", "friction_magnitude_sum",
             "final_reaction_impulse", "joint_reaction"}


def digest(value: object) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"),
                                     allow_nan=False).encode()).hexdigest()


def mechanical(result: dict) -> tuple[dict, str]:
    value = {key: item for key, item in result.items() if key not in META | REPORTING}
    case = result["case"]
    scope = "Recorded mechanical observables and full state-trace digest where provided."
    if case in {"friction", "restitution"}:
        # The original digest includes contact reporting, which changed between
        # versions. Do not present it as a pure trajectory digest.
        value.pop("trace_sha256", None)
        value["trace"] = [row["state"] for row in result.get("trace", [])]
        scope = "Recorded final state and summary observables only; original full trace digest includes contact reporting."
    elif case == "contact_semantics":
        value["records"] = [{key: row[key] for key in ("phase", "step", "dt", "state")}
                            for row in result["records"]]
        scope = "Recorded sparse body-state samples; contact impulse/count reporting excluded."
    elif case == "ccd":
        value["trace"] = [row["state"] for row in result["trace"]]
        scope = "Every body-state sample over the six-step fixed-wall scene."
    return value, scope


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campaign", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    campaign = json.loads(args.campaign.read_text())
    directory = args.campaign.parent
    groups: dict[str, dict[str, list]] = defaultdict(lambda: defaultdict(list))
    failures = []
    sources: dict[str, set] = defaultdict(set)
    for attempt in campaign["attempts"]:
        receipt_path = directory / Path(attempt["receipt"]["path"]).name
        receipt = json.loads(receipt_path.read_text())
        actual_sha = hashlib.sha256(receipt_path.read_bytes()).hexdigest()
        if actual_sha != attempt["receipt"]["sha256"]:
            failures.append({"attempt": attempt["id"], "reason": "receipt hash mismatch"})
        for name in ("script", "runner", "godot", "addon_library"):
            sources[name].add(receipt[name]["sha256"])
        for run in receipt["runs"]:
            if (run["returncode"] != 0 or run["timed_out"] or run["result_count"] != 1
                    or run.get("runtime_error_lines") or run["results"][0].get("failures")):
                failures.append({"attempt": attempt["id"], "reason": "measurement failure"})
                continue
            result = run["results"][0]
            measured, scope = mechanical(result)
            instrumented = {key: item for key, item in result.items() if key not in META}
            arm = attempt["variant"] + "/threads=" + attempt["threads"]
            groups[attempt["case"]][arm].append({
                "receipt": receipt_path.name, "receipt_sha256": actual_sha,
                "repeat": attempt["repeat"], "mechanical_sha256": digest(measured),
                "instrumented_sha256": digest(instrumented),
                "original_trace_sha256": result.get("trace_sha256"),
                "step_us": result.get("step_us"), "mechanical_scope": scope,
                "mechanical_observables": measured,
            })
    rows = []
    for case, arms in groups.items():
        row = {"case": case, "arms": [], "all_recorded_mechanical_observables_equal":
               len({r["mechanical_sha256"] for runs in arms.values() for r in runs}) == 1,
               "all_instrumented_observables_equal":
               len({r["instrumented_sha256"] for runs in arms.values() for r in runs}) == 1}
        for arm, runs in arms.items():
            times = [r["step_us"] for r in runs if r["step_us"] is not None]
            medians = [t["median"] for t in times]
            representative = dict(runs[0]["mechanical_observables"])
            trace = representative.pop("trace", [])
            if trace:
                representative["trace_sample_count"] = len(trace)
                representative["trace_first_sample"] = trace[0]
                representative["trace_last_sample"] = trace[-1]
            row["arms"].append({
                "arm": arm, "repetitions": len(runs),
                "unique_mechanical_fingerprints": sorted({r["mechanical_sha256"] for r in runs}),
                "unique_instrumented_fingerprints": sorted({r["instrumented_sha256"] for r in runs}),
                "mechanical_scope": runs[0]["mechanical_scope"],
                "representative_observables": representative,
                "step_timing_per_trial": times,
                "median_of_trial_medians_us": statistics.median(medians) if medians else None,
                "receipts": [{key: r[key] for key in ("receipt", "receipt_sha256", "repeat",
                             "mechanical_sha256", "instrumented_sha256", "original_trace_sha256")}
                             for r in runs],
            })
        rows.append(row)
    output = {"schema_version": 1, "experiment": "RAPIER-RENAISSANCE-001", "status": "Draft/HOLD",
              "campaign_started_utc": campaign["started_utc"],
              "campaign_finished_utc": campaign.get("finished_utc"),
              "attempts": len(campaign["attempts"]), "failures": failures,
              "source_hashes": {k: sorted(v) for k, v in sources.items()},
              "scope": "Isolated Godot4.7 Linux RID scenes on one hosted machine; no CyberSand scene or cellular workers.",
              "limitations": [
                  "Timing is exploratory: other research compilation was possible on the shared host.",
                  "Trial percentiles are retained separately; percentile values are not pooled or averaged.",
                  "An empty thread name in the original receipts is a failed procfs name read, not a worker identity.",
                  "Per-body CCD off does not disable automatic fixed-collider CCD in these Rapier versions.",
                  "A successful measurement process may record an incorrect physical result; process success is not a physics pass.",
                  "Equal fingerprints only cover recorded data and explicitly stated trace scope.",
              ], "cases": rows}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(output, indent=2, allow_nan=False) + "\n")
    for row in rows:
        print(json.dumps({"case": row["case"], "mechanical_equal": row["all_recorded_mechanical_observables_equal"],
                          "instrumented_equal": row["all_instrumented_observables_equal"],
                          "trial_median_us": {arm["arm"]: arm["median_of_trial_medians_us"] for arm in row["arms"]}}))
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
