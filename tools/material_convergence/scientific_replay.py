#!/usr/bin/env python3
"""Replay the original mandatory native supplements against one frozen source.

The retained native observers and scientific populations are unchanged. Only
controller paths, fresh source-bound builds and the explicit final candidate
are supplied here. No original performance or publication gate is amended.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import compare
import delivery_contract as custody
import preservation
import woody_preservation

FINAL = "58186571629d0eba0cd9616b14b04b60921c77a5"
BOTANICAL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
EAGER = "ccfc0dac42e7d14ebc0644d18e1b44c5dd48ef6c"
PROTOCOL = "MATERIAL-CLOSURE-003-MANDATORY-NATIVE-REPLAY-001"
WORKFLOW = Path(".github/workflows/material-closure-003-science-replay.yml")
RETAINED = {
    "native/bench/material_closure_megatransect.cpp": "f7a909050ffd6ffa196b1eff475cd8093b4d5a80a9816eccab419813e59ec38e",
    "native/bench/material_largest_literal.cpp": "2f04bf4e142bc4f0d9d4e5947a828da67f4f0874d1dfc009b5dece7227f16f52",
    "tools/material_convergence/retained/execute_megatransect.py": "835d8e2ac02397cbe4164a1c8edae316ddb0653922be677b6af496df153f5b1f",
    "tools/material_convergence/retained/largest_literal.py": "9bf3398419874d907587f0da8bb448de1354b5a20e44ec336e226d79ef3c8396",
    "tools/material_convergence/probes/botanical_process_residency.cpp": "53669e5dbb38eb2229d2520aaac6b771b2aa84b6938349bba83d72cb9e3c63b6",
}
RECIPE = "docs/operations/megaflora/images/megaflora002-principal/megatransect/authored.rects"
RECIPE_SHA = "e963036df2f5445f87f2ede6534aaf84223465d2bab06dc9dabb394d257af5f9"
GALLERY = "native/bench/megaflora_gallery.cpp"
GALLERY_SHA = "aeae2135d8fd6846d7675c7b3733032e001ef6bfdcee695342b801f4dd1dda1f"
ORDER = ("control", "candidate", "candidate", "control")
COHORTS = ("sparse", 12, 16, 1), ("full", 16, 512, 4)


def require(condition, message):
    if not condition:
        raise ValueError("mandatory scientific replay: " + message)


def git_bytes(ref, path):
    return subprocess.check_output(["git", "show", ref + ":" + str(path)], cwd=ROOT)


def digest_bytes(raw):
    return hashlib.sha256(raw).hexdigest()


def validate_request(value, candidate):
    expected = {"schema": "cybersand.material-closure-003.native-replay-request.v1", "protocol": PROTOCOL,
                "candidate_ref": FINAL, "botanical_control": BOTANICAL, "residency_control": EAGER,
                "phases": ["monumental", "residency", "largest"], "original_admission_changed": False}
    require(value == expected and value.get("original_admission_changed") is False and candidate == FINAL,
            "request changed the frozen source or original population")


def checked_observer(candidate, request):
    validate_request(json.loads(request.read_text()), candidate)
    head = compare.git("rev-parse", "HEAD")
    if "GITHUB_SHA" in os.environ:
        require(head == os.environ["GITHUB_SHA"], "observer checkout is not its exact hosted SHA")
    require(compare.git("rev-parse", candidate + "^{commit}") == candidate, "candidate is not one immutable commit")
    names = [*RETAINED, WORKFLOW.as_posix(), "tools/material_convergence/scientific_replay.py",
             "tools/material_convergence/scientific_replay_request.json", "tools/megaflora_performance/compare.py",
             "tools/megaflora_performance/preservation.py", "tools/megaflora_performance/woody_preservation.py",
             "tools/megaflora_performance/delivery_contract.py"]
    inputs = {}
    for name in names:
        raw = (ROOT / name).read_bytes()
        require(raw == git_bytes(head, name), "observer input changed after checkout: " + name)
        inputs[name] = digest_bytes(raw)
        if name in RETAINED:
            require(inputs[name] == RETAINED[name], "retained apparatus bytes changed: " + name)
    require(request.read_bytes() == git_bytes(head, "tools/material_convergence/scientific_replay_request.json"),
            "request is not the committed invocation")
    for name in ("tools/megaflora_performance/compare.py", "tools/megaflora_performance/preservation.py",
                 "tools/megaflora_performance/woody_preservation.py"):
        require(git_bytes(head, name) == git_bytes(FINAL, name), "retained shared controller changed: " + name)
    return {"source_commit": candidate, "source_tree": compare.git("rev-parse", candidate + "^{tree}"),
            "observer_commit": head, "observer_tree": compare.git("rev-parse", head + "^{tree}"),
            "execution_inputs": inputs, "request_sha256": compare.digest(request),
            "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
            "job": os.environ.get("GITHUB_JOB"), "physical_owner_acceptance": False,
            "original_admission_changed": False}


def fresh_builds(output, control, apparatus, staged_name, binary_name):
    sources = compare.stage_sources(output, control, ROOT, ROOT / apparatus,
                                    candidate_ref=FINAL, apparatus_path=Path(staged_name))
    binaries, builds = {}, {}
    for role, ref in (("control", control), ("candidate", FINAL)):
        require(sources[role]["inputs"] == custody.committed_inputs(ROOT, ref), "staged native inputs differ from Git")
        binaries[role], builds[role] = compare.build(output, role, "g++-13", False, [], sources[role],
                                                     apparatus=Path(staged_name), binary_name=binary_name)
    return sources, binaries, builds


def load_retained(name):
    path = ROOT / "tools/material_convergence/retained" / (name + ".py")
    spec = importlib.util.spec_from_file_location("retained_closure_" + name, path)
    module = importlib.util.module_from_spec(spec)
    before = list(sys.path)
    try:
        spec.loader.exec_module(module)
    finally:
        sys.path[:] = before
    return module


def monumental(output):
    woody_output = output / "woody"
    command = [sys.executable, str(ROOT / "tools/megaflora_performance/woody_preservation.py"),
               "--control-ref", BOTANICAL, "--candidate-ref", FINAL, "--output", str(woody_output),
               "--compiler", "g++-13", "--workers", "1"]
    process = compare.execute(command, output / "woody-controller.log", ROOT, timeout=18000)
    compare.write(output / "woody-controller-process.json", process)
    require(process["returncode"] == 0, "original woody population failed")
    woody = json.loads((woody_output / "report.json").read_text())
    require(woody["status"] == "passed" and woody["workers"] == 1 and woody["ticks"] == 32768
            and woody["selected_specimens"] == ["oak", "redwood", "banyan", "willow"], "woody coverage changed")
    timing_fields = {"native_seconds", "cumulative_tick_p50_ms", "cumulative_tick_p95_ms", "cumulative_tick_p99_ms"}
    census_pairs = 0
    for specimen in woody["specimens"]:
        require(specimen["historical_morphology_retained"] is True and specimen["comparison"]["snapshot_files"] == 21,
                "original monumental morphology or captures changed")
        for a, b in zip(specimen["observations"]["control"], specimen["observations"]["candidate"]):
            require({k: v for k, v in a.items() if k not in timing_fields} ==
                    {k: v for k, v in b.items() if k not in timing_fields}, "woody semantic census differs")
            census_pairs += 1
    require(census_pairs == 24 and len(woody["specimens"]) == 4, "woody census population incomplete")

    original = git_bytes(FINAL, GALLERY)
    require(original == git_bytes(BOTANICAL, GALLERY) and digest_bytes(original) == GALLERY_SHA,
            "original Megatransect gallery source changed")
    recipe = git_bytes(FINAL, RECIPE)
    require(digest_bytes(recipe) == RECIPE_SHA and recipe == git_bytes(BOTANICAL, RECIPE), "original authored recipe changed")
    stage = output / "megatransect-build"
    stage.mkdir()
    app = "native/bench/material_closure_megatransect.cpp"
    sources, binaries, builds = fresh_builds(stage, BOTANICAL, app, app, "gallery-observer")
    target = output / "megatransect"
    target.mkdir()
    (target / "apparatus.cpp").write_bytes((ROOT / app).read_bytes())
    (target / "authored.rects").write_bytes(recipe)
    (target / "original-gallery.cpp").write_bytes(original)
    binary_directory = output / "megatransect-binaries"
    binary_directory.mkdir()
    for role, binary in binaries.items():
        shutil.copy2(binary, binary_directory / ("gallery-" + role))
    preparation = {"status": "ready", "source": FINAL, "control": BOTANICAL, "source_inputs": sources,
                   "fixture": GALLERY, "fixture_sha256": GALLERY_SHA, "observer_sha256": RETAINED[app],
                   "recipe": RECIPE, "recipe_sha256": RECIPE_SHA, "ticks": 16384, "workers": 4,
                   "capture_ticks": [0, 64, 256, 1024, 4096, 8192, 16384], "builds": builds,
                   "physical_owner_acceptance": False,
                   "scope": "Fresh final-source replay of unchanged original native gallery and observer"}
    compare.write(target / "preparation.json", preparation)
    retained = load_retained("execute_megatransect")
    retained.ROOT, retained.OUT = output, target
    retained.RAW, retained.BIN = output / "megatransect-raw", binary_directory
    retained.main()
    result = json.loads((target / "report.json").read_text())
    require(result["status"] == "passed" and result["comparison"]["snapshot_files"] == 21
            and result["complete_census_pairs"] == 7, "Megatransect original comparison incomplete")
    return {"status": "passed", "woody_literal_pairs": 84, "woody_census_pairs": census_pairs,
            "megatransect_literal_pairs": 21, "megatransect_census_pairs": 7,
            "woody_process_watchdog_seconds": 1800, "megatransect_process_watchdog_seconds": 1800,
            "megatransect_capture_acknowledgement_seconds": 60,
            "megatransect_final_active_blocks": result["observations"]["candidate"]["censuses"][-1]["active_blocks"],
            "mature_dormancy_claimed_for_megatransect": False}


def validate_residency_rows(rows, generations, botanical, workers):
    phases = ["process-baseline"] + [phase for _ in range(generations)
               for phase in ("ordinary-resident", "botanical-resident", "cleared-live-world", "world-destroyed")]
    require([r["phase"] for r in rows] == phases, "residency phase population changed")
    for index, row in enumerate(rows):
        generation = 0 if index == 0 else (index - 1) // 4 + 1
        require(row["generation"] == generation and row["botanical_chunks"] == botanical
                and row["configured_workers"] == workers, "residency fixture changed")
        if row["phase"] in ("ordinary-resident", "botanical-resident"):
            require(row["resident_chunks"] == 512 and row["observed_workers"] == workers,
                    "original resident extent or actual worker population changed")
        if row["phase"] == "world-destroyed":
            require(row["process_threads"] == 1 and row["malloc_mapped_bytes"] == 0,
                    "observed World retirement changed")


def residency(output):
    stage = output / "build-inputs"
    stage.mkdir()
    app = "tools/material_convergence/probes/botanical_process_residency.cpp"
    sources, binaries, builds = fresh_builds(stage, EAGER, app, "native/bench/botanical_process_residency.cpp", "residency")
    compare.write(output / "source-build-custody.json", {"source_inputs": sources, "builds": builds})
    affinity = sorted(os.sched_getaffinity(0))[:4]
    require(len(affinity) == 4, "original four-worker residency population unsupported")
    executor = load_retained("largest_literal")
    executor.ROOT = ROOT
    rows_by_cohort, runs = {}, []
    for cohort, generations, botanical, workers in COHORTS:
        observations = []
        for sequence, role in enumerate(ORDER, 1):
            stem = f"{cohort}-{sequence:02d}-{role}"
            process_directory = output / stem
            process = executor.execute(["taskset", "-c", ",".join(map(str, affinity)), str(binaries[role]),
                                        str(generations), str(botanical), str(workers)], process_directory, 600)
            log = process_directory / "stdout.log"
            require(process["returncode"] == 0 and process["exit_kind"] == "natural", "original residency process failed")
            require((process_directory / "stderr.log").stat().st_size == 0, "residency emitted unexpected diagnostics")
            rows = [json.loads(line) for line in log.read_text().splitlines()]
            validate_residency_rows(rows, generations, botanical, workers)
            observations.append((role, rows))
            runs.append({"cohort": cohort, "sequence": sequence, "role": role, "process": process,
                         "world_lifetimes": generations, "raw_sha256": compare.digest(log)})
            compare.write(output / "process-progress.json", runs)
        reference = [(row["phase"], row["generation"], row["physical_hash"]) for row in observations[0][1]]
        require(all([(row["phase"], row["generation"], row["physical_hash"]) for row in rows] == reference
                    for _, rows in observations), "residency complete physical state differs")
        differences = {}
        for phase in ("ordinary-resident", "botanical-resident"):
            medians = {role: statistics.median(row["rss_bytes"] for actual, rows in observations if actual == role
                                               for row in rows if row["phase"] == phase) for role in ("control", "candidate")}
            differences[phase] = {"median_process_rss_bytes": medians,
                                  "control_minus_candidate_rss_bytes": medians["control"] - medians["candidate"]}
        rows_by_cohort[cohort] = {"all_physical_hashes_equal": True, "rss": differences}
    require(sum(run["world_lifetimes"] for run in runs) == 112, "original World lifetime count changed")
    return {"status": "passed", "world_lifetimes": 112, "runs": runs, "cohorts": rows_by_cohort,
            "process_watchdog_seconds": 600, "host_affinity": affinity,
            "scope": "Linux process RSS and allocator residency; storage estimates, live ownership and retained free arenas remain distinct"}


def largest(output):
    retained = load_retained("largest_literal")
    retained.ROOT = ROOT
    retained.CANDIDATE = FINAL
    retained.ROLES = {"control": BOTANICAL, "candidate": FINAL}
    retained.WORKFLOW = WORKFLOW
    inputs = output / "roles"
    inputs.mkdir()
    for role in ("control", "candidate"):
        require(retained.run_role(role, inputs / role) == 0, "original full largest functional process failed")
    require(retained.compare_roles(inputs, output / "comparison") == 0, "complete largest literal comparison failed")
    result = json.loads((output / "comparison/summary.json").read_text())
    require(result["status"] == "passed" and result["literal_pairs"] == 26
            and result["semantic_work_rows"] == 32768, "largest original exact population incomplete")
    return {"status": "passed", "literal_pairs": 26, "checkpoints": 13, "semantic_work_rows": 32768,
            "functional_process_watchdog_seconds": 3600, "post_restore_ticks": 64,
            "original_600_second_performance_gate_executed": False, "native_timing_measured": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--phase", choices=("monumental", "residency", "largest"), required=True)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--request", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--check-only", action="store_true")
    args = parser.parse_args()
    binding = checked_observer(args.candidate_ref, args.request)
    if args.check_only:
        print(json.dumps({"status": "source-checked-no-native-execution", **binding}))
        return
    output = args.output.resolve()
    require(not output.exists(), "evidence output must be new")
    output.mkdir(parents=True)
    report = {"schema": "cybersand.material-closure-003.mandatory-native-replay.v1", "protocol": PROTOCOL,
              "phase": args.phase, "status": "running", "platform": platform.platform(),
              "python": sys.version, "host_affinity": sorted(os.sched_getaffinity(0)), **binding}
    compare.write(output / "replay.json", report)
    (output / "cpuinfo.txt").write_bytes(Path("/proc/cpuinfo").read_bytes())
    (output / "meminfo-before.txt").write_bytes(Path("/proc/meminfo").read_bytes())
    try:
        require(shutil.which("g++-13") is not None, "original hosted compiler unavailable")
        report["compiler"] = subprocess.check_output(["g++-13", "--version"], text=True)
        report["result"] = {"monumental": monumental, "residency": residency, "largest": largest}[args.phase](output)
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(output / "replay.json", report)
        inventory = {p.relative_to(output).as_posix(): {"bytes": p.stat().st_size, "sha256": compare.digest(p)}
                     for p in sorted(output.rglob("*")) if p.is_file() and p.name != "replay-inventory.json"}
        compare.write(output / "replay-inventory.json", inventory)


if __name__ == "__main__":
    main()
