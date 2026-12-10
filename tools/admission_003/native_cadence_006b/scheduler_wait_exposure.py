#!/usr/bin/env python3
"""Separate required pacing from short-wait exposure in the retained B trace.

This supplement first executes the original strict reader unchanged. It grants
no artifact custody, native performance, kernel-attribution or application credit.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path


STRICT_SHA256 = "48710cecf1dfab10fd2b84d745b73329e657872ccf79373c77b2c418447bedb5"
TRACE_SHA256 = "14d6a1dc0e4e8c0744354fa01c5779b31e7e90dca105e004e59544f144cf1a22"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def exposure(observations: list[dict]) -> list[dict]:
    windows: dict[int, list[dict]] = {}
    previous: dict[int, dict] = {}
    for packet in observations:
        window = packet["window"]
        rows = windows.setdefault(window, [])
        for event in packet["trace"]["events"]:
            if event.get("kind") != "native_tick":
                continue
            prior = previous.get(window)
            previous[window] = event
            if prior is None:
                continue
            wait = event["wait_boundaries"]["prior_wait"]
            if not (event["body_sample"] == -1 and event["sample_wake"] is True
                    and wait["route"] == "timer"
                    and wait["world_generation"] == event["world_generation"] == prior["world_generation"]
                    and wait["tick"] == prior["tick_index"] == event["tick_index"] - 1):
                raise ValueError("Supplement requires the original contiguous no-body timer path")
            target = wait["deadline_before_usec"] + event["requested_interval_usec"]
            required = max(0, target - wait["started_usec"])
            actual = wait["ended_usec"] - wait["started_usec"]
            rows.append({
                "required_pacing_usec": required,
                "actual_wait_boundary_usec": actual,
                "beyond_deadline_usec": max(0, actual - required),
                "requested_delay_usec": wait["delay_count"] * 250,
                "actual_delay_call_usec": wait["delay_total_usec"],
                "poll_calls": wait["delay_count"],
            })
    return [
        {"window": window, "joined_rows": len(rows),
         "totals": {key: sum(row[key] for row in rows) for key in rows[0]}}
        for window, rows in windows.items() if rows
    ]


def predicate_exposure(qualified: dict) -> list[dict]:
    """Sum the unchanged reader's rows; these elapsed spans are not CPU time."""
    result = []
    for window in qualified["original_wait_reader"]["windows"]:
        rows = window["intervals"]
        total = {key: sum(row[key] for row in rows) for key in (
            "owner_probe_usec", "wait_residual_usec", "wait_usec", "delay_usec")}
        outside = total["wait_usec"] - total["delay_usec"]
        result.append({
            "window": window["window"], "joined_rows": len(rows),
            "totals": total, "outside_delay_boundary_usec": outside,
            "outside_delay_boundary_percent": 100 * outside / total["wait_usec"],
            "scope": "Elapsed owner predicate and loop residual; binder dispatch inside the measured delay call is not separately observed; no CPU or candidate benefit inferred",
        })
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--observations", type=Path, required=True)
    parser.add_argument("--strict-reader", type=Path, required=True)
    parser.add_argument("--original-reader", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if digest(args.strict_reader) != STRICT_SHA256:
        raise ValueError("Immutable strict reader differs")
    if digest(args.observations) != TRACE_SHA256:
        raise ValueError("This supplement is registered only for the retained original trace")
    spec = importlib.util.spec_from_file_location("original_strict_wait_reader", args.strict_reader)
    strict = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(strict)
    observations = [json.loads(line) for line in args.observations.read_bytes().splitlines()]
    qualified = strict.validate(observations, strict.load_original(args.original_reader))
    report = {
        "schema": "cybersand.006b.scheduler-exposure-supplement.v1",
        "status": "supplemental_analysis_not_admission",
        "application": strict.APPLICATION,
        "application_tree": strict.APPLICATION_TREE,
        "observer": strict.OBSERVER,
        "run": strict.RUN,
        "trace_sha256": TRACE_SHA256,
        "strict_reader_sha256": STRICT_SHA256,
        "original_reader_sha256": strict.ORIGINAL_READER_SHA256,
        "supplement_sha256": digest(Path(__file__)),
        "original_strict_readback": qualified,
        "interpretation": [
            "No timer-path or kernel wake attribution is made.",
            "Required pacing cannot be reclaimed.",
            "Sum(actual call duration minus requested duration) is not recoverable time.",
            "Beyond-deadline intervals still include observer work and descheduling.",
            "No candidate performance or physical-work improvement is inferred.",
        ],
        "windows": exposure(observations),
        "owner_probe_exposure": predicate_exposure(qualified),
        "original_acceptance": False,
        "physical_acceptance": False,
    }
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": report["status"], "windows": report["windows"],
                      "owner_probe_exposure": report["owner_probe_exposure"],
                      "output": str(args.output)}))


if __name__ == "__main__":
    main()
