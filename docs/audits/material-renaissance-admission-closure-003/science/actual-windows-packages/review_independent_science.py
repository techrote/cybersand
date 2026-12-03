#!/usr/bin/env python3
"""Reread actual Windows consumer science through unchanged final validators."""
import argparse
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

sys.dont_write_bytecode = True
SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
TREE = "ded21457c3c6dbdee19a1c0c52032825272bafb5"
ARCHIVE_SHA = "527fe643f4d6c4c4c25f33efc8c42ea3fc5eb18d3cebafb43e1cbe437062e51b"
ENGINE = "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c"
NATIVE = "aaeb1235e94bd8834f1d3a0b40bc1cb94c8078668c1cee628266465ea7f97b40"
ENGINEERING_SHA = "b3b63c00c4574dc2a5ef9fe54cf8ba7bec0da738880467e5f831bec7fa205451"
MANIFEST_SHA = "156752fc56ba5433387ad319caf28264751d7f09bea2dfb15b4f5e1b6fd7da4a"
PREFIX = "evidence/independent-windows/"


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser()
    for name in ("archive", "metadata", "job", "repository", "candidate", "desktop-archive", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    assert not args.output.exists()
    assert args.archive.stat().st_size == 32931763 and digest(args.archive) == ARCHIVE_SHA
    metadata, job = (json.loads(path.read_text()) for path in (args.metadata, args.job))
    assert metadata["id"] == 15716342504 and metadata["size_in_bytes"] == 32931763
    assert metadata["digest"] == "sha256:" + ARCHIVE_SHA and metadata["expired"] is False
    assert metadata["workflow_run"]["id"] == job["run_id"] == 47066389080
    assert metadata["workflow_run"]["head_sha"] == job["head_sha"] == SOURCE
    assert job["id"] == 144193471474 and job["run_attempt"] == 1
    assert job["status"] == "completed" and job["conclusion"] == "success"
    replay_step = next(row for row in job["steps"] if row["name"] ==
                       "Replay complete publication consumer contract against the actual archive")
    assert replay_step["status"] == "completed" and replay_step["conclusion"] == "success"
    candidate = json.loads(args.candidate.read_text())
    assert digest(args.candidate) == "6c9db494da3a324e1d529754f2cc8a3092d0b975804984954d61b5461f9f6b72"
    assert (candidate["source_commit"], candidate["source_tree"], candidate["native_sha256"],
            candidate["platform"]) == (SOURCE, TREE, NATIVE, "windows")
    frozen_hashes = {}

    def frozen(name):
        raw = subprocess.check_output(["git", "show", SOURCE + ":" + name], cwd=args.repository)
        assert (args.repository / name).read_bytes() == raw
        frozen_hashes[name] = sha(raw)
        return raw

    def load(name, relative):
        frozen(relative)
        spec = importlib.util.spec_from_file_location(name, args.repository / relative)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    frozen("tools/ci/run_material_audition_qualification.py")
    botanical = load("independent_science_extended", "tools/megaflora002/qualification.py")
    legacy = load("independent_science_legacy", "tools/material_convergence/legacy_app.py")
    mature = load("independent_science_mature", "tools/megaflora_performance/app.py")
    frozen(mature.FIXTURE)
    modules = [("botanical", botanical, botanical, 7200, 7800, "botanical_execution_sha256"),
               ("legacy-botanical", legacy, legacy.botanical, 1800, 3000, "legacy_execution_sha256"),
               ("mature-application", mature, mature, 3600, 4500, "mature_application_sha256")]
    with zipfile.ZipFile(args.archive) as archive:
        assert len(archive.namelist()) == len(set(archive.namelist()))
        members = {}
        for item in archive.infolist():
            if item.is_dir():
                continue
            path = Path(item.filename)
            assert not path.is_absolute() and ".." not in path.parts
            with archive.open(item) as stream:
                members[item.filename] = {"bytes": item.file_size,
                    "sha256": hashlib.file_digest(stream, "sha256").hexdigest()}
        assert len(members) == 344 and sum(row["bytes"] for row in members.values()) == 48745627
        original = json.loads(archive.read(PREFIX + "independent-execution.json"))
        assert original["status"] == "passed" and original["source_commit"] == SOURCE
        assert original["native_sha256"] == NATIVE and original["physical_owner_acceptance"] is False
        assert original["archive_sha256"] == ENGINEERING_SHA and original["archive_bytes"] == 2196721808
        assert original["package_manifest_sha256"] == MANIFEST_SHA
        assert original["fresh_extraction_path_contains_spaces"] is True
        assert original["unrelated_working_directory"] is True
        executions = {}
        for family, verifier, identities, timeout, parent_timeout, joined_sha in modules:
            prefix = PREFIX + family + "/"
            selected = {name: row for name, row in members.items() if name.startswith(prefix)}
            assert selected
            with tempfile.TemporaryDirectory(prefix="independent-science-read-") as temporary:
                directory = Path(temporary)
                assert shutil.disk_usage(directory).free >= sum(row["bytes"] for row in selected.values()) + 67108864
                for name in selected:
                    path = directory / name[len(prefix):]
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(archive.read(name))
                if family == "mature-application":
                    report = verifier.verify_execution(args.repository, directory, candidate, ENGINE)
                else:
                    report = verifier.verify_execution(directory, candidate, ENGINE)
            assert original[joined_sha] == members[prefix + "execution.json"]["sha256"]
            for key, name in identities.SCRIPT_INPUTS.items():
                assert report["completion"]["source_identity"][key] == sha(frozen(name)) == candidate["execution_inputs"][name]
            for index, label, bound in ((0, "import", 900), (1, "app", timeout)):
                process = report["cases"][index]
                assert process["status"] == "passed" and process["exit_code"] == 0
                assert process["timeout_seconds"] == bound and math.isfinite(process["elapsed_seconds"])
                assert 0 <= process["elapsed_seconds"] < bound
                assert process["log_sha256"] == members[prefix + label + ".log"]["sha256"]
            parent = original["processes"][family.replace("-", "_")]
            assert parent == json.loads(archive.read(PREFIX + family + ".receipt.json"))
            assert parent["status"] == "passed" and parent["exit_code"] == 0
            assert parent["timeout_seconds"] == parent_timeout and 0 <= parent["elapsed_seconds"] < parent_timeout
            assert parent["log_sha256"] == members[PREFIX + family + ".log"]["sha256"]
            executions[family] = report
        # Final report is written only after all original validators and joins pass.
        result = summarize(args, archive, members, original, executions, frozen_hashes, mature, candidate)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "members": len(members), "landscapes": 23,
                      "frames": [20, 26, 5], "graphical_reoccupied_sites": result["mature_cut"]["reoccupied_sites"]}))


def summarize(args, archive, members, original, executions, frozen_hashes, mature, candidate):
    populations = {}
    for family, count in (("botanical", 13), ("legacy-botanical", 10)):
        value = executions[family]["completion"]
        assert len(value["landscapes"]) == len(value["frames"]) == len(value["comparison_frames"]) == count
        all_frames = value["frames"] + value["comparison_frames"]
        expected_frames = {row["scene"] + suffix for row in value["landscapes"] for suffix in ("", "-before")}
        assert len(expected_frames) == 2 * count and {row["name"] for row in all_frames} == expected_frames
        direct = value["direct_native_smoke"]
        assert direct["ticks"] == 96 and direct["water_before"] == direct["water_after"]
        assert all(direct["before"][i] == 1 and direct["after"][i] > 1 for i in range(167, 198))
        reopen = next(row for row in value["authored_transitions"] if row["scene"] == "megaflora-authored-reopen")
        assert reopen["native_tick"] == 0 and reopen["request_applied"] is True
        populations[family] = {"execution_sha256": members[PREFIX + family + "/execution.json"]["sha256"],
            "landscapes": [{"scene": row["scene"], "extent": row["extent"], "first_tick": row["first_tick"],
                "last_tick": row["last_tick"], "flora_before": row["counts_before"]["megaflora_cells"],
                "flora_after": row["counts_after"]["megaflora_cells"]} for row in value["landscapes"]],
            "original_play_windows": value["workbench_frame_observations"], "authored_reopen": reopen,
            "direct_native_smoke": direct, "frames": all_frames, "new_application_processes": 0}
    value = executions["mature-application"]["completion"]
    result = value["performance"]
    first, erased, recovered = (result[key] for key in
                               ("cut_before_materials", "cut_erased_materials", "cut_recovered_materials"))
    flora = lambda material: 167 <= material <= 197
    assert len(first) == len(erased) == len(recovered) == 4608
    assert all(b == (0 if flora(a) else a) for a, b in zip(first, erased))
    cut_sites = sum(map(flora, first))
    reoccupied = sum(flora(a) and flora(b) for a, b in zip(first, recovered))
    assert cut_sites == result["cut_cells"] == 2670 and reoccupied == result["regrown_cut_cells"] == 2005
    reopen = next(row for row in value["authored_transitions"] if row["scene"] == "performance-authored-reopen")
    assert reopen["native_tick"] == 0 and result["reopened_census"]["megaflora_cells"] == 62
    assert result["reopened_census"]["counts"][2] == result["seed_census"]["counts"][2] + 13
    phases = {name: [row for row in value["samples"] if row["phase"] == name]
              for name in ("mature-before-cut", "damage-response", "mature-after-cut")}
    phase_summary = {name: {"rows": len(rows), "first_tick": rows[0]["tick"], "last_tick": rows[-1]["tick"],
                           "idle_rows": sum(mature.idle(row) for row in rows)} for name, rows in phases.items()}
    assert result["cut_tick"] == 33037 and len(phases["damage-response"]) == 723
    assert all(mature.idle(row) for row in phases["damage-response"][-32:])
    assert tuple(row["name"] for row in value["frames"]) == mature.FRAME_ORDER
    # Compare source, runtime, fixture and observation contract with the separate
    # final-source desktop producer; actual tick/response outcomes need not agree.
    assert digest(args.desktop_archive) == "51188a2b086bb7454d6991c05cea1e163c2ba1ee99bfd461c4a8a54f885153c9"
    with zipfile.ZipFile(args.desktop_archive) as desktop:
        desktop_raw = desktop.read("windows-performance-app/execution.json")
        desktop_report = json.loads(desktop_raw)
    for key in ("source_commit", "source_tree", "native_sha256", "platform", "godot_sha256"):
        assert desktop_report[key] == executions["mature-application"][key]
    desktop_value = desktop_report["completion"]
    for key in mature.SCRIPT_INPUTS:
        assert desktop_value["source_identity"][key] == value["source_identity"][key]
    assert desktop_value["performance"]["recipe"] == result["recipe"]
    assert tuple(row["name"] for row in desktop_value["frames"]) == mature.FRAME_ORDER
    publication = json.loads(archive.read("evidence/publication-consumer-review.json"))
    assert publication["status"] == "passed" and publication["source_commit"] == SOURCE
    assert publication["source_tree"] == TREE and publication["native_sha256"] == NATIVE
    assert publication["archive_sha256"] == ENGINEERING_SHA and publication["archive_bytes"] == 2196721808
    assert publication["package_manifest_sha256"] == MANIFEST_SHA
    assert publication["independent_execution_sha256"] == members[PREFIX + "independent-execution.json"]["sha256"]
    assert publication["complete_verify_independent_executed"] is True
    assert publication["runtime_publication_performed"] is False and publication["physical_owner_acceptance"] is False
    return {"schema": "cybersand.material-closure.independent-windows-science-peer-review.v1", "status": "passed",
        "source_commit": SOURCE, "source_tree": TREE, "native_sha256": NATIVE, "engine_sha256": ENGINE,
        "artifact_id": 15716342504, "job_id": 144193471474, "run_id": 47066389080, "run_attempt": 1,
        "archive_sha256": ARCHIVE_SHA, "archive_bytes": args.archive.stat().st_size,
        "metadata_sha256": digest(args.metadata), "job_sha256": digest(args.job),
        "reader_sha256": digest(Path(__file__)), "candidate_sha256": digest(args.candidate),
        "frozen_inputs": frozen_hashes, "original_regular_members_reread": len(members),
        "original_regular_bytes_reread": sum(row["bytes"] for row in members.values()),
        "original_member_inventory": members, "populations": populations,
        "mature_cut": {"execution_sha256": members[PREFIX + "mature-application/execution.json"]["sha256"],
            "cut_tick": result["cut_tick"], "cut_plane_coordinates": len(first), "erased_flora_sites": cut_sites,
            "reoccupied_sites": reoccupied, "mature_flora": result["mature_census"]["megaflora_cells"],
            "recovered_flora": result["recovered_census"]["megaflora_cells"],
            "response_steps": result["response_steps"], "response_final_idle_steps": result["response_rest_steps"],
            "phases": phase_summary, "growth_window": value["play_windows"],
            "recipe_sha256": result["recipe"]["original_recipe_sha256"], "frames": value["frames"],
            "authored_reopen": reopen, "reopened_flora": result["reopened_census"]["megaflora_cells"],
            "reopened_recorded_sand_cells": 13, "persistence_scope": result["persistence_scope"],
            "interpretation": "Positive graphical occupancy of previously erased sites in this actual package fixture. This is not organism lineage, a reconciled birth/resource ledger or whole-forest regeneration. The separate native 32768-cut positional endpoint also equals 2005, but is a different specimen timeline and is not same-tick parity."},
        "desktop_reference": {"artifact_id": 15709856133, "archive_sha256": digest(args.desktop_archive),
            "mature_execution_sha256": sha(desktop_raw), "same_source_runtime_script_recipe_and_frame_population": True,
            "same_tick_state_parity_claimed": False},
        "hosted_complete_publication_consumer_receipt": publication,
        "engineering_archive_locally_reread_by_this_peer": False,
        "native_comparison_independently_reduced_by_this_peer": False,
        "new_application_processes": 0, "new_native_processes": 0, "physical_owner_acceptance": False,
        "runtime_publication_performed": False, "original_8192_requirement_waived": False,
        "scope": "All 344 original consumer artifact members reread; unchanged final validators execute against the actual ten-scene, thirteen-scene and mature-cut subtrees. Exact 20, 26 and 5 frame registries and natural process/log/source joins pass. Full engineering archive replay is the separately identified hosted receipt, not a new local 2.2 GB archive read."}


if __name__ == "__main__":
    main()
