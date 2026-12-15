"""Read actual terminal completion records; a zero exit code is insufficient."""
from __future__ import annotations

import json
import math
import re


APPLICATION_RECORDS = {
    "pixelflyers/test_post976_rigid_actor_contact.gd": ("PIXELFLYERS_RIGID_ACTOR_CONTACT_RESULT ", "schema", "pixelflyers-post976-rigid-actor-contact-v1"),
    "test_workbench_pending_roster_bounds.gd": ("WORKBENCH_PENDING_ROSTER_BOUNDS ", None, None),
    "test_rapier_native_roster_lifetime.gd": ("RAPIER_NATIVE_ROSTER_LIFETIME ", None, None),
    "test_play_input010_arcadelander.gd": ("PLAY_INPUT010_RESULT ", "schema", "play-input010-v1"),
    "pixelflyers/test_aerogenesis_water_rendered.gd": ("AEROGENESIS_WATER_RESULT ", None, None),
    "pixelflyers/test_glider_launch.gd": ("PIXELFLYERS_GLIDER_LAUNCH_RESULT ", "suite", "pixelflyers_ordinary_glider_launch"),
    "pixelflyers/test_spatial_rig_samples.gd": ("PIXELFLYERS_SPATIAL_RIG_REPORT=", None, None),
    "pixelflyers/test_flight_sources.gd": ("PIXELFLYERS_FLIGHT_SOURCES_RESULT ", None, None),
    "pixelflyers/test_airframe_coupled_destruction.gd": ("PIXELFLYERS_COUPLED_DESTRUCTION_RESULT ", None, None),
    "pixelflyers/test_weather_population.gd": ("PIXELFLYERS_WEATHER_POPULATION_RESULT ", None, None),
    "pixelflyers/test_aerogenesis_continuity.gd": ("AEROGENESIS_CONTINUITY_RESULT ", None, None),
    "pixelflyers/test_atmosphere_runtime.gd": ("PIXELFLYERS_WEATHER_RESULT ", None, None),
    "pixelflyers/test_weather_continuity.gd": ("PIXELFLYERS_WEATHER_CONTINUITY_RESULT ", None, None),
    "pixelflyers/test_weather_view.gd": ("PIXELFLYERS_WEATHER_VIEW_RESULT ", None, None),
    "pixelflyers/test_flight_model.gd": ("PIXELFLYERS_FLIGHT_REPORT=", "suite", "pixelflyers_flight_model"),
    "pixelflyers/test_flight_physics.gd": ("PIXELFLYERS_FLIGHT_PHYSICS_REPORT=", "suite", "pixelflyers_flight_physics"),
    "pixelflyers/test_catalogue_flight.gd": ("PIXELFLYERS_CATALOGUE_REPORT=", "suite", "pixelflyers_catalogue_physics"),
    "pixelflyers/test_aircraft_structure.gd": ("", "suite", "pixelflyers_structure_runtime"),
    "pixelflyers/test_aircraft_native_coupling.gd": ("PIXELFLYERS_NATIVE_COUPLING ", None, None),
    "pixelflyers/test_aircraft_hydromechanics.gd": ("PIXELFLYERS_HYDROMECHANICS_REPORT=", "suite", "pixelflyers_actual_water_hydromechanics"),
    "pixelflyers/test_drop_weight.gd": ("PIXELFLYERS_DROP_WEIGHT_REPORT=", "suite", "pixelflyers_actual_drop_weight"),
    "pixelflyers/test_world_persistence.gd": ("PIXELFLYERS_WORLD_PERSISTENCE_RESULT ", "schema", "pixelflyers-principal-binary-persistence-v1"),
    "pixelflyers/test_flight_mass_transition.gd": ("PIXELFLYERS_FLIGHT_MASS_REPORT=", "suite", "pixelflyers_live_flight_mass"),
    "pixelflyers/test_flight_routes.gd": ("PIXELFLYERS_FLIGHT_ROUTE_REPORT=", "suite", "pixelflyers_force_only_route_calibration"),
    "pixelflyers/test_material_flight.gd": ("PIXELFLYERS_MATERIAL_FLIGHT_REPORT=", "suite", "pixelflyers_native_material_flight"),
    "pixelflyers/test_payload_environment.gd": ("PIXELFLYERS_PAYLOAD_RESULT ", None, None),
    "pixelflyers/test_lab_apparatus.gd": ("PIXELFLYERS_LAB_RESULT ", None, None),
    "pixelflyers/test_flight_lab_panel.gd": ("PIXELFLYERS_PANEL_RESULT ", None, None),
    "pixelflyers/test_aircraft_integration.gd": ("", "scope", "actual Workbench Session/Rapier + native aircraft owner; cellular World qualified separately"),
    "pixelflyers/test_flight_workbench.gd": ("PIXELFLYERS_WORKBENCH_RESULT ", None, None),
    "test_workbench_presentation_coherence.gd": ("WORKBENCH_PRESENTATION_COHERENCE_RESULT ", "schema", "workbench-presentation-coherence-v1"),
}
LEGACY_RECORDS = {
    "test_pixelboats_hydromechanics.gd": r"^PIXELBOATS_HYDROMECHANICS: (\d+) checks, (\d+) failures$",
    "test_physical_flight_profile.gd": r"^Physical flight profile: (\d+) assertions, (\d+) failures$",
    "test_physical_flight_session.gd": r"^4LY physical flight session: (\d+) assertions, (\d+) failures$",
    "test_physical_flight_selection.gd": r"^4LY ordinary flight selection: (\d+) assertions, (\d+) failures$",
    "test_workbench_fleet_session.gd": r"^WORKBENCH_FLEET checks=(\d+) failures=(\d+)$",
    "test_physical_flight_physics.gd": r"^4LY physical flight physics: (\d+) assertions, (\d+) failures$",
}
NATIVE_RECORDS = {
    "aircraft_structure": ("", "suite", "aircraft_structure"),
    "aircraft_compound_capacity": ("PIXELFLYERS_COMPOUND_NATIVE ", None, None),
    "flight_world_admission": ("PIXELFLYERS_WORLD_ADMISSION ", None, None),
    "hydromechanics": ("PIXELFLYERS_NATIVE_HYDROMECHANICS_REPORT=", "suite", "pixelflyers_native_hydromechanics"),
    "material_baseline": ("MATERIAL_BASELINE_NATIVE_REPORT=", "suite", "material_baseline"),
}
RENDERED_RECORD = ("PIXELFLYERS_RENDERED_RESULT ", "schema", "pixelflyers-rendered-application-v2")
RENDERED_PRINCIPALS = {"skyline": ([8192, 1024], "pxf_kestrel"),
                       "stratos": ([4096, 2048], "pxf_helix")}


def need(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def reject_errors(text: str) -> None:
    need(not any(token in text for token in ("SCRIPT ERROR", "Parse Error", "Failed to load")),
         "Execution log contains a Godot load or script error")
    need("runtime error:" not in text and "ERROR: AddressSanitizer" not in text and
         "SUMMARY: AddressSanitizer" not in text and "SUMMARY: UndefinedBehaviorSanitizer" not in text,
         "Execution log contains a sanitizer failure")
    need(re.search(r"^\s*ERROR:",
                   text, re.MULTILINE) is None, "Execution log contains an engine or sanitizer error")


def json_record(text: str, specification: tuple[str, str | None, str | None]) -> dict:
    prefix, key, expected = specification
    matches = []
    for line in text.splitlines():
        line = line.strip()
        if not line.startswith(prefix) or (not prefix and not line.startswith("{")):
            continue
        try:
            record = json.loads(line[len(prefix):])
        except json.JSONDecodeError:
            if prefix:
                raise ValueError("Malformed terminal completion record") from None
            continue
        if not isinstance(record, dict) or (key is not None and record.get(key) != expected):
            continue
        matches.append(record)
    need(len(matches) == 1, "Expected exactly one terminal completion record")
    return matches[0]


def successful_counts(record: dict) -> None:
    count = record.get("checks", record.get("assertions"))
    need(type(count) is int and count > 0, "Completion record contains no executed assertions")
    if "failures" in record:
        failures = record["failures"]
        need((type(failures) is int and failures == 0) or (type(failures) is list and not failures),
             "Completion record contains failed assertions")
    else:
        need(record.get("passed") is True, "Completion record has no success indication")
    if "passed" in record:
        need(record["passed"] is True, "Completion record did not pass")


def application_result(suite: str, text: str) -> dict:
    reject_errors(text)
    if suite in LEGACY_RECORDS:
        matches = re.findall(LEGACY_RECORDS[suite], text, re.MULTILINE)
        need(len(matches) == 1, "Missing or repeated legacy terminal completion record")
        result = {"checks": int(matches[0][0]), "failures": int(matches[0][1])}
    else:
        need(suite in APPLICATION_RECORDS, "No terminal record contract for suite: " + suite)
        result = json_record(text, APPLICATION_RECORDS[suite])
    successful_counts(result)
    if suite == "pixelflyers/test_post976_rigid_actor_contact.gd":
        witness = result.get("contact_witness", {})
        need(result.get("complete") is True and witness.get("maximum_reported_impulse", 0) > 0
             and witness.get("continued_steps", 0) >= 90,
             "Actual actor-pair contact and continuing physical operation are required")
        need(len(result.get("trace", [])) >= 90 and result.get("maximum_thrust", 0) > 0
             and result.get("maximum_drag", 0) > 0,
             "Ordinary thrust and actual aerodynamic response must remain enabled")
        need(re.fullmatch(r"[0-9a-f]{40}", result.get("source_commit", "")) is not None
             and re.fullmatch(r"[0-9a-f]{64}", result.get("native_sha256", "")) is not None
             and result.get("native_sha256") == result.get("native_sha256_start"),
             "Executing source and unchanged native runtime identities are required")
    if suite == "pixelflyers/test_flight_workbench.gd":
        need(result.get("principal_worlds_requested") is True, "Compact-only run cannot qualify principal worlds")
    if suite == "pixelflyers/test_world_persistence.gd":
        cases = result.get("cases", [])
        need(isinstance(cases, list) and len(cases) == 2 and all(isinstance(row, dict) for row in cases),
             "Both principal binary persistence cases are required")
        expected = {(8192, 1024), (4096, 2048)}
        observed = []
        for row in cases:
            extent = row.get("extent")
            need(isinstance(extent, list) and len(extent) == 2 and all(type(side) is int for side in extent),
                 "Principal persistence extent must be an exact integer pair")
            observed.append(tuple(extent))
            need(row.get("roundtrip") is True and type(row.get("cells")) is int and row["cells"] == 8388608 and
                 type(row.get("payload_bytes")) is int and row["payload_bytes"] == 16777216 and
                 type(row.get("file_bytes")) is int and 16777268 < row["file_bytes"] <= 16777268 + 1048576,
                 "Principal persistence must execute complete binary payloads and bounded manifests")
            need(all(isinstance(row.get(key), str) and re.fullmatch(r"[0-9a-f]{64}", row[key])
                     for key in ("plane_sha256", "file_sha256")), "Principal persisted byte identities are missing")
        need(set(observed) == expected, "Principal binary persistence extent is missing, repeated or substituted")
    return result


def native_result(suite: str, text: str) -> dict:
    reject_errors(text)
    need(suite in NATIVE_RECORDS, "Unknown native qualification suite")
    result = json_record(text, NATIVE_RECORDS[suite])
    successful_counts(result)
    return result


def rendered_result(text: str) -> dict:
    """Share the actual v2 producer contract between wrapper and publisher."""
    reject_errors(text)
    result = json_record(text, RENDERED_RECORD)
    need(result.get("passed") is True and result.get("failures") == [], "Rendered application did not pass")
    captures = result.get("captures")
    names = {"flight-depot", "skyline-principal", "stratos-principal"} | {"lab-" + str(i) for i in range(5)}
    need(isinstance(captures, list) and len(captures) == len(names) and
         all(isinstance(row, dict) for row in captures) and {row.get("name") for row in captures} == names,
         "Rendered v2 capture inventory is missing, repeated or substituted")

    def finite_vector(value, count):
        return (isinstance(value, list) and len(value) == count and
                all(type(item) in (int, float) and math.isfinite(item) for item in value))

    def extent_valid(value):
        return (isinstance(value, list) and len(value) == 2 and
                all(type(side) is int and 512 <= side <= 8192 and side % 64 == 0 for side in value) and
                value[0] * value[1] <= 8388608)

    for row in captures:
        published = row.get("publication", {})
        need(isinstance(published, dict) and published.get("valid") is True and
             published.get("terrain_ready") is True and published.get("actor_authority") == "completed_physics",
             "Rendered capture lacks a valid completed-physics publication")
        extent = published.get("extent")
        need(extent_valid(extent) and all(extent_valid(published.get(key)) and published[key] == extent
             for key in ("cpu_image_extent", "texture_extent")), "Rendered CPU/GPU World extents differ")
        minimums = {"session": 1, "epoch": 1, "physical_epoch": 1, "world_generation": 0,
                    "native_world_generation": 0, "material_revision": 0, "upload_serial": 0,
                    "instance_id": 1, "body_index": 0, "part_count": 1, "selected_step": 0,
                    "physical_step": 0, "native_tick": 0, "native_snapshot_serial": 0}
        need(all(type(published.get(key)) is int and published[key] >= lower for key, lower in minimums.items()) and
             published["epoch"] == published["physical_epoch"] and
             published["world_generation"] == published["native_world_generation"] and
             published["selected_step"] <= published["physical_step"],
             "Rendered actor/material publication identity is incoherent")
        for key in ("pose", "camera_mapping", "screen_transform"):
            transform = published.get(key)
            need(isinstance(transform, dict) and all(finite_vector(transform.get(axis), 2) for axis in ("x", "y", "origin")),
                 "Rendered actor/camera transform is missing or nonfinite")
        camera = published["camera_mapping"]
        need(abs(camera["x"][0] * camera["y"][1] - camera["x"][1] * camera["y"][0]) >= 0.00001,
             "Rendered camera transform is singular")
        need(finite_vector(published.get("camera_origin"), 2) and finite_vector(published.get("aircraft_screen"), 2) and
             finite_vector(published.get("content_rect"), 4) and all(side > 0 for side in published["content_rect"][2:]) and
             isinstance(published.get("view_size"), list) and len(published["view_size"]) == 2 and
             all(type(side) is int and side > 0 for side in published["view_size"]),
             "Rendered camera/content framing is invalid")

    runs = result.get("principal_runs")
    need(isinstance(runs, list) and len(runs) == len(RENDERED_PRINCIPALS) and all(isinstance(row, dict) for row in runs) and
         {row.get("environment") for row in runs} == set(RENDERED_PRINCIPALS),
         "Both actual principal rendered runs are required")
    for run in runs:
        extent, aircraft = RENDERED_PRINCIPALS[run["environment"]]
        need(extent_valid(run.get("extent")) and run["extent"] == extent and run.get("aircraft") == aircraft and
             run.get("paused") is True and all(type(run.get(key)) is int and run[key] >= 60 for key in ("physical_steps", "native_steps")) and
             type(run.get("wall_seconds")) in (int, float) and math.isfinite(run["wall_seconds"]) and run["wall_seconds"] > 0,
             "Principal capture lacks its actual World, aircraft, stepping or pause witness")
        capture = next(row for row in captures if row["name"] == run["environment"] + "-principal")
        published = capture["publication"]
        need(published["extent"] == extent and published["physical_step"] >= run["physical_steps"] and
             published["native_tick"] >= run["native_steps"], "Principal rendered frame differs from the executed World")
        probe = capture.get("material_probe", {})
        samples = probe.get("samples") if isinstance(probe, dict) else None
        expected = {(x, y): material for x in (4, extent[0] // 2, extent[0] - 5)
                    for y, material in ((4, 0), (extent[1] - 2, 58))}
        need(isinstance(probe, dict) and probe.get("valid") is True and isinstance(samples, list) and len(samples) == len(expected),
             "Principal GPU material readback is missing or incomplete")
        observed = set()
        for sample in samples:
            cell = sample.get("cell") if isinstance(sample, dict) else None
            need(isinstance(cell, list) and len(cell) == 2 and all(type(axis) is int for axis in cell),
                 "Principal material probe has an invalid cell coordinate")
            key = tuple(cell)
            need(key in expected and key not in observed and all(type(sample.get(field)) is int and
                 sample[field] == expected[key] for field in ("expected_material", "cpu_material", "gpu_material")),
                 "Principal GPU/CPU/authored material identity differs or a probe repeats")
            observed.add(key)
    return result


LIVE_RENDERED_RECORD = ("PIXELFLYERS_LIVE_LAB_RESULT ", "schema", "pixelflyers-live-lab-rendered-v1")
LIVE_RENDERED_CAPTURES = {"live-telemetry", "live-history", "reset-telemetry"}
LIVE_RENDERED_SOURCES = (
    "tests/pixelflyers/test_flight_lab_live_rendered.gd",
    "tests/pixelflyers/test_flight_rendered.gd",
    "scripts/main.gd",
    "scripts/pixelflyers/workbench_flight.gd",
    "scripts/pixelflyers/flight_lab_panel.gd",
    "scripts/pixelflyers/lab_experiments.gd",
)


def _live_vector(value, count=2):
    return (isinstance(value, list) and len(value) == count and
            all(type(item) in (int, float) and math.isfinite(item) for item in value))


def _live_number(value, minimum=None):
    return (type(value) in (int, float) and math.isfinite(value) and
            (minimum is None or value >= minimum))


def _live_publication(capture):
    """The same completed-owner invariants; the separate eight-frame v2 stays unchanged."""
    published = capture.get("publication", {})
    need(isinstance(published, dict) and published.get("valid") is True and
         published.get("terrain_ready") is True and published.get("actor_authority") == "completed_physics",
         "Live capture lacks completed-physics publication")
    extent = published.get("extent")
    need(isinstance(extent, list) and len(extent) == 2 and
         all(type(side) is int and 512 <= side <= 8192 and side % 64 == 0 for side in extent) and
         extent[0] * extent[1] <= 8388608 and
         all(isinstance(published.get(key), list) and len(published[key]) == 2 and
             all(type(side) is int for side in published[key]) and published[key] == extent
             for key in ("cpu_image_extent", "texture_extent")),
         "Live capture CPU/GPU World dimensions differ")
    minimums = {"session": 1, "epoch": 1, "physical_epoch": 1, "world_generation": 0,
                "native_world_generation": 0, "material_revision": 0, "upload_serial": 0,
                "instance_id": 1, "body_index": 0, "part_count": 1, "selected_step": 0,
                "physical_step": 0, "native_tick": 0, "native_snapshot_serial": 0}
    need(all(type(published.get(key)) is int and published[key] >= lower for key, lower in minimums.items()) and
         published["epoch"] == published["physical_epoch"] and
         published["world_generation"] == published["native_world_generation"] and
         published["selected_step"] <= published["physical_step"],
         "Live capture owner/pose identity is incoherent")
    for key in ("pose", "camera_mapping", "screen_transform"):
        transform = published.get(key)
        need(isinstance(transform, dict) and all(_live_vector(transform.get(axis)) for axis in ("x", "y", "origin")),
             "Live capture transform is missing or nonfinite")
    camera = published["camera_mapping"]
    need(abs(camera["x"][0] * camera["y"][1] - camera["x"][1] * camera["y"][0]) >= 0.00001,
         "Live capture camera is singular")
    need(_live_vector(published.get("camera_origin")) and _live_vector(published.get("aircraft_screen")) and
         _live_vector(published.get("content_rect"), 4) and all(side > 0 for side in published["content_rect"][2:]) and
         isinstance(published.get("view_size"), list) and len(published["view_size"]) == 2 and
         all(type(side) is int and side > 0 for side in published["view_size"]),
         "Live capture camera framing is invalid")
    return published


def live_rendered_result(text: str, *, expected_display: str = "Windows") -> dict:
    """Read actual native-Window flight, measured history and reset evidence."""
    if expected_display not in ("Windows", "X11"):
        raise ValueError("Unsupported live Flight Lab display")
    reject_errors(text)
    result = json_record(text, LIVE_RENDERED_RECORD)
    successful_counts(result)
    need(result.get("passed") is True and result.get("failures") == [] and
         type(result.get("checks")) is int and result["checks"] >= 40,
         "Live Flight Lab assertions did not execute successfully")
    need(isinstance(result.get("source_commit"), str) and re.fullmatch(r"[0-9a-f]{40}", result["source_commit"]) and
         isinstance(result.get("native_sha256"), str) and re.fullmatch(r"[0-9a-f]{64}", result["native_sha256"]) and
         result.get("native_sha256_start") == result["native_sha256"],
         "Live Flight Lab source/native identity is absent or changed")
    need(_live_number(result.get("wall_seconds"), 0) and result["wall_seconds"] > 0,
         "Live Flight Lab elapsed time is invalid")
    context = result.get("context", {})
    version = context.get("version", {}) if isinstance(context, dict) else {}
    need(isinstance(version, dict) and [version.get(key) for key in ("major", "minor", "patch")] == [4, 7, 0] and
         all(type(version.get(key)) is int for key in ("major", "minor", "patch")) and version.get("status") == "stable" and
         context.get("display") == expected_display and isinstance(context.get("adapter"), str) and bool(context["adapter"].strip()),
         f"Live Flight Lab requires actual {expected_display} display and pinned Godot 4.7")
    captures = result.get("captures")
    need(isinstance(captures, list) and len(captures) == 3 and all(isinstance(row, dict) for row in captures) and
         {row.get("name") for row in captures} == LIVE_RENDERED_CAPTURES,
         "Live Flight Lab captures are missing, repeated or substituted")
    publications = {row["name"]: _live_publication(row) for row in captures}
    observations = result.get("observations")
    phases = ["prepared", "scripted_ctrl", "scripted_space", "manual_held_after_stop", "fresh_manual_pump"]
    need(isinstance(observations, list) and len(observations) == len(phases) and
         all(isinstance(row, dict) for row in observations) and [row.get("phase") for row in observations] == phases,
         "Live Flight Lab observed phases are missing, repeated or reordered")
    initial = observations[0]
    previous_physical = previous_native = -1
    for index, row in enumerate(observations):
        need(all(type(row.get(key)) is int and row[key] >= (1 if key == "epoch" else 0)
                 for key in ("physical_tick", "native_tick", "epoch")) and row["epoch"] == initial["epoch"] and
             row["physical_tick"] > previous_physical and row["native_tick"] > previous_native,
             "Live Flight Lab observations do not advance one actual owner")
        previous_physical, previous_native = row["physical_tick"], row["native_tick"]
        need(all(_live_vector(row.get(key)) for key in ("position", "velocity", "thrust", "assistance_force")) and
             _live_number(row.get("mass"), 0) and row["mass"] > 0,
             "Live Flight Lab mechanics are missing or nonfinite")
        need(all(type(row.get(key)) is bool for key in
                 ("main_focus", "lab_focus", "lab_embedded", "experiment_running", "force_valid", "input_rearm")) and
             row["lab_embedded"] is False, "Live Flight Lab lacks native Window observations")
        if index in (1, 2):
            need(row["lab_focus"] is True and row["main_focus"] is False and row["experiment_running"] is True and
                 row["input_rearm"] is False and row["force_valid"] is True and math.hypot(*row["thrust"]) > 1.0 and
                 _live_number(row.get("gravity_multiplier")) and abs(row["gravity_multiplier"] - 1.0) <= 1e-6 and
                 row.get("boost_active") is False, "Physical held keys leaked into the focused Lab script or thrust was absent")
        elif index in (3, 4):
            need(row["main_focus"] is True and row["lab_focus"] is False and row["experiment_running"] is False and
                 row["force_valid"] is True and row.get("boost_active") is False and
                 row["input_rearm"] is (index == 3) and _live_number(row.get("gravity_multiplier")) and
                 abs(row["gravity_multiplier"] - (1.0 if index == 3 else 2.0)) <= 1e-6,
                 "Live Flight Lab Stop/release/manual-Pump boundary is invalid")
    second = observations[2]
    need(second["physical_tick"] >= observations[1]["physical_tick"] + 18 and
         observations[1]["physical_tick"] >= initial["physical_tick"] + 18 and
         math.dist(second["position"], initial["position"]) > 1.0 and second["position"][1] < initial["position"][1],
         "Live Flight Lab did not execute both force-driven movement phases")
    history = result.get("history", {})
    rows = history.get("rows") if isinstance(history, dict) else None
    need(isinstance(rows, list) and 2 <= len(rows) <= 1024 and all(isinstance(row, dict) for row in rows) and
         history.get("recording_before_reset") is True and
         type(history.get("retained_after_paused_refresh")) is int and history["retained_after_paused_refresh"] == len(rows) and
         type(history.get("paused_tick")) is int and history["paused_tick"] >= second["physical_tick"],
         "Live Flight Lab history/paused sampling evidence is incomplete")
    previous = -1
    for row in rows:
        need(type(row.get("tick")) is int and previous < row["tick"] <= history["paused_tick"] and
             _live_vector(row.get("position")) and _live_vector(row.get("velocity")) and
             _live_vector(row.get("assistance_force")) and _live_number(row.get("assistance_force_magnitude"), 0),
             "Live Flight Lab history contains duplicate, future or nonfinite observations")
        magnitude = math.hypot(*row["assistance_force"])
        need(abs(magnitude - row["assistance_force_magnitude"]) <= 1e-5 * max(1.0, magnitude),
             "Live assistance history magnitude differs from the measured vector")
        previous = row["tick"]
    summary = history.get("summary", {})
    need(isinstance(summary, dict) and summary.get("experiment") == "thrust_response" and
         type(summary.get("samples_retained")) is int and summary["samples_retained"] == len(rows) and
         type(summary.get("samples_recorded")) is int and summary["samples_recorded"] >= len(rows) and
         summary.get("last_tick") == rows[-1]["tick"],
         "Live Flight Lab history summary differs from its actual rows")
    arrow, expected = history.get("assistance_arrow"), history.get("expected_assistance_arrow")
    need(_live_vector(arrow) and _live_vector(expected) and math.hypot(*expected) > 0 and
         math.dist(arrow, expected) <= 1e-5 * max(1.0, math.hypot(*expected)),
         "Live assistance arrow differs from the common-scale runtime force")
    reset = result.get("reset", {})
    need(isinstance(reset, dict) and all(isinstance(reset.get(key), str) and bool(reset[key])
         for key in ("old_identity", "new_identity")) and reset["old_identity"] != reset["new_identity"] and
         reset.get("recording") is False and reset.get("new_forces_empty") is True and
         type(reset.get("retained_samples")) is int and len(rows) <= reset["retained_samples"] <= 1024 and
         type(reset.get("new_tick")) is int and reset["new_tick"] >= 0,
         "Live Flight Lab reconstruction retained stale recording or forces")
    for name in ("live-telemetry", "live-history"):
        need(publications[name]["epoch"] == initial["epoch"] and
             publications[name]["physical_step"] >= history["paused_tick"],
             "Live Lab capture differs from the measured force/history owner")
    need(publications["reset-telemetry"]["epoch"] > initial["epoch"] and
         publications["reset-telemetry"]["physical_step"] >= reset["new_tick"],
         "Live reset capture does not belong to the new physical owner")
    return result
