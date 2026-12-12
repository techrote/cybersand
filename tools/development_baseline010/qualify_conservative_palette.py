#!/usr/bin/env python3
"""Additional exact-domain/program proof; the original palette campaign is intact."""
from __future__ import annotations

import argparse
import hashlib
import importlib
import json
from pathlib import Path
import re
import sys

import common as c
import rendering_profile as profile

sys.path.insert(0, str(c.ROOT / "tools/ci"))
from ci_json import loads_json

CONTROL = "test_palette_conservative_program"
RENDER = "test_palette_conservative_program_render"
CONTROL_MARKER = "PALETTE_CONSERVATIVE_PROGRAM_RESULT "
RENDER_MARKER = "PALETTE_CONSERVATIVE_PROGRAM_RENDER_RESULT "
ROW_MARKER = "PALETTE_CONSERVATIVE_PROGRAM_RENDER_ROW "
PROGRAM30 = "c8b81a591200b708bd6ee8c1a2f4cdf5fe7df64185de8c190fab8c4ac799ef16"


def records(raw: str, marker: str) -> list[dict]:
    return [loads_json(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]


def validate_control(raw: str, shader_sha: str) -> dict:
    rows = records(raw, CONTROL_MARKER)
    c.require(len(rows) == 1, "Conservative source-control terminal missing or duplicated")
    result = rows[0]
    c.require(type(result.get("checks")) is int and result["checks"] == 338 and result.get("failures") == [] and
              result.get("policy") == profile.EVALUATOR_POLICY and result.get("exact_domains") == [31, 30, 7] and
              result.get("selected_programs") == [30, 7] and result.get("source_sha256") == shader_sha,
              "Conservative complete-domain/resource control failed or changed its scope")
    return result


def validate_render(raw: str, platform: str, shader_sha: str) -> dict:
    original = importlib.import_module("probe_foundation_display_split")
    c.require(original.hdr_readback_control_complete(raw), "Original lossless HDR readback control is incomplete")
    summaries = records(raw, RENDER_MARKER)
    c.require(len(summaries) == 1, "Conservative render terminal missing or duplicated")
    summary = summaries[0]
    c.require(all(type(summary.get(k)) is int and summary[k] == 18 for k in ("rows", "exact_rows", "adverse_rows")) and
              type(summary.get("failures")) is int and summary["failures"] == 0 and
              summary.get("policy") == profile.EVALUATOR_POLICY and summary.get("forced_angle_source") is True and
              summary.get("source_sha256") == shader_sha and
              summary.get("driver") == ("opengl3_angle" if platform == "windows" else "opengl3"),
              "Conservative exact18 population, adverse controls or actual driver differs")
    rows = records(raw, ROW_MARKER)
    c.require(len(rows) == len({row.get("name") for row in rows}) == 18, "Conservative rows missing or duplicated")
    expected = {(channels, kind, blend) for channels in (1, 2)
                for kind in ("legacy", "current_building", "previous_building") for blend in (0, 0.375, 1)}
    population = set()
    for row in rows:
        channels, kind, blend = row.get("channels"), row.get("kind"), row.get("blend")
        c.require(type(channels) is int and type(kind) is str and type(blend) in (int, float),
                  "Conservative row has invalid population types")
        population.add((channels, kind, blend))
        domain, variant = row.get("domain", {}), row.get("variant", {})
        exact = 31 if kind == "legacy" else 30
        c.require(domain.get("active") is True and type(domain.get("exact_absent_families")) is int and
                  domain["exact_absent_families"] == exact and type(domain.get("absent_families")) is int and
                  domain["absent_families"] == 30 and 30 & exact == 30,
                  "Rendered program is not justified by both exact material planes")
        c.require(variant.get("variant") == "angle_bounded_crossfade" and
                  variant.get("program_specialization") == "material_domain" and
                  type(variant.get("absent_material_families")) is int and variant["absent_material_families"] == 30 and variant.get("source_bound") is True and
                  variant.get("source_file_bound") is True and variant.get("source_sha256") == shader_sha and
                  variant.get("source_file_sha256") == shader_sha and variant.get("variant_sha256") == PROGRAM30,
                  "Conservative rows did not use the same exact source-bound program30")
        c.require(row.get("valid") is True and row.get("exact") is True and row.get("adverse_control_differs") is True and
                  type(row.get("format")) is int and row["format"] == 11 and row.get("first_difference") == {} and
                  profile.same(row.get("changed_bounds"), [0, 0, 0, 0]) and
                  all(type(row.get(k)) in (int, float) and row[k] == 0 for k in
                      ("changed_pixels", "max_linear_rgb", "max_relative_rgb", "max_alpha",
                       "max_rgba8_code_delta", "changed_rgba8_channels")) and
                  re.fullmatch(r"[0-9a-f]{64}", str(row.get("direct_sha256", ""))) is not None and
                  row.get("direct_sha256") == row.get("cached_sha256"),
                  "Conservative first-frame raw HDR equality or changed-player adverse failed")
    c.require(population == expected, "Conservative R8/RG8, current/previous or blend population differs")
    return {"summary": summary, "rows": rows, "original_hdr_readback_control_applied": True}


def qualify(godot: Path, package: Path, runtime: Path, output: Path) -> dict:
    c.require(not output.exists(), "Preserve earlier conservative palette evidence")
    output.mkdir(parents=True)
    build = c.verify_runtime(runtime)
    c.require(not (package / "godot/.godot").exists(), "Conservative render proof requires a freshly staged project, never a PAINT or earlier render cache")
    join = loads_json((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_bytes())
    source, tree = c.git("rev-parse", "HEAD"), c.git("rev-parse", "HEAD^{tree}")
    c.require(join["application_source"] == source and join["application_tree"] == tree and
              join["runtime_manifest_sha256"] == c.sha(runtime / c.NAME), "Conservative staged source/runtime differs")
    immutable = c.inventory(package)
    c.write(output / "immutable-inputs.json", immutable)
    c.write(output / "APPLICATION-RUNTIME-JOIN.json", join)
    runner = importlib.import_module("run_godot_regressions")
    policy = runner.execution_policy
    environment = importlib.import_module("stress_physical_godot").case_environment
    runner.ROOT = package
    policy.ROOT, policy.POLICY_PATH = package, package / "godot/tests/support/ci_execution_policy.json"
    shader_sha = c.sha(package / "godot/shaders/material_palette.gdshader")
    engine_hashes = [c.sha(godot)]
    gui = godot.with_name("Godot_v4.7-stable_win64.exe")
    if build["platform"] == "windows" and gui.is_file():
        engine_hashes.append(c.sha(gui))
    report = {"schema": "cybersand-development-baseline010-conservative-palette-v1", "status": "RUNNING",
              "source_commit": source, "source_tree": tree, "platform": build["platform"],
              "native_sha256": build["native_sha256"], "runtime_manifest_sha256": c.sha(runtime / c.NAME),
              "runtime_build_source": build["source_commit"], "engine_sha256": engine_hashes,
              "shader_sha256": shader_sha, "rendering_profile": profile.contract(profile.EVALUATOR_POLICY),
              "fresh_independent_user_data": True, "paint_user_data_or_cache_reused": False,
              "fresh_project_cache": True, "staged_project": str(package),
              "original_palette_populations_unchanged": True, "timing_acceptance": False,
              "cases": [], "errors": []}

    def save():
        c.write(output / "CONSERVATIVE-PALETTE.json", report)

    save()
    for name, graphical, ceiling in (("project-import", False, 600), (CONTROL, False, 120), (RENDER, True, 1200)):
        location = output / name
        location.mkdir()
        row = {"name": name, "status": "RUNNING", "deadline_seconds": ceiling}
        report["cases"].append(row)
        try:
            c.verify_inventory(package, immutable)
            env = environment(output / "userdata" / name)
            for key in list(env):
                if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "PAINT_", "STRATA_")) and key != policy.SCALE_ENV:
                    del env[key]
            env.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_SOURCE_TREE=tree,
                       CYBERSAND_SHADER_CACHE_STATE="fresh-isolated-profile",
                       CYBERSAND_SHADER_CAPTURE=str(location / "captures"), CYBERSAND_PALETTE_STATIC_REGION_CACHE="0")
            env[profile.VARIABLE] = profile.EVALUATOR_POLICY
            flags = ("--editor", "--import", "--quit") if name == "project-import" else ("--script", "res://tests/" + name + ".gd")
            if graphical:
                flags = ("--rendering-driver", "opengl3_angle" if build["platform"] == "windows" else "opengl3", *flags)
            case = runner.Case(name, flags, ceiling, 60.0, requires_display=graphical)
            print("CONSERVATIVE_PALETTE_CASE_START", name, ceiling, flush=True)
            process, failed = runner.run_case(str(godot), case, location, "case", env=env, observe_process_tree=True)
            row["process"] = process
            c.write(location / "process.json", process)
            c.require(not failed and process.get("status") == "passed" and process.get("returncode") == 0 and
                      process.get("natural_completion") is True and not process.get("skip_messages"),
                      "Conservative control did not complete naturally")
            raw = (location / process["log"]).read_text(encoding="utf-8", errors="replace")
            if name == CONTROL:
                row["receipt"] = validate_control(raw, shader_sha)
            elif name == RENDER:
                contexts = records(raw, "PALETTE_QUALIFICATION_CONTEXT ")
                fixture = "res://tests/" + name + ".gd"
                c.require(len(contexts) == 1 and contexts[0].get("source_revision") == source and
                          contexts[0].get("fixture") == fixture and contexts[0].get("fixture_sha256") ==
                          c.sha(package / "godot/tests" / (name + ".gd")) and
                          contexts[0].get("engine_sha256") in engine_hashes and
                          contexts[0].get("cache_state") == "fresh-isolated-profile",
                          "Actual conservative fixture, engine, source or cold profile differs")
                row["context"] = contexts[0]
                row["numerical"] = validate_render(raw, build["platform"], shader_sha)
            c.verify_inventory(package, immutable)
            row["status"] = "PASS"
        except Exception as error:
            row.update(status="FAIL", error=type(error).__name__ + ": " + str(error))
            report["errors"].append(name + ": " + row["error"])
        print("CONSERVATIVE_PALETTE_CASE_TERMINAL", name, row["status"], flush=True)
        save()
    try:
        c.verify_inventory(package, immutable)
        c.verify_runtime(runtime)
        c.git("diff", "--exit-code", "HEAD", "--", "tools", "godot")
        c.require(c.git("rev-parse", "HEAD") == source and c.git("rev-parse", "HEAD^{tree}") == tree,
                  "Conservative source revision changed during execution")
        c.require(c.sha(godot) in engine_hashes, "Conservative engine changed during execution")
        report["immutable_inputs_unchanged"] = True
    except Exception as error:
        report["errors"].append("Final custody: " + type(error).__name__ + ": " + str(error))
        report["immutable_inputs_unchanged"] = False
    report["status"] = "FAIL" if report["errors"] else "PASS"
    save()
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "package", "runtime", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    result = qualify(args.godot.resolve(), args.package.resolve(), args.runtime.resolve(), args.output.resolve())
    print(json.dumps({"status": result["status"], "errors": result["errors"]}))
    return int(result["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
