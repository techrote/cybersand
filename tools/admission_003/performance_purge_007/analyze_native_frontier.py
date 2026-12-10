#!/usr/bin/env python3
"""Reduce complete native populations and preserve every work/state difference."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics


def distribution(values):
    ordered = sorted(values)
    return {"count": len(values), "mean": statistics.mean(values),
            **{f"p{p}": ordered[math.ceil(len(ordered) * p / 100) - 1]
               for p in (50, 95, 99)}, "worst": ordered[-1]}


def reduce_summary(path):
    source = json.loads(path.read_text())
    groups = {}
    errors = []
    for record in source["records"]:
        request = record["request"]
        key = (request["fixture"], request["side"], request["workers"], request["projection"])
        raw_path = path.parent / (record["name"] + ".json")
        if record["returncode"] != 0 or not raw_path.is_file():
            errors.append({"name": record["name"], "reason": "execution or missing population"})
            continue
        raw_bytes = raw_path.read_bytes()
        if hashlib.sha256(raw_bytes).hexdigest() != record["raw_sha256"]:
            raise ValueError("Raw population changed: " + str(raw_path))
        raw = json.loads(raw_bytes)
        if len(raw["measured_rows"]) != request["samples"]:
            raise ValueError("Incomplete population: " + str(raw_path))
        groups.setdefault(key, []).append((record, raw))
    rows = []
    for key, entries in sorted(groups.items()):
        arms = {}
        for arm in source["manifest"]["arms"]:
            name = arm["name"]
            selected = [(record, raw) for record, raw in entries
                        if record["request"]["arm"]["name"] == name]
            if not selected:
                errors.append({"case": key, "arm": name, "reason": "missing comparison arm"})
                continue
            populations = [tick for _, raw in selected for tick in raw["measured_rows"]]
            arms[name] = {"repetitions": len(selected), "observed_source": arm,
                          "statistics_usec": {field: distribution([tick[field] for tick in populations])
                                              for field in ("call_usec", "native_usec", "projection_usec")},
                          "per_repetition": [{"name": record["name"], "state": record["state"],
                                              "work": record["work"],
                                              "native_mean_usec": record["statistics_usec"]["native_usec"]["mean"]}
                                             for record, _ in selected]}
        state_fields = ["initial_material_sha256", "initial_state_hash", "terminal_material_sha256",
                        "terminal_state_hash", "completed_ticks", "attempted_ticks", "failed"]
        state_equalities = {field: len({json.dumps(record["state"][field], sort_keys=True)
                                       for record, _ in entries}) == 1 for field in state_fields}
        work_equalities = {field: len({record["work"][field] for record, _ in entries}) == 1
                           for field in ("moves", "scanned", "scheduler_jobs", "parallel_phases")}
        row = {"fixture": key[0], "side": key[1], "workers": key[2], "projection": key[3],
               "arms": arms, "state_equalities": state_equalities, "work_equalities": work_equalities}
        if "main" in arms and "B" in arms:
            row["B_mean_native_change_percent"] = 100 * (
                arms["B"]["statistics_usec"]["native_usec"]["mean"] /
                arms["main"]["statistics_usec"]["native_usec"]["mean"] - 1)
        rows.append(row)
    return {"schema": "cybersand.007.native-frontier-comparison.v1",
            "source_summary_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "execution_errors": errors, "rows": rows,
            "physical_gpu": False, "application_fps_measured": False,
            "limitations": ["Same-host headless native calls, not displayed gameplay frames.",
                            "Short repetitions characterize these exact fixtures only.",
                            "No claim to resolve historical worker-participation inequalities."]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("summary", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    result = reduce_summary(args.summary)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"rows": len(result["rows"]), "errors": result["execution_errors"],
                      "state_and_work_equal": all(all(row["state_equalities"].values()) and
                                                   all(row["work_equalities"].values())
                                                   for row in result["rows"])}))
