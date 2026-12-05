#!/usr/bin/env python3
"""Independent two-generation recut scene readback, preserving every refusal."""
from __future__ import annotations
import argparse
import copy
import json
from pathlib import Path
import struct
from canonical import require
from reduce_compact_ui import census
from reduce_scene_gallery import SCENES

MARKER = "M5_RENAISSANCE_RECUT_GALLERY_RESULT "
CAPTURES = ["authored-beam", "released-compact", "clearance-refusal", "first-generation", "second-generation", "capacity-refusal"]


def state(row, atoms):
    active = census(row, atoms, expected_wall=4748)
    require(row["full_count"] == 1, "The retained full parent is missing")
    ledger = [0] * 256
    for name, sign in [("setup_created", 1), ("authored_created", 1), ("authored_destroyed", -1),
                       ("world_tick_delta", 1), ("created", 1), ("destroyed", -1), ("expired", -1), ("reset_disposed", -1)]:
        values = row["accounting"][name]
        require(len(values) == 256, "Recut ledger population truncated")
        ledger = [a + sign * b for a, b in zip(ledger, values)]
    require(ledger == row["counts"] and row["accounting"]["authored_created"][43] == 79
            and row["accounting"]["authored_destroyed"][43] == 79 - atoms, "Recut material/sink accounting does not close")
    for compact in active:
        raw = next((body for body in row["physical"] if str(body["resource_id"]) == str(compact["observation"]["resource_id"])), None)
        require(raw is not None and raw["mass"] == len(compact["inventory"]), "Compact material is not matched to its actual resource mass")
    return active


def atoms(rows):
    result = {}
    for row in rows:
        for atom in row["inventory"]:
            identity = atom["source_index"]
            require(identity not in result, "An original occupied source cell is duplicated")
            result[identity] = {key: value for key, value in atom.items() if key != "local_index"}
    return result


def generation(record, prior, source_atoms, total_before, total_after):
    require(record["accepted"] is True and record["atoms"] == source_atoms and 1 <= len(record["attempts"]) <= 12,
            "Bounded recut generation did not complete")
    for index, attempt in enumerate(record["attempts"]):
        before, after, selected, receipt = (attempt[key] for key in ["before", "after", "selected", "receipt"])
        state(before, total_before)
        require(before["tick"] == prior["tick"] + 12 and before["physics_step"] == prior["physics_step"] + 48
                and before["native_instance_id"] == prior["native_instance_id"], "A clearance interval was omitted or extra time advanced")
        source, target = selected["source"], selected["target"]
        require(source == before["compacts"][source["slot"]] and len(source["inventory"]) == source_atoms
                and target["slot"] == source["slot"] and target["observation"] == source["observation"]
                and target["atom"] in source["inventory"] and target["atom"]["local_index"] == selected["atom_index"]
                and selected["inspection"]["representation"] == "compact", "Cut target is not the actual occupied completed source")
        require(before["tick"] == after["tick"] and before["physics_step"] == after["physics_step"]
                and before["full"] == after["full"] and before["native_counts"] == after["native_counts"],
                "Recut attempt changes unaffected owners or time")
        if index + 1 < len(record["attempts"]):
            require(receipt["accepted"] is False and receipt["reason"] in
                    {"micro_split_actual_contact_free_source_required", "DestinationUnavailable", "micro_split_contact"}
                    and before == after, "Clearance refusal lost material or was hidden")
        else:
            state(after, total_after)
            require(receipt["accepted"] is True and receipt["phase"] == "Complete" and receipt["pending"] is False
                    and receipt["material_committed"] is True, "Recut commitment is incomplete")
            before_atoms, after_atoms = atoms(before["compacts"]), atoms(after["compacts"])
            removed = target["atom"]["source_index"]
            require(removed in before_atoms, "Selected removed material is absent")
            del before_atoms[removed]
            require(before_atoms == after_atoms, "Recut changes retained payload/schedule identities beyond the one authored sink")
            require(not after["compacts"][source["slot"]]["active"] and all(str(body["resource_id"]) != str(source["observation"]["resource_id"])
                    for body in after["physical"]), "Old compact slot/resource remains active")
            require(all(receipt["source_retirement"][key] is True for key in
                        ["body_freed", "derived_shape_references_released", "slot_released"]), "Actual source retirement is not acknowledged")
        prior = after
    return prior


def reduce_report(report):
    require(report.get("ok") is True and not report["failures"] and report["retired"] is True,
            "Actual recut scene or owner retirement failed")
    r = report["record"]
    require(r["key"] == "recut-workshop" and r["scenario"] == 20 and r["original_gallery_keys"] == [scene[0] for scene in SCENES],
            "Appended scene replaces or reorders an original gallery input")
    recipe = r["recipe"]
    require(recipe["gravity"] == 24 and recipe["hold_sources"] is False and recipe["expected_bodies"] == 1
            and recipe["ordinary_capacity"] == 16 and recipe["environment"] == "dry" and recipe["initial_zoom"] == 4,
            "Recut scene uses another capacity, environment or hidden source hold")
    require(r["bounded_search"]["maximum_attempts_per_generation"] == 12
            and r["bounded_search"]["intervals_before_each_attempt"] == 12 and r["bounded_search"]["segments"] == 4,
            "Predeclared finite clearance search changed")
    state(r["initial"], 79)
    initial = r["initial"]["full"][0]
    positions = {(initial["position"][0] + index % initial["width"], initial["position"][1] + index // initial["width"])
                 for index, material in enumerate(initial["materials"]) if material}
    expected = {(80 + block * 4 + x, 40 + y) for block in range(8) for x in range(3) for y in range(3)}
    expected.update((83 + neck * 4, 41) for neck in range(7))
    require(positions == expected and initial["rotation"] == 0 and initial["velocity"] == [0, 0, 0],
            "Authored eight-block beam input or initial motion changed")
    gravity_scale = struct.unpack("<f", struct.pack("<f", 24 / r["project_gravity"]))[0]
    require(r["project_gravity"] > 0 and len(r["body_properties"]) == 1
            and r["body_properties"][0]["freeze"] is False and r["body_properties"][0]["gravity_scale"] == gravity_scale,
            "Recut source is frozen or its gravity is silently disabled")
    state(r["after_impulse"], 79)
    impulse = r["impulse_event"]["receipt"]
    require(r["impulse_event"]["kind"] == "owner-impulse" and impulse["accepted"] is True
            and len(impulse["commands"]) == 1 and impulse["commands"][0]["kind"] == "impulse"
            and r["after_impulse"]["tick"] == r["initial"]["tick"] + 1
            and r["after_impulse"]["physics_step"] == r["initial"]["physics_step"] + 4
            and r["after_impulse"]["full"][0]["velocity"][2] != 0, "Actual bounded spin impulse did not execute")
    state(r["after_full_cut"], 78)
    state(r["after_transfer"], 78)
    require(r["transfer"].get("accepted") is True and r["transfer"]["phase"] == "Complete"
            and r["after_full_cut"]["tick"] == r["after_transfer"]["tick"] == r["after_impulse"]["tick"]
            and [len(row["inventory"]) for row in r["after_transfer"]["compacts"] if row["active"]] == [39],
            "Ordinary initial full cut/compact release changed time or material partition")
    refusal = r["initial_clearance_refusal"]
    require(refusal["before"] == refusal["after"] == r["after_transfer"] and refusal["receipt"]["accepted"] is False
            and refusal["receipt"]["reason"] in {"DestinationUnavailable", "micro_split_actual_contact_free_source_required", "micro_split_contact"},
            "Initial protected-source clearance refusal is omitted or mutates custody")
    first = generation(r["first_recut"], r["after_transfer"], 39, 78, 77)
    require(sorted(len(row["inventory"]) for row in first["compacts"] if row["active"]) == [19, 19], "First compact generation differs")
    second = generation(r["second_recut"], first, 19, 77, 76)
    require(second == r["final"] == r["before_capacity"] == r["after_capacity"]
            and sorted(len(row["inventory"]) for row in second["compacts"] if row["active"]) == [9, 9, 19]
            and r["capacity_receipt"]["accepted"] is False and r["capacity_receipt"]["reason"] == "Capacity"
            and "Capacity" in r["notice"], "Capacity refusal does not preserve all three retained compact owners")
    captures = report.get("captures", [])
    if captures:
        require([capture["case"] for capture in captures] == CAPTURES and report["display"] != "headless", "Recut capture population incomplete")
        for capture, expected_atoms in zip(captures, [79, 78, 78, 77, 76, 76]):
            state(capture["before"], expected_atoms)
            require(capture["saved"] is True and capture["before"] == capture["after"] and capture["zoom"] == 4
                    and [capture["width"], capture["height"]] == capture["display"]["rendered_viewport_pixels"],
                    "Actual recut capture changes custody or mismatches rendered dimensions")
            labels = {control["label"] for control in capture["controls"]}
            require({"View: 4×", "Focus selection", "Impulse selected", "Select next body",
                     "Complete pending transfer", capture["cut_label"]} <= labels,
                    "Rendered recut scene omits an essential visible action")
            for control in capture["controls"]:
                x, y, width, height = control["rectangle"]
                require(x >= 0 and y >= 0 and width > 0 and height > 0 and x + width <= 1920 and y + height <= 1080,
                        "Recut scene control is clipped outside the logical viewport")
    return {"schema": "cybersand.m5.recut-gallery.independent.v1", "ok": True, "status": "PASS",
            "engine": report["engine"], "platform": report["platform"], "assertions": report["checks"],
            "scene": "recut-workshop", "original_gallery_inputs": 9, "authored_cells": 79,
            "compact_generations": [[39], [19, 19], [9, 9, 19]], "final_full_atoms": 39,
            "authored_sinks": 3, "initial_native_wall_cells": 4748,
            "first_attempts": len(r["first_recut"]["attempts"]), "second_attempts": len(r["second_recut"]["attempts"]),
            "refusals_retained": len(r["first_recut"]["attempts"]) + len(r["second_recut"]["attempts"]) - 1,
            "final_tick": second["tick"], "selected_physics_steps": second["physics_step"],
            "rendered_status": "PASS" if captures else "NOT_RUN", "capacity_refusal": "PASS",
            "scope": "Bounded actual scene and two admitted recut generations; no general trajectory or physical owner acceptance"}


def adverse(report):
    mutations = {
        "original_gallery_replaced": lambda r: r["record"]["original_gallery_keys"].pop(),
        "capacity_increased": lambda r: r["record"]["recipe"].update(ordinary_capacity=32),
        "source_held": lambda r: r["record"]["recipe"].update(hold_sources=True),
        "unbounded_retry": lambda r: r["record"]["bounded_search"].update(maximum_attempts_per_generation=999),
        "gravity_disabled": lambda r: r["record"]["body_properties"][0].update(gravity_scale=0),
        "spin_not_executed": lambda r: r["record"]["impulse_event"]["receipt"].update(accepted=False),
        "hidden_clearance_interval": lambda r: r["record"]["first_recut"]["attempts"][0]["before"].update(tick=1),
        "refusal_wrote_material": lambda r: r["record"]["first_recut"]["attempts"][0]["after"]["counts"].__setitem__(43, 0),
        "wrong_selected_atom": lambda r: r["record"]["second_recut"]["attempts"][-1]["selected"]["target"]["atom"].update(material=1),
        "source_resource_not_freed": lambda r: r["record"]["second_recut"]["attempts"][-1]["receipt"]["source_retirement"].update(body_freed=False),
        "capacity_refusal_hidden": lambda r: r["record"]["capacity_receipt"].update(accepted=True),
    }
    if report.get("captures"):
        mutations["missing_rendered_generation"] = lambda r: r["captures"].pop(3)
        mutations["capture_advances_time"] = lambda r: r["captures"][0]["after"].update(tick=999)
        mutations["recut_control_offscreen"] = lambda r: r["captures"][0]["controls"][0].update(rectangle=[1900, 0, 80, 30])
    result = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError, KeyError, TypeError, AssertionError) as error:
            result.append({"case": name, "refused": True, "reason": str(error)})
        else:
            raise ValueError("Adverse recut gallery evidence accepted: " + name)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    lines = args.log.read_text(encoding="utf-8").splitlines()
    require(not any(line.startswith(("SCRIPT ERROR", "ERROR:")) for line in lines), "Actual engine reported runtime diagnostics")
    reports = [json.loads(line[len(MARKER):]) for line in lines if line.startswith(MARKER)]
    require(len(reports) == 1, "Exactly one actual recut gallery report required")
    result = reduce_report(reports[0])
    result["adverse_controls"] = adverse(reports[0])
    encoded = json.dumps(result, sort_keys=True, indent=2) + "\n"
    args.output.write_text(encoded, encoding="utf-8") if args.output else print(encoded, end="")


if __name__ == "__main__":
    main()
