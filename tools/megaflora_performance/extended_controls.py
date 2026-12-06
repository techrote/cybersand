#!/usr/bin/env python3
"""Separate complete one/two-worker controls with an explicit extended allowance.

The original 600-native-second result stays unchanged. This source-bound ABBA
executes the actual unchanged predecessor for all 32,768 updates, without
substituting a timeout duration for a completed runtime.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil

import compare
import extended_window
import recovery_protocols
import timing

APPARATUS = Path("native/bench/megaflora_extended_controls.cpp")
CASE = "botanical-forest-8192x1024"
CONTROL = recovery_protocols.CONTROL
ORIGINAL_POPULATION = "low-workers-004"
COMPLETE_POPULATION = "full-original-008"


def required_workers(population):
    if population == ORIGINAL_POPULATION:
        return [1, 2]
    if population == COMPLETE_POPULATION:
        return [1, 2, 4, 6]
    raise ValueError("Unknown extended worker population")


def apparatus(population):
    required_workers(population)
    return (APPARATUS if population == ORIGINAL_POPULATION else
            Path("native/bench/megaflora_extended_controls_008.cpp"))


def schema(kind, population):
    required_workers(population)
    namespace = "material-closure-004" if population == ORIGINAL_POPULATION else "megaflora-008"
    return f"cybersand.{namespace}.extended-controls-{kind}.v1"


def registration(workers, blocks, population=ORIGINAL_POPULATION):
    required = required_workers(population)
    if not workers or workers != sorted(set(workers)) or not set(workers) <= set(required):
        raise ValueError("Workers must be an ordered unique subset of the registered population")
    if blocks not in (1, 2):
        raise ValueError("Extended observations require one or two balanced ABBA blocks")
    result = {"schema": schema("registration", population),
            "case": CASE, "width": 8192, "height": 1024, "ticks": 32768, "workers": workers,
            "blocks": blocks, "first_order": ["control", "candidate", "candidate", "control"],
            "alternate_blocks": True, "original_native_budget_seconds": 600,
            "supplementary_native_budget_seconds": 3600, "wall_watchdog_seconds": 4200,
            "candidate_feasibility_native_seconds": 600, "native_timer_changed": False,
            "original_requirement_changed": False, "owner_adjudication_required": True}
    if population == COMPLETE_POPULATION:
        result.update(population=population, registered_workers=required)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--apparatus-ref", default="HEAD")
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--population", choices=(ORIGINAL_POPULATION, COMPLETE_POPULATION),
                        default=ORIGINAL_POPULATION)
    parser.add_argument("--workers", type=int, nargs="+", choices=(1, 2, 4, 6))
    parser.add_argument("--blocks", type=int, choices=(1, 2), default=1)
    args = parser.parse_args()
    require = recovery_protocols.require
    output = args.output.resolve()
    require(not output.exists(), "extended output must be new")
    workers_requested = args.workers or required_workers(args.population)
    reg = registration(workers_requested, args.blocks, args.population)
    selected_apparatus = apparatus(args.population)
    candidate = compare.git("rev-parse", args.candidate_ref + "^{commit}")
    apparatus_ref = compare.git("rev-parse", args.apparatus_ref + "^{commit}")
    compiler = shutil.which(args.compiler)
    require(compiler is not None, "extended compiler absent")
    output.mkdir(parents=True)
    paths = [selected_apparatus, recovery_protocols.ORIGINAL,
             *[Path("tools/megaflora_performance") / name for name in
               ("extended_controls.py", "extended_controls_review.py", "extended_window.py", "recovery_protocols.py",
                "maturity_witness.py", "compare.py", "timing.py")]]
    controller = recovery_protocols.retain_controller(output, candidate, apparatus_ref, paths)
    report = {"schema": schema("comparison", args.population), "status": "running",
              "candidate": candidate, "control": CONTROL, "apparatus_ref": apparatus_ref,
              "hardware": timing.cpu(), "registration": reg,
              "original_requirement_changed": False, "owner_adjudication_required": True, "groups": []}
    compare.write(output / "report.json", report)
    exit_status = 0
    try:
        binaries, builds, sources, dependencies = recovery_protocols.build_pair(
            output, candidate, compiler, selected_apparatus, "extended-controls", link_original=False)
        report.update(builds=builds, source_inputs=sources, additional_apparatus_inputs=dependencies)
        compare.write(output / "report.json", report)
        for workers in workers_requested:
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
        import extended_controls_review
        summary = extended_controls_review.inspect(output / "report.json", compare.ROOT, apparatus_ref)
        compare.write(output / "summary.json", summary)
        print(json.dumps({key: summary[key] for key in ("status", "completed_control_processes", "original_requirement_changed")}))
        exit_status = 0 if summary["all_extended_groups_complete"] else 1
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
