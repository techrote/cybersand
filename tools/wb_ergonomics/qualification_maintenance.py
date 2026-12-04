#!/usr/bin/env python3
"""Execute and independently replay a fixed, source-bound Workbench UX population."""
from __future__ import annotations
import argparse
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
if __package__:
    from . import common as c
else:
    import common as c

CASES = (
    ("numeric-focus", "test_workbench_numeric_focus.gd", "WB_NUMERIC_FOCUS", None),
    ("input-camera", "test_workbench_maintenance_input.gd", "WB_INPUT_ERGONOMICS", None),
    ("native-pixel-camera", "test_native_pixel_camera.gd", "NATIVE_PIXEL_CAMERA_RESULT", None),
    ("commands", "test_workbench_maintenance_commands.gd", "WB_COMMANDS", None),
    ("professional-workspace", "test_workbench_maintenance_professional.gd", None, "workspace-layout.json"),
    ("preferences-seed", "test_workbench_maintenance_preferences_restart.gd", None, "preferences-restart.json"),
    ("preferences-reopen", "test_workbench_maintenance_preferences_restart.gd", None, "preferences-restart.json"),
    ("liquid-edges", "test_workbench_liquid_edges.gd", "WORKBENCH_EDGE", None),
    ("workspace-layout", "test_workbench_maintenance_layout.gd", None, "workspace-layout.json"),
    ("canvas-save-load", "test_workbench_canvas.gd", "WORKBENCH_CANVAS", None),
    ("canvas-reopen", "test_workbench_canvas_reopen.gd", None, "canvas-reopen.json"),
    ("deferred-paint", "test_workbench_deferred_paint.gd", "WB_DEFERRED_PAINT", None),
    ("actor-interaction", "test_workbench_actor_interaction.gd", "WB_ACTOR_SANDBOX_INTERACTION", None),
    ("actor-manipulation", "test_workbench_actor_manipulation.gd", "WB_ACTOR_MANIPULATION_RESULT", None),
    ("strata-document", "test_workbench_strata_document.gd", "STRATA_DOCUMENT", None),
    ("art-architecture", "test_art_architecture_workbench.gd", "ART_ARCHITECTURE_WORKBENCH_RESULT", None),
    ("persistent-launcher", "test_persistent_areas_ordinary_launcher.gd", "GEN006_ORDINARY_WORKBENCH", None),
    ("persistent-reflow", "test_workbench_persistent_reflow.gd", "WB_PERSISTENT_REFLOW", None),
    ("persistent-travel-refusal", "test_persistent_areas_workbench.gd", "PERSISTENT_AREAS_WORKBENCH", None),
    ("ramcache-strata-boundaries", "test_ramcache_strata_boundaries.gd", "RAMCACHE_STRATA_BOUNDARIES", None),
    ("failure-containment", "test_workbench_failure_containment.gd", "WORKBENCH_FAILURE_CONTAINMENT", None),
)
SCHEMA = "wb-maintenance-ergonomics-graphical-qualification-v1"
MISSION = "WORKBENCH-MAINTENANCE-CONVERGENCE-001-B"
APPLICATION_NAME = "Cyber Sand Reference Sandbox"
CANVAS_SAVE = "workbench/setup-canvas-regression.json"
PREFERENCES_SAVE = "workbench-interface-v1.json"
PREFERENCES_RESTART_EXPECTED = {"version": 1, "preset": "Architecture", "density": "compact", "text_scale": 130,
    "collapsed": True, "tab": 1, "blueprint": True, "grid_spacing": 16, "grid_coordinates": True,
    "grid_boundaries": True, "netgraph_mode": "micro",
    "navigation": {"pan_sensitivity": 2.0, "fine_zoom": True, "zoom_step": 1.5}}


def user_data_directory(profile, target=None):
    target = target or c.platform()
    return profile / ("roaming/Godot/app_userdata" if target == "windows" else "data/godot/app_userdata") / APPLICATION_NAME


def preserve_restart_input(output, profile, relative_path, evidence_path):
    source = user_data_directory(profile) / relative_path
    c.need(source.is_file(), "The writer did not produce its restart input")
    destination = output / evidence_path
    destination.write_bytes(source.read_bytes())
    c.need(c.digest(source) == c.digest(destination), "Closed writer input changed while preserving it")
    return {"user_data_dir": str(user_data_directory(profile)), "relative_path": relative_path,
            "sha256": c.digest(destination), "bytes": destination.stat().st_size,
            "evidence_path": evidence_path}


def normalized_user_directory(value):
    value = str(value).replace("\\", "/").rstrip("/")
    return value.casefold() if re.match(r"^(?:[A-Za-z]:/|//)", value) else value


def verify_canvas_restart(writer, reader, output):
    c.need(writer["passed"] and reader["passed"], "Restart requires a completed writer and reader")
    saved, receipt = writer["restart_input"], reader["summary"]
    c.need(saved["relative_path"] == CANVAS_SAVE and saved["evidence_path"] == "canvas-save-load/saved-start.json"
           and saved["bytes"] == (output / saved["evidence_path"]).stat().st_size
           and saved["sha256"] == c.digest(output / saved["evidence_path"]), "Writer's original saved input differs")
    c.need(receipt.get("schema") == "wb-canvas-reopen-v1" and receipt.get("reopen_mode") is True
           and receipt.get("readback_completed") is True and receipt.get("refusal_witnesses") == {"missing": True, "corrupt": True},
           "No completed separate-process native readback and refusal coverage")
    c.need(type(receipt.get("process_id")) is int and receipt["process_id"] == reader["process"]["pid"]
           and receipt.get("writer_process_id") == writer["process"]["pid"]
           and receipt["process_id"] != receipt["writer_process_id"], "Restart did not use distinct recorded OS processes")
    c.need(normalized_user_directory(receipt.get("user_data_dir")) == normalized_user_directory(saved["user_data_dir"])
           and receipt.get("saved_relative_path") == CANVAS_SAVE
           and receipt.get("saved_name") == "canvas-regression", "Restart used another profile or named document")
    c.need(all(receipt.get(key) == saved["sha256"] for key in
               ("saved_file_sha256", "expected_saved_file_sha256", "saved_file_sha256_after")), "Restart changed or substituted saved bytes")
    argv = reader["process"]["argv"]
    c.need("--wb-writer-pid=" + str(writer["process"]["pid"]) in argv
           and "--wb-saved-sha256=" + saved["sha256"] in argv, "Restart process did not receive its original writer witnesses")


def verify_preferences_restart(writer, reader, output):
    c.need(writer["passed"] and reader["passed"], "Preference restart requires a completed writer and reader")
    saved = writer["restart_input"]
    c.need(saved["relative_path"] == PREFERENCES_SAVE and saved["evidence_path"] == "preferences-seed/saved-preferences.json"
           and saved["bytes"] == (output / saved["evidence_path"]).stat().st_size
           and saved["sha256"] == c.digest(output / saved["evidence_path"]), "Original closed preference input differs")
    expected = json.loads((output / saved["evidence_path"]).read_bytes())
    c.need(expected == PREFERENCES_RESTART_EXPECTED,
           "Preference restart did not exercise the registered nondefault configuration")
    for row, phase in ((writer, "seed"), (reader, "reopen")):
        receipt = row["summary"]
        c.need(receipt.get("schema") == "wb-preferences-restart-v1" and receipt.get("settings_relative_path") == PREFERENCES_SAVE
               and receipt.get("phase") == phase and receipt.get("process_id") == row["process"]["pid"]
               and normalized_user_directory(receipt.get("user_data_dir")) == normalized_user_directory(saved["user_data_dir"]),
               "Preference phase, process or shared profile differs")
        c.need(receipt.get("settings_file_sha256") == saved["sha256"] and receipt.get("settings_file_sha256_after") == saved["sha256"]
               and receipt.get("expected") == expected
               and receipt.get("observed") == expected, "Preference startup did not restore the complete closed configuration")
        c.need(receipt.get("native_invariants") == {key: True for key in
                   ("authored_world", "camera_origin", "camera_view", "generation", "revision", "tick")},
               "Preference persistence altered the observed native, authored or camera state")
        c.need("--wb-preferences-phase=" + phase in row["process"]["argv"], "Preference process used another phase")
    seed = writer["summary"]
    c.need(seed.get("explicit_save_via_menu") is True and seed.get("preference_setter_calls") == 1
           and seed.get("settings_file_sha256_before") == "", "The seed did not explicitly save a previously absent interface file")
    receipt = reader["summary"]
    c.need(receipt.get("startup_restored") is True and receipt.get("startup_observed") == expected
           and receipt.get("preference_setter_calls") == 0 and receipt.get("settings_file_sha256_before") == saved["sha256"],
           "Preferences were not restored automatically before any reader-side setter")
    c.need(receipt.get("writer_process_id") == writer["process"]["pid"]
           and receipt.get("process_id") != receipt.get("writer_process_id")
           and receipt.get("expected_settings_file_sha256") == saved["sha256"], "Preference restart lacks independent writer witnesses")
    c.need("--wb-preferences-writer-pid=" + str(writer["process"]["pid"]) in reader["process"]["argv"]
           and "--wb-preferences-sha256=" + saved["sha256"] in reader["process"]["argv"], "Preference restart arguments differ")


def verify_native_camera_waits(result, source):
    """Require genuine mounted coverage and policy-bound cold admission."""
    policy_path = Path(source) / "godot/tests/support/ci_execution_policy.json"
    source_policy = json.loads(policy_path.read_bytes())
    policy = result.get("execution_watchdogs", {})
    scale = policy.get("scale")
    c.need(type(scale) in (int, float) and math.isfinite(scale) and scale >= 1,
           "Native camera watchdog scale is invalid")
    keys = ("main_ack_seconds", "graphical_case_seconds", "godot_import_seconds",
            "operation_seconds", "complex_fixture_seconds", "hosted_job_minutes",
            "diagnostic_capture_seconds", "terminate_grace_seconds")
    expected = {key: source_policy["watchdogs"][key] * scale for key in keys}
    c.need(source_policy["watchdogs"]["main_ack_seconds"] == 600
           and policy.get("ok") is True and policy.get("schema_version") == 1
           and policy.get("path") == "res://tests/support/ci_execution_policy.json"
           and policy.get("sha256") == c.digest(policy_path)
           and policy.get("watchdogs") == expected, "Native camera execution policy differs from source")
    hashes = result.get("source_hashes", {})
    for name in ("ci_execution_policy.gd", "ci_execution_policy.json"):
        c.need(hashes.get("res://tests/support/" + name) == c.digest(Path(source) / "godot/tests/support" / name),
               "Native camera executed watchdog input differs from source")
    waits = result.get("wait_observations")
    c.need(isinstance(waits, list) and bool(waits), "Native camera wait observations are missing")
    cold = []
    for row in waits:
        c.need(isinstance(row, dict) and row.get("completed") is True and row.get("stop_reason") == "predicate",
               "Native camera wait did not complete its actual predicate")
        c.need(type(row.get("elapsed_ms")) is int and type(row.get("limit_ms")) is int
               and 0 <= row["elapsed_ms"] <= row["limit_ms"], "Native camera wait elapsed/bound is invalid")
        for boundary in ("readiness_before", "readiness_after"):
            state = row.get(boundary)
            c.need(isinstance(state, dict) and state.get("host_valid") is True
                   and state.get("native_failed") is False and state.get("snapshot_failed") is False
                   and state.get("owner_refusal") == "", "Native camera wait contains a native failure/refusal")
        if row.get("operation") == "ordinary Workbench ready":
            cold.append(row)
            c.need(row.get("watchdog") == "main_ack_seconds"
                   and row["limit_ms"] == math.ceil(expected["main_ack_seconds"] * 1000),
                   "Cold native camera admission used another watchdog")
        else:
            c.need(row.get("watchdog") == "fixed_fixture_30000_ms" and row["limit_ms"] == 30000,
                   "Native camera later operation bound changed")
    c.need(len(cold) == 1 and waits[0] is cold[0], "Native camera must record one initial cold admission")
    state = cold[0]["readiness_after"]
    c.need(state.get("applied") is True and all(state.get(key) is False for key in
               ("workbench_busy", "editor_busy", "pending_apply", "paint_busy")),
           "Cold native camera receipt does not witness unchanged readiness")
    stretch, follow = result.get("root_stretch_receipts", []), result.get("moving_follow_receipts", [])
    c.need(isinstance(stretch, list) and len(stretch) == 6 and all(isinstance(row, dict) for row in stretch)
           and all(type(row.get("sample_count")) is int and row["sample_count"] > 0
                   and isinstance(row.get("root_scale"), list) and len(row["root_scale"]) == 2 for row in stretch[:3])
           and all(isinstance(row.get("cursor"), list) and len(row["cursor"]) == 2
                   and row["cursor"] == row.get("expected_cursor") and row.get("hover_window")
                   and row.get("ambient_gui_input_disabled") is True for row in stretch[3:]),
           "Native camera root-stretch/stationary-hover population is incomplete")
    c.need(isinstance(follow, list) and len(follow) == 12 and all(isinstance(row, dict) and type(row.get("physics_step")) is int
               and row["physics_step"] > 0 and row.get("source") not in (None, "", "hidden")
               and all(isinstance(row.get(key), list) and len(row[key]) == 2
                       for key in ("position", "camera_origin", "presented_origin", "terrain_origin", "selected"))
               for row in follow)
           and all(follow[i]["physics_step"] < follow[i+1]["physics_step"] for i in range(11)),
           "Native camera moving-Follow population is incomplete or repeats steps")
    native, geometry = result.get("native_receipts", []), result.get("geometry_receipts", [])
    c.need(isinstance(native, list) and len(native) == 6 and all(isinstance(row, dict) and row.get("backend") == "CyberNativeCellWorld"
               and re.fullmatch(r"[0-9a-f]{64}", str(row.get("materials_sha256", ""))) for row in native),
           "Native camera independent material readback is incomplete")
    c.need(isinstance(geometry, list) and bool(geometry) and all(isinstance(row, dict) and row.get("graphical") is True
               and type(row.get("draws_waited")) is int and row["draws_waited"] > 0 for row in geometry)
           and isinstance(result.get("mounted_bounds_receipt"), dict)
           and all(key in result["mounted_bounds_receipt"] for key in
                   ("content", "physical_basis", "physical_origin", "sample", "inverse_sample")),
           "Native camera mounted graphical evidence is incomplete")


def summary(location, case, source=c.ROOT):
    name, script, marker, receipt = case
    text = (location / "process.log").read_text(encoding="utf-8", errors="replace")
    c.need("SCRIPT ERROR:" not in text and "Parse Error:" not in text
           and "ERROR: Error calling deferred method:" not in text, "Script/lifecycle error in " + name)
    if receipt:
        result = json.loads((location / receipt).read_bytes())
    else:
        lines = [line for line in text.splitlines() if line.startswith(marker + " ")]
        c.need(lines, "No complete test summary for " + name)
        line = lines[-1][len(marker):].strip()
        if line.startswith("{"):
            result = json.loads(line)
        else:
            match = re.fullmatch(r"(\d+) checks, (\d+) failures", line)
            c.need(match is not None, "Malformed test summary for " + name)
            result = {"checks": int(match[1]), "failures": int(match[2])}
    c.need(isinstance(result.get("checks"), int) and result["checks"] > 0, "No executed checks for " + name)
    failures = result.get("failures")
    c.need(failures == 0 or failures == [], "Assertions failed for " + name)
    c.need(not result.get("errors") and result.get("completed", True) and result.get("passed", True),
           "Incomplete/refused case " + name)
    c.need(result.get("headless") is not True and result.get("display_server") != "headless"
           and result.get("graphical") is not False, "Graphical population ran headlessly")
    if name == "native-pixel-camera":
        c.need(json.loads((location / "native-pixel-camera.json").read_bytes()) == result,
               "Native camera persisted receipt differs from its process footer")
        verify_native_camera_waits(result, source)
    return result


def files(location):
    return {path.relative_to(location).as_posix(): c.digest(path) for path in sorted(location.rglob("*"))
            if path.is_file() and path.name != "qualification.json" and "profiles" not in path.parts}


def run(args):
    installed = getattr(args, "package_root", None) is not None
    source = (args.package_root if installed else args.source).resolve()
    engine, output = args.engine.resolve(), args.output.resolve()
    if installed:
        c.need(source == c.ROOT.resolve() and args.scope == "independent-extracted",
               "Installed qualification must execute its shipped runner in the extracted scope")
        c.installed_identity().engine_identity(source, engine)
    c.need(not output.exists(), "Use a fresh qualification evidence directory")
    output.mkdir(parents=True)
    who = c.identity(source, installed=installed)
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    c.need(version == c.VERSION, "Pinned Godot 4.7 is required")
    native = c.runtime(source, installed=installed)
    record = {"schema": SCHEMA, "mission": MISSION, **who, "platform": c.platform(),
              "engine": {"version": version, "sha256": c.digest(engine)}, "runtime": native,
              "population": [row[0] for row in CASES], "scope": args.scope, "installed_package": installed,
              "physical_owner_evaluation": "HOLD", "cases": [], "passed": False}
    c.write_json(output / "qualification.json", record)
    profile = output / "profiles/import"
    imported = c.execute(c.engine_flags(engine, source, graphical=False) + ["--editor", "--quit"],
                         output / "import.log", c.environment(source, profile, source_identity=who), timeout=300, cwd=source)
    record["import"] = imported
    c.need(imported["exit_code"] == 0 and not imported["timed_out"], "Pinned source import failed")
    for case in CASES:
        name, script, marker, receipt = case
        location = output / name
        location.mkdir()
        argv = c.engine_flags(engine, source) + ["--script", "res://tests/" + script,
                                                "--", "--wb-evidence=" + str(location)]
        if name == "persistent-launcher":
            argv.append("--workbench")
        if name in ("persistent-reflow", "persistent-travel-refusal", "ramcache-strata-boundaries"):
            argv += ["--persistent-start-paused", "--persistent-profile=" + str(output / "profiles" / name / "persistent-store")]
        if name in ("persistent-travel-refusal", "ramcache-strata-boundaries"):
            argv += ["--persistent-evidence=" + str(location), "--persistent-test-mode=write",
                     "--persistent-test-workers=1", "--persistent-require-graphics"]
            if name == "persistent-travel-refusal": argv.append("--persistent-cache-off")
        profile_name = {"canvas-reopen": "canvas-save-load", "preferences-reopen": "preferences-seed"}.get(name, name)
        profile = output / "profiles" / profile_name
        env = c.environment(source, profile, source_identity=who)
        if name in ("canvas-save-load", "canvas-reopen"):
            env["CYBERSAND_WORKBENCH_TEST_NAME"] = "canvas-regression"
            env["CYBERSAND_WORKBENCH_REOPEN"] = "1" if name == "canvas-reopen" else "0"
        if name == "canvas-reopen":
            writer = next(row for row in record["cases"] if row["name"] == "canvas-save-load")
            argv += ["--wb-writer-pid=" + str(writer["process"]["pid"]),
                     "--wb-saved-sha256=" + writer.get("restart_input", {}).get("sha256", "")]
        if name in ("preferences-seed", "preferences-reopen"):
            argv.append("--wb-preferences-phase=" + ("seed" if name == "preferences-seed" else "reopen"))
            if name == "preferences-reopen":
                writer = next(row for row in record["cases"] if row["name"] == "preferences-seed")
                argv += ["--wb-preferences-writer-pid=" + str(writer["process"]["pid"]),
                         "--wb-preferences-sha256=" + writer.get("restart_input", {}).get("sha256", "")]
        if name == "native-pixel-camera":
            env["CYBERSAND_TEST_ARTIFACT_DIR"] = str(location)
        print("WB_QUALIFICATION_START " + name, flush=True)
        process = c.execute(argv, location / "process.log", env, timeout=900, cwd=source)
        row = {"name": name, "script": "godot/tests/" + script,
               "script_sha256": c.digest(source / "godot/tests" / script), "process": process, "passed": False}
        try:
            c.need(process["exit_code"] == 0 and not process["timed_out"], "Process failed or exceeded its registered 900s bound")
            row["summary"] = summary(location, case, source)
            row["passed"] = True
            if name == "canvas-save-load":
                row["restart_input"] = preserve_restart_input(output, profile, CANVAS_SAVE, name + "/saved-start.json")
            if name == "canvas-reopen":
                verify_canvas_restart(writer, row, output)
            if name == "preferences-seed":
                row["restart_input"] = preserve_restart_input(output, profile, PREFERENCES_SAVE, name + "/saved-preferences.json")
            if name == "preferences-reopen":
                verify_preferences_restart(writer, row, output)
        except (ValueError, OSError, json.JSONDecodeError) as error:
            row["passed"] = False
            row["error"] = str(error)
        record["cases"].append(row)
        c.write_json(output / "qualification.json", record)
        print("WB_QUALIFICATION_END " + name + " " + ("PASS" if row["passed"] else "FAIL: " + row["error"]), flush=True)
    record["passed"] = all(row["passed"] for row in record["cases"]) and len(record["cases"]) == len(CASES)
    record["files_sha256"] = files(output)
    c.write_json(output / "qualification.json", record)
    if record["passed"]:
        verify(source, engine, output, installed=installed)
    return int(not record["passed"])


def verify(source, engine, output, *, installed=False):
    record = json.loads((output / "qualification.json").read_bytes())
    c.need(record.get("schema") == SCHEMA and record.get("mission") == MISSION and record.get("passed") is True,
           "Incomplete or foreign qualification")
    c.need(record.get("installed_package", False) == installed, "Qualification installation scope differs")
    c.need({k: record[k] for k in ("source_commit", "source_tree")} == c.identity(source, installed=installed), "Qualification source differs")
    c.need(record["engine"]["sha256"] == c.digest(engine) and record["engine"]["version"] == c.VERSION,
           "Qualification engine differs")
    c.need(record["runtime"] == c.runtime(source, record["platform"], installed=installed), "Qualification runtime differs")
    c.need(record["population"] == [row[0] for row in CASES] and len(record["cases"]) == len(CASES), "Changed population")
    for row, case in zip(record["cases"], CASES):
        name, script, marker, receipt = case
        c.need(row["name"] == name and row["passed"] is True and row["script"] == "godot/tests/" + script,
               "Missing/reordered case")
        c.need(row["script_sha256"] == c.digest(source / row["script"]), "Executed case source differs")
        c.need(row["process"]["exit_code"] == 0 and not row["process"]["timed_out"], "Unsuccessful original process")
        c.need(row["process"]["log_sha256"] == c.digest(output / name / "process.log"), "Changed original log")
        c.need(row["summary"] == summary(output / name, case, source), "Original summary replay differs")
        argv = row["process"]["argv"]
        c.need("--headless" not in argv and "res://tests/" + script in argv and "--rendering-driver" in argv,
               "Wrong graphical command")
        if name == "persistent-launcher":
            c.need("--workbench" in argv, "Ordinary launcher route was not selected")
        if name in ("persistent-reflow", "persistent-travel-refusal", "ramcache-strata-boundaries"):
            c.need("--persistent-start-paused" in argv
                   and any(value.startswith("--persistent-profile=") and value != "--persistent-profile=" for value in argv),
                   "Persistent reflow did not use an explicit isolated profile")
        if name in ("persistent-travel-refusal", "ramcache-strata-boundaries"):
            c.need(all(flag in argv for flag in ("--persistent-test-mode=write", "--persistent-test-workers=1", "--persistent-require-graphics"))
                   and any(value.startswith("--persistent-evidence=") for value in argv), "Persistent travel route or mode differs")
            c.need(("--persistent-cache-off" in argv) == (name == "persistent-travel-refusal"), "Persistent cache scope differs")
            c.need(row["summary"].get("mode") == "write"
                   and [value for value in argv if value.startswith("--persistent-test-mode=")] == ["--persistent-test-mode=write"],
                   "Persistent fixture did not execute the declared write/travel population")
    rows = {row["name"]: row for row in record["cases"]}
    verify_canvas_restart(rows["canvas-save-load"], rows["canvas-reopen"], output)
    verify_preferences_restart(rows["preferences-seed"], rows["preferences-reopen"], output)
    c.need(record["files_sha256"] == files(output), "Qualification payload differs")
    print("WB_QUALIFICATION_VERIFIED " + str(len(CASES)) + " complete graphical processes", flush=True)
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("run", "verify"))
    parser.add_argument("--source", type=Path, default=c.ROOT)
    parser.add_argument("--package-root", type=Path,
                        help="Explicit installed evaluator; use its shipped runner and engine, without Git")
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--scope", choices=("source", "independent-extracted"), default="source")
    args = parser.parse_args()
    if args.action == "run":
        return run(args)
    installed = args.package_root is not None
    source = (args.package_root if installed else args.source).resolve()
    if installed:
        c.need(source == c.ROOT.resolve() and args.scope == "independent-extracted", "Wrong installed verification scope")
        c.installed_identity().engine_identity(source, args.engine.resolve())
    verify(source, args.engine.resolve(), args.output.resolve(), installed=installed)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
