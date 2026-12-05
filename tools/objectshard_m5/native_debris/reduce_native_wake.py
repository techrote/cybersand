#!/usr/bin/env python3
"""Independent actual-engine native support removal and fresh-motion oracle.

Fresh motion is distinct from a material transfer. Actual Registry transfers
use the original canonical oracle; motion readmission must change neither
matter, selected-mechanical time nor the completed native frontier.
"""
from __future__ import annotations
import argparse
import copy
import json
from pathlib import Path

from reduce_renaissance_native import (
    amount, check_transfer, coherent_identities, counts, cut_inventory, digest_value,
    direct_claims, inventory, motion, owner_identity, preserve, require, timing, snapshot_payload, grid_integer,
)
from reduce_engine import rectangle_rows
from reduce_native_population import deposited_payloads, full_roster

MARKER = "M5_RENAISSANCE_NATIVE_WAKE "
CASE = "renaissance-native-explicit-support-wake"
REFUSALS = {
    "duplicate-native-wake": "native_wake_duplicate_cell",
    "protected-native-wake": "native_wake_protected_or_already_claimed",
    "empty-native-wake": "native_wake_ambient_structural_payload_required",
    "outside-native-wake": "native_wake_position_outside_world",
    "capacity-native-wake": "native_wake_cell_capacity",
    "stale-world-native-wake": "native_wake_stale_world_or_tick",
    "stale-tick-native-wake": "native_wake_stale_world_or_tick",
    "payload-aba-native-wake": "native_wake_stale_payload_witness",
    "already-claimed-native-wake": "native_wake_protected_or_already_claimed",
}


def observation(value, expected=None, identities=None):
    actual = counts(value["material_counts"])
    require(actual == inventory(value["material_readback"], identities),
            "Complete actual native/coherent inventory differs")
    if expected is not None:
        require(actual == expected, "Unregistered native wake material source or sink")
    require(value["status"]["tick"] == amount(value["tick"], "completed native frontier"),
            "Detached native status does not match actual World frontier")
    if "debris" in value["status"]:
        motion(value["status"])
    return actual


def unchanged(before, after):
    for key in ("tick", "physics_step", "world_hash", "material_counts", "material_readback"):
        require(before[key] == after[key], "Native wake changed actual "+key)


def payloads(rows, material, size):
    require(isinstance(rows, list) and len(rows) == size, "Incomplete actual native payload cohort")
    result = {}
    for cell in rows:
        at = (amount(cell["x"], "native x", 0, 511), amount(cell["y"], "native y", 0, 255))
        require(at not in result and tuple(cell[k] for k in ("material", "state_a", "state_b", "temperature", "mask")) ==
                (material, 0, 0, 200, 0), "Changed, duplicated or protected actual native payload")
        result[at] = cell
    return result


def witnesses(record):
    require(record["accepted"] is True and record["owns_material"] is False and
            record["wake_contract"] == "cybersand.m5.native-wake.v1" and
            digest_value(record["native_world_identity"]) > 0,
            "Invalid actual current-native observation contract")
    cells = record["cells"]
    require(isinstance(cells, list) and len(cells) == 9, "Incomplete current-native wake witnesses")
    result = {}
    for cell in cells:
        point = (amount(cell["x"], "witness x", 0, 511), amount(cell["y"], "witness y", 0, 255))
        require(point not in result and tuple(cell[k] for k in ("material", "state_a", "state_b", "temperature")) ==
                (43, 0, 0, 200) and cell["native_occupancy"] is False,
                "Duplicate or changed native wake payload witness")
        identity = tuple(digest_value(cell[k]) for k in ("watch_generation", "watch_incarnation", "write_revision"))
        require(min(identity) > 0, "Missing actual native coordinate write witness")
        result[point] = identity
    return result


def terrain_coverage(rows, targets, space):
    require(isinstance(rows, list) and rows, "Missing actual installed native terrain")
    resources = set()
    result = {point: 0 for point in targets}
    for chunk in rows:
        resource = digest_value(chunk["resource_id"])
        require(resource > 0 and resource not in resources and digest_value(chunk["space_id"]) == space and
                (chunk["layer"], chunk["mask"]) == (1, 1), "Invalid actual terrain resource or space")
        resources.add(resource)
        for x, y, width, height in rectangle_rows(chunk["shapes"]):
            require(width > 0 and height > 0, "Invalid actual native terrain shape")
            for point in result:
                result[point] += int(x <= point[0] < x+width and y <= point[1] < y+height)
    return result



def preparation_payloads(value, observation_value, identities):
    native = value["native"]
    require(isinstance(native,list), "Complete pre/post preparation native payload required")
    coordinates, native_counts = set(), [0]*256
    for cell in native:
        require(isinstance(cell,list) and len(cell) == 8, "Malformed preparation native tuple")
        at = (amount(cell[0],"native payload x",0,511),amount(cell[1],"native payload y",0,255))
        material = amount(cell[2],"native payload material",1,255)
        require(at not in coordinates and material in (1,43) and cell[3:7] == [material,0,0,200] and cell[7] is True,
                "Duplicate/changed native payload during completed composition preparation")
        coordinates.add(at)
        native_counts[material] += 1
    require(native_counts == counts(observation_value["material_readback"]["native_material_counts"]),
            "Preparation raw native payload does not close complete native census")
    raw = value["coherent"]
    require(isinstance(raw,list) and len(raw) == 16, "Complete retained source payloads required at preparation")
    expected, source_masks, seen = {}, {}, set()
    inventory_rows = {digest_value(body["id"]):body for body in observation_value["material_readback"]["coherent"]}
    for source in raw:
        identity = digest_value(source["id"])
        require(identity in identities and identity not in seen and digest_value(source["generation"]) == identities[identity],
                "Preparation changed source identity/generation")
        seen.add(identity)
        stored = snapshot_payload(source)
        materials = inventory_rows[identity]["materials"]
        materials = json.loads(materials) if isinstance(materials,str) else materials
        require({index:cell[0] for index,cell in stored.items()} ==
                {index:int(material) for index,material in enumerate(materials) if material},
                "Preparation retained raw payload differs from independently observed census")
        require(source["rotation"] == 0, "This controlled occupancy preparation requires actual zero-angle source poses")
        px,py = grid_integer(source["position_x"],"source completed x"),grid_integer(source["position_y"],"source completed y")
        width = amount(source["width"],"source width",1,16384)
        for index,cell in stored.items():
            require(cell[:5] == (43,0,0,200,1), "Changed retained structural payload during preparation")
            at = (px+index%width,py+index//width)
            require(at not in expected and at not in coordinates, "Prepared full/native material overlap")
            expected[at] = identity
        source_masks[identity] = set()
    masks = {}
    for cell in value["masks"]:
        require(isinstance(cell,list) and len(cell) == 3, "Malformed actual native occupancy row")
        at = (amount(cell[0],"mask x",0,511),amount(cell[1],"mask y",0,255))
        require(at not in masks and at in expected, "Unexpected/duplicate coherent occupancy")
        masks[at] = amount(cell[2],"actual coherent mask identity",1,4096)
        source_masks[expected[at]].add(masks[at])
    return expected,masks,source_masks


def composition_preparation(row, identities, expected_counts, settled_positions):
    prep = row["composition_preparation"]
    before,after = prep["before"],prep["after"]
    observation(before,expected_counts,identities)
    observation(after,expected_counts,identities)
    for key in ("tick","physics_step","material_counts","material_readback"):
        require(before[key] == after[key], "Completed occupancy preparation changed matter or semantic time")
    require(motion(before["status"]) == motion(after["status"]) and
            owner_identity(before["status"]) == owner_identity(after["status"]),
            "Completed occupancy preparation altered existing native motion custody")
    left,right = prep["before_payloads"],prep["after_payloads"]
    require(left["native"] == right["native"] and left["coherent"] == right["coherent"],
            "Completed occupancy preparation changed raw native/coherent material state")
    expected,before_masks,_ = preparation_payloads(left,before,identities)
    after_expected,after_masks,groups = preparation_payloads(right,after,identities)
    require(expected == after_expected and before_masks == after_masks and set(after_masks) == set(expected) and
            all(len(ids) == 1 for ids in groups.values()) and
            len({next(iter(ids)) for ids in groups.values()}) == 16,
            "Successful inspection changed the complete sixteen-body occupancy footprint")
    require(before["world_hash"] != after["world_hash"],
            "Physical-state hash failed to witness the completed composition/activity refresh")
    witnessed = witnesses(prep["receipt"])
    require(set(witnessed) == settled_positions and digest_value(prep["receipt"]["completed_tick"]) == before["tick"],
            "Prepared native wake witnesses do not match the actual current settled material")
    duplicate = next(value for value in row["refusals"] if value["case_id"] == "duplicate-native-wake")
    require(duplicate["after"]["world_hash"] == before["world_hash"] and duplicate["after"]["tick"] == before["tick"],
            "Malformed duplicate request mutated occupancy before explicit preparation")
    protected = next(value for value in row["refusals"] if value["case_id"] == "protected-native-wake")
    require(protected["before"]["world_hash"] == after["world_hash"] and protected["before"]["tick"] == after["tick"],
            "Refusal controls did not use the actual explicitly prepared completed frontier")
    return {"native_cells":len(right["native"]),"coherent_cells":len(expected),
            "before_mask_cells":len(before_masks),"after_mask_cells":len(after_masks),
            "zero_material_or_time":"PASS","derived_physical_hash_changed":True}


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("canonical_405_matched_cases") == "NOT_RUN", "Native wake engine specimen did not pass")
    rows = report["records"]
    require(isinstance(rows, list) and len(rows) == 1 and rows[0]["case_id"] == CASE,
            "Missing actual native wake specimen")
    row = rows[0]
    require(row["automatic_wake"] is False, "Explicit current-native wake mislabelled automatic")
    identities = coherent_identities(row["initial"]["material_readback"])
    initial = observation(row["initial"], identities=identities)
    expected_first = cut_inventory(row["first_cut"], initial)
    first, second = row["first_transfer"], row["second_transfer"]
    _, first_ids = check_transfer(first, {}, 43)
    require(full_roster(row, first, 16) == set(identities),
            "Authoritative material and actual physical roster differ")
    settled = row["settled"]
    observation(settled, expected_first, identities)
    require(not motion(settled["status"]) and digest_value(settled["status"]["debris"]["deposited"]) == 9,
            "Initial released material did not naturally retire")
    before = payloads(row["deposited_before"], 43, 9)
    require(set(before) == {(x, y) for x in range(24, 27) for y in range(43, 46)},
            "Initial deposited matter is not exactly supported above removable terrain")
    removal = row["support_removal"]
    require(removal["before"] == settled, "Support mutation lacks the actual prior completed frontier")
    expected_removed = list(expected_first)
    expected_removed[1] -= 3
    observation(removal["after"], expected_removed, identities)
    require(removal["before"]["tick"] == removal["after"]["tick"] and
            removal["before"]["physics_step"] == removal["after"]["physics_step"],
            "Support removal advanced simulation time")
    supports = payloads(removal["cells_before"], 1, 3)
    require(set(supports) == {(x, 46) for x in range(24, 27)} and
            set(payloads(removal["cells_after"], 0, 3)) == set(supports),
            "Support removal did not debit exactly the actual three Wall cells")
    space = digest_value(first["physical_before"]["admitted_space_id"])
    require(set(terrain_coverage(removal["terrain_before"], supports, space).values()) == {1} and
            set(terrain_coverage(removal["terrain_after"], supports, space).values()) == {0},
            "Actual selected-backend support geometry did not follow native removal")
    prepared_composition = composition_preparation(row,identities,expected_removed,set(before))
    old_witness, new_witness = witnesses(row["first_witness"]), witnesses(row["after_aba_witness"])
    require(set(old_witness) == set(new_witness) == set(before), "Wake targets differ from actual settled matter")
    changed = [point for point in old_witness if old_witness[point] != new_witness[point]]
    require(len(changed) == 1 and all(old_witness[p][:2] == new_witness[p][:2] for p in old_witness) and
            new_witness[changed[0]][2] > old_witness[changed[0]][2],
            "Equal-payload ABA was not observed by the actual per-coordinate journal")
    intermediate = row["aba_intermediate"]
    require(row["aba_kind"] == "temperature-200-201-200" and len(intermediate) == 1 and
            (intermediate[0]["x"], intermediate[0]["y"]) == changed[0] and
            tuple(intermediate[0][k] for k in ("material", "state_a", "state_b", "temperature", "mask")) ==
            (43, 0, 0, 201, 0), "Actual intermediate numerical-temperature ABA was not independently read")
    expected_final = cut_inventory(row["second_cut"], expected_removed)
    _, second_ids = check_transfer(second, settled["status"], 43)
    full_roster(row, second, 16)
    require(first_ids.isdisjoint(second_ids) and first["capture"]["source_id"] != second["capture"]["source_id"],
            "Independent second native release reused source or retired motion identity")
    wake_before, wake_after, receipt = row["wake_before"], row["wake_after"], row["wake_receipt"]
    observation(wake_before, expected_final, identities)
    observation(wake_after, expected_final, identities)
    unchanged(wake_before, wake_after)
    require(motion(wake_before["status"]) == motion(second) and owner_identity(wake_before["status"]) == owner_identity(second),
            "Wake is not bound to actual earlier active release")
    added = preserve(wake_before["status"], wake_after["status"])
    require(len(added) == 9 and added.isdisjoint(first_ids | second_ids) and min(added) > max(first_ids | second_ids),
            "Fresh native wake reused retired identities or failed complete bounded admission")
    require(receipt["accepted"] is True and receipt["wake_admitted"] == receipt["wake_active_before"] == 9 and
            receipt["wake_contract"] == "cybersand.m5.native-wake.v1" and
            digest_value(receipt["wake_completed_tick"]) == wake_before["tick"] and
            receipt["wake_native_world_identity"] == row["after_aba_witness"]["native_world_identity"] and
            receipt["wake_cells"] == row["after_aba_witness"]["cells"] and
            owner_identity(receipt) == owner_identity(wake_after["status"]) and
            motion(receipt) == motion(wake_after["status"]),
            "Actual wake receipt differs from current payload witness/completed motion observation")
    live = motion(receipt)
    require({live[k][0] for k in added} == set(before) and all(live[k][1:] == ((0, 0), 43) for k in added),
            "Fresh native admission changed positions/material or invented inherited impulse")
    refusals = row["refusals"]
    require(len(refusals) == len(REFUSALS) and {r["case_id"] for r in refusals} == set(REFUSALS),
            "Incomplete consequential native wake refusal set")
    for refusal in refusals:
        actual = refusal["receipt"]
        require(actual.get("accepted") is not True and actual.get("reason") == REFUSALS[refusal["case_id"]],
                "Expected actual native wake refusal not observed")
        unchanged(refusal["before"], refusal["after"])
        require(motion(refusal["before"]["status"]) == motion(refusal["after"]["status"]),
                "Refused native wake changed earlier live motion")
        observation(refusal["before"], identities=identities)
        observation(refusal["after"], identities=identities)
        if refusal["case_id"] == "protected-native-wake":
            require(len(refusal["actual_targets"]) == 1 and refusal["actual_targets"][0]["mask"] > 0,
                    "Protected wake refusal lacks actual current coherent occupancy")
        if refusal["case_id"] == "capacity-native-wake":
            require(len(refusal["actual_targets"]) == 257, "Wake capacity refusal lacks actual oversized input")
    values = row["samples"]
    require(isinstance(values, list) and 4 < len(values) <= 363, "Missing actual continued native intervals")
    permitted, retired, previous = set(first_ids), set(), set(first_ids)
    elapsed, loaded, idle = [], [], 0
    phase_rank = {"first-deposition": 0, "unsupported-idle": 1, "readmitted-deposition": 2}
    previous_phase = 0
    for offset, sample in enumerate(values, 1):
        require(sample.get("ok") is True and sample["tick"] == first["tick"]+offset and
                sample["segments"] == 4 and sample["full_body_count"] == 16 and
                digest_value(sample["status"]["debris"]["intervals"]) == offset,
                "Skipped native interval or changed selected-mechanical cohort")
        phase = sample["phase"]
        require(phase in phase_rank and phase_rank[phase] >= previous_phase, "Native lifecycle phase moved backward")
        previous_phase = phase_rank[phase]
        expected = {"first-deposition": expected_first, "unsupported-idle": expected_removed,
                    "readmitted-deposition": expected_final}[phase]
        require(counts(sample["material_counts"]) == inventory(sample["material_readback"], identities) == expected,
                "Actual loaded/idle interval complete material custody differs")
        if sample["tick"] == wake_after["tick"]+1:
            permitted.update(second_ids | added)
            previous = set(second_ids | added)
        current = direct_claims(sample)
        require(owner_identity(sample["status"]) == owner_identity(first) and
                set(current) <= permitted and not set(current) & retired,
                "Unknown, foreign or resurrected native motion identity")
        active_before = bool(previous)
        retired.update(previous-set(current))
        previous = set(current)
        elapsed.append(amount(sample["interval_usec"], "actual interval duration"))
        if phase == "unsupported-idle":
            idle += 1
            require(not current and not active_before and digest_value(sample["status"]["debris"]["admitted"]) == 9 and
                    settled["tick"] < sample["tick"] <= settled["tick"]+3,
                    "Unsupported settled matter automatically regained motion")
        else:
            require(active_before, "Idle interval mislabelled loaded native activity")
            loaded.append(elapsed[-1])
    require(idle == 3 and len(permitted) == 27, "Explicit wake campaign omitted idle proof or later admissions")
    final = row["final"]
    observation(final, expected_final, identities)
    require(final["status"] == values[-1]["status"] and not motion(final["status"]) and
            digest_value(final["status"]["debris"]["deposited"]) == 27 and len(retired) == 27,
            "Readmitted and earlier native material did not both naturally deposit")
    final_positions = deposited_payloads(row["deposited_after"], 9, set(range(24, 27)))
    deposited_payloads(row["second_deposited"], 9, set(range(52, 55)))
    require(min(y for _, y in final_positions) > max(y for _, y in before),
            "Fresh wake did not carry the selected material to lower support")
    published = report["completed_transfers"]
    require(len(published) == 2 and [r["transfer"] for r in published] == [first, second],
            "Actual Registry transfer receipts not uniquely attributable")
    return {"schema":"cybersand.m5.renaissance-native-wake-reduction.v1","ok":True,"case_id":CASE,
            "actual_full_bodies":16,"registry_transferred_cells":18,"fresh_native_wake_cells":9,
            "preserved_earlier_active_claims":9,"natural_depositions":27,"actual_refusals":len(refusals),
            "complete_material_custody":"PASS","actual_support_geometry_removal":"PASS","completed_occupancy_preparation":prepared_composition,
            "completed_intervals":len(values),"unsupported_idle_intervals":idle,
            "wake_admission":timing([amount(row["wake_usec"], "complete wake admission duration")],
                                    "complete synchronous motion-only owner wake request"),
            "loaded_owner_interval":timing(loaded,"direct shared native/mechanical owner call; diagnostics excluded"),
            "automatic_wake":False,"common_405_matched_cases":"NOT_RUN",
            "thermal_energy_continuity":"NOT_CLAIMED_BY_NUMERICAL_TEMPERATURE_ABA_CONTROL",
            "source_runtime_custody":"REQUIRES_MATCHING_BUILD_AND_LAUNCH_RECEIPTS",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse_controls(report):
    reduce_report(report)
    controls = {
        "material-created-during-wake": lambda d: d["records"][0]["wake_after"]["material_counts"].__setitem__(43, 0),
        "false-support-removal": lambda d: d["records"][0]["support_removal"].__setitem__("terrain_after", d["records"][0]["support_removal"]["terrain_before"]),
        "hidden-payload-aba": lambda d: d["records"][0].__setitem__("after_aba_witness", d["records"][0]["first_witness"]),
        "false-fresh-frontier": lambda d: d["records"][0]["wake_after"].__setitem__("tick", 0),
        "lost-prior-active-claim": lambda d: d["records"][0]["wake_after"]["status"]["motion"].pop(0),
        "fabricated-protected-refusal": lambda d: next(r for r in d["records"][0]["refusals"] if r["case_id"] == "protected-native-wake")["actual_targets"][0].__setitem__("mask", 0),
        "duplicated-loaded-interval": lambda d: d["records"][0]["samples"].insert(1, copy.deepcopy(d["records"][0]["samples"][0])),
        "false-lower-deposition": lambda d: d["records"][0]["deposited_after"][0].__setitem__("y", 43),
        "false-preparation-native-payload": lambda d: d["records"][0]["composition_preparation"]["after_payloads"]["native"][0].__setitem__(6,201),
        "missing-prepared-coherent-mask": lambda d: d["records"][0]["composition_preparation"]["after_payloads"]["masks"].pop(),
        "hidden-duplicate-occupancy-mutation": lambda d: next(x for x in d["records"][0]["refusals"] if x["case_id"] == "duplicate-native-wake")["after"].__setitem__("world_hash","unwitnessed"),
    }
    result = []
    for name, mutate in controls.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError, KeyError, TypeError, IndexError):
            result.append({"case":name,"refused":True})
        else:
            raise ValueError("Native wake adverse evidence accepted: "+name)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    raw = args.input.read_text(encoding="utf-8")
    if raw.lstrip().startswith("{"):
        report = json.loads(raw)
    else:
        candidates = [json.loads(line.split(MARKER, 1)[1]) for line in raw.splitlines() if MARKER in line]
        require(len(candidates) == 1, "Exactly one actual native wake report required")
        report = candidates[0]
    reduced = reduce_report(report)
    reduced["adverse_controls"] = adverse_controls(report)
    result = json.dumps(reduced, indent=2, sort_keys=True)+"\n"
    if args.output:
        args.output.write_text(result, encoding="utf-8")
    else:
        print(result, end="")


if __name__ == "__main__":
    main()
