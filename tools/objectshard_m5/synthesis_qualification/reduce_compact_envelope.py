#!/usr/bin/env python3
"""Independent complete four-slot/256-atom/64-rectangle actual-engine oracle."""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from canonical import digest_value, require
from reduce_dynamic_destruction import PAYLOAD, compact_transfer, full_resource_key, snapshot
from reduce_destruction_tools import disposal
from reduce_micro_reuse import selected_transfer

MARKER = "M5_COMPACT_ENVELOPE_RESULT "


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [], "Full-envelope execution failed")
    require(len(report["records"]) == 2 and {c["case_id"] for c in report["records"]} ==
            {"M5-R2-compact256-rect64-w2-001", "M5-R2-compact256-rect64-w6-001"}, "Registered aggregate campaign changed")
    results = []
    for case in report["records"]:
        active = {}
        initial, _ = snapshot(case["initial"], active, "actual")
        require(initial["complete"][43] == 784 and initial["native"][43] == 0 and initial["native"][1] == 2048 and
                sum(initial["complete"]) == 2832 and not initial["compact"], "Exact initial authored population changed")
        expected_full = dict(initial["full"])
        require(len(case["transfers"]) == 4, "Four authoritative material transfers required")
        for at, event in enumerate(case["transfers"]):
            receipt = selected_transfer(event["receipt"])
            observed = receipt["microfragment"]["observation"]
            rid = digest_value(observed["resource_id"])
            actual = next(r for r in event["after"]["actual"] if digest_value(r["resource_id"]) == rid)
            item = compact_transfer(receipt, actual)
            tx = digest_value(receipt["transaction"])
            require(tx not in active and item["resource"] not in {v["resource"] for v in active.values()} and
                    item["generation"] not in {v["generation"] for v in active.values()} and item["slot"] == at,
                    "Resource, destination generation, transaction or slot was reused before retirement")
            require(len(item["capture"]["atoms"]) == 64 and item["dimensions"]["rectangles"] == 16,
                    "Per-slot complete64-atom16-rectangle envelope missing")
            for atom in item["capture"]["atoms"]:
                key = (digest_value(item["capture"]["source_id"]), atom["source_index"])
                require(expected_full.pop(key, None) == tuple(atom[k] for k in PAYLOAD), "Exact coherent source debit missing/duplicated")
            active[tx] = item
            inv, _ = snapshot(event["after"], active, "actual")
            require(full_resource_key(event["after"]) == full_resource_key(case["initial"]), "Compact admission replaced an existing full resource")
            require(inv["full"] == expected_full and inv["native"] == initial["native"] and inv["complete"] == initial["complete"],
                    "Compact admission changed unowned matter or total custody")
            require(event["after"]["tick"] == case["initial"]["tick"] and
                    event["after"]["physics_step"] == case["initial"]["physics_step"], "Admission advances native/mechanical time")
        installed, shape_resources = snapshot(case["installed"], active, "actual")
        require(installed["full"] == expected_full and installed["complete"] == initial["complete"] and len(active) == 4 and
                sum(len(v["capture"]["atoms"]) for v in active.values()) == 256 and
                sum(v["dimensions"]["rectangles"] for v in active.values()) == 64,
                "Simultaneous complete aggregate envelope not established")
        require(len(shape_resources) == 3 and case["installed"]["helper"]["pooled_shapes"] == 3 and
                case["installed"]["helper"]["pooled_shape_references"] == 64, "Immutable rectangle reference reuse missing")
        require(case["capacity_refusal"].get("accepted") is False and case["capacity_refusal"].get("outcome") == "Capacity",
                "Fifth material slot did not conservatively refuse")
        refused, _ = snapshot(case["after_refusal"], active, "actual")
        require(refused == installed and case["after_refusal"]["actual"] == case["installed"]["actual"] and
                case["after_refusal"]["tick"] == case["installed"]["tick"] and
                case["after_refusal"]["physics_step"] == case["installed"]["physics_step"], "Capacity refusal changed material/resources/time")
        require(len(case["rows"]) == 64, "Incomplete maximum-population continuation")
        previous = case["installed"]
        for row in case["rows"]:
            inv, shapes = snapshot(row, active, "actual")
            require(full_resource_key(row) == full_resource_key(case["initial"]), "Maximum-population continuation replaced a full resource")
            require(row["tick"] == previous["tick"]+1 and row["physics_step"] == previous["physics_step"]+4,
                    "Aggregate native/mechanical clock skipped or repeated")
            require(inv["full"] == expected_full and inv["native"] == initial["native"] and inv["complete"] == initial["complete"] and
                    shapes == shape_resources, "Continuing aggregate changed custody or immutable shape resources")
            previous = row
        final, shapes = snapshot(case["final"], active, "actual")
        require(final["full"] == expected_full and final["native"] == initial["native"] and final["complete"] == initial["complete"] and
                case["final"]["tick"] == previous["tick"] and shapes == shape_resources, "Final aggregate ownership changed")
        before = {digest_value(r["resource_id"]): r for r in case["installed"]["actual"]}
        translations = {}
        for row in case["final"]["actual"]:
            rid = digest_value(row["resource_id"])
            distance = math.dist(row["pose"][:2], before[rid]["pose"][:2])
            require(distance > 0.5, "Declared moving maximum-size compact never translated")
            translations[str(rid)] = distance
        require(case["helper_resources_retired"] is True, "Shared shape references or compact resources leaked")
        space = next(iter(active.values()))["space"]
        disposal(case["whole_owner_retirement"], active, case["final"]["tick"], space)
        results.append({"case_id": case["case_id"], "configured_workers": case["workers_configured"],
                        "participating_workers": "NOT_MEASURED_BY_THIS_WITNESS", "full_bodies": 16,
                        "authoritative_compacts": 4, "atoms_per_compact": 64, "rectangles_per_compact": 16,
                        "aggregate_atoms": 256, "aggregate_rectangles": 64, "shared_immutable_shapes": 3,
                        "completed_native_intervals": 64, "compact_translation_cells": translations,
                        "exact_geometry_and_mass_properties": "PASS", "complete_material_partition": "PASS",
                        "fifth_slot_refusal": "PASS", "actual_whole_owner_disposal": "PASS",
                        "natural_retirement_and_reuse_at_maximum": "NOT_RUN_IN_THIS_SPECIMEN"})
    return {"schema": "cybersand.m5.renaissance2.compact-envelope.v1", "ok": True, "cases": results,
            "source_runtime_custody": "EXTERNAL_MANIFEST_REQUIRED", "general_trajectory_equivalence": "NOT_ADMITTED"}


def adverse(report):
    mutations = {
        "missing_case": lambda r: r["records"].pop(),
        "missing_interval": lambda r: r["records"][0]["rows"].pop(),
        "fifth_slot_admitted": lambda r: r["records"][0]["capacity_refusal"].update(accepted=True),
        "lost_authoritative_atom": lambda r: r["records"][0]["installed"]["inventory"]["micro_slots"][0]["inventory"].pop(),
        "lost_actual_shape": lambda r: r["records"][0]["installed"]["actual"][0]["shapes"].pop(),
        "changed_shared_shape": lambda r: r["records"][0]["installed"]["actual"][0]["shapes"][2]["half_extents"].__setitem__(1, 1),
        "duplicate_actual_resource": lambda r: r["records"][0]["installed"]["actual"][1].update(resource_id=r["records"][0]["installed"]["actual"][0]["resource_id"]),
        "stale_generation": lambda r: r["records"][0]["rows"][20]["inventory"]["micro_slots"][0]["observation"].update(destination_generation="99999"),
        "wrong_inertia": lambda r: r["records"][0]["rows"][20]["actual"][0].update(inertia=1),
        "invented_time": lambda r: r["records"][0]["rows"][20].update(physics_step=1),
        "missing_disposal": lambda r: r["records"][0]["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
    }
    refused = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report); mutate(changed)
        try: reduce_report(changed)
        except (AssertionError, ValueError, KeyError, TypeError, IndexError, StopIteration): refused.append(name)
        else: raise ValueError("Adverse envelope evidence accepted: " + name)
    return refused


def main():
    parser = argparse.ArgumentParser(); parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path); parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args(); text = args.log.read_text(encoding="utf-8")
    require("SCRIPT ERROR:" not in text, "Engine script error in original execution")
    rows = [json.loads(line.split(MARKER, 1)[1]) for line in text.splitlines() if MARKER in line]
    require(len(rows) == 1, "Exactly one terminal report required")
    result = reduce_report(rows[0])
    if args.adverse: result["adverse_evidence_refused"] = adverse(rows[0])
    output = json.dumps(result, indent=2) + "\n"
    if args.output: args.output.write_text(output, encoding="utf-8")
    else: print(output, end="")


if __name__ == "__main__": main()
