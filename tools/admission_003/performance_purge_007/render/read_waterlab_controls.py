#!/usr/bin/env python3
"""Read only the additive public Water Feel Apply/reset control observations.

This is a functional reader, not an original admission gate or GPU ranking.
Complete draw/upload populations remain in gameplay.json without thinning.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import re

SOURCE = "cb372da107f94e37d151ad29543889fec035fc38"
TREE = "9d606375f66f302450c3b725839c341a6dc55152"
ENGINE_SOURCE = "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
HASH = re.compile(r"^[0-9a-f]{64}$")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))


def same_world(actual, policy, policy_hash, recipe_hash, mode):
    require(actual.get("water_active") is True, "Original Water Feel World is not active")
    require(actual.get("policy") == policy and actual.get("policy_hash") == policy_hash,
            "Actual complete Water Feel policy differs")
    require(actual.get("recipe_hash") == recipe_hash and actual.get("mode") == mode,
            "Actual recipe or presentation mode differs")
    require(actual.get("logical_view") == [480, 270] and actual.get("world_extent") == [1024, 1024],
            "Original Water Feel extent/view differs")
    require(actual.get("camera") == [0, 0] and actual.get("camera_follow") is False,
            "Original fast-dump camera differs")
    require(actual.get("pending_apply") is False and actual.get("panel_visible") is False,
            "Original panel or native reset is still pending")


def read_case(folder, manifest, helper_sha, fixture, rgba, expected_environment, seconds, *,
              expected_source=SOURCE, expected_tree=TREE):
    folder = Path(folder)
    data = read_json(folder / "gameplay.json")
    require(data.get("schema") == "cybersand.performance-purge007.gameplay.v1", "Wrong raw schema")
    require(data.get("ok") is True and data.get("failures") == [] and not data.get("unsupported"),
            "Actual application did not complete the requested fixture")
    require(manifest["source_commit"] == expected_source and manifest["source_tree"] == expected_tree,
            "Wrong package source")
    require(data.get("source") == expected_source and data.get("fixture") == fixture,
            "Actual source/fixture differs")
    require(data.get("arm") == "selected-007" and
            data.get("profile") == ("waterlab-rgba" if rgba else "waterlab-paired"),
            "Actual supplement arm/profile differs")
    require(data.get("engine") == "4.7-stable (official)" and
            data.get("engine_details", {}).get("hash") == ENGINE_SOURCE, "Wrong actual engine")
    require(data.get("engine_file_sha256") ==
            manifest["engine"]["Godot_v4.7-stable_win64.exe"]["sha256"], "Engine executable differs")
    require(data.get("main_sha256") == manifest["files_sha256"]["godot/scripts/main.gd"] and
            data.get("native_sha256") == manifest["runtime"]["native"]["sha256"],
            "Main/native package identity differs")
    require(data.get("observer_sha256") == helper_sha, "External helper identity differs")
    require(data.get("os") == "Windows" and data.get("display") != "headless" and bool(data.get("adapter")),
            "No actual Windows graphical renderer")
    require(data.get("driver") == "opengl3_angle" and data.get("rendering_method") == "gl_compatibility",
            "Actual ANGLE/Compatibility path differs")
    require(data.get("window_size") == [1920, 1080] and data.get("physics_hz") == 60 and
            data.get("rectangle_cap") == 32768 and data.get("max_fps") == 0,
            "Output size/cadence/capacity/frame cap changed")
    require(data.get("workers") == 1 and data.get("effective_workers") == 1,
            "Requested/effective worker count differs")
    require(data.get("physical_acceptance") is False and data.get("requested_seconds") == seconds,
            "Scope or requested window differs")
    require(data.get("view_request") == "source-default" and data.get("warmup_frames", 0) >= 60 and
            data.get("warmup_simulation_reset_before_timing") is True,
            "Original source view or excluded warmup/reset is missing")
    for name, value in expected_environment.items():
        require(data.get("waterlab_supplement", {}).get("selected_environment", {}).get(name) == value,
                "Effective environment differs: " + name)

    supplement = data.get("waterlab_supplement", {})
    require(supplement.get("schema") == "cybersand007.water-feel-coverage.v1" and
            supplement.get("installed") is True and supplement.get("requested_fixture") == fixture,
            "Water Feel installation receipt missing")
    require(supplement.get("helper_sha256") == helper_sha and
            supplement.get("base_observer_sha256") ==
            manifest["files_sha256"]["godot/mission007/gameplay_probe.gd"],
            "External/base observer provenance differs")
    for field, name in (("profiles_source_sha256", "water_experiment_profiles.gd"),
                        ("scenario_source_sha256", "water_feel_scenarios.gd"),
                        ("panel_source_sha256", "water_experiment_panel.gd")):
        require(supplement.get(field) == manifest["files_sha256"]["godot/scripts/" + name],
                "Original control source differs: " + field)

    mode = 2 if fixture == "waterlab-oriented" else 1
    recipe = data.get("recipe", {})
    policy = recipe.get("policy", {})
    policy_hash, recipe_hash = recipe.get("policy_hash"), recipe.get("recipe_hash")
    require(recipe.get("kind") == "original_water_feel_lab" and recipe.get("scenario") == "fast-dump" and
            recipe.get("seed") == 441 and data.get("effective_recipe") == recipe,
            "Measured recipe is not the original fast-dump Water Feel constructor")
    require(policy.get("scenario_id") == "fast-dump" and policy.get("seed") == 441 and
            policy.get("mass_bits") == 5 and policy.get("coherence_ticks") == 7 and
            policy.get("interface_mode") == ("oriented" if mode == 2 else "coverage"),
            "Applied original Water Feel policy differs")
    require(isinstance(policy_hash, str) and HASH.fullmatch(policy_hash) and
            isinstance(recipe_hash, str) and HASH.fullmatch(recipe_hash), "Missing policy/recipe hashes")
    require(supplement.get("expected_mode") == mode and
            supplement.get("expected_policy_hash") == policy_hash and
            supplement.get("expected_recipe_hash") == recipe_hash, "Expected identities differ")
    options = data.get("effective_water_options", {})
    require(options.get("constructor_scope") == "original_water_feel_lab" and
            options.get("policy") == policy and options.get("policy_hash") == policy_hash and
            options.get("ordinary_workbench_bootstrap_replaced") is True,
            "Top-level effective options still describe the bootstrap")
    require(bool(data.get("bootstrap_workbench_water_options")) and
            bool(data.get("bootstrap_effective_recipe")), "Bootstrap identity was lost")

    installations = supplement.get("installations", [])
    require(len(installations) == 2, "Expected exactly public Apply and post-warmup reset")
    for row, phase in zip(installations, ("initial_apply", "warmup_reset")):
        require(row.get("phase") == phase and row.get("status") == "acknowledged",
                "Public Apply/reset did not acknowledge")
        actual = row.get("actual", {})
        same_world(actual, policy, policy_hash, recipe_hash, mode)
        generation = actual.get("generation", -1)
        require(generation > row.get("previous_generation", generation), "Native generation did not advance")
        require(actual.get("tick") == 0 and actual.get("snapshot_tick") == 0,
                "Acknowledgement was not native/snapshot tick zero")
        require(actual.get("host_paused") is True and actual.get("paused") is True and
                actual.get("snapshot_paused") is True, "Pause authority differs")
        require(actual.get("snapshot_generation") == generation and actual.get("uploaded_generation") == generation and
                actual.get("uploaded_revision") == actual.get("revision") and
                actual.get("uploaded_serial", -1) > row.get("previous_uploaded_serial", -1),
                "Completed-image authority did not acknowledge the new World")
        require(actual.get("bench_busy") is False and actual.get("bench_applied_empty") is False and
                actual.get("pending_microscenario_apply") == {} and actual.get("pending_water_apply") == {},
                "Workbench/reset lifecycle is not quiescent")
        native = actual.get("native_paint_state", {})
        require(native.get("busy") is False and native.get("receipt_ready") is False and
                native.get("legacy_busy") is False, "Original installation predicates differ")
    require(installations[1]["previous_generation"] == installations[0]["actual"]["generation"],
            "Unexpected native replacement between the two controlled installations")

    first, final = data["initial"], data["final"]
    generation = installations[1]["actual"]["generation"]
    require(first["generation"] == final["generation"] == generation and first["tick"] == 0 and
            final["tick"] > 0 and not first["worker_failed"] and not final["worker_failed"],
            "Active native work did not stay in the reset World")
    for label in ("waterlab_before", "waterlab_after"):
        actual = data.get(label, {})
        same_world(actual, policy, policy_hash, recipe_hash, mode)
        require(actual.get("generation") == generation and actual.get("snapshot_generation") == generation and
                actual.get("uploaded_generation") == generation, "Timed Water Feel generation differs")
    cache_observations = {}
    for label in ("presentation_before", "presentation_after"):
        context = data.get(label, {})
        require(context.get("water_presentation_mode") == mode and context.get("logical_view") == [480, 270] and
                context.get("camera_origin") == [0, 0] and context.get("_palette_cache_requested") is True,
                "Actual presentation context differs")
        cache = context.get("palette_cache", {})
        require(cache.get("rgba_payload_requested") is rgba, "Actual cache request differs")
        if rgba:
            require(cache.get("active") is True and cache.get("rgba_payload_active") is True and
                    cache.get("rgba_writer_source_bound") is True,
                    "Requested RGBA path was refused or its source proof is absent")
        else:
            require(cache.get("rgba_payload_active") is False, "Paired control used compact RGBA")
        cache_observations[label] = cache

    frames = data.get("frames", [])
    require(len(frames) >= 2, "Incomplete natural frame population")
    for index, row in enumerate(frames):
        interval = row.get("interval_usec")
        require(type(interval) is int and interval > 0, "Invalid frame interval")
        require(row.get("uploaded_generation") == generation, "Frame contains another World")
        if index:
            previous = frames[index - 1]
            require(row["timestamp_usec"] - previous["timestamp_usec"] == interval and
                    row["drawn_frame"] - previous["drawn_frame"] == 1 and
                    row["native_tick"] >= previous["native_tick"], "Frame population is not complete/ordered")
    elapsed_usec = sum(row["interval_usec"] for row in frames)
    require(elapsed_usec >= seconds * 800000, "Timed population ended prematurely")
    uploads = data.get("timed_upload_calls", [])
    for row in uploads:
        require(row["end_usec"] - row["start_usec"] == row["elapsed_usec"] and
                row["elapsed_usec"] >= 0 and row.get("accepted") is True, "Invalid/refused publication")
    for label in ("before", "after"):
        image = data.get(label, {})
        require(image.get("file") == label + ".png" and image.get("size") == [1920, 1080] and
                sha(folder / image["file"]) == image.get("sha256"), "Actual framebuffer artifact differs")
    return {"status": "PASS", "fixture": fixture, "rgba": rgba, "source": expected_source,
            "policy": policy, "policy_hash": policy_hash, "recipe_hash": recipe_hash,
            "generation": generation, "frames": len(frames), "native_ticks": final["tick"],
            "raw_frame_population_usec": elapsed_usec, "upload_calls": len(uploads),
            "adapter": data["adapter"], "driver": data["driver"], "cache": cache_observations,
            "raw_sha256": sha(folder / "gameplay.json"),
            "scope": "Functional original public Apply/reset plus real presentation-path control; no FPS ranking, physical GPU acceptance or original qualification replacement",
            "physical_acceptance": False, "original_gate_acceptance": False}


def compare_cases(rows):
    require(len(rows) == 4 and all(row.get("status") == "PASS" for row in rows), "Four functional cells did not pass")
    for fixture in ("waterlab-coverage", "waterlab-oriented"):
        pair = [row for row in rows if row["fixture"] == fixture]
        require(len(pair) == 2 and {row["rgba"] for row in pair} == {False, True}, "Missing paired/RGBA control")
        require(pair[0]["policy"] == pair[1]["policy"] and
                pair[0]["policy_hash"] == pair[1]["policy_hash"] and
                pair[0]["recipe_hash"] == pair[1]["recipe_hash"], "Within-mode physical inputs differ")
    return {"status": "PASS", "matched": "Same original resolved policy/recipe within each paired/RGBA mode",
            "scope": "Initial policy/recipe equality and positive native work; no final physical-state or trajectory equality claim"}
