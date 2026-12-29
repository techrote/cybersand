#!/usr/bin/env python3
"""Independent exact material/geometry/environment readback for the authored M5 gallery.

This is a bounded application witness. It grants no general trajectory, fluid,
thermal-transfer, CCD or physical owner acceptance. Original trajectory inputs
and qualification remain separate.
"""
from __future__ import annotations

import argparse
from collections import Counter
import copy
import json
import math
from pathlib import Path
import struct

from canonical import digest_value, integer, require
from reduce_engine import grid_integer, vector
from periodic_readback import periodic_rotation_difference

MARKER = "M5_RENAISSANCE_GALLERY_RESULT "
# Independently counted authored structures and rooted native terrain. These are
# scene inputs, not trajectory tolerances inferred from favourable final motion.
SCENES = [
    ("masonry-cascade", 12, 1, {1: 2288, 43: 1272}, 60, "dry"),
    ("suspension-failure", 9, 2, {1: 7040, 43: 1254}, 40, "dry"),
    ("industrial-demolition", 8, 4, {1: 4168, 43: 1760, 62: 1120}, 210, "dry"),
    ("fragmentation-tower", 16, 6, {1: 2552, 43: 1584}, 63, "dry"),
    ("flooded-foundations", 8, 1, {1: 3896, 3: 19128, 43: 1216}, 90, "water"),
    ("acid-undercut", 3, 2, {1: 2465, 7: 99, 43: 99, 62: 99}, 0, "acid"),
    ("landslide-rubble", 8, 4, {1: 3890, 2: 10116, 43: 792}, 114, "granular"),
    ("impact-cascade", 12, 6, {1: 2768, 43: 2648}, 78, "dry"),
    ("timber-workshop", 6, 2, {1: 2480, 7: 1959, 43: 140, 62: 70}, 0, "thermal"),
]


def census(values, width=256):
    require(isinstance(values, list) and len(values) == width, "Incomplete material census")
    result = [integer(v, "material census", 0, 1 << 31) for v in values]
    require(result[0] == result[10] == 0, "Empty/reserved identity claims material custody")
    return result


def observe(row, catalogue_slots):
    width = 512 if catalogue_slots in (318, 329) else 256
    tick = integer(row["tick"], "native frontier", 1, 1 << 40)
    integer(row["physics_step"], "selected frontier", 0, 1 << 40)
    # Godot exposes RefCounted ObjectIDs through signed Variant integers. Keep
    # that exact decimal identity instead of treating it as an unsigned digest.
    native_text = row["native_instance_id"]
    require(isinstance(native_text, str) and native_text.isascii() and
            str(int(native_text)) == native_text, "Noncanonical actual ObjectID")
    native_id = int(native_text)
    space = digest_value(row["space_id"])
    require(-(1 << 63) <= native_id < (1 << 63) and native_id != 0 and space > 0,
            "Missing actual World/selected-space identity")
    total, native = census(row["counts"], width), census(row["world_counts"], width)
    scan = row["world_scan"]
    require(scan["origin"] == [0,0] and scan["extent"] == [512,256] and scan["failed"] is False and
            scan["completed_tick"] == scan["attempted_tick"] == tick and
            len(scan["counts"]) == scan["catalogue_slots"] == catalogue_slots,
            "Independent actual World scan is incomplete, failed or stale")
    scanned = [integer(value, "stored World catalogue count", 0, 512*256) for value in scan["counts"]]
    require(sum(scanned) == 512*256 and scanned[10] == 0, "Independent actual World scan omits cells or reuses reserved identity")
    scanned[0] = 0
    scanned.extend([0] * (width-len(scanned)))
    resident = row["resident_scan"]
    require(resident.get("ok") is True and resident["schema"] == "resident-material-census-v1" and
            resident["outcome"] == "CompleteResidentMaterialCensus" and resident["tick"] == tick and
            resident["maximum_cells"] == 2097152 and 0 < resident["scanned_cells"] <= resident["maximum_cells"] and
            resident["scanned_cells"] == integer(resident["resident_chunks"], "actual resident chunks", 1, 128) * 128 * 128,
            "Independent resident World census is incomplete, stale or outside its bounded scan")
    stored, outside = census(resident["material_counts"], width), census(resident["outside_viewport_counts"], width)
    require(stored == native and [a+b for a, b in zip(scanned, outside)] == stored,
            "Published native census does not close independent inside/outside resident material")
    accounting = row["accounting"]
    ledger = [0] * width
    for name, sign in (("setup_created", 1), ("authored_created", 1), ("authored_destroyed", -1),
                       ("world_tick_delta", 1), ("created", 1), ("destroyed", -1), ("expired", -1), ("reset_disposed", -1)):
        values = accounting[name]
        require(isinstance(values, list) and len(values) == width, "Incomplete actual native reaction/authoring ledger")
        for material in range(1, width):
            value = integer(values[material], "actual accounting counter", -(1 << 40) if name == "world_tick_delta" else 0, 1 << 40)
            ledger[material] += sign * value
    require(ledger == total, "Complete actual material inventory does not close native reaction and authoring accounting")
    reconstructed = native.copy()
    bodies = {}
    for body in row["full"]:
        identity = digest_value(body["id"])
        require(identity > 0 and identity not in bodies and body.get("has_body") is True,
                "Missing or duplicate actual coherent owner")
        require(digest_value(body["generation"]) > 0 and digest_value(body["geometry_revision"]) ==
                digest_value(body["applied_physics_revision"]), "Unacknowledged coherent geometry")
        width = integer(body["width"], "body width", 1, 4096)
        height = integer(body["height"], "body height", 1, 4096)
        require(width * height <= 4096, "Existing full-body area capacity exceeded")
        arrays = [body[k] for k in ("materials", "states_a", "states_b", "temperature", "roles")]
        require(all(isinstance(a, list) and len(a) == width * height for a in arrays), "Incomplete coherent payload")
        for index, material in enumerate(body["materials"]):
            material = integer(material, "coherent material", 0, 255)
            require(material != 10, "Reserved material identity reused")
            integer(body["states_a"][index], "state A", 0, 65535)
            integer(body["states_b"][index], "state B", 0, 255)
            integer(body["temperature"][index], "temperature", -32768, 32767)
            role = integer(body["roles"][index], "material role", 0, 3)
            require((material == 0) == (role == 0), "Material payload and occupied role disagree")
            if material:
                reconstructed[material] += 1
        vector(body["position"], 2, "actual body position")
        vector(body["velocity"], 2, "actual body velocity")
        require(all(math.isfinite(float(body[k])) for k in ("rotation", "angular_velocity", "mass", "inertia"))
                and float(body["mass"]) > 0 and float(body["inertia"]) >= 0, "Invalid mechanical properties")
        bodies[identity] = body
    require(reconstructed == total, "Native and exact coherent payloads do not close the complete census")
    require(len(bodies) == integer(row["full_count"], "actual full count", 0, 16), "Ordinary coherent capacity/count mismatch")
    physical = {}
    raw_motion_differences = []
    for actual in row["physical"]:
        identity, resource = digest_value(actual["id"]), digest_value(actual["rid"])
        require(identity in bodies and identity not in physical and resource > 0 and
                digest_value(actual["space"]) == space and actual.get("installed") is True,
                "Actual coherent resource is missing, duplicate or in a foreign space")
        body = bodies[identity]
        # The selected official Godot/"single-dim2" backend stores Vector2
        # coordinates as binary32. A freshly composed native child origin can
        # still be binary64 at this handoff. Require the exact prescribed storage
        # encoding, not a fitted numerical tolerance or trajectory equivalence.
        encoded_position = [struct.unpack("<f", struct.pack("<f", value))[0] for value in body["position"]]
        # Native retains winding while Transform2D returns a principal angle.
        # Keep this boundary predicate exact: no orientation epsilon is added.
        require(vector(actual["position"], 2, "actual selected-backend position") == encoded_position
                and periodic_rotation_difference(actual["rotation"], body["rotation"]) == 0.0,
                "Actual selected-backend transform differs from the completed native publication")
        vector(actual["linear_velocity"], 2, "actual selected-backend velocity")
        require(math.isfinite(float(actual["rotation"])) and math.isfinite(float(actual["angular_velocity"])),
                "Invalid actual selected-backend motion readback")
        for native_key, actual_key in (("position", "position"), ("velocity", "linear_velocity"),
                                       ("rotation", "rotation"), ("angular_velocity", "angular_velocity")):
            if body[native_key] != actual[actual_key]:
                raw_motion_differences.append({"body": str(identity), "field": native_key, "native": body[native_key],
                                               "actual_backend": actual[actual_key], "raw_exact_comparison": "FAIL"})
        expected = {(i % body["width"], i // body["width"]) for i, role in enumerate(body["roles"]) if role == 1}
        covered = Counter()
        require(actual["shapes"] == len(actual["geometry"]) and 0 < actual["shapes"] <= 512,
                "Actual coherent shape envelope changed")
        for shape in actual["geometry"]:
            require(digest_value(shape["resource"]) > 0 and shape["type"] == 4 and
                    vector(shape["basis"], 4, "rectangle basis") == [1, 0, 0, 1], "Noncanonical collision rectangle")
            x, y, w, h = [grid_integer(v, "local exact rectangle") for v in vector(shape["rectangle"], 4, "rectangle")]
            require(w > 0 and h > 0 and w * h <= 4096, "Invalid exact occupied rectangle")
            covered.update((xx, yy) for yy in range(y, y + h) for xx in range(x, x + w))
        require(set(covered) == expected and all(n == 1 for n in covered.values()),
                "Actual physical geometry differs from authoritative occupied material")
        physical[identity] = resource
    require(set(physical) == set(bodies) and len(set(physical.values())) == len(physical), "Physical roster aliases material owners")
    water = row["water"]
    require(integer(water["tick"], "Water frontier", 1, 1 << 40) == tick, "Stale Water observation")
    quantity = integer(water["water_visible"], "visible Water quantity", 0, 1 << 40)
    quantity += integer(water["water_overfill"], "PF Water overfill", 0, 1 << 40)
    require(quantity == integer(water["water_integer"], "native Water quantity", 0, 1 << 40), "Native Water quantity omitted overfill")
    quantity += sum(body["states_a"][i] for body in bodies.values()
                    for i, material in enumerate(body["materials"]) if material == 3)
    require(quantity == integer(row["water_units"], "complete Water quantity", 0, 1 << 40), "Water quantity omitted coherent custody")
    return {"tick": tick, "counts": total, "bodies": bodies, "native": native,
            "identity": (native_id, space), "water": quantity, "raw_motion_differences": raw_motion_differences,
            "outside_viewport_counts": outside}


def native_cells(rows, material):
    positions = set()
    for cell in rows:
        point = tuple(grid_integer(v, "native cell coordinate") for v in vector(cell["position"], 2, "native position"))
        require(point not in positions and 0 <= point[0] < 512 and 0 <= point[1] < 256, "Invalid/repeated native cell")
        actual = cell["actual"]
        require(actual.get("ok") is True and actual["owner"] == "World" and
                actual["material"] == cell["stored_material"] == material and cell["mask"] == 0,
                "Direct native payload, stored material and protected occupancy disagree")
        positions.add(point)
    return positions


def layout(row, expanded=False):
    require(vector(row["viewport"], 2, "actual viewport") == [1920, 1080], "Gallery viewport changed")
    require(row["advanced_visible"] is expanded, "Optional policy visibility differs from the exercised controls")
    controls = row["controls"]
    require(isinstance(controls, list) and len(controls) >= (32 if expanded else 28), "Important gallery controls are missing")
    rectangles = []
    for control in controls:
        x, y, width, height = vector(control["rectangle"], 4, "actual control rectangle")
        require(isinstance(control["label"], str) and x >= 0 and y >= 0 and width > 0 and height > 0
                and x + width <= 1920 and y + height <= 1080, "Visible gallery control is clipped")
        require(all(x >= a + w or a >= x + width or y >= b + h or b >= y + height
                    for a, b, w, h in rectangles), "Visible gallery controls overlap")
        rectangles.append((x, y, width, height))
    labels = {control["label"] for control in controls}
    require(row.get("cut_target", "full") in {"full", "compact"}, "Unknown cut target")
    cut_label = "Cut compact cell" if row.get("cut_target", "full") == "compact" else "Cut selected"
    require({"Reset selected scenario", "Single interval", "Select next body", "Remove marked supports",
             "Add marked reagent", cut_label, "Impulse selected", "Release compact", "Release native",
             "View: whole World", "Focus selection", "Representation policies and compact retirement"} <= labels,
            "Essential destruction actions are not exposed")
    if expanded:
        require({"Retire if eligible", "Route after cut (experimental)", "Retire eligible resting fragments"} <= labels,
                "Expanded representation controls are absent")
    bottom = float(row["header_bottom"])
    origin = vector(row["world_origin"], 2, "actual World origin")
    scale = float(row["world_scale"])
    position = vector(row["detail_position"], 2, "actual detail position")
    size = vector(row["detail_size"], 2, "actual detail size")
    require(math.isfinite(bottom) and math.isfinite(scale) and bottom >= max(y + h for _, y, _, h in rectangles)
            and scale >= 1 and origin[0] >= 0 and origin[1] >= bottom
            and origin[0] + 512 * scale <= 1920 and origin[1] + 256 * scale <= 1080,
            "World canvas is obscured by controls or clipped")
    require(position[0] >= origin[0] + 512 * scale and position[1] >= bottom and
            size[0] >= 200 and size[1] >= 200 and position[0] + size[0] <= 1920 and position[1] + size[1] <= 1080,
            "Detail inspector overlaps the World or escapes the viewport")


def timing_distribution(values, expected_count=120):
    ordered = sorted(values)
    count = len(ordered)
    require(count == expected_count, "Rendered distribution omits registered consecutive samples")
    return {"count": count, "minimum": ordered[0], "p50": ordered[(count*50+99)//100-1],
            "p95": ordered[(count*95+99)//100-1], "p99": ordered[(count*99+99)//100-1],
            "maximum": ordered[-1], "sum": sum(ordered)}


def rendered_timing(capture, scene):
    timing = capture["rendered_timing"]
    require(timing["schema"] == "cybersand.m5.gallery.rendered-frames.v1" and timing["case"] == scene["key"]
            and timing["warmup_frames"] == 30 and timing["sample_frames"] == 120 and
            timing["screenshot_cost_included"] is False and timing["owner_fps_acceptance"] is False,
            "Rendered timing changes its fixed population or overstates its evidence scope")
    require(timing["display_before"] == timing["display_after"] == capture["display"],
            "Rendered timing viewport is unstable or differs from actual captured pixels")
    before = timing["before"]
    require(before == timing["after"] and before["paused"] is True and before["process_enabled"] is False and
            before["pending_authoring"] == 0 and before["native_edit_pending"] is False and
            all(before[key] == scene["final"][key] for key in ("tick", "physics_step", "native_instance_id", "counts")),
            "Rendered timing advances, replaces or obscures its actual paused material/mechanical frontier")
    integer(timing["max_fps"], "configured maximum FPS", 0, 100000)
    integer(timing["vsync_mode"], "actual window VSync mode", 0, 3)
    require(type(timing["low_processor_usage_mode"]) is bool, "Missing actual low-processor configuration")
    frames, anchor = timing["frames"], timing["anchor"]
    require(len(frames) == 150, "Incomplete rendered warmup/sample frame population")
    process_frame = integer(anchor["process_frame"], "actual anchor process frame", 1, 1 << 40)
    drawn_frame = integer(anchor["drawn_frame"], "actual anchor rendered frame", 1, 1 << 40)
    previous = integer(anchor["post_draw_usec"], "actual anchor timestamp", 1, 1 << 53)
    sampled = {"presentation_cpu_us": [], "process_to_post_draw_us": [],
               "post_draw_spacing_us": [], "preceding_frame_wait_us": []}
    for index, frame in enumerate(frames):
        require(frame["index"] == index and frame["phase"] == ("warmup" if index < 30 else "sample") and
                frame["process_frame"] == process_frame+index+1 and frame["drawn_frame"] == drawn_frame+index+1,
                "Rendered samples are skipped, duplicated, synthetic headless frames or selectively excluded")
        started, presented, completed = [integer(frame[key], "actual rendered timestamp", 1, 1 << 53)
                                         for key in ("started_usec", "presented_usec", "post_draw_usec")]
        require(previous <= started <= presented <= completed and completed > previous,
                "Rendered timestamp order or frame completion is invalid")
        if index >= 30:
            sampled["presentation_cpu_us"].append(presented-started)
            sampled["process_to_post_draw_us"].append(completed-started)
            sampled["post_draw_spacing_us"].append(completed-previous)
            sampled["preceding_frame_wait_us"].append(started-previous)
        previous = completed
    return {"case": scene["key"], "population_status": "PASS", "warmup_frames": 30, "sample_frames": 120,
            "observed_frames": 150, "rendered_pixels": capture["display"]["rendered_viewport_pixels"],
            "sample_elapsed_us": frames[-1]["post_draw_usec"]-frames[29]["post_draw_usec"],
            "statistics": {name: timing_distribution(values) for name, values in sampled.items()},
            "percentile_method": "Nearest rank over all 120 fixed consecutive samples; integer microseconds",
            "max_fps": timing["max_fps"], "vsync_mode": timing["vsync_mode"],
            "low_processor_usage_mode": timing["low_processor_usage_mode"],
            "presentation_cadence": "One explicit _present call per rendered frame; paused World",
            "measurement_clock": "Monotonic wall elapsed; scheduling/preemption included; CPU cycles unmeasured",
            "completion_boundary": "RenderingServer.frame_post_draw; not a GPU fence or physical display scanout",
            "performance_acceptance": "NOT_EVALUATED", "physical_owner_fps": "NOT_RUN"}


def live_rendered_timing(scene, capture):
    timing = scene["live_rendered_timing"]
    count = scene["intervals"]
    require(timing["schema"] == "cybersand.m5.gallery.live-rendered-intervals.v1" and
            timing["case"] == scene["key"] and timing["sample_intervals"] == count and
            timing["warmup_intervals"] == timing["excluded_intervals"] == 0 and
            timing["owner_fps_acceptance"] is False and timing["screenshot_cost_included"] is False,
            "Live rendering omits original intervals or overstates its evidence scope")
    before, after = timing["before"], timing["after"]
    for boundary in (before, after):
        require(boundary["paused"] is True and boundary["process_enabled"] is False and
                boundary["pending_authoring"] == 0 and boundary["native_edit_pending"] is False,
                "Live rendering competes with autonomous owner advancement or pending authoring")
    expected_before = scene.get("after_support", scene["initial"])["counts"].copy()
    if scene["key"] == "acid-undercut":
        expected_before[12] += 3
    require(census(before["counts"], len(expected_before)) == expected_before and
            all(before[key] == scene["initial"][key] for key in ("tick", "physics_step", "native_instance_id")) and
            all(after[key] == scene["final"][key] for key in ("tick", "physics_step", "native_instance_id", "counts")),
            "Live rendering is not bound to the registered actual source/final material frontiers")
    require(timing["display_before"] == timing["display_after"] == capture["display"],
            "Live-rendered viewport changes or differs from actual captured pixels")
    integer(timing["max_fps"], "configured live maximum FPS", 0, 100000)
    integer(timing["vsync_mode"], "actual live VSync mode", 0, 3)
    require(type(timing["low_processor_usage_mode"]) is bool, "Missing live low-processor configuration")
    frames, anchor = timing["frames"], timing["anchor"]
    require(len(frames) == count, "Live rendering omits original continuation intervals")
    process = integer(anchor["process_frame"], "live anchor process frame", 1, 1 << 40)
    drawn = integer(anchor["drawn_frame"], "live anchor rendered frame", 1, 1 << 40)
    previous = integer(anchor["post_draw_usec"], "live anchor timestamp", 1, 1 << 53)
    sampled = {"owner_call_elapsed_us": [], "presentation_call_elapsed_us": [],
               "process_to_post_draw_us": [], "post_draw_spacing_us": []}
    for index, frame in enumerate(frames):
        phase = scene["key"]
        if phase == "timber-workshop":
            phase += "-phase-" + str(next(bound for bound in (16,32,64,120) if index < bound))
        require(frame["index"] == index and frame["phase"] == phase and frame["accepted"] is True and
                frame["process_frame"] == process+index+1 and frame["drawn_frame"] == drawn+index+1,
                "Live native interval/rendered-frame population is incomplete, refused or reordered")
        require(frame["tick_before"] == before["tick"]+index and
                frame["tick_after"] == frame["published_tick"] == before["tick"]+index+1 and
                frame["physics_before"] == before["physics_step"]+index*scene["segments"] and
                frame["physics_after"] == before["physics_step"]+(index+1)*scene["segments"],
                "Live presentation is stale or changes the original native/mechanical step counts")
        started, stepped, presenting, presented, completed = [
            integer(frame[key], "actual live timestamp", 1, 1 << 53) for key in
            ("started_usec", "stepped_usec", "presentation_started_usec", "presented_usec", "post_draw_usec")]
        require(previous <= started <= stepped <= presenting <= presented <= completed and completed > previous,
                "Live rendered call/notification timestamps are not ordered")
        sampled["owner_call_elapsed_us"].append(stepped-started)
        sampled["presentation_call_elapsed_us"].append(presented-presenting)
        sampled["process_to_post_draw_us"].append(completed-started)
        sampled["post_draw_spacing_us"].append(completed-previous)
        previous = completed
    return {"case": scene["key"], "population_status": "PASS", "sample_intervals": count,
            "excluded_intervals": 0, "warmup_intervals": 0,
            "native_intervals": after["tick"]-before["tick"],
            "selected_mechanical_steps": after["physics_step"]-before["physics_step"],
            "rendered_pixels": capture["display"]["rendered_viewport_pixels"],
            "statistics": {name: timing_distribution(values, count) for name, values in sampled.items()},
            "percentile_method": f"Nearest rank over all {count} original consecutive intervals; integer microseconds",
            "measurement_clock": "Monotonic wall elapsed; scheduling/preemption included; CPU cycles unmeasured",
            "spacing_scope": "Includes fixed qualification observations between Timber phases",
            "completion_boundary": "RenderingServer.frame_post_draw; not a GPU fence or physical display scanout",
            "max_fps": timing["max_fps"], "vsync_mode": timing["vsync_mode"],
            "low_processor_usage_mode": timing["low_processor_usage_mode"],
            "performance_acceptance": "NOT_EVALUATED", "physical_owner_fps": "NOT_RUN"}


def view_controls(report, first_scene):
    view = report["view_controls"]
    require(view["before"] == view["after"] and view["before"]["tick"] == first_scene["final"]["tick"]
            and view["before"]["counts"] == first_scene["final"]["counts"]
            and view["before"]["full_payloads"] == first_scene["final"]["full"]
            and view["before"]["paused"] is True and view["before"]["process_enabled"] is False
            and view["before"]["pending_authoring"] == 0 and view["before"]["native_edit_pending"] is False,
            "Focus view changes material, mechanical geometry, time or owner custody")
    require(view["extent"] == [512, 256] and view["restored_zoom"] == 1
            and view["restored_origin"] == view["default_origin"] and view["restored_scale"] == view["default_scale"],
            "Whole-World view does not restore the original native extent and coordinate map")
    clip = vector(view["clip"], 4, "World clipping rectangle")
    scale = float(view["default_scale"])
    require(clip[:2] == view["default_origin"] and clip[2:] == [512 * scale, 256 * scale]
            and view["detail_position"] == [clip[0] + clip[2] + 32, clip[1]],
            "Default view or adjacent inspector geometry differs")
    require([row["zoom"] for row in view["cases"]] == [2, 4], "Focus view population changed")
    for row in view["cases"]:
        require(row["clip"] == clip and row["clip_enabled"] is True
                and row["content_global_transform"] == [1, 0, 0, 1, 0, 0]
                and row["detail_position"] == view["detail_position"] and row["scale"] == scale * row["zoom"],
                "Focus view moves the clipping container, inspector or global material mapping")
        origin = vector(row["origin"], 2, "focused origin")
        screen = vector(row["screen_point"], 2, "focused selected cell")
        body = next((body for body in view["before"]["full_payloads"] if body["id"] == row["selected_id"]), None)
        require(body is not None, "Focused material source is absent")
        index = integer(row["selected_local_index"], "focused occupied local index", 0, len(body["roles"]) - 1)
        require(body["roles"][index] == 1 and row["selected_local_point"] == [index % body["width"] + .5, index // body["width"] + .5]
                and row["hit"]["id"] == int(body["id"]) and row["hit"]["cell"] == index
                and row["inspection"]["representation"] == "full" and row["inspection"]["local_index"] == index,
                "Focused picking does not resolve the same exact occupied material cell")
        # Independent inversion yields a discrete cell index. No motion tolerance
        # is introduced; fixture samples are the centres of occupied cells.
        dx = (screen[0] - origin[0]) / row["scale"] - body["position"][0]
        dy = (screen[1] - origin[1]) / row["scale"] - body["position"][1]
        cosine, sine = math.cos(body["rotation"]), math.sin(body["rotation"])
        local = [math.floor(cosine * dx + sine * dy), math.floor(-sine * dx + cosine * dy)]
        require(local == [index % body["width"], index // body["width"]], "Focused screen coordinate selects another cell")
        hidden = vector(row["hidden_screen"], 2, "hidden screen input")
        hidden_cell = [math.floor((hidden[i] - origin[i]) / row["scale"]) for i in range(2)]
        require(hidden[0] > clip[0] + clip[2] and hidden_cell == row["hidden_world_cell"]
                and 0 <= hidden_cell[0] < 512 and 0 <= hidden_cell[1] < 256
                and row["queued_before"] == row["queued_after"] == 0
                and row["hidden_inspection"] == {"ok": False, "reason": "outside_view"},
                "Hidden in-World cell can be painted or inspected through the canvas margin")
    captures = report["view_captures"]
    require(view["rendered_status"] == ("PASS" if captures else "NOT_RUN"), "Unexecuted focus rendering is claimed")
    if report.get("captures"):
        require([item["zoom"] for item in captures] == [2, 4], "Rendered focus view population incomplete")
        dimensions = [report["captures"][0]["width"], report["captures"][0]["height"]]
        for item in captures:
            require(item["saved"] is True and [item["width"], item["height"]] == dimensions
                    and item["display"]["rendered_viewport_pixels"] == dimensions
                    and item["outside_clip_rgba"] == [13, 21, 27, 255], "Rendered focused material escapes its actual clipping margin")
            logical = item["outside_clip_logical"]
            require(logical == [clip[0] + clip[2] + 8, clip[1] + clip[3] / 2]
                    and item["outside_clip_pixel"] == [math.floor(logical[i] * dimensions[i] / [1920, 1080][i]) for i in range(2)],
                    "Clipping pixel observation is not bound to the actual rendered viewport")
    else:
        require(not captures, "Focus capture cannot be detached from its actual gallery campaign")
    return {"input_and_custody": "PASS", "rendered_clipping": view["rendered_status"], "zoom_population": [2, 4],
            "world_extent": [512, 256], "owner_resolution_acceptance": "NOT_RUN"}


def acid_control(row, initial, final, slots):
    """Reconcile the sealed inlets independently of gallery motion qualification."""
    require(row["reagent_queue"].get("accepted") is True and row["reagent_queue"]["queued_cells"] == 3 and
            row["reagent_repeat_refusal"].get("accepted") is False, "Native Acid source/occupied-inlet refusal missing")
    require(len(native_cells(row["reagent_readback"], 12)) == 3 and
            all(cell["actual"]["state_a"] == 255 and cell["actual"]["state_b"] == 0
                and cell["actual"]["temperature"] == 200 for cell in row["reagent_readback"]),
            "Acid charge payload changed")
    expected = initial["counts"].copy()
    expected[12] += 3
    losses = []
    for material in (7, 43, 62):
        loss = initial["counts"][material] - final["counts"][material]
        require(integer(row["observed_corrosion_losses"][str(material)], "recorded corrosion", 0, 99) == loss,
                "Actual independent material corrosion missing or inconsistent")
        require(row["final"]["accounting"]["destroyed"][material] - row["initial"]["accounting"]["destroyed"][material] == loss,
                "Chemical material sink is not attributed to the native reaction")
        expected[material] -= loss
        losses.append(loss)
    require(final["counts"] == expected and len(final["bodies"]) > len(initial["bodies"]), "Chemical severance failed material census or continuing fragment admission")
    acid = row["final"]["acid"]
    require(len(acid) == 3 and len({tuple(a["position"]) for a in acid}) == 3 and
            all(a["actual"]["owner"] == "World" and a["actual"]["material"] == 12 for a in acid),
            "Complete direct native Acid inventory missing")
    if slots in (318, 329):
        # The three inlets are independent. A total alone could hide
        # a debit transferred to the steel bay that stayed intact.
        require(native_cells(row["reagent_readback"], 12) == {(99, 167), (243, 167), (387, 167)},
                "Wrong Acid inlet placement")
        require(losses == [2, 1, 0], "Expected two Wood losses, one RedBrick and intact SteelPlate")
        ordered = sorted(acid, key=lambda cell: cell["position"][0])
        for cell, inlet, loss, cost in zip(ordered, (99, 243, 387), losses, (24, 44, 128)):
            # The three inlet centres are 144 cells apart.
            require(abs(cell["position"][0]-inlet) < 72 and
                    integer(cell["actual"]["state_a"], "Acid strength", 1, 255) == 255 - cost*loss,
                    "Substrate debit or surviving Acid bay changed")
    else:
        require(all(loss > 0 for loss in losses) and
                sum(integer(a["actual"]["state_a"], "Acid strength", 0, 255) for a in acid) == 765 - 24 * sum(losses),
                "Existing native Acid strength debit does not account for material dissolution")


def reduce_report(report):
    require(report.get("schema") == "cybersand.m5.gallery.actual-engine.v1" and
            report.get("ok") is True and report.get("failures") == [] and report.get("retired") is True,
            "Actual gallery execution failed or did not retire")
    require(report.get("canonical_405_matched_cases") == "NOT_RUN", "Gallery launders original trajectory qualification")
    catalogue = report["native_catalogue"]
    slots = integer(catalogue["allocated_slots"], "actual loaded catalogue allocation", 11, 318)
    require(slots <= 256 or slots in (318, 329), "Unregistered wide gallery catalogue")
    width = 512 if slots in (318, 329) else 256
    require(catalogue["schema_version"] == 1 and len(catalogue["materials"]) == slots and
            [material["id"] for material in catalogue["materials"]] == list(range(slots)) and
            catalogue["materials"][10]["valid"] is False, "Actual loaded material identities or reserved slot changed")
    for entry in catalogue["materials"]:
        require(isinstance(entry["rgba"], list) and len(entry["rgba"]) == 4 and
                all(integer(value, "native catalogue colour byte", 0, 255) == value for value in entry["rgba"]),
                "Incomplete actual native material palette")
    for material in (1,2,3,4,6,7,8,12,43,62):
        require(catalogue["materials"][material]["valid"] is True, "An authored material is absent from the loaded catalogue")
    def read_observation(value):
        return observe(value, slots)
    rows = report["records"]
    live_requested = report.get("live_rendering_requested", False)
    require(type(live_requested) is bool and (not live_requested or
            (report.get("display") != "headless" and len(report.get("captures", [])) == len(SCENES))),
            "Live rendering has no complete actual graphical capture population")
    require(live_requested or all("live_rendered_timing" not in row for row in rows),
            "Unexpected live intervals are hidden by an unrequested execution mode")
    expected_ids = ["M5-R2-gallery-" + s[0] + "-v1" for s in SCENES] + ["M5-R2-gallery-material-tools-v1"]
    require([row["case_id"] for row in rows] == expected_ids, "Incomplete or replaced registered gallery population")
    worlds = set()
    summaries = []
    numerical_differences = []
    for row, (key, population, workers, authored, removed, environment) in zip(rows, SCENES):
        layout(row["layout"])
        require(row["key"] == key and row["expected_bodies"] == population and row["workers_requested"] == workers
                and row["environment"] == environment and row["segments"] == 4 and row["continued"] is True,
                "Registered scene/configuration/continuation changed")
        initial, final = read_observation(row["initial"]), read_observation(row["final"])
        displayed = row["presented_material_census"]
        require(displayed.startswith("MATERIAL CENSUS · ALL OWNERS\n") and
                f"Wall {final['counts'][1]}" in displayed, "Native support census is absent from the presentation")
        for material, name in ((43,"RedBrick"),(7,"Wood"),(62,"SteelPlate"),(3,"Water"),(2,"Sand"),
                               (12,"Acid"),(8,"Lava"),(6,"Fire"),(4,"Smoke")):
            if final["counts"][material] > 0:
                require(f"{name} {final['counts'][material]}" in displayed,
                        "Presented environmental material count differs from exact completed custody")
        for phase, observed in (("initial", initial), ("final", final)):
            numerical_differences.extend({"scene": key, "phase": phase, **difference} for difference in observed["raw_motion_differences"])
        require(initial["identity"] not in worlds and initial["identity"] == final["identity"], "Gallery reused or replaced an active World")
        worlds.add(initial["identity"])
        if slots in (318, 329) and environment == "acid":
            # Each cantilever has a 9x12 weight, a 7x7 arm and a three-cell neck.
            authored = {1: 3878, 7: 160, 43: 160, 62: 160}
        expected = [authored.get(i, 0) for i in range(width)]
        require(initial["counts"] == expected and len(initial["bodies"]) == population, "Authored scene exact input population changed")
        require(row["authored_receipt"].get("accepted") is True and row["authored_receipt"]["key"] == key,
                "No actual scene authoring receipt")
        intervals = 180 if environment == "acid" else 120
        require(row["intervals"] == intervals and final["tick"] == initial["tick"] + intervals and
                row["final"]["physics_step"] == row["initial"]["physics_step"] + intervals * 4,
                "Skipped or duplicated native/mechanical continuation")
        require(row["native_edit_pending"] is False and row["material_fault"] == "", "Unacknowledged owner work hidden by scene")
        observed_workers = integer(row["final"]["wave"]["workers_observed"], "participating workers", 1, workers)
        require(row["final"]["wave"]["workers_requested"] == workers, "Configured and observed native workers confused")
        if removed:
            before = native_cells(row["support_before"], 1)
            after = native_cells(row["support_after"], 0)
            require(before == after and len(before) == removed, "Incomplete exact support erasure")
            queued = row["support_queue"]
            require(queued.get("accepted") is True and queued["committed"] is False and
                    queued["queued_cells"] == removed, "Preparation falsely claims material commitment")
            expected[1] -= removed
            observed = read_observation(row["after_support"])
            require(observed["identity"] == initial["identity"] and observed["tick"] == initial["tick"]
                    and observed["counts"] == expected, "Support action mutates other material or advances time")
            refusal = row["support_repeat_refusal"]
            require(refusal.get("accepted") is False and refusal["reason"] == "marked_support_changed", "Stale marker can erase replacement matter")
        if environment == "acid":
            acid_control(row, initial, final, slots)
        elif environment == "thermal":
            require(final["counts"][7] == 1956 and len(final["bodies"]) == 9 and
                    row["final"]["accounting"]["destroyed"][7] - row["initial"]["accounting"]["destroyed"][7] == 3,
                    "Actual thermal joints did not burn away and create continuing fragments")
            require(row["final"]["accounting"]["authored_destroyed"] == row["initial"]["accounting"]["authored_destroyed"]
                    and row["final"]["accounting"]["authored_created"] == row["initial"]["accounting"]["authored_created"],
                    "Thermal failure substituted authored erasure or fresh material for combustion")
            require(all(final["counts"][m] == initial["counts"][m] for m in (1, 43, 62)), "Thermal failure destroys inert loads or footings")
            require(row["final"]["accounting"]["created"][6] > row["initial"]["accounting"]["created"][6],
                    "Existing Wood emission produced no actual Fire")
            phases = row["thermal_phases"]
            require([phase["interval"] for phase in phases] == [16, 32, 64, 120], "Thermal continuing phases incomplete")
            for phase in phases:
                current = read_observation(phase["observation"])
                numerical_differences.extend({"scene": key, "phase": phase["interval"], **difference}
                                             for difference in current["raw_motion_differences"])
                require(current["identity"] == initial["identity"] and current["tick"] == initial["tick"] + phase["interval"]
                        and phase["observation"]["physics_step"] == row["initial"]["physics_step"] + phase["interval"] * 4,
                        "Thermal phase replaced the World or skipped completed time")
            require(current == final and phases[-1]["observation"]["physical"] == row["final"]["physical"],
                    "Thermal final does not match its completed phase")
            hot = row["hot_joint_inspections"]
            require(len(hot) == 3 and len({h["source_id"] for h in hot}) == 3 and
                    [h["world_cell"] for h in hot] == [[54,159],[198,159],[342,159]], "Missing independent authored hot joints")
            for inspected in hot:
                identity = digest_value(inspected["source_id"])
                body, after = initial["bodies"][identity], final["bodies"][identity]
                cell = integer(inspected["local_index"], "thermal joint index", 0, len(body["roles"]) - 1)
                require(inspected["representation"] == "full" and inspected["owns_material"] is False and
                        inspected["tick"] == initial["tick"] and inspected["native_instance_id"] == row["initial"]["native_instance_id"] and
                        body["roles"][cell] == 1 and body["materials"][cell] == 7 and body["states_a"][cell] == 0 and
                        body["states_b"][cell] == 16 and body["temperature"][cell] == 650,
                        "Thermal joint bypasses actual retained native payload")
                require(inspected["payload"]["state_b"] == 16 and inspected["payload"]["temperature"] == 650 and
                        body["materials"].count(7) == 653 and after["materials"].count(7) == 544 and
                        digest_value(after["geometry_revision"]) > digest_value(body["geometry_revision"]),
                        "Thermal parent did not install changed exact structural geometry")
            children = set(final["bodies"]) - set(initial["bodies"])
            require(len(children) == 3 and all(final["bodies"][identity]["materials"].count(7) == 108 for identity in children),
                    "Burned supports did not create all three material-preserving Wood platforms")
            loads = [identity for identity, body in initial["bodies"].items() if body["materials"].count(7) == 0]
            actual = {digest_value(body["id"]): body for body in row["final"]["physical"]}
            require(len(loads) == 3 and all(final["bodies"][identity]["position"][1] > 162 and actual[identity]["position"][1] > 162
                                          for identity in loads), "Supported loads did not physically fall below their authored upper shelf")
        else:
            for material in (1, 2, 7, 43, 62):
                require(final["counts"][material] == expected[material], "Nonreactive material conservation changed")
            require(any(identity in final["bodies"] and (body["position"] != final["bodies"][identity]["position"] or
                        body["rotation"] != final["bodies"][identity]["rotation"]) for identity, body in initial["bodies"].items()),
                    "Authored gravity scene never moved")
        if environment == "water":
            require(initial["water"] == final["water"] == 19128 * 255, "Closed Water quantity lost or duplicated")
            contacts = row["final"]["water_contacts"]
            require(row["initial"]["water_contacts"] == [] and 0 < len(contacts) <= 64, "Actual later native Water contact absent")
            for contact in contacts:
                body = final["bodies"][digest_value(contact["body_id"])]
                cell = integer(contact["local_cell"], "contact coherent cell", 0, len(body["roles"]) - 1)
                require(body["roles"][cell] == 1 and contact["actual_water"]["material"] == 3, "Water contact is not between actual materials")
                a, b = contact["structural_world_cell"], contact["native_water_cell"]
                require(abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1, "Water contact is not a native boundary neighbour")
        if key == "industrial-demolition":
            selected = row["occupied_selection"]
            require(selected["empty"] == {} and selected["frame"] and selected["empty_mask"] == 0
                    and selected["empty_native"]["material"] == 0, "Frame hole falsely selects material")
        summaries.append({"scene": key, "initial_bodies": population, "final_bodies": len(final["bodies"]),
                          "native_intervals": intervals, "workers_configured": workers,
                          "workers_observed": observed_workers, "removed_native_support_cells": removed,
                          "outside_viewport_material": {str(material): count for material, count in enumerate(final["outside_viewport_counts"]) if count},
                          "environment": environment, "status": "PASS"})
    tools = rows[-1]
    layout(tools["expanded_layout"], expanded=True)
    require(tools["tool_readback"][0]["stored_material"] == 1 and tools["tool_readback"][1]["stored_material"] == 3
            and tools["tool_readback"][1]["actual"]["state_a"] == 255 and tools["tool_readback"][2]["stored_material"] == 8
            and tools["tool_readback"][2]["actual"]["temperature"] == 1200, "Environmental authoring payload changed")
    inspections = tools["native_inspection"]
    require(len(inspections) == 3, "Missing direct native environmental inspection")
    authored_tools = census(tools["initial"]["counts"], width)
    authored_tools[1] += 15
    authored_tools[3] += 1
    authored_tools[8] += 1
    for inspection, direct in zip(inspections, tools["tool_readback"]):
        observed = inspection["observation"]
        payload = observed["payload"]
        require(observed.get("ok") is True and observed["representation"] == "native" and
                observed["owns_material"] is False and observed["native_instance_id"] == tools["initial"]["native_instance_id"]
                and observed["world_cell"] == direct["position"] and observed["tick"] == tools["initial"]["tick"],
                "Native material inspector changes custody, position or frontier")
        require(inspection["direct"] == observed["native_readback"] == direct["actual"] and
                all(payload[key] == direct["actual"][key] for key in ("material", "state_a", "state_b", "temperature")) and
                payload["material_name"] == direct["actual"]["material_name"], "Native inspector misreports material state")
        require(census(inspection["before"], width) == census(inspection["after"], width) == authored_tools,
                "Material inspection alters actual native/coherent inventory")
    ignited, retained, continued = (read_observation(tools[k]) for k in ("ignited", "after_stateful_refusal", "thermal_after"))
    require(ignited["identity"] == retained["identity"] == continued["identity"] and
            tools["stateful_transfer"].get("accepted") is False and tools["stateful_transfer"].get("ok") is False
            and ignited["counts"] == retained["counts"], "Unsupported thermal transfer loses material or replaces World")
    burning = sum(b["states_b"][i] for b in ignited["bodies"].values() for i, m in enumerate(b["materials"]) if m == 7)
    later = sum(b["states_b"][i] for b in continued["bodies"].values() for i, m in enumerate(b["materials"]) if m == 7)
    require(burning > 0 and 0 < later < burning and tools["thermal_continued"] is True
            and continued["tick"] == retained["tick"] + 24, "Refused stateful material does not continue its real combustion state")
    inspected = tools["burning_inspection"]
    source = ignited["bodies"][digest_value(inspected["source_id"])]
    cell = integer(inspected["local_index"], "inspected coherent cell", 0, len(source["roles"]) - 1)
    require(inspected.get("ok") is True and inspected["representation"] == "full" and inspected["owns_material"] is False
            and inspected["generation"] == source["generation"] and inspected["material_revision"] == source["material_revision"]
            and inspected["geometry_revision"] == source["geometry_revision"] and inspected["tick"] == ignited["tick"]
            and inspected["native_instance_id"] == tools["ignited"]["native_instance_id"]
            and inspected["local_cell"] == [cell % source["width"], cell // source["width"]] and source["roles"][cell] == 1,
            "Burning full-cell inspector uses stale or unoccupied geometry")
    require(all(inspected["payload"][key] == source[values][cell] for key, values in
                (("material", "materials"), ("state_a", "states_a"), ("state_b", "states_b"), ("temperature", "temperature")))
            and inspected["payload"]["material"] == 7 and inspected["payload"]["state_b"] > 0,
            "Burning full-cell inspection discards retained native state")
    compact = tools["compact_inspection"]
    inspected = compact["observation"]
    atom = next((atom for atom in compact["inventory"] if atom["local_index"] == inspected["local_index"]), None)
    require(atom is not None and compact["receipt"].get("accepted") is True and len(compact["inventory"]) == 25
            and inspected.get("ok") is True and inspected["representation"] == "compact" and inspected["owns_material"] is False
            and inspected["generation"] == compact["destination_generation"] and inspected["slot"] == compact["slot"] == 0,
            "Compact inspector aliases a parent hole, different generation or empty slot")
    require(all(inspected["payload"][key] == atom[key] for key in ("material", "state_a", "state_b", "temperature"))
            and inspected["payload"]["material"] == 43 and inspected["payload"]["temperature"] == 200
            and inspected["payload"]["state_a"] == inspected["payload"]["state_b"] == 0
            and compact["stored_inspection"] == inspected, "Returned compact inspection aliases retained material state")
    expected_compact = [0] * width
    expected_compact[1], expected_compact[43] = 2048, 815
    require(census(compact["before"], width) == census(compact["after"], width) == expected_compact,
            "Compact inspection changes the complete material census")
    require(compact["rendered_rgba"] == compact["native_full_pixel_rgba"] == catalogue["materials"][43]["rgba"],
            "Compact material display changes the native ambient colour during representation transfer")
    refused_states = tools["authored_state_refusals"]
    require([item["case"] for item in refused_states] == ["outside_part", "burn_overflow", "repeated_override"],
            "Authored thermal state refusal population changed")
    for item in refused_states:
        require(item["receipt"].get("accepted") is False and item["receipt"]["reason"] == "invalid_authored_recipe"
                and item["receipt"]["errors"] and census(item["before"], width) == census(item["after"], width) == expected_compact
                and item["tick_before"] == item["tick_after"] == compact["observation"]["tick"]
                and item["native_instance_id"] == compact["observation"]["native_instance_id"],
                "Invalid authored state writes material, advances time or replaces the World")
    captures = report.get("captures", [])
    focus = view_controls(report, rows[0])
    frame_timings = []
    live_timings = []
    if captures:
        require([capture["case"] for capture in captures] == [scene[0] for scene in SCENES],
                "Rendered gallery population is incomplete or duplicated")
        for capture, row in zip(captures, rows):
            dimensions = [capture["width"], capture["height"]]
            require(capture["saved"] is True and dimensions == capture["display"]["rendered_viewport_pixels"],
                    "Rendered gallery capture was not saved at the observed viewport")
            require((report["platform"] == "Linux" and dimensions == [1920, 1080]) or
                    (report["platform"] == "Windows" and 1024 <= dimensions[0] <= 1920 and 576 <= dimensions[1] <= 1080),
                    "Rendered gallery is outside the platform's reviewed actual-pixel domain")
            captured_layout = dict(row["layout"])
            captured_layout.update({key: capture[key] for key in
                                   ("header_bottom", "world_origin", "world_scale", "detail_position", "detail_size")})
            layout(captured_layout)
            frame_timings.append(rendered_timing(capture, row))
            if live_requested:
                live_timings.append(live_rendered_timing(row, capture))
    return {"schema": "cybersand.m5.gallery.independent-readback.v1", "ok": True,
            "engine": report["engine"], "platform": report["platform"], "scenes": summaries,
            "native_catalogue_slots": slots,"catalogue_198_slot_semantic_coverage": "NOT_RUN",
            "authoring_and_stateful_refusal": "PASS", "actual_assertions": report["checks"],
            "captures": report.get("captures", []), "canonical_405_matched_cases": "NOT_RUN",
            "rendered_frame_timing": frame_timings,
            "rendered_timing_status": "PASS" if frame_timings else "NOT_RUN",
            "live_rendered_timing": live_timings,
            "live_rendered_timing_status": "PASS" if live_timings else "NOT_RUN",
            "view_controls": focus, "view_captures": report["view_captures"],
            "raw_native_backend_differences": numerical_differences,
            "raw_native_backend_comparison": "FAIL" if numerical_differences else "PASS",
            "position_storage_check": "Exact selected binary32 encoding; no empirical epsilon",
            "orientation_storage_check": "Exact periodic orientation; native winding retained; no orientation epsilon",
            "approximate_motion_equivalence": "INCONCLUSIVE",
            "approximate_motion_criterion_admitted": False,
            "scope": "Bounded authored scene input, exact material/resource/clock readback and native environmental interaction"}


def adverse(report):
    def thermal_load_never_falls(changed):
        row = changed["records"][8]
        identity = next(body["id"] for body in row["initial"]["full"] if body["materials"].count(7) == 0)
        for observed in (row["final"], row["thermal_phases"][-1]["observation"]):
            for body in observed["full"] + observed["physical"]:
                if str(body["id"]) == str(identity):
                    body["position"] = [63, 148]
    mutations = {
        "missing_scene": lambda r: r["records"].pop(0),
        "failed_execution": lambda r: r.update(ok=False),
        "unretired_owner": lambda r: r.update(retired=False),
        "trajectory_laundering": lambda r: r.update(canonical_405_matched_cases="PASS"),
        "changed_worker_config": lambda r: r["records"][0].update(workers_requested=6),
        "missing_resource": lambda r: r["records"][0]["initial"]["physical"].pop(),
        "wrong_space": lambda r: r["records"][0]["initial"]["physical"][0].update(space="0"),
        "wrong_orientation": lambda r: r["records"][0]["initial"]["physical"][0].update(rotation=0.125),
        "nonprincipal_backend_orientation": lambda r: r["records"][0]["initial"]["physical"][0].update(rotation=math.tau),
        "nonfinite_orientation": lambda r: r["records"][0]["initial"]["physical"][0].update(rotation=float("nan")),
        "lost_shape": lambda r: r["records"][0]["initial"]["physical"][0]["geometry"].pop(),
        "wrong_geometry": lambda r: r["records"][0]["initial"]["physical"][0]["geometry"][0].update(rectangle=[0,0,1,1]),
        "created_material": lambda r: r["records"][0]["final"]["counts"].__setitem__(43,1),
        "support_not_erased": lambda r: r["records"][0]["support_after"][0].update(stored_material=1),
        "support_refusal_admitted": lambda r: r["records"][0]["support_repeat_refusal"].update(accepted=True),
        "unattributed_corrosion": lambda r: r["records"][5]["final"]["accounting"]["destroyed"].__setitem__(7,0),
        "acid_strength_created": lambda r: r["records"][5]["final"]["acid"][0]["actual"].update(state_a=255),
        "water_lost": lambda r: r["records"][4]["final"].update(water_units=1),
        "water_contact_missing": lambda r: r["records"][4]["final"].update(water_contacts=[]),
        "false_water_contact": lambda r: r["records"][4]["final"]["water_contacts"][0]["actual_water"].update(material=1),
        "replaced_native_world": lambda r: r["records"][0]["final"].update(native_instance_id="1"),
        "wrong_mechanical_time": lambda r: r["records"][0]["final"].update(physics_step=1),
        "partial_intervals": lambda r: r["records"][0].update(intervals=1),
        "hidden_pending_edit": lambda r: r["records"][0].update(native_edit_pending=True),
        "stateful_transfer_admitted": lambda r: r["records"][-1]["stateful_transfer"].update(accepted=True),
        "thermal_inventory_lost": lambda r: r["records"][-1]["after_stateful_refusal"]["counts"].__setitem__(7,1),
        "thermal_time_stalled": lambda r: r["records"][-1]["thermal_after"].update(tick=1),
        "missing_control": lambda r: r["records"][0]["layout"]["controls"].pop(),
        "offscreen_control": lambda r: r["records"][0]["layout"]["controls"][0].update(rectangle=[1900,0,40,30]),
        "clipped_detail_inspector": lambda r: r["records"][0]["layout"].update(detail_size=[1500,600]),
        "collapsed_optional_controls": lambda r: r["records"][-1]["expanded_layout"].update(advanced_visible=False),
        "inspector_owns_material": lambda r: r["records"][-1]["native_inspection"][0]["observation"].update(owns_material=True),
        "inspector_water_state_lost": lambda r: r["records"][-1]["native_inspection"][1]["observation"]["payload"].update(state_a=0),
        "inspector_burning_state_lost": lambda r: r["records"][-1]["burning_inspection"]["payload"].update(state_b=0),
        "inspector_compact_generation_stale": lambda r: r["records"][-1]["compact_inspection"]["observation"].update(generation="9"),
        "inspector_compact_snapshot_alias": lambda r: r["records"][-1]["compact_inspection"]["stored_inspection"]["payload"].update(material=1),
        "compact_palette_drift": lambda r: r["records"][-1]["compact_inspection"].update(rendered_rgba=[183,89,71,255]),
        "focus_material_erased": lambda r: r["view_controls"]["after"]["counts"].__setitem__(43,0),
        "focus_native_extent_changed": lambda r: r["view_controls"].update(extent=[256,128]),
        "focus_original_view_lost": lambda r: r["view_controls"].update(restored_scale=1),
        "focus_clipping_disabled": lambda r: r["view_controls"]["cases"][0].update(clip_enabled=False),
        "focus_wrong_occupied_cell": lambda r: r["view_controls"]["cases"][1]["hit"].update(cell=0),
        "focus_hidden_paint": lambda r: r["view_controls"]["cases"][0].update(queued_after=1),
        "focus_hidden_inspection": lambda r: r["view_controls"]["cases"][0]["hidden_inspection"].update(ok=True),
        "environment_census_hidden": lambda r: r["records"][4].update(presented_material_census="MATERIAL CENSUS · ALL OWNERS\nWall 3806"),
        "thermal_phase_missing": lambda r: r["records"][8]["thermal_phases"].pop(1),
        "thermal_state_laundered": lambda r: r["records"][8]["initial"]["full"][0]["states_b"].__setitem__(
            r["records"][8]["hot_joint_inspections"][0]["local_index"],0),
        "thermal_load_never_falls": thermal_load_never_falls,
        "thermal_fire_unattributed": lambda r: r["records"][8]["final"]["accounting"]["created"].__setitem__(6,0),
        "reaction_ledger_incomplete": lambda r: r["records"][0]["final"]["accounting"]["world_tick_delta"].pop(),
        "physical_pose_stale": lambda r: r["records"][0]["final"]["physical"][0].update(position=[0,0]),
        "invalid_authored_state_admitted": lambda r: r["records"][-1]["authored_state_refusals"][0]["receipt"].update(accepted=True),
        "native_scan_count_mismatch": lambda r: r["records"][0]["final"]["world_scan"]["counts"].__setitem__(43,1),
        "native_scan_stale": lambda r: r["records"][0]["final"]["world_scan"].update(completed_tick=1),
        "resident_scan_incomplete": lambda r: r["records"][0]["final"]["resident_scan"].update(ok=False),
        "outside_native_material_mismatch": lambda r: r["records"][6]["final"]["resident_scan"]["outside_viewport_counts"].__setitem__(
            2,r["records"][6]["final"]["resident_scan"]["outside_viewport_counts"][2]+1),
        "catalogue_invented_capacity": lambda r: r["native_catalogue"].update(allocated_slots=r["native_catalogue"]["allocated_slots"]+1),
        "reserved_identity_reassigned": lambda r: r["native_catalogue"]["materials"][10].update(valid=True),
    }
    if report.get("captures"):
        mutations.update({
            "missing_rendered_scene": lambda r: r["captures"].pop(),
            "unsaved_rendered_scene": lambda r: r["captures"][0].update(saved=False),
            "wrong_rendered_viewport": lambda r: r["captures"][0]["display"].update(rendered_viewport_pixels=[960,540]),
            "missing_rendered_focus": lambda r: r["view_captures"].pop(),
            "rendered_focus_leaks": lambda r: r["view_captures"][0].update(outside_clip_rgba=[163,80,59,255]),
            "rendered_focus_pixel_mismatch": lambda r: r["view_captures"][0].update(outside_clip_pixel=[0,0]),
            "missing_timed_frame": lambda r: r["captures"][0]["rendered_timing"]["frames"].pop(30),
            "sampled_warmup_laundering": lambda r: r["captures"][0]["rendered_timing"]["frames"][29].update(phase="sample"),
            "stale_rendered_counter": lambda r: r["captures"][0]["rendered_timing"]["frames"][30].update(drawn_frame=0),
            "invalid_rendered_clock": lambda r: r["captures"][0]["rendered_timing"]["frames"][30].update(presented_usec=0),
            "advanced_rendered_world": lambda r: r["captures"][0]["rendered_timing"]["after"].update(tick=0),
            "timing_owner_acceptance_laundering": lambda r: r["captures"][0]["rendered_timing"].update(owner_fps_acceptance=True),
        })
    if report.get("live_rendering_requested"):
        mutations.update({
            "hidden_live_execution": lambda r: r.update(live_rendering_requested=False),
            "missing_live_interval": lambda r: r["records"][0]["live_rendered_timing"]["frames"].pop(),
            "extra_live_native_step": lambda r: r["records"][0]["live_rendered_timing"]["frames"][0].update(tick_after=100),
            "stale_live_presentation": lambda r: r["records"][0]["live_rendered_timing"]["frames"][0].update(published_tick=0),
            "missing_live_mechanical_step": lambda r: r["records"][0]["live_rendered_timing"]["frames"][0].update(physics_after=0),
            "missing_live_rendered_frame": lambda r: r["records"][0]["live_rendered_timing"]["frames"][0].update(drawn_frame=0),
            "incorrect_live_source_custody": lambda r: r["records"][0]["live_rendered_timing"]["before"]["counts"].__setitem__(43,0),
            "incorrect_live_owner_timer": lambda r: r["records"][0]["live_rendered_timing"]["frames"][0].update(stepped_usec=0),
            "live_owner_acceptance_laundering": lambda r: r["records"][0]["live_rendered_timing"].update(owner_fps_acceptance=True),
        })
    results = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError, KeyError, TypeError, IndexError):
            results.append({"case": name, "refused": True})
        else:
            raise ValueError("Adverse gallery evidence was accepted: " + name)
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    text = args.input.read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        report = json.loads(text)
    else:
        rows = [json.loads(line.split(MARKER, 1)[1]) for line in text.splitlines() if line.startswith(MARKER)]
        require(len(rows) == 1, "Exactly one actual gallery terminal required")
        require("SCRIPT ERROR:" not in text and "ERROR:" not in text, "Engine diagnostics contain an execution error")
        report = rows[0]
    result = reduce_report(report)
    result["adverse_controls"] = adverse(report)
    encoded = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(encoded, encoding="utf-8")
    else:
        print(encoded, end="")


if __name__ == "__main__":
    main()
