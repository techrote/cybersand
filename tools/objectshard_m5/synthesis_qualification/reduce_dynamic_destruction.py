#!/usr/bin/env python3
"""Independent local-cell custody and rigid-motion arithmetic for moving cuts.

The existing 1e-5 actual-resource readback predicate is retained. It is not a
trajectory-equivalence tolerance. Erased material carries its own momentum out
of this observed subsystem; a cut is not a closed-mass conservation experiment.
"""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from canonical import digest_value, require, verify_exact_rectangles
from reduce_engine import atoms, body, close, grid_integer, mass_properties, reduce_source_partition, reduce_transfer, vector
from reduce_micro_roster import roster_inventory
from reduce_micro_reuse import selected_transfer
from reduce_destruction_tools import claim_cohort, disposal

MARKER = "M5_DYNAMIC_DESTRUCTION_RESULT "
PAYLOAD = ("material", "state_a", "state_b", "temperature", "role", "incarnation")


def full_resource_key(row):
    return sorted(tuple(digest_value(body[key]) for key in ("id", "resource_id", "space_id", "mode"))
                  for body in row["full_resources"])


def physical(record, payload, width, resource, space, pose, shape_resources=None):
    """Check actual shapes, including repeated references to immutable shapes.

    A shape RID may occur at several transforms. Every occurrence must cover
    exactly the authoritative cells; every use of that RID must have identical
    half extents. Repeated occupied coverage remains an error.
    """
    require(record.get("direct_state_available") is True and
            digest_value(record["resource_id"]) == resource and digest_value(record["space_id"]) == space,
            "Actual selected-space resource is absent")
    mass, cx, cy, inertia = mass_properties(payload, width)
    for name, expected in (("mass", mass), ("inertia", inertia),
                           ("effective_inverse_mass", 1/mass), ("effective_inverse_inertia", 1/inertia)):
        close(record[name], expected, "actual " + name)
    for name in ("com", "effective_local_com"):
        for got, expected in zip(vector(record[name], 2, name), (cx, cy)):
            close(got, expected, "actual " + name)
    for got, expected in zip(vector(record["pose"], 3, "pose") + vector(record["velocity"], 3, "velocity"), pose):
        close(got, expected, "actual completed motion")
    rectangles = []
    shapes = {} if shape_resources is None else shape_resources
    for shape in record["shapes"]:
        rid = digest_value(shape["resource_id"])
        half = vector(shape["half_extents"], 2, "rectangle half extents")
        require(rid > 0 and min(half) > 0, "Invalid actual rectangle resource")
        require(rid not in shapes or shapes[rid] == half, "Shared immutable shape changed geometry")
        shapes[rid] = half
        a, b, c, d, x, y = vector(shape["transform"], 6, "local rectangle transform")
        for got, expected in zip((a, b, c, d), (1, 0, 0, 1)):
            close(got, expected, "rectangle local basis")
        rectangles.append([grid_integer(v, "exact rectangle") for v in (x-half[0], y-half[1], 2*half[0], 2*half[1])])
    require(0 < len(rectangles) <= 512, "Unbounded actual shape count")
    verify_exact_rectangles(payload, width, rectangles)
    return {"mass": mass, "com": [cx, cy], "inertia": inertia, "rectangles": len(rectangles)}


def compact_transfer(original, actual):
    receipt = selected_transfer(original)
    source = reduce_source_partition(receipt, "coherent_micro")
    slot, capture = receipt["microfragment"], source["capture"]
    require(receipt["destination"] == "microfragment" and not receipt["native_credit"] and not receipt["held_inventory"] and
            receipt["full_body_count"] == receipt["active_full_body_count"] == 16, "Wrong compact destination custody")
    require(slot["active"] is True and slot["quarantined"] is False and
            (slot["capacity_slots"], slot["capacity_atoms"], slot["capacity_shapes"]) == (4, 64, 16), "Changed compact capacities")
    require(atoms(slot["inventory"]) == capture["atoms"], "Compact atoms differ from exact source capture")
    installation, observation = slot["installation"], slot["observation"]
    resource = digest_value(installation["resource_id"])
    require(resource > 0 and resource != source["resource"] and installation["installed"] is True and
            installation["verified"] is True and digest_value(installation["space_id"]) ==
            digest_value(installation["admitted_space_id"]) == source["space"], "Compact actual installation missing")
    for name, expected in (("transaction", receipt["transaction"]), ("destination_generation", receipt["destination_generation"]),
                           ("owner_generation", receipt["owner_generation"]), ("resource_id", resource),
                           ("space_id", source["space"]), ("component_digest", capture["component_digest"])):
        require(digest_value(observation[name]) == digest_value(expected), "Compact installation identity changed: " + name)
    require(digest_value(observation["completed_tick"]) == digest_value(slot["completed_native_tick"]) == source["tick"],
            "Compact admission advances native time")
    pose = vector(capture["proposed_pose"], 6, "inherited compact pose")
    for got, expected in zip(vector(installation["pose"], 6, "actual installation pose"), pose):
        close(got, expected, "actual compact installation")
    dimensions = physical(actual, capture["atoms"], capture["bounds"][2], resource, source["space"], pose)
    require(dimensions["rectangles"] <= 16, "Compact rectangle limit exceeded")
    for name, expected in (("component_digest", capture["component_digest"]), ("owner_generation", receipt["owner_generation"]),
                           ("destination_generation", receipt["destination_generation"])):
        require(digest_value(actual[name]) == digest_value(expected), "Independent compact identity changed")
    return {"source": source, "resource": resource, "space": source["space"], "capture": capture,
            "generation": digest_value(receipt["destination_generation"]), "slot": receipt["micro_slot"],
            "observation": observation, "dimensions": dimensions}


def snapshot(row, active, actual_key="compact_physical"):
    inv = roster_inventory(row["inventory"])
    require(row["full_count"] == 16 and len({key[0] for key in inv["full"]}) == 16 and not inv["held"],
            "Full population changed or material hidden in temporary custody")
    require(row["tick"] == row["inventory"]["tick"] == grid_integer(row["m5"]["tick"], "status tick"), "Mixed native frontiers")
    require(set(inv["compact"]) == set(active), "Missing/duplicate authoritative compact cohort")
    actual = {digest_value(p["resource_id"]): p for p in row[actual_key]}
    require(len(actual) == len(row[actual_key]) == len(active) and
            set(actual) == {a["resource"] for a in active.values()}, "Actual compact resource cohort changed")
    full = {digest_value(p["id"]): p for p in row["full_resources"]}
    full_resources = {digest_value(p["resource_id"]) for p in full.values()}
    spaces = {digest_value(p["space_id"]) for p in full.values()}
    require(len(full) == len(row["full_resources"]) == len(full_resources) == 16 and min(full_resources) > 0 and
            set(full) == {key[0] for key in inv["full"]} and len(spaces) == 1 and min(spaces) > 0 and
            not full_resources.intersection(actual) and all(p["mode"] == 2 and 0 < p["shape_count"] <= 512 for p in full.values()),
            "Actual full resources absent, duplicated or aliased by compact resources")
    require(not active or spaces == {a["space"] for a in active.values()}, "Full and compact resources inhabit different spaces")
    shapes = {}
    for tx, item in active.items():
        slot, payload = inv["compact"][tx]
        observation = slot["observation"]
        require(payload == item["capture"]["atoms"] and slot["slot"] == item["slot"] and
                digest_value(observation["resource_id"]) == item["resource"] and
                digest_value(observation["destination_generation"]) == item["generation"] and
                digest_value(observation["component_digest"]) == digest_value(item["capture"]["component_digest"]),
                "Compact material, slot, generation or resource changed")
        require(digest_value(slot["completed_native_tick"]) == row["tick"] and
                digest_value(observation["physics_step"]) == row["physics_step"] and
                row["tick"]-1 <= digest_value(observation["completed_tick"]) <= row["tick"], "Stale compact completed observation")
        dimensions = physical(actual[item["resource"]], payload, item["capture"]["bounds"][2], item["resource"],
                              item["space"], vector(observation["pose"], 6, "completed compact motion"), shapes)
        require(dimensions["rectangles"] <= 16 and actual[item["resource"]]["sleeping"] is observation["sleeping"],
                "Compact shape/sleep contract changed")
    claim_cohort(row["m5"])
    return inv, shapes


def full_source(row, identity):
    value = row["source"]
    require(value.get("accepted") is True and value["source"]["owns_inventory"] is True and
            digest_value(value["source"]["id"]) == identity and digest_value(value["completed_tick"]) == row["tick"] and
            digest_value(value["physics_step"]) == row["physics_step"], "Full payload readback is not current")
    payload = atoms(value["source"]["atoms"])
    width = grid_integer(value["bounds"][2], "source storage width")
    paired, direct = row["physical"], value["physical"]
    pose = vector(paired["pose"], 3, "parent pose") + vector(paired["velocity"], 3, "parent velocity")
    rid, space = digest_value(paired["resource_id"]), digest_value(paired["space_id"])
    body(direct, payload, width, pose, rid, digest_value(direct["instance_id"]), space,
         digest_value(value["source"]["geometry_revision"]), False)
    physical(paired, payload, width, rid, space, pose)
    inv = roster_inventory(row["inventory"])
    require({a["local_index"]: tuple(a[k] for k in PAYLOAD) for a in payload} ==
            {i: p for (owner, i), p in inv["full"].items() if owner == identity}, "Full observed material disagrees with complete census")
    return payload, width, pose


def world_point(pose, x, y):
    c, s = math.cos(pose[2]), math.sin(pose[2])
    return pose[0] + c*x-s*y, pose[1] + s*x+c*y


def point_velocity(pose, com, point):
    cx, cy = world_point(pose, *com)
    return pose[3]-pose[5]*(point[1]-cy), pose[4]+pose[5]*(point[0]-cx)


def momentum(record):
    pose = record["pose"] + record["velocity"]
    x, y = world_point(pose, *record["com"])
    px, py = record["mass"]*pose[3], record["mass"]*pose[4]
    return px, py, x*py-y*px+record["inertia"]*pose[5]


def moving_cut(event, identity, before, after):
    source_before, width, pose_before = full_source(event["before"], identity)
    source_after, after_width, pose_after = full_source(event["after"], identity)
    require(width == after_width and event["stale_generation_refusal"].get("ok") is False and
            event["receipt"].get("ok") is True and event["installation"].get("accepted") is True, "Cut refused or stale generation admitted")
    original = {a["local_index"]: a for a in source_before}
    retained = {a["local_index"]: a for a in source_after}
    cell = event["cell"]
    require(cell in original and retained == {i: a for i, a in original.items() if i != cell}, "Cut changed more than one exact local material tuple")
    before_source, after_source = event["before"]["source"]["source"], event["after"]["source"]["source"]
    require(all(digest_value(before_source[key]) == digest_value(after_source[key]) for key in ("id", "generation", "session")) and
            all(digest_value(after_source[key]) > digest_value(before_source[key]) for key in
                ("geometry_revision", "material_revision", "topology_revision")), "Cut lost parent identity or did not advance changed geometry")
    expected_full = dict(before["full"])
    require(expected_full.pop((identity, cell)) == tuple(original[cell][k] for k in PAYLOAD) and expected_full == after["full"],
            "Global full custody does not match the one local sink")
    expected_complete = list(before["complete"]); expected_complete[43] -= 1
    require(after["complete"] == expected_complete and after["native"] == before["native"] and after["compact"] == before["compact"],
            "Cut changed foreign ownership or complete material accounting")
    require(event["before"]["tick"] == event["after"]["tick"] and
            event["before"]["physics_step"] == event["after"]["physics_step"] and
            event["before"]["compact_physical"] == event["after"]["compact_physical"] and
            event["before"]["m5"]["motion"] == event["after"]["m5"]["motion"], "Cut advanced time or changed earlier material motion")
    require(event["before"]["physical"]["resource_id"] == event["after"]["physical"]["resource_id"] and
            abs(pose_before[2]) > 0.01 and abs(pose_before[5]) > 0.1, "Moving rotated parent/RID witness missing")
    for got, expected in zip(pose_after[:3] + [pose_after[5]], pose_before[:3] + [pose_before[5]]):
        close(got, expected, "cut preserves transform/spin")
    for index in retained:
        local = (index % width+.5, index//width+.5)
        point = world_point(pose_before, *local)
        old = point_velocity(pose_before, event["before"]["physical"]["com"], point)
        new = point_velocity(pose_after, event["after"]["physical"]["com"], point)
        for got, expected in zip(new, old): close(got, expected, "surviving occupied material-point velocity")
    removed_point = world_point(pose_before, cell % width+.5, cell//width+.5)
    vx, vy = point_velocity(pose_before, event["before"]["physical"]["com"], removed_point)
    sink = (vx, vy, removed_point[0]*vy-removed_point[1]*vx+pose_before[5]/6)
    old, new = momentum(event["before"]["physical"]), momentum(event["after"]["physical"])
    residual = [old[i]-new[i]-sink[i] for i in range(3)]
    for got, expected in zip([new[i]+sink[i] for i in range(3)], old): close(got, expected, "erased-material momentum balance")
    return {"cell": cell, "surviving_point_velocities_checked": len(retained),
            "erased_unit_cell_momentum": list(sink), "linear_and_angular_residual": residual}


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [], "Dynamic execution did not pass")
    require(len(report["records"]) == 2 and {r["case_id"] for r in report["records"]} ==
            {"M5-R2-dynamic-recursive-w1-001", "M5-R2-dynamic-recursive-w4-001"}, "Registered dynamic population changed")
    result = []
    for case in report["records"]:
        identity = digest_value(case["source_id"])
        initial = case["initial"]
        native = reduce_transfer(case["initial_native_transfer"])
        receipt = selected_transfer(case["initial_compact_transfer"])
        rid = digest_value(receipt["microfragment"]["observation"]["resource_id"])
        actual = next(r for r in initial["compact_physical"] if digest_value(r["resource_id"]) == rid)
        first = compact_transfer(receipt, actual)
        active = {digest_value(receipt["transaction"]): first}
        expected, _ = snapshot(initial, active)
        require(expected["complete"][43] == 302 and len(claim_cohort(initial["m5"])) == 9 and native["atoms"] == 9,
                "Earlier compact/native material is missing")
        full_source(initial, identity)
        previous = initial
        cuts = []

        def advance(rows, count):
            nonlocal previous
            require(len(rows) == count, "Incomplete registered dynamic intervals")
            for row in rows:
                inv, _ = snapshot(row, active); full_source(row, identity)
                require(full_resource_key(row) == full_resource_key(initial), "Continuing full resource identity changed")
                require(row["tick"] == previous["tick"]+1 and row["physics_step"] == previous["physics_step"]+4,
                        "Native or mechanical interval skipped/duplicated")
                require(inv["full"] == expected["full"] and inv["native"] == expected["native"] and
                        inv["complete"] == expected["complete"], "Unattributed matter changed during continuation")
                previous = row

        def event(record):
            nonlocal expected, previous
            before, _ = snapshot(record["before"], active)
            require(full_resource_key(record["before"]) == full_resource_key(initial) and
                    full_resource_key(record["after"]) == full_resource_key(initial), "Cut/transfer replaced an unrelated full resource")
            require(before["full"] == expected["full"] and before["complete"] == expected["complete"] and
                    record["before"]["tick"] == previous["tick"] and record["before"]["physics_step"] == previous["physics_step"],
                    "Destruction event does not follow registered completed frontier")
            if record["kind"] == "cut":
                after, _ = snapshot(record["after"], active)
                cuts.append(moving_cut(record, identity, before, after))
            else:
                require(record["kind"] == "transfer", "Unknown destruction event")
                transfer = selected_transfer(record["receipt"])
                rid = digest_value(transfer["microfragment"]["observation"]["resource_id"])
                actual = next(r for r in record["after"]["compact_physical"] if digest_value(r["resource_id"]) == rid)
                item = compact_transfer(transfer, actual); tx = digest_value(transfer["transaction"])
                require(tx not in active and item["resource"] not in {a["resource"] for a in active.values()}, "Compact resource/transaction reused")
                active[tx] = item; after, _ = snapshot(record["after"], active)
                remaining = dict(before["full"])
                for atom in item["capture"]["atoms"]:
                    require(remaining.pop((identity, atom["source_index"]), None) == tuple(atom[k] for k in PAYLOAD), "Fresh source capture does not own transferred atom")
                require(remaining == after["full"] and before["complete"] == after["complete"] and before["native"] == after["native"],
                        "Repeated transfer changes unrelated ownership")
                require(record["before"]["tick"] == record["after"]["tick"] and record["before"]["physics_step"] == record["after"]["physics_step"], "Transfer invents elapsed time")
                full_source(record["after"], identity)
                old = momentum(record["before"]["physical"]); kept = momentum(record["after"]["physical"]); child = momentum(actual)
                for i in range(3): close(kept[i]+child[i], old[i], "full-to-compact linear/angular momentum partition")
            expected = after; previous = record["after"]

        require([e["kind"] for e in case["events"]] == ["cut", "transfer", "cut", "cut", "cut", "transfer"], "Registered repeated-cut sequence changed")
        advance(case["launch_rows"], 4)
        event(case["events"][0]); event(case["events"][1])
        advance(case["separation_rows"], 22)
        require(len(case["continuation_rows"]) == 27, "Incomplete post-cut continuing population")
        for at in range(3):
            event(case["events"][at+2]); advance(case["continuation_rows"][at:at+1], 1)
        event(case["events"][5]); advance(case["continuation_rows"][3:], 24)
        final, _ = snapshot(case["final"], active)
        require(final["full"] == expected["full"] and final["native"] == expected["native"] and
                final["complete"] == expected["complete"] and case["final"]["tick"] == previous["tick"] and
                final["complete"][43] == 298 and len(active) == 3,
                "Final repeated destruction inventory differs")
        require(case["helper_resources_retired"] is True, "Actual compact resources not disposed")
        disposal(case["whole_owner_retirement"], active, case["final"]["tick"], first["space"])
        result.append({"case_id": case["case_id"], "configured_workers": case["workers_configured"],
                       "participating_workers": "NOT_MEASURED_BY_THIS_WITNESS", "full_bodies": 16, "compacts": 3,
                       "native_intervals": 53, "cut_sinks": cuts, "repeated_moving_component_transfers": [9, 3],
                       "material_custody": "PASS", "surviving_point_velocity": "PASS",
                       "erased_momentum_accounting": "PASS", "actual_resource_disposal": "PASS"})
    return {"schema": "cybersand.m5.renaissance2.dynamic-destruction.v1", "ok": True, "cases": result,
            "source_runtime_custody": "EXTERNAL_MANIFEST_REQUIRED", "readback_tolerance": "Existing actual-resource 1e-5 predicate",
            "general_trajectory_equivalence": "NOT_ADMITTED", "rotated_native_deposition": "NOT_SUPPORTED_BY_THIS_EXTENSION"}


def adverse(report):
    def consistent_wrong_velocity(value):
        after = value["records"][0]["events"][0]["after"]
        after["physical"]["velocity"][0] += 0.5
        after["source"]["physical"]["pose"][3] += 0.5
        after["source"]["physical"]["completed_source_pose"][3] += 0.5
    mutations = {
        "missing_case": lambda r: r["records"].pop(),
        "incomplete_execution": lambda r: r["records"][0]["continuation_rows"].pop(),
        "stale_generation_accepted": lambda r: r["records"][0]["events"][0]["stale_generation_refusal"].update(ok=True),
        "missing_sink": lambda r: r["records"][0]["events"][0]["after"]["inventory"]["complete_material_counts"].__setitem__(43, 302),
        "moving_parent_frozen": lambda r: r["records"][0]["events"][0]["before"]["physical"]["velocity"].__setitem__(2, 0),
        "changed_retained_velocity": lambda r: r["records"][0]["events"][0]["after"]["physical"]["velocity"].__setitem__(0, 999),
        "coherent_but_wrong_point_velocity": consistent_wrong_velocity,
        "missing_actual_full_resource": lambda r: r["records"][0]["final"]["full_resources"].pop(),
        "lost_compact_atom": lambda r: r["records"][0]["final"]["inventory"]["micro_slots"][0]["inventory"].pop(),
        "missing_actual_resource": lambda r: r["records"][0]["final"]["compact_physical"].pop(),
        "wrong_actual_mass": lambda r: r["records"][0]["continuation_rows"][7]["physical"].update(mass=999),
        "invented_native_tick": lambda r: r["records"][0]["launch_rows"][1].update(tick=99),
        "missing_disposal": lambda r: r["records"][0]["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
    }
    refused = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report); mutate(changed)
        try: reduce_report(changed)
        except (AssertionError, ValueError, KeyError, TypeError, IndexError, StopIteration): refused.append(name)
        else: raise ValueError("Adverse evidence accepted: " + name)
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
