#!/usr/bin/env python3
"""Independently check shared mechanical and boat checkpoint custody receipts."""

from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from reduce_persistence_boundaries import cleanup, observe, require


MARKER = "MECHANICAL_BOAT_BOUNDARIES "
SCHEMA = "cybersand.mechanical-boat-boundaries.actual-engine.v2"
OPERATIONS = {"checkpoint_capture", "direct_flood_restore", "water_driver_settings", "water_driver_before_tick"}


def read_report(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        return json.loads(text)
    rows = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
    require(len(rows) == 1, "Exactly one actual-engine boat boundary receipt is required")
    return json.loads(rows[0])


def native(value: dict) -> tuple[int, list[int]]:
    require(len(value["hash"]) == 16 and value["tick"] >= 0 and value["generation"] > 0,
            "Native identity or completed clock is absent")
    flooding = value["flooding"]
    require(flooding["tick"] == value["tick"] and flooding["cell_count"] == 168,
            "Compartment/native frontier differs")
    require(len(flooding["owners"]) == 1, "One actual native reservoir owner is required")
    owner = flooding["owners"][0]
    cells = owner["cells"]
    require(owner["instance_id"] == 9001 and len(cells) == 168
            and all(isinstance(q, int) and 0 <= q <= owner["quantity_per_cell"] for q in cells),
            "Actual bounded compartment cell population differs")
    require(sum(cells) == flooding["quantity"] == owner["quantity"]
            == owner["cumulative_ingress"] - owner["cumulative_discharge"],
            "Actual reservoir cells and custody ledger disagree")
    require(value["external_quantity"] >= 0, "Native external Water quantity is absent")
    return value["external_quantity"] + flooding["quantity"], cells


def validate(report: dict) -> dict:
    require(report.get("schema") == SCHEMA and report.get("ok") is True
            and report.get("failures") == [], "Actual engine reported failed boat boundaries")
    require(report.get("remaining_leases") == 0, "Actual mechanical space lease survived cleanup")
    lease = report["native_lease_control"]
    require(lease["unbound_capture_ok"] is True and lease["bound"].get("accepted") is True,
            "Native-only control lacks supported capture followed by actual owner binding")
    require(lease["before"] == lease["after"] and lease["before"]["attached"] is False
            and lease["before"]["lease"].get("owner_bound") is True,
            "Boat operations changed the actual native-only shared mechanical lease")
    require(lease["capture_ok"] is False and lease["capture_bytes"] == 0 and bool(lease["capture_error"])
            and lease["flood"].get("accepted") is False and lease["driver"].get("accepted") is False
            and lease["checkpoint_supported"] is False,
            "Generic shared mechanical binding can bypass boat custody fences")
    require(lease["retired"].get("accepted") is True and lease["reset"] is True and lease["advanced"] is True,
            "Native-only mechanical lease retirement did not permit ordinary continuation")
    pressure = report["pressure_schema_controls"]
    require(len(pressure) == 2 and {row["law"] for row in pressure} == {"pressure", "bulk"},
            "Both ordinary and existing B2 empty-mask schema controls are required")
    for row in pressure:
        require(row["source_schema"] == 2 and row["source_format"] == row["source_hash_version"] == 4
                and row["occupied_entries"] == 0 and row["changed_schema"] == 1 and row["valid_restored"] is True,
                "Counterexample lacks a genuine pressure capsule and legitimate empty-mask restoration")
        before = row["before"]
        require(len(before["hash"]) == 16 and before["generation"] > 0 and before["mask_reserved"] == 512 * 512
                and before["external_quantity"] > 0 and before["flooding"]["owners"] == [],
                "The empty pressure mask has no actual reserved native domain")
        require(row["bad_token"] == 0 and row["committed"] is False and bool(row["refusal"])
                and before == row["after"], "Relabelled pressure capsule changed live native authority or mask capacity")
        after = row["after_tick"]
        require(row["advanced"] is True and after["tick"] == before["tick"] + 1
                and after["generation"] == before["generation"] and after["mask_reserved"] == 512 * 512
                and after["external_quantity"] == before["external_quantity"],
                "Schema refusal left the ordinary pressure World or its resource domain unusable")
    records = report["records"]
    require(len(records) == 3 and {r["representation"] for r in records} == {"full", "compact", "pending"},
            "The complete actual mechanical representation population is required")
    for record in records:
        require(record["case"] == record["representation"] + "-boat-boundary", "Named owner case differs")
        operations = record["operations"]
        require(len(operations) == 4 and {row["operation"] for row in operations} == OPERATIONS,
                "A public boat boundary operation is absent or duplicated")
        for row in operations:
            observe(row["before"], record["representation"])
            require(row["before"] == row["after"], "Boat boundary changed actual authority or resources")
            require(row["after"]["boat_checkpoint_supported"] is False,
                    "Capability overclaims live mechanical checkpoint support")
            if row["operation"] == "water_driver_before_tick":
                require(row["result"].get("void_operation") is True, "Driver no-op was not invoked")
                continue
            result = row["result"]
            require(result.get("accepted") is False, "Boat API admitted shared mechanical custody")
            reason = result.get("error", result.get("refusal", ""))
            require(isinstance(reason, str) and bool(reason), "Unsafe operation lacks an explicit refusal")
            if row["operation"] == "checkpoint_capture":
                require(result["bytes"] == 0 and any(word in reason.lower() for word in ("coherent", "mechanical", "structure")),
                        "Checkpoint refusal does not identify omitted custody")
        cleanup(record)
    control = report["native_control"]
    quantity, _ = native(control["initial"])
    require(quantity > 0 and control["initial"]["flooding"]["quantity"] == 0,
            "The actual dry native Water source is absent")
    require(control["dry_result"].get("accepted") is True
            and control["dry_before"] == control["dry_after"], "Exact dry initialization was blocked or mutated")
    native(control["dry_before"])
    total, wet_cells = native(control["source_wet"])
    require(total == quantity and control["source_wet"]["flooding"]["quantity"] > 0,
            "Nonzero reservoir did not come from actual native withdrawal")
    require(control["refusal"].get("accepted") is False and bool(control["refusal"].get("refusal"))
            and control["before"] == control["after"]
            and control["before"]["flooding"]["quantity"] == 0,
            "Unpaired reservoir installed Water or changed its target")
    native(control["before"])
    require(control["capture_ok"] is True and control["capture_error"] == "" and control["bytes"] > 40
            and control["format"] == 6 and control["hash_version"] == 6
            and control["source_wet"] == control["source_after_capture"],
            "Paired Wave checkpoint was unsupported or changed custody")
    total, cells = native(control["adopted"])
    require(control["restored"] is True and total == quantity and cells == wet_cells
            and control["adopted"]["hash"] == control["source_wet"]["hash"]
            and control["adopted"]["tick"] == control["source_wet"]["tick"],
            "Paired native and nonzero reservoir checkpoint did not reopen exactly")
    require(len(control["continuation"]) == 4, "Paired continued native trajectory is incomplete")
    for index, row in enumerate(control["continuation"]):
        a_total, a_cells = native(row["source"])
        b_total, b_cells = native(row["restored"])
        require(row["advanced"] is True and a_total == b_total == quantity and a_cells == b_cells
                and row["source"]["hash"] == row["restored"]["hash"]
                and row["source"]["tick"] == row["restored"]["tick"] == control["adopted"]["tick"] + index + 1,
                "Native trajectory or combined Water custody diverged after reopen")
    return {"schema":"cybersand.mechanical-boat-boundaries.reduction.v2", "ok":True,
            "engine_checks":report["checks"], "mechanical_cases":3, "mechanical_operations":12,
            "native_only_lease_cases":1,"acknowledged_retirements":4, "paired_continuation_ticks":4,
            "empty_mask_pressure_schema_refusals":2,"pressure_ticks_after_refusal":2,
            "actual_source_quantity":quantity, "actual_wet_quantity":control["source_wet"]["flooding"]["quantity"],
            "scope":report["scope"]}


def adverse_controls(report: dict) -> int:
    mutations = [
        lambda r: r["records"].pop(),
        lambda r: r["records"][0]["operations"].pop(),
        lambda r: r["records"][0]["operations"][0]["after"].__setitem__("tick", 77),
        lambda r: r["records"][0]["operations"][0]["after"]["bodies"][0]["physical"].__setitem__("resource_id", "0"),
        lambda r: r["records"][0]["operations"][0]["result"].__setitem__("bytes", 1),
        lambda r: r["records"][0]["operations"][0]["result"].__setitem__("accepted", True),
        lambda r: r["records"][0]["operations"][0]["after"].__setitem__("boat_checkpoint_supported", True),
        lambda r: r["records"][0]["retirement"].__setitem__("resources_empty", False),
        lambda r: r["records"][0]["reopen"].__setitem__("advanced", False),
        lambda r: r["native_control"]["refusal"].__setitem__("accepted", True),
        lambda r: r["native_control"]["after"].__setitem__("external_quantity", 0),
        lambda r: r["native_control"]["source_wet"]["flooding"]["owners"][0]["cells"].__setitem__(0, 999),
        lambda r: r["native_control"]["dry_result"].__setitem__("accepted", False),
        lambda r: r["native_control"].__setitem__("format", 8),
        lambda r: r["native_control"]["adopted"].__setitem__("hash", "0" * 16),
        lambda r: r["native_control"]["continuation"][0]["restored"].__setitem__("external_quantity", 0),
        lambda r: r["native_lease_control"].__setitem__("capture_ok", True),
        lambda r: r["native_lease_control"]["after"].__setitem__("hash", "0" * 16),
        lambda r: r["native_lease_control"].__setitem__("checkpoint_supported", True),
        lambda r: r["pressure_schema_controls"].pop(),
        lambda r: r["pressure_schema_controls"][0].__setitem__("bad_token", 1),
        lambda r: r["pressure_schema_controls"][0]["after"].__setitem__("mask_reserved", 0),
        lambda r: r["pressure_schema_controls"][0]["after"].__setitem__("generation", 99),
        lambda r: r["pressure_schema_controls"][0].__setitem__("source_schema", 1),
        lambda r: r["pressure_schema_controls"][0].__setitem__("valid_restored", False),
        lambda r: r.__setitem__("remaining_leases", 1),
    ]
    for index, mutation in enumerate(mutations):
        changed = copy.deepcopy(report)
        mutation(changed)
        try:
            validate(changed)
        except (KeyError, ValueError):
            continue
        raise ValueError(f"Independent boat reducer accepted adverse mutation {index}")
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
