#!/usr/bin/env python3
"""Source-bound delayed-cut predecessor costs with a separate literal witness.

The unchanged original timing loop executes all 49,152 updates. Neither its
600-second native budget nor the historical tick-8192 failure is replaced.
This fixed-time supplement is not the observation-derived scientific protocol B.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

import compare
import extended_window
import timing

CONTROL = "19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d"
APPARATUS = Path("native/bench/megaflora_predecessor_recovery_008.cpp")
ORIGINAL = Path("native/bench/megaflora_scale.cpp")
CASE = "botanical-rested-cut-recovery-2048x1024"
RECIPE_SHA256 = "e7bc61611d28a096f6f63e08641e9d5c75e1919bb34cc56b78fdaf852f1655fa"
CONTROLLERS = (APPARATUS, *(Path("tools/megaflora_performance") / name for name in
    ("predecessor_recovery_008.py", "predecessor_recovery_008_review.py", "compare.py",
     "extended_window.py", "maturity_witness.py", "timing.py")))


def require(condition, message):
    if not condition:
        raise ValueError("predecessor recovery 008: " + message)


def registration(workers):
    require(workers in ([1], [4], [1, 4]), "workers must be an ordered original population subset")
    return {"schema": "cybersand.megaflora-008.predecessor-recovery-registration.v1",
            "control": CONTROL, "case": CASE, "workers": workers, "required_workers": [1, 4],
            "width": 2048, "height": 1024, "ticks": 49152, "cut_before_tick": 32768,
            "quiet_first_tick": 32512, "quiet_last_tick": 32767, "quiet_updates": 256,
            "matched_post_damage_first_tick": 32768, "matched_post_damage_last_tick": 40960,
            "matched_post_damage_updates": 8193, "native_budget_seconds": 600,
            "wall_watchdog_seconds": 2400, "cut_rectangle": [256, 789, 1536, 3],
            "recipe_sha256": RECIPE_SHA256, "timing_order": ["control", "candidate", "candidate", "control"],
            "witness_order": ["control", "candidate"], "separate_literal_witness": True,
            "timing_loop_changed": False, "delayed_fixed_time_experiment": True, "protocol_b": False,
            "cross_lineage_state_equality_claimed": False, "original_requirement_changed": False,
            "historical_tick_8192_candidate_outcome": "FAIL", "owner_adjudication_required": True,
            "comparison_scope": "Same authored recipe, geometry and complete update intervals under different biological laws; advisory costs, not an optimisation-only speedup"}


def native_registration(mode, workers):
    require(mode in ("timing", "witness") and workers in (1, 4), "unregistered native execution")
    return {"schema": "cybersand.megaflora-008.predecessor-recovery.v1", "mode": mode,
            "workers": workers, "ticks": 49152, "cut_before_tick": 32768, "quiet_updates": 256,
            "matched_post_damage_first_tick": 32768, "matched_post_damage_last_tick": 40960,
            "matched_post_damage_updates": 8193, "native_budget_seconds": 600,
            "delayed_fixed_time_experiment": True, "protocol_b": False, "original_requirement_changed": False}


def committed_bytes(ref, path, repository=compare.ROOT):
    return subprocess.check_output(["git", "show", ref + ":" + str(path)], cwd=repository)


def retain_controller(output, candidate, apparatus_ref):
    entries = []
    for path in CONTROLLERS:
        raw = (compare.ROOT / path).read_bytes()
        require(raw == committed_bytes(apparatus_ref, path), "controller differs from frozen apparatus: " + str(path))
        target = output / "execution-inputs" / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)
        entries.append({"path": str(path), "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()})
    return {"schema": "cybersand.megaflora-008.predecessor-recovery-custody.v1",
            "candidate_source": candidate, "control_source": CONTROL,
            "apparatus_ref": apparatus_ref, "execution_inputs": entries}


def build_pair(output, candidate, compiler):
    sources = compare.stage_sources(output, CONTROL, compare.ROOT, compare.ROOT / APPARATUS,
                                    candidate_ref=candidate, apparatus_path=APPARATUS)
    binaries, builds, dependencies = {}, {}, {}
    for role in ("control", "candidate"):
        # The genuine 19-species predecessor keeps its own original census and
        # native interfaces. Both unchanged timing loops get the identical
        # explicit delayed-case registration from the separate adapter.
        original = committed_bytes(sources[role]["commit"], ORIGINAL)
        stage = output / sources[role]["snapshot_path"]
        (stage / ORIGINAL).write_bytes(original)
        dependency = {str(ORIGINAL): hashlib.sha256(original).hexdigest()}
        binary, build = compare.build(output, role, compiler, False, [], sources[role],
                                      apparatus=APPARATUS, binary_name="predecessor-recovery")
        require(compare.digest(stage / ORIGINAL) == dependency[str(ORIGINAL)], "original scale changed during build")
        build["additional_apparatus_inputs"] = dependency
        compare.write(binary.parent / "build.json", build)
        binaries[role], builds[role], dependencies[role] = binary, build, dependency
    return binaries, builds, sources, dependencies


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--apparatus-ref", default="HEAD")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--workers", type=int, nargs="+", choices=(1, 4), default=[1, 4])
    parser.add_argument("--build-only", action="store_true")
    args = parser.parse_args()
    reg = registration(args.workers)
    output = args.output.resolve()
    require(not output.exists(), "output must be new")
    candidate = compare.git("rev-parse", args.candidate_ref + "^{commit}")
    apparatus_ref = compare.git("rev-parse", args.apparatus_ref + "^{commit}")
    compiler = shutil.which(args.compiler)
    require(compiler is not None, "compiler unavailable")
    output.mkdir(parents=True)
    controller = retain_controller(output, candidate, apparatus_ref)
    report = {"schema": "cybersand.megaflora-008.predecessor-recovery-comparison.v1",
              "status": "running", "candidate": candidate, "control": CONTROL,
              "apparatus_ref": apparatus_ref, "registration": reg, "hardware": timing.cpu(), "runs": []}
    compare.write(output / "report.json", report)
    try:
        binaries, builds, sources, dependencies = build_pair(output, candidate, compiler)
        report.update(builds=builds, source_inputs=sources, additional_apparatus_inputs=dependencies)
        compare.write(output / "report.json", report)
        if args.build_only:
            report["status"] = "build-only-no-execution"
            return
        for workers in args.workers:
            for mode in ("timing", "witness"):
                for sequence, role in enumerate(reg[mode + "_order"]):
                    destination = output / "runs" / f"w{workers}" / mode / f"{sequence}-{role}"
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    before = extended_window.host_observation()
                    process = compare.execute([str(binaries[role]), str(destination), sources[role]["commit"], str(workers), mode],
                                              output / f"w{workers}-{mode}-{sequence}-{role}.log", output,
                                              timeout=2400, measure_memory=True)
                    after = extended_window.host_observation()
                    directory = destination / CASE
                    row = {"workers": workers, "mode": mode, "sequence": sequence, "role": role,
                           "directory": directory.relative_to(output).as_posix(), "process": process,
                           "host_before": before, "host_after": after}
                    report["runs"].append(row)
                    if directory.exists():
                        compare.seal(directory)
                        timing.seal(directory)
                    compare.write(output / "report.json", report)
                    print("predecessor-recovery", workers, mode, sequence, role, process["returncode"], flush=True)
        report["status"] = "executed-pending-independent-review"
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)
        import predecessor_recovery_008_review
        result = predecessor_recovery_008_review.inspect(output / "report.json", compare.ROOT, apparatus_ref)
        compare.write(output / "summary.json", result)
        print(json.dumps({key: result[key] for key in ("status", "complete_processes", "original_requirement_changed")}))
    except BaseException as error:
        report.update(status="failed-original-failure-retained", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)


if __name__ == "__main__":
    main()
