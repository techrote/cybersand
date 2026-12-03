#!/usr/bin/env python3
"""Authenticate a cumulative candidate before scoped Draft runtime publication.

This successor does not modify a predecessor publisher, grant admission from a
green subset, or publish anything itself. The integration workflow must collect
exact-attempt evidence, retain failures, and own the final leased fast-forward.
"""
from __future__ import annotations

import argparse
import hashlib
from importlib.util import module_from_spec, spec_from_file_location
import json
import math
import os
from pathlib import Path, PureWindowsPath
import re
import shutil
import statistics
import sys
import tempfile
import zipfile
import publication_scope

ROOT = Path(__file__).resolve().parents[2]
LEGACY_BRANCH = "integration/material-renaissance-convergence-002"
CLOSURE_BRANCH = "integration/material-renaissance-performance-closure-004"
# The successor is an explicit source-lease route. Unrecognised refs still fail
# the original engine context; no arbitrary branch or workflow override exists.
BRANCH = CLOSURE_BRANCH if os.environ.get("GITHUB_REF") == "refs/heads/" + CLOSURE_BRANCH else LEGACY_BRANCH
WORKFLOW = (".github/workflows/material-performance-closure-004.yml" if BRANCH == CLOSURE_BRANCH
            else ".github/workflows/megaflora-performance-001.yml")
REQUEST = ".github/material-convergence-publication.json"
EVIDENCE = ("docs/audits/material-renaissance-performance-closure-004/runtime-publication-contract.md"
            if BRANCH == CLOSURE_BRANCH else "docs/audits/material-renaissance-convergence-002/runtime-publication.md")
REQUEST_VALUE = {
    "schema": "cybersand.material-convergence.publication-request.v1",
    "mission": ("MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004" if BRANCH == CLOSURE_BRANCH
                else "MATERIAL-RENAISSANCE-CONVERGENCE-002"),
    "intent": "publish-qualified-cumulative-development-runtimes",
    "disposition": "Draft/HOLD", "physical_owner_acceptance": "PENDING",
}


def private_module(name: str, relative: str, aliases: dict | None = None):
    """Retained tools have colliding short module names; bind exact validators."""
    aliases = aliases or {}
    saved = {key: sys.modules.get(key) for key in aliases}
    old_path = sys.path[:]
    try:
        sys.path[:0] = [str(ROOT / "tools/ci"), str(ROOT / "tools")]
        sys.modules.update(aliases)
        spec = spec_from_file_location("_material_convergence_" + name, ROOT / relative)
        assert spec is not None and spec.loader is not None
        module = module_from_spec(spec)
        sys.modules[spec.name] = module
        spec.loader.exec_module(module)
        return module
    finally:
        sys.path[:] = old_path
        for key, value in saved.items():
            if value is None:
                sys.modules.pop(key, None)
            else:
                sys.modules[key] = value


base = private_module("publication_base", "tools/ci/material_audition_publication.py")
engine, custody = base.engine, base.qualification
renaissance = private_module("renaissance", "tools/material_renaissance_002/qualification.py")
performance_status = private_module("performance_status", "tools/material_renaissance_002/performance_status.py")
captures = private_module("captures", "tools/material_renaissance_002/audition_contract.py")
renaissance_package = private_module("renaissance_package", "tools/material_renaissance_002/package.py", {
    "qualification": renaissance, "performance_status": performance_status, "audition_contract": captures,
})
compare = private_module("compare", "tools/megaflora_performance/compare.py")
timing = private_module("timing", "tools/megaflora_performance/timing.py", {"compare": compare})
delivery_contract = private_module("delivery_contract", "tools/megaflora_performance/delivery_contract.py", {"compare": compare})
app = private_module("app", "tools/megaflora_performance/app.py")
botanical = app.botanical
evaluator = private_module("evaluator", "tools/megaflora_performance/package.py", {
    "timing": timing, "delivery_contract": delivery_contract, "app": app,
})
atlas = private_module("atlas", "tools/megaflora_performance/atlas.py", {"compare": compare, "timing": timing})
review = private_module("review", "tools/megaflora_performance/review.py", {
    "compare": compare, "timing": timing, "atlas": atlas, "delivery_contract": delivery_contract,
})

# These are private copies of the lower-level engine. The existing #813
# publisher, its branch, and its narrower acceptance contract remain unchanged.
engine.BUILD_EXACT = (engine.BUILD_EXACT - {base.WORKFLOW, base.REQUEST, base.EVIDENCE}) | {
    WORKFLOW, REQUEST, EVIDENCE, "native/bench/material_renaissance.cpp",
    "native/bench/megaflora_scale.cpp", "native/bench/megaflora_performance_compare.cpp",
    "tools/material_convergence/publication.py", "tools/material_convergence/admission.py",
    "tools/material_convergence/test_publication.py",
}
base.ROOT = engine.ROOT = ROOT
base.BRANCH = engine.BRANCH = BRANCH
base.WORKFLOW = engine.WORKFLOW = WORKFLOW
base.REQUEST = engine.REQUEST = REQUEST
base.EVIDENCE = engine.EVIDENCE = EVIDENCE
engine.git = lambda *args: custody.git(ROOT, *args)


def read(path: Path) -> dict:
    custody.require(path.is_file() and not path.is_symlink(), "Missing or aliased receipt: " + str(path))
    value = json.loads(path.read_text(encoding="utf-8"))
    custody.require(isinstance(value, dict), "Receipt must be an object: " + str(path))
    return value


def allowed_paths() -> frozenset[str]:
    return publication_scope.paths("refs/heads/" + BRANCH)


def reciprocal_files(source: str, commit: str = "") -> dict:
    """Recheck actual CLI bytes, source binding and their exact Git pointers."""
    checker = private_module("reciprocal_binding", "tools/ci/check_swarm_runtime.py")
    report = checker.check(ROOT, require_materialized=True)
    custody.require(report.get("status") == "passed", "Source-matched Reciprocal checkout failed: " + str(report))
    result = {}
    for target, relative in publication_scope.RECIPROCAL_RUNTIMES.items():
        binding_path = publication_scope.RECIPROCAL_BINDINGS[target]
        binding = read(ROOT / binding_path)
        custody.require(binding.get("source") == binding.get("source_commit") == binding.get("build_commit") == source and
                        binding.get("source_tree") == custody.git(ROOT, "rev-parse", source + "^{tree}").decode().strip(),
                        "Reciprocal binding belongs to another qualified source")
        pointer = custody.git(ROOT, "show", commit + ":" + relative)
        match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
        custody.require(match is not None and match[1].decode() == binding["sha256"] and
                        int(match[2]) == binding["bytes"], "Reciprocal pointer differs from verified native bytes")
        custody.require(custody.git(ROOT, "show", commit + ":" + binding_path) == (ROOT / binding_path).read_bytes(),
                        "Reciprocal binding differs from committed or staged bytes")
        result[target] = {"artifact": relative, "sha256": binding["sha256"], "bytes": binding["bytes"],
                          "binding_sha256": custody.sha(ROOT / binding_path)}
    return result


def check_index(args: argparse.Namespace) -> None:
    if BRANCH != CLOSURE_BRANCH:
        engine.check_index(args)
        return
    # The successor has a separately reviewed eight-path contract. The original
    # four-path engine and every other programme's publisher remain unchanged.
    engine.context(args.source_sha)
    allowed = allowed_paths()
    changed = set(custody.git(ROOT, "diff", "--cached", "--name-only", "-z").decode().split("\0")) - {""}
    custody.require(changed == allowed, "Performance closure requires exactly its eight runtime and binding paths")
    for relative in sorted(allowed):
        entries = custody.git(ROOT, "ls-files", "--stage", "--", relative).decode().splitlines()
        mode = "100755" if relative == publication_scope.RECIPROCAL_RUNTIMES["linux"] else "100644"
        custody.require(len(entries) == 1 and entries[0].startswith(mode + " ") and
                        entries[0].endswith(" 0\t" + relative), "Publication path is not a regular stage-zero file")
    for target, relative in engine.RUNTIMES.items():
        manifest_path = engine.MANIFESTS[target]
        raw = (ROOT / manifest_path).read_bytes()
        custody.require(custody.git(ROOT, "show", ":" + manifest_path) == raw, "Staged native manifest changed")
        manifest, identity = json.loads(raw), engine.runtime_identity(ROOT / relative, target)
        match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n",
                             custody.git(ROOT, "show", ":" + relative))
        custody.require(match is not None and match[1].decode() == identity["sha256"] and
                        int(match[2]) == identity["size"], "Staged native LFS object differs")
        custody.require(all(manifest.get(key) == value for key, value in identity.items()) and
                        manifest.get("source_commit") == args.source_sha and
                        manifest.get("status") == "validated-development-runtime", "Native manifest is stale or unqualified")
    reciprocal_files(args.source_sha)


def validate_request(value: object, *, publication: bool = False) -> bool:
    custody.require(isinstance(value, dict) and set(value) == set(REQUEST_VALUE) | {"request_sequence", "publish_runtimes"},
                    "Unexpected cumulative publication request fields")
    custody.require(all(type(value.get(key)) is type(expected) and value[key] == expected
                        for key, expected in REQUEST_VALUE.items()), "Publication mission or Draft/HOLD disposition changed")
    custody.require(type(value["request_sequence"]) is int and value["request_sequence"] > 0 and
                    type(value["publish_runtimes"]) is bool, "Publication needs a typed sequence and explicit opt-in")
    custody.require(not publication or value["publish_runtimes"], "Cumulative runtime publication is not enabled")
    return value["publish_runtimes"]


def request_enabled(source: str) -> bool:
    path = ROOT / REQUEST
    if not path.exists():
        return False
    value = read(path)
    custody.require(path.read_bytes().replace(b"\r\n", b"\n") == custody.git(ROOT, "show", source + ":" + REQUEST),
                    "Publication request differs from the qualified source")
    return validate_request(value)


def check_source(source: str) -> dict:
    context = engine.context(source)
    custody.require(request_enabled(source), "Cumulative runtime publication is not explicitly enabled")
    remote = custody.git(ROOT, "ls-remote", "--exit-code", "origin", "refs/heads/" + BRANCH).decode().strip()
    custody.require(remote == source + "\trefs/heads/" + BRANCH,
                    "Integration branch changed after qualification; refuse stale runtime publication")
    return context


def verify_admission(value: dict, source: str, snapshots: list[dict], findings: list[dict],
                     extended_forest: dict | None = None) -> dict:
    admission = private_module("admission", "tools/material_convergence/admission.py")
    expected = admission.build_register(source, snapshots, findings, extended_forest=extended_forest)
    custody.require(value == expected, "Admission register does not reproduce from its exact-attempt snapshots")
    custody.require(value["hosted_execution_gates_passed"] is True and not value["blocking_requirements"],
                    "Mandatory cumulative qualification remains failed, incomplete, skipped, invalid or unsupported")
    run_id, attempt = os.environ.get("GITHUB_RUN_ID", ""), os.environ.get("GITHUB_RUN_ATTEMPT", "")
    custody.require(run_id.isdecimal() and attempt.isdecimal() and int(attempt) > 0, "Missing publisher workflow identity")
    for row in value["requirements"]:
        if row["id"] not in {gate.key for gate in admission.GATES}:
            continue
        observation = row["selected_observation"]
        custody.require(observation["run_id"] == int(run_id) and 0 < observation["run_attempt"] <= int(attempt),
                        "Publication requires this run's authenticated producer attempt: " + row["id"])
        custody.require(all(isinstance(item.get("digest"), str) and
                            re.fullmatch(r"sha256:[0-9a-f]{64}", item["digest"]) for item in observation["artifacts"]),
                        "Publication requires the authenticated artifact digest: " + row["id"])
    return value


def verify_process(directory: Path, stem: str, recorded: dict, timeout: int | None = None) -> dict:
    receipt = read(directory / (stem + ".receipt.json"))
    log = directory / (stem + ".log")
    custody.require(receipt == recorded and receipt.get("status") == "passed" and
                    type(receipt.get("exit_code")) is int and receipt["exit_code"] == 0 and
                    type(receipt.get("process_id")) is int and receipt["process_id"] > 0 and
                    type(receipt.get("elapsed_seconds")) in (int, float) and
                    math.isfinite(receipt["elapsed_seconds"]) and receipt["elapsed_seconds"] >= 0 and
                    (timeout is None or receipt.get("timeout_seconds") == timeout),
                    "Missing complete natural-exit process receipt: " + stem)
    custody.require(log.is_file() and not log.is_symlink() and receipt.get("log_sha256") == custody.sha(log) and
                    not custody.ERRORS.search(log.read_text(encoding="utf-8", errors="replace")),
                    "Original process log changed or failed: " + stem)
    return receipt


NATIVE_MARKERS = {
    "test_material_renaissance_quality": r"^MATERIAL-RENAISSANCE-001 quality controls PASS$",
    "test_material_renaissance_exotic": r"^PASS MATERIAL-RENAISSANCE-001 exotic contracts assertions=[1-9][0-9]*$",
    "test_material_renaissance_living": r"^MATERIAL_RENAISSANCE_LIVING: PASS assertions=[1-9][0-9]*$",
    "test_material_renaissance_persistence": r"^RENAISSANCE_PERSISTENCE_PASS assertions=[1-9][0-9]*$",
    "material_renaissance002_artistic_tests": r"^PASS MATERIAL-RENAISSANCE-002 artistic assertions=[1-9][0-9]*$",
    "material_renaissance002_living_tests": r"^MATERIAL_RENAISSANCE002_LIVING: PASS assertions=[1-9][0-9]*$",
}


def verify_native(build_directory: Path, evidence: Path, candidate: dict, *, sanitizers: bool) -> dict:
    build, report = read(build_directory / "native-build.json"), read(evidence / "native-execution.json")
    custody.require(build.get("schema") == "cybersand.material-renaissance.native-build" and
                    build.get("status") == "built-not-executed" and build.get("sanitizers") is sanitizers and
                    build.get("platform") == candidate["platform"] and
                    all(build.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_inputs")),
                    "Cumulative native build belongs to another candidate or configuration")
    custody.require(report.get("schema") == "cybersand.material-renaissance.native-execution" and
                    report.get("status") == "passed" and report.get("platform") == candidate["platform"] and
                    all(report.get(key) == candidate[key] for key in ("source_commit", "source_tree")) and
                    report.get("build_sha256") == custody.sha(build_directory / "native-build.json") and
                    report.get("files_sha256") == renaissance.legacy.inventory(evidence, ("native-execution.json",)),
                    "Cumulative native execution is incomplete, stale or changed")
    names = set(renaissance.legacy.NATIVE_TESTS)
    custody.require(names == set(NATIVE_MARKERS), "Cumulative native publication markers need an explicit successor review")
    for rows in (build.get("tests", []), report.get("tests", [])):
        custody.require(len(rows) == len(names) and {row.get("name") for row in rows} == names,
                        "Cumulative native coverage omitted or duplicated a retained material lane")
    built = {row["name"]: row for row in build["tests"]}
    for row in report["tests"]:
        name, original = row["name"], built[row["name"]]
        custody.require(original.get("source_sha256") == renaissance.legacy.source_text_sha(ROOT / "native/tests" / (name + ".cpp")) and
                        isinstance(row.get("binary_sha256"), str) and re.fullmatch(r"[0-9a-f]{64}", row["binary_sha256"]) and
                        row["binary_sha256"] == original.get("binary_sha256"), "Native source or executed binary changed: " + name)
        compilation = verify_process(build_directory, name + ".build", original.get("build", {}), 900)
        custody.require(("-fsanitize=address,undefined" in compilation.get("command", [])) is sanitizers,
                        "Native sanitizer configuration changed")
        verify_process(evidence, name, {key: value for key, value in row.items() if key not in ("name", "binary_sha256")}, 1200)
        text = (evidence / (name + ".log")).read_text(encoding="utf-8", errors="replace")
        custody.require(not re.search(r"ERROR: AddressSanitizer|runtime error:|WARNING: ThreadSanitizer", text) and
                        len(re.findall(NATIVE_MARKERS[name], text, re.M)) == 1,
                        "Native execution lacks its unique complete positive result: " + name)
    return report


def input_ledgers(source: str) -> dict:
    # All current authoring, catalogue, qualification, packaging and comparison
    # helpers are build inputs, including future reviewed files in these lanes.
    prefixes = tuple("tools/" + name + "/" for name in (
        "material_convergence", "material_renaissance", "material_renaissance_002",
        "material_catalogue", "material_performance_closure", "megaflora", "megaflora002", "megaflora_performance"))
    paths = custody.git(ROOT, "ls-tree", "-r", "--name-only", source).decode().splitlines()
    engine.BUILD_EXACT.update(path for path in paths if path.startswith(prefixes) and path.endswith(".py"))
    engine.BUILD_EXACT.update(path for path in paths if path.startswith("docs/operations/") and
                              ("material-renaissance" in path or "megaflora" in path or
                               "material-performance-closure-004" in path) and
                              (path.endswith("owner-evaluation.md") or path.endswith("botanical-renaissance-owner.md")))
    return engine.input_ledgers(source)


def retained_manifest(source: str, platform: str, candidate_directory: Path, evidence: Path,
                      legacy_evidence: Path) -> tuple[dict, dict]:
    candidate = custody.verify(ROOT, candidate_directory, platform)
    base.validate_candidate_context(candidate, source, platform)
    scenes = evidence / ("windows" if platform == "windows" else "headless")
    graphical = scenes if platform == "windows" else evidence / "graphical"
    audition = renaissance.audition_package.verified_execution(scenes / "audition", candidate,
        graphical=platform == "windows", platform=platform, additional_frames=captures.AUDITION_SCENES)
    engine_sha = audition["godot_sha256"]
    renaissance.verify_execution(scenes / "renaissance", candidate, platform == "windows", engine_sha)
    if platform == "linux":
        renaissance.audition_package.verified_execution(graphical / "audition", candidate,
            graphical=True, platform=platform, godot_digest=engine_sha, additional_frames=captures.AUDITION_SCENES)
        renaissance.verify_execution(graphical / "renaissance", candidate, True, engine_sha)
    renaissance.verify_presentation(graphical / "presentation", candidate, engine_sha)
    botanical_directory = evidence / ("windows-botanical" if platform == "windows" else "botanical")
    application_directory = evidence / ("windows-performance-app" if platform == "windows" else "performance-app")
    botanical.verify_execution(botanical_directory, candidate, engine_sha)
    evaluator.legacy_app.verify_execution(legacy_evidence, candidate, engine_sha)
    app.verify_execution(ROOT, application_directory, candidate, engine_sha)
    binary = candidate_directory / Path(engine.RUNTIMES[platform]).name
    identity, inputs = engine.runtime_identity(binary, platform), input_ledgers(source)
    custody.require(identity["sha256"] == candidate["native_sha256"] and inputs["source_inputs"] == candidate["native_inputs"],
                    "Qualified runtime or native source inputs changed")
    value = engine.context(source) | inputs | identity | {
        "schema_version": 1, "platform": platform, "status": "validated-development-runtime",
        "build_attempt": candidate["run_attempt"], "validated_platform": platform + " x86_64 / actual graphical Godot 4.7",
        "godot_version": custody.VERSION, "godot_sha256": engine_sha, "evidence": EVIDENCE,
        "toolchain": (candidate_directory / "toolchain.txt").read_text(encoding="utf-8"),
        "candidate_manifest_sha256": custody.sha(candidate_directory / custody.MANIFEST),
        "validation_sha256": custody.sha(graphical / "renaissance/execution.json"),
        "audition_validation_sha256": custody.sha(graphical / "audition/execution.json"),
        "presentation_validation_sha256": custody.sha(graphical / "presentation/presentation.json"),
        "botanical_validation_sha256": custody.sha(botanical_directory / "execution.json"),
        "original_botanical_validation_sha256": custody.sha(legacy_evidence / "execution.json"),
        "original_botanical_scene_identities": list(evaluator.legacy_app.SCENES),
        "mature_application_validation_sha256": custody.sha(application_directory / "execution.json"),
        "material_catalogue_slots": 198, "reserved_invalid_material_id": 10,
        "botanical_species": 31, "botanical_scene_identities": [name for name in captures.AUDITION_SCENES if name.startswith("megaflora")],
        "canonical_defaults_changed": True, "mission": REQUEST_VALUE["mission"],
        "disposition": "Draft/HOLD", "physical_owner_acceptance": "OWNER-PENDING",
        "acceptance": "Complete source-bound cumulative hosted gates and independently executed Windows delivery; physical owner acceptance remains pending.",
    }
    return value, candidate


def mature_rest_screen(reports: list[dict], source: str) -> dict:
    """Additional mission screen; never substitutes for ordinary-material gates.

    Inputs are the exact-source raw-ledger reductions returned by review.review.
    Empty phases and incomplete windows carry distinct dispositions and never
    supply the required AMD one-worker mature-forest observation.
    """
    profiles = []
    for report in reports:
        custody.require(report.get("source_inputs", {}).get("candidate", {}).get("commit") == source,
                        "Mature-rest evidence belongs to another source")
        model = report.get("hardware", {}).get("cpu_model")
        known_cpu = isinstance(model, str) and bool(model.strip()) and model.strip().lower() not in {
            "unknown", "unavailable", "n/a", "none"}
        amd = known_cpu and re.search(r"\b(?:AMD|AuthenticAMD)\b", model, re.I) is not None
        for group in report["groups"]:
            row = {"case": group.get("case"), "workers": group.get("workers"),
                   "cpu_model": model, "amd": bool(amd), "phase": "rest_nonwrap",
                   "report_sha256": report.get("report_sha256"), "retention": None}
            phase = group.get("speedups", {}).get("rest_nonwrap")
            if not group.get("qualified_comparison"):
                row.update(status="incomplete", reason="Full native comparison did not complete")
            elif not known_cpu:
                row.update(status="invalid", reason="CPU model is unknown")
            elif phase is None:
                row.update(status="unsupported", reason="Complete workload contains no ordinary-rest observation")
            elif not isinstance(phase, dict) or phase.get("comparable") is not True:
                row.update(status="invalid", reason="Ordinary-rest semantic populations differ")
            else:
                control, candidate = phase.get("control_ticks_per_second"), phase.get("candidate_ticks_per_second")
                valid = all(isinstance(values, list) and len(values) >= 2 and
                    all(type(value) in (int, float) and math.isfinite(value) and value > 0 for value in values)
                    for values in (control, candidate))
                if not valid:
                    row.update(status="invalid", reason="Missing complete positive ABBA throughput observations")
                else:
                    retention = statistics.median(candidate) / statistics.median(control)
                    declared = phase.get("candidate_over_control")
                    row.update(retention=retention, control_ticks_per_second=control,
                               candidate_ticks_per_second=candidate)
                    if type(declared) not in (int, float) or not math.isfinite(declared) or not math.isclose(
                            declared, retention, rel_tol=1e-12, abs_tol=0):
                        row.update(status="invalid", reason="Rest ratio differs from retained observations")
                    else:
                        row.update(status="passed" if retention >= 0.95 else "failed",
                                   reason="Additional 95% median ordinary-rest throughput screen")
            profiles.append(row)
    eligible = [row for row in profiles if row["amd"] and row["workers"] == 1 and
                isinstance(row["case"], str) and (row["case"].startswith("botanical-forest-") or
                row["case"] == "botanical-rested-cut-recovery-2048x1024") and row["status"] == "passed"]
    blockers = [row for row in profiles if row["status"] in {"failed", "invalid", "incomplete"}]
    return {"schema": "cybersand.material-convergence.mature-rest-screen.v1", "source_commit": source,
            "status": "passed" if eligible and not blockers else "failed",
            "minimum_median_retention": 0.95, "required_amd_one_worker_mature_profiles": 1,
            "eligible_amd_one_worker_mature_profiles": len(eligible), "profiles": profiles,
            "blocking_profiles": len(blockers), "physical_owner_acceptance": False,
            "scope": "Additional mission mature-rest screen; original ordinary-material retention is unchanged"}


def verify_matched(paths: list[Path], source: str, renewals: list[dict] | None = None,
                   extended_forest: dict | None = None) -> list[dict]:
    custody.require(len(paths) == len(timing.FULL), "All seven original matched botanical families are required")
    results = []
    cases = []
    screen_inputs = []
    for path in paths:
        original = read(path)
        custody.require(original.get("cases") and len(original["cases"]) == 1 and
                        original.get("workers") == [1, 2, 4, 6],
                        "Matched evidence changed its original workers or case population")
        result = review.review(path, ROOT, source)
        if original['cases'] == ['botanical-forest-8192x1024'] and extended_forest is not None:
            custody.require(BRANCH == CLOSURE_BRANCH and extended_forest.get('status') == 'passed' and
                            extended_forest.get('source_commit') == source,
                            'Largest forest requires the authorized exact-source complete observation join')
            views = extended_forest.get('current', {}).get('mature_reports', [])
            custody.require(len(views) == 3 and
                            [sorted(group.get('workers') for group in row['groups']) for row in views]
                            == [[4, 6], [1], [2]] and
                            views[0].get('report_sha256') == result.get('report_sha256') and
                            all(group.get('case') == 'botanical-forest-8192x1024' and group.get('qualified_comparison')
                                for row in views for group in row['groups']),
                            'Complete same-host forest views differ from the retained original and extended reports')
            screen_inputs.extend(views)
            # The original report, including censored groups, remains unchanged.
            # Separate views provide measured phases only from complete groups.
            result['authorized_extended_observation'] = {
                'status': 'passed', 'original_report_preserved': True,
                'mature_report_sha256': [row['report_sha256'] for row in views]}
        else:
            custody.require(original.get('status') == 'passed' and
                            all(group['qualified_comparison'] for group in result['groups']),
                            'Incomplete botanical workloads cannot authorize runtime publication')
            screen_inputs.append(result)
        cases += original["cases"]
        results.append(result)
    custody.require(len(set(cases)) == len(timing.FULL) and set(cases) == set(timing.FULL),
                    "Matched evidence duplicates or omits an original botanical family")
    # Additional exact-source AMD observations complete hardware coverage. The
    # largest forest's authorized extension retains the original failed record
    # and uses complete within-host comparisons for its measured rest phases.
    screen = mature_rest_screen(screen_inputs + (renewals or []), source)
    custody.require(screen["status"] == "passed",
                    "Mature-rest screen requires complete AMD one-worker forest coverage and >=95% retention: " +
                    json.dumps(screen, sort_keys=True))
    if extended_forest is not None:
        for key in ('prior', 'additional_prior'):
            retained = extended_forest.get(key, {})
            if retained.get('mature_reports'):
                retained_screen = mature_rest_screen(retained['mature_reports'], retained['source_commit'])
                custody.require(retained_screen['blocking_profiles'] == 0,
                                'A retained ' + key.replace('_', ' ') +
                                ' forest has an adverse or incomplete mature-rest observation')
                screen['retained_' + key + '_forest_screen'] = retained_screen
    for result in results:
        result["mature_rest_screen"] = screen
    return results


def verify_shipped_commands(report: dict) -> None:
    """Authenticate recorded launcher/tool routes, not just zero exit codes."""
    command = report.get("shipped_launcher", {}).get("process", {}).get("command", [])
    custody.require(isinstance(command, list) and len(command) == 7 and
                    all(isinstance(value, str) and value for value in command) and
                    command[1:6] == ["--quit-after", "1800", "--max-fps", "30", "--log-file"],
                    "Independent shipped launcher arguments changed")
    launcher, engine_log = PureWindowsPath(command[0]), PureWindowsPath(command[6])
    package, evidence = launcher.parent, engine_log.parent
    custody.require(launcher.name == "Open Workbench.cmd" and " " in str(package) and
                    package.is_absolute() and evidence.is_absolute() and not evidence.is_relative_to(package) and
                    engine_log.name == "shipped-launcher-engine.log",
                    "Independent execution needs the shipped Workbench, spaced extraction and unrelated evidence directory")
    processes = report.get("processes", {})
    expected = {
        "verify": [str(package / "Verify performance package.cmd"), "--noninteractive"],
        "diagnostics": [str(package / "Collect performance diagnostics.cmd"), "--noninteractive", "--output", str(evidence / "owner-diagnostics")],
        "native_comparison": [str(package / "Compare native performance.cmd"), "--noninteractive", "--output",
                              str(evidence / "native-comparison"), "--workers", "1"],
        "mature_application": [str(package / "Exercise mature forest.cmd"), "--noninteractive", "--output", str(evidence / "mature-application")],
        "botanical": [str(package / "dependencies/python/python.exe"), "-B",
                      str(package / "source/tools/megaflora002/qualification.py"), "run", "--root", str(package / "source"),
                      "--candidate", str(package / "qualification/candidate"), "--godot",
                      str(package / "Godot_v4.7-stable_win64_console.exe"), "--evidence", str(evidence / "botanical")],
        "legacy_botanical": [str(package / "dependencies/python/python.exe"), "-B",
                      str(package / "source/tools/material_convergence/legacy_app.py"), "run", "--root", str(package / "source"),
                      "--candidate", str(package / "qualification/candidate"), "--godot",
                      str(package / "Godot_v4.7-stable_win64_console.exe"), "--evidence", str(evidence / "legacy-botanical")],
    }
    custody.require(set(processes) == set(expected), "Independent execution omitted or added shipped commands")
    for key, wanted in expected.items():
        actual = processes[key].get("command", [])
        custody.require(isinstance(actual, list) and len(actual) == len(wanted) and
                        all(isinstance(value, str) and value for value in actual), "Independent shipped command is incomplete: " + key)
        custody.require(all(PureWindowsPath(value) == PureWindowsPath(reference) if PureWindowsPath(reference).is_absolute()
                            else value == reference for value, reference in zip(actual, wanted)),
                        "Independent shipped command or isolated output changed: " + key)


def verify_archive_source_inputs(zipped, identity, candidate, custody):
    """Check actual raw members, then use exactly the native source ledger's rule."""
    from collections import Counter
    names = Counter(zipped.namelist())
    normalizations = []
    total_bytes = 0
    inputs = candidate['execution_inputs']
    custody.require(bool(inputs), 'Archive source input inventory is empty')
    for name, expected in sorted(inputs.items()):
        member = 'source/' + name
        custody.require(names[member] == 1, 'Missing or duplicate archive source input: ' + name)
        info = zipped.getinfo(member)
        custody.require(not info.is_dir(), 'Archive source input is a directory: ' + name)
        raw = zipped.read(member)
        raw_digest = hashlib.sha256(raw).hexdigest()
        custody.require(identity['files_sha256'].get(member) == raw_digest,
            'Archive source input differs from its exact raw manifest: ' + name)
        logical = raw
        if Path(name).suffix in custody.TEXT_SUFFIXES or Path(name).name in custody.TEXT_FILENAMES:
            logical = raw.replace(b'\r\n', b'\n')
        logical_digest = hashlib.sha256(logical).hexdigest()
        custody.require(logical_digest == expected,
            'Archive canonical source input differs from the authenticated candidate: ' + name)
        total_bytes += len(raw)
        if logical != raw:
            normalizations.append({'path': name, 'raw_sha256': raw_digest,
                'canonical_sha256': logical_digest, 'raw_bytes': len(raw),
                'canonical_bytes': len(logical), 'crlf_pairs': raw.count(b'\r\n')})
    return {'status': 'passed', 'checked_inputs': len(inputs), 'source_bytes': total_bytes,
        'raw_member_manifest_equality': True, 'canonical_input_equality': True,
        'normalizations': normalizations,
        'normalization_rule': 'Exactly custody.TEXT_SUFFIXES/TEXT_FILENAMES and CRLF-to-LF; no whitespace, BOM or bare-CR normalization.',
        'scope': 'Separately qualified canonical source-ledger successor; does not change or pass the frozen 6571 publication validator.'}


def verify_independent(directory: Path, archive: Path, candidate: dict) -> dict:
    report = read(directory / "independent-execution.json")
    custody.require(report.get("schema") == "cybersand.megaflora-performance.independent-package.v1" and
                    report.get("status") == "passed" and report.get("source_commit") == candidate["source_commit"] and
                    report.get("native_sha256") == candidate["native_sha256"] and
                    report.get("disposition") == "Draft/HOLD" and report.get("physical_owner_acceptance") is False and
                    all(report.get(key) is True for key in ("fresh_extraction_path_contains_spaces", "unrelated_working_directory",
                                                           "shipped_launcher_natural_shutdown")) and
                    report.get("archive_bytes") == archive.stat().st_size,
                    "Independent Windows delivery did not complete for this exact candidate")
    revalidated = evaluator.verify_archive_payload(archive, report.get("archive_sha256"), candidate["source_commit"],
                                                  report.get("package_manifest_sha256"))
    custody.require(report.get("archive_revalidation") == revalidated,
                    "Independent extraction omitted the immutable post-execution archive revalidation")
    with zipfile.ZipFile(archive) as zipped:
        identity = json.loads(zipped.read(evaluator.MANIFEST))
        bundled = json.loads(zipped.read("qualification/candidate/" + custody.MANIFEST))
        verify_archive_source_inputs(zipped, identity, candidate, custody)
        custody.require(identity["files_sha256"].get("source/" + candidate["artifact"]) == candidate["native_sha256"] and
                        identity["files_sha256"].get("qualification/candidate/" + Path(candidate["artifact"]).name) == candidate["native_sha256"],
                        "Independent archive does not contain both exact candidate runtime copies")
        with zipped.open("Godot_v4.7-stable_win64_console.exe") as stream:
            engine_sha = hashlib.file_digest(stream, "sha256").hexdigest()
        bundle_sha = hashlib.sha256(zipped.read("native-comparison/manifest.json")).hexdigest()
        delivery_contract.validate_exact_report(json.loads(zipped.read("qualification/performance-exact-msvc.json")),
                                                 ROOT, candidate["source_commit"])
        with tempfile.TemporaryDirectory(prefix="material-convergence-native-") as temporary:
            bundle = Path(temporary)
            for name in ("manifest.json", "control-megaflora-scale.exe", "candidate-megaflora-scale.exe"):
                with zipped.open("native-comparison/" + name) as original, (bundle / name).open("wb") as copied:
                    shutil.copyfileobj(original, copied)
            evaluator.verify_bundle(bundle, candidate["source_commit"], ROOT)
    custody.require(bundled == candidate and all(identity.get(key) == candidate[key] for key in
                    ("source_commit", "source_tree", "native_sha256")), "Executed archive has another runtime candidate")
    expected = {"verify": ("verify", 1200), "diagnostics": ("diagnostics", 1200), "botanical": ("botanical", 7800),
                "legacy_botanical": ("legacy-botanical", 3000),
                "native_comparison": ("native-comparison", 7800), "mature_application": ("mature-application", 4500)}
    custody.require(set(report.get("processes", {})) == set(expected), "Independent execution omitted or added shipped commands")
    for key, (stem, timeout) in expected.items():
        verify_process(directory, stem, report["processes"][key], timeout)
    launcher = report.get("shipped_launcher", {})
    verify_process(directory, "shipped-launcher", launcher.get("process", {}), 300)
    verify_shipped_commands(report)
    evaluator.audition.verified_launcher(directory, identity, launcher)
    diagnostics = read(directory / "owner-diagnostics/diagnostics.json")
    custody.require(diagnostics.get("schema") == "cybersand.megaflora-performance.owner-diagnostics.v1" and
                    diagnostics.get("source_commit") == candidate["source_commit"] and
                    diagnostics.get("native_sha256") == candidate["native_sha256"] and
                    diagnostics.get("manifest_sha256") == report["package_manifest_sha256"] and
                    diagnostics.get("physical_owner_acceptance") is False and
                    str(diagnostics.get("platform", "")).startswith("Windows"),
                    "Extracted diagnostics did not describe this actual Windows package")
    botanical.verify_execution(directory / "botanical", candidate, engine_sha)
    evaluator.legacy_app.verify_execution(directory / "legacy-botanical", candidate, engine_sha)
    app.verify_execution(ROOT, directory / "mature-application", candidate, engine_sha)
    native_path = directory / "native-comparison/report.json"
    native = read(native_path)
    custody.require(native.get("bundle_manifest_sha256") == bundle_sha and native.get("status") == "passed" and
                    native.get("cases") == list(timing.QUICK) and native.get("workers") == [1],
                    "Extracted shipped native comparison changed its bundle or complete quick workload")
    reduced = review.review(native_path, ROOT, candidate["source_commit"])
    custody.require(all(group["qualified_comparison"] for group in reduced["groups"]),
                    "Extracted shipped native comparison contains an incomplete window")
    for key, path in (("botanical_execution_sha256", "botanical/execution.json"),
                      ("legacy_execution_sha256", "legacy-botanical/execution.json"),
                      ("native_comparison_sha256", "native-comparison/report.json"),
                      ("mature_application_sha256", "mature-application/execution.json")):
        custody.require(report.get(key) == custody.sha(directory / path), "Independent execution receipt changed: " + key)
    return report


def verify_relocated(directory: Path, archive: Path, candidate: dict, candidate_digest: str) -> dict:
    renaissance_package.verify_archive_execution(directory / "inherited", archive, candidate, candidate_digest)
    with zipfile.ZipFile(archive) as zipped:
        manifest_sha = hashlib.sha256(zipped.read(evaluator.MANIFEST)).hexdigest()
        with zipped.open("Godot_v4.7-stable_win64_console.exe") as stream:
            engine_sha = hashlib.file_digest(stream, "sha256").hexdigest()
    botanical.verify_execution(directory / "botanical", candidate, engine_sha)
    report = read(directory / "package-execution.json")
    revalidated = evaluator.verify_archive_payload(archive, custody.sha(archive), candidate["source_commit"], manifest_sha)
    custody.require(report.get("schema") == "cybersand.megaflora002.package-execution.v1" and
                    report.get("status") == "passed" and report.get("source_commit") == candidate["source_commit"] and
                    report.get("relocated_zip_executed") is True and report.get("owner_acceptance") == "PENDING" and
                    report.get("sealed_archive_consumed") is True and report.get("archive_revalidation") == revalidated and
                    report.get("archive_sha256") == custody.sha(archive) and report.get("archive_bytes") == archive.stat().st_size and
                    report.get("package_manifest_sha256") == manifest_sha and
                    report.get("inherited_execution_sha256") == custody.sha(directory / "inherited/package-execution.json") and
                    report.get("botanical_execution_sha256") == custody.sha(directory / "botanical/execution.json"),
                    "Relocated cumulative evaluator evidence is incomplete, changed or from another archive")
    verify_process(directory, "botanical-extraction", read(directory / "botanical-extraction.receipt.json"), 7800)
    return report


def stage(args: argparse.Namespace) -> None:
    check_source(args.source_sha)
    custody.require(not custody.git(ROOT, "diff", "--cached", "--name-only").strip(), "Publication requires an initially empty index")
    allowed = allowed_paths()
    custody.git(ROOT, "diff", "--exit-code", "HEAD", "--", *allowed)
    forest = None
    if BRANCH == CLOSURE_BRANCH:
        custody.require(getattr(args, 'extended_forest', None) is not None,
                        'Performance closure requires the complete original and extended forest evidence')
        forest_reader = private_module('extended_admission', 'tools/material_convergence/extended_admission.py')
        forest = forest_reader.replay(args.extended_forest, args.source_sha, sys.modules[__name__])
        custody.require(forest.get('status') == 'passed',
                        'Extended forest observation remains failed, invalid or incomplete')
    admission = verify_admission(read(args.admission), args.source_sha,
        [read(path) for path in args.snapshot], json.loads(args.findings.read_text()) if args.findings else [],
        extended_forest=forest)
    performance = performance_status.evaluate(args.source_sha, args.performance, "success")
    custody.require(performance["registered_performance_eligible"] is True,
                    "Registered ordinary-material retention or tail review remains HOLD")
    renewed, renewal_receipt = [], None
    if getattr(args, 'amd_cohort', None) is not None:
        renewal = private_module('renewal', 'tools/material_convergence/renewal.py', {
            'admission': private_module('renewal_admission', 'tools/material_convergence/admission.py'),
            'collect': private_module('renewal_collect', 'tools/material_convergence/collect.py', {
                'admission': private_module('renewal_collect_admission', 'tools/material_convergence/admission.py')})})
        renewal_receipt, renewed = (renewal.joint_cohort if BRANCH == CLOSURE_BRANCH else renewal.cohort)(
            args.amd_cohort, args.source_sha, sys.modules[__name__])
        custody.require(renewal_receipt['status'] == 'passed',
                        'Source-bound AMD ordinary/mature cohort remains failed, invalid or incomplete')
    custody.require(BRANCH != CLOSURE_BRANCH or renewal_receipt is not None,
                    'Performance closure requires the complete source-bound AMD cohort')
    reciprocal = {}
    if BRANCH == CLOSURE_BRANCH:
        custody.require(all(getattr(args, key, None) is not None for key in
                            ('reciprocal_linux_bundle', 'reciprocal_linux_execution',
                             'reciprocal_windows_bundle', 'reciprocal_windows_execution')),
                        'Performance closure requires both executed source-matched Reciprocal consumers')
        renewal_cli = private_module('reciprocal_renewal', 'tools/material_convergence/reciprocal_renewal.py')
        for target in ('linux', 'windows'):
            reciprocal[target] = renewal_cli.verify(args.source_sha,
                getattr(args, 'reciprocal_' + target + '_bundle'),
                getattr(args, 'reciprocal_' + target + '_execution'))
            custody.require(reciprocal[target].get('status') == 'passed' and
                            reciprocal[target].get('platform') == target,
                            'Reciprocal native execution did not pass for ' + target)
            publisher_run, publisher_attempt = os.environ.get('GITHUB_RUN_ID', ''), os.environ.get('GITHUB_RUN_ATTEMPT', '')
            custody.require(publisher_run.isdecimal() and publisher_attempt.isdecimal(), 'Missing publisher run identity')
            for context_key, expected_job in (
                    ('build_context', 'reciprocal-linux' if target == 'linux' else 'reciprocal-windows-build'),
                    ('execution_context', 'reciprocal-' + target)):
                context = reciprocal[target].get(context_key, {})
                custody.require(context.get('run_id') == int(publisher_run) and
                                type(context.get('run_attempt')) is int and
                                0 < context['run_attempt'] <= int(publisher_attempt) and
                                context.get('job') == expected_job,
                                'Reciprocal evidence does not belong to the current publisher producer run')
    matched = verify_matched(args.matched, args.source_sha, renewed, extended_forest=forest)
    linux_directory, linux_evidence = args.linux_bundle / "build/renaissance-linux", args.linux_bundle / "evidence"
    linux_manifest, linux = retained_manifest(args.source_sha, "linux", linux_directory, linux_evidence, args.linux_legacy_evidence)
    windows_manifest, windows = retained_manifest(args.source_sha, "windows", args.windows_candidate, args.windows_evidence,
                                                  args.windows_legacy_evidence)
    selected = {row["id"]: row.get("selected_observation") for row in admission["requirements"]}
    for candidate, gate in ((linux, "linux-build"), (windows, "windows-build")):
        custody.require(int(candidate["run_attempt"]) == selected[gate]["run_attempt"],
                        "Candidate build does not match the selected producer-attempt artifact: " + gate)
    base.native_completion(linux_evidence / "native-profile.log")
    base.native_completion(linux_evidence / "native-profile-sanitized.log")
    verify_native(args.source_bundle / "build/renaissance-native", args.source_bundle / "evidence/native", linux, sanitizers=False)
    verify_native(args.source_bundle / "build/renaissance-sanitized", args.source_bundle / "evidence/sanitized", linux, sanitizers=True)
    verify_native(args.windows_candidate / "native", args.windows_evidence / "windows-renaissance-native", windows, sanitizers=False)
    base.verified_windows_probe(args.windows_candidate, args.windows_evidence / "windows-native", windows)
    verify_relocated(args.relocated_evidence, args.windows_archive, windows, custody.sha(args.windows_candidate / custody.MANIFEST))
    verify_independent(args.independent_evidence, args.windows_archive, windows)
    for field in ("source_commit", "source_tree", "source_inputs", "build_inputs"):
        custody.require(linux_manifest[field] == windows_manifest[field], "Platform input ledgers differ: " + field)
    common = {
        "admission_sha256": custody.sha(args.admission),
        "admission_snapshot_sha256": admission["snapshot_sha256"],
        "material_performance_sha256": custody.sha(args.performance / "performance.json"),
        "material_performance_runs_sha256": custody.sha(args.performance / "performance.runs.jsonl"),
        "matched_performance_sha256": {row["groups"][0]["case"]: row["report_sha256"] for row in matched},
        "mature_rest_screen": matched[0]["mature_rest_screen"],
        "windows_archive_sha256": custody.sha(args.windows_archive),
        "windows_independent_execution_sha256": custody.sha(args.independent_evidence / "independent-execution.json"),
        "windows_relocated_execution_sha256": custody.sha(args.relocated_evidence / "package-execution.json"),
        "performance_disposition": performance["registered_performance_status"]["disposition"],
    }
    if renewal_receipt is not None:
        common['amd_source_bound_renewal'] = renewal_receipt
    if forest is not None:
        common['authorized_extended_predecessor_observation'] = forest
    if reciprocal:
        common['existing_reciprocal_consumer_renewal'] = {
            target: {key: value for key, value in row.items() if key not in ('cli_payload', 'binding')}
            for target, row in reciprocal.items()}
    # Recheck the branch lease after expensive verification and before any write.
    check_source(args.source_sha)
    for relative in allowed:
        custody.require(not (ROOT / relative).is_symlink(), "Publication destination is aliased: " + relative)
    for platform, manifest, candidate_directory in (("linux", linux_manifest, linux_directory),
                                                   ("windows", windows_manifest, args.windows_candidate)):
        shutil.copyfile(candidate_directory / Path(engine.RUNTIMES[platform]).name, ROOT / engine.RUNTIMES[platform])
        custody.write(ROOT / engine.MANIFESTS[platform], manifest | common)
    for target, row in reciprocal.items():
        shutil.copyfile(row['cli_payload'], ROOT / publication_scope.RECIPROCAL_RUNTIMES[target])
        custody.write(ROOT / publication_scope.RECIPROCAL_BINDINGS[target], row['binding'])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("request-enabled", "check-source", "stage", "check-index"))
    parser.add_argument("--source-sha", required=True)
    for name in ("linux-bundle", "source-bundle", "windows-candidate", "windows-evidence", "windows-archive",
                 "linux-legacy-evidence", "windows-legacy-evidence",
                 "relocated-evidence", "independent-evidence", "performance", "admission", "findings", "amd-cohort", "extended-forest",
                 "reciprocal-linux-bundle", "reciprocal-linux-execution",
                 "reciprocal-windows-bundle", "reciprocal-windows-execution"):
        parser.add_argument("--" + name, type=Path)
    for name in ("snapshot", "matched"):
        parser.add_argument("--" + name, type=Path, action="append", default=[])
    args = parser.parse_args()
    if args.command == "request-enabled":
        print("enabled=" + str(request_enabled(args.source_sha)).lower())
        return 0
    if args.command == "stage":
        custody.require(all(getattr(args, key) is not None for key in (
            "linux_bundle", "source_bundle", "windows_candidate", "windows_evidence", "windows_archive",
            "linux_legacy_evidence", "windows_legacy_evidence",
            "relocated_evidence", "independent_evidence", "performance", "admission")) and args.snapshot and args.matched,
            "Complete cumulative evidence is required before staging runtime publication")
        stage(args)
    else:
        check_source(args.source_sha)
        if args.command == "check-index":
            check_index(args)
    print(json.dumps({"status": "passed", "command": args.command, "source_commit": args.source_sha, "disposition": "Draft/HOLD"}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
