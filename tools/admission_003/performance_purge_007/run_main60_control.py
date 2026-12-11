#!/usr/bin/env python3
"""Run one original Windows Main60 or Mature case with retained B runtimes.

This adapter reuses the original case selector, supervisor and result readers.
It never invokes the fresh-build-only candidate CLI or changes a fixture.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import os
from pathlib import Path
import sys
import time

NATIVE_BUILD = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
NATIVE_SHA256 = "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
RAPIER_BUILD = "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"
RAPIER_SHA256 = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"


def require(value, message):
    if not value:
        raise ValueError(message)


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    require(spec is not None and spec.loader is not None, "Original module unavailable: " + str(path))
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


def retained_state(repo, expected_source, original, common, custody):
    # The original guard requires both committed manifests, their unchanged
    # source-input definitions, actual DLL bytes and matching LFS identities.
    source = original.source_identity(expected_source)
    runtimes = common.runtime(repo, "windows")
    native = runtimes[common.NATIVE_MANIFEST["windows"]]
    rapier = runtimes["godot/addons/godot-rapier2d/runtime-provenance.windows.json"]
    require(native["build_commit"] == NATIVE_BUILD and native["sha256"] == NATIVE_SHA256,
            "This control requires the genuine retained 5fea Windows native runtime")
    require(rapier["build_commit"] == RAPIER_BUILD and rapier["sha256"] == RAPIER_SHA256,
            "This control requires the genuine retained ec375 Windows Rapier runtime")
    require(native["unchanged_source_inputs"] == 153 and rapier["unchanged_source_inputs"] == 17,
            "Original retained runtime source-input population differs")

    # Add the original conservative full raw-byte/mode scope, without making
    # an application-HEAD == compiled-source claim. All files must be present.
    observed = custody.current(repo)
    built = custody.entries(repo, NATIVE_BUILD)
    current_git = {path: {key: row[key] for key in ("mode", "git_blob")}
                   for path, row in observed["inputs"].items()}
    require(observed["source_commit"] == expected_source
            and observed["source_tree"] == source["tree"], "Native custody describes another checkout")
    require(len(current_git) == 163 and current_git == built,
            "Full 163-file native/build scope differs; genuine rebuild is required")
    equivalence = {
        "compiled_source": NATIVE_BUILD,
        "compiled_tree": common.git(repo, "rev-parse", NATIVE_BUILD + "^{tree}").decode().strip(),
        "application_source": expected_source,
        "application_tree": source["tree"],
        "input_count": len(current_git),
        "scopes": list(custody.SCOPES),
        "inputs": observed["inputs"],
        "equivalent": True,
        "fresh_build": False,
    }
    return {"source": source, "runtime": runtimes, "native_equivalence": equivalence}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--case", choices=("main", "mature"), default="main")
    parser.add_argument("--observe-process-tree", action="store_true",
                        help="Existing external diagnostic; does not alter original acceptance")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    repo = args.repo.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report_path = output / "original-control.json"
    report = {
        "schema": "cybersand.performance-purge007.original-retained-control.v1",
        "status": "running",
        "case": args.case,
        "material_domain_requested": "default",
        "application_source": args.expected_source,
        "scope": "One original graphical case with authenticated retained runtimes",
        "full_qualification": False,
        "owner_physical_acceptance": False,
        "shader_cache_coldness": "Unverified; separate fresh process profiles",
        "fresh_native_build": False,
        "cases": [],
        "errors": [],
    }

    def save():
        report_path.write_text(json.dumps(report, sort_keys=True, indent=2, allow_nan=False) + "\n",
                               encoding="utf-8")

    save()
    began = time.monotonic()
    try:
        require(sys.platform == "win32", "Actual Windows execution is required")
        for directory in (repo / "tools/ci",
                          repo / "tools/admission_003/completion_002/qualification"):
            sys.path.insert(0, str(directory))
        import run_candidate_controls as original
        runner, windows = original.runner, original.windows
        report["parent_execution_policy"] = runner.execution_policy.identity()
        require(report["parent_execution_policy"]["scale"] == 1.0,
                "Parent watchdog scale must remain 1 for the original deadlines")
        common = load_module("purge007_original_retained_common", repo / "tools/wb_ergonomics/common.py")
        custody = load_module("purge007_original_native_custody",
                              repo / "tools/cumulative_runtime_preflight/custody.py")
        for module in (original, runner, windows, common, custody):
            require(Path(module.__file__).resolve().is_relative_to(repo),
                    "Original helper was imported from another source checkout")

        with windows.metadata_budget():
            before = retained_state(repo, args.expected_source, original, common, custody)
            godot, engine = windows.prepare_godot(args.godot_archive.resolve(strict=True))
        report.update(before=before, engine=engine,
                      adapter_sha256=runner.sha256(Path(__file__).resolve()),
                      original_helpers={str(Path(m.__file__).resolve().relative_to(repo)):
                                        runner.sha256(Path(m.__file__)) for m in
                                        (original, runner, windows, common, custody)})
        cases = original.select_cases(args.case, "windows", runner.discover_cases())
        name = ("test_cumulative_mechanical_workbench" if args.case == "main"
                else "test_megaflora_performance_app")
        deadline = 600.0 if args.case == "main" else 1200.0
        require(len(cases) == 1 and cases[0].name == name
                and cases[0].requires_display and cases[0].timeout == deadline,
                "Original selected case, display requirement or outer deadline changed")
        require("--cumulative-scenes" not in cases[0].flags,
                "The original default control must not silently select the gallery")
        # The original Main selector explicitly promotes its discovered
        # headless case to graphical600 and supplies ANGLE outside the older
        # architecture whitelist. Validate that original executable command;
        # applying the older whitelist again would reject the supported case.
        selected_command = runner.case_command(str(godot), cases[0], platform="win32")
        require("--headless" not in selected_command
                and selected_command.count("--rendering-method") == 1
                and selected_command[selected_command.index("--rendering-method") + 1]
                    == "gl_compatibility"
                and selected_command.count("--rendering-driver") == 1
                and selected_command[selected_command.index("--rendering-driver") + 1]
                    == "opengl3_angle",
                "Original Windows selector did not produce graphical Compatibility/ANGLE")
        report["windows_graphical_selection"] = {
            "authority": "original.select_cases and original runner.case_command",
            "historical_architecture_whitelist":
                runner.architecture_context.windows_applicable(cases[0]),
            "requested_rendering_method": "gl_compatibility",
            "requested_rendering_driver": "opengl3_angle",
            "command": selected_command,
        }
        if args.case == "mature":
            fixture_path = repo / "godot/tests/fixtures/megaflora_performance_rest_cut.json"
            fixture = json.loads(fixture_path.read_text(encoding="utf-8"))
            require(fixture["minimum_growth_ticks"] == 32768 and fixture["literal_rest_steps"] == 257,
                    "Original Mature work horizon changed")
            report["mature_fixture"] = {"sha256": runner.sha256(fixture_path),
                                       "growth_ticks": 32768, "literal_rest_steps": 257}
        report["plan"] = [runner.case_dict(case) for case in cases]
        save()
        import_case = runner.Case("import", ("--editor", "--quit"),
                                 runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        for index, case in enumerate([import_case, *cases]):
            directory = output / (str(index).zfill(2) + "-" + case.name)
            directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            environment = original.fresh_environment(output / "profiles", str(index), base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source,
                               CYBERSAND_CI_WATCHDOG_SCALE="1", GODOT_SILENCE_ROOT_WARNING="1",
                               **runner.native_qualification_environment(NATIVE_SHA256, args.expected_source))
            environment.update(original.material_domain_environment("default"))
            environment.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="0",
                               CYBERSAND_PALETTE_STATIC_REGION_TRACE="0")
            if index:
                environment["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(directory / "installed-world.json")
                environment["CYBERSAND_LAUNCH_QUIT_AFTER_READY"] = "0"
                if args.case == "main":
                    environment["CYBERSAND_CUMULATIVE_CAPTURE"] = str(directory / "captures")
            process, failed = runner.run_case(str(godot), case, directory,
                                             "preflight" if index == 0 else "case",
                                             env=environment,
                                             observe_process_tree=args.observe_process_tree and bool(index))
            entry = {
                "case": runner.case_dict(case), "process": process, "failed": failed,
                "log_sha256": runner.sha256(directory / process["log"]),
                "profile_roots": {key: environment[key] for key in (
                    "APPDATA", "LOCALAPPDATA", "TEMP", "TMP",
                    "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")},
            }
            report["cases"].append(entry)
            if index:
                try:
                    raw = (directory / process["log"]).read_text(encoding="utf-8", errors="replace")
                    ready_path = directory / "installed-world.json"
                    require(ready_path.is_file(), "Original installed-world receipt is missing")
                    ready = json.loads(ready_path.read_text(encoding="utf-8"))
                    entry["installed_world"] = ready
                    entry["installed_world_raw_rows"] = original.validate_readiness_log(
                        raw, ready, "default", args.case)
                    entry["variant_scope"] = original.validate_installed_world(
                        ready, "default", args.case)
                    if args.case == "mature":
                        entry["original_mature_terminal"] = original.validate_mature_terminal(
                            raw, process, args.expected_source)
                except (OSError, ValueError, KeyError, TypeError) as error:
                    entry["failed"] = True
                    entry["reader_error"] = type(error).__name__ + ": " + str(error)
            save()
            if failed and index == 0:
                break
        with windows.metadata_budget():
            after = retained_state(repo, args.expected_source, original, common, custody)
        report["source_runtime_unchanged"] = after == before
        require(report["source_runtime_unchanged"], "Source, runtime or full native custody changed during execution")
        require(len(report["cases"]) == 2, "The original selected process was not executed")
        report["status"] = "failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - began
    save()
    print(json.dumps({"status": report["status"], "case": args.case, "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
