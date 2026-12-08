#!/usr/bin/env python3
"""Scoped execution of original cases and explicit material-domain controls.

The original runner retains process ownership, strict engine-error handling and
case watchdogs. This reader does not replace original full-suite, portable or
physical admission. Main's original fixture keeps its internal 60-second
predicate and the evaluator's 600-second outer allowance.
"""
from __future__ import annotations

import argparse
from collections import Counter
from dataclasses import replace
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_foundation_regressions as foundation
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
import probe_foundation_display_split as presentation
import coverage_inventory as coverage
from isolated_cli import fresh_environment
import static_region_readback

SOURCE_CONTROLS = (
    "test_palette_shader_compile_bounds", "test_palette_rendering_contract",
    "test_palette_full_history_variant", "test_palette_fragment_source_contract",
    "test_presentation_material_domain", "test_palette_material_domain",
    "test_palette_static_region_cache",
)
MASK_BATCHES = {1: (0, 1, 2, 3, 4, 5), 2: (6, 7, 8, 9, 10), 3: (11, 12, 13, 14, 16),
                4: (17, 18, 19, 20, 21), 5: (22, 24, 25, 26, 28)}
MASK_CASES = {f"test_palette_material_domain_masks_batch{index}_render": index for index in MASK_BATCHES}
RENDER_CONTROLS = ("test_palette_material_domain_render", *MASK_CASES, "test_palette_side_alpha_transport_render")
LIQUID_CONTROLS = ("test_liquid_default_resource_lifetime", "test_liquid_desktop_default_host")
WAVE_CONTROLS = ("test_workbench_wave", "test_workbench_step_material_completion")
REGION_CONTROLS = ("test_palette_static_region_cache_render", "test_palette_static_region_cache_domain_render",
                   "test_palette_static_region_prefix_render")
REGION_SOURCE_CONTROLS = ("test_palette_static_region_prefix",)
VAPOUR_CONTROLS = ("test_vapour_zero_source_certificate", "test_vapour_zero_source_render",
                   "test_material_vapour_pipeline_render")
CONTROLS = (*SOURCE_CONTROLS, *RENDER_CONTROLS, *REGION_SOURCE_CONTROLS, *REGION_CONTROLS, *LIQUID_CONTROLS, *WAVE_CONTROLS, *VAPOUR_CONTROLS)
GROUPS = {"source-controls": SOURCE_CONTROLS, "render-controls": RENDER_CONTROLS,
          "region-render-controls": (*REGION_SOURCE_CONTROLS, *REGION_CONTROLS),
          "vapour-controls": VAPOUR_CONTROLS,
          "liquid": LIQUID_CONTROLS, "liquid-repeat": ("test_liquid_desktop_default_host",), "wave": WAVE_CONTROLS}


def require(value, message):
    if not value:
        raise ValueError(message)


def select_cases(group, platform, discovered):
    if group == "mature":
        return foundation.select_cases(discovered, "megaflora")
    names = GROUPS[group] if group in GROUPS else ("test_cumulative_mechanical_workbench",)
    selected = []
    for name in names:
        matches = [case for case in discovered if case.name == name]
        require(len(matches) == 1, "Missing or duplicated registered case: " + name)
        case = matches[0]
        if group == "main":
            # The original discovery also runs a headless form. This is the
            # original evaluator's graphical form, not a changed inner fixture.
            case = replace(case, requires_display=True, timeout=600.0)
        if (platform == "windows" and case.requires_display
                and case.name not in runner.architecture_context.GRAPHICAL_CASES):
            # Explicit for added graphical cases not yet in the historical
            # architecture whitelist; never infer ANGLE from platform alone.
            case = replace(case, flags=("--rendering-driver", "opengl3_angle", *case.flags))
        selected.append(case)
    # Preserve the original name, flags, source fixture and watchdog in each
    # separate original process. Repetition changes only the occurrence count.
    return selected * 2 if group == "liquid-repeat" else selected


def source_identity(expected):
    source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
    require(source == expected, "Checkout differs from expected source")
    windows.git(ROOT, "diff", "--exit-code", "HEAD", "--", *coverage.SOURCE_SCOPES,
                ":!godot/.godot", *[":!" + path for path in coverage.RUNTIME_PATHS])
    require(not coverage.untracked_source(ROOT), "Untracked source changes scoped case discovery")
    return {"commit": source, "tree": windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip(),
            "inputs": windows.tested_inputs(ROOT)}


def validate_domain_render(raw, mask_coverage=False, batch=None):
    prefix = "PALETTE_MATERIAL_DOMAIN_RENDER_RESULT "
    rows = [json.loads(line.removeprefix(prefix)) for line in raw.splitlines() if line.startswith(prefix)]
    require(len(rows) == 1, "Missing material-domain terminal result")
    result = rows[0]
    require(batch is None or batch in MASK_BATCHES, "Unregistered material-domain mask batch")
    require(batch is None or mask_coverage, "Additional mask batch requires its exact population")
    count = len(MASK_BATCHES[batch]) if batch else 26 if mask_coverage else 59
    require(result.get("rows") == result.get("exact_rows") == result.get("adverse_rows") == count
            and result.get("failures") == 0 and result.get("smoke_only") is False
            and result.get("additional_mask_coverage", False) is mask_coverage,
            "Incomplete or inexact material-domain HDR population")
    require(result.get("driver") == "opengl3_angle", "Actual ANGLE control did not execute")
    prefix = "PALETTE_MATERIAL_DOMAIN_RENDER_ROW "
    details = [json.loads(line.removeprefix(prefix)) for line in raw.splitlines() if line.startswith(prefix)]
    require(presentation.hdr_readback_control_complete(raw), "Original lossless HDR readback control incomplete")
    require(len(details) == len({row.get("name") for row in details}) == count,
            "Material-domain raw rows missing or duplicated")
    require(all(row.get("exact") is True and row.get("adverse_control_differs") is True for row in details),
            "Raw HDR row failed exactness or adverse control")
    require(all(row.get("variant", {}).get("variant") == "angle_bounded_crossfade"
                and row["variant"].get("program_specialization") == ("material_domain"
                    if row.get("domain", {}).get("active") is True else "none") for row in details),
            "Original precision contract or actual program specialization differs")
    if mask_coverage:
        population = sorted(set(range(32)) - {31, 30, 29, 27, 23, 15})
        expected = set(MASK_BATCHES[batch]) if batch else set(population)
        if batch:
            require(result.get("additional_mask_batch") == batch and result.get("additional_mask_population") == 26
                and result.get("mask_population_indices") == [population.index(mask) for mask in MASK_BATCHES[batch]],
                "Additional batch lost original complete-population ordinals")
        require({row.get("domain", {}).get("absent_families") for row in details} == expected,
                "Additional compiled-mask population changed")
        require(all(row.get("name") == "mask_" + str(row["domain"]["absent_families"])
                    and row["domain"].get("active") is (row["domain"]["absent_families"] != 0)
                    for row in details),
                "Compiled-mask active/fallback identity differs")
    else:
        require(all(row.get("domain", {}).get("active") is True
                    and row.get("domain", {}).get("absent_families", 0) > 0 for row in details),
                "Default raw HDR population did not use active variants")
    return {"summary": result, "rows": details}


def material_domain_environment(selection):
    require(selection in ("default", "off", "on"), "Unknown material-domain selection")
    return {} if selection == "default" else {"CYBERSAND_PALETTE_MATERIAL_DOMAIN": "1" if selection == "on" else "0"}


def validate_installed_world(receipt, selection, group="main"):
    require(receipt.get("first_requested_world_drawn") is True,
            "Main's actual requested-world return is missing")
    publication = receipt.get("material_publication", {})
    require(publication.get("palette_material_domain_policy") == {
        "default":"measured", "off":"off", "on":"all"}[selection],
        "Installed Main selection policy differs")
    domain = publication.get("palette_material_domain", {})
    shader = receipt.get("palette_shader", {})
    require(shader.get("variant") == "angle_bounded_crossfade", "Original Main precision contract differs")
    active = selection in ("on", "default")
    require(shader.get("program_specialization") == ("material_domain" if active else "none"),
            "Installed Main program specialization differs")
    if not active:
        require(domain.get("active") is False, "Expected generic installed population was specialized")
    else:
        require(domain.get("active") is True and domain.get("absent_families", 0) > 0,
                "Selected process did not prove an active installed-world variant")
        if selection == "default":
            expected_mask = 7 if group == "mature" else 31
            require(domain.get("absent_families") == expected_mask,
                    "Default installed-world mask differs from its measured population")
        elif group == "mature":
            require(domain.get("absent_families") == 7, "Original Mature explicit ON family mask differs")
    return "Installed-world receipt only; later scenes require their own observed domain"


def validate_readiness_log(raw, receipt, selection, group):
    rows = [json.loads(line.split(" ", 1)[1]) for line in raw.splitlines()
            if line.startswith("WORKBENCH_LAUNCH_READY ")]
    require(rows and rows[-1] == receipt, "Serialized readiness differs from the last actual raw READY")
    for index, row in enumerate(rows):
        # An early normal startup may precede the final Mature population. Keep
        # every real row; never infer a second row when this fixture emits one.
        scope = "main" if (group == "mature" and index < len(rows) - 1
            and row.get("material_publication", {}).get("palette_material_domain", {}).get("absent_families") == 31) else group
        validate_installed_world(row, selection, scope)
    return rows


def validate_mature_terminal(raw, process, source):
    rows = [json.loads(line.split(" ", 1)[1]) for line in raw.splitlines()
            if line.startswith("MEGAFLORA_PERFORMANCE_APP_RESULT ")]
    require(len(rows) == 1, "Original complete Mature terminal result missing or duplicated")
    row = rows[0]
    require(row.get("ok") is True and row.get("failures") == [] and row.get("native_backend") is True
            and row.get("performance", {}).get("natural_shutdown") is True,
            "Original Mature population failed or did not shut down naturally")
    identity = row.get("source_identity", {})
    require(identity.get("source_sha") == source
            and identity.get("performance_app_sha256") == runner.sha256(ROOT / "godot/tests/test_megaflora_performance_app.gd")
            and identity.get("performance_fixture_sha256") == runner.sha256(ROOT / "godot/tests/fixtures/megaflora_performance_rest_cut.json"),
            "Original Mature fixture/source identities differ")
    require(process.get("returncode") == 0 and process.get("natural_completion") is True
            and process.get("status") == "passed", "Mature result did not survive natural zero exit")
    return {"terminal_ok":True, "source_identity":identity, "checks":row.get("checks"),
            "natural_shutdown":True, "original_outer_watchdog_seconds":1200}


def validate_liquid_host(raw, process):
    matches = re.findall(r"^LIQUID_DESKTOP_DEFAULT_HOST: ([0-9]+) assertions; ([0-9]+) failures$", raw, re.M)
    require(matches == [("86", "0")], "Original liquid host 86-assertion population is incomplete or failed")
    require(process.get("returncode") == 0 and process.get("status") == "passed"
            and process.get("natural_completion") is True,
            "Liquid footer did not survive a natural zero exit")
    return {"assertions":86, "failures":0, "natural_zero_exit":True}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("windows", "linux"), required=True)
    parser.add_argument("--group", choices=("mature", "main", *GROUPS), required=True)
    parser.add_argument("--material-domain", choices=("default", "off", "on"), default="default")
    parser.add_argument("--static-region-cache", choices=("off", "on"), default="off")
    parser.add_argument("--static-region-trace", action="store_true")
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--native-candidate", type=Path)
    parser.add_argument("--runtime-artifact", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.admission003.scoped-candidate.v1", "status": "running",
        "scope": "Original scoped cases; independent full-suite and portable qualification still required",
        "group": args.group, "material_domain_requested": args.material_domain,
        "static_region_cache_requested": args.static_region_cache,
        "static_region_trace_requested": args.static_region_trace,
        "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "full_qualification": False, "physical_acceptance": False,
        "shader_cache_coldness": "unverified; isolated profiles only", "cases": [], "errors": []}
    receipt = output / "scoped-candidate.json"
    runner.write_json(receipt, report)
    started = time.monotonic()
    try:
        require((sys.platform == "win32") == (args.platform == "windows"), "Actual selected OS required")
        with windows.metadata_budget():
            report["source"] = source_identity(args.expected_source)
            if args.platform == "windows":
                require(args.native_candidate is not None and not args.godot and not args.runtime_artifact,
                        "Windows requires fresh native-candidate and official archive")
                identity = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
                native_sha = identity["cybersand_runtime"]["sha256"]
                godot, engine = windows.prepare_godot(args.godot_archive.resolve())
            else:
                require(args.runtime_artifact is not None and args.godot is not None and not args.native_candidate,
                        "Linux requires independent runtime artifact and official archive executable")
                native, rapier = runner.runtime_paths()
                identity = runner.verify_source_built_runtime(args.runtime_artifact, args.expected_source, native, rapier)
                native_sha = identity["native_sha256"]
                godot = args.godot.resolve()
                engine = foundation.prepare_linux_godot(godot, args.godot_archive.resolve())
            report.update(runtime=identity, engine=engine)
        cases = select_cases(args.group, args.platform, runner.discover_cases())
        report["plan"] = [runner.case_dict(case) for case in cases]
        report["planned_process_repetitions"] = dict(Counter(case.name for case in cases))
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
                **runner.native_qualification_environment(native_sha, args.expected_source))
            environment.update(material_domain_environment(args.material_domain))
            environment.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="1" if args.static_region_cache == "on" else "0",
                               CYBERSAND_PALETTE_STATIC_REGION_TRACE="1" if args.static_region_trace else "0")
            if args.group in ("main", "mature") and index:
                environment["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(directory / "installed-world.json")
                environment["CYBERSAND_LAUNCH_QUIT_AFTER_READY"] = "0"
                if args.group == "main":
                    environment["CYBERSAND_CUMULATIVE_CAPTURE"] = str(directory / "captures")
            record, failed = runner.run_case(str(godot), case, directory,
                                             "preflight" if index == 0 else "case", env=environment)
            entry = {"case": runner.case_dict(case), "process": record,
                "log_sha256": runner.sha256(directory / record["log"]), "failed": failed,
                "case_process_repetition": 1 + sum(row["case"]["name"] == case.name for row in report["cases"]),
                "profile_roots": {key: environment[key] for key in (
                    "APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")}}
            report["cases"].append(entry)
            try:
                if case.name == "test_liquid_desktop_default_host":
                    entry["liquid_natural_completion"] = validate_liquid_host(
                        (directory / record["log"]).read_text(encoding="utf-8", errors="replace"), record)
                if (index and case.name in ("test_palette_material_domain_render", *MASK_CASES)
                        and args.platform == "windows" and not failed):
                    entry["numerical"] = validate_domain_render((directory / record["log"]).read_text(encoding="utf-8", errors="replace"),
                        mask_coverage=case.name in MASK_CASES, batch=MASK_CASES.get(case.name))
                if index and case.name in REGION_CONTROLS and not failed:
                    hashes = {key: runner.sha256(ROOT / path) for key, path in {
                        "shader_sha256": "godot/shaders/material_palette.gdshader",
                        "helper_sha256": "godot/scripts/palette_static_region_cache.gd",
                        "certificate_sha256": "godot/scripts/palette_material_domain_certificate.gd",
                        "fixture_sha256": "godot/tests/probe_palette_static_region.gd",
                        "oracle_sha256": "godot/tests/probe_foundation_palette_prepass.gd",
                        "hdr_reader_sha256": "godot/tests/hdr_framebuffer_readback.gd",
                    }.items()}
                    validator = static_region_readback.validate_render
                    if case.name in ("test_palette_static_region_cache_domain_render", "test_palette_static_region_prefix_render"):
                        hashes["base_fixture_sha256"] = hashes["fixture_sha256"]
                        hashes["fixture_sha256"] = runner.sha256(ROOT / "godot/tests/probe_palette_static_region_domain.gd")
                        hashes["selector_sha256"] = runner.sha256(ROOT / "godot/scripts/palette_shader_selector.gd")
                        validator = static_region_readback.validate_domain_render
                    if case.name == "test_palette_static_region_prefix_render":
                        hashes["domain_fixture_sha256"] = hashes["fixture_sha256"]
                        hashes["fixture_sha256"] = runner.sha256(ROOT / "godot/tests/probe_palette_static_region_prefix.gd")
                        validator = static_region_readback.validate_prefix_render
                    entry["regional_numerical"] = validator(
                        (directory / record["log"]).read_text(encoding="utf-8", errors="replace"),
                        args.expected_source, args.platform, hashes, presentation.hdr_readback_control_complete)
                ready = directory / "installed-world.json"
                if ready.is_file():
                    entry["installed_world"] = json.loads(ready.read_text(encoding="utf-8"))
                if args.group == "main" and index and not failed:
                    require(ready.is_file() and entry["installed_world"].get("first_requested_world_drawn") is True,
                            "Main's actual requested-world return is missing")
                if args.platform == "windows" and index and args.group in ("main", "mature") and not failed:
                    raw = (directory / record["log"]).read_text(encoding="utf-8", errors="replace")
                    entry["installed_world_raw_rows"] = validate_readiness_log(raw, entry.get("installed_world", {}), args.material_domain, args.group)
                    entry["variant_scope"] = validate_installed_world(entry.get("installed_world", {}), args.material_domain, args.group)
                    if args.group == "mature":
                        entry["original_mature_terminal"] = validate_mature_terminal(raw, record, args.expected_source)
                if index and args.static_region_trace:
                    entry["regional_diagnostic"] = static_region_readback.validate_trace(
                        (directory / record["log"]).read_text(encoding="utf-8", errors="replace"), args.expected_source,
                        entry.get("installed_world", {}).get("process_id"))
            except (ValueError, KeyError, OSError) as error:
                entry["failed"] = True
                entry["reader_error"] = str(error)
            runner.write_json(receipt, report)
            if failed and index == 0:
                break
        with windows.metadata_budget():
            report["source_drift"] = source_identity(args.expected_source) != report["source"]
            require(not report["source_drift"], "Source/runtime changed while executing")
        require(len(report["cases"]) == len(cases) + 1, "Incomplete scoped population")
        report["status"] = "failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - started
    runner.write_json(receipt, report)
    print(json.dumps({"status": report["status"], "group": args.group, "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
