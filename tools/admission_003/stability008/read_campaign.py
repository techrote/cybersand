#!/usr/bin/env python3
"""Independently validate 008 campaign evidence, including retained failures.

A diagnostic control may qualify error handling while the benchmark campaign
remains failed. This reader never converts that campaign into a gameplay PASS.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re


ACTIVE = {"water", "sandwater", "ocean", "botanical", "mechanical",
          "gameplay-water", "gameplay-mixed", "capacity-control"}
FAULT_KEYS = ("failed_tick_index", "tick_failure_count", "last_tick_error")


def read(path: Path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def validate(root: Path, package: dict | None = None,
             expected_native_failures: set[str] | None = None,
             expected_application_failures: set[str] | None = None) -> dict:
    errors: list[str] = []
    expected_native_failures = expected_native_failures or set()
    expected_application_failures = expected_application_failures or set()
    evidence: dict[str, str] = {}

    def require(condition, message):
        if not condition:
            errors.append(message)

    def load(path):
        evidence[str(path.relative_to(root))] = hashlib.sha256(path.read_bytes()).hexdigest()
        return read(path)

    host, campaign = load(root / "host.json"), load(root / "campaign.json")
    require(campaign.get("schema") == "cybersand008.campaign.v1", "campaign schema")
    require(campaign.get("complete") is True, "campaign is not complete")
    require(host.get("physical_acceptance") is False, "host falsely claims physical acceptance")
    rows = campaign.get("cases", [])
    fixtures = host.get("fixtures", [])
    if isinstance(fixtures, str):
        fixtures = [fixtures]
    repetitions = host.get("repetitions", 0)
    require(type(repetitions) is int and repetitions > 0, "invalid repetitions")
    require(bool(fixtures), "no fixtures declared")
    expected = [(repeat, fixture) for repeat in range(1, repetitions + 1) for fixture in fixtures]
    actual = [(row.get("repetition"), row.get("fixture")) for row in rows]
    require(actual == expected, "fixture population or order differs from declared campaign")
    require(len(set(actual)) == len(actual), "duplicate fixture/repetition")
    require(campaign.get("failed") is any(row.get("outcome") != "PASS" for row in rows),
            "aggregate failure flag disagrees with case results")
    if package:
        require(host.get("source") == package.get("source_commit"), "host/package source mismatch")
        require(host.get("tree") == package.get("source_tree"), "host/package tree mismatch")
        require(host.get("native", {}).get("sha256") == package.get("runtime", {}).get("native", {}).get("sha256"),
                "host/package native mismatch")
    outcomes = []
    process_ids: set[int] = set()
    for row in rows:
        name = row.get("fixture", "")
        repeat = row.get("repetition", 0)
        if not re.fullmatch(r"[a-z][a-z0-9-]*", name) or type(repeat) is not int:
            errors.append("unsafe/invalid fixture identity")
            continue
        label = f"{repeat:02d}-{name}"
        folder = root / label
        before = len(errors)

        def check(condition, message):
            require(condition, f"{label}: {message}")

        try:
            summary = load(folder / "summary.json")
            check(summary == row, "summary differs from aggregate row")
            process = load(folder / "process.json")
            check(type(process.get("exit_code")) is int, "process exit code is missing")
            check(process.get("exit_code") == row.get("process_exit_code"), "process exit status differs")
            check(process.get("timed_out") is row.get("timed_out"), "process timeout status differs")
            process_id = process.get("process_id")
            check(type(process_id) is int and process_id > 0, "process identity missing")
            # A reused PID is possible after a long campaign. No continuity claim
            # is inferred from this set; per-fixture arguments/start times remain.
            if isinstance(process_id, int):
                process_ids.add(process_id)
            for stream in ("stdout.log", "stderr.log"):
                check((folder / stream).is_file(), f"missing {stream}")
            check(row.get("source") == host.get("source"), "application source differs")
            check(row.get("native_sha256") == host.get("native", {}).get("sha256"), "native binary differs")
            check(row.get("requested_workers") == host.get("requested_workers"), "worker request differs")
            check(row.get("requested_gas_capacity") in (1024, 2048), "unsupported requested capacity")
            check(row.get("physical_acceptance") is False, "case falsely claims physical acceptance")
            observation = load(folder / "gameplay.json")
            check(observation.get("source") == row.get("source"), "actual application source differs")
            check(observation.get("native_sha256") == row.get("native_sha256"), "actual native binary differs")
            check(observation.get("workers") == row.get("requested_workers"), "actual requested workers differ")
            check(observation.get("applied_gas_capacity") == row.get("applied_gas_capacity"),
                  "actual gas capacity differs from summary")
            check(observation.get("applied_solver") == row.get("applied_solver"), "actual solver differs")
            check(observation.get("driver") == row.get("renderer") and observation.get("adapter") == row.get("adapter"),
                  "actual renderer differs")
            frames = observation.get("frames", [])
            check(len(frames) == row.get("frames"), "completed frame population differs")
            for index, frame in enumerate(frames):
                interval = frame.get("interval_usec")
                check(type(interval) is int and interval > 0, f"frame {index} has invalid interval")
                if index:
                    prior = frames[index - 1]
                    check(frame.get("timestamp_usec", 0) - prior.get("timestamp_usec", 0) == interval,
                          f"frame {index} has inconsistent timing")
                    check(frame.get("drawn_frame", 0) - prior.get("drawn_frame", 0) == 1,
                          f"frame {index} omits a completed draw")
                    check(frame.get("native_tick", -1) >= prior.get("native_tick", -1),
                          f"frame {index} regresses native tick")
            initial, final = observation.get("initial", {}), observation.get("final", {})
            ticks = final.get("tick", 0) - initial.get("tick", 0)
            check(ticks == row.get("native_ticks"), "native tick progression differs")
            fault = None
            if (folder / "native-fault.json").exists():
                fault = load(folder / "native-fault.json")
                for key in FAULT_KEYS:
                    check(key in fault and fault[key] == row.get(key), f"authoritative failure field {key} missing/different")
                check(type(fault.get("failed_tick_index")) is int and fault["failed_tick_index"] > 0,
                      "attempted native failure tick missing")
                check(type(fault.get("tick_failure_count")) is int and fault["tick_failure_count"] > 0,
                      "native failure count missing")
                check(isinstance(fault.get("last_tick_error"), str) and bool(fault["last_tick_error"]),
                      "underlying native error missing")
                check(row.get("outcome") == "FAIL" and row.get("failure_class") == "native_tick_failure",
                      "native failure was hidden/reclassified")
            elif row.get("failure_class") == "native_tick_failure":
                check(False, "authoritative native-fault.json missing")
            if row.get("outcome") == "PASS":
                check(name not in expected_native_failures | expected_application_failures,
                      "expected adverse control did not fail")
                check(process.get("exit_code") == 0 and process.get("timed_out") is False,
                      "PASS has unsuccessful process termination")
                check(observation.get("ok") is True and observation.get("failures") == [],
                      "PASS hides application failure")
                check(observation.get("observation_complete") is True and row.get("observation_complete") is True,
                      "PASS hides partial observation")
                check(not observation.get("unsupported"), "PASS is an unsupported fixture")
                check(len(frames) >= 2, "PASS has insufficient completed frames")
                check(bool(row.get("adapter")) and row.get("renderer") not in (None, "", "headless"),
                      "PASS has no graphical renderer")
                check(observation.get("effective_workers") == row.get("requested_workers") == row.get("effective_workers"),
                      "effective worker request was not applied")
                check(row.get("requested_gas_capacity") == row.get("applied_gas_capacity"),
                      "capacity request was not applied")
                check(initial.get("generation") == final.get("generation") and not final.get("worker_failed"),
                      "invalid native lifetime")
                check(observation.get("rectangle_cap") == 32768, "rectangle capacity contract changed")
                check(observation.get("native_observation_window_usec", 0) >= host.get("duration_seconds", 0) * 1_000_000,
                      "PASS duration is shorter than requested")
                if name in ACTIVE:
                    check(ticks >= max(1, host.get("minimum_ticks", 0)), "PASS lacks required native ticks")
            else:
                check(row.get("outcome") == "FAIL", "unknown outcome")
                check(bool(row.get("failure_class")), "failure has no classification")
                if name in expected_native_failures:
                    check(fault is not None, "expected native failure lacks authoritative snapshot")
                    if fault:
                        check("pressure gas compartment capacity exhausted" in fault.get("last_tick_error", ""),
                              "capacity control failed for another reason")
                    check(row.get("requested_gas_capacity") == row.get("applied_gas_capacity") == 1024,
                          "capacity control did not actually apply C1024")
                    check(not process.get("timed_out"), "failure control required forced termination")
                elif name in expected_application_failures:
                    check(row.get("failure_class") == "application_failure", "application control failed for another reason")
                    check(process.get("exit_code") != 0 and not process.get("timed_out"),
                          "application control did not fail naturally")
                else:
                    check(False, "required fixture failed")
        except (OSError, ValueError, TypeError, KeyError) as error:
            errors.append(f"{label}: unreadable evidence: {error}")
        outcomes.append({"fixture": name, "repetition": repeat, "reported_outcome": row.get("outcome"),
                         "evidence_valid": len(errors) == before})
    for name in expected_native_failures | expected_application_failures:
        require(name in fixtures, f"expected adverse control {name} absent")
    return {"schema": "cybersand008.independent-reader.v1", "evidence_qualified": not errors,
            "campaign_pass": campaign.get("complete") is True and campaign.get("failed") is False and not errors,
            "diagnostic_control_scope": sorted(expected_native_failures | expected_application_failures),
            "source": host.get("source"), "native_sha256": host.get("native", {}).get("sha256"),
            "cases": outcomes, "errors": errors, "evidence_sha256": evidence,
            "physical_acceptance": False,
            "scope": "Exact delivered evidence validation; expected failure qualifies diagnostics only, not gameplay."}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campaign", type=Path)
    parser.add_argument("--package", type=Path)
    parser.add_argument("--expect-native-failure", action="append", default=[])
    parser.add_argument("--expect-application-failure", action="append", default=[])
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        result = validate(args.campaign, read(args.package) if args.package else None,
                          set(args.expect_native_failure), set(args.expect_application_failure))
    except (OSError, ValueError, TypeError, KeyError) as error:
        result = {"schema": "cybersand008.independent-reader.v1", "evidence_qualified": False,
                  "campaign_pass": False, "errors": [str(error)], "physical_acceptance": False}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: result[key] for key in ("evidence_qualified", "campaign_pass", "errors")}))
    return 0 if result["evidence_qualified"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
