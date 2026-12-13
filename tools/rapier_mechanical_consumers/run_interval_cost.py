#!/usr/bin/env python3
"""Qualify actual native/mechanical interval numerics and population costs.

The staged application and both runtime input maps must match exact commits.
Original process receipts, timing samples, physical traces and failed controls
are retained. This runner never publishes a runtime or grants owner acceptance.
"""
from __future__ import annotations
import argparse
import json
import math
import os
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
import run_owned_comparison as original
import runtime_identity
import process_memory_probe
import windows_engine_memory

PROBE = "tools/rapier_mechanical_consumers/interval_cost_probe.gd"
MARKER = "MECHANICAL_INTERVAL_COST "
COLUMNS = ["interval", "command_us", "begin_us", "prepare_us", "advance_us", "complete_us",
           "observe_us", "coordination_us", "inclusive_us", "solver_us", "publication_us", "bodies", "active_bodies"]
SEGMENT_COLUMNS = ["interval", "segment", "prepare_us", "advance_us", "solver_us", "publication_us"]
DIAGNOSTICS = re.compile(r"^\s*(SCRIPT ERROR:|ERROR:|FATAL:|WARNING:)", re.M)


def execute(engine, destination, directory, case, repeat, memory_target=None):
    directory.mkdir(parents=True)
    config = dict(case, output=str(directory / "result.json"))
    matrix.write(directory / "config.json", config)
    command = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(destination / "godot"),
               "--script", "res://qualification/mechanical_interval_cost.gd", "--", "--config=" + str(directory / "config.json")]
    row = {"config": config, "attempt": repeat, "command": command, "status": "running", "memory": {},
           "memory_scope": process_memory_probe.scope()}
    matrix.write(directory / "attempt.json", row)
    started = time.monotonic()
    with (directory / "stdout.txt").open("wb") as out, (directory / "stderr.txt").open("wb") as err:
        process = subprocess.Popen(command, cwd=directory, stdout=out, stderr=err)
        sampler = windows_engine_memory.EngineSampler(process.pid, memory_target,
            directory / "result.json.process-target.json") if os.name == "nt" else None
        try:
            while process.poll() is None:
                sample = sampler.sample() if sampler is not None else process_memory_probe.sample(process.pid)
                for key, value in sample.items():
                    row["memory"][key] = max(value, row["memory"].get(key, 0))
                if time.monotonic() - started > 180:
                    row["timed_out"] = True
                    process.kill()
                    break
                time.sleep(0.02)
            row["returncode"] = process.wait(timeout=20)
        finally:
            if sampler is not None:
                row["memory_subject"] = dict(sampler.proof)
                sampler.close()
    row["elapsed_seconds"] = time.monotonic() - started
    row["memory_available"] = bool(row["memory"])
    if not row["memory_available"]:
        row["memory_unavailable_reason"] = row.get("memory_subject", {}).get("unavailable_reason", "No successful process-memory sample; platform/API/access unavailable or process already exited")
    row["natural_completion"] = row["returncode"] in (0, 1) and not row.get("timed_out", False)
    stdout = (directory / "stdout.txt").read_text(errors="replace")
    stderr = (directory / "stderr.txt").read_text(errors="replace")
    row["diagnostics"] = DIAGNOSTICS.findall(stdout + "\n" + stderr)
    row["stdout_sha256"] = admission.digest(directory / "stdout.txt")
    row["stderr_sha256"] = admission.digest(directory / "stderr.txt")
    result = admission.strict_json(directory / "result.json")
    row["result_sha256"] = admission.digest(directory / "result.json")
    markers = [line[len(MARKER):] for line in stdout.splitlines() if line.startswith(MARKER)]
    admission.require(row["natural_completion"] and not row["diagnostics"] and len(markers) == 1,
                      "Interval process did not complete cleanly")
    terminal = json.loads(markers[0])
    admission.require(result["config"] == config and terminal == {key: result[key] for key in
        ("ok", "checks", "failures", "completed_intervals", "completed_segments", "native_ticks")},
        "Interval terminal and original result disagree")
    row["fixture_failures"] = result["failures"]
    row["status"] = "pass" if result["ok"] and row["returncode"] == 0 else "fail"
    matrix.write(directory / "attempt.json", row)
    return row, result


def inspect_result(result):
    case = dict(result["config"])
    # Godot's JSON reader round-trips exact input integers as floating values.
    # Preserve integer semantics while refusing fractions, booleans and NaNs.
    for key in ("warmup", "steps", "segments", "bodies", "workers"):
        value = case.get(key)
        admission.require(type(value) in (int, float) and math.isfinite(value) and value >= 0
                          and int(value) == value, "Nonintegral or malformed interval configuration")
        case[key] = int(value)
    intervals = case["warmup"] + case["steps"]
    segments = intervals * case["segments"]
    admission.require(result["schema"] == "cybersand.mechanical-005.interval-cost.v1"
        and result["timing_columns"] == COLUMNS and result["segment_columns"] == SEGMENT_COLUMNS, "Interval timing schema changed")
    admission.require(result["completed_intervals"] == result["native_ticks"] == intervals
        and result["completed_segments"] == result["manual_steps"] == segments, "Native or mechanical elapsed work incomplete")
    admission.require(result["actual_native_operations"] == intervals * (case["segments"] + 1),
                      "Actual native occupancy and semantic operations incomplete")
    expected_commands = 0 if case["phase"] == "sleeping" else case["bodies"] * (1 if case["drive"] == "velocity" else intervals)
    admission.require(result["accepted_commands"] == expected_commands, "Registered consumer commands not delivered exactly")
    rows, cold, segment_rows = result["timings"], result["cold_timings"], result["segment_timings"]
    admission.require(len(rows) == case["steps"] and len(cold) == case["warmup"]
        and len(segment_rows) == case["steps"] * case["segments"], "Interval or segment samples incomplete")
    for index, row in enumerate(cold + rows):
        admission.require(isinstance(row, list) and len(row) == len(COLUMNS)
            and all(type(value) in (int, float) and math.isfinite(value) and value >= 0 for value in row), "Nonfinite or malformed interval cost")
        admission.require(row[0] == index + 1 and row[11] == case["bodies"], "Measured population or interval order changed")
        admission.require(sum(row[1:8]) == row[8], "Inclusive timing excludes a registered interval phase")
    expected_order = [(index + 1, segment) for index in range(case["warmup"], intervals) for segment in range(case["segments"])]
    admission.require([tuple(row[:2]) for row in segment_rows] == expected_order
        and all(len(row) == len(SEGMENT_COLUMNS) and all(type(value) in (int, float) and math.isfinite(value) and value >= 0 for value in row)
                for row in segment_rows), "Mechanical segment timing order or values changed")
    admission.require(result["max_motion_error_pixels"] < 0.02 and result["max_wrench_error"] < 0.00002,
                      "Independent motion or authored mass/COM/inertia oracle failed")
    total = sum(row[8] for row in rows)
    admission.require(total > 0, "Measured interval duration must be positive")
    return {"semantic_intervals_s": len(rows) * 1e6 / total,
            "mechanical_segments_s": len(segment_rows) * 1e6 / total,
            "latency_us": {name: inspect.distribution([row[index] for row in rows])
                           for index, name in enumerate(COLUMNS) if name.endswith("_us")},
            "cold_latency_us": inspect.distribution([row[8] for row in cold]) if cold else None,
            "segment_latency_us": inspect.distribution([row[3] for row in segment_rows]),
            "active_population": inspect.distribution([row[12] for row in rows]),
            "trace_sha256": result["trace_sha256"], "native_hash": result["final_native_hash"],
            "checks": result["checks"], "actual_native_operations": result["actual_native_operations"],
            "godot_static_memory_bytes": result["godot_static_memory_bytes"],
            "godot_static_memory_peak_bytes": result["godot_static_memory_peak_bytes"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    native_choice = parser.add_mutually_exclusive_group(required=True)
    native_choice.add_argument("--native-build", type=Path, help="Pinned production native-candidate manifest")
    native_choice.add_argument("--native-reconnaissance", type=Path,
        help="Source-exact local compiler-drift diagnostics; never grants production qualification")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--workers", type=int, nargs="+", default=[1, 4])
    parser.add_argument("--populations", type=int, nargs="+", default=[0, 1, 4, 16, 32, 64, 128, 256])
    parser.add_argument("--segments", type=int, nargs="+", default=[1, 4])
    parser.add_argument("--phases", choices=("active", "sleeping"), nargs="+", default=["active", "sleeping"])
    parser.add_argument("--native-load", choices=("empty", "water"), default="water")
    parser.add_argument("--warmup", type=int, choices=(0, 6, 30, 60), default=30)
    parser.add_argument("--steps", type=int, choices=(1, 12, 24, 60, 180), default=60)
    parser.add_argument("--repetitions", type=int, choices=range(2, 9), default=2)
    parser.add_argument("--wall-budget", type=float, default=3600)
    args = parser.parse_args()
    output, engine = args.output.resolve(), args.godot.resolve()
    admission.require(not output.exists(), "Choose a new output directory to retain adverse evidence")
    for values, allowed in ((args.workers, {1, 2, 4, 6}), (args.populations, {0, 1, 4, 16, 32, 64, 128, 256}),
                            (args.segments, {1, 2, 4, 8, 16}), (args.phases, {"active", "sleeping"})):
        admission.require(values and len(set(values)) == len(values) and set(values) <= allowed, "Unregistered or duplicate profile")
    source = matrix.tracked_identity(ROOT)
    admission.require(source["head"] == args.source and bool(admission.SHA1.fullmatch(args.source)), "Exact committed application source required")
    backend = admission.verify_build(ROOT, args.rapier_build.resolve(), args.expected_build_source, engine)
    native = runtime_identity.verify(ROOT, args.native_build, args.native_reconnaissance, backend["platform"])
    apparatus = matrix.apparatus_identity(ROOT)
    for relative in (PROBE, Path(__file__).relative_to(ROOT).as_posix(), "tools/rapier_production/run_owned_comparison.py",
                     "tools/rapier_mechanical_consumers/runtime_identity.py",
                     "tools/rapier_mechanical_consumers/process_memory_probe.py",
                     "tools/rapier_mechanical_consumers/windows_engine_memory.py",
                     "third_party/workbench-godot.lock.json"):
        raw = (ROOT / relative).read_bytes()
        admission.require(raw == admission.blob(ROOT, args.source, relative), "Uncommitted interval apparatus")
        apparatus["source_sha256"][relative] = admission.sha(raw)
    memory_target = windows_engine_memory.official_target(engine, ROOT / "third_party/workbench-godot.lock.json") if os.name == "nt" else None
    profiles = [{"id": "%s_%d_segments_%d_workers_%d" % (phase, count, segments, workers), "bodies": count,
                 "segments": segments, "workers": workers, "phase": phase, "drive": "velocity", "native_load": args.native_load,
                 "warmup": args.warmup, "steps": args.steps}
                for workers in args.workers for count in args.populations for segments in args.segments for phase in args.phases]
    output.mkdir(parents=True)
    report = {"schema": "cybersand.mechanical-005.interval-population.v1", "source": source, "apparatus": apparatus,
              "engine_sha256": admission.digest(engine), "backend": {key: value for key, value in backend.items() if key != "library"},
              "native": {key: value for key, value in native.items() if key != "library"},
              "profiles": profiles, "repetitions": args.repetitions, "rows": [], "numerical_rows": [], "controls": [],
              "complete": False, "ok": False, "production_qualification_ok": False,
              "native_runtime_admission": native["runtime_admission"], "expected_processes": len(profiles) * args.repetitions,
              "host_before": matrix.host_context(), "host_contention_controlled": False,
              "scope": "Sole-owner actual-native intervals with native empty occupancy and independent Water activity; "
                       "not fragment/fluid-contact admission, not graphical FPS, not a legacy-equivalence comparison",
              "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    summary = output / "summary.json"
    deadline = time.monotonic() + args.wall_budget
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-native-interval-") as temporary:
            destination = Path(temporary)
            original.stage(ROOT, args.source, destination, backend, native)
            (destination / "godot/qualification/mechanical_interval_cost.gd").write_bytes((ROOT / PROBE).read_bytes())
            inventory = matrix.project_inventory(destination)
            report["staging"] = inventory
            with (output / "import.log").open("wb") as stream:
                imported = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(destination / "godot"),
                    "--editor", "--quit"], stdout=stream, stderr=subprocess.STDOUT, timeout=180)
            admission.require(imported.returncode == 0 and not DIAGNOSTICS.search((output / "import.log").read_text(errors="replace")),
                              "Actual interval project import failed")
            for control in ("drop_velocity", "skip_final_segment", "exclude_complete_cost", "timed_native_delay"):
                case = dict(profiles[0], id="control_" + control, bodies=1, segments=4, workers=1,
                            phase="active", warmup=0, steps=12, control=control)
                row, result = execute(engine, destination, output / case["id"], case, 0, memory_target)
                refusal, costs = "", None
                try:
                    costs = inspect_result(result)
                except ValueError as error:
                    refusal = str(error)
                if control == "drop_velocity":
                    detected = row["status"] == "fail" and result["max_motion_error_pixels"] > 1 \
                        and refusal == "Registered consumer commands not delivered exactly"
                elif control == "skip_final_segment":
                    detected = row["status"] == "fail" and result["completed_segments"] == 3 and result["native_ticks"] == 0 \
                        and refusal == "Native or mechanical elapsed work incomplete"
                elif control == "exclude_complete_cost":
                    detected = row["status"] == "pass" and refusal == "Inclusive timing excludes a registered interval phase"
                else:
                    detected = row["status"] == "pass" and costs is not None and all(value[5] >= 1800 for value in result["timings"])
                report["controls"].append(dict(row, detected=detected, audit_refusal=refusal))
                matrix.write(summary, report)
                admission.require(detected, "Interval control was not independently detected: " + control)
            # Authored asymmetric COM is preserved. Recompute every actual
            # segment's wrench integral; do not equate API acceptance with effect.
            for drive in ("force", "force_at", "torque"):
                for segments in (1, 2, 4, 8, 16):
                    case = dict(profiles[0], id="numerical_%s_%d" % (drive, segments), bodies=1, workers=1,
                                segments=segments, drive=drive, phase="active", warmup=0, steps=12)
                    row, result = execute(engine, destination, output / case["id"], case, 0, memory_target)
                    row["measurements"] = inspect_result(result)
                    report["numerical_rows"].append(row)
                    matrix.write(summary, report)
                    admission.require(row["status"] == "pass", "Segmented mass/COM/inertia response failed")
            for repeat in range(args.repetitions):
                for profile in profiles if repeat % 2 == 0 else reversed(profiles):
                    admission.require(time.monotonic() < deadline, "Interval population campaign exhausted its wall budget")
                    directory = output / ("attempt-%02d" % repeat) / profile["id"]
                    row, result = execute(engine, destination, directory, profile, repeat, memory_target)
                    row["measurements"] = inspect_result(result)
                    report["rows"].append(row)
                    matrix.write(summary, report)
                    print(profile["id"], repeat, row["status"], flush=True)
            report["source_drift"] = matrix.project_inventory(destination) != inventory
            repeats = {}
            for profile in profiles:
                group = [row for row in report["rows"] if row["config"]["id"] == profile["id"]]
                repeats[profile["id"]] = {"complete": len(group) == args.repetitions,
                    "all_physical_pass": all(row["status"] == "pass" for row in group),
                    "physical_trace_exact": len({row["measurements"]["trace_sha256"] for row in group}) == 1,
                    "native_trace_exact": len({row["measurements"]["native_hash"] for row in group}) == 1,
                    "semantic_intervals_s_median": statistics.median(row["measurements"]["semantic_intervals_s"] for row in group),
                    "mechanical_segments_s_median": statistics.median(row["measurements"]["mechanical_segments_s"] for row in group)}
            report["repeats"] = repeats
            report["complete"] = len(report["rows"]) == report["expected_processes"] and len(report["numerical_rows"]) == 15 \
                and len(report["controls"]) == 4 and not report["source_drift"]
            report["ok"] = report["complete"] and all(all(row[key] for key in
                ("complete", "all_physical_pass", "physical_trace_exact", "native_trace_exact")) for row in repeats.values())
            report["production_qualification_ok"] = report["ok"] and native["production_toolchain_qualified"]
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        report["host_after"] = matrix.host_context()
        matrix.write(summary, report)
    print(json.dumps({"ok": report["ok"], "complete": report["complete"],
                     "production_qualification_ok": report["production_qualification_ok"],
                     "processes": len(report["rows"]), "error": report.get("error")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
