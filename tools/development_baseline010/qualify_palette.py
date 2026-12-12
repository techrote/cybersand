#!/usr/bin/env python3
"""Execute the unchanged bounded palette controls on exact candidate bytes.

This is the source guard, original 59-row rendering population and original
five-row mask batch 2. It does not qualify all 31 rendered mask variants.
"""
from __future__ import annotations

import argparse
import importlib
import json
from pathlib import Path
import sys

import common as c

NAMES = ("test_palette_material_domain", "test_palette_material_domain_render",
         "test_palette_material_domain_masks_batch2_render")


def records(raw: str, marker: str) -> list[dict]:
    return [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]


def validate_render(raw: str, platform: str, batch: bool, original) -> dict:
    # Keep the original Windows reader, including its actual ANGLE predicate.
    if platform == "windows":
        original.validate_domain_render(raw, mask_coverage=batch, batch=2 if batch else None)
    summaries = records(raw, "PALETTE_MATERIAL_DOMAIN_RENDER_RESULT ")
    c.require(len(summaries) == 1, "Missing or duplicated original render terminal")
    result = summaries[0]
    count = 5 if batch else 59
    c.require(result.get("rows") == result.get("exact_rows") == result.get("adverse_rows") == count and
              result.get("failures") == 0 and result.get("smoke_only") is False and
              result.get("additional_mask_coverage") is batch and
              result.get("driver") == ("opengl3_angle" if platform == "windows" else "opengl3") and
              result.get("forced_angle_source") is True,
              "Original raw HDR population, exactness, adverse controls or actual driver differs")
    c.require(original.presentation.hdr_readback_control_complete(raw),
              "Original lossless HDR readback control is incomplete")
    rows = records(raw, "PALETTE_MATERIAL_DOMAIN_RENDER_ROW ")
    c.require(len(rows) == len({row.get("name") for row in rows}) == count and
              all(row.get("exact") is True and row.get("adverse_control_differs") is True for row in rows),
              "Missing, duplicated or inexact raw HDR rows")
    c.require(all(row.get("variant", {}).get("variant") == "angle_bounded_crossfade" and
                  row["variant"].get("program_specialization") ==
                  ("material_domain" if row.get("domain", {}).get("active") is True else "none") for row in rows),
              "Original precision contract or actual specialization differs")
    if batch:
        expected = original.MASK_BATCHES[2]
        population = sorted(set(range(32)) - {31, 30, 29, 27, 23, 15})
        c.require(result.get("additional_mask_batch") == 2 and result.get("additional_mask_population") == 26 and
                  result.get("mask_population_indices") == [population.index(mask) for mask in expected] and
                  {row.get("domain", {}).get("absent_families") for row in rows} == set(expected) and
                  all(row.get("name") == "mask_" + str(row["domain"]["absent_families"]) and
                      row["domain"].get("active") is True for row in rows),
                  "Original five-row batch 2 identity or population ordinals differ")
    else:
        c.require(all(row.get("domain", {}).get("active") is True and
                      row["domain"].get("absent_families", 0) > 0 for row in rows),
                  "Original 59-row population did not exercise active variants")
        retained = records(raw, "PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_RESULT ")
        c.require(len(retained) == 1 and retained[0].get("rows") == retained[0].get("exact_rows") ==
                  retained[0].get("adverse_rows") == retained[0].get("retained_rows") == 2 and
                  retained[0].get("failures") == 0,
                  "Original additive R8/RG8 retained-publication controls differ")
    return {"summary": result, "rows": rows,
            "original_windows_reducer_applied": platform == "windows"}


def qualify(godot: Path, package: Path, runtime: Path, output: Path) -> dict:
    c.require(not output.exists(), "Preserve earlier palette qualification attempts")
    output.mkdir(parents=True)
    build = c.verify_runtime(runtime)
    join = json.loads((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_text(encoding="utf-8"))
    source, tree = c.git("rev-parse", "HEAD"), c.git("rev-parse", "HEAD^{tree}")
    c.require(join["application_source"] == source and join["application_tree"] == tree and
              join["native_sha256"] == build["native_sha256"], "Palette source/runtime staging differs")
    c.git("diff", "--exit-code", "HEAD", "--", "tools")
    immutable = c.inventory(package)
    c.write(output / "immutable-inputs.json", immutable)
    sys.path.insert(0, str(c.ROOT / "tools/ci"))
    original_path = c.ROOT / "tools/admission_003/completion_002/qualification/run_candidate_controls.py"
    sys.path.insert(0, str(original_path.parent))
    original = importlib.import_module("run_candidate_controls")
    runner = original.runner
    policy = runner.execution_policy
    environment = importlib.import_module("stress_physical_godot").case_environment
    runner.ROOT = package
    policy.ROOT, policy.POLICY_PATH = package, package / "godot/tests/support/ci_execution_policy.json"
    discovered = runner.discover_cases(root=package, platform=build["platform"])
    candidates = original.select_cases("source-controls", build["platform"], discovered) + \
        original.select_cases("render-controls", build["platform"], discovered)
    cases = [next(case for case in candidates if case.name == name) for name in NAMES]
    c.require(all(case.timeout <= 1200 for case in cases), "Original palette deadline exceeds reviewed ceiling")
    report = {"schema": "cybersand-development-baseline010-palette-controls-v1", "status": "RUNNING",
              "source_commit": source, "source_tree": tree, "platform": build["platform"],
              "native_sha256": build["native_sha256"], "runtime_manifest_sha256": c.sha(runtime / c.NAME),
              "runtime_build_source": build["source_commit"], "original_reader_sha256": c.sha(original_path),
              "bounded_subset": True, "all_rendered_masks_qualified": False,
              "scope": "all31 source transforms; original default59 and original mask batch2; exact HDR and adverse controls",
              "plan": [runner.case_dict(case) for case in cases], "cases": [], "errors": []}

    def save():
        c.write(output / "PALETTE-CONTROLS.json", report)

    save()
    import_case = runner.Case("project-import", ("--editor", "--import", "--quit"), 600, 3.0)
    for case in (import_case, *cases):
        location = output / case.name
        location.mkdir()
        row = {"name": case.name, "status": "RUNNING"}
        report["cases"].append(row)
        try:
            c.verify_inventory(package, immutable)
            env = environment(output / "userdata" / case.name)
            for key in list(env):
                if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "PAINT_", "STRATA_")) and key != policy.SCALE_ENV:
                    del env[key]
            env.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_SOURCE_TREE=tree,
                       CYBERSAND_SHADER_CACHE_STATE="fresh-isolated-profile",
                       CYBERSAND_SHADER_CAPTURE=str(location / "captures"), CYBERSAND_PALETTE_STATIC_REGION_CACHE="0")
            process, failed = runner.run_case(str(godot), case, location, "case", env=env, observe_process_tree=True)
            row["process"] = process
            c.write(location / "process.json", process)
            c.require(not failed and process.get("status") == "passed" and process.get("returncode") == 0 and
                      process.get("natural_completion") is True and not process.get("skip_messages"),
                      "Original palette process did not complete successfully")
            raw = (location / process["log"]).read_text(encoding="utf-8", errors="replace")
            if case.name != "project-import":
                contexts = records(raw, "PALETTE_QUALIFICATION_CONTEXT ")
                fixture = case.flags[case.flags.index("--script") + 1]
                engine_hashes = {c.sha(godot)}
                gui = godot.with_name("Godot_v4.7-stable_win64.exe")
                if build["platform"] == "windows" and gui.is_file():
                    engine_hashes.add(c.sha(gui))
                c.require(len(contexts) == 1 and contexts[0].get("source_revision") == source and
                          contexts[0].get("fixture") == fixture and
                          contexts[0].get("fixture_sha256") == c.sha(package / "godot" / fixture.removeprefix("res://")) and
                          contexts[0].get("engine_sha256") in engine_hashes,
                          "Actual original fixture, engine or source identity differs")
                row["context"] = contexts[0]
            if case.name == NAMES[0]:
                result = records(raw, "PALETTE_MATERIAL_DOMAIN_RESULT ")
                c.require(len(result) == 1 and type(result[0].get("checks")) is int and result[0]["checks"] > 0 and
                          result[0].get("failures") == 0 and result[0].get("native_domain") is True,
                          "Original source/ownership guard is incomplete")
                row["receipt"] = result[0]
                c.require(result[0].get("source_sha256") == c.sha(package / "godot/shaders/material_palette.gdshader"),
                          "Source guard observed another palette shader")
            elif case.name in NAMES[1:]:
                row["numerical"] = validate_render(raw, build["platform"], case.name == NAMES[2], original)
                c.require(row["numerical"]["summary"].get("source_sha256") ==
                          c.sha(package / "godot/shaders/material_palette.gdshader"),
                          "Rendered control observed another palette shader")
            c.verify_inventory(package, immutable)
            row["status"] = "PASS"
        except Exception as error:
            row.update(status="FAIL", error=type(error).__name__ + ": " + str(error))
            report["errors"].append(case.name + ": " + row["error"])
        save()
    try:
        c.verify_inventory(package, immutable)
        c.verify_runtime(runtime)
        c.git("diff", "--exit-code", "HEAD", "--", "tools")
        c.require(c.git("rev-parse", "HEAD") == source and c.git("rev-parse", "HEAD^{tree}") == tree,
                  "Palette qualification source revision changed during execution")
        report["immutable_inputs_unchanged"] = True
    except Exception as error:
        report["errors"].append("final custody: " + type(error).__name__ + ": " + str(error))
        report["immutable_inputs_unchanged"] = False
    report["status"] = "FAIL" if report["errors"] else "PASS"
    save()
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "package", "runtime", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    report = qualify(args.godot.resolve(), args.package.resolve(), args.runtime.resolve(), args.output.resolve())
    print(json.dumps({"status": report["status"], "errors": report["errors"]}))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
