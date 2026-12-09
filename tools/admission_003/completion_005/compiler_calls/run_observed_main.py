#!/usr/bin/env python3
"""Supplementary original cases with an honestly retained published runtime.

This observer does not create candidate provenance, change original predicates,
or confer complete-campaign or publication admission. The original source,
case-selection, process and result readers remain authoritative.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

BASELINE = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
BASELINE_TREE = "20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0"
BUILD_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
SELF = "tools/admission_003/completion_005/run_common_controls.py"
WORKFLOW = ".github/workflows/admission-003-completion-005-common-shader.yml"
PROFILES = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
SHADER_FRONTIER = frozenset({
    "godot/shaders/material_palette.gdshader",
    "godot/scripts/palette_material_domain_variant.gd",
    "godot/scripts/vapour_source_certificate.gd",
    "tools/admission_003/completion_002/presentation/readback_region.py",
    "tools/admission_003/completion_002/presentation/test_readback_region.py",
    "tools/admission_003/completion_002/qualification/static_region_readback.py",
})


def require(value, message):
    if not value:
        raise ValueError(message)


def admitted_shader_delta(paths):
    """An isolated shader experiment may add its own observer, never native code."""
    return all(path in SHADER_FRONTIER or path in (WORKFLOW,
        ".github/workflows/admission-003-completion-005-compiler-attribution.yml",
        ".github/workflows/admission-003-completion-005-common-terms.yml",
        "tools/admission_003/material_domain/angle_program_probe.py",
        "tools/admission_003/completion_004/startup/prepare_angle_diagnostic.py") or (
        path.startswith("tools/admission_003/completion_005/")
        and ".." not in Path(path).parts) for path in paths)


def source_partition(group, cases, part):
    if group == "source-controls":
        require(part in (1, 2), "Source controls require registered part 1 or 2")
        require(len(cases) == 7, "Original source-control population differs")
        return cases[part - 1::2]
    require(part is None, "Source partition cannot change another original group")
    return cases


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--group", choices=("main", "mature", "render-controls", "source-controls"), required=True)
    parser.add_argument("--source-part", type=int, choices=(1, 2))
    parser.add_argument("--material-domain", choices=("default", "off", "on"), default="default")
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--observer-exe", type=Path, required=True)
    args = parser.parse_args(argv)
    require(args.expected_source == "325afcd413bd47b105d587008f2564b53578319e", "Only exact frozen application is admitted")
    require(args.group == "main", "Only unchanged original Main fixture is instrumented")
    if (args.group == "source-controls") != (args.source_part is not None):
        parser.error("--source-part 1 or 2 is required only for the complete registered source-controls partition")
    root, output = args.root.resolve(strict=True), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    sys.path[:0] = [str(root / "tools/admission_003/completion_002/qualification"),
                   str(root / "tools/ci"), str(root / "tools/rapier_production")]
    import run_candidate_controls as original
    import run_godot_regressions as runner
    import run_windows_godot_regressions as windows
    import runtime_publication as publication
    from isolated_cli import fresh_environment

    started = time.monotonic()
    report = {
        "schema": "cybersand.completion005.observed-compiler-original-main.v1",
        "instrumented_execution": True,
        "debug_heap_policy": "_NO_DEBUG_HEAP=1 for actual observed child only; original import remains uninstrumented",
        "observer_source": os.environ.get("COMPLETION005_OBSERVER_SOURCE"),
        "observer_executable_sha256": hashlib.sha256(args.observer_exe.read_bytes()).hexdigest(),
        "status": "running", "cases": [], "errors": [],
        "scope": "Diagnostic original Main under owned hardware-breakpoint compiler observer; no startup acceptance or application admission",
        "full_qualification": False, "physical_acceptance": False,
        "runtime_mode": "unchanged committed publication; no candidate provenance or binary relabelling",
        "shader_cache_coldness": "unverified; seven-variable fresh user profiles only",
        "group": args.group, "material_domain_requested": args.material_domain,
        "source_part": args.source_part,
        "static_region_cache_requested": "off", "run_id": os.environ.get("GITHUB_RUN_ID"),
        "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "observer_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
    }
    receipt = output / "published-shader-original-cases.json"
    runner.write_json(receipt, report)
    try:
        require(sys.platform == "win32", "Actual Windows execution required")
        from observer_custody import verify
        report["observer_custody"] = verify(root)
        compiler = Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"
        report["system_compiler_sha256"] = hashlib.sha256(compiler.read_bytes()).hexdigest()
        require(report["system_compiler_sha256"] == "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7", "System compiler differs from actual Q control")
        observer_source = report["observer_source"]
        require(isinstance(observer_source, str) and len(observer_source) == 40, "Exact observer source missing")
        observer_path = "tools/admission_003/completion_005/compiler_calls/run_observed_main.py"
        require(subprocess.check_output(["git", "-C", str(root), "show", observer_source+":"+observer_path], timeout=30) == Path(__file__).read_bytes(), "External observer script differs from immutable source")
        require(original.ROOT == root == runner.ROOT == windows.ROOT, "Original readers loaded from a different source root")
        with windows.metadata_budget():
            require(windows.git(root, "rev-parse", BASELINE + "^{tree}").decode().strip() == BASELINE_TREE,
                    "Published baseline tree differs")
            subprocess.run(["git", "-C", str(root), "merge-base", "--is-ancestor", BASELINE, args.expected_source],
                           check=True, timeout=windows.metadata_remaining())
            delta = windows.git(root, "diff", "--name-only", BASELINE, args.expected_source).decode().splitlines()
            require(admitted_shader_delta(delta), "Candidate changes extend beyond the isolated shader/observer frontier")
            report.update(baseline_source=BASELINE, baseline_tree=BASELINE_TREE, changed_paths=delta)
            report["source"] = original.source_identity(args.expected_source)
            runtime = windows.verify_retained_runtime(root)
            require(runtime["runtime_build_commit"] == runtime["runtime_source_commit"] == BUILD_SOURCE,
                    "Retained native runtime was replaced or relabelled")
            custody = {}
            for kind in ("native", "backend"):
                path = publication.PROVENANCE[kind]["windows"]
                raw = (root / path).read_bytes()
                require(raw == windows.git(root, "show", BASELINE + ":" + path),
                        "Published provenance changed: " + path)
                custody[kind] = publication.verify_provenance(root, json.loads(raw), "windows", kind)
                require(custody[kind]["materialization"] == "materialized and hash-verified",
                        "Published bytes were not independently authenticated")
            report.update(runtime=runtime, publication_custody=custody)
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve(strict=True))
            gui = godot.with_name("Godot_v4.7-stable_win64.exe").resolve(strict=True)
            require(hashlib.sha256(gui.read_bytes()).hexdigest() == "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8" == report["engine"]["runtime_sha256"], "Pinned actual GUI engine differs")
            report["diagnostic_process_boundary"] = "Actual original GUI engine directly; console launcher omitted only for owned-process compiler observation; no startup admission"
            report["observed_engine"] = str(gui)
        parent_cases = original.select_cases(args.group, "windows", runner.discover_cases())
        report["full_parent_plan"] = [runner.case_dict(case) for case in parent_cases]
        cases = source_partition(args.group, parent_cases, args.source_part)
        report["plan"] = [runner.case_dict(case) for case in cases]
        report["selected_names"] = [case.name for case in cases]
        import_case = runner.Case("import", ("--editor", "--quit"),
            runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        for index, case in enumerate([import_case, *cases]):
            directory = output / (str(index).zfill(2) + "-" + case.name)
            directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            environment = fresh_environment(output / "profiles", str(index), base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source,
                CYBERSAND_CI_WATCHDOG_SCALE="1", GODOT_SILENCE_ROOT_WARNING="1",
                **runner.native_qualification_environment(runtime["cybersand_runtime"]["sha256"], args.expected_source))
            environment.update(original.material_domain_environment(args.material_domain))
            environment.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="0", CYBERSAND_PALETTE_STATIC_REGION_TRACE="0")
            if index and args.group in ("main", "mature"):
                environment["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(directory / "installed-world.json")
                environment["CYBERSAND_LAUNCH_QUIT_AFTER_READY"] = "0"
                if args.group == "main":
                    environment["CYBERSAND_CUMULATIVE_CAPTURE"] = str(directory / "captures")
            execution = godot
            if index:
                execution = args.observer_exe.resolve(strict=True)
                environment.update(_NO_DEBUG_HEAP="1", C005_OBSERVED_EXECUTABLE=str(gui),
                    C005_COMPILER_EVENT_OUTPUT=str(directory / "compiler-events"),
                    C005_SYSTEM_COMPILER=str(Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"),
                    C005_OBSERVER_WATCHDOG_SECONDS=str(case.timeout))
            process, failed = runner.run_case(str(execution), case, directory,
                "preflight" if index == 0 else "case", env=environment)
            entry = {"case": runner.case_dict(case), "process": process, "failed": failed,
                     "log_sha256": runner.sha256(directory / process["log"]),
                     "profile_roots": {key: environment[key] for key in PROFILES}}
            report["cases"].append(entry)
            try:
                raw = (directory / process["log"]).read_text(encoding="utf-8", errors="replace")
                ready = directory / "installed-world.json"
                if ready.is_file():
                    entry["installed_world"] = json.loads(ready.read_text(encoding="utf-8"))
                if index and not failed and args.group in ("main", "mature"):
                    require(ready.is_file(), "Actual installed-world receipt is missing")
                    entry["installed_world_raw_rows"] = original.validate_readiness_log(
                        raw, entry["installed_world"], args.material_domain, args.group)
                    entry["variant_scope"] = original.validate_installed_world(
                        entry["installed_world"], args.material_domain, args.group)
                    if args.group == "mature":
                        entry["original_mature_terminal"] = original.validate_mature_terminal(raw, process, args.expected_source)
                if index and not failed and case.name in ("test_palette_material_domain_render", *original.MASK_CASES):
                    entry["numerical"] = original.validate_domain_render(raw,
                        mask_coverage=case.name in original.MASK_CASES, batch=original.MASK_CASES.get(case.name))
            except (ValueError, KeyError, OSError) as error:
                entry["failed"] = True
                entry["reader_error"] = str(error)
            runner.write_json(receipt, report)
            if failed and index == 0:
                break
        with windows.metadata_budget():
            report["source_drift"] = original.source_identity(args.expected_source) != report["source"]
            require(not report["source_drift"], "Source/runtime changed during execution")
            require(hashlib.sha256(args.observer_exe.read_bytes()).hexdigest() == report["observer_executable_sha256"], "Observer executable changed")
            require(verify(root) == report["observer_custody"], "External observer source changed during execution")
            require(hashlib.sha256(compiler.read_bytes()).hexdigest() == report["system_compiler_sha256"], "System compiler changed during execution")
        require(len(report["cases"]) == len(cases) + 1, "Incomplete original selected population")
        report["status"] = "failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - started
    runner.write_json(receipt, report)
    print(json.dumps({key: report[key] for key in ("status", "group", "seconds", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
