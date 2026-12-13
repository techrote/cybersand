#!/usr/bin/env python3
"""Execute a separate early-cut scientific witness without changing its gate.

The original executable must still refuse its unchanged tick-8192 precondition.
The supplementary observer continues the same authored World and optionally
cuts after 256 consecutive zero-work resting ticks. Its result cannot waive the
registered failure. Native times include observer cache effects and are advisory.
"""
from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

import compare
import timing

APPARATUS = Path("native/bench/megaflora_maturity_witness.cpp")
ORIGINAL = Path("native/bench/megaflora_scale.cpp")
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
CASE = "rested-cut-recovery-2048x1024"
POINTS = (8191, 8192, 8293, 8294, 8549, 8550, 16384)


def require(condition, message):
    if not condition:
        raise ValueError("maturity witness: " + message)


def raw_bytes(path):
    return path.read_bytes() if path.is_file() else gzip.decompress(path.with_suffix(path.suffix + ".gz").read_bytes())


def work_rows(directory):
    return list(csv.DictReader(raw_bytes(directory / "ticks.csv").decode().splitlines()))


def semantic_rows(rows):
    return [{key: value for key, value in row.items() if key not in ("native_ns", "observed_workers")} for row in rows]


def exact_pair(left, right):
    records = []
    for tick in POINTS:
        for suffix in ("cells", "cyps"):
            name = f"tick-{tick}.{suffix}"
            a, b = raw_bytes(left / name), raw_bytes(right / name)
            require(a == b, "literal state differs: " + name)
            records.append({"tick": tick, "kind": suffix, "bytes": len(a), "sha256": hashlib.sha256(a).hexdigest()})
    return records


def run_original(bundle, output, candidate, workers):
    binaries, manifest = timing.load_bundle(bundle)
    shutil.copyfile(bundle / "manifest.json", output / "original-bundle-manifest.json")
    for role in ("control", "candidate"):
        for process in manifest["builds"][role]["processes"]:
            original_log = Path(process["log"])
            require(original_log.is_file() and compare.digest(original_log) == process["log_sha256"],
                    "original compiler log unavailable; build the original pair locally first")
            destination = output / "original-build-logs" / role / original_log.name
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(original_log, destination)
    sources = manifest["source_inputs"]
    require(sources["control"]["commit"] == CONTROL and sources["candidate"]["commit"] == candidate,
            "original bundle source differs")
    observations = []
    for count in workers:
        order = ("control", "candidate") if count == 1 else ("candidate", "control")
        for role in order:
            destination = output / "original" / f"{role}-w{count}"
            destination.parent.mkdir(parents=True, exist_ok=True)
            log = output / f"original-{role}-w{count}.log"
            command = [str(binaries[role]), str(destination), "--case", CASE, "--workers", str(count),
                       "--seconds", "600", "--source-label", sources[role]["commit"], "--no-captures"]
            process = compare.execute(command, log, output, timeout=1200, measure_memory=True)
            directory = destination / CASE
            rows = work_rows(directory)
            require([int(row["tick"]) for row in rows] == list(range(1, 8192)), "original failure moved from tick8192")
            require(process["returncode"] == 1 and not (directory / "summary.json").exists(), "original refusal did not occur")
            require(log.read_text().strip() == "MEGAFLORA_SCALE_FAIL rested cut fixture has not reached sleep",
                    "original failure is not its maturity guard")
            require((directory / "events.jsonl").read_bytes() == b"", "original failure performed a cut")
            row = {"role": role, "workers": count, "process": process, "completed_ticks": len(rows),
                   "last_work_row": rows[-1], "cut_occurred": False, "original_disposition": "failed",
                   "recipe_sha256": compare.digest(directory / "seed-recipe.rects")}
            observations.append(row)
            timing.seal(directory)
            compare.write(output / "original-progress.json", observations)
            print("original", role, count, "refusal retained", flush=True)
    return observations, manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--workers", type=int, nargs="+", choices=(1, 4), default=[1, 4])
    parser.add_argument("--original-bundle", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    require(not output.exists(), "output must be new")
    require(len(args.workers) == len(set(args.workers)), "worker population repeated")
    output.mkdir(parents=True)
    candidate = compare.git("rev-parse", args.candidate_ref + "^{commit}")
    controller_inputs = []
    for name in (APPARATUS, ORIGINAL, Path("tools/megaflora_performance/maturity_witness.py"),
                 Path("tools/megaflora_performance/compare.py"), Path("tools/megaflora_performance/timing.py")):
        payload = (compare.ROOT / name).read_bytes()
        retained = output / "execution-inputs" / name
        retained.parent.mkdir(parents=True, exist_ok=True)
        retained.write_bytes(payload)
        controller_inputs.append({"path": name.as_posix(), "bytes": len(payload), "sha256": hashlib.sha256(payload).hexdigest()})
    controller = {"schema": "cybersand.material-closure-003.science-controller-custody.v1",
                  "selected_native_source": candidate, "control_native_source": CONTROL,
                  "execution_inputs": controller_inputs,
                  "scope": "Source-bound supplementary observer; original admission unchanged"}
    compare.write(output / "execution-inputs.json", controller)
    report = {"schema": "cybersand.material-closure-003.maturity-comparison.v1", "status": "running",
              "hardware": timing.cpu(), "candidate": candidate, "control": CONTROL,
              "workers": args.workers, "original_requirement_disposition": "failed",
              "original_requirement_changed": False, "owner_adjudication_required": True,
              "physical_owner_acceptance": False, "timing_is_primary_performance_evidence": False,
              "builds": {}, "runs": [], "exact_source_comparisons": [], "worker_comparisons": []}
    compare.write(output / "report.json", report)
    try:
        original_observations, original_manifest = run_original(args.original_bundle.resolve(strict=True), output, candidate, args.workers)
        report.update(original_observations=original_observations,
                      original_bundle_manifest_sha256=compare.digest(args.original_bundle / "manifest.json"))
        sources = compare.stage_sources(output, CONTROL, compare.ROOT, compare.ROOT / APPARATUS,
                                        candidate_ref=candidate, apparatus_path=APPARATUS)
        parent_bytes = (compare.ROOT / ORIGINAL).read_bytes()
        for source in (CONTROL, candidate):
            pinned = subprocess.check_output(["git", "show", source + ":" + ORIGINAL.as_posix()], cwd=compare.ROOT)
            require(pinned == parent_bytes, "included original scale apparatus changed")
        parent_sha = hashlib.sha256(parent_bytes).hexdigest()
        for role in ("control", "candidate"):
            require(sources[role]["inputs"] == original_manifest["source_inputs"][role]["inputs"], "witness and original native inputs differ")
            (output / "sources" / role / ORIGINAL).write_bytes(parent_bytes)
        report["source_inputs"] = sources
        report["additional_apparatus_inputs"] = {ORIGINAL.as_posix(): parent_sha}
        compiler = shutil.which(args.compiler)
        require(compiler is not None, "compiler absent")
        binaries = {}
        for role in ("control", "candidate"):
            binaries[role], receipt = compare.build(output, role, compiler, False, [], sources[role],
                                                    apparatus=APPARATUS, binary_name="maturity-witness")
            require(compare.digest(output / "sources" / role / ORIGINAL) == parent_sha, "included apparatus changed during build")
            receipt["additional_apparatus_inputs"] = {ORIGINAL.as_posix(): parent_sha}
            report["builds"][role] = receipt
            compare.write(output / "report.json", report)
        for mode in ("observe", "rested-successor"):
            for count in args.workers:
                order = ("control", "candidate") if count == 1 else ("candidate", "control")
                for role in order:
                    destination = output / "runs" / mode / f"{role}-w{count}"
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    process = compare.execute([str(binaries[role]), str(destination), str(count),
                                               sources[role]["commit"], mode],
                                              output / f"{mode}-{role}-w{count}.log", output,
                                              timeout=1800, measure_memory=True)
                    require(process["returncode"] == 0, "supplementary process failed; retain its original log")
                    result = json.loads((destination / "maturity.json").read_text())
                    require(result["original_precondition_passes"] is False and result["original_cut_executed"] is False,
                            "supplement incorrectly admitted original precondition")
                    rows = work_rows(destination)
                    require([int(row["tick"]) for row in rows] == list(range(1, 16385)), "supplementary tick population incomplete")
                    original_dir = output / "original" / f"{role}-w{count}" / CASE
                    require(semantic_rows(rows[:8191]) == semantic_rows(work_rows(original_dir)), "observer changed original prefix work")
                    require((destination / "seed-recipe.rects").read_bytes() == (original_dir / "seed-recipe.rects").read_bytes(),
                            "supplementary authored recipe changed")
                    compare.seal(destination)
                    timing.seal(destination)
                    report["runs"].append({"role": role, "workers": count, "mode": mode, "process": process,
                                           "result": result, "original_prefix_work_equal": True,
                                           "recipe_sha256": compare.digest(destination / "seed-recipe.rects")})
                    compare.write(output / "report.json", report)
                    print(mode, role, count, "complete", flush=True)
                left, right = (output / "runs" / mode / f"{role}-w{count}" for role in ("control", "candidate"))
                require(semantic_rows(work_rows(left)) == semantic_rows(work_rows(right)), "supplementary source work differs")
                report["exact_source_comparisons"].append({"mode": mode, "workers": count,
                                                         "literal_pairs": exact_pair(left, right), "all_work_rows_equal": True})
            if set(args.workers) == {1, 4}:
                for role in ("control", "candidate"):
                    left, right = (output / "runs" / mode / f"{role}-w{count}" for count in (1, 4))
                    require(semantic_rows(work_rows(left)) == semantic_rows(work_rows(right)), "supplementary worker work differs")
                    report["worker_comparisons"].append({"mode": mode, "role": role,
                                                       "literal_pairs": exact_pair(left, right), "all_work_rows_equal": True})
        report["status"] = "supplement-passed-original-failure-retained"
    except BaseException as error:
        report.update(status="supplement-failed-original-failure-retained", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
        controller["report_sha256"] = compare.digest(output / "report.json")
        compare.write(output / "execution-inputs.json", controller)


if __name__ == "__main__":
    main()
