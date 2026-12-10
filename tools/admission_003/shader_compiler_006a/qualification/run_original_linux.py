#!/usr/bin/env python3
"""Execute original Linux shader controls using the exact retained B binaries.

The domain fixture deliberately selects bounded source on actual native GL.
This is its original Linux population, separate from the native historical atlas
and from actual ANGLE. No case graph, clock, original fixture or regional reader
is changed. The two small additive readbacks below preserve the Windows reader
predicates while requiring the original Linux driver identity instead.
"""
from __future__ import annotations

import argparse
from collections import Counter
import json
import os
from pathlib import Path
import re
import sys
import time

import run_original_controls as common
import linux_runtime

ROOT = common.ROOT
require, sha, json_rows = common.require, common.sha, common.json_rows
scoped, runner, windows = common.modules()
presentation, MASK_BATCHES = scoped.presentation, scoped.MASK_BATCHES
GROUPS = ("source-controls", "render-controls", "region-render-controls")


def validate_domain_render_linux(raw, mask_coverage=False, batch=None):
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
    require(result.get("driver") == "opengl3", "Actual original Linux OpenGL3 control did not execute")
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


def validate_side_linux(raw):
    """Replay the original B crosswalk's alpha-word and RGB-bit expectations."""
    alphas, rgbs = json_rows(raw, "PALETTE_SIDE_ALPHA_TRANSPORT "), json_rows(raw, "PALETTE_SIDE_RGB_TRANSPORT ")
    require(len(alphas) == len(rgbs) == 1, "Missing/duplicated side-transport completion")
    alpha, rgb = alphas[0], rgbs[0]
    palette = (ROOT / "godot/shaders/material_palette.gdshader").read_bytes()
    functions = palette[palette.index(b"float material_side_rgb_component("):palette.index(b"vec4 material_side_colour(")]
    fixture = (ROOT / "godot/tests/test_palette_side_alpha_transport_render.gd").read_text()
    match = re.search(r"var expected: Array\[int\] = \[([^\]]+)\]", fixture)
    require(match is not None, "Original side-transport expected words missing")
    expected = [int(value.strip(), 0) for value in match[1].split(",")]
    values = rgb.get("values", [])
    require(alpha.get("failures") == rgb.get("failures") == 0 and alpha.get("values") == 5127
            and alpha.get("mismatches") == [] and alpha.get("production_sha256") == sha(palette)
            and alpha.get("functions_sha256") == sha(functions) and alpha.get("driver") == "opengl3"
            and len(values) == len(expected) == 26
            and [value.get("expected_bits") for value in values] == expected
            and all(value.get("expected_bits") == value.get("observed_bits") for value in values),
            "Original side-transport precision failed")
    return {"alpha": alpha, "rgb": rgb}


def validate_control(case, raw, source):
    # Reject duplicate JSON keys and nonfinite values before the unchanged
    # original readers receive any emitted JSON terminal/row evidence.
    for line in raw.splitlines():
        if line.startswith(("PALETTE_", "HDR_")) and " {" in line:
            common.strict_json(line.split(" ", 1)[1])
    result = {}
    if case.name in common.SOURCE_MARKERS or case.name == "test_presentation_material_domain":
        result["source_control"] = common.validate_source_control(case.name, raw)
    if case.name in ("test_palette_material_domain_render", *scoped.MASK_CASES):
        result["numerical"] = validate_domain_render_linux(raw, mask_coverage=case.name in scoped.MASK_CASES,
                                                           batch=scoped.MASK_CASES.get(case.name))
        footer = result["numerical"]["summary"]
        require(footer.get("forced_angle_source") is True
                and footer.get("source_sha256") == sha((ROOT / "godot/shaders/material_palette.gdshader").read_bytes()),
                "Original Linux forced bounded source/candidate identity differs")
    if case.name == "test_palette_material_domain_render":
        result["retained_binding"] = common.validate_retained(raw)
    if case.name == "test_palette_side_alpha_transport_render":
        result["side_transport"] = validate_side_linux(raw)
    if case.name in scoped.REGION_CONTROLS:
        hashes = {key: runner.sha256(ROOT / path) for key, path in {
            "shader_sha256": "godot/shaders/material_palette.gdshader", "helper_sha256": "godot/scripts/palette_static_region_cache.gd",
            "certificate_sha256": "godot/scripts/palette_material_domain_certificate.gd", "fixture_sha256": "godot/tests/probe_palette_static_region.gd",
            "oracle_sha256": "godot/tests/probe_foundation_palette_prepass.gd", "hdr_reader_sha256": "godot/tests/hdr_framebuffer_readback.gd"}.items()}
        validator = scoped.static_region_readback.validate_render
        if case.name in ("test_palette_static_region_cache_domain_render", "test_palette_static_region_prefix_render"):
            hashes["base_fixture_sha256"] = hashes["fixture_sha256"]
            hashes["fixture_sha256"] = runner.sha256(ROOT / "godot/tests/probe_palette_static_region_domain.gd")
            hashes["selector_sha256"] = runner.sha256(ROOT / "godot/scripts/palette_shader_selector.gd")
            validator = scoped.static_region_readback.validate_domain_render
        if case.name == "test_palette_static_region_prefix_render":
            hashes["domain_fixture_sha256"] = hashes["fixture_sha256"]
            hashes["fixture_sha256"] = runner.sha256(ROOT / "godot/tests/probe_palette_static_region_prefix.gd")
            validator = scoped.static_region_readback.validate_prefix_render
        result["regional_numerical"] = validator(raw, source, "linux", hashes, presentation.hdr_readback_control_complete)
    require(result, "Unregistered Linux numerical/source control")
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--runtime-artifact", type=Path, required=True)
    parser.add_argument("--group", choices=GROUPS, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.006a.original-linux-controls.v1", "status": "running", "errors": [], "cases": [],
              "group": args.group, "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT"),
              "scope": __doc__, "application_admission": False, "runtime_publication": False,
              "actual_ANGLE_claim": False, "native_historical_atlas_claim": False,
              "shader_cache_coldness": "Each actual process receives seven new profile roots; shared project .godot retained; owned cache inventories sealed at Popen; global driver/GPU coldness unverified"}
    receipt = out / "original-linux-controls.json"
    def save(): receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    save()
    started = time.monotonic()
    try:
        require(sys.platform.startswith("linux") and os.environ.get("DISPLAY"), "Actual Linux graphical host required")
        require(os.environ.get("LIBGL_ALWAYS_SOFTWARE") == "1" and os.environ.get("GALLIVM_PERF") == "nopt",
                "Original Linux software-renderer configuration differs")
        report["observer_inputs"] = common.observer_identity()
        report["original_registration"] = common.original_registration(args.expected_source)
        report["original_linux_inputs"] = linux_runtime.original_linux_inputs()
        with windows.metadata_budget():
            report["source"] = scoped.source_identity(args.expected_source)
            report["runtime"] = linux_runtime.verify_runtime(args.runtime_artifact.resolve(), runner, windows)
            godot = args.godot.resolve()
            report["engine"] = scoped.foundation.prepare_linux_godot(godot, args.godot_archive.resolve())
        cases = scoped.select_cases(args.group, "linux", runner.discover_cases())
        report["plan"] = [runner.case_dict(case) for case in cases]
        report["planned_process_repetitions"] = dict(Counter(case.name for case in cases))
        report["planned_processes_including_import"] = len(cases) + 1
        domain = "default" if args.group == "region-render-controls" else "off"
        report["material_domain"] = domain
        import_case = runner.Case("import", ("--editor", "--quit"), runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        for index, case in enumerate([import_case, *cases]):
            directory = out / (str(index).zfill(2) + "-" + case.name)
            directory.mkdir()
            base = {key: value for key, value in os.environ.items() if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            environment = scoped.fresh_environment(out / "profiles", str(index), base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                               GODOT_SILENCE_ROOT_WARNING="1", **scoped.material_domain_environment(domain))
            # This provider artifact was actually built at B, with canonical
            # binary equality to genuine 5feaf97 separately proved above.
            environment.update(runner.native_qualification_environment(report["runtime"]["native_sha256"], common.BASELINE))
            environment.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="1" if args.group == "region-render-controls" else "0",
                               CYBERSAND_PALETTE_STATIC_REGION_TRACE="0")
            record, failed, observations = common.run_observed_case(scoped, runner, godot, case, directory,
                "preflight" if index == 0 else "case", environment, out / "profiles" / str(index), report["source"])
            raw = (directory / record["log"]).read_bytes()
            entry = {"case": runner.case_dict(case), "process": record, "log_sha256": sha(raw), "failed": failed,
                     "case_process_repetition": 1, "prelaunch_cache_observations": observations,
                     "profile_roots": {key: environment[key] for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")}}
            report["cases"].append(entry)
            try:
                common.validate_process(record, raw, case.timeout)
                engines = [row for row in observations if row.get("launch", {}).get("kind") == "direct_engine"]
                require(len(engines) == 1 and engines[0]["seal"]["complete"] is True,
                        "Owned Linux engine prelaunch cache observation incomplete")
                if index: entry["readback"] = validate_control(case, raw.decode("utf-8", errors="strict"), args.expected_source)
            except Exception as error:
                entry["failed"] = True
                entry["reader_error"] = type(error).__name__ + ": " + str(error)
            save()
            if entry["failed"] and index == 0: break
        with windows.metadata_budget():
            require(scoped.source_identity(args.expected_source) == report["source"], "Linux source/runtime drifted during execution")
            require(linux_runtime.verify_runtime(args.runtime_artifact.resolve(), runner, windows) == report["runtime"],
                    "Original retained Linux runtime changed during execution")
        require(common.observer_identity() == report["observer_inputs"]
                and linux_runtime.original_linux_inputs() == report["original_linux_inputs"], "Linux observer changed during execution")
        require(len(report["cases"]) == len(cases) + 1, "Incomplete original Linux population")
        report["status"] = "failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - started
    save()
    print(json.dumps({"status": report["status"], "group": args.group, "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())

