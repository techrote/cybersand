#!/usr/bin/env python3
"""Source-pinned 006C observer executing unchanged original registered cases.

The original case runner owns launch, error detection, watchdog, process tree,
native environment and natural completion. Retained binaries are allowed only
after the existing complete native-input and provenance checks pass. Historical
runtime source is preserved separately from current application source.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import platform
import sys
import time

from original_routes import ADDITIVE_ROUTES, ROUTES, configuration, git, load_originals, protected_inputs, request_matrix, require, select


def observer_identity():
    return {path.name: hashlib.sha256(path.read_bytes()).hexdigest()
            for path in (Path(__file__).resolve(), Path(__file__).resolve().with_name("original_routes.py"))}


def validate_case(case, process, raw, directory, source, platform_name, spec, originals):
    runner, _windows, _foundation, controls, _runtime = originals
    result = {}
    if spec.get("additive"):
        require(case.requires_display and process.get("natural_completion") is True and process.get("returncode") == 0,
                "Additive candidate control must complete as an actual graphical process")
        require("--headless" not in process.get("command", []), "Headless candidate control cannot qualify graphical resources")
        if case.name == "test_exact_material_upload_006c":
            rows = [json.loads(line.removeprefix("EXACT_MATERIAL_UPLOAD_006C_RESULT "))
                    for line in raw.splitlines() if line.startswith("EXACT_MATERIAL_UPLOAD_006C_RESULT ")]
            require(len(rows) == 1, "Additive publication terminal missing or duplicated")
            row = rows[0]
            require(row.get("checks") == 114 and row.get("failures") == 0 and row.get("graphical") is True
                    and row.get("actual_texture_readbacks") == 18 and row.get("native_domain") is True,
                    "Complete 114-check graphical publication control or 18 actual readbacks missing")
            require(row.get("backend") == ("opengl3_angle" if platform_name == "windows" else "opengl3")
                    and row.get("engine", {}).get("hash") == "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88",
                    "Candidate publication engine/backend differs")
            result["additive_publication"] = row
        else:
            require(case.name == "probe_graphical_006c_emission_reuse", "Unknown additive candidate fixture")
            relative = "tools/admission_003/graphical_throughput_006c/render_reuse/read_emission_evidence.py"
            path = runner.ROOT / relative
            require(path.read_bytes() == git(runner.ROOT, "show", source + ":" + relative),
                    "Additive raw HDR reader differs from the frozen source")
            module_spec = importlib.util.spec_from_file_location("source_pinned_emission_reader", path)
            require(module_spec is not None and module_spec.loader is not None, "Cannot load raw HDR reader")
            module = importlib.util.module_from_spec(module_spec)
            module_spec.loader.exec_module(module)
            # The independent byte reader expects this canonical name. It is
            # an exact retained copy of the original supervisor's log bytes.
            canonical = directory / "process.log"
            canonical.write_bytes((directory / process["log"]).read_bytes())
            result["additive_emission"] = module.controls(directory, runner.ROOT)
            require(result["additive_emission"].get("rows") == 86
                    and result["additive_emission"].get("raw_frames_replayed") == 362,
                    "Latest both-history forced-draw control population is incomplete")
            require(result["additive_emission"]["identity"]["driver"] ==
                    ("opengl3_angle" if platform_name == "windows" else "opengl3"), "Additive emission backend differs")
            result["raw_hdr_reader_sha256"] = runner.sha256(path)
        return result
    literal_footers = {
        "test_vapour_zero_source_certificate": "VAPOUR_ZERO_SOURCE_CERTIFICATE: 62 assertions, 0 failures",
        "test_material_glow_control": "MATERIAL_GLOW_CONTROL: 30 assertions, 0 failures",
        "test_vapour_zero_source_render": "VAPOUR_ZERO_SOURCE_RENDER: actual pixels, 59 assertions, 0 failures",
        "test_material_vapour_pipeline_render": "MATERIAL_VAPOUR_PIPELINE: actual pixels, 26 assertions, 0 failures",
    }
    if case.name in literal_footers:
        footer = literal_footers[case.name]
        require(raw.splitlines().count(footer) == 1, "Original completed assertion footer missing or duplicated")
        require(process.get("natural_completion") is True and process.get("returncode") == 0,
                "Original assertion footer did not survive natural zero exit")
        if case.requires_display:
            require("skipped" not in raw.lower() and "--headless" not in process.get("command", []),
                    "A skipped or headless pixel test cannot qualify graphical rendering")
        result["original_completed_footer"] = footer
    if case.name == "test_workbench_step_material_completion":
        rows = [json.loads(line.removeprefix("WORKBENCH_STEP_MATERIAL_RESULT "))
                for line in raw.splitlines() if line.startswith("WORKBENCH_STEP_MATERIAL_RESULT ")]
        require(len(rows) == 1 and rows[0].get("checks") == 33 and rows[0].get("failures") == [],
                "Original 33-check completed-image Step result is missing, duplicated or failed")
        require(len(rows[0].get("observations", [])) == 6, "Original moving and unchanged Step witnesses missing")
        result["original_step_terminal"] = rows[0]
    if case.name == "test_megaflora_performance_app":
        result["original_mature_terminal"] = controls.validate_mature_terminal(raw, process, source)
    if case.name == "test_liquid_desktop_default_host":
        result["original_liquid_terminal"] = controls.validate_liquid_host(raw, process)
    if platform_name == "windows" and case.name in ("test_palette_material_domain_render", *controls.MASK_CASES):
        result["original_domain_numerical"] = controls.validate_domain_render(
            raw, mask_coverage=case.name in controls.MASK_CASES, batch=controls.MASK_CASES.get(case.name))
    if case.name in controls.REGION_CONTROLS:
        root = runner.ROOT
        hashes = {key: runner.sha256(root / path) for key, path in {
            "shader_sha256": "godot/shaders/material_palette.gdshader",
            "helper_sha256": "godot/scripts/palette_static_region_cache.gd",
            "certificate_sha256": "godot/scripts/palette_material_domain_certificate.gd",
            "fixture_sha256": "godot/tests/probe_palette_static_region.gd",
            "oracle_sha256": "godot/tests/probe_foundation_palette_prepass.gd",
            "hdr_reader_sha256": "godot/tests/hdr_framebuffer_readback.gd",
        }.items()}
        validator = controls.static_region_readback.validate_render
        if case.name in ("test_palette_static_region_cache_domain_render", "test_palette_static_region_prefix_render"):
            hashes["base_fixture_sha256"] = hashes["fixture_sha256"]
            hashes["fixture_sha256"] = runner.sha256(root / "godot/tests/probe_palette_static_region_domain.gd")
            hashes["selector_sha256"] = runner.sha256(root / "godot/scripts/palette_shader_selector.gd")
            validator = controls.static_region_readback.validate_domain_render
        if case.name == "test_palette_static_region_prefix_render":
            hashes["domain_fixture_sha256"] = hashes["fixture_sha256"]
            hashes["fixture_sha256"] = runner.sha256(root / "godot/tests/probe_palette_static_region_prefix.gd")
            validator = controls.static_region_readback.validate_prefix_render
        result["original_regional_numerical"] = validator(
            raw, source, platform_name, hashes, controls.presentation.hdr_readback_control_complete)
    if spec.get("group") in ("main", "mature"):
        ready = directory / "installed-world.json"
        require(ready.is_file(), "Original installed-world receipt is missing")
        installed = json.loads(ready.read_text(encoding="utf-8"))
        result["installed_world"] = installed
        require(installed.get("first_requested_world_drawn") is True, "Requested-world first draw is missing")
        if platform_name == "windows":
            result["installed_world_raw_rows"] = controls.validate_readiness_log(raw, installed, spec["domain"], spec["group"])
            result["variant_scope"] = controls.validate_installed_world(installed, spec["domain"], spec["group"])
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[4])
    parser.add_argument("--route", choices=(*ROUTES, *ADDITIVE_ROUTES), required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--platform", choices=("windows", "linux"), required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--godot", type=Path)
    config = parser.add_mutually_exclusive_group()
    config.add_argument("--request", type=Path, help="Committed 006C request containing explicit candidate configuration")
    config.add_argument("--configuration", type=Path, help="Allowlisted explicit configuration object for a balanced arm")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    root, output = args.root.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    originals = load_originals(root)
    runner, windows, foundation, controls, runtime = originals
    spec = (ROUTES | ADDITIVE_ROUTES)[args.route]
    config_source = args.request or args.configuration
    config_bytes = config_source.read_bytes() if config_source else None
    config_value = json.loads(config_bytes) if config_bytes is not None else {}
    if args.request:
        request_matrix(config_value)
        require(args.route in config_value["routes"], "Route is not present in the sealed request")
        config_value = config_value.get("configuration", {})
    selected_configuration = configuration(config_value)
    report = {"schema": "cybersand.006c.original-observer.v1", "status": "running", "completed": False,
              "route": args.route, "selection": spec, "cases": [], "errors": [],
              "configuration": selected_configuration,
              "configuration_source": {"path": str(config_source.resolve()), "sha256": hashlib.sha256(config_bytes).hexdigest()} if config_source else None,
              "observer": observer_identity(), "original_acceptance_fixture": not spec.get("additive", False),
              "additive_candidate_controls": spec.get("additive", False),
              "runtime_mode": "committed retained binaries after complete current native-input equality",
              "full_campaign_qualification": False, "physical_owner_acceptance": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "host": {"platform": platform.platform(), "machine": platform.machine(),
                       "processor": platform.processor(), "node": platform.node(),
                       "job": os.environ.get("GITHUB_JOB")},
              "cpu_submission_is_gpu_time": False, "unmeasured_gpu_time": True}
    receipt = output / "original-observer.json"
    runner.write_json(receipt, report)
    began = time.monotonic()
    try:
        require((sys.platform == "win32") == (args.platform == "windows"), "Actual requested OS is required")
        report["original_inputs"] = protected_inputs(root)
        with windows.metadata_budget():
            report["source"] = controls.source_identity(args.expected_source)
            report["runtime"] = runtime.verify_runtime_identity()
            require(report["runtime"]["runtime_source_commit"] == "5feaf97c9bde0525b360bbb3f25a978d75aaddc6",
                    "006C may not substitute or relabel B native runtime source")
            rapier = json.loads((root / f"godot/addons/godot-rapier2d/runtime-provenance.{args.platform}.json").read_text())
            require(rapier["source_commit"] == "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52", "Rapier source pin changed")
            report["rapier_source_commit"] = rapier["source_commit"]
            if args.platform == "windows":
                require(args.godot is None, "Windows uses the exact archive console wrapper")
                godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
            else:
                require(args.godot is not None, "Linux requires the extracted pinned executable")
                godot = args.godot.resolve()
                report["engine"] = foundation.prepare_linux_godot(godot, args.godot_archive.resolve())
        cases = select(args.route, args.platform, originals)
        report["plan"] = [runner.case_dict(case) for case in cases]
        contexts = runner.architecture_context.prepare_contexts(cases, output)
        import_case = runner.Case("import", ("--editor", "--quit"),
                                  runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        results = []
        for index, case in enumerate([import_case, *cases]):
            directory = output / (str(index).zfill(2) + "-" + case.name)
            directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            environment = controls.fresh_environment(output / "profiles", str(index), base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                               GODOT_SILENCE_ROOT_WARNING="1",
                               **runner.native_qualification_environment(report["runtime"]["cybersand_runtime"]["sha256"], args.expected_source))
            if "group" in spec:
                environment.update(controls.material_domain_environment(spec["domain"]))
                environment["CYBERSAND_PALETTE_STATIC_REGION_CACHE"] = "1" if spec["region"] == "on" else "0"
            environment.update(selected_configuration)
            if index and case.name == "probe_graphical_006c_emission_reuse":
                environment["CYBERSAND_006C_EMISSION_OUTPUT"] = str(directory / "frames")
            if index and spec.get("group") in ("main", "mature"):
                environment["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(directory / "installed-world.json")
                environment["CYBERSAND_LAUNCH_QUIT_AFTER_READY"] = "0"
                if spec["group"] == "main":
                    environment["CYBERSAND_CUMULATIVE_CAPTURE"] = str(directory / "captures")
            kwargs = runner.context_case_kwargs(case, contexts, results)
            kwargs.pop("env", None)
            environment.update(contexts.get(case.name, {}))
            process, failed = runner.run_case(str(godot), case, directory, "preflight" if index == 0 else "case",
                                             env=environment, observe_process_tree=True, **kwargs)
            results.append(process)
            log = directory / process["log"]
            row = {"case": runner.case_dict(case), "process": process, "failed": failed,
                   "log_sha256": runner.sha256(log), "relative_directory": directory.relative_to(output).as_posix()}
            report["cases"].append(row)
            if index and not failed:
                try:
                    row["readback"] = validate_case(case, process, log.read_text(encoding="utf-8", errors="strict"),
                                                    directory, args.expected_source, args.platform, spec, originals)
                except (ValueError, KeyError, OSError, UnicodeError) as error:
                    row.update(failed=True, readback_error=f"{type(error).__name__}: {error}")
            runner.write_json(receipt, report)
            if failed and index == 0:
                break
        actual = Counter(row["case"]["name"] for row in report["cases"] if row["process"]["role"] == "case")
        require(actual == Counter(case.name for case in cases), "Not every requested original case executed exactly once")
        with windows.metadata_budget():
            require(controls.source_identity(args.expected_source) == report["source"], "Application source drifted during execution")
            require(runtime.verify_runtime_identity() == report["runtime"], "Retained runtime drifted during execution")
        require(observer_identity() == report["observer"], "Observer changed during execution")
        require(config_source is None or config_source.read_bytes() == config_bytes, "Explicit configuration changed during execution")
        report["completed"] = True
        report["status"] = "failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(f"{type(error).__name__}: {error}")
    report["wall_seconds"] = time.monotonic() - began
    runner.write_json(receipt, report)
    print(json.dumps({"route": args.route, "status": report["status"], "completed": report["completed"],
                      "wall_seconds": report["wall_seconds"], "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
