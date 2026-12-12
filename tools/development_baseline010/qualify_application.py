#!/usr/bin/env python3
"""Run bounded original Workbench/authoring controls on the delivered source.

The original process monitor and authoring reducer are called unchanged. This
explicit scalar/reopen subset is not labelled the full ten-process programme.
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

import common as c
import package as pack
import rendering_profile

ORIGINAL_M5_REDUCERS = {
    "test_object_shard_m5_native_contact_support.gd":
        ("tools/objectshard_m5/native_debris/reduce_native_contact_support.py", (), "adverse_controls", 21),
    "test_object_shard_m5_cut_geometry_boundaries.gd":
        ("tools/objectshard_m5/synthesis_qualification/reduce_cut_geometry_boundaries.py", ("--adverse",), "adverse_controls", 22),
    "test_object_shard_m5_continuing_mixed.gd":
        ("tools/objectshard_m5/synthesis_qualification/reduce_continuing_mixed.py", ("--adverse",), "adverse_rejections", 28),
}
VEHICLE_RECEIPTS = {
    "test_cumulative_vehicle_navigation.gd": "cumulative-vehicle-navigation.json",
    "test_cumulative_vehicle_water_controls.gd": "cumulative-vehicle-water-controls.json",
    "test_cumulative_vehicle_water_restore.gd": "cumulative-vehicle-water-controls.json",
    "test_cumulative_vehicle_native_admission.gd": "cumulative-vehicle-native-admission.json",
}
RENDERING_RESOURCE_CASES = {"test_strata_palette_handoff.gd": 27,
                            "test_palette_baseline010_policy.gd": 106}


def water_quantity(value: object) -> int:
    """Decode exact native uint64 units, including its lossless JSON string form."""
    c.require(type(value) is int or (type(value) is str and
              re.fullmatch(r"0|[1-9][0-9]{0,19}", value) is not None),
              "Water quantity must be an exact nonnegative integer or canonical decimal string")
    result = int(value)
    c.require(0 <= result <= (1 << 64) - 1, "Water quantity exceeds the native uint64 domain")
    return result


def validate_vehicle_receipt(script: str, receipt: dict, location: Path, source: str, native: str) -> str:
    c.require(receipt.get("ok") is True and receipt.get("source_revision") == source and
              receipt.get("native_sha256") == native, "Vehicle witness source or actual native binary differs")
    stored = location / "observations" / VEHICLE_RECEIPTS[script]
    c.require(stored.is_file() and json.loads(stored.read_text(encoding="utf-8")) == receipt,
              "Vehicle terminal differs from its independent stored observation")
    if script == "test_cumulative_vehicle_navigation.gd":
        c.require(receipt.get("same_ordinary_application_process") is True,
                  "Vehicle navigation did not preserve the same ordinary application process")
        phases = receipt.get("phases", [])
        for name, second_clock in (("tank-expedition-drive", "semantic_steps"), ("boat-flotation", "physical_steps"),
                                   ("boat-ordinary-throttle", "physical_steps")):
            matches = [row for row in phases if row.get("phase") == name]
            c.require(len(matches) == 1 and matches[0].get("native_steps", 0) > 0 and
                      matches[0].get(second_clock, 0) > 0,
                      "Vehicle witness lacks actual native and mechanical progression: " + name)
    elif script == "test_cumulative_vehicle_water_controls.gd":
        c.require(receipt.get("checks", 0) >= 58, "Full coupled Water-control assertion population is incomplete")
    elif script == "test_cumulative_vehicle_water_restore.gd":
        c.require(receipt.get("checks", 0) >= 23, "Full accepted Water Reset/Restore assertion population is incomplete")
        rows = receipt.get("records", [])

        def phase(name: str) -> dict:
            matched = [row for row in rows if row.get("phase") == name]
            c.require(len(matched) == 1, "Missing or duplicate actual Water phase: " + name)
            return matched[0]

        accepted = phase("accepted-fast-lip")["native"]
        expected = {"wave": True, "rounds": 3, "coast": 256, "throw_speed": 512,
                    "launch_budget": 1024, "parcel_capacity": 32768, "workers": 2}
        c.require(all(accepted.get(key) == value for key, value in expected.items()),
                  "Actual boat Fast Lip does not match the full historical profile")
        c.require(phase("reset-selected-fast-lip")["native"] == accepted and
                  phase("restore-start-fast-lip")["native"] == accepted and
                  phase("restore-start-fast-lip").get("staged_rounds") == 4,
                  "Boat Reset/Restore lost accepted Fast Lip or confused unapplied widgets")
        restored = phase("restore-start-b2-gas")
        c.require(restored.get("native") == restored.get("accepted") and
                  restored["native"]["construction"].get("pressure_bulk_transport") is True and
                  restored["native"]["construction"].get("pressure_bulk_ballistic_pour") == 8 and
                  restored["native"]["construction"].get("pressure_bulk_inertia") is True and
                  restored["native"]["construction"].get("pressure_gas_cadence", 0) > 1 and
                  restored["native"].get("workers") == 2,
                  "Boat Restore lost the independently accepted current Water profile")
    else:
        rows = receipt.get("records", [])
        c.require([row.get("phase") for row in rows] ==
                  ["unpaired-adjunct-refusal", "paired-wet-restore", "conservative-recovery"],
                  "Native boat admission requires all original wet-custody phases")
        refusal, paired, recovery = rows
        refused = water_quantity(refusal.get("refused_quantity"))
        internal = water_quantity(paired.get("quantity"))
        external = water_quantity(paired.get("external"))
        remaining = water_quantity(recovery.get("remaining_internal"))
        recovered = water_quantity(recovery.get("recovered_external"))
        c.require(refusal.get("token", 0) > 0 and refused > 0 and
                  "paired native checkpoint" in refusal.get("reason", "") and
                  internal == refused and recovery.get("native_steps", 0) > 0 and remaining == 0 and
                  recovered == external + internal,
                  "Native boat admission did not preserve the candidate and recover all real Water")
    return c.sha(stored)


def qualify(godot: Path, package: Path, runtime: Path, output: Path) -> dict:
    build = c.verify_runtime(runtime)
    c.require(not output.exists(), "Preserve previous application evidence")
    output.mkdir(parents=True)
    join = json.loads((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_text(encoding="utf-8"))
    c.require(join["runtime_manifest_sha256"] == c.sha(runtime / c.NAME), "Application runtime producer differs")
    source = {"source_commit": join["application_source"], "source_tree": join["application_tree"]}
    c.require(source["source_commit"] == c.git("rev-parse", "HEAD") and source["source_tree"] == c.git("rev-parse", "HEAD^{tree}"),
              "Qualification helpers must come from the exact packaged application source")
    immutable = pack.verify(package)["files_sha256"] if (package / "PACKAGE.json").exists() else c.inventory(package)
    c.write(output / "immutable-inputs.json", immutable)
    c.git("diff", "--exit-code", "HEAD", "--", "tools")
    sys.path.insert(0, str(c.ROOT / "tools/ci"))
    sys.path.insert(0, str(c.ROOT / "tools/mainline_feature"))
    runner = importlib.import_module("run_godot_regressions")
    policy = importlib.import_module("execution_policy")
    environment = importlib.import_module("stress_physical_godot").case_environment
    original = importlib.import_module("run_interactions")
    # The unchanged runner accepts an explicitly staged project, as its original
    # portable harness does. The full package inventory is checked around every
    # child rather than pretending this extracted installation is a Git tree.
    runner.ROOT = package
    policy.ROOT, policy.POLICY_PATH = package, package / "godot/tests/support/ci_execution_policy.json"
    report = {"schema": "cybersand-development-baseline010-application-controls-v1", "status": "RUNNING",
              **source, "platform": build["platform"], "native_sha256": build["native_sha256"], "cli_sha256": build["cli_sha256"],
              "runtime_build_source": build["source_commit"], "runtime_manifest_sha256": c.sha(runtime / c.NAME),
              "actual_application_execution": True, "full_ten_process_programme": False,
              "physical_acceptance": False, "rendering_profile": rendering_profile.contract(rendering_profile.EVALUATOR_POLICY), "cases": [], "errors": []}

    def save():
        c.write(output / "APPLICATION-CONTROLS.json", report)

    def execute(label: str, flags: tuple[str, ...], env: dict, *, graphical: bool, timeout: int):
        c.verify_inventory(package, immutable)
        location = output / label
        location.mkdir()
        if graphical and os.name == "nt":
            flags = ("--rendering-driver", "opengl3_angle", *flags)
        case = runner.Case(label, flags, timeout, 60.0, requires_display=graphical)
        print("BASELINE010_CASE_START", json.dumps({"label": label, "timeout_seconds": timeout,
                                                   "graphical": graphical}), flush=True)
        process, failed = runner.run_case(str(godot), case, location, "case", env=env, observe_process_tree=True)
        print("BASELINE010_CASE_PROCESS_TERMINAL", json.dumps({
            "label": label, "seconds": process.get("seconds"), "returncode": process.get("returncode"),
            "status": process.get("status"), "natural_completion": process.get("natural_completion"),
            "runner_failed": failed}), flush=True)
        c.write(location / "process.json", process)
        entry = {"label": label, "process": process, "status": "FAIL" if failed else "PASS",
                 "rendering_environment": {rendering_profile.VARIABLE: env.get(rendering_profile.VARIABLE)}}
        report["cases"].append(entry)
        save()
        if failed or process["status"] != "passed" or process["returncode"] != 0 or \
                process.get("natural_completion") is not True or process.get("skip_messages"):
            raise ValueError("Actual application did not pass with natural completion: " + label)
        c.verify_inventory(package, immutable)
        return entry, location, process

    def failure(label: str, error: Exception):
        detail = type(error).__name__ + ": " + str(error)
        print("BASELINE010_CASE_VALIDATION_FAILURE", json.dumps({"label": label, "error": detail}), flush=True)
        report["errors"].append(label + ": " + detail)
        for entry in reversed(report["cases"]):
            if entry["label"] == label:
                entry.update(status="FAIL", validation_error=detail)
                break

    def successful_receipt(receipt: dict) -> None:
        counts = [receipt.get(key, 0) for key in ("checks", "assertions")]
        c.require(receipt.get("failures") in (0, []) and receipt.get("ok", True) is True and
                  any(type(value) is int and value > 0 for value in counts),
                  "Original control did not report complete successful assertions")

    def case_env(name: str):
        env = environment(output / "userdata" / name)
        for key in list(env):
            if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "PAINT_", "STRATA_")) and key != policy.SCALE_ENV:
                del env[key]
        env.update(CYBERSAND_SOURCE_REVISION=source["source_commit"], CYBERSAND_SOURCE_TREE=source["source_tree"])
        env[rendering_profile.VARIABLE] = rendering_profile.EVALUATOR_POLICY
        return env

    save()
    try:
        execute("project-import", ("--editor", "--import", "--quit"), case_env("import"), graphical=False, timeout=600)
    except Exception as error:
        failure("project-import", error)
    if not report["errors"]:
        prior = None
        for phase in ("author", "reopen"):
            label = "cumulative-scalar-" + phase
            try:
                artifacts = output / (label + "-captures")
                artifacts.mkdir()
                env = case_env("cumulative-scalar-pair")
                env.update(CYBERSAND_PAINT_NATIVE_SLICES="0", CYBERSAND_PAINT_NATIVE_BURST="0",
                           CYBERSAND_PAINT_HOTPATH_004="0", CYBERSAND_PAINT_CONTRACT_GATES="0",
                           CYBERSAND_PAINT_CONTRACT_SAME_CYCLE="0", FEATURE_AUTHORING_PHASE=phase,
                           FEATURE_AUTHORING_ARM="scalar", FEATURE_AUTHORING_EVIDENCE=str(artifacts))
                entry, location, process = execute(label,
                    ("--script", "res://tests/test_mainline_feature_authoring.gd", "--", "--workbench"),
                    env, graphical=True, timeout=max(480, policy.watchdog_seconds("graphical_case_seconds")))
                footer = original.terminal_marker(location / process["log"], "MAINLINE_FEATURE_AUTHORING ")
                receipt_file = artifacts / ("authoring-" + phase + ".json")
                receipt = original.read_json(receipt_file)
                captures = original.authoring_receipt(receipt, footer, phase, "scalar", source,
                    {"native_sha256": build["native_sha256"]}, artifacts, prior)
                identities = process.get("process_tree_resources", {}).get("process_identities", [])
                c.require(receipt.get("process_id") in [identity[0] for identity in identities],
                          "Reported authoring PID was not observed in the owned process tree")
                entry.update(receipt_sha256=c.sha(receipt_file), captures=captures, checks=receipt["checks"])
                if phase == "author":
                    prior = receipt
            except Exception as error:
                failure(label, error)
            save()
        # The independent cumulative scalar pair runs first for the earliest
        # native-popup diagnostic. Its prerequisites and both pairs' original
        # deadlines, user-data isolation and numerical predicates are unchanged.
        for phase in ("author", "reopen"):
            label = "paint-" + phase
            try:
                env = case_env("paint-pair")
                artifacts = output / (label + "-captures")
                artifacts.mkdir()
                env.update(PAINT_REOPEN="1" if phase == "reopen" else "", PAINT_CAPTURE_DIR=str(artifacts),
                           PAINT_STARTUP_OUTPUT=str(artifacts / "startup.json"))
                entry, location, process = execute(label, ("--script", "res://tests/test_paint_editor_workbench.gd"),
                    env, graphical=True, timeout=2400)
                receipt = original.terminal_marker(location / process["log"], "PAINT_EDITOR_WORKBENCH ")
                c.require(type(receipt.get("checks")) is int and receipt["checks"] > 0 and receipt.get("failures") == [] and
                          receipt.get("reopen") == ("1" if phase == "reopen" else ""), "Incomplete ordinary painting/reopen receipt")
                entry["receipt"] = receipt
                startup_path = artifacts / "startup.json"
                startup = original.read_json(startup_path)
                observed = rendering_profile.observations(startup, rendering_profile.EVALUATOR_POLICY)
                c.require(bool(observed), "Original PAINT startup did not record the actual Main rendering policy")
                entry["rendering_observation"] = {"file": startup_path.relative_to(output).as_posix(),
                                                   "sha256": c.sha(startup_path), "observations": observed}
            except Exception as error:
                failure(label, error)
            save()
        controls = [
            ("workbench-wave", "test_workbench_wave.gd", "WORKBENCH_WAVE_RESULT "),
            ("waterlab-owner-transition", "test_waterlab_owner_transition_007.gd", "WATERLAB_OWNER_TRANSITION "),
        ]
        for label, script, marker in controls:
            try:
                entry, location, process = execute(label, ("--script", "res://tests/" + script), case_env(label),
                                                   graphical=False, timeout=600)
                receipt = original.terminal_marker(location / process["log"], marker)
                successful_receipt(receipt)
                entry["receipt"] = receipt
            except Exception as error:
                failure(label, error)
            save()
        for case in c.request().get("additional_application_cases", []):
            label = case["name"]
            try:
                c.require(isinstance(label, str) and label.replace("-", "").isalnum(), "Invalid supplemental case label")
                script = case["script"]
                relative = PurePosixPath(script)
                c.require(not relative.is_absolute() and relative.as_posix() == script and
                          not {".", ".."}.intersection(relative.parts) and "\\" not in script and ":" not in script and
                          script.endswith(".gd") and (package / "godot/tests" / script).is_file(),
                          "Supplemental case must name a committed Godot test within res://tests")
                env = case_env(label)
                env["CYBERSAND_COUPLED_VEHICLES_OUTPUT"] = str(output / label / "observations")
                if script == "test_workbench_engine_lab.gd":
                    env["CYBERSAND_ENGINE_LAB_SCREENSHOT"] = str(output / label / "engine-lab.png")
                flags = ("--script", "res://tests/" + script)
                if script in ORIGINAL_M5_REDUCERS:
                    flags += ("--", "--rapier-production-owned")
                entry, location, process = execute(label, flags, env,
                    graphical=bool(case.get("graphical", False)),
                    timeout=120 if script in RENDERING_RESOURCE_CASES else (1200 if script in ORIGINAL_M5_REDUCERS else 600))
                receipt = original.terminal_marker(location / process["log"], case["marker"])
                successful_receipt(receipt)
                entry["receipt"] = receipt
                if script in RENDERING_RESOURCE_CASES:
                    c.require(receipt.get("checks") == RENDERING_RESOURCE_CASES[script],
                              "Focused rendering resource fixture did not execute its complete assertion population")
                if script == "test_mechanical_persistence_boundaries.gd":
                    reducer_path = c.ROOT / "tools/objectshard_m5/synthesis_qualification/reduce_persistence_boundaries.py"
                    reducer = c.module("baseline010_original_persistence_reducer", reducer_path)
                    reduction = reducer.reduce_report(reducer.read_report(location / process["log"]))
                    c.write(location / "original-persistence-reduction.json", reduction)
                    entry.update(independent_reduction=reduction, reducer_sha256=c.sha(reducer_path))
                if script == "test_mechanical_boat_boundaries.gd":
                    reducer_path = c.ROOT / "tools/objectshard_m5/synthesis_qualification/reduce_boat_boundaries.py"
                    reduced = location / "original-boat-boundary-reduction.json"
                    command = [sys.executable, str(reducer_path), str(location / process["log"]),
                               "--output", str(reduced)]
                    with (location / "original-boat-boundary-reducer.log").open("w", encoding="utf-8") as stream:
                        completed = subprocess.run(command, cwd=c.ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=180)
                    c.require(completed.returncode == 0, "Original boat-custody reducer refused actual engine evidence")
                    reduction = json.loads(reduced.read_text(encoding="utf-8"))
                    c.require(reduction.get("ok") is True and reduction.get("adverse_controls_rejected") == 26,
                              "Original boat-custody reducer did not reject all 26 adverse mutations")
                    entry.update(independent_reduction=reduction, reducer_sha256=c.sha(reducer_path),
                                 reducer_log_sha256=c.sha(location / "original-boat-boundary-reducer.log"),
                                 reducer_command=command)
                if script in ORIGINAL_M5_REDUCERS:
                    relative, arguments, adverse_key, adverse_count = ORIGINAL_M5_REDUCERS[script]
                    reducer_path = c.ROOT / relative
                    reduced = location / "original-m5-reduction.json"
                    command = [sys.executable, str(reducer_path), str(location / process["log"]),
                               "--output", str(reduced), *arguments]
                    with (location / "original-m5-reducer.log").open("w", encoding="utf-8") as stream:
                        completed = subprocess.run(command, cwd=c.ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=180)
                    c.require(completed.returncode == 0, "Original M5 independent reducer refused actual engine evidence")
                    reduction = json.loads(reduced.read_text(encoding="utf-8"))
                    c.require(reduction.get("ok") is True and len(reduction.get(adverse_key, [])) == adverse_count,
                              "Original M5 independent/adverse population was incomplete")
                    entry.update(independent_reduction=reduction, reducer_sha256=c.sha(reducer_path),
                                 reducer_log_sha256=c.sha(location / "original-m5-reducer.log"), reducer_command=command)
                if script in VEHICLE_RECEIPTS:
                    entry["stored_receipt_sha256"] = validate_vehicle_receipt(script, receipt, location,
                        source["source_commit"], build["native_sha256"])
                if script == "test_cumulative_vehicle_navigation.gd":
                    c.require(receipt.get("source_revision") == source["source_commit"] and
                              receipt.get("same_ordinary_application_process") is True,
                              "Vehicle navigation did not preserve the exact ordinary process/source witness")
                    captures = receipt.get("captures", [])
                    c.require(len(captures) >= 2, "Vehicle navigation did not retain both actual rendered captures")
                    entry["captures_sha256"] = {}
                    for name in captures:
                        capture = Path(name).resolve()
                        c.require(capture.is_relative_to(location.resolve()) and capture.is_file() and
                                  capture.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"), "Missing or foreign vehicle framebuffer capture")
                        entry["captures_sha256"][capture.relative_to(location).as_posix()] = c.sha(capture)
            except Exception as error:
                failure(label, error)
            save()
    try:
        c.verify_inventory(package, immutable)
        c.verify_runtime(runtime)
        rendering_profile.validate_application(report, rendering_profile.EVALUATOR_POLICY)
        report["immutable_inputs_unchanged"] = True
    except Exception as error:
        failure("final-immutable-inputs", error)
        report["immutable_inputs_unchanged"] = False
    report["status"] = "FAIL" if report["errors"] else "PASS"
    save()
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--runtime", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = qualify(args.godot.resolve(), args.package.resolve(), args.runtime.resolve(), args.output.resolve())
    print(json.dumps({"status": report["status"], "cases": len(report["cases"]), "errors": report["errors"]}))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
