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

from canonical import digest_value, integer, require
from reduce_engine import grid_integer, vector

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
]


def census(values):
    require(isinstance(values, list) and len(values) == 256, "Complete 256-slot observation required")
    result = [integer(v, "material census", 0, 1 << 31) for v in values]
    require(result[0] == result[10] == 0, "Empty/reserved identity claims material custody")
    return result


def observe(row):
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
    total, native = census(row["counts"]), census(row["world_counts"])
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
    for actual in row["physical"]:
        identity, resource = digest_value(actual["id"]), digest_value(actual["rid"])
        require(identity in bodies and identity not in physical and resource > 0 and
                digest_value(actual["space"]) == space and actual.get("installed") is True,
                "Actual coherent resource is missing, duplicate or in a foreign space")
        body = bodies[identity]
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
            "identity": (native_id, space), "water": quantity}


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
    require({"Reset selected scenario", "Single interval", "Select next body", "Remove marked supports",
             "Add marked reagent", "Cut selected", "Impulse selected", "Release compact", "Release native"} <= labels,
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


def reduce_report(report):
    require(report.get("schema") == "cybersand.m5.gallery.actual-engine.v1" and
            report.get("ok") is True and report.get("failures") == [] and report.get("retired") is True,
            "Actual gallery execution failed or did not retire")
    require(report.get("canonical_405_matched_cases") == "NOT_RUN", "Gallery launders original trajectory qualification")
    rows = report["records"]
    expected_ids = ["M5-R2-gallery-" + s[0] + "-v1" for s in SCENES] + ["M5-R2-gallery-material-tools-v1"]
    require([row["case_id"] for row in rows] == expected_ids, "Incomplete or replaced registered gallery population")
    worlds = set()
    summaries = []
    for row, (key, population, workers, authored, removed, environment) in zip(rows, SCENES):
        layout(row["layout"])
        require(row["key"] == key and row["expected_bodies"] == population and row["workers_requested"] == workers
                and row["environment"] == environment and row["segments"] == 4 and row["continued"] is True,
                "Registered scene/configuration/continuation changed")
        initial, final = observe(row["initial"]), observe(row["final"])
        require(initial["identity"] not in worlds and initial["identity"] == final["identity"], "Gallery reused or replaced an active World")
        worlds.add(initial["identity"])
        expected = [authored.get(i, 0) for i in range(256)]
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
            observed = observe(row["after_support"])
            require(observed["identity"] == initial["identity"] and observed["tick"] == initial["tick"]
                    and observed["counts"] == expected, "Support action mutates other material or advances time")
            refusal = row["support_repeat_refusal"]
            require(refusal.get("accepted") is False and refusal["reason"] == "marked_support_changed", "Stale marker can erase replacement matter")
        if environment == "acid":
            require(row["reagent_queue"].get("accepted") is True and row["reagent_queue"]["queued_cells"] == 3 and
                    row["reagent_repeat_refusal"].get("accepted") is False, "Native Acid source/occupied-inlet refusal missing")
            require(len(native_cells(row["reagent_readback"], 12)) == 3 and
                    all(cell["actual"]["state_a"] == 255 and cell["actual"]["state_b"] == 0
                        and cell["actual"]["temperature"] == 200 for cell in row["reagent_readback"]),
                    "Acid charge payload changed")
            expected[12] += 3
            total_loss = 0
            for material in (7, 43, 62):
                loss = initial["counts"][material] - final["counts"][material]
                require(0 < loss <= 99 and integer(row["observed_corrosion_losses"][str(material)], "recorded corrosion", 0, 99) == loss,
                        "Actual independent material corrosion missing or inconsistent")
                require(row["final"]["accounting"]["destroyed"][material] - row["initial"]["accounting"]["destroyed"][material] == loss,
                        "Chemical material sink is not attributed to the native reaction")
                expected[material] -= loss
                total_loss += loss
            require(final["counts"] == expected and len(final["bodies"]) > population, "Chemical severance failed material census or continuing fragment admission")
            acid = row["final"]["acid"]
            require(len(acid) == 3 and len({tuple(a["position"]) for a in acid}) == 3 and
                    all(a["actual"]["owner"] == "World" and a["actual"]["material"] == 12 for a in acid),
                    "Complete direct native Acid inventory missing")
            require(sum(integer(a["actual"]["state_a"], "Acid strength", 0, 255) for a in acid) == 765 - 24 * total_loss,
                    "Existing native Acid strength debit does not account for material dissolution")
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
                          "environment": environment, "status": "PASS"})
    tools = rows[-1]
    layout(tools["expanded_layout"], expanded=True)
    require(tools["tool_readback"][0]["stored_material"] == 1 and tools["tool_readback"][1]["stored_material"] == 3
            and tools["tool_readback"][1]["actual"]["state_a"] == 255 and tools["tool_readback"][2]["stored_material"] == 8
            and tools["tool_readback"][2]["actual"]["temperature"] == 1200, "Environmental authoring payload changed")
    inspections = tools["native_inspection"]
    require(len(inspections) == 3, "Missing direct native environmental inspection")
    authored_tools = census(tools["initial"]["counts"])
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
        require(census(inspection["before"]) == census(inspection["after"]) == authored_tools,
                "Material inspection alters actual native/coherent inventory")
    ignited, retained, continued = (observe(tools[k]) for k in ("ignited", "after_stateful_refusal", "thermal_after"))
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
    expected_compact = [0] * 256
    expected_compact[1], expected_compact[43] = 2048, 815
    require(census(compact["before"]) == census(compact["after"]) == expected_compact,
            "Compact inspection changes the complete material census")
    captures = report.get("captures", [])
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
    return {"schema": "cybersand.m5.gallery.independent-readback.v1", "ok": True,
            "engine": report["engine"], "platform": report["platform"], "scenes": summaries,
            "authoring_and_stateful_refusal": "PASS", "actual_assertions": report["checks"],
            "captures": report.get("captures", []), "canonical_405_matched_cases": "NOT_RUN",
            "scope": "Bounded authored scene input, exact material/resource/clock readback and native environmental interaction"}


def adverse(report):
    mutations = {
        "missing_scene": lambda r: r["records"].pop(0),
        "failed_execution": lambda r: r.update(ok=False),
        "unretired_owner": lambda r: r.update(retired=False),
        "trajectory_laundering": lambda r: r.update(canonical_405_matched_cases="PASS"),
        "changed_worker_config": lambda r: r["records"][0].update(workers_requested=6),
        "missing_resource": lambda r: r["records"][0]["initial"]["physical"].pop(),
        "wrong_space": lambda r: r["records"][0]["initial"]["physical"][0].update(space="0"),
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
    }
    if report.get("captures"):
        mutations.update({
            "missing_rendered_scene": lambda r: r["captures"].pop(),
            "unsaved_rendered_scene": lambda r: r["captures"][0].update(saved=False),
            "wrong_rendered_viewport": lambda r: r["captures"][0]["display"].update(rendered_viewport_pixels=[960,540]),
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
