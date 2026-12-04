#!/usr/bin/env python3
"""Separate four/six-worker observations; frozen S admission remains unchanged.

The original 600-native-second result stays unchanged. This source-bound ABBA
executes the actual unchanged predecessor for all 32,768 updates, without
substituting a timeout duration for a completed runtime.
"""
from __future__ import annotations

import argparse
import json
import hashlib
import re
import subprocess
from pathlib import Path
import shutil

import compare
import extended_window
import recovery_protocols
import timing

APPARATUS = Path("native/bench/megaflora_extended_controls_46.cpp")
CASE = "botanical-forest-8192x1024"
CONTROL = recovery_protocols.CONTROL
SOURCE = "382be4d1f4459edb1d66ae48d7010be0e64c6ec6"
PRIORS = ("4c0d9ef37e4f3581e23f52cfd9abf458a3ad31aa", "3e9a3928802c29be9bbebff4b7866762908ffebb")
ORIGINAL_ADAPTER = Path("native/bench/megaflora_extended_controls.cpp")
MEASUREMENT_INPUTS = tuple(Path("tools/megaflora_performance") / name for name in (
    "compare.py", "timing.py", "atlas.py", "review.py", "delivery_contract.py",
    "extended_controls.py", "extended_controls_review.py", "extended_window.py",
    "recovery_protocols.py", "recovery_protocols_review.py", "maturity_witness.py", "science_review.py"))


def execution_paths():
    return [APPARATUS, ORIGINAL_ADAPTER, recovery_protocols.ORIGINAL, *MEASUREMENT_INPUTS,
            Path("tools/megaflora_performance/extended_controls_46.py"),
            Path("tools/megaflora_performance/extended_controls_46_review.py")]


def adapter_from_original(raw):
    replacements = (
        (b"// Separately registered closure-004 observation of the unchanged predecessor.",
         b"// Separately registered high-worker observation; frozen S admission is unchanged."),
        (b"o.workers==1||o.workers==2", b"o.workers==4||o.workers==6"),
        (b"extended control workers must be censored one/two population",
         b"extended control workers must be registered four/six population"),
        (b"extended-control.v1", b"extended-control-46.v1"),
        (b'owner_adjudication_required\\\":true', b'owner_adjudication_required\\\":false'),
    )
    for before, after in replacements:
        recovery_protocols.require(raw.count(before) == 1, "original adapter boundary differs")
        raw = raw.replace(before, after)
    return raw


def frozen_equivalence(repository):
    """Bind all Q/R/S measurements without relabelling any prior observation."""
    git = lambda *args: subprocess.check_output(["git", "-C", str(repository), *map(str, args)])
    sha = lambda raw: hashlib.sha256(raw).hexdigest()
    sources = (*PRIORS, SOURCE)
    trees = {source: git("rev-parse", source + ":native").decode().strip() for source in sources}
    recovery_protocols.require(len(set(trees.values())) == 1, "Q/R/S complete native trees differ")
    inputs = {}
    for path in MEASUREMENT_INPUTS:
        raw = [git("show", source + ":" + path.as_posix()) for source in sources]
        recovery_protocols.require(raw[0] == raw[1] == raw[2] == (repository / path).read_bytes(),
                                   "fixed measurement input differs: " + path.as_posix())
        inputs[path.as_posix()] = sha(raw[0])
    workflow = ".github/workflows/material-performance-closure-004.yml"
    environments, jobs = [], {}
    for source in sources:
        raw = git("show", source + ":" + workflow)
        env = re.findall(rb"^env:\n.*?(?=^[^ \n]|\Z)", raw, re.M | re.S)
        recovery_protocols.require(len(env) == 1, "shared environment absent or ambiguous")
        environments.append(env[0])
        for key in ("matched-timing", "extended-controls"):
            found = re.findall(rb"^  " + key.encode() + rb":\n.*?(?=^  [A-Za-z0-9_-]+:\n|\Z)", raw, re.M | re.S)
            recovery_protocols.require(len(found) == 1, "original execution job absent or ambiguous")
            jobs.setdefault(key, []).append(found[0])
    recovery_protocols.require(environments[0] == environments[1] == environments[2]
        and all(values[0] == values[1] == values[2] for values in jobs.values()), "Q/R/S job or environment differs")
    old = git("show", SOURCE + ":" + ORIGINAL_ADAPTER.as_posix())
    recovery_protocols.require((repository / ORIGINAL_ADAPTER).read_bytes() == old
        and (repository / APPARATUS).read_bytes() == adapter_from_original(old), "adapter changes more than registered workers/metadata")
    return dict(status="passed", frozen_candidate=SOURCE, prior_sources=list(PRIORS), native_trees=trees,
        measurement_inputs_sha256=inputs, execution_jobs_sha256={key: sha(v[0]) for key,v in jobs.items()},
        shared_environment_sha256=sha(environments[0]), original_adapter_sha256=sha(old),
        supplemental_adapter_sha256=sha(adapter_from_original(old)),
        scope="Native core, original workload/timer and Q/R/S measurement inputs are exact; the separate adapter only admits workers4/6 and labels this authorized observation. Prior observations retain their actual sources and hosts.")


def disposition(complete, feasible, observed_candidate_budget_failure=False):
    if observed_candidate_budget_failure:
        return "FAIL-CANDIDATE-600-SECOND-FEASIBILITY"
    if not complete:
        return "INCOMPLETE-SUPPLEMENT-ORIGINAL-CENSORING-RETAINED"
    return "PASS-SUPPLEMENT-ORIGINAL-CENSORING-RETAINED" if feasible else "FAIL-CANDIDATE-600-SECOND-FEASIBILITY"


def registration(workers, blocks):
    recovery_protocols.require(type(blocks) is int and blocks == 1 and isinstance(workers, list)
        and all(type(worker) is int for worker in workers) and workers in ([4], [6], [4, 6]),
        "one complete ordered four/six-worker ABBA population required")
    return {"schema": "cybersand.material-closure-004.extended-controls-46-registration.v1",
            "case": CASE, "width": 8192, "height": 1024, "ticks": 32768, "workers": workers,
            "blocks": blocks, "first_order": ["control", "candidate", "candidate", "control"],
            "alternate_blocks": True, "original_native_budget_seconds": 600,
            "supplementary_native_budget_seconds": 3600, "wall_watchdog_seconds": 4200,
            "candidate_feasibility_native_seconds": 600, "native_timer_changed": False,
            "original_requirement_changed": False, "owner_adjudication_required": False,
            "candidate_source": SOURCE, "source_matched_native_required": True,
            "frozen_original_controller_changed": False,
            "authorization": "Separately registered extended unchanged predecessor observation; original censoring retained"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--apparatus-ref", default="HEAD")
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--compiler", default="g++-13")
    parser.add_argument("--workers", type=int, nargs="+", choices=(4, 6), default=[4, 6])
    parser.add_argument("--blocks", type=int, choices=(1,), default=1)
    args = parser.parse_args()
    require = recovery_protocols.require
    output = args.output.resolve()
    require(not output.exists(), "extended output must be new")
    require(args.workers in ([4], [6], [4, 6]), "workers must be unique and ordered")
    candidate = compare.git("rev-parse", args.candidate_ref + "^{commit}")
    require(candidate == SOURCE, "this supplement is pinned to exact frozen S")
    apparatus_ref = compare.git("rev-parse", args.apparatus_ref + "^{commit}")
    compiler = shutil.which(args.compiler)
    require(compiler is not None, "extended compiler absent")
    output.mkdir(parents=True)
    paths = execution_paths()
    controller = recovery_protocols.retain_controller(output, candidate, apparatus_ref, paths)
    report = {"schema": "cybersand.material-closure-004.extended-controls-46-comparison.v1", "status": "running",
              "candidate": candidate, "control": CONTROL, "apparatus_ref": apparatus_ref,
              "hardware": timing.cpu(), "registration": registration(args.workers, args.blocks),
              "frozen_source_equivalence": frozen_equivalence(compare.ROOT),
              "original_requirement_changed": False, "owner_adjudication_required": False, "groups": []}
    compare.write(output / "report.json", report)
    exit_status = 0
    try:
        binaries, builds, sources, dependencies = recovery_protocols.build_pair(
            output, candidate, compiler, APPARATUS, "extended-controls", link_original=False)
        report.update(builds=builds, source_inputs=sources, additional_apparatus_inputs=dependencies)
        compare.write(output / "report.json", report)
        for workers in args.workers:
            group = {"workers": workers, "runs": []}
            report["groups"].append(group)
            for block in range(args.blocks):
                order = ("control", "candidate", "candidate", "control") if block % 2 == 0 else ("candidate", "control", "control", "candidate")
                for position, role in enumerate(order):
                    sequence = block * 4 + position
                    destination = output / "runs" / f"w{workers}" / f"{sequence}-{role}"
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    before = extended_window.host_observation()
                    process = compare.execute([str(binaries[role]), str(destination), sources[role]["commit"], str(workers)],
                                              output / f"w{workers}-{sequence}-{role}.log", output,
                                              timeout=4200, measure_memory=True)
                    after = extended_window.host_observation()
                    directory = destination / CASE
                    result = extended_window.analyze_extended(directory) if directory.exists() else {"complete": False}
                    if directory.exists():
                        timing.seal(directory)
                    group["runs"].append({"role": role, "sequence": sequence, "block": block, "process": process,
                                          "directory": directory.relative_to(output).as_posix(), "result": result,
                                          "host_before": before, "host_after": after})
                    compare.write(output / "report.json", report)
                    print("extended-controls", workers, sequence, role, "complete", result.get("complete"), flush=True)
        report["status"] = "executed-pending-independent-review"
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)
        import extended_controls_46_review
        summary = extended_controls_46_review.inspect(output / "report.json", compare.ROOT, apparatus_ref)
        compare.write(output / "summary.json", summary)
        print(json.dumps({key: summary[key] for key in ("status", "completed_control_processes", "original_requirement_changed")}))
        exit_status = 0 if summary["all_extended_groups_complete"] and summary["candidate_absolute_600_second_feasibility"] else 1
    except BaseException as error:
        report.update(status="failed-or-incomplete-original-record-retained", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)
    raise SystemExit(exit_status)


if __name__ == "__main__":
    main()
