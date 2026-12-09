#!/usr/bin/env python3
"""Compare an owner-only correction on unchanged original production workloads."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import statistics
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import native_runtime
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix
import run_owned_comparison as original
import application_cases
import qualify_application as application
import run_core_regression as core

MANIFEST = "tools/rapier_production/workload_matrix.json"
CONSUMER_REGRESSION = [("consumer-" + stem, "test_" + stem + ".gd", marker, False) for stem, marker in (
    ("mechanical_member_roster", "MECHANICAL_MEMBER_ROSTER "),
    ("native_mechanical_interval", "NATIVE_MECHANICAL_INTERVAL "),
    ("mechanical_interval_lifecycle", "MECHANICAL_INTERVAL_LIFECYCLE "),
    ("mechanical_vehicle_consumers", "MECHANICAL_VEHICLE_CONSUMERS "),
    ("mechanical_consumer_binding", "MECHANICAL_CONSUMER_BINDING "),
    ("mechanical_consumer_specimens", "MECHANICAL_CONSUMER_SPECIMENS "),
    ("mechanical_finite_actuators", "MECHANICAL_FINITE_ACTUATORS "),
    ("mechanical_consumer_delivery", "MECHANICAL_CONSUMER_DELIVERY "),
    ("mechanical_consumer_segments", "MECHANICAL_CONSUMER_SEGMENTS "))]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target-root", type=Path, required=True)
    parser.add_argument("--reference-source", required=True)
    parser.add_argument("--candidate-source", required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--native-build", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--workers", type=int, nargs="+", default=[1, 4])
    parser.add_argument("--cases", nargs="+")
    parser.add_argument("--repetitions", type=int, choices=range(2, 9), default=4)
    parser.add_argument("--wall-budget", type=float, default=2400)
    parser.add_argument("--regression", action="store_true", help="Replay unchanged focused production fixtures on both sources before timing")
    args = parser.parse_args()
    root, output, engine = args.target_root.resolve(), args.output.resolve(), args.godot.resolve()
    admission.require(not output.exists(), "Choose a fresh output; retain adverse evidence")
    admission.require(args.workers and len(set(args.workers)) == len(args.workers)
                      and set(args.workers) <= {1, 2, 4, 6}, "Unregistered native workers")
    sources = (args.reference_source, args.candidate_source)
    admission.require(all(admission.SHA1.fullmatch(source) for source in sources), "Exact source commits required")
    identity = matrix.tracked_identity(root)
    admission.require(identity["head"] == args.candidate_source, "Candidate checkout differs")
    changed = admission.git(root, "diff", "--name-only", *sources, "--", "godot").splitlines()
    admission.require(changed == [original.OWNER], "Candidate must change only the owner application source")
    backend = admission.verify_build(root, args.rapier_build, args.expected_build_source, engine)
    native = native_runtime.verify(root, args.native_build, backend["platform"])
    for relative, digest in backend["backend_input_sha256"].items():
        admission.require(admission.sha(admission.blob(root, args.reference_source, relative)) == digest,
                          "Reference compiled backend input differs")
    for relative, digest in native["manifest"]["source_inputs"].items():
        admission.require(admission.sha(admission.blob(root, args.reference_source, relative).replace(b"\r\n", b"\n")) == digest,
                          "Reference compiled native input differs")
    admission.require(native_runtime.inputs(root, args.reference_source) == native["manifest"]["build_inputs"],
                      "Reference native build tooling differs")
    apparatus = matrix.apparatus_identity(ROOT)
    for relative in (Path(__file__).relative_to(ROOT).as_posix(), "tools/rapier_production/run_owned_comparison.py",
                     "tools/rapier_production/inspect_hosted_campaigns.py",
                     "tools/rapier_mechanical_consumers/run_core_regression.py",
                     "tools/rapier_production/application_cases.py", "tools/rapier_production/qualify_application.py",
                     "tools/rapier_synthesis/qualify.py"):
        raw = (ROOT / relative).read_bytes()
        admission.require(raw == admission.blob(ROOT, apparatus["head"], relative), "Uncommitted comparison apparatus")
        apparatus["source_sha256"][relative] = admission.sha(raw)
    for source in sources:
        for relative in (original.FROZEN, MANIFEST):
            admission.require(admission.blob(root, source, relative) == (ROOT / relative).read_bytes(),
                              "Original physical oracle or workload population changed")
    manifest = admission.strict_json(ROOT / MANIFEST)
    case_ids = {case["id"] for case in manifest["cases"]}
    admission.require(args.cases is None or len(set(args.cases)) == len(args.cases) and set(args.cases) <= case_ids,
                      "Unknown or repeated original workload selection")
    profiles = [dict(dict(manifest["defaults"], **case), workers=workers)
                for workers in args.workers for case in manifest["cases"] if args.cases is None or case["id"] in args.cases]
    output.mkdir(parents=True)
    regression_plan = [row for row in application.CASES if row[0] in core.LABELS] if args.regression else []
    admission.require(not args.regression or {row[0] for row in regression_plan} == core.LABELS,
                      "Original focused correctness registry changed")
    if args.regression:
        regression_plan += CONSUMER_REGRESSION
    report = {"schema": "cybersand.mechanical-005.owned-source-workloads.v1", "complete": False, "ok": False,
              "sources": {name: {"head": source, "tree": admission.git(root, "rev-parse", source + "^{tree}")}
                          for name, source in zip(original.NAMES, sources)},
              "candidate_identity": identity, "apparatus": apparatus, "source_difference": changed,
              "engine_sha256": admission.digest(engine), "backend": {key: value for key, value in backend.items() if key != "library"},
              "native": {key: value for key, value in native.items() if key != "library"},
              "profiles": profiles, "repetitions": args.repetitions, "rows": [], "pairs": {},
              "regression_plan": regression_plan, "regression_rows": [],
              "original_complete_population": args.cases is None, "expected_processes": len(profiles) * 2 * args.repetitions,
              "ordering": "interleaved ABBA", "host_before": matrix.host_context(), "host_contention_controlled": False,
              "physical_owner_acceptance": False, "performance_equivalence_claim": False, "disposition": "Draft/HOLD",
              "scope": "Owner-only exact-source comparison with the unchanged original native/mechanical transaction timer; sampled observation consumer outside timer"}
    summary = output / "summary.json"
    workloads = matrix.load_module(ROOT / "tools/rapier_synthesis/run_workloads.py", "owner_source_workloads")
    deadline = time.monotonic() + args.wall_budget
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-owner-source-") as temporary:
            stages, inventories = {}, {}
            for name, source in zip(original.NAMES, sources):
                destination = Path(temporary) / name
                destination.mkdir()
                original.stage(root, source, destination, backend, native)
                (destination / original.FROZEN).write_bytes((ROOT / original.FROZEN).read_bytes())
                stages[name], inventories[name] = destination, matrix.project_inventory(destination)
                with (output / (name + "-import.log")).open("wb") as stream:
                    process = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(destination / "godot"),
                                              "--editor", "--quit"], stdout=stream, stderr=subprocess.STDOUT, timeout=120)
                admission.require(process.returncode == 0 and "ERROR:" not in (output / (name + "-import.log")).read_text(errors="replace"),
                                  "Comparison application import failed")
            report["staging"] = inventories
            unrelated = output / "unrelated-working-directory"
            unrelated.mkdir()
            for name in original.NAMES:
                directory = output / ("regression-" + name)
                directory.mkdir()
                base = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(stages[name] / "godot")]
                for label, entry, marker, owned in regression_plan:
                    row = application.qualify.execute(label, base + application_cases.arguments(entry, owned),
                                                      directory, 240, marker, cwd=unrelated)
                    if marker and row["status"] == "pass":
                        terminal = application.qualify.terminal_report((directory / (label + ".log")).read_text(errors="replace"), marker)
                        admission.require(terminal.get("failures", []) == [], "Original correctness predicate failed")
                        row["terminal_report"] = terminal
                    row.update(configuration=name, fixture_sha256=admission.digest(stages[name] / application_cases.source_path(entry)))
                    report["regression_rows"].append(row)
                    matrix.write(summary, report)
                    print("regression", name, label, row["status"], flush=True)
            admission.require(all(row["status"] == "pass" for row in report["regression_rows"]),
                              "Original correctness regression failed before timing")
            for block, name, profile, repeat in matrix.schedule(profiles, original.NAMES, args.repetitions, "interleaved"):
                remaining = deadline - time.monotonic()
                admission.require(remaining > 1, "Owner source comparison exhausted wall budget")
                directory = output / ("block-%02d-%s" % (block, name)) / ("w%d" % profile["workers"])
                directory.mkdir(parents=True, exist_ok=True)
                row = workloads.run(stages[name], engine, directory, dict(profile, backend="owned"), repeat, min(120, remaining))
                original.inspect_attempt(directory, row)
                row.update(configuration=name, profile_key="w%d-%s" % (profile["workers"], profile["id"]), block=block)
                report["rows"].append(row)
                matrix.write(summary, report)
                print(name, row["profile_key"], repeat, row["status"], flush=True)
            report["source_drift"] = {name: matrix.project_inventory(stages[name]) != inventories[name] for name in original.NAMES}
            report["pairs"] = original.compare(report["rows"], profiles, args.repetitions)
            report["complete"] = (len(report["rows"]) == report["expected_processes"]
                and len(report["regression_rows"]) == 2 * len(regression_plan) and not any(report["source_drift"].values()))
            report["ok"] = report["complete"] and all(pair["timing_comparable"] for pair in report["pairs"].values())
            comparable = {key: pair["semantic_throughput_ratio"] for key, pair in report["pairs"].items() if pair["timing_comparable"]}
            if comparable:
                report["aggregate"] = {"median_ratio": statistics.median(comparable.values()),
                    "minimum_profile": min(comparable, key=comparable.get), "minimum_ratio": min(comparable.values()),
                    "profiles_below_0_95": {key: ratio for key, ratio in comparable.items() if ratio < .95}}
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
    finally:
        report["host_after"] = matrix.host_context()
        matrix.write(summary, report)
    print(json.dumps({key: report.get(key) for key in ("ok", "complete", "aggregate", "error")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
