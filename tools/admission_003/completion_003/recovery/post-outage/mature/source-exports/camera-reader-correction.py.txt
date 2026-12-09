#!/usr/bin/env python3
"""Correctness only for explicit emission-target reuse; no performance admission."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import struct
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
SHARED = HERE.parents[1] / "completion_002/qualification"
sys.path[:0] = [str(SHARED), str(ROOT / "tools/ci")]
import run_candidate_controls as candidate
from isolated_cli import fresh_environment, PROFILE_KEYS

runner, windows = candidate.runner, candidate.windows
EMISSION = "35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d"
COMPOSITE = "3bf74ea8efbfa90469da2885f8953f3c33d4293e33ad1b8a1ac41b844821a208"
ENGINE = "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
ROWS = ["static_nonzero","second_texture_consumer","consumer_detached","wrapped_texture_callback","wrapped_callback_detached","time_only","owned_current_publication","previous_only_127","previous_restored","live_hdr_owned_program","projection_zero","projection_one","camera_and_radius","program_in_place","wrong_size_program","program_recreated","animated_flair","animated_zero_colour","animated_127","static_restored","foreign_texture_callback","callback_disconnected","foreign_frame_callback","frame_callback_disconnected","resized","resize_restored","cull_hidden","cull_restored","source_layer_hidden","source_layer_restored","geometry_changed","geometry_restored","foreign_shader","shader_restored","inactive_nonfinite_program","invalid_curve_program","program_restored","disabled","disabled_publication","reenabled","certificate_retired","target_recreated"]
REFUSED = frozenset(["second_texture_consumer","wrapped_texture_callback","previous_only_127","program_in_place","wrong_size_program","animated_flair","animated_zero_colour","animated_127","foreign_texture_callback","foreign_frame_callback","geometry_changed","foreign_shader","inactive_nonfinite_program","invalid_curve_program","disabled","disabled_publication","certificate_retired"])
DISABLED = frozenset(("disabled", "disabled_publication"))
VISIBLE = frozenset(("owned_current_publication", "live_hdr_owned_program", "camera_and_radius", "program_in_place"))
INPUTS = (
    "godot/scripts/emission_presentation_reuse.gd", "godot/scripts/main.gd",
    "godot/shaders/material_emission.gdshader", "godot/shaders/glow_composite.gdshader",
    "godot/scripts/palette_material_domain_certificate.gd", "godot/scripts/vapour_source_certificate.gd",
    "godot/scripts/palette_presentation_cache.gd",
    "godot/tests/probe_emission_target_reuse.gd", "godot/tests/probe_emission_target_main.gd",
    "godot/tests/probe_paused_step_lifetime.gd", "godot/tests/probe_emission_target_step.gd",
    "godot/tests/test_workbench_step_material_completion.gd", "godot/tests/play_life010_live_delivery_worker.gd",
    "godot/tests/hdr_framebuffer_readback.gd", "godot/tests/test_cumulative_mechanical_workbench.gd",
    "godot/tests/test_megaflora_performance_app.gd",
    "godot/tests/fixtures/megaflora_performance_rest_cut.json",
    "tools/admission_003/completion_003/presentation/run_emission_target_controls.py",
    "tools/admission_003/completion_003/presentation/test_emission_target_controls.py",
    ".github/workflows/admission-003-emission-target-controls.yml",
)
HEX = re.compile(r"[0-9a-f]{64}\Z")


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def strict_json(raw):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, "Duplicate JSON key")
            result[key] = value
        return result
    return json.loads(raw, object_pairs_hook=pairs,
        parse_constant=lambda _: (_ for _ in ()).throw(ValueError("Nonfinite JSON")))


def log_records(path, prefix):
    raw = Path(path).read_bytes()
    require(len(raw) <= 32 * 1024 * 1024, "Correctness log exceeds bounded capacity")
    text = raw.decode("utf-8-sig", errors="strict")
    return [strict_json(line[len(prefix):]) for line in text.splitlines() if line.startswith(prefix)]


def single(path, prefix):
    rows = log_records(path, prefix)
    require(len(rows) == 1 and isinstance(rows[0], dict), "Unique original observation missing: " + prefix)
    return rows[0]


def transport(path, prefix):
    value = single(path, prefix)
    require(candidate.presentation.hdr_readback_control_complete(
        "FOUNDATION_HDR_READBACK_CONTROL " + json.dumps(value, allow_nan=False)),
        "Original exact HDR transport control failed")
    return value


def source_identity(expected):
    observed = candidate.source_identity(expected)
    require(not windows.git(ROOT, "diff", "HEAD", "--", *INPUTS).strip(), "Correctness support is dirty")
    require(all(windows.git(ROOT, "ls-files", "--", path).decode().strip() == path for path in INPUTS),
            "Correctness inputs must be committed")
    observed["observer_inputs"] = {path: runner.sha256(ROOT / path) for path in INPUTS}
    require(observed["observer_inputs"]["godot/shaders/material_emission.gdshader"] == EMISSION
            and observed["observer_inputs"]["godot/shaders/glow_composite.gdshader"] == COMPOSITE,
            "Literal original emission/composite changed")
    return observed


def frame(root, row, expected_name, expected_size=None):
    require(isinstance(row, dict) and row.get("file") == expected_name
            and Path(expected_name).name == expected_name and ":" not in expected_name,
            "Raw frame identity/path differs")
    size = row.get("size")
    require(isinstance(size, list) and len(size) == 2 and
            all(type(v) is int and 0 < v <= 4096 for v in size), "Raw frame dimensions differ")
    require(expected_size is None or size == expected_size, "Original fixture frame geometry differs")
    expected_bytes = size[0] * size[1] * 16
    require(expected_bytes <= 16 * 1024 * 1024 and row.get("format") == 11
            and type(row.get("bytes")) is int and row["bytes"] == expected_bytes,
            "Raw HDR format/size differs")
    path = Path(root) / expected_name
    require(path.is_file() and not path.is_symlink() and path.stat().st_size == expected_bytes,
            "Raw HDR file is absent or has wrong byte size")
    raw = path.read_bytes()
    digest = sha(raw)
    require(HEX.fullmatch(row.get("sha256", "")) and digest == row["sha256"], "Raw HDR digest differs")
    values = [v[0] for v in struct.iter_unpack("<f", raw)]
    finite = all(math.isfinite(v) for v in values)
    positive = any(v > 0 for v in values)
    hdr = any(v > 1 for v in values)
    require(finite and row.get("finite") is True and row.get("positive") is positive,
            "Raw HDR finiteness/nonzero claims differ")
    if "hdr" in row:
        require(row["hdr"] is hdr, "Raw unclamped-HDR claim differs")
    return {"sha256": digest, "bytes": len(raw), "finite": finite, "positive": positive, "hdr": hdr}


def read_component(log, root, inputs):
    control = transport(log, "EMISSION_TARGET_REUSE_HDR_CONTROL ")
    footer = single(log, "EMISSION_TARGET_REUSE ")
    rows = log_records(log, "EMISSION_TARGET_REUSE_ROW ")
    require(footer.get("schema") == "cybersand.emission-target-reuse.correctness.v1"
            and footer.get("failures") == 0 and type(footer.get("checks")) is int and footer["checks"] > 0
            and footer.get("rows") == len(ROWS) * 2 and footer.get("row_names") == ROWS
            and footer.get("shader_sha256") == EMISSION and footer.get("engine", {}).get("hash") == ENGINE
            and footer.get("helper_sha256") == inputs["godot/scripts/emission_presentation_reuse.gd"]
            and footer.get("fixture_sha256") == inputs["godot/tests/probe_emission_target_reuse.gd"]
            and footer.get("readback_helper_sha256") == inputs["godot/tests/hdr_framebuffer_readback.gd"],
            "Additive source/engine/population differs")
    require(footer.get("driver") == "opengl3_angle" and isinstance(footer.get("renderer"), str)
            and bool(footer["renderer"]) and footer.get("synchronous_renderer") is True
            and footer.get("natural_shutdown") is True and footer.get("original_mature_qualification") is False
            and footer.get("performance_qualification") is False, "Actual returned-renderer scope differs")
    require([(r.get("image_format"), r.get("name")) for r in rows] ==
            [(fmt, name) for fmt in (2, 3) for name in ROWS], "Fixed R8/RG8 row sequence differs")
    files, observed = set(), {}
    for row in rows:
        fmt, name = row["image_format"], row["name"]
        admitted, enabled = name not in REFUSED, name not in DISABLED
        require(row.get("expected_reuse") is admitted and row.get("observed_returned_reuse") is admitted
                and row.get("enabled") is enabled and row.get("shader_sha256") == EMISSION,
                "Returned reuse/refusal/control differs: " + name)
        require(type(row.get("publication_count")) is int and row["publication_count"] >= 2
                and all(type(row.get(k)) is int and row[k] > 0 for k in ("current_rid", "previous_rid", "target_rid"))
                and row["current_rid"] != row["previous_rid"]
                and all(HEX.fullmatch(row.get(k, "")) for k in
                        ("current_plane_sha256", "previous_plane_sha256", "program_plane_sha256")),
                "Actual immutable source/history/target identity missing")
        status = row.get("status", {})
        require(status.get("active") is admitted and status.get("pending_draw") is False
                and status.get("default_enabled") is False, "Unreturned/default-on target was accepted")
        geometry = [36, 18] if name == "resized" else [32, 16]
        row_frames = {}
        for stage in ("first", "steady"):
            result = row.get(stage, {})
            require(result.get("exact") is True and
                    result.get("candidate_mode") == (0 if admitted or not enabled else 4),
                    "Actual first/steady scheduling differs")
            for arm in ("literal", "reuse"):
                filename = f"{fmt}-{name}-{arm}-{stage}.rgbaf"
                value = frame(root, result.get(arm, {}), filename, geometry)
                files.add(filename)
                row_frames[(stage, arm)] = value
        require(len({r["sha256"] for r in row_frames.values()}) == 1,
                "Exact first/steady original/candidate HDR pixels differ")
        first_count = row["first"].get("candidate_status", {}).get("guarded_reuses")
        steady_count = row["steady"].get("candidate_status", {}).get("guarded_reuses")
        require(type(first_count) is int and type(steady_count) is int and
                (steady_count > first_count if admitted else steady_count == first_count),
                "Reuse is not backed by actual returned observations")
        if name == "foreign_texture_callback":
            require(row.get("foreign_texture_callback_seen") is True
                    and row.get("foreign_texture_callback_refused") is True,
                    "Nested foreign texture draw did not observe refusal")
        if name == "foreign_frame_callback":
            require(row.get("foreign_frame_callback_seen") is True, "Unknown pre-draw observer did not run")
        observed[(fmt, name)] = row_frames[("first", "literal")]
    require({p.name for p in Path(root).glob("*.rgbaf")} == files, "Raw HDR frame population differs")
    for fmt in (2, 3):
        baseline = observed[(fmt, "static_nonzero")]
        require(baseline["positive"], "Original luminous172 control is all zero")
        require(observed[(fmt, "time_only")]["sha256"] == baseline["sha256"],
                "Static-domain time-only control changed")
        for name in VISIBLE:
            require(observed[(fmt, name)]["sha256"] != baseline["sha256"], "Visible adversary was inert: " + name)
    require(observed[(3, "live_hdr_owned_program")]["hdr"], "Actual HDR>1 live-program control missing")
    return {"status": "passed", "rows": len(rows), "raw_frames": len(files), "hdr_transport": control,
            "raw_log_sha256": runner.sha256(Path(log)), "original_mature_qualification": False,
            "performance_qualification": False, "physical_acceptance": False}


def read_main(log, root, inputs, source, native):
    control = transport(log, "EMISSION_TARGET_MAIN_HDR_CONTROL ")
    footer = single(log, "EMISSION_TARGET_MAIN_RESULT ")
    rows = log_records(log, "EMISSION_TARGET_MAIN_ROW ")
    identity = footer.get("source_identity", {})
    require(footer.get("schema") == "cybersand.emission-target-main.correctness.v1"
            and footer.get("ok") is True and footer.get("failures") == []
            and footer.get("native_backend") is True and footer.get("natural_shutdown") is True
            and footer.get("original_mature_qualification") is False and footer.get("performance_qualification") is False
            and footer.get("physical_owner_acceptance") is False
            and footer.get("driver") == "opengl3_angle" and isinstance(footer.get("renderer"), str)
            and bool(footer["renderer"]), "Actual Main correctness/scope differs")
    retired = footer.get("retired_status", {})
    require(retired.get("retired") is True and retired.get("active") is False
            and retired.get("pending_draw") is False and retired.get("program_valid") is False
            and retired.get("reason") == "retired", "Actual Main terminal retirement differs")
    for key, wanted in {
        "source_sha": source, "native_sha256": native, "expected_native_sha256": native,
        "emission_reuse_fixture_sha256": inputs["godot/tests/probe_emission_target_main.gd"],
        "emission_reuse_helper_sha256": inputs["godot/scripts/emission_presentation_reuse.gd"],
        "emission_shader_sha256": EMISSION, "emission_main_sha256": inputs["godot/scripts/main.gd"],
        "performance_app_sha256": inputs["godot/tests/test_megaflora_performance_app.gd"],
        "performance_fixture_sha256": inputs["godot/tests/fixtures/megaflora_performance_rest_cut.json"],
    }.items():
        require(identity.get(key) == wanted, "Actual Main source/native/fixture differs: " + key)
    require(rows == footer.get("rows") and [r.get("name") for r in rows] ==
            ["original_seed_installation", "ordinary_world_replacement"], "Actual Main lifetime population differs")
    files = set()
    for row in rows:
        name = row["name"]
        require(row.get("exact") is True and row.get("glow_enabled") is True
                and row.get("composite_visible") is True, "Actual glow/composite control changed")
        for stage in ("before", "after"):
            status = row.get(stage, {})
            require(status.get("active") is True and status.get("pending_draw") is False
                    and status.get("default_enabled") is False and type(status.get("fills")) is int
                    and status["fills"] > 0 and type(status.get("guarded_reuses")) is int,
                    "Actual Main target fill/reuse is missing")
        require(row["after"]["guarded_reuses"] > row["before"]["guarded_reuses"] >= 2,
                "Actual Main never returned a reused target")
        require(all(type(row.get(k)) is int and row[k] >= 0 for k in ("generation", "tick", "publication_count"))
                and all(type(row.get(k)) is int and row[k] > 0 for k in ("current_rid", "previous_rid", "target_rid"))
                and row["current_rid"] != row["previous_rid"], "Actual source/history/lifetime identity missing")
        domain = bytes.fromhex(row.get("domain", ""))
        require(len(domain) == 32 and domain[172 >> 3] & (1 << (172 & 7))
                and not domain[127 >> 3] & (1 << (127 & 7)), "Actual nonzero static Mature-family domain missing")
        a = frame(root, row.get("literal", {}), name + "-literal.rgbaf")
        b = frame(root, row.get("retained", {}), name + "-retained.rgbaf")
        files.update((name + "-literal.rgbaf", name + "-retained.rgbaf"))
        require(a["sha256"] == b["sha256"] and a["bytes"] == b["bytes"] and a["positive"],
                "Actual Main nonzero emission pixels differ from literal output")
    require(rows[1]["generation"] > rows[0]["generation"]
            and rows[1]["current_rid"] != rows[0]["current_rid"]
            and rows[1]["previous_rid"] != rows[0]["previous_rid"]
            and rows[1]["after"]["fills"] > rows[0]["after"]["fills"],
            "Actual replacement did not invalidate and refill both-history output")
    require({p.name for p in Path(root).glob("*.rgbaf")} == files, "Actual Main raw frame population differs")
    return {"status": "passed", "rows": 2, "raw_frames": 4, "hdr_transport": control,
            "raw_log_sha256": runner.sha256(Path(log)), "original_mature_qualification": False,
            "performance_qualification": False, "physical_acceptance": False}



STEP_BASE_SHA = "8e2175bab3427ca00f4b770adcd03b4c46c9bff076709e01f39cd85c6b813581"
STEP_LABELS = ["install_1", "changed_step_complete", "duplicate_completion_same_world",
    "install_2", "held_reset_before_native_claim", "late_completion_after_replacement",
    "reset_completed", "install_3", "held_stop_before_native_claim"]



CAMERA_PRESETS = [[320, 180], [480, 270], [640, 360], [960, 540]]
CAMERA_LABELS = ["install_1", "install_2", "reset_completed", "install_3"]


def read_step_camera(log, footer, inputs):
    rows = log_records(log, "EMISSION_TARGET_STEP_CAMERA ")
    require(rows == footer.get("camera_preconditions")
            and all(isinstance(row, dict) for row in rows)
            and [row.get("label") for row in rows] == CAMERA_LABELS,
            "Actual bounded ordinary camera preconditions are missing")
    def instance_id(value, allow_zero=False):
        # Godot marks RefCounted ObjectIDs with bit63, then exposes int64.
        return (type(value) is int and -(1 << 63) <= value < (1 << 63)
                and (allow_zero or value != 0))

    def state(value):
        require(isinstance(value, dict) and value.get("palette_requested") is True
                and value.get("held_claim") is False and type(value.get("grid_active")) is bool
                and isinstance(value.get("grid_reason"), str)
                and type(value.get("view_index")) is int and 0 <= value["view_index"] < 4
                and isinstance(value.get("view"), list) and len(value["view"]) == 2
                and all(type(x) is int and x > 0 for x in value["view"])
                # Ordinary installation sets 480x270 without changing the cycle
                # index. Every actual cycle below must still select its preset.
                and value["view"] in CAMERA_PRESETS,
                "Camera observation is not the ordinary unheld owner policy")
        owners = ("grid_drawable_id", "main_drawable_id", "certificate_id", "companion_id")
        require(all(instance_id(value.get(key)) for key in owners)
                and len({value[key] for key in owners}) == 4, "Camera callback owner identities differ")
        frontier = value.get("frontier", {})
        require(isinstance(frontier, dict) and all(type(frontier.get(key)) is int and frontier[key] >= 0
                    for key in ("generation", "tick", "revision", "simulation_revision"))
                and frontier["generation"] > 0 and frontier["revision"] == frontier["simulation_revision"]
                and frontier.get("extent") == [512, 512]
                and all(type(x) is int for x in frontier["extent"])
                and all(isinstance(frontier.get(key), str) and HEX.fullmatch(frontier[key])
                        for key in ("current_sha256", "previous_sha256")),
                "Original512 native image frontier is incomplete")
        callbacks = value.get("callbacks")
        require(isinstance(callbacks, list) and 3 <= len(callbacks) <= 8, "Actual callback inventory missing")
        count = {(slot, kind): 0 for slot in ("current", "previous")
                 for kind in ("publication", "vapour", "main", "grid")}
        identities = {}
        for callback in callbacks:
            require(isinstance(callback, dict), "Actual callback entry must be a record")
            slot, kind = callback.get("slot"), callback.get("kind")
            require((slot, kind) in count and type(callback.get("flags")) is int and callback["flags"] == 0
                    and type(callback.get("custom")) is bool and type(callback.get("scripted")) is bool
                    and all(type(callback.get(key)) is int and callback[key] >= 0
                            for key in ("bound", "unbound"))
                    and instance_id(callback.get("bound_texture_id"), allow_zero=True)
                    and all(instance_id(callback.get(key)) for key in ("object_id", "texture_id"))
                    and type(callback.get("texture_rid")) is int and callback["texture_rid"] > 0,
                    "Unknown, deferred or wrapped publication observer is not a camera precondition")
            identity = (callback["texture_id"], callback["texture_rid"])
            require(slot not in identities or identities[slot] == identity, "Callback texture alias differs")
            identities[slot] = identity
            count[(slot, kind)] += 1
            if kind == "publication":
                require(callback["object_id"] == value["certificate_id"] and callback.get("method") == "_changed"
                        and callback["bound"] == 1 and callback["unbound"] == 0
                        and callback["bound_texture_id"] == callback["texture_id"],
                        "Original publication callback binding differs")
            elif kind == "vapour":
                require(callback["object_id"] == value["companion_id"] and callback.get("method") == "_texture_changed"
                        and callback["bound"] == callback["unbound"] == callback["bound_texture_id"] == 0,
                        "Original vapour callback differs")
            else:
                owner = "main_drawable_id" if kind == "main" else "grid_drawable_id"
                require(callback["object_id"] == value[owner] and callback.get("object_class") == "TextureRect"
                        and callback["scripted"] is False and callback["custom"] is True
                        and callback.get("method") == "TextureRect::_texture_changed"
                        and callback["bound"] == callback["unbound"] == callback["bound_texture_id"] == 0,
                        "Actual plain native TextureRect callback differs")
                if kind == "main": require(slot == "current", "Main drawable no longer owns the current texture")
        require(set(identities) == {"current", "previous"} and all(identities["current"][index] != identities["previous"][index] for index in range(2))
                and all(count[(slot, "publication")] == 1 and count[(slot, "vapour")] <= 1
                        for slot in ("current", "previous"))
                and count[("current", "main")] == 1 and count[("previous", "main")] == 0,
                "Both genuine publication histories and current Main consumer are required")
        grids = count[("current", "grid")] + count[("previous", "grid")]
        require(grids == int(value["grid_active"]), "Live original grid consumer and active policy disagree")
        return grids

    for index, row in enumerate(rows):
        require(row.get("only_ordinary_camera_control") is True and row.get("maximum_cycles") == 4
                and row.get("native_frontier_unchanged") is True
                and row.get("original_main_sha256") == inputs["godot/scripts/main.gd"]
                and row.get("original_cache_sha256") == inputs["godot/scripts/palette_presentation_cache.gd"],
                "Original camera/cache source or bounded control differs")
        before, after, transitions = row.get("before"), row.get("after"), row.get("transitions")
        grids = state(before)
        state(after)
        require(isinstance(transitions, list) and len(transitions) <= 4,
                "Camera precondition exceeded the four original presets")
        if index == 0:
            require(grids == 1 and bool(transitions), "First actual small-world grid listener mechanism was not observed")
        for ordinal, observed in enumerate(transitions):
            state(observed)
            expected_index = (before["view_index"] + ordinal + 1) % 4
            require(observed["view_index"] == expected_index and observed["view"] == CAMERA_PRESETS[expected_index],
                    "Camera transition did not use the next original preset")
        for observed in [*transitions, after]:
            require(observed["frontier"] == before["frontier"]
                    and all(observed[key] == before[key] for key in
                            ("grid_drawable_id", "main_drawable_id", "certificate_id", "companion_id")),
                    "Camera precondition changed native work, immutable images or callback owners")
        require(after == (transitions[-1] if transitions else before)
                and after["grid_active"] is False and after["grid_reason"] == "direct_path_cheaper_or_capacity",
                "Original direct-render policy did not retire its own grid consumer")
    return rows


def read_step(log, root, inputs, source, native):
    control = transport(log, "EMISSION_TARGET_STEP_HDR_CONTROL ")
    base = single(log, "REAL_STEP_LIFETIME_RESULT ")
    footer = single(log, "EMISSION_TARGET_STEP_RESULT ")
    rows = log_records(log, "EMISSION_TARGET_STEP_ROW ")
    fixture = inputs["godot/tests/probe_emission_target_step.gd"]
    require(inputs["godot/tests/probe_paused_step_lifetime.gd"] == STEP_BASE_SHA,
            "Exact inherited native lifetime seam differs")
    require(base.get("schema") == "cybersand.real-step-lifetime.v1" and base.get("failures") == []
            and type(base.get("checks")) is int and base["checks"] > 0
            and base.get("source_revision") == source and base.get("fixture_sha256") == fixture
            and base.get("original33_sha256") == inputs["godot/tests/test_workbench_step_material_completion.gd"]
            and base.get("original_delivery_worker_sha256") == inputs["godot/tests/play_life010_live_delivery_worker.gd"],
            "Inherited genuine native lifetime assertions/source failed")
    require(footer.get("schema") == "cybersand.emission-target-step.correctness.v1"
            and footer.get("failures") == [] and type(footer.get("checks")) is int and footer["checks"] > 0
            and footer.get("installs") == 3 and footer.get("natural_shutdown") is True
            and footer.get("driver") == "opengl3_angle" and isinstance(footer.get("renderer"), str)
            and bool(footer["renderer"]) and footer.get("engine", {}).get("hash") == ENGINE
            and footer.get("source") == source and footer.get("native_sha256") == native
            and footer.get("fixture_sha256") == fixture and footer.get("base_fixture_sha256") == STEP_BASE_SHA
            and footer.get("helper_sha256") == inputs["godot/scripts/emission_presentation_reuse.gd"]
            and footer.get("main_sha256") == inputs["godot/scripts/main.gd"]
            and footer.get("shader_sha256") == EMISSION
            and footer.get("original_mature_qualification") is False
            and footer.get("performance_qualification") is False,
            "Actual graphical Step scope/source/runtime differs")
    camera_rows = read_step_camera(log, footer, inputs)
    retired = footer.get("retired_status", {})
    require(retired.get("retired") is True and retired.get("active") is False
            and retired.get("pending_draw") is False and retired.get("program_valid") is False
            and retired.get("reason") == "retired", "Step target retirement differs")
    require(rows == footer.get("rows") and [r.get("label") for r in rows] == STEP_LABELS,
            "Actual Step cache observation sequence differs")
    files = set()
    for row in rows:
        name, state = row["label"], row.get("state", {})
        require(row.get("exact") is True and row.get("glow_enabled") is True
                and row.get("composite_visible") is True, "Step glow/composite/exact output differs")
        for key in ("generation", "tick", "revision", "simulation_revision", "uploaded_generation",
                    "uploaded_revision", "current_rid", "previous_rid", "target_rid", "program_rid", "publication_count"):
            require(type(state.get(key)) is int and state[key] >= 0, "Step input epoch field differs: " + key)
        require(state["generation"] > 0 and state["uploaded_generation"] == state["generation"]
                and state["revision"] == state["simulation_revision"] == state["uploaded_revision"]
                and all(state[k] > 0 for k in ("current_rid", "previous_rid", "target_rid", "program_rid"))
                and state["current_rid"] != state["previous_rid"] and state["publication_count"] > 0
                and all(isinstance(state.get(k), str) and HEX.fullmatch(state[k])
                        for k in ("current_sha256", "previous_sha256", "domain")), "Step immutable input identity differs")

        for phase in ("before", "after"):
            status = row.get(phase, {})
            require(status.get("retired") is False and status.get("active") is True
                    and status.get("pending_draw") is False and status.get("program_valid") is True
                    and status.get("default_enabled") is False
                    and type(status.get("fills")) is int and status["fills"] > 0
                    and type(status.get("guarded_reuses")) is int and status["guarded_reuses"] >= 2,
                    "Step target never reached actual guarded returned reuse")
        require(row["after"]["guarded_reuses"] > row["before"]["guarded_reuses"]
                and row["after"]["fills"] == row["before"]["fills"],
                "Step retained output was rescheduled or its return was unobserved")
        a = frame(root, row.get("literal", {}), name + "-literal.rgbaf")
        b = frame(root, row.get("retained", {}), name + "-retained.rgbaf")
        files.update((name + "-literal.rgbaf", name + "-retained.rgbaf"))
        require(a["sha256"] == b["sha256"] and a["bytes"] == b["bytes"],
                "Actual Step first returned target differs from literal HDR")
    observed = {row["label"]: row for row in rows}
    initial, changed = observed["install_1"], observed["changed_step_complete"]
    require(changed["state"]["generation"] == initial["state"]["generation"]
            and changed["state"]["tick"] == initial["state"]["tick"] + 1
            and changed["state"]["current_sha256"] != initial["state"]["current_sha256"]
            and changed["after"]["fills"] > initial["after"]["fills"],
            "Genuine changed Step did not refill its material target")
    duplicate = observed["duplicate_completion_same_world"]
    require(duplicate["state"] == changed["state"] and duplicate["after"]["fills"] == changed["after"]["fills"],
            "Duplicate completion changed the retained target")
    old, new = observed["install_2"], observed["reset_completed"]
    require(new["state"]["generation"] > old["state"]["generation"] and new["state"]["tick"] == 0
            and new["state"]["current_rid"] != old["state"]["current_rid"]
            and new["state"]["previous_rid"] != old["state"]["previous_rid"]
            and new["after"]["fills"] > old["after"]["fills"],
            "Real cancelling reset did not replace/refill both histories")
    late = observed["late_completion_after_replacement"]
    require(late["state"] == new["state"] and late["after"]["fills"] == new["after"]["fills"],
            "Late completion changed the replacement target")
    events = base.get("lifetime_observations")
    require(isinstance(events, list) and [e.get("label") for e in events] == [
        "duplicate_completion_same_world", "cancel_and_replace", "late_completion_after_replacement", "stop_join"],
        "Actual pending cancellation/late/stop population missing")
    for index in (0, 2):
        event = events[index].get("observation", {})
        before, after = dict(event.get("before", {})), dict(event.get("after", {}))
        rejected_before, rejected_after = before.pop("rejected", None), after.pop("rejected", None)
        require(type(rejected_before) is int and type(rejected_after) is int
                and rejected_after == rejected_before + 1 and before == after and bool(before),
                "Real owner did not refuse the retained completion before mutation")
        delivery = event.get("delivery", {})
        require(HEX.fullmatch(delivery.get("captured_sha256", ""))
                and delivery.get("captured_sha256") == delivery.get("delivery_sha256"),
                "Retained completion bytes changed")
    reset, stop = events[1], events[3]
    for event in (reset, stop):
        gate = event.get("gate", {})
        require(gate.get("extracted") is True and gate.get("returned") is True
                and gate.get("timed_out") is False and gate.get("admitted") is False
                and type(gate.get("tick_before")) is int and gate["tick_before"] == gate.get("tick_after")
                and type(gate.get("generation_before")) is int
                and gate["generation_before"] == gate.get("generation_after")
                and isinstance(gate.get("command"), dict) and bool(gate["command"]),
                "Actual held native claim was not cancelled before ticking")
    require(reset.get("cancelled", {}).get("state") == "cancelled"
            and reset["cancelled"].get("reason") == "superseded_by_control"
            and reset.get("after", {}).get("generation", -1) > reset.get("before", {}).get("generation", -1)
            and reset["after"].get("tick") == 0, "Ordinary Main reset cancellation differs")
    require(stop["gate"].get("release_from_stop") is True and stop.get("worker_joined") is True
            and stop.get("host_freed") is True and stop.get("disposition", {}).get("state") == "cancelled",
            "Normal Main stop/join did not cancel the actual claim")

    packets = stop.get("packets", [])
    require(isinstance(packets, list) and len(packets) == 1, "Original retained Step packet missing")
    packet = packets[0]
    require(packet.get("artifact_written") is True and packet.get("owner_running") is True,
            "Packet did not originate from a live native owner")
    for path_key, digest_key, retired_key, expected_name in (
        ("artifact", "sha256", "retired_sha256", "real-step-lifetime-packet-00.bin"),
        ("json_artifact", "json_sha256", "retired_json_sha256", "real-step-lifetime-packet-00.json"),
    ):
        require(packet.get(path_key) == expected_name and HEX.fullmatch(packet.get(digest_key, ""))
                and packet[digest_key] == packet.get(retired_key), "Retired immutable packet custody differs")
        path = Path(root) / expected_name
        require(path.is_file() and not path.is_symlink() and 0 < path.stat().st_size <= 64 * 1024 * 1024
                and runner.sha256(path) == packet[digest_key], "Actual retained packet bytes differ")
    require({p.name for p in Path(root).glob("*.rgbaf")} == files, "Step raw frame inventory differs")
    return {"status": "passed", "rows": len(rows), "raw_frames": len(files), "hdr_transport": control,
            "camera_preconditions": camera_rows, "original_base": base, "retired_packet": packet, "raw_log_sha256": runner.sha256(Path(log)),
            "completed_step_route": "actual disposition retained; not assumed reserved",
            "pending_reset_and_stop_claims": "genuine reserved claims cancelled before native ticking",
            "original_mature_qualification": False, "performance_qualification": False, "physical_acceptance": False}


def original_main(log, ready, source, native):
    terminal = single(log, "CUMULATIVE_MECHANICAL_WORKBENCH ")
    require(terminal.get("ok") is True and terminal.get("failures") == []
            and terminal.get("checks") == 125 and terminal.get("native_sha256") == native,
            "Original125-check Main population failed")
    require(ready.get("source") == source and ready.get("first_requested_world_drawn") is True,
            "Original actual Main requested-world return is missing")
    raw = Path(log).read_text(encoding="utf-8", errors="strict")
    return {"terminal": terminal, "readiness": candidate.validate_readiness_log(raw, ready, "default", "main"),
            "variant_scope": candidate.validate_installed_world(ready, "default", "main"),
            "scope": "Unchanged original125-check Main at its original fixture-local60-second readiness requirement"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.emission-target.correctness-supervisor.v1", "status": "running",
              "cases": [], "errors": [], "original_mature_qualification": False,
              "performance_qualification": False, "physical_acceptance": False,
              "opt_in": True, "default_changed": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    began = time.monotonic()
    runner.write_json(out / "supervisor.json", report)
    try:
        require(sys.platform == "win32", "Actual Windows/ANGLE host required")
        with windows.metadata_budget():
            report["source"] = source_identity(args.expected_source)
            report["runtime"] = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
            native = report["runtime"]["cybersand_runtime"]["sha256"]
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
        main_case = candidate.select_cases("main", "windows", runner.discover_cases())
        require(len(main_case) == 1, "Unique original Main registration missing")
        cases = [
            runner.Case("import", ("--editor", "--quit"), 1200.0, 3.0),
            runner.Case("parse-emission-target", ("--check-only", "--script", "res://tests/probe_emission_target_reuse.gd"), 300.0, 240.0),
            runner.Case("parse-emission-main", ("--check-only", "--script", "res://tests/probe_emission_target_main.gd"), 300.0, 240.0),
            runner.Case("parse-emission-step", ("--check-only", "--script", "res://tests/probe_emission_target_step.gd"), 300.0, 240.0),
            runner.Case("emission-target", ("--rendering-driver", "opengl3_angle", "--script", "res://tests/probe_emission_target_reuse.gd"), 1200.0, 240.0, requires_display=True),
            runner.Case("emission-main", ("--rendering-driver", "opengl3_angle", "--script", "res://tests/probe_emission_target_main.gd"), 1200.0, 240.0, requires_display=True),
            runner.Case("emission-step", ("--rendering-driver", "opengl3_angle", "--script", "res://tests/probe_emission_target_step.gd"), 1200.0, 240.0, requires_display=True),
            main_case[0],
        ]
        report["plan"] = [runner.case_dict(case) for case in cases]
        for index, case in enumerate(cases):
            directory = out / f"{index:02d}-{case.name}"
            directory.mkdir()
            raw = directory / "raw"
            raw.mkdir()
            base = {k: v for k, v in os.environ.items() if not k.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            env = fresh_environment(out / "profiles", str(index), base)
            env.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                CYBERSAND_EXPERIMENTAL_EMISSION_REUSE="1", CYBERSAND_PALETTE_STATIC_REGION_CACHE="0",
                CYBERSAND_PALETTE_STATIC_REGION_TRACE="0", CYBERSAND_EMISSION_REUSE_OUTPUT=str(raw),
                **runner.native_qualification_environment(native, args.expected_source))
            env.update(candidate.material_domain_environment("default"))
            if case.name == "emission-main":
                env["MEGAFLORA_APP_EVIDENCE_DIR"] = str(raw)
            if case.name == "emission-step":
                env["CYBERSAND_STEP_LIFETIME_OUTPUT"] = str(raw)
            if case.name == main_case[0].name:
                env["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(directory / "installed-world.json")
                env["CYBERSAND_LAUNCH_QUIT_AFTER_READY"] = "0"
                env["CYBERSAND_CUMULATIVE_CAPTURE"] = str(directory / "captures")
            process, failed = runner.run_case(str(godot), case, directory,
                "preflight" if index == 0 else "case", env=env)
            log = directory / process["log"]
            entry = {"case": runner.case_dict(case), "process": process, "failed": failed,
                     "log_sha256": runner.sha256(log), "profile_roots": {k: env[k] for k in PROFILE_KEYS}}
            report["cases"].append(entry)
            runner.write_json(out / "supervisor.json", report)
            require(not failed and process.get("status") == "passed" and process.get("natural_completion") is True,
                    "Original process supervisor rejected " + case.name)
            inputs = report["source"]["observer_inputs"]
            if case.name == "emission-target":
                entry["readback"] = read_component(log, raw, inputs)
            elif case.name == "emission-main":
                entry["readback"] = read_main(log, raw, inputs, args.expected_source, native)
            elif case.name == "emission-step":
                entry["readback"] = read_step(log, raw, inputs, args.expected_source, native)
            elif case.name == main_case[0].name:
                entry["readback"] = original_main(log, strict_json((directory / "installed-world.json").read_bytes()),
                                                  args.expected_source, native)
            runner.write_json(out / "supervisor.json", report)
        with windows.metadata_budget():
            require(source_identity(args.expected_source) == report["source"], "Source changed during correctness controls")
            require(windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve()) == report["runtime"],
                    "Native/runtime changed during correctness controls")
        require(len(report["cases"]) == 8, "Incomplete parser/component/Main correctness population")
        profiles = [str(Path(path)).casefold() for entry in report["cases"] for path in entry["profile_roots"].values()]
        require(len(profiles) == 56 and len(set(profiles)) == 56, "Seven-variable fresh profiles were reused")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - began
    runner.write_json(out / "supervisor.json", report)
    print(json.dumps({"status": report["status"], "errors": report["errors"],
                      "scope": "Opt-in correctness only; no performance or full Mature admission"}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
