#!/usr/bin/env python3
"""Independently reduce actual-engine mechanical persistence boundary records.

The reducer requires complete before/after material and physical-resource
observations, successful ordinary continuation, and explicit owner retirement.
An engine exit status or a report's self-declared `ok` is insufficient.
"""

from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path


MARKER = "MECHANICAL_PERSISTENCE_BOUNDARIES "
SCHEMA = "cybersand.mechanical-persistence.actual-engine.v1"
REPRESENTATIONS = ("full", "compact", "pending")
CAPTURES = ("export_level", "export_physical_state", "capture_material_baseline")
REPLACEMENTS = ("physical_import", "prepared_commit", "diagnostic_reset", "demo_reset")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def read_report(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        return json.loads(text)
    rows = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
    require(len(rows) == 1, "Exactly one terminal engine receipt is required")
    return json.loads(rows[0])


def observe(value: dict, representation: str) -> None:
    for key in ("world_hash", "tick", "generation", "physics_steps", "inventory",
                "m5", "bodies", "terrain", "compact", "occupancy", "owner_bound", "attached"):
        require(key in value, f"Missing authority observation: {key}")
    require(value["owner_bound"] is True and value["attached"] is True,
            "Specimen has no actual bound structural owner")
    require(value["tick"] > 0 and value["physics_steps"] == 0,
            "Boundary specimen lacks a completed paused native frontier")
    require(len(value["world_hash"]) == 16 and value["generation"] > 0,
            "World identity is absent")
    require(len(value["bodies"]) == 1 and bool(value["terrain"]),
            "Actual full-body and native-terrain resources are required")
    body = value["bodies"][0]["physical"]
    require(int(body["resource_id"]) > 0 and int(body["instance_id"]) > 0
            and int(body["space_id"]) > 0 and bool(body["shapes"]),
            "Installed coherent body physical readback is incomplete")
    require(len(value["occupancy"]) == 21 and any(value["occupancy"]),
            "Actual native body occupancy was omitted")
    inventory = value["inventory"]
    counts = inventory["complete_material_counts"]
    require(len(counts) == 256 and counts[1] == 2048
            and counts[43] == (19 if representation == "full" else 18),
            "Actual complete authored material population differs")
    require(inventory["tick"] == value["tick"], "Inventory/native frontiers differ")
    if representation == "full":
        require(value["m5"]["enabled"] is False and not value["compact"],
                "Ordinary coherent control unexpectedly enabled M5")
        require(len(inventory["coherent_atoms"]) == 19,
                "Ordinary coherent inventory is not the actual authored body")
    elif representation == "compact":
        require(value["m5"]["enabled"] is True and value["m5"]["pending"] is False
                and value["m5"]["microfragment_count"] == 1,
                "Completed compact control is not actually installed")
        require(len(inventory["micro_atoms"]) == 9 and len(inventory["coherent_atoms"]) == 9,
                "Completed compact transfer lacks exact material partition")
        require(int(value["compact"]["resource_id"]) > 0
                and value["compact"]["space_id"] == body["space_id"],
                "Actual compact resource is absent or belongs to another space")
    else:
        require(value["m5"]["enabled"] is True and value["m5"]["pending"] is True
                and value["m5"]["phase"] == "Prepared",
                "Pending control is not at the actual precommit boundary")
        require(not inventory["held_atoms"] and not inventory["micro_atoms"]
                and len(inventory["coherent_atoms"]) == 18,
                "Prepared control already debited authoritative material")


def cleanup(record: dict) -> None:
    retirement = record.get("retirement", {})
    require(retirement.get("receipt", {}).get("accepted") is True,
            "No actual native retirement acknowledgement")
    require(retirement.get("resources_empty") is True
            and retirement.get("owner_initialized") is False
            and retirement.get("owner_world_present") is False,
            "Actual owner/physical resource lifetime was not retired")
    if record["representation"] == "pending":
        require(record.get("cancel", {}).get("accepted") is True,
                "Prepared custody was not explicitly cancelled")
    reopened = record.get("reopen", {})
    require(reopened.get("accepted") is True and reopened.get("error") == ""
            and reopened.get("advanced") is True and reopened.get("tick", 0) > 0,
            "Acknowledged retirement did not permit ordinary reopened simulation")
    require(reopened.get("attached") is False and reopened.get("m5_enabled") is False,
            "Reopened ordinary World inherited experimental ownership")


def validate(report: dict) -> dict:
    require(report.get("schema") == SCHEMA and report.get("arm") == "all",
            "The complete named actual-engine boundary campaign is required")
    require(report.get("ok") is True and report.get("failures") == [],
            "Actual engine reported failed persistence boundaries")
    require(report.get("remaining_leases") == 0, "Physical-space leases survive campaign cleanup")
    control = report["native_control"]
    require(control["before_hash"] == control["capture_after_hash"],
            "Ordinary native capture changed its physical frontier")
    require(control["physical_bytes"] > 0 and control["physical_error"] == ""
            and control["baseline_ok"] is True and control["baseline_bytes"] == 512 * 512 * 2
            and control["level_bytes"] == 1024 * 1024 * 5 and control["level_error"] == ""
            and control["imported"] is True, "Ordinary native persistence was blocked")
    require(len(control["continuation"]) == 4, "Ordinary reopened continuation is incomplete")
    for index, row in enumerate(control["continuation"]):
        require(row["advanced"] is True and row["source_hash"] == row["restored_hash"]
                and row["tick"] == index + 2, "Native save/reopen trajectory differs")
    expected = {f"{representation}-{operation}" for representation in REPRESENTATIONS
                for operation in ("capture", *REPLACEMENTS)}
    records = report["records"]
    require(len(records) == len(expected) and {row["case"] for row in records} == expected,
            "Named persistence boundary population differs")
    capture_count = 0
    replacement_count = 0
    for record in records:
        representation = record["representation"]
        require(representation in REPRESENTATIONS, "Unknown physical representation")
        if record["case"].endswith("-capture"):
            operations = record["operations"]
            require(len(operations) == 6
                    and {(row["operation"], row["repeat"]) for row in operations}
                    == {(operation, repeat) for operation in CAPTURES for repeat in range(2)},
                    "Native-only capture/refusal population differs")
            for row in operations:
                observe(row["before"], representation)
                require(row["before"] == row["after"],
                        "Capture refusal changed custody, occupancy, resources or clocks")
                result = row["result"]
                require(result["accepted"] is False and result["bytes"] == 0
                        and "coherent material ownership" in result["error"],
                        "Native-only capture did not report its actual capability boundary")
                capture_count += 1
        else:
            observe(record["before"], representation)
            require(record["before"] == record["after"],
                    "Replacement refusal changed custody, occupancy, resources or clocks")
            require(record["accepted"] is False, "Live mechanical World was replaced")
            cause = {"full": "acknowledged mechanical owner retirement",
                     "compact": "acknowledged owner disposal",
                     "pending": "pending transfer requires forward completion"}[representation]
            require(cause in record["error"], "Replacement refusal lost its actual owner boundary")
            if record["operation"] == "prepared_commit":
                require(record["prepared_token"] > 0,
                        "Prepared replacement was never constructed")
            replacement_count += 1
        cleanup(record)
    return {"schema": "cybersand.mechanical-persistence.reduction.v1", "ok": True,
            "engine_checks": report["checks"], "cases": len(records),
            "capture_refusals": capture_count, "replacement_refusals": replacement_count,
            "ordinary_native_continuation_ticks": 4, "acknowledged_retirements": len(records),
            "scope": report["scope"]}


def adverse_controls(report: dict) -> int:
    """Each mutation changes observed evidence while preserving engine `ok`."""
    mutations = [
        lambda r: r["records"].pop(),
        lambda r: r["records"].__setitem__(1, copy.deepcopy(r["records"][0])),
        lambda r: r["records"][0]["operations"][0]["after"].__setitem__("tick", 77),
        lambda r: r["records"][0]["operations"][0]["after"]["occupancy"].__setitem__(0, -1),
        lambda r: r["records"][0]["operations"][0]["after"]["bodies"][0]["physical"].__setitem__("resource_id", "0"),
        lambda r: r["records"][0]["operations"][0]["result"].__setitem__("accepted", True),
        lambda r: r["records"][0]["operations"][0]["result"].__setitem__("bytes", 1),
        lambda r: r["records"][0]["operations"][0]["result"].__setitem__("error", "unrelated refusal"),
        lambda r: r["records"][0]["retirement"].__setitem__("resources_empty", False),
        lambda r: r["records"][0]["reopen"].__setitem__("advanced", False),
        lambda r: r["records"][0]["reopen"].__setitem__("m5_enabled", True),
        lambda r: r["native_control"]["continuation"][0].__setitem__("restored_hash", "0" * 16),
        lambda r: r["native_control"].__setitem__("baseline_bytes", 0),
        lambda r: r.__setitem__("remaining_leases", 1),
    ]
    for index, mutation in enumerate(mutations):
        changed = copy.deepcopy(report)
        mutation(changed)
        try:
            validate(changed)
        except (KeyError, ValueError):
            continue
        raise ValueError(f"Independent reducer accepted adverse mutation {index}")
    return len(mutations)


def reduce_report(report: dict, adverse: bool = True) -> dict:
    result = validate(report)
    result["adverse_controls_rejected"] = adverse_controls(report) if adverse else 0
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = reduce_report(read_report(args.report))
    encoded = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(encoded, encoding="utf-8")
    print(encoded, end="")


if __name__ == "__main__":
    main()
