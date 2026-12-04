#!/usr/bin/env python3
"""Measure a bounded command-validation candidate against the production owner.

Both arms execute the same native World, exact selected Rapier runtime, physical
oracle, command schedule and requested observations. Only the isolated session
subclass overrides exact dictionary-key membership. This does not select it for
production or classify hosted headless throughput as graphical performance.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import statistics
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import inspect_hosted_campaigns as inspect
import native_runtime
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import run_observation_cost as observation
import run_owned_comparison as original

NAMES = original.NAMES
HERE = "tools/rapier_mechanical_consumers/"
APPARATUS = [HERE + name for name in (
    "run_command_cost.py", "command_cost_probe.gd", "command_key_session.gd", "test_command_keys.gd")]
APPARATUS += [observation.PROBE, "tools/rapier_production/run_observation_cost.py",
              "tools/rapier_production/run_owned_comparison.py", "tools/rapier_production/native_runtime.py"]
COMMAND_COLUMNS = ["tick", "construction_us", "admission_us", "commands"]


def inspect_commands(result):
    case = result["config"]
    count, warmup, steps = (int(case[key]) for key in ("bodies", "warmup", "steps"))
    admission.require(result.get("command_cost_schema") == "cybersand.mechanical-005.command-cost.v1"
        and result.get("command_cost_columns") == COMMAND_COLUMNS, "Command cost schema changed")
    samples = result.get("command_cost_samples", [])
    admission.require(len(samples) == steps and all(isinstance(row, list) and len(row) == 4
        and all(type(value) is int and value >= 0 for value in row)
        and row[0] == warmup + index + 1 and row[3] == count for index, row in enumerate(samples)),
        "Command schedule lost or duplicated a body demand")
    admission.require(result.get("accepted_command_count") == count * (warmup + steps),
        "Delivered command count differs from registered population")
    admission.require(result.get("free_motion_max_error_pixels", 1) < 0.02,
        "Independent motion oracle failed its original tolerance")
    return {name: inspect.distribution([row[index] for row in samples])
        for index, name in enumerate(COMMAND_COLUMNS) if name.endswith("_us")}


def stage(root, source, destination, backend, native):
    original.stage(root, source, destination, backend, native)
    project = destination / "godot"
    files = {
        observation.PROBE: "qualification/mechanical_command_observation.gd",
        HERE + "command_key_session.gd": "qualification/mechanical_command_key_session.gd",
        HERE + "test_command_keys.gd": "qualification/mechanical_test_command_keys.gd",
    }
    for source_path, target in files.items():
        (project / target).write_bytes((ROOT / source_path).read_bytes())
    (destination / original.FROZEN).write_bytes((ROOT / HERE / "command_cost_probe.gd").read_bytes())
    return matrix.project_inventory(destination)


def compare(rows, profiles, repetitions):
    pairs = observation.compare(rows, profiles, repetitions)
    for profile in profiles:
        key = "w%d-%s" % (profile["workers"], profile["id"])
        pair = pairs[key]
        if not pair["timing_comparable"]:
            continue
        for name in NAMES:
            group = [row for row in rows if row["configuration"] == name and row["profile_key"] == key]
            pair["configurations"][name]["command_cost_median_us"] = {
                phase: statistics.median(row["command_cost"][phase]["median"] for row in group)
                for phase in ("construction_us", "admission_us")}
        reference, candidate = (pair["configurations"][name]["command_cost_median_us"]["admission_us"] for name in NAMES)
        pair["admission_cost_ratio"] = candidate / reference if reference else None
    return pairs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target-root", type=Path, default=ROOT)
    parser.add_argument("--source", required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--native-build", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--workers", type=int, nargs="+", default=[1, 2, 4, 6])
    parser.add_argument("--populations", type=int, nargs="+", default=[1, 4, 16, 32, 64, 128, 256])
    parser.add_argument("--modes", choices=tuple(observation.MODES), nargs="+", default=["sampled", "every_step"])
    parser.add_argument("--repetitions", type=int, choices=range(2, 9), default=4)
    parser.add_argument("--wall-budget", type=float, default=1800)
    args = parser.parse_args()
    root, output, engine = args.target_root.resolve(), args.output.resolve(), args.godot.resolve()
    admission.require(not output.exists(), "Choose a new output directory; retain original evidence")
    admission.require(bool(admission.SHA1.fullmatch(args.source)), "Exact source commit required")
    for values, allowed in ((args.workers, {1, 2, 4, 6}), (args.populations, {1, 4, 16, 32, 64, 128, 256}),
                            (args.modes, set(observation.MODES))):
        admission.require(values and len(set(values)) == len(values) and set(values) <= allowed,
                          "Unregistered or duplicate command-load profile")
    identity = matrix.tracked_identity(root)
    admission.require(identity["head"] == args.source, "Source checkout differs from requested source")
    backend = admission.verify_build(root, args.rapier_build, args.expected_build_source, engine)
    native = native_runtime.verify(root, args.native_build, backend["platform"])
    apparatus = matrix.apparatus_identity(ROOT)
    for relative in APPARATUS:
        raw = (ROOT / relative).read_bytes()
        admission.require(raw == admission.blob(ROOT, apparatus["head"], relative), "Uncommitted command apparatus: " + relative)
        apparatus["source_sha256"][relative] = admission.sha(raw)
    profiles = [{"id": "commands_%d_observe_%s" % (count, mode), "scenario": "free", "bodies": count,
                 "workers": workers, "observe_every": observation.MODES[mode], "observation_mode": mode,
                 "warmup": 60, "steps": 180, "extent": [1024, 512]}
                for workers in args.workers for count in args.populations for mode in args.modes]
    output.mkdir(parents=True)
    summary = output / "summary.json"
    report = {"schema": "cybersand.mechanical-005.command-cost-comparison.v1", "complete": False, "ok": False,
              "source": identity, "apparatus": apparatus, "engine_sha256": admission.digest(engine),
              "backend": {key: value for key, value in backend.items() if key != "library"},
              "native": {key: value for key, value in native.items() if key != "library"},
              "profiles": profiles, "repetitions": args.repetitions, "rows": [], "negative_controls": [], "pairs": {},
              "expected_processes": len(profiles) * 2 * args.repetitions,
              "host_before": matrix.host_context(), "host_contention_controlled": False,
              "ordering": "interleaved ABBA", "performance_equivalence_claim": False, "owner_physical_acceptance": False,
              "scope": "Same source and physical workload; candidate overrides only exact dictionary-key membership. "
                       "Actual native World and selected Rapier, command construction/admission inside transaction, "
                       "observation inside inclusive timing. Headless throughput, not graphical FPS.",
              "empty_population_scope": "Not measured here: no commands are submitted for an empty consumer roster."}
    workloads = matrix.load_module(ROOT / "tools/rapier_synthesis/run_workloads.py", "mechanical_command_workloads")
    deadline = time.monotonic() + args.wall_budget
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-mechanical-command-") as temporary:
            destination = Path(temporary)
            inventory = stage(root, args.source, destination, backend, native)
            with (output / "import.log").open("wb") as stream:
                process = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path",
                    str(destination / "godot"), "--editor", "--quit"], stdout=stream, stderr=subprocess.STDOUT, timeout=120)
            admission.require(process.returncode == 0 and "ERROR:" not in (output / "import.log").read_text(errors="replace"),
                              "Command comparison import failed")
            report["staging"] = inventory
            with (output / "key-semantics.log").open("wb") as stream:
                process = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path",
                    str(destination / "godot"), "--script", "res://qualification/mechanical_test_command_keys.gd"],
                    stdout=stream, stderr=subprocess.STDOUT, timeout=120)
            text = (output / "key-semantics.log").read_text(errors="replace")
            markers = [line.removeprefix("MECHANICAL_COMMAND_KEYS ") for line in text.splitlines()
                       if line.startswith("MECHANICAL_COMMAND_KEYS ")]
            admission.require(process.returncode == 0 and len(markers) == 1 and "ERROR:" not in text,
                              "Dictionary key parity execution failed")
            report["key_semantics"] = json.loads(markers[0])
            admission.require(report["key_semantics"]["ok"] and report["key_semantics"]["checks"] == 158,
                              "Dictionary key parity checks incomplete")
            for name in NAMES:
                variant = "candidate" if name == NAMES[1] else "reference"
                for control in ("omit_last_body", "omit_observe", "exclude_observe_cost", "stale_observe", "timed_delay"):
                    case = dict(profiles[0], id="control_" + control, bodies=16, workers=1,
                        observe_every=1, observation_mode="every_step", warmup=0, steps=12, control=control,
                        backend="owned", key_variant=variant)
                    directory = output / ("controls-" + name)
                    directory.mkdir(exist_ok=True)
                    row = workloads.run(destination, engine, directory, case, 0, 120)
                    result = original.inspect_attempt(directory, row)
                    refusal, observed = "", None
                    try:
                        if control == "omit_last_body":
                            inspect_commands(result)
                        else:
                            observed = observation.inspect_observation_result(result)
                    except ValueError as error:
                        refusal = str(error)
                    if control == "omit_last_body":
                        detected = row["status"] == "fail" and "command_cost_exact_population" in row["fixture_failures"] \
                            and "known_free_motion_with_native_coupling" in row["fixture_failures"] \
                            and refusal == "Command schedule lost or duplicated a body demand"
                    elif control == "omit_observe":
                        detected = row["status"] == "fail" and refusal == "Requested observer calls were omitted or duplicated"
                    elif control == "exclude_observe_cost":
                        detected = row["status"] == "pass" and refusal == "Inclusive transaction excludes consumer cost"
                    elif control == "stale_observe":
                        detected = row["status"] == "fail" and "publication_matches_completed_step" in row["fixture_failures"]
                    else:
                        detected = row["status"] == "pass" and observed is not None \
                            and all(sample[2] >= 1800 for sample in result["observation_cost_samples"])
                    report["negative_controls"].append(dict(row, configuration=name, detected=detected, audit_refusal=refusal))
                    matrix.write(summary, report)
                    admission.require(detected, "Command or observation control was not detected: " + control)
            for block, name, profile, repeat in matrix.schedule(profiles, NAMES, args.repetitions, "interleaved"):
                remaining = deadline - time.monotonic()
                admission.require(remaining > 1, "Command comparison exhausted wall budget")
                directory = output / ("block-%02d-%s" % (block, name)) / ("w%d" % profile["workers"])
                directory.mkdir(parents=True, exist_ok=True)
                case = dict(profile, backend="owned", key_variant="candidate" if name == NAMES[1] else "reference")
                row = workloads.run(destination, engine, directory, case, repeat, min(120, remaining))
                result = original.inspect_attempt(directory, row)
                row.update(configuration=name, profile_key="w%d-%s" % (profile["workers"], profile["id"]), block=block,
                    observation_cost=observation.inspect_observation_result(result), command_cost=inspect_commands(result))
                report["rows"].append(row)
                matrix.write(summary, report)
                print(name, row["profile_key"], row["status"], flush=True)
            report["source_drift"] = matrix.project_inventory(destination) != inventory
            report["pairs"] = compare(report["rows"], profiles, args.repetitions)
            trajectories = {}
            for row in report["rows"]:
                case = row["config"]
                trajectories.setdefault((case["workers"], case["bodies"]), set()).add(row.get("trace_sha256"))
            report["observer_and_candidate_preserve_trajectory"] = all(len(values) == 1 and None not in values
                                                                         for values in trajectories.values())
            report["complete"] = len(report["rows"]) == report["expected_processes"] and not report["source_drift"]
            report["ok"] = report["complete"] and report["observer_and_candidate_preserve_trajectory"] \
                and all(pair["timing_comparable"] for pair in report["pairs"].values())
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        report["host_after"] = matrix.host_context()
        matrix.write(summary, report)
    print(json.dumps({"ok": report["ok"], "processes": len(report["rows"]), "error": report.get("error")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
