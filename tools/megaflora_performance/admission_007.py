#!/usr/bin/env python3
"""Execute separately registered historical and maturity/recovery protocols.

Historical scale, tick-8192 refusal, biological inputs and admission remain
unchanged. The owner-authorised successors distinguish a fixed-time disturbance from
an adaptive sustained-rest recovery. All timings include observer effects.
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

APPARATUS = Path("native/bench/megaflora_recovery_admission_007.cpp")
ORIGINAL = Path("native/bench/megaflora_scale.cpp")
CONTROL = maturity_witness.CONTROL
PROTOCOLS = ("fixed-time-disturbance", "matched-post-damage")
HISTORICAL_CUT = 8192
HISTORICAL_END = 16384
POST_DAMAGE_UPDATES = HISTORICAL_END - HISTORICAL_CUT + 1
QUIET_UPDATES = 256
RECIPE_SHA256 = "e7bc61611d28a096f6f63e08641e9d5c75e1919bb34cc56b78fdaf852f1655fa"


def require(condition, message):
    if not condition:
        raise ValueError("recovery protocols: " + message)


# The historical executable uses a text-mode stream. Preserve its original raw
# bytes, but authenticate the two exact platform serialisations of the recipe.
RECIPE_CRLF_SHA256 = "c41d7f55c2335560f8857256840ef43da60e51f7083f1dc5e3d1c3d4be29770b"


def recipe_identity(path):
    raw = path.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    canonical = hashlib.sha256(raw.replace(b"\r\n", b"\n")).hexdigest()
    require(digest in (RECIPE_SHA256, RECIPE_CRLF_SHA256) and canonical == RECIPE_SHA256,
            "historical recipe differs beyond exact platform newline serialization")
    return {"raw_sha256": digest, "canonical_sha256": canonical, "bytes": len(raw),
            "encoding": "CRLF" if digest == RECIPE_CRLF_SHA256 else "LF"}


def registration(workers):
    return {
        "schema": "cybersand.megaflora-007.recovery-registration.v1",
        "historical": {"case": maturity_witness.CASE, "width": 2048, "height": 1024,
                       "cut_before_tick": HISTORICAL_CUT, "total_ticks": HISTORICAL_END,
                       "post_damage_updates": POST_DAMAGE_UPDATES,
                       "rest_predicate": "latest.active_blocks_after == 0",
                       "native_budget_seconds": 600, "apparatus_changed": False},
        "fixed-time-disturbance": {"cut_before_tick": HISTORICAL_CUT, "final_tick": HISTORICAL_END,
                                   "pre_cut_rest_required": False, "post_damage_updates": POST_DAMAGE_UPDATES},
        "matched-post-damage": {"quiet_updates": QUIET_UPDATES, "post_damage_updates": POST_DAMAGE_UPDATES,
                                "final_tick": "actual_cut_before_tick + 8193 - 1"},
        "historical_requirement_outcome": "FAIL",
        "prospective_supersession_authorized": True,
        "quiet_predicate": "visited_cells == 0 and active_blocks_after == 0",
        "maturity_cut_watchdog_tick": 16384,
        "maturity_state_witness": "Literal stored tuples must agree across every qualifying update and at pre-cut",
        "cut_rectangle": [256, 789, 1536, 3], "recipe_sha256": RECIPE_SHA256,
        "accepted_raw_recipe_sha256": [RECIPE_SHA256, RECIPE_CRLF_SHA256],
        "workers": workers, "original_requirement_changed": False,
        "owner_adjudication_required": False, "organism_lineage_claimed": False,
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
    result = {"schema": "cybersand.megaflora-007.science-custody.v1", "apparatus_ref": apparatus_ref,
              "candidate_source": candidate, "control_source": CONTROL, "execution_inputs": entries}
    compare.write(output / "execution-inputs.json", result)
    return result


def build_pair(output, candidate, compiler, apparatus=APPARATUS, binary_name="recovery-admission-007", link_original=True, static_runtime=False):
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
                                      apparatus=apparatus, binary_name=binary_name, static_runtime=static_runtime)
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
    parser.add_argument("--static-runtime", action="store_true")
    args = parser.parse_args()
    output = args.output.resolve()
    require(not output.exists(), "output must be new")
    require(args.workers in ([1], [4], [1, 4]), "workers must be unique and ordered")
    candidate = compare.git("rev-parse", args.candidate_ref + "^{commit}")
    apparatus_ref = compare.git("rev-parse", args.apparatus_ref + "^{commit}")
    compiler = shutil.which(args.compiler)
    require(compiler is not None, "compiler unavailable")
    output.mkdir(parents=True)
    paths = [APPARATUS, ORIGINAL, Path("tools/megaflora_performance/admission_007.py"),
             Path("tools/megaflora_performance/admission_007_review.py"),
             Path("tools/megaflora_performance/compare.py"), Path("tools/megaflora_performance/timing.py"),
             Path("tools/megaflora_performance/maturity_witness.py")]
    controller = retain_controller(output, candidate, apparatus_ref, paths)
    report = {"schema": "cybersand.megaflora-007.recovery-comparison.v1", "status": "running",
              "candidate": candidate, "control": CONTROL, "apparatus_ref": apparatus_ref,
              "hardware": timing.cpu(), "registration": registration(args.workers), "workers": args.workers,
              "original_requirement_changed": False, "owner_adjudication_required": False,
              "physical_owner_acceptance": False, "runs": []}
    compare.write(output / "report.json", report)
    try:
        binaries, builds, sources, dependencies = build_pair(output, candidate, compiler, static_runtime=args.static_runtime)
        report.update(builds=builds, source_inputs=sources, additional_apparatus_inputs=dependencies)
        compare.write(output / "report.json", report)
        if args.build_only:
            report["status"] = "build-only-no-execution"
            return
        originals, manifest = maturity_witness.run_original(output / "original-portable", output, candidate, args.workers)
        report.update(original_observations=originals,
                      original_bundle_manifest_sha256=compare.digest(output / "original-portable/manifest.json"))
        for row in originals:
            recipe = output / "original" / f"{row['role']}-w{row['workers']}" / maturity_witness.CASE / "seed-recipe.rects"
            row["recipe_identity"] = recipe_identity(recipe)
            require(row["recipe_sha256"] == row["recipe_identity"]["raw_sha256"], "historical raw recipe custody changed")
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
                    run["recipe_identity"] = recipe_identity(destination / "seed-recipe.rects")
                    compare.seal(destination)
                    timing.seal(destination)
                    compare.write(output / "report.json", report)
                    print("recovery", mode, role, workers, "complete", flush=True)
        report["status"] = "executed-pending-independent-review"
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)
        import admission_007_review
        review = admission_007_review.inspect(output / "report.json", compare.ROOT, apparatus_ref)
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
