#!/usr/bin/env python3
"""Strict independent source/PNG joins for unchanged original Mature results."""
from __future__ import annotations

from pathlib import Path, PureWindowsPath
from PIL import Image

from qualification_production_custody import require, sha

PREFIX = "MEGAFLORA_PERFORMANCE_APP_RESULT "
NAMES = ["performance-settled", "performance-cut", "performance-recovered",
         "performance-live-edit", "performance-reopened"]
SCRIPT_NAMES = "simulation_worker shared_workbench art_batch_executor art_batch_panel workbench_paint_editor_controller workbench_paint_editor_executor workbench_paint_editor_history workbench_setup megaflora_starts megaflora_help material_renaissance_help workbench_material_audition_scenes material_appearance_lut megaflora002_starts megaflora002_woody_starts megaflora002_colony_starts megaflora002_fungal_starts".split()
IDENTITY_FILES = {name+".gd": "godot/scripts/"+name+".gd" for name in SCRIPT_NAMES}
IDENTITY_FILES.update({"test_sha256":"godot/tests/test_art_undo.gd",
    "megaflora_app_sha256":"godot/tests/test_megaflora_app.gd",
    "megaflora002_app_sha256":"godot/tests/test_megaflora002_app.gd",
    "performance_app_sha256":"godot/tests/test_megaflora_performance_app.gd",
    "performance_fixture_sha256":"godot/tests/fixtures/megaflora_performance_rest_cut.json"})


def positive(value, zero=False):
    return type(value) is int and value >= (0 if zero else 1)


def terminal(raw, strict_json):
    rows = [strict_json(line[len(PREFIX):]) for line in raw.splitlines() if line.startswith(PREFIX)]
    require(len(rows) == 1, "Original complete graphical terminal missing or duplicated")
    result = rows[0]
    require(result["ok"] is True and result["native_backend"] is True and result["failures"] == []
        and result["performance"]["natural_shutdown"] is True and positive(result["checks"]),
        "Original graphical result did not pass naturally")
    return result


def source_identity(result, observed_inputs, source, native):
    expected = {key:observed_inputs[path] for key,path in IDENTITY_FILES.items()}
    expected.update(source_sha=source,native_sha256=native,expected_native_sha256=native,
        os="Windows",display="Windows",godot="4.7-stable (official)",selected_scenes="")
    require(result["source_identity"] == expected, "Original terminal source/runtime/engine identity differs")
    return expected


def captures(result, directory):
    frames = result["frames"]
    require(type(frames) is list and len(frames) == 5 and [f["name"] for f in frames] == NAMES,
        "Original five-capture phase population differs")
    require({p.name for p in directory.glob("*.png")} == {name+".png" for name in NAMES},
        "Actual PNG population differs from original captures")
    previous = None; answer = []
    for frame,name in zip(frames,NAMES):
        require(set(frame) == {"file","height","name","publication_witness","sha256","width"}
            and frame["file"] == name+".png" and PureWindowsPath(frame["file"]).name == frame["file"]
            and positive(frame["width"]) and positive(frame["height"])
            and (frame["width"],frame["height"]) == (1600,900), "Capture path/shape differs")
        path = directory/frame["file"]
        require(sha(path) == frame["sha256"], "Capture PNG bytes differ from original frame SHA256")
        with Image.open(path) as picture:
            require(picture.format == "PNG" and picture.size == (frame["width"],frame["height"]),
                "Capture encoded format/dimensions differ")
            mode = picture.mode; picture.verify()
        witness = frame["publication_witness"]
        require(set(witness) == {"native_revision","native_tick","render_serial","uploaded_revision",
            "uploaded_world_generation","world_generation"}
            and all(positive(v,zero=(k=="native_tick")) for k,v in witness.items())
            and witness["native_revision"] == witness["uploaded_revision"]
            and witness["world_generation"] == witness["uploaded_world_generation"],
            "Capture publication/image revision or generation does not join")
        if previous:
            require(witness["render_serial"] > previous["render_serial"]
                and witness["native_revision"] >= previous["native_revision"]
                and witness["world_generation"] >= previous["world_generation"],
                "Capture publication order regressed")
            if witness["world_generation"] == previous["world_generation"]:
                require(witness["native_tick"] >= previous["native_tick"], "Capture tick regressed inside generation")
        previous = witness
        answer.append({**frame,"bytes":path.stat().st_size,"encoded_mode":mode})
    require(frames[0]["publication_witness"]["world_generation"] == frames[3]["publication_witness"]["world_generation"]
        and frames[4]["publication_witness"]["world_generation"] > frames[3]["publication_witness"]["world_generation"],
        "Original reopening did not establish a new capture generation")
    return answer


def read(raw, directory, observed_inputs, source, native, strict_json):
    result = terminal(raw,strict_json)
    stored = directory/"megaflora-performance-app.json"
    require(strict_json(stored.read_text(encoding="utf-8")) == result,
        "Saved original JSON differs from actual complete log terminal")
    identity = source_identity(result,observed_inputs,source,native)
    frames = captures(result,directory)
    performance = result["performance"]
    counts = {key:performance[key] for key in ("response_steps","response_rest_steps","cut_tick","live_edit_tick","generation")}
    require(all(positive(value,zero=True) for value in counts.values()), "Original physical-work counters invalid")
    return {"checks":result["checks"],"failures":result["failures"],"source_identity":identity,
        "saved_result_sha256":sha(stored),"captures":frames,"physical_work_counters":counts,
        "sample_count":len(result["samples"]),"progress_observation_count":len(result["progress_observations"]),
        "play_windows":result["play_windows"],"authored_transitions":result["authored_transitions"],
        "equal_physical_work_claim":False,"gpu_or_owner_visual_acceptance_claim":False,
        "scope":"Original saved PNG bytes and publication witnesses; no equal-work or GPU-presentation inference"}
