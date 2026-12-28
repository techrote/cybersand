#!/usr/bin/env python3
"""Narrow versioned Acid24/RedBrick severance oracle; closed inventory unchanged.

Register one authored native Acid24 input and the existing kernel's Acid/Brick
sinks per case, with actual material, geometry, accounting and time witnesses.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
from canonical import digest_value, integer, require
from reduce_engine import atoms, close, rectangle_rows, reduce_transfer
from reduce_lifecycle import counts, motion_ledger
from reduce_micro_material import inventory
from reduce_native_population import full_roster, snapshot_payload

SCHEMA = "cybersand.m5.native-acid-structural-severance.v1"
CASES = ("M5-supp-acid-severance-native-capacity-relief-001",
         "M5-supp-acid-severance-after-deposition-001")
MASK = (1 << 64)-1


def mix(value):
    value &= MASK
    value = ((value ^ (value >> 30))*0xbf58476d1ce4e5b9) & MASK
    value = ((value ^ (value >> 27))*0x94d049bb133111eb) & MASK
    return (value ^ (value >> 31)) & MASK


def opportunity(tick, x, y, wide):
    basis = ((x*0x9e3779b185ebca87) & MASK) ^ (((y << 23) | (y >> 41)) & MASK)
    phase = mix(basis ^ ((191*0xa0761d6478bd642f) & MASK)) % 2
    chosen = mix(basis ^ ((tick*0xd6e8feb86659fd93) & MASK) ^
                 ((40*0xa0761d6478bd642f) & MASK)) & 0xff
    susceptibility = mix(basis ^ ((tick*0xd6e8feb86659fd93) & MASK) ^
                         ((41*0xa0761d6478bd642f) & MASK)) & 0xff
    return tick % 2 == phase and chosen % 8 == 6 and (not wide or susceptibility <= 127)  # Existing neighbour (0,+1).


def shifted(value, changes):
    result = list(value)
    for material, amount in changes.items():
        result[material] += amount
    require(all(x >= 0 for x in result), "Registered chemical event exceeds inventory")
    return result


def accounting(before, after, allowed):
    require(set(before) == set(after), "Native accounting schema changed")
    for key in before:
        left, right = before[key], after[key]
        if isinstance(left, list):
            require(isinstance(right, list) and len(left) == len(right) == 256,
                    "Incomplete native accounting array")
            lower = -((1 << 53)-1) if key == "world_tick_delta" else 0
            left = [integer(x, "native accounting "+key, lower, (1 << 53)-1) for x in left]
            right = [integer(x, "native accounting "+key, lower, (1 << 53)-1) for x in right]
            require(left[0] == right[0] == 0, "Empty is not an accounted material")
            delta = {i: b-a for i, (a, b) in enumerate(zip(left, right)) if b != a}
            require(delta == allowed.get(key, {}), "Unregistered native accounting delta: "+key)
        else:
            if key != "scope":
                integer(left, "native accounting scalar "+key, 0, (1 << 53)-1)
                integer(right, "native accounting scalar "+key, 0, (1 << 53)-1)
            require(left == right, "Unregistered scalar native accounting delta: "+key)


def cell(row, position, payload, occupancy=0):
    require(row["position"] == list(position), "Native witness coordinate mismatch")
    observed = row["inspection"]
    require(observed.get("ok") is True and observed.get("owner") == "World" and
            tuple(observed[k] for k in ("material", "state_a", "state_b", "temperature")) == payload and
            row["stored_material"] == payload[0] and
            digest_value(row["rigid_body_id"]) == occupancy,
            "Actual native material, stored payload or coherent occupancy mismatch")


def physical(row, snapshot, resource, space):
    payload = snapshot_payload(snapshot)
    width = integer(snapshot["width"], "source storage width", 1, 16384)
    occupied = {(i % width, i // width) for i in payload}
    actual = set()
    for x, y, w, h in rectangle_rows(row["shapes"]):
        require(w > 0 and h > 0, "Invalid physical source shape")
        cells = {(x+dx, y+dy) for dx in range(w) for dy in range(h)}
        require(not actual.intersection(cells), "Overlapping physical geometry")
        actual.update(cells)
    require(actual == occupied and digest_value(row["resource_id"]) == resource and
            digest_value(row["instance_id"]) > 0 and digest_value(row["space_id"]) == space and
            row["mode"] == 2 and row["layer"] == row["mask"] == 1,
            "Actual source resource or exact occupied geometry mismatch")
    points = [(x+.5, y+.5) for x, y in occupied]
    n = len(points)
    com = [sum(p[a] for p in points)/n for a in (0, 1)]
    close(row["mass"], n, "chemical source unit-cell mass")
    close(row["inertia"], sum((x-com[0])**2+(y-com[1])**2+1/6 for x,y in points), "chemical source inertia")
    for got, expected in zip(row["com"], com):
        close(got, expected, "chemical source COM")
    require(row["pose"] == [snapshot["position_x"], snapshot["position_y"], 0, 0, 0, 0],
            "Chemical source moved outside stationary domain")


def idle_progress(row, expected):
    tick, step = row["entry_tick"], row["entry_physics_step"]
    require(inventory(row["entry_inventory"])["complete"] == expected,
            "Entry inventory differs from previous completed frontier")
    for observation in row["idle_intervals"]:
        tick, step = tick+1, step+4
        require(observation["accepted"] is True and observation["segments"] == 4 and
                observation["tick"] == tick and observation["physics_step"] == step and
                counts(observation["material_counts"]) == expected,
                "Idle progression changed custody or semantic time")
    require(tick+1 == row["opportunity_tick"] and row["before_inventory"]["tick"] == tick,
            "Acid opportunity was reached without completed native intervals")
    return step


def retirement(row, receipt, expected, cumulative):
    rest = row["retirement"]
    first = motion_ledger(receipt)
    require(first["active"] == 9 and first["admitted"] == cumulative and
            first["deposited"] == cumulative-9 and first["revoked"] == 0,
            "Native release overlaps unretired earlier claims or changes admission")
    require(rest["start_tick"] == receipt["tick"] and rest["start_physics_step"] == (receipt["tick"]-1)*4,
            "Release invents mechanical or native time")
    active, readbacks = 9, 0
    samples = rest["samples"]
    require(isinstance(samples, list) and 12 <= len(samples) <= 256,
            "Missing bounded continued motion and natural deposition")
    for offset, sample in enumerate(samples, 1):
        observed = motion_ledger(sample["status"])
        tick = receipt["tick"]+offset
        require(sample["active_before"] == active > 0 and 0 <= observed["active"] <= active and
                observed["admitted"] == cumulative and observed["revoked"] == 0 and
                sample["tick"] == sample["status"]["tick"] == tick and
                digest_value(sample["status"]["motion_frontier"]) == tick and
                digest_value(sample["status"]["debris"]["intervals"]) ==
                digest_value(receipt["debris"]["intervals"])+offset and
                sample["physics_step"] == rest["start_physics_step"]+4*offset and
                sample["full_body_count"] == 16 and counts(sample["material_counts"]) == expected,
                "Loaded progression lost time, material, resource or claim custody")
        interval = sample["interval"]
        require(interval["accepted"] is True and interval["completed_segments"] == 4 and
                interval["native_tick_before"] == tick-1 and interval["native_tick"] == tick,
                "Missing actual authoritative native interval")
        close(interval["consumed_delta"], 1/60, "mechanical interval duration")
        close(interval["native_consumed_delta"], 1/60, "native interval duration")
        for key in ("world_identity", "world_incarnation", "owner_generation", "motion_lane_generation"):
            require(digest_value(sample["status"][key]) == digest_value(receipt[key]),
                    "Loaded motion changed owner or World identity")
        actual = {digest_value(x["serial"]): x for x in sample["actual_motion"]}
        require(len(actual) == len(sample["actual_motion"]) == observed["active"],
                "Missing or duplicated actual native motion readback")
        for claim in sample["status"]["motion"]:
            serial = digest_value(claim["serial"])
            require(serial in actual, "Claim has no independent native payload witness")
            cell(actual[serial], tuple(int(x) for x in claim["position"]), (43,0,0,200))
            readbacks += 1
        active = observed["active"]
    last = motion_ledger(rest["final_status"])
    require(active == last["active"] == last["revoked"] == 0 and
            last["admitted"] == last["deposited"] == cumulative and
            rest["final_status"].get("motion_held") is False and
            rest["final_tick"] == receipt["tick"]+len(samples) and
            rest["final_physics_step"] == rest["start_physics_step"]+4*len(samples),
            "Natural retirement or final semantic frontier incomplete")
    before, after = inventory(row["credited_inventory"]), inventory(rest["final_inventory"])
    require(before == after and after["complete"] == expected,
            "Closed post-chemistry inventory changed during motion")
    cells = row["deposited_cells"]
    x = int(row["after_source"]["position_x"])+5
    positions = {tuple(c["position"]) for c in cells}
    require(len(cells) == 9 and positions == {(xx, yy) for xx in range(x,x+3) for yy in range(217,220)},
            "Actual settled cells are missing or not supported by the native floor")
    for observed_cell in cells:
        cell(observed_cell, tuple(observed_cell["position"]), (43,0,0,200))
    require(row["preserved_previous_deposits"] == row["previous_deposits"],
            "Fresh destruction displaced earlier settled payload")
    return {"loaded_intervals": len(samples), "direct_native_payload_readbacks": readbacks,
            "naturally_deposited_total": cumulative, "momentum_ledger": last,
            "complete_closed_inventory": "PASS", "prior_deposited_payload_preserved": "PASS"}


def reduce_acid_severance(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("chemistry_schema") == SCHEMA and
            report.get("canonical_405_matched_cases") == "NOT_RUN" and
            report.get("source_cut") == "EXISTING_NATIVE_ACID_ONLY",
            "Actual Acid terminal or registered scope is invalid")
    # This closed specimen contains only Wall, RedBrick and Acid. Verify every
    # extended counter before projecting into the historical custody oracle.
    wide = len(report["initial_inventory"]["complete_material_counts"]) == 512
    if wide:
        planes = {"material_counts", "complete_material_counts", "world_material_counts",
                  "authored_created", "authored_destroyed", "created", "destroyed", "emitted",
                  "expired", "ingested", "promoted", "reset_disposed", "setup_created", "world_tick_delta"}

        def project(value, key=None):
            if isinstance(value, dict):
                return {k: project(v, k) for k, v in value.items()}
            if isinstance(value, list):
                if key in planes:
                    require(len(value) == 512 and all(type(v) is int and v == 0 for v in value[256:]),
                            "Mixed widths or unexpected high material in Acid specimen")
                    return value[:256]
                return [project(v) for v in value]
            return value

        report = project(report)
    rows = report["records"]
    require(isinstance(rows, list) and [x["case_id"] for x in rows] == list(CASES),
            "Missing first severance or fresh destruction after deposition")
    initial = inventory(report["initial_inventory"])
    require(initial["complete"] == shifted([0]*256, {1:2048,43:304}) and
            initial["native"] == shifted([0]*256, {1:2048}) and
            len(initial["coherent"]) == 304 and not initial["held"] and not initial["micro"],
            "Unexpected initial material, sink, source or destination inventory")
    previous, previous_tick, previous_step = initial, 1, 0
    results, transactions, worlds = [], set(), set()
    for index, row in enumerate(rows):
        require(row["chemistry_schema"] == SCHEMA and row["source_cut"] == "EXISTING_NATIVE_ACID_ONLY" and
                row["entry_tick"] == previous_tick and row["entry_physics_step"] == previous_step and
                inventory(row["entry_inventory"]) == previous,
                "Fresh destruction does not continue the same complete inventory and frontier")
        step = idle_progress(row, previous["complete"])
        before, authored, after = (inventory(row[k]) for k in
                                   ("before_inventory", "before_chemistry", "after_chemistry"))
        require(before == previous and authored["coherent"] == before["coherent"] and
                authored["native"] == shifted(before["native"], {12:1}) and
                authored["complete"] == shifted(before["complete"], {12:1}),
                "Native Acid authoring changed unregistered material or source geometry")
        for state in (before, authored, after):
            require(not state["held"] and not state["micro"], "Unexpected authority before chemical severance")
        require(after["native"] == before["native"] and
                after["complete"] == shifted(before["complete"], {43:-1}),
                "Existing Acid24 event has additional unregistered material changes")
        accounting(row["before_accounting"], row["authored_accounting"], {"authored_created":{12:1}})
        accounting(row["authored_accounting"], row["after_accounting"], {"destroyed":{12:1,43:1}})
        source = digest_value(row["source_id"])
        source_before, source_after = row["before_source"], row["after_source"]
        require(source == index+1 == digest_value(source_before["id"]) == digest_value(source_after["id"]) and
                source_before["structural"] == 19 and source_after["structural"] == 18 and
                source_before["islands"] == 1 and source_after["islands"] == 2 and
                source_before["position_x"] == source_after["position_x"] == 19+28*index and
                source_before["position_y"] == source_after["position_y"] == 39 and
                source_before["width"] == source_after["width"] == 9,
                "Actual chemical source does not match registered connected-to-detached geometry")
        exact_before, exact_after = snapshot_payload(source_before), snapshot_payload(source_after)
        require(exact_before == {local: value for (sid, local), value in before["coherent"].items() if sid == source} and
                exact_after == {local: value for (sid, local), value in after["coherent"].items() if sid == source},
                "Actual source snapshots differ from the complete authoritative inventory")
        for key in ("session", "generation", "body_generation"):
            require(integer(source_before[key], "source "+key, 1, (1 << 53)-1) ==
                    integer(source_after[key], "source "+key, 1, (1 << 53)-1),
                    "Chemical severance changed the source incarnation or generation")
        for key in ("geometry_revision", "applied_physics_revision", "material_revision", "topology_revision"):
            require(integer(source_after[key], "source "+key, 1, (1 << 53)-1) ==
                    integer(source_before[key], "source "+key, 1, (1 << 53)-1)+1,
                    "Chemical source revision does not match the one committed severance")
        require(source_after["pose_serial"] == source_before["pose_serial"]+4,
                "Chemical source observation lost the four completed mechanical segments")
        expected_payload = dict(exact_before)
        require(expected_payload.pop(22)[:5] == (43,0,0,200,1) and expected_payload == exact_after,
                "Chemical source lost or changed more than its exact bridge atom")
        expected_coherent = dict(before["coherent"])
        require(expected_coherent.pop((source,22)) == exact_before[22] and expected_coherent == after["coherent"],
                "Complete coherent inventory differs from the registered one-cell chemical sink")
        tick, x = row["opportunity_tick"], 23+28*index
        require(integer(tick,"chemical tick",2,511) and opportunity(tick,x,40,wide) and
                (index != 0 or tick == (36 if wide else 8)) and row["edit_barrier"].get("ok") is True and
                row["authored_acid"].get("ok") is True,
                "Acid event is not an admitted existing lifecycle opportunity")
        cell(row["acid_empty"],(x,40),(0,0,0,200))
        cell(row["acid_before"],(x,40),(12,24,0,200))
        cell(row["acid_after"],(x,40),(0,0,0,200))
        require(digest_value(row["bridge_before"]["rigid_body_id"]) > 0,
                "Target was not protected actual coherent material before chemistry")
        cell(row["bridge_before"],(x,41),(0,0,0,200),digest_value(row["bridge_before"]["rigid_body_id"]))
        cell(row["bridge_after"],(x,41),(0,0,0,200))
        interval = row["chemical_interval"]
        native = interval["native_receipt"]
        require(interval.get("accepted") is True and interval["completed_segments"] == 4 and
                interval["native_tick"] == tick and native["native_tick_before"] == tick-1 and
                native["native_tick_completed"] is True and native["material_effects_committed"] is True and
                native["physics_step"] == step+4 and row["after_chemistry"]["tick"] == tick,
                "Missing actual owner interval for chemical commitment")
        close(interval["consumed_delta"],1/60,"chemical physical duration")
        close(interval["native_consumed_delta"],1/60,"chemical native duration")
        receipt = row["transfer"]
        reduced = reduce_transfer(receipt)
        full_roster(report,receipt,16)
        identity = (reduced["world_identity"],reduced["transaction"])
        require(identity not in transactions and reduced["atoms"] == 9 and reduced["native_tick"] == tick and
                digest_value(receipt["capture"]["source_id"]) == source,
                "Missing or duplicated actual chemically detached transfer")
        transactions.add(identity)
        worlds.add(reduced["world_identity"])
        resource, space = digest_value(receipt["source_resource_id"]), digest_value(receipt["physical_before"]["admitted_space_id"])
        require(digest_value(row["physical_before_chemistry"]["instance_id"]) ==
                digest_value(row["physical_after_chemistry"]["instance_id"]) ==
                digest_value(receipt["physical_before"]["instance_id"]),
                "Chemical source physical instance was replaced before capture")
        source_atoms = atoms(receipt["source_before"]["atoms"])
        require({atom["source_index"]: tuple(atom[k] for k in
                    ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
                 for atom in source_atoms} == exact_after,
                "Transfer source-before payload differs from the complete post-chemistry source")
        for key in ("session", "generation", "geometry_revision", "material_revision", "topology_revision"):
            require(digest_value(receipt["source_before"][key]) == source_after[key],
                    "Transfer source does not bind the completed chemical revision")
        physical(row["physical_before_chemistry"],source_before,resource,space)
        physical(row["physical_after_chemistry"],source_after,resource,space)
        require(row["physical_after_chemistry"]["shapes"] == receipt["physical_before"]["shapes"] and
                source_after["geometry_revision"] == digest_value(receipt["physical_before"]["geometry_revision"]),
                "Capture did not use the actual rebuilt post-chemistry parent")
        ordinary = row["ordinary_rigid_refusal"]
        require(ordinary.get("ok") is False and ordinary["full_body_count"] == 16 and
                ordinary["fragment_refusal_delta"] == 1 and
                ordinary["source_payload_before"] == ordinary["source_payload_after"] == source_after["payload_digest"] and
                (index != 0 or ordinary["parent_fragment_deferred"] is True),
                "Ordinary capacity refusal or retained source payload missing")
        held, held_inv, credited = row["held"], inventory(row["held_inventory"]), inventory(row["credited_inventory"])
        captured = atoms(receipt["capture"]["atoms"])
        require(held["phase"] == "SourceGeometryInstalled" and held["pending"] is True and
                held["held_atoms"] == held["committed_atoms"] == 9 and held["world_credited_atoms"] == 0 and
                held["native_credit"] == [] and atoms(held["held_inventory"]) == held_inv["held"] == captured and
                held["tick"] == receipt["tick"] and held["transaction"] == receipt["transaction"],
                "Missing actual source debit into exact committed held custody")
        retained = dict(after["coherent"])
        for atom in captured:
            require(retained.pop((source,atom["source_index"])) == tuple(atom[k] for k in
                    ("material","state_a","state_b","temperature","role","incarnation")),
                    "Captured atom differs from complete post-chemistry source inventory")
        require(held_inv["coherent"] == credited["coherent"] == retained and
                held_inv["native"] == after["native"] and credited["native"] == shifted(after["native"],{43:9}) and
                held_inv["complete"] == credited["complete"] == after["complete"] and
                not held_inv["micro"] and not credited["micro"] and not credited["held"],
                "Complete held-to-native partition is lost or counted twice")
        if index == 0:
            require(row["previous_deposits"] == [],"First destruction has unregistered earlier deposits")
        else:
            require(row["previous_deposits"] == rows[0]["deposited_cells"] and
                    tick > rows[0]["retirement"]["final_tick"],
                    "Second genuine chemical destruction did not follow first natural deposition")
        rest = retirement(row,receipt,after["complete"],9*(index+1))
        previous = inventory(row["retirement"]["final_inventory"])
        previous_tick, previous_step = row["retirement"]["final_tick"],row["retirement"]["final_physics_step"]
        results.append({"case_id":row["case_id"],"chemical_tick":tick,"source_id":str(source),
                        "chemistry":{"authored_native":{"12":1},"kernel_destroyed":{"12":1,"43":1},
                                     "other_material_deltas":{},"exact_source_bridge":22,"oracle":"PASS"},
                        "actual_parent_geometry":"19_TO_18_EXACT_CELLS_SAME_RID",
                        "ordinary_parent_deferred_flag":ordinary["parent_fragment_deferred"],
                        "transfer":reduced,"retirement":rest})
    final = inventory(report["final_inventory"])
    require(len(worlds) == 1 and final == previous and
            final["complete"] == shifted([0]*256,{1:2048,43:302}) and
            final["native"] == shifted([0]*256,{1:2048,43:18}) and len(final["coherent"]) == 284,
            "Final complete World/coherent inventory does not close through both registered chemical events")
    return {"schema":"cybersand.m5.acid-severance-independent-reduction.v1","chemistry_schema":SCHEMA,
            "ok":True,"records":results,"actual_full_bodies":16,"same_world":next(iter(worlds)),
            "registered_authored_acid_cells":2,"registered_acid_sinks":2,"registered_redbrick_sinks":2,
            "final_native_redbrick":18,"final_coherent_redbrick":284,"complete_material_custody":"PASS",
            "native_loaded_intervals":sum(x["retirement"]["loaded_intervals"] for x in results),
            "direct_native_payload_readbacks":sum(x["retirement"]["direct_native_payload_readbacks"] for x in results),
            "common_405_matched_cases":"NOT_RUN","physical_fidelity":"INCONCLUSIVE_EXPERIMENTAL_LATTICE",
            "lineage_scope":"Exact canonical source birth/due/incarnation at transfer; native scheduler establishes destination lifecycle. No persistent cross-representation native cell lineage.",
            "runtime_custody":"REQUIRES_EXTERNAL_EXACT_SOURCE_BUILD_AND_EXECUTION_MANIFESTS",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input",type=Path)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--marker",default="M5_ACID_SEVERANCE_RESULT")
    args = parser.parse_args()
    text = args.input.read_text(encoding="utf-8")
    if args.input.suffix == ".log":
        rows = [s[len(args.marker)+1:] for s in text.splitlines() if s.startswith(args.marker+" ")]
        require(len(rows) == 1,"Expected one actual Acid severance terminal")
        report = json.loads(rows[0])
    else:
        report = json.loads(text)
    result = reduce_acid_severance(report)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print(json.dumps({k:result[k] for k in ("ok","native_loaded_intervals","direct_native_payload_readbacks","complete_material_custody")}))


if __name__ == "__main__":
    main()
