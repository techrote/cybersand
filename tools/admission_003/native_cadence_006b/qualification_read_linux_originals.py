#!/usr/bin/env python3
"""Join the separately retained Linux original cohorts to the genuine producer."""
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import sys
import zipfile

import qualification_read_application as shared

NATIVE = "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
RAPIER_SHA = "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e"


def main(args):
    repo, artifacts, producer = args.repo.resolve(), args.artifacts.resolve(), args.producer_artifacts.resolve()
    prior = shared.load(args.producer_replay)
    shared.require(prior["status"] == "PASS" and prior["source"] == args.source and prior["source_input_count"] == 155,
                   "Independent genuine producer replay is incomplete")
    output = {"schema": "cybersand.006b.independent-linux-original-replay.v1", "status": "READING",
        "source": args.source, "tree": prior["tree"], "reader_sha256": shared.sha(__file__),
        "shared_reader_sha256": shared.sha(shared.__file__), "producer_replay_sha256": shared.sha(args.producer_replay),
        "scope": "Exact retained Linux original cohorts and producer rejoin, no new execution or performance/Mature admission",
        "groups": [], "artifact_custody": [], "original_mature_qualification": False, "performance_admission": False}
    index = shared.load(artifacts / "artifact-index.json")
    for artifact in index:
        archive = artifacts / (str(artifact["id"]) + ".zip")
        shared.require(shared.sha(archive) == artifact["digest"].removeprefix("sha256:")
                       and archive.stat().st_size == artifact["size"], "Original recovered artifact bytes changed")
        with zipfile.ZipFile(archive) as z:
            for member in z.infolist():
                if not member.is_dir():
                    shared.require(shared.hashlib.sha256(z.read(member)).hexdigest() ==
                                   shared.sha(artifacts / str(artifact["id"]) / member.filename), "Extracted member changed")
        output["artifact_custody"].append({**artifact, "all_extracted_member_bytes_verified": True})
    selection_path = artifacts / "16417502074/producer-selection.json"
    selection = shared.load(selection_path)
    shared.require(selection["schema"] == "cybersand.006b.exact-producer-artifact-selection.v1"
        and selection["application_source"] == args.source and selection["repository"] == "techrote/cybersand"
        and selection["run_id"] == 48569329047 and selection["run_attempt"] == 1
        and all(job["conclusion"] == "success" and job["status"] == "completed" for job in selection["jobs"]),
        "Producer selection is not the completed exact-source producer")
    selected = selection["artifacts"]["linux_id"]
    shared.require(selected["id"] == 16417676469 and selected["digest"].removeprefix("sha256:") ==
                   shared.sha(producer / "16417676469.zip"), "Cross-run Linux artifact selection changed")
    binary = producer / "16417676469/libcybersand_native.linux.x86_64.so"
    native_sha = shared.sha(binary)
    shared.require(next(p["binary_sha256"] for p in prior["producer_receipts"] if p["platform"] == "linux") == native_sha,
                   "Linux binary differs from independently verified fresh compile/link")
    native_inputs = shared.load(producer / "16415079597/candidate-provenance.json")["source_inputs"]
    for path, digest in native_inputs.items():
        shared.require(shared.blob_sha(repo, args.source, path) == digest, "Exact source input differs: " + path)
    output["genuine_runtime"] = {"source": args.source, "native_sha256": native_sha, "rapier_sha256": RAPIER_SHA,
        "source_input_count": len(native_inputs), "producer_selection_sha256": shared.sha(selection_path),
        "producer_artifact_id": selected["id"], "producer_artifact_digest": selected["digest"]}
    profile = json.loads(shared.blob(repo, args.source, shared.TOOLS + "qualification_windows_profile.json"), object_pairs_hook=shared.unique)
    groups = {g["name"]: g["cases"] for g in profile["groups"]}
    cases = {row["name"]: row for group in groups.values() for row in group}
    shared.require(len(cases) == 18, "Original complete population changed")
    for row in cases.values():
        shared.require(shared.blob_sha(repo, shared.BASELINE, row["original_fixture_path"]) == row["original_fixture_sha256"] ==
                       shared.blob_sha(repo, args.source, row["original_fixture_path"]), "Original fixture body changed")
    sys.path.insert(0, str(repo / "tools/ci"))
    import run_godot_regressions as supervisor
    shared.require(shared.sha(supervisor.__file__) == shared.blob_sha(repo, args.source, "tools/ci/run_godot_regressions.py"),
                   "Original supervisor diagnostics differ")
    seen, union = set(), {"native_inner_poll": [], "interruptible_sliced_deadline": []}
    for artifact in index:
        if not artifact["name"].startswith("006b-linux-originals-"):
            continue
        directory = artifacts / str(artifact["id"]) / "cadence-originals"
        result = shared.load(directory / "qualification.json")
        mode, group = result["requested_mode"], result["group"]
        shared.require(mode in union and group in groups and (mode, group) not in seen, "Unexpected/repeated Linux cohort")
        seen.add((mode, group))
        shared.require(result["status"] == "passed" and result["completed"] is True and result["source_commit"] == args.source
            and result["source_tree"] == prior["tree"] and result["errors"] == result["incomplete_cases"] == result["source_drift"] == []
            and result["requested_platform"] == "linux" and result["full_regression_qualification"] is False
            and result["original_mature_qualification"] is False, "Original Linux group failed or changed identity")
        runtime = result["runtime_qualification"]
        shared.require(runtime["source_sha"] == args.source and runtime["native_sha256"] == native_sha
            and runtime["rapier_sha256"] == RAPIER_SHA and runtime["manifest_sha256"] == shared.sha(producer / "16417676469/runtime.sha256")
            and result["native_input_sha256"] == native_inputs and result["tested_inputs"][NATIVE] == native_sha
            and result["tested_inputs"][RAPIER] == RAPIER_SHA, "Actual Linux native inputs/runtime differ")
        shared.require(result["godot_identity"] == {"runtime_sha256": "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
                                                   "version": "4.7.stable.official.5b4e0cb0f"}, "Original pinned Linux engine differs")
        for field, path in (("runner_sha256", shared.TOOLS + "qualification_application.py"),
                            ("profile_sha256", shared.TOOLS + "qualification_windows_profile.json"),
                            ("bridge_sha256", shared.TOOLS + "scheduler_bridge_contract.gd"),
                            ("original_supervisor_sha256", "tools/ci/run_godot_regressions.py")):
            shared.require(result[field] == shared.blob_sha(repo, args.source, path), "Actual Linux qualification apparatus differs")
        names = [r["name"] for r in groups[group]]
        shared.require(result["assigned_cases"] == names and result["executed_case_count"] == len(names)
            and result["original_registry_population"] == 705 and result["original_population_count"] == 18
            and [r["name"] for r in result["results"]] == ["import", "native_cadence_bridge_contract", *names],
            "Linux original case population/order changed")
        row = {"artifact_id": artifact["id"], "mode": mode, "group": group,
               "qualification_sha256": shared.sha(directory / "qualification.json"), "cases": []}
        for process in result["results"]:
            shared.process_success(process)
            shared.require(process["execution_policy"] == profile["execution_policy"] and process["requested_cadence_mode"] == mode,
                           "Literal original Linux watchdog/cleanup policy or mode differs")
            path = directory / process["evidence_directory"] / process["log"]
            shared.require(shared.sha(path) == process["log_sha256"] == result["log_sha256"][path.relative_to(directory).as_posix()],
                           "Original Linux raw log changed")
            log = path.read_text(errors="strict")
            shared.require(not supervisor.case_diagnostic_error(process["name"], log, 0)
                and not any(re.search(r"\bskipped\b|^\s*SKIP\b", line, re.IGNORECASE) for line in log.splitlines()),
                "Original Linux strict diagnostics or skip predicate rejects output")
            if process["role"] == "preflight":
                shared.require(process["timeout_seconds"] == (1200 if process["name"] == "import" else 300), "Preflight bound changed")
                if process["name"] == "native_cadence_bridge_contract":
                    bridge = shared.embedded(log, "ADMISSION_006B_BRIDGE_CONTRACT_RESULT ")
                    shared.require(bridge == result["actual_bridge_preflight"] and bridge["checks"] ==
                        (48 if mode == "native_inner_poll" else 49) and bridge["failures"] == [] and bridge["platform"] == "Linux"
                        and len(bridge["observations"]) == 14 and bridge["worker_policy"]["mode"] == mode
                        and bridge["worker_policy"]["requested_mode"] == mode
                        and bridge["worker_policy"]["binding_available"] is True
                        and bridge["worker_policy"]["instance_available"] is True, "Actual Linux mode preflight failed")
                    row["bridge_checks"] = bridge["checks"]
                continue
            original = cases[process["name"]]
            command = process["command"]
            shared.require(process["timeout_seconds"] == original["timeout_seconds"] and process["requires_display"] is False
                and Path(command[0]).name == "Godot_v4.7-stable_linux.x86_64" and command[1:3] == ["--headless", "--path"]
                and command[4:] == original["flags"], "Original Linux command/watchdog changed")
            parsed = shared.case_result(process["name"], log, native_sha, "Linux")
            row["cases"].append({"name": process["name"], "seconds": process["seconds"], "watchdog_seconds": process["timeout_seconds"],
                                 "log_sha256": shared.sha(path), "natural_completion": True, "original_result": parsed})
            union[mode].append(process["name"])
        output["groups"].append(row)
    shared.require(len(seen) == 8 and all(Counter(values) == Counter(cases.keys()) for values in union.values()),
                   "Incomplete Linux original 18-case union for a candidate mode")
    output.update(status="PASS", actual_original_cases=36, actual_modes=2, original_cases_per_mode=18)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(output, indent=2, sort_keys=True) + "\n")
    print(json.dumps({key: output[key] for key in ("status", "actual_original_cases", "actual_modes")}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--artifacts", type=Path, required=True)
    parser.add_argument("--producer-artifacts", type=Path, required=True)
    parser.add_argument("--producer-replay", type=Path, required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    main(parser.parse_args())
