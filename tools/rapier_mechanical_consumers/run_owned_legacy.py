#!/usr/bin/env python3
"""Compare current-source legacy and owned routes with identical pinned runtimes.

The original nineteen-profile production workload, motion thresholds and reader
remain unchanged. This measures its contiguous native/mechanical transaction;
the original sampled observation consumer runs outside that timer. It is not an
inclusive consumer benchmark, the new segmented route, or graphical FPS.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path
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

NAMES = ("current-legacy", "current-owned")
MANIFEST = "tools/rapier_production/workload_matrix.json"
APPARATUS = ("tools/rapier_mechanical_consumers/run_owned_legacy.py",
             "tools/rapier_production/run_owned_comparison.py",
             "tools/rapier_production/inspect_hosted_campaigns.py")


def compare(rows, profiles, repetitions):
    pairs = {}
    for profile in profiles:
        key = "w%d-%s" % (profile["workers"], profile["id"])
        groups = {name: sorted((row for row in rows if row["configuration"] == name
                   and row["profile_key"] == key), key=lambda row: row["attempt"]) for name in NAMES}
        valid = all(len(group) == repetitions and [row["attempt"] for row in group] == list(range(repetitions))
                    and all(row["status"] == "pass" for row in group) for group in groups.values())
        traces = [row.get("trace_sha256") for group in groups.values() for row in group]
        exact = valid and all(traces) and len(set(traces)) == 1
        pair = {"physical_all_pass": valid, "physical_trace_exact": exact,
                "timing_comparable": exact, "configurations": {}}
        if exact:
            for name, group in groups.items():
                pair["configurations"][name] = {
                    "semantic_ticks_s": statistics.median(row["transaction_steps_per_second"] for row in group),
                    "process_seconds": [row["elapsed_seconds"] for row in group],
                    "phase_median_us": {phase: statistics.median(row["timing_us"][phase]["median"] for row in group)
                                        for phase in group[0]["timing_us"]},
                    "latency_us": {phase: {q: [row["timing_us"][phase][q] for row in group]
                                            for q in ("median", "p95", "p99", "max")}
                                   for phase in group[0]["timing_us"]}}
            pair["paired_ratios"] = [groups[NAMES[1]][i]["transaction_steps_per_second"]
                                     / groups[NAMES[0]][i]["transaction_steps_per_second"]
                                     for i in range(repetitions)]
            pair["paired_ratio_median"] = statistics.median(pair["paired_ratios"])
            pair["semantic_throughput_ratio"] = (pair["configurations"][NAMES[1]]["semantic_ticks_s"]
                                                 / pair["configurations"][NAMES[0]]["semantic_ticks_s"])
        pairs[key] = pair
    return pairs


def reader_controls(result, row, stdout, stderr):
    """Synthetic evidence-corruption controls; original physical output stays intact."""
    controls = []
    for name in ("omit_sample", "omit_observation", "wrong_native_workers", "false_throughput", "duplicate_terminal"):
        changed, receipt, out = copy.deepcopy(result), copy.deepcopy(row), stdout
        if name == "omit_sample":
            changed["timings"].pop()
        elif name == "omit_observation":
            changed["observations"].pop()
        elif name == "wrong_native_workers":
            changed["native_workers"] += 1
        elif name == "false_throughput":
            receipt["transaction_steps_per_second"] *= 1.1
        else:
            out += "\n" + next(line for line in out.splitlines() if line.startswith("RAPIER_SYNTHESIS_WORKLOAD "))
        refusal = None
        try:
            inspect.inspect_workload_result(changed, receipt, out, stderr)
        except ValueError as error:
            refusal = str(error)
        admission.require(bool(refusal), "Historical evidence reader missed control: " + name)
        controls.append({"control": name, "detected": True, "refusal": refusal,
                         "scope": "Synthetic reader corruption; not a separate physical process"})
    return controls


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target-root", type=Path, required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--native-build", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--workers", type=int, nargs="+", default=[1, 4])
    parser.add_argument("--repetitions", type=int, choices=range(2, 9), default=4)
    parser.add_argument("--wall-budget", type=float, default=2400)
    args = parser.parse_args()
    root, output, engine = args.target_root.resolve(), args.output.resolve(), args.godot.resolve()
    admission.require(not output.exists(), "Choose a new output directory to preserve original evidence")
    admission.require(bool(admission.SHA1.fullmatch(args.source)), "Exact source commit required")
    admission.require(args.workers and len(set(args.workers)) == len(args.workers)
                      and set(args.workers) <= {1, 2, 4, 6}, "Unregistered native worker selection")
    identity = matrix.tracked_identity(root)
    admission.require(identity["head"] == args.source, "Requested source differs from measured checkout")
    backend = admission.verify_build(root, args.rapier_build, args.expected_build_source, engine)
    native = native_runtime.verify(root, args.native_build, backend["platform"])
    apparatus = matrix.apparatus_identity(ROOT)
    for relative in APPARATUS:
        raw = (ROOT / relative).read_bytes()
        admission.require(raw == admission.blob(ROOT, apparatus["head"], relative), "Uncommitted apparatus: " + relative)
        apparatus["source_sha256"][relative] = admission.sha(raw)
    for relative in (original.FROZEN, MANIFEST):
        admission.require(admission.blob(root, args.source, relative) == (ROOT / relative).read_bytes(),
                          "Frozen workload or registered population changed: " + relative)
    manifest = admission.strict_json(ROOT / MANIFEST)
    profiles = [dict(dict(manifest["defaults"], **case), workers=workers)
                for workers in args.workers for case in manifest["cases"]]
    output.mkdir(parents=True)
    report = {"schema": "cybersand.mechanical-005.owned-legacy-comparison.v1", "complete": False, "ok": False,
              "source": identity, "apparatus": apparatus, "engine_sha256": admission.digest(engine),
              "backend": {key: value for key, value in backend.items() if key != "library"},
              "native": {key: value for key, value in native.items() if key != "library"},
              "profiles": profiles, "repetitions": args.repetitions, "rows": [], "reader_controls": [], "pairs": {},
              "host_before": matrix.host_context(), "host_contention_controlled": False,
              "ordering": "interleaved ABBA", "expected_processes": len(profiles) * 2 * args.repetitions,
              "physical_owner_acceptance": False, "performance_equivalence_claim": False, "disposition": "Draft/HOLD",
              "scope": "Current-source ordinary owner/legacy headless native/mechanical transaction; original sampled observation consumer outside timer; not segmented route or graphical FPS"}
    summary = output / "summary.json"
    workloads = matrix.load_module(ROOT / "tools/rapier_synthesis/run_workloads.py", "current_owned_legacy_workloads")
    deadline = time.monotonic() + args.wall_budget
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-owned-legacy-") as temporary:
            stage = Path(temporary)
            original.stage(root, args.source, stage, backend, native)
            # The source-comparison helper installs a sleeping wrapper. This
            # campaign intentionally executes the exact original historical probe.
            (stage / original.FROZEN).write_bytes((ROOT / original.FROZEN).read_bytes())
            inventory = matrix.project_inventory(stage)
            report["staging"] = inventory
            with (output / "import.log").open("wb") as stream:
                process = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(stage / "godot"),
                                          "--editor", "--quit"], stdout=stream, stderr=subprocess.STDOUT, timeout=120)
            admission.require(process.returncode == 0 and "ERROR:" not in (output / "import.log").read_text(errors="replace"),
                              "Source-matched application import failed")
            for block, name, profile, repeat in matrix.schedule(profiles, NAMES, args.repetitions, "interleaved"):
                remaining = deadline - time.monotonic()
                admission.require(remaining > 1, "Current-source comparison exhausted wall budget")
                directory = output / ("block-%02d-%s" % (block, name)) / ("w%d" % profile["workers"])
                directory.mkdir(parents=True, exist_ok=True)
                row = workloads.run(stage, engine, directory, dict(profile, backend=name.removeprefix("current-")),
                                    repeat, min(120, remaining))
                result = original.inspect_attempt(directory, row)
                if not report["reader_controls"] and row["status"] == "pass":
                    path = directory / ("%s-r%02d" % (profile["id"], repeat))
                    report["reader_controls"] = reader_controls(result, row,
                        (path / "stdout.txt").read_text(errors="replace"), (path / "stderr.txt").read_text(errors="replace"))
                row.update(configuration=name, profile_key="w%d-%s" % (profile["workers"], profile["id"]), block=block)
                report["rows"].append(row)
                matrix.write(summary, report)
                print(name, row["profile_key"], repeat, row["status"], flush=True)
            report["source_drift"] = matrix.project_inventory(stage) != inventory
            report["pairs"] = compare(report["rows"], profiles, args.repetitions)
            report["complete"] = len(report["rows"]) == report["expected_processes"] and not report["source_drift"]
            report["ok"] = (report["complete"] and len(report["reader_controls"]) == 5
                            and all(pair["timing_comparable"] for pair in report["pairs"].values()))
            ratios = {key: pair["semantic_throughput_ratio"] for key, pair in report["pairs"].items() if pair["timing_comparable"]}
            if ratios:
                report["aggregate"] = {"admitted_profiles": len(ratios), "profile_ratio_distribution": inspect.distribution(list(ratios.values())),
                                       "minimum_profile": min(ratios, key=ratios.get), "minimum_ratio": min(ratios.values()),
                                       "profiles_below_0_95": {key: value for key, value in ratios.items() if value < .95}}
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        report["host_after"] = matrix.host_context()
        matrix.write(summary, report)
    print(json.dumps({"ok": report["ok"], "processes": len(report["rows"]), "aggregate": report.get("aggregate"), "error": report.get("error")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
