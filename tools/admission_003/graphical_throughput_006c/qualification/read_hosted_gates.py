#!/usr/bin/env python3
"""Independently replay actual balanced Step and additive ANGLE resource gates."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path, PureWindowsPath

from original_routes import BASELINE, git, load_originals, protected_inputs, select
from read_mature_phases import require, strict_json
from read_numerical_route import PRODUCTION, relative, sha


def receipt(directory, root, source, observer_source, route, config, config_sha):
    path = directory / "original-observer.json"
    value = strict_json(path.read_bytes())
    additive = route == "candidate-controls"
    require(value["schema"] == "cybersand.006c.original-observer.v1" and value["route"] == route
            and value["status"] == "passed" and value["completed"] is True and value["errors"] == []
            and value["additive_candidate_controls"] is additive and value["original_acceptance_fixture"] is (not additive)
            and value["full_campaign_qualification"] is False and value["physical_owner_acceptance"] is False,
            "Actual gate outcome or original/additive classification differs")
    require(value["source"]["commit"] == source
            and value["source"]["tree"] == git(root, "rev-parse", source + "^{tree}").decode().strip()
            and value["original_inputs"] == protected_inputs(root)
            and value["configuration"] == config and value["configuration_source"]["sha256"] == config_sha,
            "Actual source/registration/configuration differs")
    for name in PRODUCTION:
        source_path = "godot/scripts/" + name
        if source == BASELINE and name in ("exact_material_upload.gd", "emission_presentation_reuse.gd"):
            require(source_path not in value["source"]["inputs"] and not git(root, "ls-tree", source, "--", source_path),
                    "Untouched B acquired a candidate helper")
        else:
            require(value["source"]["inputs"][source_path] == hashlib.sha256(git(root, "show", source + ":" + source_path)).hexdigest(),
                    "Executed graphical source differs")
    require(set(value["observer"]) == {"run_originals.py", "original_routes.py"}, "Complete observer source identities required")
    for name, digest in value["observer"].items():
        source_path = "tools/admission_003/graphical_throughput_006c/qualification/" + name
        require(digest == hashlib.sha256(git(root, "show", observer_source + ":" + source_path)).hexdigest(),
                "Exact executed observer source differs")
    provenance_bytes = git(root, "show", BASELINE + ":godot/addons/cybersand_native/runtime-provenance.json")
    provenance = strict_json(provenance_bytes)
    runtime = value["runtime"]
    require(runtime["runtime_source_commit"] == runtime["runtime_build_commit"] == "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
            and runtime["runtime_provenance"]["sha256"] == hashlib.sha256(provenance_bytes).hexdigest()
            and runtime["native_source_inputs"] == provenance["source_inputs"]
            and runtime["cybersand_runtime"]["sha256"] == "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
            and runtime["rapier_runtime"]["sha256"] == "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
            and value["rapier_source_commit"] == "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52", "B runtime/source custody differs")
    lock = strict_json(git(root, "show", BASELINE + ":tools/pubpres_final_frame_budget/engine.lock.json"))["official_reference"]
    require(all(value["engine"][actual] == lock[expected] for actual, expected in
        (("version", "version"), ("archive_sha512", "sha512"), ("console_sha256", "console_sha256"), ("runtime_sha256", "gui_sha256")))
        and value["host"]["platform"].startswith("Windows"), "Actual pinned Windows engine differs")
    originals = load_originals(root)
    expected = [originals[0].case_dict(case) for case in select(route, "windows", originals)]
    require(value["plan"] == expected and [entry["case"] for entry in value["cases"][1:]] == expected
            and len(value["cases"]) == len(expected) + 1 and value["cases"][0]["case"]["name"] == "import",
            "Every exact gate registration must execute once")
    cases = []
    for index, entry in enumerate(value["cases"]):
        folder = relative(directory, entry["relative_directory"])
        process = entry["process"]
        log = relative(folder, process["log"])
        require(sha(log) == process["log_sha256"] == entry["log_sha256"] and not entry["failed"]
                and process["returncode"] == 0 and process["natural_completion"] is True
                and process["status"] == "passed" and process["timeout_seconds"] == entry["case"]["timeout_seconds"] == 1200
                and 0 < process["seconds"] <= 1200 and process["diagnostic_error"] is False
                and process.get("launch_error") is None and process.get("capture_error") is None,
                "Actual gate log, unchanged deadline or natural completion differs")
        raw = log.read_text(encoding="utf-8-sig")
        require("SCRIPT ERROR:" not in raw and "\nERROR:" not in raw, "Actual gate emitted an error")
        if index:
            case = expected[index - 1]
            fixture = "godot/" + case["flags"][case["flags"].index("--script") + 1].removeprefix("res://")
            require(value["source"]["inputs"][fixture] == hashlib.sha256(git(root, "show", source + ":" + fixture)).hexdigest(),
                    "Actual gate fixture source differs")
            if not additive:
                require(git(root, "show", source + ":" + fixture) == git(root, "show", BASELINE + ":" + fixture),
                        "Original Step fixture changed")
            if case["requires_display"]:
                require("--headless" not in process["command"] and not process["skip_messages"] and "ANGLE (" in raw,
                        "Actual graphical gate was skipped/headless")
            else:
                require(not additive and "--headless" in process["command"] and not process["skip_messages"],
                        "Original completed-image Step must retain its registered headless route")
        cases.append({"name": entry["case"]["name"], "case_seconds": process["seconds"], "log_sha256": sha(log),
                      "log": log, "folder": folder, "raw": raw, "retained_readback": entry.get("readback")})
    return value, cases


def step(raw):
    prefix = "WORKBENCH_STEP_MATERIAL_RESULT "
    rows = [strict_json(line[len(prefix):]) for line in raw.splitlines() if line.startswith(prefix)]
    require(len(rows) == 1 and rows[0]["checks"] == 33 and rows[0]["failures"] == []
            and rows[0]["render_snapshot_hz"] == 1 and rows[0]["engine"] == "4.7-stable (official)", "Original Step terminal differs")
    result = rows[0]
    expected = [label + suffix for label in ("moving_wave", "unchanged_wall") for suffix in ("_before", "_acknowledged", "_published")]
    observations = result["observations"]
    require([row["label"] for row in observations] == expected, "Complete six-witness Step population required")
    for index in (0, 3):
        before, ack, settled = observations[index:index + 3]
        require(ack["tick"] == before["tick"] + 1 and ack["generation"] == before["generation"]
                and ack["uploaded_generation"] == ack["generation"] and ack["image_sha256"] == ack["current_sha256"]
                and ack["uploaded_revision"] == ack["render_revision"] == ack["simulation_revision"]
                and ack["step_pending"] is False and ack["wave"]["healthy"] is True
                and ack["wave"]["water_quantity"] == before["wave"]["water_quantity"]
                and settled["tick"] == ack["tick"] and settled["wave"] == ack["wave"], "Completed-image one-tick authority differs")
        if index == 0:
            require(ack["simulation_revision"] > before["simulation_revision"] and ack["image_sha256"] != before["image_sha256"],
                    "Original moving Step did not perform changed work")
        else:
            require(ack["simulation_revision"] == before["simulation_revision"]
                    and ack["image_sha256"] == before["image_sha256"] and ack["uploaded_serial"] == before["uploaded_serial"],
                    "Original unchanged Step upload contract differs")
    return result


def replay(directory, root, source, mode):
    request_bytes = git(root, "show", source + ":.github/admission-003-graphical-throughput-006c-request.json")
    request = strict_json(request_bytes)
    if mode == "balanced":
        path = directory / "balanced-originals.json"
        value = strict_json(path.read_bytes())
        require(value["schema"] == "cybersand.006c.balanced-originals.v1" and value["status"] == "passed"
                and value["baseline"] == BASELINE and value["candidate"] == source and value["route"] == "step"
                and value["order"] == ["B", "C", "C", "B"] and len(value["arms"]) == 4
                and value["performance_claim"] is False and value["request_sha256"] == hashlib.sha256(request_bytes).hexdigest()
                and value["configuration"] == {"B": {}, "C": request["configuration"]}, "Actual same-host balanced control scope differs")
        arms = []
        runtimes = []
        for index, (label, entry) in enumerate(zip(value["order"], value["arms"])):
            arm_source = BASELINE if label == "B" else source
            arm = directory / f"{index:02d}-{label}"
            config_path = directory / (label + "-configuration.json")
            require(strict_json(config_path.read_bytes()) == value["configuration"][label]
                    and entry["ordinal"] == index and entry["label"] == label and entry["source"] == arm_source
                    and entry["returncode"] == 0 and entry["status"] == "passed"
                    and entry["receipt_sha256"] == sha(arm / "original-observer.json"), "Balanced arm order/source/receipt differs")
            actual, cases = receipt(arm, root, arm_source, source, "step", value["configuration"][label], sha(config_path))
            require(actual["host"] == {key: val for key, val in value["host"].items() if key != "run_id"}
                    and actual["run_id"] == value["host"]["run_id"] and actual["observer"]["run_originals.py"] == value["observer_sha256"],
                    "Balanced controls did not execute on the same recorded host/observer")
            terminal = step(cases[1]["raw"])
            require(cases[1]["retained_readback"] == {"original_step_terminal": terminal}, "Original retained Step result differs")
            runtimes.append(actual["runtime"])
            arms.append({"ordinal": index, "arm": label, "source": arm_source, "checks": 33, "witnesses": 6,
                         "case_seconds": cases[1]["case_seconds"], "log_sha256": cases[1]["log_sha256"],
                         "receipt_sha256": entry["receipt_sha256"], "configuration": actual["configuration"]})
        require(all(runtime == runtimes[0] for runtime in runtimes), "Balanced complete runtime/source receipts differ")
        return {"schema": "cybersand.006c.independent-hosted-gates.v1", "status": "PASS", "mode": mode,
                "source": source, "receipt_sha256": sha(path), "host": value["host"], "arms": arms,
                "original_acceptance": True, "application_speedup_claim": False, "physical_gpu_acceptance": False,
                "independent_reader_sha256": sha(Path(__file__)), "complete_runtime_inputs_equal": True,
                "graphical_execution": False,
                "scope": "Unchanged registered headless real Main/native completed-image Step controls; graphical resource controls are a separate additive route"}
    value, cases = receipt(directory, root, source, source, "candidate-controls", request["configuration"], hashlib.sha256(request_bytes).hexdigest())
    prefix = "EXACT_MATERIAL_UPLOAD_006C_RESULT "
    rows = [strict_json(line[len(prefix):]) for line in cases[1]["raw"].splitlines() if line.startswith(prefix)]
    require(len(rows) == 1 and rows[0]["checks"] == 114 and rows[0]["failures"] == 0
            and rows[0]["actual_texture_readbacks"] == 18 and rows[0]["native_domain"] is True
            and rows[0]["graphical"] is True and rows[0]["backend"] == "opengl3_angle"
            and cases[1]["retained_readback"] == {"additive_publication": rows[0]}, "Complete actual publication gate differs")
    source_path = "tools/admission_003/graphical_throughput_006c/render_reuse/read_emission_evidence.py"
    path = root / source_path
    require(path.read_bytes() == git(root, "show", source + ":" + source_path), "Exact executed emission byte reader differs")
    require((cases[2]["folder"] / "process.log").read_bytes() == cases[2]["log"].read_bytes(), "Emission byte reader used another raw log")
    spec = importlib.util.spec_from_file_location("independent_source_bound_emission", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    emission = module.controls(cases[2]["folder"], root)
    require(emission["rows"] == 86 and emission["raw_frames_replayed"] == 362
            and emission["nested_property_list_draws"] == 6 and emission["identity"]["driver"] == "opengl3_angle"
            and cases[2]["retained_readback"] == {"additive_emission": emission, "raw_hdr_reader_sha256": sha(path)},
            "Complete actual first/steady/nested HDR byte replay differs")
    return {"schema": "cybersand.006c.independent-hosted-gates.v1", "status": "PASS", "mode": mode,
            "source": source, "receipt_sha256": sha(directory / "original-observer.json"), "host": value["host"],
            "run": value["run_id"], "publication": rows[0], "emission": emission,
            "cases": [{key: case[key] for key in ("name", "case_seconds", "log_sha256")} for case in cases],
            "original_acceptance": False, "application_speedup_claim": False, "physical_gpu_acceptance": False,
            "independent_reader_sha256": sha(Path(__file__)), "raw_hdr_reader_sha256": sha(path)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--mode", choices=("balanced", "candidate-controls"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    value = replay(args.directory.resolve(), args.source_root.resolve(), args.expected_source, args.mode)
    args.output.write_text(json.dumps(value, indent=2) + "\n")
    print(json.dumps({key: value[key] for key in ("status", "mode", "source")}))
