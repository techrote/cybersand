#!/usr/bin/env python3
"""Opt-in, leased publication of four qualified runtime paths to the Draft branch.

This helper authenticates and stages evidence-bound files. It never pushes,
merges, promotes Ready, or changes owner acceptance. The workflow owns the
single-parent branch commit under an unchanged source-HEAD lease.
"""
from __future__ import annotations

import argparse
from importlib.util import module_from_spec, spec_from_file_location
import json
import math
import os
from pathlib import Path
import shutil
import re

import qualification as renaissance
import package as evaluator

custody = renaissance.custody
ROOT = Path(__file__).resolve().parents[2]
BRANCH = "integration/material-renaissance-001"
WORKFLOW = ".github/workflows/material-renaissance.yml"
REQUEST = ".github/material-renaissance-run.json"
EVIDENCE = "docs/audits/2026-11-30-material-renaissance-source-transition.md"
REQUEST_VALUE = {
    "schema": "cybersand.material-renaissance.run-request", "schema_version": 1,
    "mission": "MATERIAL-RENAISSANCE-001", "intent": "qualify-source-matched-material-renaissance",
    "disposition": "Draft/HOLD", "canonical_defaults_changed": True,
}

# Private reuse keeps the existing audition publisher and its accepted contract
# unchanged. Binary-format, native-input, same-run and staged-LFS checks remain
# the existing helpers; this route supplies its own branch and evidence scope.
_spec = spec_from_file_location("_renaissance_publication_base", ROOT / "tools/ci/material_audition_publication.py")
base = module_from_spec(_spec)
_spec.loader.exec_module(base)
engine = base.engine
engine.BUILD_EXACT = (engine.BUILD_EXACT - {base.WORKFLOW, base.REQUEST, base.EVIDENCE}) | {
    WORKFLOW, REQUEST, EVIDENCE, "native/bench/material_renaissance.cpp",
    "tools/material_renaissance/qualification.py", "tools/material_renaissance/package.py",
    "tools/material_renaissance/publication.py", "tools/material_renaissance/test_publication.py",
    "tools/material_renaissance/benchmark.py", "tools/material_renaissance/test_benchmark.py",
    "tools/material_renaissance/test_delivery.py", "tools/material_catalogue/compatibility.py",
    "tools/ci/test_material_audition_texture_imports.py", evaluator.OWNER_GUIDE,
}
base.ROOT = engine.ROOT = ROOT
base.BRANCH = engine.BRANCH = BRANCH
base.WORKFLOW = engine.WORKFLOW = WORKFLOW
base.REQUEST = engine.REQUEST = REQUEST
base.EVIDENCE = EVIDENCE
engine.git = lambda *args: custody.git(ROOT, *args)


def validate_request(request: object, *, publication: bool = False) -> bool:
    custody.require(isinstance(request, dict) and
        set(request) == set(REQUEST_VALUE) | {"request_sequence", "publish_runtimes"},
        "Unexpected Renaissance run-request fields")
    custody.require(all(type(request.get(key)) is type(value) and request[key] == value
                        for key, value in REQUEST_VALUE.items()),
                    "Run request must preserve the material mission and Draft/HOLD disposition")
    custody.require(type(request["request_sequence"]) is int and request["request_sequence"] > 0 and
                    type(request["publish_runtimes"]) is bool, "Request sequence/opt-in must be explicitly typed")
    enabled = request["publish_runtimes"]
    custody.require(not publication or enabled, "Runtime publication is not explicitly enabled")
    return enabled


def request_enabled(source: str) -> bool:
    path = ROOT / REQUEST
    if not path.exists():
        return False  # Workflow dispatch can qualify without publishing.
    custody.require(path.is_file() and not path.is_symlink(), "Run request must be a regular file")
    raw = path.read_bytes().replace(b"\r\n", b"\n")
    custody.require(custody.git(ROOT, "show", source + ":" + REQUEST) == raw,
                    "Run request differs from the qualified source commit")
    return validate_request(json.loads(raw))


def check_source(source: str) -> dict:
    context = engine.context(source)
    custody.require(request_enabled(source), "Runtime publication is not explicitly enabled")
    remote = custody.git(ROOT, "ls-remote", "--exit-code", "origin", "refs/heads/" + BRANCH).decode().strip()
    custody.require(remote == source + "\trefs/heads/" + BRANCH,
                    "Draft branch changed after source selection; refuse stale publication")
    return context


def verify_native(build_directory: Path, evidence: Path, candidate: dict, *, sanitizers: bool) -> dict:
    build = json.loads((build_directory / "native-build.json").read_text())
    report = json.loads((evidence / "native-execution.json").read_text())
    custody.require(build.get("schema") == "cybersand.material-renaissance.native-build" and
        build.get("status") == "built-not-executed" and build.get("sanitizers") is sanitizers and
        build.get("platform") == candidate["platform"] and
        all(build.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_inputs")),
        "Native tests were not built from the qualified candidate")
    custody.require(report.get("schema") == "cybersand.material-renaissance.native-execution" and
        report.get("status") == "passed" and report.get("platform") == candidate["platform"] and
        all(report.get(key) == candidate[key] for key in ("source_commit", "source_tree")) and
        report.get("build_sha256") == custody.sha(build_directory / "native-build.json"),
        "Native execution is stale, failed, or from another target OS")
    renaissance.verify_inventory(evidence, report.get("files_sha256"))
    built, executed = build.get("tests", []), report.get("tests", [])
    for rows in (built, executed):
        custody.require(len(rows) == len(renaissance.NATIVE_TESTS) and
                        {row.get("name") for row in rows} == set(renaissance.NATIVE_TESTS),
                        "Native qualification omitted or duplicated a material lane")
    built_by_name = {row["name"]: row for row in built}
    markers = {
        "test_material_renaissance_quality": r"^MATERIAL-RENAISSANCE-001 quality controls PASS$",
        "test_material_renaissance_exotic": r"^PASS MATERIAL-RENAISSANCE-001 exotic contracts assertions=[1-9][0-9]*$",
        "test_material_renaissance_living": r"^MATERIAL_RENAISSANCE_LIVING: PASS assertions=[1-9][0-9]*$",
        "test_material_renaissance_persistence": r"^RENAISSANCE_PERSISTENCE_PASS assertions=[1-9][0-9]*$",
    }
    for row in executed:
        name = row["name"]
        source = ROOT / "native/tests" / (name + ".cpp")
        original = built_by_name[name]
        custody.require(original.get("source_sha256") == renaissance.source_text_sha(source) and
                        isinstance(row.get("binary_sha256"), str) and re.fullmatch(r"[0-9a-f]{64}", row["binary_sha256"]) and
                        row.get("binary_sha256") == original.get("binary_sha256"),
                        "Native test source or executed binary identity differs")
        build_receipt = original.get("build", {})
        custody.require(build_receipt.get("status") == "passed" and type(build_receipt.get("exit_code")) is int and build_receipt["exit_code"] == 0 and
                        build_receipt == json.loads((build_directory / (name + ".build.receipt.json")).read_text()) and
                        build_receipt.get("log_sha256") == custody.sha(build_directory / (name + ".build.log")) and
                        ("-fsanitize=address,undefined" in build_receipt.get("command", [])) is sanitizers,
                        "Native build or sanitizer configuration did not pass")
        receipt = json.loads((evidence / (name + ".receipt.json")).read_text())
        log = evidence / (name + ".log")
        custody.require(receipt == {key: value for key, value in row.items() if key not in ("name", "binary_sha256")} and
                        receipt.get("status") == "passed" and type(receipt.get("exit_code")) is int and receipt["exit_code"] == 0 and
                        receipt.get("log_sha256") == custody.sha(log), "Original native process receipt disagrees")
        text = log.read_text(encoding="utf-8", errors="replace")
        custody.require(not custody.ERRORS.search(text) and "ERROR: AddressSanitizer" not in text and
                        "runtime error:" not in text and len(re.findall(markers[name], text, re.M)) == 1,
                        "Native execution lacks its unique positive completion or contains a diagnostic failure")
    return report


def retained_manifest(source: str, platform: str, candidate_directory: Path, evidence: Path,
                      graphical: Path | None = None) -> tuple[dict, dict]:
    candidate = custody.verify(ROOT, candidate_directory, platform)
    base.validate_candidate_context(candidate, source, platform)
    audition = evaluator.base.verified_execution(evidence / "audition", candidate, graphical=platform == "windows", platform=platform,
                                                 additional_frames=renaissance.SCENES)
    renaissance.verify_execution(evidence / "renaissance", candidate, platform == "windows", audition["godot_sha256"])
    if graphical is not None:
        evaluator.base.verified_execution(graphical / "audition", candidate, graphical=True, platform=platform,
                                         godot_digest=audition["godot_sha256"], additional_frames=renaissance.SCENES)
        renaissance.verify_execution(graphical / "renaissance", candidate, True, audition["godot_sha256"])
    presentation = (graphical if graphical is not None else evidence) / "presentation"
    renaissance.verify_presentation(presentation, candidate, audition["godot_sha256"])
    binary = candidate_directory / Path(engine.RUNTIMES[platform]).name
    identity = engine.runtime_identity(binary, platform)
    custody.require(identity["sha256"] == candidate["native_sha256"], "Qualified runtime changed")
    inputs = engine.input_ledgers(source)
    custody.require(inputs["source_inputs"] == candidate["native_inputs"], "Native input ledgers disagree")
    result = engine.context(source) | inputs | identity | {
        "schema_version": 1, "platform": platform, "status": "validated-development-runtime",
        "build_attempt": candidate["run_attempt"], "validated_platform": platform + " x86_64 / real graphical Godot 4.7",
        "godot_version": custody.VERSION, "evidence": EVIDENCE,
        "toolchain": (candidate_directory / "toolchain.txt").read_text(encoding="utf-8"),
        "candidate_manifest_sha256": custody.sha(candidate_directory / custody.MANIFEST),
        "validation_sha256": custody.sha(evidence / "renaissance/execution.json"),
        "audition_validation_sha256": custody.sha(evidence / "audition/execution.json"),
        "presentation_validation_sha256": custody.sha(presentation / "presentation.json"),
        "qualification_cases": [row[0] for row in custody.CASES] + ["material_renaissance_test"],
        "acceptance": "Source-bound native, Workbench, four-scene and extracted Windows qualification; physical owner acceptance remains pending.",
        "canonical_defaults_changed": True, "disposition": "Draft/HOLD", "physical_owner_acceptance": "OWNER-PENDING",
    }
    if graphical is not None:
        result["graphical_validation_sha256"] = custody.sha(graphical / "renaissance/execution.json")
    return result, candidate


def verify_performance(path: Path, source: str) -> dict:
    """Re-reduce the registered matrix from its original native intervals."""
    import benchmark
    report = json.loads(path.read_text())
    config = report.get("configuration", {})
    registration = report.get("registration", {})
    custody.require(report.get("schema") == "cybersand.material-renaissance.performance.v1" and
        report.get("completed") is True and report.get("baseline_source") == benchmark.BASELINE_SOURCE and
        report.get("candidate_source") == source and
        isinstance(report.get("compiler_description"), str) and bool(report["compiler_description"].strip()) and
        not report["compiler_description"].startswith("unrecorded"),
        "Performance report is incomplete or belongs to another source")
    custody.require(config.get("sizes") == [512, 1024, 2048] and config.get("workers") == [1, 4] and
        all(type(config.get(key)) is int for key in ("repeats", "ticks", "sparse_ticks", "warmup", "mature_warmup", "seed")) and
        config["repeats"] >= 3 and config["ticks"] >= 128 and config["sparse_ticks"] >= 4096 and
        config["warmup"] == 32 and config["mature_warmup"] >= 1024 and config["seed"] == 807 and
        registration.get("minimum_median_throughput_retention") == benchmark.MINIMUM_RETENTION == 0.95 and
        registration.get("tail_review_ratio") == benchmark.TAIL_REVIEW_RATIO == 1.10,
        "Registered material performance coverage or thresholds changed")
    raw = [json.loads(line) for line in path.with_suffix(".runs.jsonl").read_text().splitlines() if line.strip()]
    expected = []
    for scene in benchmark.UNCHANGED + benchmark.NEW:
        for side in config["sizes"]:
            for workers in config["workers"]:
                for repeat in range(config["repeats"]):
                    roles = (("baseline", "candidate") if repeat % 2 == 0 else ("candidate", "baseline")) if scene in benchmark.UNCHANGED else ("candidate",)
                    expected.extend((scene, side, workers, repeat, role) for role in roles)
    observed = [(row.get("scene"), row.get("side"), row.get("workers"), row.get("repeat"), row.get("role")) for row in raw]
    custody.require(observed == expected, "Original performance rows omit, duplicate or reorder registered paired work")
    for row in raw:
        ticks = config["sparse_ticks"] if row["scene"] == "sparse_rest" else config["ticks"]
        warmup = config["mature_warmup"] if row["scene"] == "mature_ecology" else config["warmup"]
        intervals = row.get("tick_ms", [])
        custody.require(type(row.get("semantic_ticks")) is int and row["semantic_ticks"] == ticks and
            all(type(row.get(key)) is int for key in ("side", "workers", "repeat", "first_tick", "last_tick", "warmup_ticks", "seed")) and
            row.get("first_tick") == warmup and row.get("last_tick") == warmup + ticks and
            row.get("warmup_ticks") == warmup and row.get("seed") == config["seed"] and
            isinstance(intervals, list) and len(intervals) == ticks and
            all(type(value) in (int, float) and math.isfinite(value) and value >= 0 for value in intervals),
            "Original intervals do not cover the requested semantic work")
        total = sum(intervals)
        custody.require(total > 0 and math.isclose(row.get("elapsed_ms", -1), total, rel_tol=1e-9, abs_tol=1e-9) and
            math.isclose(row.get("ticks_per_second", -1), 1000 * ticks / total, rel_tol=1e-9),
            "Performance throughput disagrees with original completed tick intervals")
        ordered = sorted(intervals)
        for key, fraction in (("median_tick_ms", 0.5), ("p95_tick_ms", 0.95), ("p99_tick_ms", 0.99)):
            custody.require(math.isclose(row.get(key, -1), ordered[math.ceil(fraction * ticks) - 1], rel_tol=1e-9, abs_tol=1e-9),
                            "Performance tail or median disagrees with original intervals")
        custody.require(math.isclose(row.get("maximum_tick_ms", -1), ordered[-1], rel_tol=1e-9, abs_tol=1e-9),
                        "Maximum tick time disagrees with original intervals")
        custody.require(all(isinstance(row.get(key), str) and re.fullmatch(r"[0-9a-f]{64}", row[key])
                            for key in ("setup_tuple_digest", "final_tuple_digest")), "Missing exact physical tuple digests")
    reduced = [benchmark.reduce_group(scene, side, workers,
        [row for row in raw if (row["scene"], row["side"], row["workers"]) == (scene, side, workers)])
        for scene in benchmark.UNCHANGED + benchmark.NEW for side in config["sizes"] for workers in config["workers"]]
    custody.require(reduced == report.get("groups"), "Performance summary does not reproduce from original measurements")
    unchanged = [row for row in reduced if row["unchanged_default_workload"]]
    parity = [{"scene": scene, "side": side, "pass": len({row["candidate"]["final_tuple_digest"]
              for row in reduced if row["scene"] == scene and row["side"] == side}) == 1}
              for scene in benchmark.UNCHANGED + benchmark.NEW for side in config["sizes"]]
    hard_pass = (all(row[role]["deterministic_repeat_digests"] for row in reduced
                     for role in ("baseline", "candidate") if role in row) and all(row["pass"] for row in parity) and
                 all(row["median_throughput_gate_pass"] and row["tuple_identity_pass"] for row in unchanged))
    tail_review = any(row["tail_review_required"] for row in unchanged)
    disposition = ("HOLD_FOR_TAIL_REVIEW" if tail_review else "NUMERIC_GATES_PASS") if hard_pass else "GATE_FAILURE_OR_INCOMPLETE_COVERAGE"
    custody.require(report.get("registered_coverage_complete") is True and
        report.get("candidate_worker_parity") == parity and report.get("mandatory_numeric_and_identity_gates_pass") is hard_pass and
        report.get("tail_review_required") is tail_review and report.get("disposition") == disposition,
        "Performance disposition hides a coverage, identity, throughput or tail result")
    custody.require(hard_pass, "Registered 5 percent throughput or exact identity gate failed")
    return report


def performance_status(source: str, directory: Path, job_result: str) -> dict:
    """Preserve a failed/performance-HOLD result alongside a usable evaluator."""
    custody.require(re.fullmatch(r"[0-9a-f]{40}", source) is not None and
                    job_result in ("success", "failure", "cancelled", "skipped"), "Invalid workflow performance context")
    result = {"schema": "cybersand.material-renaissance.performance-status", "source_commit": source,
              "workflow_run_id": os.environ.get("GITHUB_RUN_ID", "local"),
              "workflow_job_result": job_result, "minimum_throughput_retention": 0.95,
              "owner_acceptance": "PENDING", "runtime_publication_eligible": False,
              "disposition": "HOLD_PERFORMANCE_GATE", "files_sha256": renaissance.inventory(directory, ()) if directory.exists() else {}}
    try:
        report = verify_performance(directory / "performance.json", source)
        custody.require(job_result == "success", "The mandatory performance job did not succeed")
        result["disposition"] = report["disposition"]
        result["runtime_publication_eligible"] = not report["tail_review_required"]
        result["tail_review_required"] = report["tail_review_required"]
    except Exception as error:
        result["reason"] = str(error)
    return result


def stage(args: argparse.Namespace) -> None:
    check_source(args.source_sha)
    custody.require(not custody.git(ROOT, "diff", "--cached", "--name-only").strip(), "Publication requires an initially empty index")
    custody.git(ROOT, "diff", "--exit-code", "HEAD", "--", *engine.RUNTIMES.values(), *engine.MANIFESTS.values())
    linux_candidate = args.linux_bundle / "build/renaissance-linux"
    linux_evidence = args.linux_bundle / "evidence"
    linux_manifest, linux = retained_manifest(args.source_sha, "linux", linux_candidate,
                                             linux_evidence / "headless", linux_evidence / "graphical")
    windows_manifest, windows = retained_manifest(args.source_sha, "windows", args.windows_candidate,
                                                 args.windows_evidence / "windows")
    base.native_completion(linux_evidence / "native-profile.log")
    base.native_completion(linux_evidence / "native-profile-sanitized.log")
    verify_native(args.source_bundle / "build/renaissance-native", args.source_bundle / "evidence/native", linux, sanitizers=False)
    verify_native(args.source_bundle / "build/renaissance-sanitized", args.source_bundle / "evidence/sanitized", linux, sanitizers=True)
    verify_native(args.windows_candidate / "native", args.windows_evidence / "windows-renaissance-native", windows, sanitizers=False)
    base.verified_windows_probe(args.windows_candidate, args.windows_evidence / "windows-native", windows)
    performance = verify_performance(args.performance / "performance.json", args.source_sha)
    custody.require(not performance["tail_review_required"],
                    "Performance tails still require review; retain Draft/HOLD artifacts without runtime publication")
    evaluator.verify_archive_execution(args.windows_evidence / "relocated-package", args.windows_archive, windows,
                                       custody.sha(args.windows_candidate / custody.MANIFEST),
                                       source_execution=args.windows_evidence / "windows")
    for platform, manifest in (("linux", linux_manifest), ("windows", windows_manifest)):
        manifest.update(
            windows_package_execution_sha256=custody.sha(args.windows_evidence / "relocated-package/package-execution.json"),
            windows_native_execution_sha256=custody.sha(args.windows_evidence / "windows-renaissance-native/native-execution.json"),
            linux_native_execution_sha256=custody.sha(args.source_bundle / "evidence/native/native-execution.json"),
            linux_sanitizer_execution_sha256=custody.sha(args.source_bundle / "evidence/sanitized/native-execution.json"),
            material_performance_sha256=custody.sha(args.performance / "performance.json"),
            material_performance_runs_sha256=custody.sha(args.performance / "performance.runs.jsonl"),
            performance_disposition=performance["disposition"])
        candidate = linux_candidate if platform == "linux" else args.windows_candidate
        shutil.copyfile(candidate / Path(engine.RUNTIMES[platform]).name, ROOT / engine.RUNTIMES[platform])
        custody.write(ROOT / engine.MANIFESTS[platform], manifest)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("request-enabled", "check-source", "stage", "check-index", "performance-status"))
    parser.add_argument("--source-sha", required=True)
    for name in ("linux-bundle", "source-bundle", "performance", "windows-candidate", "windows-evidence", "windows-archive"):
        parser.add_argument("--" + name, type=Path)
    parser.add_argument("--job-result", choices=("success", "failure", "cancelled", "skipped"))
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.command == "request-enabled":
        print("enabled=" + str(request_enabled(args.source_sha)).lower())
        print("attempt=" + os.environ.get("GITHUB_RUN_ATTEMPT", "local"))
        return 0
    if args.command == "performance-status":
        custody.require(args.performance is not None and args.job_result is not None and args.output is not None,
                        "Performance status needs original evidence, job result and output")
        custody.require(not args.output.exists(), "Choose a fresh performance-status receipt")
        custody.write(args.output, performance_status(args.source_sha, args.performance, args.job_result))
        return 0
    if args.command == "stage":
        custody.require(all(getattr(args, key) is not None for key in
            ("linux_bundle", "source_bundle", "performance", "windows_candidate", "windows_evidence", "windows_archive")),
            "Missing source-bound runtime/evidence bundle")
        stage(args)
    else:
        check_source(args.source_sha)
        if args.command == "check-index":
            engine.check_index(args)
    print(json.dumps({"status": "passed", "command": args.command, "source_commit": args.source_sha,
                      "disposition": "Draft/HOLD"}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
