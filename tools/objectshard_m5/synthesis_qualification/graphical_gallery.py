#!/usr/bin/env python3
"""Source-matched Linux/Windows rendered M5 gallery with independent readback.

Linux requires an existing display, for example xvfb-run around this command.
Windows uses the actual engine display. Neither route is owner GPU acceptance.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import struct
import zlib

import build_and_run as campaign
from reduce_scene_gallery import MARKER, SCENES, adverse, reduce_report
import reduce_recut_gallery
import reduce_compact_ui_pump
import reduce_compact_ui_cancel
import reduce_graphical_lifecycle


def png_identity(path, expected=(1920, 1080)):
    """Validate complete PNG framing and every chunk CRC before recording bytes."""
    data = path.read_bytes()
    campaign.require(data[:8] == b"\x89PNG\r\n\x1a\n", "Capture is not a PNG")
    offset, chunks, dimensions, image_bytes = 8, [], None, 0
    while offset < len(data):
        campaign.require(offset + 12 <= len(data), "Truncated capture chunk")
        length = struct.unpack(">I", data[offset:offset + 4])[0]
        end = offset + 12 + length
        campaign.require(end <= len(data), "Truncated capture payload")
        kind, payload = data[offset + 4:offset + 8], data[offset + 8:offset + 8 + length]
        crc = struct.unpack(">I", data[end - 4:end])[0]
        campaign.require(zlib.crc32(kind + payload) & 0xffffffff == crc, "Capture chunk CRC mismatch")
        if not chunks:
            campaign.require(kind == b"IHDR" and length == 13, "Capture has no initial IHDR")
            dimensions = struct.unpack(">II", payload[:8])
        if kind == b"IDAT":
            image_bytes += length
        chunks.append(kind)
        offset = end
        if kind == b"IEND":
            campaign.require(length == 0 and end == len(data), "Capture has data after IEND")
            break
    campaign.require(chunks and chunks[-1] == b"IEND" and image_bytes > 0, "Capture is incomplete")
    campaign.require(dimensions == tuple(expected), "Capture dimensions differ from its actual rendered observation")
    return {"file": path.name, "bytes": len(data), "sha256": campaign.digest(path),
            "width": dimensions[0], "height": dimensions[1]}


def run_recut_gallery(command, out, platform, executable, engine_info):
    capture_directory = out / "recut-gallery-captures"
    capture_directory.mkdir()
    keys = ["CYBERSAND_M5_RECUT_GALLERY_CAPTURE", "LIBGL_ALWAYS_SOFTWARE"]
    prior = {key: os.environ.get(key) for key in keys}
    os.environ[keys[0]] = str(capture_directory)
    if platform == "linux":
        os.environ[keys[1]] = "1"
    label = "actual-" + platform + "-rendered-recut-gallery"
    try:
        process = campaign.qualify.execute(label, command[:-2] + ["--script", "res://tests/test_object_shard_m5_recut_gallery.gd"],
                                           out, 300, reduce_recut_gallery.MARKER.strip(), cwd=campaign.ROOT)
    finally:
        for key, value in prior.items():
            os.environ.pop(key, None) if value is None else os.environ.__setitem__(key, value)
    campaign.require(process["status"] == "pass", "Actual appended recut gallery failed; process receipt/log retained")
    terminal = campaign.terminal((out / (label + ".log")).read_text(encoding="utf-8"), reduce_recut_gallery.MARKER.strip())
    campaign.require(terminal["engine_version_info"] == engine_info and terminal["platform"].lower() == platform
                     and terminal["display"] not in ["", "headless"] and Path(terminal["executable_path"]).resolve() == executable
                     and Path(terminal["project_path"]).resolve() == (campaign.ROOT / "godot").resolve(),
                     "Recut graphical process differs from the qualified engine/project")
    reduction = reduce_recut_gallery.reduce_report(terminal)
    reduction["adverse_controls"] = reduce_recut_gallery.adverse(terminal)
    campaign.write(out / "independent-recut-gallery.json", reduction)
    actual = []
    campaign.require([item["case"] for item in terminal["captures"]] == reduce_recut_gallery.CAPTURES,
                     "All six actual recut stages must be captured")
    for item in terminal["captures"]:
        path = Path(item["path"]).resolve()
        observed = item["display"]
        dimensions = [item["width"], item["height"]]
        campaign.require(path.parent == capture_directory and path.name == "m5-recut-gallery-" + item["case"] + ".png"
                         and item["saved"] is True, "Recut capture path is unregistered")
        campaign.require(dimensions == observed["rendered_viewport_pixels"] and observed["configured_target"] == [1920, 1080]
                         and observed["logical_size"] == [1920, 1080]
                         and all(0 < dimensions[i] <= observed["window_pixels"][i] for i in range(2)),
                         "Recut capture/window observations disagree")
        campaign.require(dimensions == [1920, 1080] if platform == "linux" else
                         1024 <= dimensions[0] <= 1920 and 576 <= dimensions[1] <= 1080,
                         "Recut viewport is outside the qualified actual-pixel domain")
        row = png_identity(path, dimensions)
        row.update(case=item["case"], display_observation=observed)
        actual.append(row)
    campaign.require(len({item["sha256"] for item in actual}) == 6
                     and {path.name for path in capture_directory.iterdir()} == {item["file"] for item in actual},
                     "Recut captures repeat rendered bytes or include unregistered files")
    return {"status": "PASS", "process": process, "captures": actual, "independent": reduction,
            "independent_sha256": campaign.digest(out / "independent-recut-gallery.json"),
            "target_resolution_exercised": all((item["width"], item["height"]) == (1920, 1080) for item in actual)}


def run_compact_ui_pump(command, out, platform, executable, engine_info):
    captures = out / "compact-ui-pump-captures"
    captures.mkdir()
    keys = ["CYBERSAND_M5_COMPACT_UI_PUMP_CAPTURE", "LIBGL_ALWAYS_SOFTWARE"]
    prior = {key: os.environ.get(key) for key in keys}
    os.environ[keys[0]] = str(captures)
    if platform == "linux":
        os.environ[keys[1]] = "1"
    label = "actual-" + platform + "-rendered-compact-ui-pump"
    try:
        process = campaign.qualify.execute(label, command[:-2] + ["--script", "res://tests/test_object_shard_m5_compact_ui_pump.gd"],
                                           out, 300, reduce_compact_ui_pump.MARKER.strip(), cwd=campaign.ROOT)
    finally:
        for key, value in prior.items():
            os.environ.pop(key, None) if value is None else os.environ.__setitem__(key, value)
    campaign.require(process["status"] == "pass", "Actual rendered compact UI pump failed; process receipt/log retained")
    terminal = campaign.terminal((out / (label + ".log")).read_text(encoding="utf-8"), reduce_compact_ui_pump.MARKER.strip())
    campaign.require(terminal["engine_version_info"] == engine_info and terminal["platform"].lower() == platform
                     and terminal["display"] not in ["", "headless"] and terminal["renderer"] == "gl_compatibility"
                     and Path(terminal["executable_path"]).resolve() == executable
                     and Path(terminal["project_path"]).resolve() == (campaign.ROOT / "godot").resolve()
                     and terminal["rendering_requested"] is True,
                     "Compact UI graphical process differs from the qualified engine/project/display request")
    reduction = reduce_compact_ui_pump.reduce_report(terminal)
    reduction["adverse_controls"] = reduce_compact_ui_pump.adverse(terminal)
    campaign.write(out / "independent-compact-ui-pump.json", reduction)
    campaign.require(reduction["rendered_frame_completion"] == "PASS"
                     and [item["case"] for item in terminal["captures"]] == reduce_compact_ui_pump.CAPTURES,
                     "All five exact compact UI stages and bounded rendered completions required")
    actual = []
    for item in terminal["captures"]:
        path = Path(item["path"]).resolve()
        dimensions = item["display"]["rendered_viewport_pixels"]
        campaign.require(path.parent == captures and path.name == "m5-compact-ui-pump-" + item["case"] + ".png"
                         and item["saved"] is True, "Compact UI capture path is unregistered")
        campaign.require(dimensions == [1920, 1080] if platform == "linux" else
                         1024 <= dimensions[0] <= 1920 and 576 <= dimensions[1] <= 1080,
                         "Compact UI viewport is outside the qualified actual-pixel domain")
        row = png_identity(path, dimensions)
        row.update(case=item["case"], display_observation=item["display"], phase=item["before"]["split"]["phase"],
                   owner_pending=item["before"]["pending"], process_frame=item["process_frame"])
        actual.append(row)
    # The two independently rendered completed fixtures have the same authored
    # geometry and may legitimately produce identical pixels. Their distinct
    # process-frame/World receipts establish execution, without editing images.
    campaign.require(len({item["sha256"] for item in actual[:4]}) == 4
                     and {path.name for path in captures.iterdir()} == {item["file"] for item in actual},
                     "Distinct pending/refusal UI stages repeat bytes or include unregistered files")
    return {"status":"PASS", "process":process, "captures":actual, "independent":reduction,
            "independent_sha256":campaign.digest(out / "independent-compact-ui-pump.json"),
            "completed_cases_same_pixels":actual[2]["sha256"]==actual[4]["sha256"],
            "target_resolution_exercised":all((item["width"],item["height"])==(1920,1080) for item in actual)}


def run_compact_ui_cancel(command, out, platform, executable, engine_info):
    captures = out / "compact-ui-cancel-captures"
    captures.mkdir()
    keys = ["CYBERSAND_M5_COMPACT_UI_CANCEL_CAPTURE", "LIBGL_ALWAYS_SOFTWARE"]
    prior = {key: os.environ.get(key) for key in keys}
    os.environ[keys[0]] = str(captures)
    if platform == "linux":
        os.environ[keys[1]] = "1"
    label = "actual-" + platform + "-rendered-compact-ui-cancel"
    try:
        process = campaign.qualify.execute(label, command[:-2] + ["--script", "res://tests/test_object_shard_m5_compact_ui_cancel.gd"],
                                           out, 300, reduce_compact_ui_cancel.MARKER.strip(), cwd=campaign.ROOT)
    finally:
        for key, value in prior.items():
            os.environ.pop(key, None) if value is None else os.environ.__setitem__(key, value)
    campaign.require(process["status"] == "pass", "Actual rendered compact cancellation failed; process receipt/log retained")
    terminal = campaign.terminal((out / (label + ".log")).read_text(encoding="utf-8"), reduce_compact_ui_cancel.MARKER.strip())
    campaign.require(terminal["engine_version_info"] == engine_info and terminal["platform"].lower() == platform
                     and terminal["display"] not in ["", "headless"] and terminal["renderer"] == "gl_compatibility"
                     and Path(terminal["executable_path"]).resolve() == executable
                     and Path(terminal["project_path"]).resolve() == (campaign.ROOT / "godot").resolve()
                     and terminal["rendering_requested"] is True,
                     "Cancellation graphical process differs from the qualified engine/project/display request")
    reduction = reduce_compact_ui_cancel.reduce_report(terminal)
    reduction["adverse_controls"] = reduce_compact_ui_cancel.adverse(terminal)
    campaign.write(out / "independent-compact-ui-cancel.json", reduction)
    campaign.require(reduction["rendered"]["status"] == "PASS"
                     and [item["case"] for item in terminal["captures"]] == reduce_compact_ui_cancel.CAPTURES,
                     "All six actual cancellation, cleanup and refusal stages are required")
    actual = []
    for item in terminal["captures"]:
        path = Path(item["path"]).resolve()
        observed = item["display"]
        dimensions = [item["width"], item["height"]]
        campaign.require(path.parent == captures and path.name == "m5-compact-ui-cancel-" + item["case"] + ".png"
                         and item["saved"] is True, "Cancellation capture path is unregistered")
        campaign.require(dimensions == observed["rendered_viewport_pixels"] and observed["configured_target"] == [1920, 1080]
                         and observed["logical_size"] == [1920, 1080]
                         and all(0 < dimensions[i] <= observed["window_pixels"][i] for i in range(2)),
                         "Cancellation capture/window observation dimensions disagree")
        campaign.require(dimensions == [1920, 1080] if platform == "linux" else
                         1024 <= dimensions[0] <= 1920 and 576 <= dimensions[1] <= 1080,
                         "Cancellation viewport is outside the qualified actual-pixel domain")
        state = reduce_compact_ui_cancel.authority(item["before"])
        row = png_identity(path, dimensions)
        row.update(case=item["case"], display_observation=observed, phase=state["split"]["phase"],
                   owner_pending=state["pending"], process_frame=item["process_frame"])
        actual.append(row)
    # Prepared and Reserved cancellation can render identical returned material.
    # Their separate process-frame and physical retirement receipts prove the
    # distinct executions without imposing an artificial pixel difference.
    campaign.require({path.name for path in captures.iterdir()} == {item["file"] for item in actual},
                     "Unregistered cancellation captures appeared in the evidence directory")
    return {"status":"PASS", "process":process, "captures":actual, "independent":reduction,
            "independent_sha256":campaign.digest(out / "independent-compact-ui-cancel.json"),
            "target_resolution_exercised":all((item["width"],item["height"])==(1920,1080) for item in actual)}


def run_graphical_lifecycle(command, out, platform, executable, engine_info):
    captures = out / "graphical-lifecycle-captures"
    captures.mkdir()
    keys = ["CYBERSAND_M5_GRAPHICAL_LIFECYCLE_CAPTURE", "LIBGL_ALWAYS_SOFTWARE"]
    prior = {key: os.environ.get(key) for key in keys}
    os.environ[keys[0]] = str(captures)
    if platform == "linux":
        os.environ[keys[1]] = "1"
    label = "actual-" + platform + "-rendered-graphical-lifecycle"
    try:
        process = campaign.qualify.execute(label, command[:-2] + ["--script", "res://tests/test_object_shard_m5_graphical_lifecycle.gd"],
                                           out, 300, reduce_graphical_lifecycle.MARKER.strip(), cwd=campaign.ROOT)
    finally:
        for key, value in prior.items():
            os.environ.pop(key, None) if value is None else os.environ.__setitem__(key, value)
    campaign.require(process["status"] == "pass", "Actual rendered natural lifecycle failed; process receipt/log retained")
    terminal = campaign.terminal((out / (label + ".log")).read_text(encoding="utf-8"), reduce_graphical_lifecycle.MARKER.strip())
    campaign.require(terminal["engine_version_info"] == engine_info and terminal["platform"].lower() == platform
                     and terminal["display"] not in ["", "headless"] and terminal["renderer"] == "gl_compatibility"
                     and Path(terminal["executable_path"]).resolve() == executable
                     and Path(terminal["project_path"]).resolve() == (campaign.ROOT / "godot").resolve()
                     and terminal["rendering_requested"] is True,
                     "Natural lifecycle differs from the qualified engine/project/display request")
    reduction = reduce_graphical_lifecycle.reduce_report(terminal)
    reduction["adverse_controls"] = reduce_graphical_lifecycle.adverse(terminal)
    campaign.write(out / "independent-graphical-lifecycle.json", reduction)
    campaign.require(reduction["actual_rendering"] == "PASS" and
                     [row["case"] for row in terminal["captures"]] == reduce_graphical_lifecycle.CAPTURES,
                     "All nine actual natural lifecycle stages are required")
    actual = []
    for item in terminal["captures"]:
        path = Path(item["path"]).resolve(); observed = item["display"]
        dimensions = [item["width"], item["height"]]
        campaign.require(path.parent == captures and path.name == "m5-graphical-lifecycle-" + item["case"] + ".png"
                         and item["saved"] is True, "Natural lifecycle capture path is unregistered")
        campaign.require(dimensions == observed["rendered_viewport_pixels"] and observed["configured_target"] == [1920, 1080]
                         and observed["logical_size"] == [1920, 1080]
                         and all(0 < dimensions[i] <= observed["window_pixels"][i] for i in range(2)),
                         "Natural lifecycle capture/window observations disagree")
        campaign.require(dimensions == [1920, 1080] if platform == "linux" else
                         1024 <= dimensions[0] <= 1920 and 576 <= dimensions[1] <= 1080,
                         "Natural lifecycle viewport is outside the qualified actual-pixel domain")
        row = png_identity(path, dimensions)
        row.update(case=item["case"], display_observation=observed, native_tick=item["before"]["tick"],
                   physics_step=item["before"]["physics_step"], owner_pending=item["before"]["owner_pending"],
                   process_frame=item["process_frame"])
        actual.append(row)
    campaign.require({path.name for path in captures.iterdir()} == {row["file"] for row in actual},
                     "Unregistered natural lifecycle captures appeared")
    return {"status": "PASS", "process": process, "captures": actual, "independent": reduction,
            "independent_sha256": campaign.digest(out / "independent-graphical-lifecycle.json"),
            "target_resolution_exercised": all((row["width"], row["height"]) == (1920, 1080) for row in actual)}


def run(args, out, report):
    require = campaign.require
    identity = campaign.source()
    qualification = args.qualification.resolve()
    q = json.loads(qualification.read_text(encoding="utf-8"))
    platform = "windows" if os.name == "nt" else "linux"
    require(q.get("ok") is True and q.get("platform") == platform and
            q.get("source") == identity["commit"] and q.get("tree") == identity["tree"],
            "Passing exact-source engine campaign for this platform required")
    require(json.loads((qualification.parent / "source.json").read_text(encoding="utf-8")) == identity,
            "Qualified source input inventory differs from the current executable source")
    runtime_path = qualification.parent / "runtime-identity.json"
    runtime = json.loads(runtime_path.read_text(encoding="utf-8"))
    require(runtime["source"] == identity["commit"] and runtime["tree"] == identity["tree"] and
            runtime["platform"] == platform, "Qualified runtime receipt source/platform mismatch")
    godot, engine = campaign.qualify.prepare_engine(args.godot_archive.resolve())
    godot = Path(godot).resolve()
    require(engine == runtime["engine"], "Rendered engine/archive differs from the qualified bytes")
    executable = godot.with_name(godot.name.replace("_console.exe", ".exe")) if platform == "windows" else godot
    executable_sha = engine["runtime_sha256"] if platform == "windows" else engine["binary_sha256"]
    require(campaign.digest(executable) == executable_sha, "Actual engine executable identity mismatch")
    native = (campaign.ROOT / "godot" / runtime["native"]["runtime_path"]).resolve()
    require(native.is_relative_to(campaign.ROOT / "godot/addons/cybersand_native/bin") and
            campaign.digest(native) == q["native_runtime_sha256"] == runtime["native"]["runtime_sha256"] and
            native.stat().st_size == runtime["native"]["runtime_size"],
            "Rendered native extension differs from qualified bytes")
    rapier_manifest = campaign.ROOT / "godot/addons/godot-rapier2d" / ("runtime-provenance." + platform + ".json")
    rapier = json.loads(rapier_manifest.read_text(encoding="utf-8"))
    rapier_path = campaign.ROOT / rapier["artifact"]
    selected = campaign.qualify.selected_rapier()
    require(selected == runtime["selected_rapier"] and
            campaign.digest(rapier_manifest) == runtime["rapier_manifest_sha256"] and
            campaign.digest(rapier_path) == rapier["sha256"] == runtime["rapier_runtime_sha256"] == q["rapier_runtime_sha256"] and
            rapier_path.stat().st_size == rapier["size"], "Rendered selected Rapier custody differs")
    require("oid sha256:" + rapier["sha256"] in campaign.git("show", "HEAD:" + rapier["artifact"]),
            "Rendered selected Rapier pointer differs")
    require(campaign.digest(godot) == rapier["godot_sha256"] and engine["version"] == rapier["godot_version"],
            "Rendered engine differs from selected Rapier engine")
    report.update(source=identity["commit"], tree=identity["tree"], platform=platform,
                  qualification_sha256=campaign.digest(qualification), runtime_receipt_sha256=campaign.digest(runtime_path),
                  engine=engine, native_runtime_sha256=campaign.digest(native),
                  rapier_runtime_sha256=campaign.digest(rapier_path), selected_rapier=selected)
    campaign.write(out / "source.json", identity)
    campaign.write(out / "runtime-identity.json", runtime)
    captures = out / "captures"
    captures.mkdir()
    environment_keys = ["CYBERSAND_M5_GALLERY_CAPTURE", "LIBGL_ALWAYS_SOFTWARE", "CYBERSAND_M5_GALLERY_LIVE_TIMING"]
    prior = {key: os.environ.get(key) for key in environment_keys}
    os.environ[environment_keys[0]] = str(captures)
    os.environ[environment_keys[2]] = "1" if args.live_timing else "0"
    if platform == "linux":
        os.environ[environment_keys[1]] = "1"
    command = [str(godot), "--audio-driver", "Dummy", "--path", str(campaign.ROOT / "godot"),
               "--rendering-method", "gl_compatibility", "--resolution", "1920x1080"]
    if args.rendering_driver:
        command.extend(["--rendering-driver", args.rendering_driver])
    command.extend(["--script", "res://tests/test_object_shard_m5_scene_gallery.gd"])
    label = "actual-" + platform + "-rendered-gallery"
    try:
        process = campaign.qualify.execute(label, command, out, 900, MARKER.strip(), cwd=campaign.ROOT)
    finally:
        for key, value in prior.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
    report["process"] = process
    require(process["status"] == "pass", "Actual rendered gallery failed; original process receipt and log retained")
    terminal = campaign.terminal((out / (label + ".log")).read_text(encoding="utf-8"), MARKER.strip())
    require(terminal.get("live_rendering_requested", False) is args.live_timing,
            "Actual live-rendered execution mode differs from the explicit campaign request")
    require(terminal.get("display") not in (None, "", "headless") and terminal.get("renderer") == "gl_compatibility",
            "Gallery did not execute on an actual Compatibility display")
    observed_engine = terminal["engine_version_info"]
    version = engine["version"].split(".")
    require(observed_engine["major"] == int(version[0]) and observed_engine["minor"] == int(version[1]) and
            observed_engine["status"] == version[-3] and observed_engine["build"] == version[-2] and
            len(version[-1]) >= 9 and observed_engine["hash"].startswith(version[-1]) and
            terminal["platform"].lower() == platform, "Actual rendered engine version/platform mismatch")
    require(Path(terminal["executable_path"]).resolve() == executable and
            Path(terminal["project_path"]).resolve() == (campaign.ROOT / "godot").resolve(),
            "Actual rendered executable/project path mismatch")
    reduction = reduce_report(terminal)
    reduction["adverse_controls"] = adverse(terminal)
    campaign.write(out / "independent-gallery.json", reduction)
    expected = [scene[0] for scene in SCENES]
    require([item["case"] for item in terminal.get("captures", [])] == expected,
            "Every registered rendered gallery capture is required in order")
    actual = []
    for item in terminal["captures"]:
        path = Path(item["path"]).resolve()
        require(path.parent == captures and path.name == "m5-gallery-" + item["case"] + ".png" and item["saved"] is True,
                "Capture escaped its registered evidence path or was not saved")
        observed = item["display"]
        dimensions = [item["width"], item["height"]]
        window = observed["window_pixels"]
        require(dimensions == observed["rendered_viewport_pixels"] and observed["configured_target"] == [1920, 1080]
                and len(window) == 2 and all(type(value) is int and value > 0 for value in window)
                and dimensions[0] <= window[0] and dimensions[1] <= window[1],
                "Actual capture/window observation dimensions disagree")
        if platform == "linux":
            require(dimensions == [1920, 1080], "Linux display did not exercise the required 1920 by 1080 target")
        else:
            require(1024 <= dimensions[0] <= 1920 and 576 <= dimensions[1] <= 1080,
                    "Hosted Windows display is outside the reviewed actual-pixel domain")
        row = png_identity(path, dimensions)
        scene_layout = terminal["records"][len(actual)]["layout"]
        logical = scene_layout["viewport"]
        require(observed["logical_size"] == logical, "Rendered logical viewport differs from observed Control geometry")
        scale = [dimensions[axis] / logical[axis] for axis in (0, 1)]
        row["logical_viewport"] = logical
        row["logical_to_rendered_scale"] = scale
        row["minimum_control_pixels"] = [min(control["rectangle"][axis + 2] * scale[axis]
                                              for control in scene_layout["controls"]) for axis in (0, 1)]
        row["control_count"] = len(scene_layout["controls"])
        row.update(case=item["case"], display_observation=observed)
        row["rendered_frame_timing"] = reduction["rendered_frame_timing"][len(actual)]
        actual.append(row)
    require(len({item["sha256"] for item in actual}) == len(expected), "Different gallery scenes reuse identical rendered bytes")
    focused = []
    require([item["zoom"] for item in terminal["view_captures"]] == [2, 4], "Both actual focus views are required")
    for item in terminal["view_captures"]:
        path = Path(item["path"]).resolve()
        require(path.parent == captures and path.name == "m5-view-%dx.png" % item["zoom"] and item["saved"] is True,
                "Focus capture escaped its registered evidence path")
        require(item["display"] == terminal["captures"][0]["display"], "Focus view changed the actual display")
        row = png_identity(path, item["display"]["rendered_viewport_pixels"])
        row.update(zoom=item["zoom"], display_observation=item["display"],
                   outside_clip_pixel=item["outside_clip_pixel"], outside_clip_rgba=item["outside_clip_rgba"])
        focused.append(row)
    require(len({item["sha256"] for item in focused + actual}) == len(expected) + 2,
            "Focus captures duplicate another rendered view")
    require({p.name for p in captures.iterdir()} == {item["file"] for item in actual + focused},
            "Unregistered captures appeared in the evidence directory")
    recut = run_recut_gallery(command, out, platform, executable, observed_engine) if args.recut_gallery else {"status": "NOT_RUN"}
    compact_ui = run_compact_ui_pump(command, out, platform, executable, observed_engine) if args.recut_gallery else {"status": "NOT_RUN"}
    compact_cancel = run_compact_ui_cancel(command, out, platform, executable, observed_engine) if args.cancel_ui else {"status": "NOT_RUN"}
    graphical_lifecycle = run_graphical_lifecycle(command, out, platform, executable, observed_engine) if args.lifecycle_ui else {"status": "NOT_RUN"}
    require(campaign.source() == identity and campaign.digest(native) == report["native_runtime_sha256"] and
            campaign.digest(rapier_path) == report["rapier_runtime_sha256"] and campaign.digest(executable) == executable_sha,
            "Executable source/runtime changed during actual rendering")
    report.update(ok=True, status="PASS", captures=actual, display=terminal["display"],
                  recut_gallery=recut,
                  compact_ui_pump=compact_ui,
                  compact_ui_cancel=compact_cancel,
                  graphical_lifecycle=graphical_lifecycle,
                  view_captures=focused, view_controls=reduction["view_controls"],
                  renderer=terminal["renderer"], rendering_driver=terminal["rendering_driver"],
                  independent_reduction_sha256=campaign.digest(out / "independent-gallery.json"),
                  actual_assertions=terminal["checks"], adverse_controls=len(reduction["adverse_controls"]),
                  raw_native_backend_comparison=reduction["raw_native_backend_comparison"],
                  raw_native_backend_difference_count=len(reduction["raw_native_backend_differences"]),
                  approximate_motion_equivalence=reduction["approximate_motion_equivalence"],
                  native_catalogue_slots=reduction["native_catalogue_slots"],
                  rendered_timing_status=reduction["rendered_timing_status"],
                  rendered_frame_timing=reduction["rendered_frame_timing"],
                  timed_frame_population=sum(item["observed_frames"] for item in reduction["rendered_frame_timing"]),
                  live_timing_requested=args.live_timing,
                  live_rendered_timing_status=reduction["live_rendered_timing_status"],
                  live_rendered_timing=reduction["live_rendered_timing"],
                  live_interval_population=sum(item["sample_intervals"] for item in reduction["live_rendered_timing"]),
                  target_resolution_exercised=all((item["width"], item["height"]) == (1920, 1080) for item in actual))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--qualification", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--rendering-driver", choices=["opengl3", "opengl3_angle"])
    parser.add_argument("--live-timing", action="store_true",
                        help="Render and measure every original scene continuation interval before the separate paused sample")
    parser.add_argument("--recut-gallery", action="store_true",
                        help="Execute the separate tenth scene (six captures) and actual frame-scheduled compact UI (five captures) with the same qualified runtime")
    parser.add_argument("--cancel-ui", action="store_true",
                        help="Execute five actual cancellation/retry/refusal cases and six rendered stages with the same qualified runtime")
    parser.add_argument("--lifecycle-ui", action="store_true",
                        help="Execute the separate nine-stage actual Lab natural recut, deposition, resource reuse and continued authoring witness")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.m5.renaissance-graphical-gallery.v1", "ok": False, "status": "INCOMPLETE",
              "scope": "Actual hosted Compatibility rendering and bounded gallery readback; no owner GPU/FPS acceptance",
              "owner_physical_acceptance": False, "production_admission": False}
    try:
        run(args, out, report)
    except Exception as error:
        report.update(status="FAIL", error=type(error).__name__ + ": " + str(error))
        raise
    finally:
        campaign.write(out / "graphical-gallery.json", report)
        print("M5_GRAPHICAL_GALLERY " + json.dumps(report, sort_keys=True), flush=True)


if __name__ == "__main__":
    main()
