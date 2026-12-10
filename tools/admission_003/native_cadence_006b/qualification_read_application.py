#!/usr/bin/env python3
"""Independent retained-artifact replay of the two original 18-case cohorts.

Source and artifact bytes are read without modifying original observations.
This is a targeted lifecycle/scientific-input join, not Mature or performance
admission and not a new execution of historical scientific populations.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path, PureWindowsPath
import re
import subprocess
import sys
import zipfile

BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
RAPIER_SHA = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
TOOLS = "tools/admission_003/native_cadence_006b/"
JSON_CASES = {
    "test_workbench_paused_step_intent": ("PAUSED_STEP_INTENT_RESULT ", "checks", 302),
    "test_workbench_step_completion_admission": ("STEP_COMPLETION_ADMISSION_RESULT ", "checks", 268),
    "test_workbench_paused_step_adoption": ("PAUSED_STEP_ADOPTION_RESULT ", "checks", 157),
    "test_workbench_step_material_completion": ("WORKBENCH_STEP_MATERIAL_RESULT ", "checks", 33),
    "test_workbench_wave": ("WORKBENCH_WAVE_RESULT ", "assertions", 1274),
    "test_cumulative_mechanical_worker_lease": ("CUMULATIVE_MECHANICAL_WORKER_LEASE ", "checks", 458),
    "test_cumulative_mechanical_scene_lifecycle": ("CUMULATIVE_MECHANICAL_WORKBENCH ", "checks", 156),
    "test_mechanical_interval_lifecycle": ("MECHANICAL_INTERVAL_LIFECYCLE ", "checks", 121),
    "test_render_ack_deadlines": ("RENDER_ACK_DEADLINES_RESULT ", "checks", 108),
    "test_material_publication_steps": ("MATERIAL_STEPS_RESULT ", "checks", 123),
    "test_material_steps_main_identity": ("MATERIAL_STEPS_IDENTITY_RESULT ", "checks", 47),
}
TEXT_CASES = {
    "test_render_cadence_worker": r"RENDER_CADENCE_WORKER: 43 checks, 0 failures; native=5 publications=4 holds=3 ACK=1",
    "test_simulation_worker_interest_ownership": r"SIMULATION_WORKER_INTEREST_OWNERSHIP: 57 assertions; 0 failures",
    "test_liquid_default_resource_lifetime": r"LIQUID_DEFAULT_RESOURCE_LIFETIME: 11 assertions; 0 failures",
    "test_liquid_desktop_default_host": r"LIQUID_DESKTOP_DEFAULT_HOST: 86 assertions; 0 failures",
    "test_coupling_lockstep_semantics": r"COUPLING_LOCKSTEP_SEMANTICS ok",
    "test_coupling_lockstep_desktop": r"COUPLING_LOCKSTEP_DESKTOP_RESULT assertions=64 failures=0",
    "test_coupling_lockstep": r"COUPLING_LOCKSTEP self-check ok steps=([1-9][0-9]*)",
}


def require(value, message):
    if not value:
        raise ValueError(message)


def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate JSON field: " + key)
        result[key] = value
    return result


def load(path):
    return json.loads(Path(path).read_bytes(), object_pairs_hook=unique)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def blob(repo, source, path):
    return subprocess.check_output(["git", "-C", str(repo), "show", source + ":" + path], timeout=60)


def blob_sha(repo, source, path):
    return hashlib.sha256(blob(repo, source, path)).hexdigest()


def process_success(record):
    require(record["status"] == "passed" and type(record["returncode"]) is int and record["returncode"] == 0
            and record["natural_completion"] is True and record["diagnostic_error"] is False
            and record["skip_messages"] == [] and record["launch_error"] is None
            and record["timeout_kind"] is None and record["capture_error"] is None,
            "Original process did not pass naturally: " + record["name"])


def embedded(log, prefix):
    rows = [json.loads(line[len(prefix):], object_pairs_hook=unique) for line in log.splitlines() if line.startswith(prefix)]
    require(len(rows) == 1, "Exactly one complete original result required: " + prefix)
    return rows[0]


def step_semantics(result, platform="Windows"):
    observations = result["observations"]
    labels = [prefix + suffix for prefix in ("moving_wave", "unchanged_wall")
              for suffix in ("_before", "_acknowledged", "_published")]
    require([row["label"] for row in observations] == labels, "Original Step observation population changed")
    require(result["render_snapshot_hz"] == 1 and result["platform"] == platform
            and result["engine"] == "4.7-stable (official)", "Original Step controls changed")
    for index in (0, 3):
        before, ack, after = observations[index:index+3]
        require(before["generation"] == ack["generation"] == after["generation"]
                and before["tick"] + 1 == ack["tick"] == after["tick"], "Exact one authoritative Step lost")
        require(ack["wave"]["water_quantity"] == before["wave"]["water_quantity"]
                and ack["wave"] == after["wave"], "Step Water quantity or subsequent native work changed")
        require(ack["image_sha256"] == ack["current_sha256"]
                and ack["uploaded_generation"] == ack["generation"]
                and ack["uploaded_revision"] == ack["simulation_revision"] == ack["render_revision"]
                and ack["step_pending"] is False, "Step acknowledged stale/uncompleted material image")
        if index == 0:
            require(ack["simulation_revision"] > before["simulation_revision"]
                    and ack["image_sha256"] != before["image_sha256"], "Moving Step did not change material")
        else:
            require(ack["simulation_revision"] == before["simulation_revision"]
                    and ack["image_sha256"] == before["image_sha256"]
                    and ack["uploaded_serial"] == before["uploaded_serial"], "Unchanged Step fabricated material upload")


def case_result(name, log, native_sha, platform="Windows"):
    require("Godot Engine v4.7.stable.official.5b4e0cb0f" in log, "Original engine banner absent")
    require("PHYSICS ENGINE 2D: Rapier2D v0.35.2" in log, "Original Rapier banner absent")
    if name in TEXT_CASES:
        matches = re.findall("^" + TEXT_CASES[name] + "$", log, re.MULTILINE)
        require(len(matches) == 1, "Original complete assertion marker changed: " + name)
        return {"complete_original_marker": re.search("^" + TEXT_CASES[name] + "$", log, re.MULTILINE).group(0)}
    prefix, key, count = JSON_CASES[name]
    result = embedded(log, prefix)
    require(type(result[key]) is int and result[key] == count and
            (result["failures"] == [] if type(result["failures"]) is list else type(result["failures"]) is int and result["failures"] == 0),
            "Original complete assertion count/failures changed: " + name)
    if name == "test_workbench_step_material_completion":
        step_semantics(result, platform)
    if name == "test_workbench_wave":
        require(result["failure_details"] == [] and result["native_ticks"] == 35
                and result["godot"] == "4.7-stable (official)", "Original complete Wave work changed")
    if name.startswith("test_material_"):
        require(result["physical_credit"] is False and result["complete"] is True, "Model proof falsely claims physical credit")
    if name == "test_cumulative_mechanical_scene_lifecycle":
        require(result["native_sha256"] == native_sha and result["platform"] == platform
                and result["ok"] is True, "Actual mechanical native DLL identity mismatch")
    return {key: count, "scope": result.get("scope"), "physical_credit": result.get("physical_credit"),
            "embedded_result_sha256": hashlib.sha256(json.dumps(result, sort_keys=True, separators=(",", ":")).encode()).hexdigest()}


def main(args):
    repo, artifacts = args.repo.resolve(), args.artifacts.resolve()
    report = {"schema": "cybersand.006b.independent-original-application-replay.v1", "status": "READING",
              "reader_sha256": sha(__file__), "source": args.source, "run": "48569329047", "groups": [],
              "scope": "Retained actual Windows original cohorts and genuine producers; no new execution, full campaign, Mature or performance admission",
              "performance_admission": False, "original_mature_qualification": False}
    index = load(artifacts / "artifact-index.json")
    selected = [row for row in index if row["name"].startswith(("006b-originals-", "native-candidate-windows-",
        "linux-runtime-", "godot-build-timing-", "006b-native-controls-"))]
    report["artifact_custody"] = []
    for row in selected:
        archive = artifacts / (str(row["id"]) + ".zip")
        require(sha(archive) == row["digest"].removeprefix("sha256:") and archive.stat().st_size == row["size"],
                "Retained GitHub artifact digest/size mismatch")
        with zipfile.ZipFile(archive) as z:
            for member in z.infolist():
                if member.is_dir():
                    continue
                require(hashlib.sha256(z.read(member)).hexdigest() == sha(artifacts / str(row["id"]) / member.filename),
                        "Extracted artifact differs: " + member.filename)
        report["artifact_custody"].append({**row, "independent_bytes_verified": True})
    tree = subprocess.check_output(["git", "-C", str(repo), "rev-parse", args.source + "^{tree}"], timeout=60).decode().strip()
    report["tree"] = tree
    sys.path.insert(0, str(repo / "tools/ci"))
    import run_godot_regressions as original_runner
    require(sha(original_runner.__file__) == blob_sha(repo, args.source, "tools/ci/run_godot_regressions.py"),
            "Independent replay must use the exact original supervisor diagnostics")
    provenance = load(artifacts / "16415079597/candidate-provenance.json")
    native = artifacts / "16415079597/cybersand_native.windows.x86_64.dll"
    require(provenance["kind"] == "source-built-windows-candidate" and provenance["source_commit"] == provenance["build_commit"] == args.source
            and provenance["source_tree"] == tree and provenance["sha256"] == sha(native)
            and provenance["size"] == native.stat().st_size and provenance["artifact"] == NATIVE,
            "Genuine Windows producer identity mismatch")
    native_inputs = provenance["source_inputs"]
    paths = subprocess.check_output(["git", "-C", str(repo), "ls-tree", "-r", "--name-only", args.source,
        "--", "native/include", "native/src", "godot/native_extension"], timeout=60).decode().splitlines()
    suffixes = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
    require(set(native_inputs) == {p for p in paths if Path(p).suffix in suffixes}, "Native source/header population incomplete")
    for path, digest in native_inputs.items():
        require(blob_sha(repo, args.source, path) == digest, "Compiled input differs from exact source: " + path)
    report["genuine_windows_native"] = {"sha256": sha(native), "bytes": native.stat().st_size,
        "source_input_count": len(native_inputs), "manifest_sha256": sha(artifacts / "16415079597/candidate-provenance.json")}
    report["producer_receipts"] = []
    for platform, artifact in (("windows", "16415858515"), ("linux", "16415863862")):
        directory = artifacts / artifact / ("extension-" + platform)
        process = load(directory / "receipt.json")
        compile_path = directory / "compilation/compilation.json"
        compiled = load(compile_path)
        require(process["status"] == "passed" and process["complete"] is True and process["natural_completion"] is True
                and process["returncode"] == 0 and process["timed_out"] is False and process["timeout_seconds"] == 3600
                and process["source"]["commit"] == args.source and process["source"]["tree"] == tree,
                "Genuine producer command did not complete")
        require(sha(directory / process["log"]) == process["log_sha256"], "Producer log changed")
        require(compiled["source_commit"] == args.source and compiled["status"] == "passed" and compiled["complete"] is True
                and compiled["returncode"] == 0 and compiled["jobs"] == 2 and compiled["signal"] is None
                and compiled["cleanup_error"] is None and not compiled["surviving_descendants"]
                and not compiled["terminated_descendants"], "Genuine compile/cleanup failed")
        require(len(compiled["records"]) == 20 and len(compiled["source_sha256"]) == 19, "Producer translation-unit population changed")
        for row in compiled["records"]:
            require(row["returncode"] == 0 and row.get("cancelled", False) is False
                    and sha(compile_path.parent / row["log"]) == row["log_sha256"], "Actual compile/link record failed or changed")
        for path, digest in compiled["source_sha256"].items():
            relative = path.split("/cybersand/cybersand/", 1)[1]
            require(native_inputs[relative] == digest, "Actual compiled translation unit not in native manifest")
        runtime = native if platform == "windows" else artifacts / "16417676469/libcybersand_native.linux.x86_64.so"
        require(compiled["output_sha256"] == sha(runtime), "Produced binary differs from retained artifact")
        report["producer_receipts"].append({"platform": platform, "receipt_sha256": sha(directory / "receipt.json"),
            "compilation_sha256": sha(compile_path), "binary_sha256": sha(runtime), "compile_units": 19, "link_steps": 1,
            "compiler": compiled["original_command"][0], "natural_completion": True, "cleanup_confirmed": True})
    linux = artifacts / "16417676469"
    require((linux / "source-sha.txt").read_text().strip() == args.source, "Linux runtime source marker changed")
    for line in (linux / "runtime.sha256").read_text().splitlines():
        digest, name = line.split()
        require(sha(linux / name) == digest, "Linux runtime binary hash changed")
    require(sha(linux / "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so") ==
            "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e", "Retained Linux Rapier changed")
    profile_bytes = blob(repo, args.source, TOOLS + "qualification_windows_profile.json")
    profile = json.loads(profile_bytes, object_pairs_hook=unique)
    groups = {row["name"]: row["cases"] for row in profile["groups"]}
    all_cases = {row["name"]: row for rows in groups.values() for row in rows}
    require(len(all_cases) == 18 and set(all_cases) == set(JSON_CASES) | set(TEXT_CASES), "Original targeted population changed")
    for row in all_cases.values():
        require(blob_sha(repo, BASELINE, row["original_fixture_path"]) == row["original_fixture_sha256"] ==
                blob_sha(repo, args.source, row["original_fixture_path"]), "Original fixture assertion body changed")
    union = {mode: [] for mode in ("native_inner_poll", "interruptible_sliced_deadline")}
    seen_groups = set()
    for artifact in selected:
        if not artifact["name"].startswith("006b-originals-"):
            continue
        base = artifacts / str(artifact["id"]) / "cadence-originals"
        result = load(base / "qualification.json")
        mode, group = result["requested_mode"], result["group"]
        require((mode, group) not in seen_groups and mode in union and group in groups, "Repeated/unknown original cohort")
        seen_groups.add((mode, group))
        require(result["status"] == "passed" and result["completed"] is True and result["errors"] == []
                and result["incomplete_cases"] == [] and result["source_drift"] == []
                and result["source_commit"] == result["runtime_source_commit"] == result["runtime_build_commit"] == args.source
                and result["source_tree"] == tree and result["requested_platform"] == "windows"
                and result["full_regression_qualification"] is False and result["original_mature_qualification"] is False,
                "Actual original group status/source differs")
        require(result["native_source_inputs"] == result["native_input_sha256"] == native_inputs
                and result["cybersand_runtime"]["sha256"] == provenance["sha256"]
                and result["rapier_runtime"]["sha256"] == RAPIER_SHA
                and result["tested_inputs"][NATIVE] == provenance["sha256"] and result["tested_inputs"][RAPIER] == RAPIER_SHA,
                "Actual original group used another native input/binary")
        require(result["godot_identity"] == {
            "archive_sha512": "41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9",
            "archive_size": 83764371, "console_sha256": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
            "runtime_sha256": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
            "version": "4.7.stable.official.5b4e0cb0f"}, "Original pinned Godot identity differs")
        require(load(base / "candidate-provenance.json") == provenance, "Group native manifest differs")
        for field, path in (("runner_sha256", TOOLS + "qualification_application.py"),
                            ("profile_sha256", TOOLS + "qualification_windows_profile.json"),
                            ("bridge_sha256", TOOLS + "scheduler_bridge_contract.gd"),
                            ("original_supervisor_sha256", "tools/ci/run_godot_regressions.py")):
            require(result[field] == blob_sha(repo, args.source, path), "Group harness source differs: " + path)
        expected_cases = groups[group]
        names = [row["name"] for row in expected_cases]
        require(result["assigned_cases"] == names and result["executed_case_count"] == len(names)
                and result["original_population_count"] == 18 and result["original_registry_population"] == 705,
                "Original population count changed")
        require([r["name"] for r in result["results"]] == ["import", "native_cadence_bridge_contract", *names],
                "Original group command order/population changed")
        cohort = {"artifact_id": artifact["id"], "mode": mode, "group": group,
            "qualification_sha256": sha(base / "qualification.json"), "cases": []}
        for record in result["results"]:
            process_success(record)
            require(record["requested_cadence_mode"] == mode and record["execution_policy"] == profile["execution_policy"],
                    "Original clock/cleanup policy or requested mode changed")
            log_path = base / record["evidence_directory"] / record["log"]
            require(sha(log_path) == record["log_sha256"] == result["log_sha256"][log_path.relative_to(base).as_posix()],
                    "Original raw log bytes changed")
            log = log_path.read_text(errors="strict")
            require(not original_runner.case_diagnostic_error(record["name"], log, 0)
                    and not any(re.search(r"\bskipped\b|^\s*SKIP\b", line, re.IGNORECASE) for line in log.splitlines()),
                    "Original strict diagnostics/skipped-case predicates reject raw output")
            if record["role"] == "preflight":
                require(record["timeout_seconds"] == (1200 if record["name"] == "import" else 300), "Preflight bound changed")
                if record["name"] == "native_cadence_bridge_contract":
                    bridge = embedded(log, "ADMISSION_006B_BRIDGE_CONTRACT_RESULT ")
                    require(bridge == result["actual_bridge_preflight"] and bridge["checks"] ==
                            (49 if mode == "interruptible_sliced_deadline" else 48) and bridge["failures"] == []
                            and len(bridge["observations"]) == 14 and bridge["worker_policy"]["mode"] == mode
                            and bridge["worker_policy"]["requested_mode"] == mode
                            and bridge["worker_policy"]["instance_available"] is True
                            and bridge["worker_policy"]["binding_available"] is True, "Genuine mode preflight failed")
                    cohort["bridge_checks"] = bridge["checks"]
                continue
            original = all_cases[record["name"]]
            require(record["timeout_seconds"] == original["timeout_seconds"] and record["requires_display"] is False,
                    "Original case watchdog/display changed")
            command = record["command"]
            require(PureWindowsPath(command[0]).name == "Godot_v4.7-stable_win64_console.exe"
                    and command[1] == "--headless" and command[2] == "--path" and command[4:] == original["flags"],
                    "Original case arguments changed")
            parsed = case_result(record["name"], log, provenance["sha256"])
            cohort["cases"].append({"name": record["name"], "seconds": record["seconds"], "watchdog_seconds": record["timeout_seconds"],
                "natural_completion": True, "log_sha256": sha(log_path), "original_result": parsed})
            union[mode].append(record["name"])
        report["groups"].append(cohort)
    require(len(seen_groups) == 8 and all(Counter(names) == Counter(all_cases.keys()) for names in union.values()),
            "Incomplete original 18-case union for candidate mode")
    controls = artifacts / "16415208856"
    require((controls / "signal.log").read_text().strip() == "WORKER_DEADLINE_SIGNAL checks=124 failures=0 production_acceptance=false"
            and (controls / "win32.log").read_text().strip() ==
            "WORKER_DEADLINE_WIN32_CONTRACT checks=105 failures=0 actual_windows_execution=false production_acceptance=false",
            "Fresh normal native control population changed")
    report.update(status="PASS", actual_original_cases=36, actual_modes=2, original_cases_per_mode=18,
        source_input_count=len(native_inputs), fresh_normal_native_controls={"portable_checks":124,"Windows_API_stub_checks":105,
            "actual_Windows_kernel_execution":False,"signal_binary_sha256":sha(controls/"signal"),"win32_stub_binary_sha256":sha(controls/"win32")},
        plan_metadata_residue={"profile_registry_population":profile["registry_population"],"actual_registry_population":705,
            "interpretation":"Frozen plan-only count predates companion probe rename; all actual groups used the original 705-case registry and exact disjoint18 subset. Old receipts remain unchanged."})
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({key:report[key] for key in ("status","actual_original_cases","actual_modes","source_input_count")}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--artifacts", type=Path, required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    main(parser.parse_args())
