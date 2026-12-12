#!/usr/bin/env python3
"""Separate compact-v2 proof; original, conservative and compact-v2 campaigns remain intact."""
from __future__ import annotations

import argparse
import hashlib
import importlib
import json
from pathlib import Path
import re
import subprocess
import sys

import common as c
import rendering_profile as profile

sys.path.insert(0, str(c.ROOT / "tools/ci"))
from ci_json import loads_json

CONTROL = "test_palette_compact_v2"
RENDER = "test_palette_compact_v2_render"
CONTROL_MARKER = "PALETTE_COMPACT_V2_RESULT "
RENDER_MARKER = "PALETTE_COMPACT_V2_RENDER_RESULT "
ROW_MARKER = "PALETTE_COMPACT_V2_RENDER_ROW "
PROGRAM30 = "7e38d19bea4180e7915ede19850813c7c83aa87b4ac05a0cc66382b251b86068"


def records(raw: str, marker: str) -> list[dict]:
    return [loads_json(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]


def validate_control(raw: str, shader_sha: str) -> dict:
    rows = records(raw, CONTROL_MARKER)
    c.require(len(rows) == 1, "Compact source-control terminal missing or duplicated")
    result = rows[0]
    c.require(type(result.get("checks")) is int and result["checks"] == 419 and result.get("failures") == [] and
              result.get("policy") == profile.COMPACT_V2_POLICY and result.get("exact_domains") == [31, 30, 7] and
              result.get("selected_programs") == [30, 7] and result.get("source_sha256") == shader_sha,
              "Compact complete-domain/resource control failed or changed its scope")
    return result


def validate_render(raw: str, platform: str, shader_sha: str) -> dict:
    original = importlib.import_module("probe_foundation_display_split")
    c.require(original.hdr_readback_control_complete(raw), "Original lossless HDR readback control is incomplete")
    summaries = records(raw, RENDER_MARKER)
    c.require(len(summaries) == 1, "Compact render terminal missing or duplicated")
    summary = summaries[0]
    c.require(all(type(summary.get(k)) is int and summary[k] == 48 for k in ("rows", "exact_rows", "adverse_rows")) and
              type(summary.get("failures")) is int and summary["failures"] == 0 and
              summary.get("policy") == profile.COMPACT_V2_POLICY and summary.get("forced_angle_source") is True and
              summary.get("source_sha256") == shader_sha and
              summary.get("driver") == ("opengl3_angle" if platform == "windows" else "opengl3"),
              "Compact exact48 population, adverse controls or actual driver differs")
    rows = records(raw, ROW_MARKER)
    c.require(len(rows) == len({row.get("name") for row in rows}) == 48, "Compact rows missing or duplicated")
    expected = {(channels, kind, blend) for channels in (1, 2)
                for kind in ("legacy", "current_building", "previous_building", "custom47_empty_unknown", "custom47_building", "custom47_suppressed", "custom_swirl", "custom_swirl_suppressed") for blend in (0, 0.375, 1)}
    population = set()
    for row in rows:
        channels, kind, blend = row.get("channels"), row.get("kind"), row.get("blend")
        c.require(type(channels) is int and type(kind) is str and type(blend) in (int, float),
                  "Compact row has invalid population types")
        population.add((channels, kind, blend))
        domain, variant = row.get("domain", {}), row.get("variant", {})
        exact = 30 if kind in ("current_building", "previous_building", "custom47_building", "custom_swirl") else 31
        c.require(domain.get("active") is True and type(domain.get("exact_absent_families")) is int and
                  domain["exact_absent_families"] == exact and type(domain.get("absent_families")) is int and
                  domain["absent_families"] == 30 and 30 & exact == 30 and
                  domain.get("program_construction") == "compact-v2" and domain.get("program_sha256") == PROGRAM30,
                  "Rendered program is not justified by both exact material planes")
        c.require(variant.get("variant") == "angle_bounded_crossfade" and
                  variant.get("program_specialization") == "material_domain" and
                  variant.get("program_construction") == "compact-v2" and
                  type(variant.get("absent_material_families")) is int and variant["absent_material_families"] == 30 and variant.get("source_bound") is True and
                  variant.get("source_file_bound") is True and variant.get("source_sha256") == shader_sha and
                  variant.get("source_file_sha256") == shader_sha and variant.get("variant_sha256") == PROGRAM30,
                  "Compact rows did not use the same exact source-bound program30")
        c.require(row.get("valid") is True and row.get("exact") is True and row.get("adverse_control_differs") is True and
                  type(row.get("format")) is int and row["format"] == 11 and row.get("first_difference") == {} and
                  profile.same(row.get("changed_bounds"), [0, 0, 0, 0]) and
                  all(type(row.get(k)) in (int, float) and row[k] == 0 for k in
                      ("changed_pixels", "max_linear_rgb", "max_relative_rgb", "max_alpha",
                       "max_rgba8_code_delta", "changed_rgba8_channels")) and
                  re.fullmatch(r"[0-9a-f]{64}", str(row.get("direct_sha256", ""))) is not None and
                  row.get("direct_sha256") == row.get("cached_sha256"),
                  "Compact first-frame raw HDR equality or changed-player adverse failed")
    c.require(population == expected, "Compact R8/RG8, current/previous or blend population differs")
    return {"summary": summary, "rows": rows, "original_hdr_readback_control_applied": True}


def validate_archive(archive, *, source_root: Path, source: str, tree: str, platform: str,
                     native_sha: str, manifest_sha: str, output: Path) -> dict:
    """Independently replay exact archived rows and raw logs on the final source."""
    member = archive.unique("COMPACT-V2-PALETTE.json")
    raw = archive.read(member)
    report = loads_json(raw)
    c.require(report.get("schema") == "cybersand-development-baseline010-compact-v2-palette-v1" and
              report.get("status") == "PASS" and report.get("errors") == [] and
              report.get("source_commit") == source and report.get("source_tree") == tree and
              report.get("platform") == platform and report.get("native_sha256") == native_sha and
              report.get("runtime_manifest_sha256") == manifest_sha and
              report.get("immutable_inputs_unchanged") is True and
              report.get("fresh_independent_user_data") is True and report.get("fresh_project_cache") is True and
              report.get("paint_user_data_or_cache_reused") is False and
              report.get("original_palette_populations_unchanged") is True and report.get("timing_acceptance") is False and
              profile.same(report.get("rendering_profile"), profile.contract(profile.COMPACT_V2_POLICY)),
              "Compact proof is unsuccessful, uses another source/runtime/profile or overclaims its scope")
    prefix = member.rpartition("/")[0]
    prefix = prefix + "/" if prefix else ""
    files = {"COMPACT-V2-PALETTE.json": raw}
    join_raw = archive.read(prefix + "APPLICATION-RUNTIME-JOIN.json")
    join = loads_json(join_raw)
    c.require(join.get("application_source") == source and join.get("application_tree") == tree and
              join.get("native_sha256") == native_sha and join.get("runtime_manifest_sha256") == manifest_sha and
              join.get("compiled_inputs_equal") is True and join.get("definition_inputs_equal") is True,
              "Compact staged source/runtime join differs")
    files["APPLICATION-RUNTIME-JOIN.json"] = join_raw
    expected = {}
    for path in ("godot/shaders/material_palette.gdshader", "godot/tests/" + CONTROL + ".gd",
                 "godot/tests/" + RENDER + ".gd"):
        blob = subprocess.check_output(["git", "-C", str(source_root), "show", source + ":" + path], timeout=180)
        expected[path] = hashlib.sha256(blob).hexdigest()
        c.require(join.get("source_files_sha256", {}).get(path) == expected[path],
                  "Compact staged fixture or shader is not the qualified Git source: " + path)
    shader_sha = expected["godot/shaders/material_palette.gdshader"]
    c.require(report.get("shader_sha256") == shader_sha, "Compact shader source identity differs")
    staged = str(report.get("staged_project", "")).replace("\\", "/").rstrip("/")
    c.require(staged.endswith("/baseline010-compact-v2-source"), "Compact proof reused another staged project")
    cases = report.get("cases", [])
    c.require([row.get("name") for row in cases] == ["project-import", CONTROL, RENDER],
              "Compact import/resource/render population is incomplete or reordered")
    profiles = []
    for row, ceiling in zip(cases, (600, 120, 1200)):
        name, process = row["name"], row.get("process", {})
        c.require(row.get("status") == "PASS" and type(row.get("deadline_seconds")) is int and
                  row["deadline_seconds"] == ceiling and process.get("status") == "passed" and
                  type(process.get("returncode")) is int and process["returncode"] == 0 and
                  process.get("natural_completion") is True and process.get("skip_messages") == [] and
                  process.get("timeout_seconds") == ceiling,
                  "Compact case did not pass its unchanged process ceiling naturally")
        c.require(process.get("log") == name + ".log", "Compact process-log path differs")
        relative = name + "/" + process["log"]
        log_bytes = archive.read(prefix + relative)
        c.require(hashlib.sha256(log_bytes).hexdigest() == process.get("log_sha256"),
                  "Compact original process-log hash differs")
        files[relative] = log_bytes
        raw_log = log_bytes.decode("utf-8", errors="replace")
        original_runner = importlib.import_module("run_godot_regressions")
        c.require(not original_runner.case_diagnostic_error(name, raw_log, process["returncode"]),
                  "Compact raw process log contains an original diagnostic failure")
        command = process.get("command", [])
        c.require(type(command) is list and "--path" in command and
                  str(command[command.index("--path") + 1]).replace("\\", "/") == staged + "/godot" and
                  (name == "project-import" or ("--script" in command and
                   command[command.index("--script") + 1] == "res://tests/" + name + ".gd")),
                  "Compact actual command used another project or fixture")
        if name == RENDER:
            c.require("--headless" not in command and "--rendering-driver" in command and
                      command[command.index("--rendering-driver") + 1] ==
                      ("opengl3_angle" if platform == "windows" else "opengl3"),
                      "Compact actual renderer command differs")
        else:
            c.require("--headless" in command, "Compact import/resource control unexpectedly rendered")
        actual_profile = process.get("application_profile", {})
        required = {"APPDATA", "LOCALAPPDATA", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"}
        c.require(set(actual_profile) == required and all(type(value) is str and value for value in actual_profile.values()),
                  "Compact process data/cache isolation record is incomplete")
        normalized = {key: value.replace("\\", "/").casefold() for key, value in actual_profile.items()}
        native_profile_keys = required if platform == "windows" else {"XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"}
        c.require(all("/baseline010-compact-v2-palette/userdata/" + name.casefold() + "/" in normalized[key]
                      for key in native_profile_keys), "Compact process did not use its separate fresh profile")
        c.require(all(not set(normalized.values()).intersection(previous) for previous in profiles),
                  "Compact independent cases reused data/cache paths")
        profiles.append(set(normalized.values()))
        if name == CONTROL:
            c.require(profile.same(validate_control(raw_log, shader_sha), row.get("receipt")),
                      "Compact source controls differ from their raw terminal")
        elif name == RENDER:
            contexts = records(raw_log, "PALETTE_QUALIFICATION_CONTEXT ")
            c.require(len(contexts) == 1 and profile.same(contexts[0], row.get("context")) and
                      contexts[0].get("source_revision") == source and
                      contexts[0].get("fixture") == "res://tests/" + RENDER + ".gd" and
                      contexts[0].get("fixture_sha256") == expected["godot/tests/" + RENDER + ".gd"] and
                      contexts[0].get("engine_sha256") in report.get("engine_sha256", []) and
                      contexts[0].get("cache_state") == "fresh-isolated-profile",
                      "Compact actual renderer, fixture, engine or cold-cache context differs")
            c.require(profile.same(validate_render(raw_log, platform, shader_sha), row.get("numerical")),
                      "Compact exact/adverse rows differ from their raw terminals")
    c.require(not output.exists(), "Preserve previous compact evidence replay")
    for name, content in files.items():
        destination = output / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(content)
    return {"original_member": member, "sha256": hashlib.sha256(raw).hexdigest(), "source_checks": 419,
            "rendered_rows": 48, "adverse_rows": 48, "raw_logs_replayed": True,
            "source_sha256": expected, "retained_files_sha256": {name: hashlib.sha256(data).hexdigest() for name, data in files.items()},
            "selected_program": 30, "exact_domains_rendered": [31, 30], "timing_acceptance": False}


def qualify(godot: Path, package: Path, runtime: Path, output: Path) -> dict:
    c.require(not output.exists(), "Preserve earlier compact palette evidence")
    output.mkdir(parents=True)
    build = c.verify_runtime(runtime)
    c.require(not (package / "godot/.godot").exists(), "Compact render proof requires a freshly staged project, never a PAINT or earlier render cache")
    join = loads_json((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_bytes())
    source, tree = c.git("rev-parse", "HEAD"), c.git("rev-parse", "HEAD^{tree}")
    c.require(join["application_source"] == source and join["application_tree"] == tree and
              join["runtime_manifest_sha256"] == c.sha(runtime / c.NAME), "Compact staged source/runtime differs")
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
    report = {"schema": "cybersand-development-baseline010-compact-v2-palette-v1", "status": "RUNNING",
              "source_commit": source, "source_tree": tree, "platform": build["platform"],
              "native_sha256": build["native_sha256"], "runtime_manifest_sha256": c.sha(runtime / c.NAME),
              "runtime_build_source": build["source_commit"], "engine_sha256": engine_hashes,
              "shader_sha256": shader_sha, "rendering_profile": profile.contract(profile.COMPACT_V2_POLICY),
              "fresh_independent_user_data": True, "paint_user_data_or_cache_reused": False,
              "fresh_project_cache": True, "staged_project": str(package),
              "original_palette_populations_unchanged": True, "timing_acceptance": False,
              "cases": [], "errors": []}

    def save():
        c.write(output / "COMPACT-V2-PALETTE.json", report)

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
            env[profile.VARIABLE] = profile.COMPACT_V2_POLICY
            flags = ("--editor", "--import", "--quit") if name == "project-import" else ("--script", "res://tests/" + name + ".gd")
            if graphical:
                flags = ("--rendering-driver", "opengl3_angle" if build["platform"] == "windows" else "opengl3", *flags)
            case = runner.Case(name, flags, ceiling, 60.0, requires_display=graphical)
            print("COMPACT_V2_PALETTE_CASE_START", name, ceiling, flush=True)
            process, failed = runner.run_case(str(godot), case, location, "case", env=env, observe_process_tree=True)
            row["process"] = process
            c.write(location / "process.json", process)
            c.require(not failed and process.get("status") == "passed" and process.get("returncode") == 0 and
                      process.get("natural_completion") is True and not process.get("skip_messages"),
                      "Compact control did not complete naturally")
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
                          "Actual compact fixture, engine, source or cold profile differs")
                row["context"] = contexts[0]
                row["numerical"] = validate_render(raw, build["platform"], shader_sha)
            c.verify_inventory(package, immutable)
            row["status"] = "PASS"
        except Exception as error:
            row.update(status="FAIL", error=type(error).__name__ + ": " + str(error))
            report["errors"].append(name + ": " + row["error"])
        print("COMPACT_V2_PALETTE_CASE_TERMINAL", name, row["status"], flush=True)
        save()
    try:
        c.verify_inventory(package, immutable)
        c.verify_runtime(runtime)
        c.git("diff", "--exit-code", "HEAD", "--", "tools", "godot")
        c.require(c.git("rev-parse", "HEAD") == source and c.git("rev-parse", "HEAD^{tree}") == tree,
                  "Compact source revision changed during execution")
        c.require(c.sha(godot) in engine_hashes, "Compact engine changed during execution")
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
