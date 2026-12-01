"""Read actual terminal completion records; a zero exit code is insufficient."""
from __future__ import annotations

import json
import re


APPLICATION_RECORDS = {
    "pixelflyers/test_flight_model.gd": ("PIXELFLYERS_FLIGHT_REPORT=", "suite", "pixelflyers_flight_model"),
    "pixelflyers/test_flight_physics.gd": ("PIXELFLYERS_FLIGHT_PHYSICS_REPORT=", "suite", "pixelflyers_flight_physics"),
    "pixelflyers/test_catalogue_flight.gd": ("PIXELFLYERS_CATALOGUE_REPORT=", "suite", "pixelflyers_catalogue_physics"),
    "pixelflyers/test_aircraft_structure.gd": ("", "suite", "pixelflyers_structure_runtime"),
    "pixelflyers/test_aircraft_native_coupling.gd": ("PIXELFLYERS_NATIVE_COUPLING ", None, None),
    "pixelflyers/test_aircraft_hydromechanics.gd": ("PIXELFLYERS_HYDROMECHANICS_REPORT=", "suite", "pixelflyers_actual_water_hydromechanics"),
    "pixelflyers/test_drop_weight.gd": ("PIXELFLYERS_DROP_WEIGHT_REPORT=", "suite", "pixelflyers_actual_drop_weight"),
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
    "test_workbench_fleet_session.gd": r"^WORKBENCH_FLEET checks=(\d+) failures=(\d+)$",
    "test_physical_flight_physics.gd": r"^4LY physical flight physics: (\d+) assertions, (\d+) failures$",
}
NATIVE_RECORDS = {
    "aircraft_structure": ("", "suite", "aircraft_structure"),
    "aircraft_compound_capacity": ("PIXELFLYERS_COMPOUND_NATIVE ", None, None),
    "flight_world_admission": ("PIXELFLYERS_WORLD_ADMISSION ", None, None),
    "hydromechanics": ("PIXELFLYERS_NATIVE_HYDROMECHANICS_REPORT=", "suite", "pixelflyers_native_hydromechanics"),
}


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
    if suite == "pixelflyers/test_flight_workbench.gd":
        need(result.get("principal_worlds_requested") is True, "Compact-only run cannot qualify principal worlds")
    return result


def native_result(suite: str, text: str) -> dict:
    reject_errors(text)
    need(suite in NATIVE_RECORDS, "Unknown native qualification suite")
    result = json_record(text, NATIVE_RECORDS[suite])
    successful_counts(result)
    return result
