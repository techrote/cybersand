#!/usr/bin/env python3
"""Supplementary original cases with an honestly retained published runtime.

This observer does not create candidate provenance, change original predicates,
or confer complete-campaign or publication admission. The original source,
case-selection, process and result readers remain authoritative.
"""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

BASELINE = "927cc44c46c9cfacd5017806d0f2bb51ea079a15"
BASELINE_TREE = "d0a089b2f2d914bfb599963705f94f2f4524bb14"
BUILD_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
SOURCE = "a4a0ecd45f1fd0b03f0a3111adedac71255a492f"
TREE = "22a915bb8694e6a828d4d0efa0aa1bc449864751"
SELF = "tools/admission_003/completion_005/performance/run_paused_publication_controls.py"
WORKFLOW = ".github/workflows/admission-003-completion-005-paused-publication.yml"
PROFILES = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")


def require(value, message):
    if not value:
        raise ValueError(message)


def admitted_worker_delta(paths):
    return paths == ["godot/scripts/simulation_worker.gd"]


def wait_markers(raw, arm):
    prefix = "CYBERSAND_PAUSED_PUBLICATION_IDLE "
    markers = [json.loads(line[len(prefix):]) for line in raw.splitlines() if line.startswith(prefix)]
    require(arm in ("0", "1"), "Unregistered diagnostic arm")
    if arm == "0":
        require(not markers, "Disabled arm emitted enabled wait marker")
    else:
        require(bool(markers), "Enabled arm lacks joined-owner wait observation")
    for marker in markers:
        require(marker.get("schema") == "cybersand.completion005.paused-publication-idle.v1"
                and marker.get("owner_joined") is True and marker.get("native_tick_credit") == 0
                and marker.get("heartbeat_usec") == 100000 and marker.get("poll_usec") == 1000,
                "Wait scope/owner/heartbeat differs")
        for key in ("waits", "polls", "wait_usec"):
            require(type(marker.get(key)) is int and marker[key] >= 0, "Wait counters missing or invalid")
        require(type(marker.get("wakes")) is dict
                and all(key in ("heartbeat", "owner_work_or_identity") and type(value) is int and value >= 0
                        for key, value in marker["wakes"].items())
                and sum(marker["wakes"].values()) == marker["waits"], "Wait wake inventory differs")
    return {"markers": markers, "waits": sum(row["waits"] for row in markers),
            "polls": sum(row["polls"] for row in markers), "wait_usec": sum(row["wait_usec"] for row in markers),
            "performance_benefit_proved": False}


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
    parser.add_argument("--observer-source", required=True)
    parser.add_argument("--idle", choices=("0", "1"), required=True)
    parser.add_argument("--group", choices=("main",), required=True)
    parser.add_argument("--source-part", type=int, choices=(1, 2))
    parser.add_argument("--material-domain", choices=("default", "off", "on"), default="default")
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    require(args.expected_source == SOURCE, "Unregistered application source")
    if (args.group == "source-controls") != (args.source_part is not None):
        parser.error("--source-part 1 or 2 is required only for the complete registered source-controls partition")
    root, output = args.root.resolve(strict=True), args.output.resolve()
    observer_root = Path(__file__).resolve().parents[4]
    require(root != observer_root, "Observer must remain outside application checkout")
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
        "schema": "cybersand.completion005.paused-publication-original-main.v1",
        "idle_requested":args.idle,
        "status": "running", "cases": [], "errors": [],
        "scope": "Experimental same-source paused-publication wait; unchanged original Main60 and full fixture; no aggregate, publication or performance acceptance inferred",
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
        require(original.ROOT == root == runner.ROOT == windows.ROOT, "Original readers loaded from a different source root")
        with windows.metadata_budget():
            require(windows.git(observer_root,"rev-parse","HEAD").decode().strip() == args.observer_source,
                    "Observer commit differs")
            observer_paths = (SELF, WORKFLOW, "tools/admission_003/completion_005/performance/test_paused_publication_controls.py")
            report["observer"] = {"commit":args.observer_source,
                "tree":windows.git(observer_root,"rev-parse","HEAD^{tree}").decode().strip(), "files":{}}
            for relative in observer_paths:
                raw = (observer_root/relative).read_bytes()
                require(raw == windows.git(observer_root,"show",args.observer_source+":"+relative),
                        "Observer source bytes differ")
                report["observer"]["files"][relative] = hashlib.sha256(raw).hexdigest()
            require(windows.git(root, "rev-parse", BASELINE + "^{tree}").decode().strip() == BASELINE_TREE,
                    "Published baseline tree differs")
            subprocess.run(["git", "-C", str(root), "merge-base", "--is-ancestor", BASELINE, args.expected_source],
                           check=True, timeout=windows.metadata_remaining())
            delta = windows.git(root, "diff", "--name-only", BASELINE, args.expected_source).decode().splitlines()
            require(admitted_worker_delta(delta), "Candidate changes extend beyond the exact worker-only frontier")
            report.update(baseline_source=BASELINE, baseline_tree=BASELINE_TREE, changed_paths=delta)
            report["source"] = original.source_identity(args.expected_source)
            require(report["source"]["tree"] == TREE, "Application tree differs")
            custody_module = ast.parse(windows.git(root,"show",BASELINE+":tools/cumulative_runtime_preflight/custody.py"))
            scopes = ast.literal_eval(next(node.value for node in custody_module.body if isinstance(node,ast.Assign)
                and any(isinstance(t,ast.Name) and t.id=="SCOPES" for t in node.targets)))
            compiled = windows.git(root,"ls-tree","-r","-z",BUILD_SOURCE,"--",*scopes)
            require(len([x for x in compiled.split(b"\0") if x]) == 163
                    and windows.git(root,"ls-tree","-r","-z",SOURCE,"--",*scopes) == compiled,
                    "Complete compiled/build frontier differs")
            report["compiled_input_count"] = 163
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
            environment["CYBERSAND_DIAG_PAUSED_PUBLICATION_IDLE"] = args.idle
            environment.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="0", CYBERSAND_PALETTE_STATIC_REGION_TRACE="0")
            if index and args.group in ("main", "mature"):
                environment["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(directory / "installed-world.json")
                environment["CYBERSAND_LAUNCH_QUIT_AFTER_READY"] = "0"
                if args.group == "main":
                    environment["CYBERSAND_CUMULATIVE_CAPTURE"] = str(directory / "captures")
            process, failed = runner.run_case(str(godot), case, directory,
                "preflight" if index == 0 else "case", env=environment)
            entry = {"case": runner.case_dict(case), "process": process, "failed": failed,
                     "log_sha256": runner.sha256(directory / process["log"]),
                     "profile_roots": {key: environment[key] for key in PROFILES}}
            report["cases"].append(entry)
            try:
                raw = (directory / process["log"]).read_text(encoding="utf-8", errors="replace")
                if index:
                    entry["paused_wait_observation"] = wait_markers(raw, args.idle)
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
            for relative, digest in report["observer"]["files"].items():
                require(hashlib.sha256((observer_root/relative).read_bytes()).hexdigest() == digest,
                        "Observer source changed during execution")
            report["source_drift"] = original.source_identity(args.expected_source) != report["source"]
            require(not report["source_drift"], "Source/runtime changed during execution")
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
