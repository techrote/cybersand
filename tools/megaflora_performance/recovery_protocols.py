#!/usr/bin/env python3
"""Execute separately registered historical and maturity/recovery protocols.

Historical scale, tick-8192 refusal, biological inputs and admission remain
unchanged. The two supplementary arms distinguish a fixed final tick from the
complete historical post-mutation duration. All timings include observer effects.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

import compare
import maturity_witness
import timing

APPARATUS = Path("native/bench/megaflora_recovery_protocols.cpp")
ORIGINAL = Path("native/bench/megaflora_scale.cpp")
CONTROL = maturity_witness.CONTROL
PROTOCOLS = ("maturity-conditioned", "matched-post-damage")
HISTORICAL_CUT = 8192
HISTORICAL_END = 16384
POST_DAMAGE_UPDATES = HISTORICAL_END - HISTORICAL_CUT + 1
QUIET_UPDATES = 256
RECIPE_SHA256 = "e7bc61611d28a096f6f63e08641e9d5c75e1919bb34cc56b78fdaf852f1655fa"


def require(condition, message):
    if not condition:
        raise ValueError("recovery protocols: " + message)


def registration(workers):
    return {
        "schema": "cybersand.material-closure-004.recovery-registration.v1",
        "historical": {"case": maturity_witness.CASE, "width": 2048, "height": 1024,
                       "cut_before_tick": HISTORICAL_CUT, "total_ticks": HISTORICAL_END,
                       "post_damage_updates": POST_DAMAGE_UPDATES,
                       "rest_predicate": "latest.active_blocks_after == 0",
                       "native_budget_seconds": 600, "apparatus_changed": False},
        "maturity-conditioned": {"earliest_cut_before_tick": HISTORICAL_CUT + 1,
                                 "quiet_updates": QUIET_UPDATES, "final_tick": HISTORICAL_END,
                                 "post_damage_updates": "16384 - actual_cut_before_tick + 1"},
        "matched-post-damage": {"earliest_cut_before_tick": HISTORICAL_CUT + 1,
                                "quiet_updates": QUIET_UPDATES,
                                "post_damage_updates": POST_DAMAGE_UPDATES,
                                "final_tick": "actual_cut_before_tick + 8193 - 1"},
        "quiet_predicate": "visited_cells == 0 and active_blocks_after == 0",
        "maturity_cut_watchdog_tick": 16384,
        "maturity_state_witness": "Literal stored tuples at quiet-start and pre-cut must agree",
        "cut_rectangle": [256, 789, 1536, 3], "recipe_sha256": RECIPE_SHA256,
        "workers": workers, "original_requirement_changed": False,
        "owner_adjudication_required": True, "organism_lineage_claimed": False,
        "timing_is_primary_performance_evidence": False,
    }


def retain_controller(output, candidate, apparatus_ref, paths):
    entries = []
    for path in paths:
        raw = (compare.ROOT / path).read_bytes()
        committed = subprocess.check_output(["git", "show", apparatus_ref + ":" + path.as_posix()], cwd=compare.ROOT)
        require(raw == committed, "execution controller differs from apparatus commit: " + path.as_posix())
        destination = output / "execution-inputs" / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(raw)
        entries.append({"path": path.as_posix(), "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()})
    result = {"schema": "cybersand.material-closure-004.science-custody.v1", "apparatus_ref": apparatus_ref,
              "candidate_source": candidate, "control_source": CONTROL, "execution_inputs": entries}
    compare.write(output / "execution-inputs.json", result)
    return result


def build_pair(output, candidate, compiler, apparatus=APPARATUS, binary_name="recovery-protocols", link_original=True):
    sources = compare.stage_sources(output, CONTROL, compare.ROOT, compare.ROOT / apparatus,
                                    candidate_ref=candidate, apparatus_path=apparatus)
    original = (compare.ROOT / ORIGINAL).read_bytes()
    original_sha = hashlib.sha256(original).hexdigest()
    for source in (CONTROL, candidate):
        pinned = subprocess.check_output(["git", "show", source + ":" + ORIGINAL.as_posix()], cwd=compare.ROOT)
        require(pinned == original, "included historical scale apparatus changed")
    binaries, builds, original_binaries, original_builds = {}, {}, {}, {}
    for role in ("control", "candidate"):
        stage = output / "sources" / role
        (stage / ORIGINAL).write_bytes(original)
        binary, build = compare.build(output, role, compiler, False, [], sources[role],
                                      apparatus=apparatus, binary_name=binary_name)
        build["additional_apparatus_inputs"] = {ORIGINAL.as_posix(): original_sha}
        binaries[role], builds[role] = binary, build
        require(compare.digest(stage / ORIGINAL) == original_sha, "historical apparatus changed during compilation")
        if link_original:
            # Reuse exactly the compiled native objects; only the unchanged
            # historical main is linked separately. Record all five processes.
            msvc = Path(compiler).name.lower() in ("cl", "cl.exe")
            original_binary = binary.parent / ("historical-scale.exe" if msvc else "historical-scale")
            objects = [str(binary.parent / (name + (".obj" if msvc else ".o"))) for name in compare.CORE]
            command = ([compiler, *build["flags"], str(ORIGINAL), *objects, "/Fe" + str(original_binary)] if msvc
                       else [compiler, *build["flags"], str(ORIGINAL), *objects, "-o", str(original_binary)])
            process = compare.execute(command, binary.parent / "historical-link.log", stage)
            require(process["returncode"] == 0, "historical link failed; retained original process log")
            receipt = copy.deepcopy(build)
            receipt.update(apparatus=ORIGINAL.as_posix(), apparatus_sha256=original_sha,
                           binary_sha256=compare.digest(original_binary),
                           processes=[*build["processes"][:-1], process])
            receipt.pop("additional_apparatus_inputs")
            original_binaries[role], original_builds[role] = original_binary, receipt
            compare.write(binary.parent / "historical-build.json", receipt)
    if link_original:
        original_sources = copy.deepcopy(sources)
        original_sources.update(apparatus_path=ORIGINAL.as_posix(), apparatus_sha256=original_sha)
        timing.export_bundle(output / "original-portable", original_binaries, original_sources, original_builds)
    return binaries, builds, sources, {ORIGINAL.as_posix(): original_sha}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--apparatus-ref", default="HEAD")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--workers", type=int, nargs="+", choices=(1, 4), default=[1, 4])
    parser.add_argument("--build-only", action="store_true")
    args = parser.parse_args()
    output = args.output.resolve()
    require(not output.exists(), "output must be new")
    require(args.workers in ([1], [4], [1, 4]), "workers must be unique and ordered")
    candidate = compare.git("rev-parse", args.candidate_ref + "^{commit}")
    apparatus_ref = compare.git("rev-parse", args.apparatus_ref + "^{commit}")
    compiler = shutil.which(args.compiler)
    require(compiler is not None, "compiler unavailable")
    output.mkdir(parents=True)
    paths = [APPARATUS, ORIGINAL, Path("tools/megaflora_performance/recovery_protocols.py"),
             Path("tools/megaflora_performance/recovery_protocols_review.py"),
             Path("tools/megaflora_performance/compare.py"), Path("tools/megaflora_performance/timing.py"),
             Path("tools/megaflora_performance/maturity_witness.py")]
    controller = retain_controller(output, candidate, apparatus_ref, paths)
    report = {"schema": "cybersand.material-closure-004.recovery-comparison.v1", "status": "running",
              "candidate": candidate, "control": CONTROL, "apparatus_ref": apparatus_ref,
              "hardware": timing.cpu(), "registration": registration(args.workers), "workers": args.workers,
              "original_requirement_changed": False, "owner_adjudication_required": True,
              "physical_owner_acceptance": False, "runs": []}
    compare.write(output / "report.json", report)
    try:
        binaries, builds, sources, dependencies = build_pair(output, candidate, compiler)
        report.update(builds=builds, source_inputs=sources, additional_apparatus_inputs=dependencies)
        compare.write(output / "report.json", report)
        if args.build_only:
            report["status"] = "build-only-no-execution"
            return
        originals, manifest = maturity_witness.run_original(output / "original-portable", output, candidate, args.workers)
        report.update(original_observations=originals,
                      original_bundle_manifest_sha256=compare.digest(output / "original-portable/manifest.json"))
        require(all(row["recipe_sha256"] == RECIPE_SHA256 for row in originals), "historical recipe changed")
        for mode in PROTOCOLS:
            for workers in args.workers:
                order = ("control", "candidate") if workers == 1 else ("candidate", "control")
                for role in order:
                    destination = output / "runs" / mode / f"{role}-w{workers}"
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    process = compare.execute([str(binaries[role]), str(destination), str(workers), sources[role]["commit"], mode],
                                              output / f"{mode}-{role}-w{workers}.log", output,
                                              timeout=2400, measure_memory=True)
                    run = {"protocol": mode, "role": role, "workers": workers, "process": process,
                           "directory": destination.relative_to(output).as_posix()}
                    report["runs"].append(run)
                    compare.write(output / "report.json", report)
                    require(process["returncode"] == 0, "supplementary native execution failed; original retained")
                    run["result"] = json.loads((destination / "recovery.json").read_text())
                    compare.seal(destination)
                    timing.seal(destination)
                    compare.write(output / "report.json", report)
                    print("recovery", mode, role, workers, "complete", flush=True)
        report["status"] = "executed-pending-independent-review"
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)
        import recovery_protocols_review
        review = recovery_protocols_review.inspect(output / "report.json", compare.ROOT, apparatus_ref)
        compare.write(output / "summary.json", review)
        print(json.dumps({key: review[key] for key in ("status", "observer_processes", "literal_pairs", "original_requirement_changed")}))
    except BaseException as error:
        report.update(status="failed-original-failure-retained", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)


if __name__ == "__main__":
    main()
