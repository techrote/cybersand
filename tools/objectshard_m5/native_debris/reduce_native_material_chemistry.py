#!/usr/bin/env python3
"""Independent integrated native material/Acid transformation oracle, version 1.

The historical 256-counter specimen has uniform 24-unit bites. The wide
native readback uses substrate-specific costs, including a final partial bite.
Material custody and actual chemistry are separate observations from motion.
"""
from __future__ import annotations

import argparse
import copy
import json
import math
from pathlib import Path

from reduce_renaissance_native import (
    amount, atoms, check_transfer, coherent_identities, counts, cut_inventory,
    digest_value, full_roster, inventory, motion, owner_identity, preserve, require,
    samples, snapshot_payload, timing,
)
from reduce_engine import rectangle_rows

MARKER = "M5_RENAISSANCE_NATIVE_CHEMISTRY "
CASE = "renaissance-native-material-acid-wells-v1"
LAW = "int.kernel.acid.corrosion.v1"
REGISTER = "cybersand.m5.native-material-acid-wells.v1"
MATERIALS = (43, 7, 62)
LEGACY_COSTS = (24, 24, 24)
SUBSTRATE_COSTS = (44, 24, 128)
LEFT = (24, 52, 80)
PAYLOAD = ("material", "state_a", "state_b", "temperature")


def point(row):
    return (amount(row["x"], "native x", 0, 511), amount(row["y"], "native y", 0, 255))


def payload(row):
    return (amount(row["material"], "native material", 0, 255),
            amount(row["state_a"], "native state A", 0, 65535),
            amount(row["state_b"], "native state B", 0, 255),
            amount(row["temperature"], "native ambient temperature", 0, 65535))


def inputs(rows, expected):
    require(isinstance(rows, list) and len(rows) == len(expected), "Incomplete explicit native source ledger")
    actual = {}
    for row in rows:
        at = point(row)
        require(at in expected and at not in actual and payload(row) == expected[at],
                "Duplicate, unsupported or altered explicit native input")
        require(row["receipt"].get("ok") is True and row["before"].get("owner") == "World" and
                row["after"].get("owner") == "World" and row["before_mask"] == 0 and
                row["before"]["material"] == 0 and payload(row["after"]) == expected[at],
                "Explicit input lacks exact empty-destination and actual native credit readbacks")
        actual[at] = row
    return actual


def expected_inputs():
    supports, additions = {}, {}
    for left in LEFT:
        for x in range(left, left+3):
            supports[x, 46] = (1, 0, 0, 200)
            additions[x, 39] = (1, 0, 0, 200)
            additions[x, 42] = (12, 255, 0, 200)
        for y in range(39, 47):
            additions[left-1, y] = additions[left+3, y] = (1, 0, 0, 200)
    return supports, additions


def well_grid(rows, costs):
    expected = {(x, y): well for well, left in enumerate(LEFT)
                for y in range(39, 47) for x in range(left-1, left+4)}
    require(isinstance(rows, list) and len(rows) == len(expected), "Complete raw native well grid required")
    result = {}
    for row in rows:
        at = point(row)
        well = amount(row["well"], "native well", 0, 2)
        require(at in expected and expected[at] == well and at not in result and row["mask"] == 0,
                "Duplicated, misplaced or protected native well cell")
        data = payload(row)
        require(data[0] in (0, 1, 12, MATERIALS[well]), "Cross-well material or unsupported chemical product")
        if data[0] in (1, MATERIALS[well]):
            require(data[1:] == (0, 0, 200), "Ambient structural or inert-support payload changed")
        elif data[0] == 12:
            minimum = 39 if costs == LEGACY_COSTS else 1
            require(data[2:] == (0, 200) and minimum <= data[1] <= 255 and (255-data[1]) % costs[well] == 0,
                    "Native Acid payload violates its substrate debit law")
        result[at] = data
    return result


def coherent_payloads(observation, identities):
    rows = observation["coherent_payloads"]
    require(isinstance(rows, list) and len(rows) == 16, "Complete retained coherent payload observations required")
    result = {}
    detached = {digest_value(row["id"]): row for row in observation["material_readback"]["coherent"]}
    for row in rows:
        identifier = digest_value(row["id"])
        require(identifier in identities and identifier not in result and digest_value(row["generation"]) == identities[identifier],
                "Changed or duplicated retained full-body identity")
        values = snapshot_payload(row)
        stored = detached[identifier]["materials"]
        stored = json.loads(stored) if isinstance(stored, str) else stored
        expected = {index: int(material) for index, material in enumerate(stored) if material}
        require({index: value[0] for index, value in values.items()} == expected,
                "Full source payload differs from independent coherent census")
        result[identifier] = values
    return result


def observation(value, identities, costs, expected=None, baseline_payloads=None):
    actual = counts(value["material_counts"])
    require(actual == inventory(value["material_readback"], identities), "Complete independent material partition differs")
    if expected is not None:
        require(actual == expected, "Unregistered material source, sink or transformation")
    require(amount(value["full_body_count"], "actual full-body roster", 1, 16) == 16 and
            value["status"]["tick"] == amount(value["tick"], "completed native frontier"),
            "Changed physical population or mismatched native frontier")
    claims = motion(value["status"])
    require(not claims and digest_value(value["status"]["debris"]["admitted"]) == 27 and
            digest_value(value["status"]["debris"]["deposited"]) == 27,
            "Deposited material chemistry recreated or lost live motion custody")
    own = coherent_payloads(value, identities)
    if baseline_payloads is not None:
        require(own == baseline_payloads, "Native Acid modified retained coherent payload")
    grid = well_grid(value["cells"], costs)
    native = counts(value["material_readback"]["native_material_counts"])
    for material in (*MATERIALS, 12):
        require(sum(data[0] == material for data in grid.values()) == native[material],
                "Raw well grid does not account for every actual native target/Acid cell")
    return actual, own, grid


def terrain_coverage(rows, points, space):
    require(isinstance(rows, list) and rows, "Missing actual selected-backend terrain resources")
    result = {at: 0 for at in points}
    resources, shape_resources = set(), set()
    for row in rows:
        resource = digest_value(row["resource_id"])
        require(resource > 0 and resource not in resources and digest_value(row["space_id"]) == space and
                (row["layer"], row["mask"]) == (1, 1), "Missing, duplicate or wrong-space terrain resource")
        resources.add(resource)
        for shape in row["shapes"]:
            shape_id = digest_value(shape["shape_rid"])
            require(shape_id > 0 and shape_id not in shape_resources, "Missing or duplicated installed terrain shape")
            shape_resources.add(shape_id)
        for x, y, width, height in rectangle_rows(row["shapes"]):
            for px, py in points:
                if x <= px and px+1 <= x+width and y <= py and py+1 <= y+height:
                    result[px, py] += 1
    return result


def closed_mechanical(value, previous):
    step, tick = amount(value["physics_step"], "actual mechanical step"), amount(value["tick"], "actual native tick")
    require(step == amount(previous["physics_step"], "prior mechanical step")+4 and tick == previous["tick"]+1,
            "Native chemistry repeated or skipped actual mechanical/native time")
    mechanical = value["mechanical"]
    require(mechanical["phase"] == "complete" and mechanical["native_tick_completed"] is True and
            mechanical["native_tick"] == tick and mechanical["native_tick_before"] == tick-1 and
            mechanical["physics_step"] == step and mechanical["completed_segments"] == 4 and
            mechanical["segment_count"] == 4, "Actual mechanical/native completed interval disagrees")
    for key, expected in (("interval_delta", 1/60), ("consumed_delta", 1/60), ("segment_delta", 1/240)):
        number = mechanical[key]
        require(type(number) in (float, int) and math.isfinite(number) and abs(number-expected) < 1e-10,
                "Wrong actual shared semantic duration: "+key)


def specimen(row):
    """Check each native census before using the historical low-ID custody oracle."""
    width = len(row["initial_material_readback"]["native_material_counts"])
    require(width in (256, 512), "Unregistered native chemistry census width")

    def readback(value):
        raw = value["native_material_counts"]
        require(isinstance(raw, list) and len(raw) == width and
                all(type(n) is int and n == 0 for n in raw[256:]),
                "Mixed census widths or unexpected high-ID material in the sealed wells")
        return {**value, "native_material_counts": raw[:256]}

    def observed(value):
        return {**value, "material_readback": readback(value["material_readback"])}

    result = {**row, "initial_material_readback": readback(row["initial_material_readback"])}
    for key in ("chemical_initial", "settled", "final"):
        result[key] = observed(row[key])
    for key in ("chemical_samples", "release_samples"):
        result[key] = [observed(value) for value in row[key]]
    result["transitions"] = []
    for transition in row["transitions"]:
        cut = transition["cut"]
        result["transitions"].append({**transition, "cut": {**cut,
            "inventory_before": readback(cut["inventory_before"]),
            "inventory_after": readback(cut["inventory_after"])}})
    return result, SUBSTRATE_COSTS if width == 512 else LEGACY_COSTS


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("canonical_405_matched_cases") == "NOT_RUN" and
            report.get("transformation_register") == REGISTER,
            "Chemical witness failed or was relabelled as original common-corpus qualification")
    records = report["records"]
    require(isinstance(records, list) and len(records) == 1 and records[0]["case_id"] == CASE,
            "Exactly one registered material/Acid integrated specimen required")
    row, costs = specimen(records[0])
    require(row["law_id"] == LAW and row["automatic_wake"] is False and
            row["mechanical_segments"] == 4 and row["workers_requested"] == 4,
            "Changed registered chemistry, time or wake domain")
    support_points, additions = expected_inputs()
    inputs(row["support_inputs"], support_points)
    before = counts(row["support_before_counts"])
    initial = counts(row["initial_material_counts"])
    expected = list(before)
    expected[1] += 9
    identities = coherent_identities(row["initial_material_readback"])
    require(initial == expected == inventory(row["initial_material_readback"], identities),
            "Explicit elevated support inputs do not close")
    require(set(identities) == {amount(body["id"], "physical source ID", 1) for body in row["physical_full_roster"]},
            "Full material cohort differs from actual selected resources")
    published = {}
    require(len(report["completed_transfers"]) == 3, "Exactly three actual source transfers required")
    for entry in report["completed_transfers"]:
        receipt = entry["transfer"]
        identity = (digest_value(receipt["world_identity"]), digest_value(receipt["transaction"]))
        require(identity not in published, "Duplicate published transfer")
        published[identity] = receipt
    transitions = row["transitions"]
    require(isinstance(transitions, list) and len(transitions) == 3, "Missing material-specific source cuts/releases")
    transfers, parent_ids, admission_times, consumed = [], set(), [], set()
    for index, transition in enumerate(transitions):
        cut, receipt = transition["cut"], transition["transfer"]
        require(cut["material"] == MATERIALS[index] and transition["prior_motion"] == cut["motion_after"],
                "Wrong source material or unobserved post-cut mutation")
        if index:
            require(motion(cut["motion_before"]) == motion(transfers[-1]) and
                    owner_identity(cut["motion_before"]) == owner_identity(transfers[-1]),
                    "Continuing cut lost preceding active native matter")
        expected = cut_inventory(cut, expected)
        check_transfer(receipt, transition["prior_motion"], MATERIALS[index])
        require(len(motion(receipt)) == 9*(index+1), "Actual simultaneous material population did not accumulate")
        full_roster(row, receipt, 16)
        parent = digest_value(receipt["capture"]["source_id"])
        require(parent == amount(cut["id"], "actual cut parent", 1) and parent not in parent_ids,
                "Wrong or reused chemical source parent")
        parent_ids.add(parent)
        source = atoms(receipt["source_before"]["atoms"])
        require(snapshot_payload(cut["source_after"]) == {a["source_index"]: tuple(a[k] for k in
                ("material","state_a","state_b","temperature","role","incarnation")) for a in source},
                "Actual native transfer failed to recapture complete post-cut source")
        require(all(digest_value(cut["source_after"][key]) == digest_value(receipt["source_before"][key])
                for key in ("id","generation","session","material_revision","geometry_revision","topology_revision","payload_digest")),
                "Source capture uses stale identity or revisions")
        require(receipt["tick"] == cut["native_tick"] and
                (not transfers or receipt["tick"] == transfers[0]["tick"]), "Simultaneous transfer advanced semantic time")
        identity = (digest_value(receipt["world_identity"]), digest_value(receipt["transaction"]))
        require(identity in published and published[identity] == receipt and identity not in consumed,
                "Canonical published receipt does not match actual material outcome")
        consumed.add(identity)
        transfers.append(receipt)
        admission_times.append(amount(transition["admission_usec"], "complete native admission duration"))
    require(consumed == set(published), "Unconsumed actual transfer receipt")
    release = samples({"samples":row["release_samples"],"final_status":row["settled_status"],
                       "initial_material_readback":row["initial_material_readback"]}, transfers, lambda tick: expected)
    settled = row["settled"]
    _, own, settled_grid = observation(settled, identities, costs, expected)
    require(owner_identity(settled["status"]) == owner_identity(transfers[0]) and
            settled["tick"] == row["settled_status"]["tick"] and
            settled["status"]["debris"] == row["settled_status"]["debris"], "Lost actual settled native frontier")
    for index, left in enumerate(LEFT):
        target = {(x, y) for (x, y), data in settled_grid.items() if data[0] == MATERIALS[index]}
        require(target == {(x, y) for x in range(left, left+3) for y in range(43, 46)},
                "Material did not naturally deposit as the exact supported nine-cell pile")
    actual_inputs = inputs(row["chemical_inputs"], additions)
    for at, credit in actual_inputs.items():
        require(payload(credit["before"]) == settled_grid[at], "Chemical input hides a native overwrite")
    expected[1] += 57
    expected[12] += 9
    initial_chemistry = row["chemical_initial"]
    _, _, first_grid = observation(initial_chemistry, identities, costs, expected, own)
    require(initial_chemistry["tick"] == settled["tick"] and initial_chemistry["physics_step"] == settled["physics_step"] and
            owner_identity(initial_chemistry["status"]) == owner_identity(settled["status"]),
            "Chemical authoring advanced semantic time or replaced native ownership")
    require(first_grid == {at: additions.get(at, data) for at, data in settled_grid.items()},
            "Explicit chemical inputs changed unregistered native payload")
    walls = {at for at, data in first_grid.items() if data[0] == 1}
    original_targets = [{at for at, data in first_grid.items() if data[0] == material} for material in MATERIALS]
    space = digest_value(row["physical_full_roster"][0]["space"])
    selected = walls | set().union(*original_targets)
    require(terrain_coverage(row["initial_terrain"], selected, space) == {at:1 for at in selected},
            "Actual initial terrain fails exact inert enclosure/deposited matter coverage")
    values = row["chemical_samples"]
    require(isinstance(values, list) and len(values) == 180, "Missing exact sustained native chemistry interval population")
    first_identity = owner_identity(initial_chemistry["status"])
    previous, prior_targets = initial_chemistry, original_targets
    loaded, idle, all_elapsed, native_ns, motion_ns, publication_ns, workers = [], [], [], [], [], [], []
    total_losses = [0, 0, 0]
    for offset, value in enumerate(values, 1):
        _, _, grid = observation(value, identities, costs, baseline_payloads=own)
        closed_mechanical(value, previous)
        require(owner_identity(value["status"]) == first_identity and
                digest_value(value["status"]["debris"]["intervals"]) ==
                digest_value(initial_chemistry["status"]["debris"]["intervals"])+offset,
                "Native chemistry changed lane/owner identity or lost a completed interval")
        require({at for at, data in grid.items() if data[0] == 1} == walls, "Ordinary Acid altered inert well walls")
        targets, losses, retained = [], [], []
        for index, left in enumerate(LEFT):
            target = {at for at, data in grid.items() if data[0] == MATERIALS[index]}
            require(target <= prior_targets[index], "Deposited structural target moved, reappeared or changed identity")
            targets.append(target)
            loss = 9-len(target)
            losses.append(loss)
            acid = [data[1] for (x, y), data in grid.items() if left-1 <= x <= left+3 and data[0] == 12]
            cost = costs[index]
            exhausted = 3 - len(acid)
            require(0 <= exhausted <= 3 and (costs != LEGACY_COSTS or exhausted == 0) and
                    loss == sum((255-strength)//cost for strength in acid) + exhausted*((255+cost-1)//cost),
                    "Native target loss differs from whole bites plus the final partial charge")
            retained.extend(acid)
        actual_expected = list(expected)
        actual_expected[12] -= 9-len(retained)
        for material, loss in zip(MATERIALS, losses):
            actual_expected[material] -= loss
        require(counts(value["material_counts"]) == actual_expected, "Chemical complete custody includes an unregistered transformation")
        duration = amount(value["owner_interval_usec"], "actual shared owner interval duration")
        (loaded if sum(losses) > sum(total_losses) else idle).append(duration)
        all_elapsed.append(duration)
        workers.append(amount(value["workers_observed"], "actual participating native workers", 0, 6))
        for target, key in ((native_ns,"native_ns"),(motion_ns,"motion_ns"),(publication_ns,"publication_ns")):
            target.append(digest_value(value["status"]["debris"][key])/1000)
        previous, prior_targets, total_losses = value, targets, losses
    require(row["final"] == {key:value for key,value in values[-1].items() if key != "owner_interval_usec"},
            "Final independent chemistry frontier differs from actual last completed observation")
    require(all(0 < value <= 9 for value in total_losses) and
            {int(key):value for key,value in row["losses"].items()} == dict(zip(MATERIALS,total_losses)),
            "Actual existing Acid interaction not independently observed for every registered material")
    if costs == SUBSTRATE_COSTS:
        require(total_losses == [9, 7, 3] and len(retained) == 8,
                "Changed brick, Wood or steel well control or missing exhausted charge")
    final_grid = well_grid(row["final"]["cells"], costs)
    require(terrain_coverage(row["final_terrain"], selected, space) ==
            {at:int(final_grid[at][0] in (1,*MATERIALS)) for at in selected},
            "Actual selected terrain did not retire dissolved native matter geometry")
    return {"version":REGISTER,"case_id":CASE,"existing_rule":LAW,
            "actual_transfers":3,"transferred_cells":27,"simultaneous_native_materials":list(MATERIALS),
            "full_coherent_bodies":16,"natural_depositions":27,
            "actual_native_dissolutions_by_material":dict(zip(MATERIALS,total_losses)),
            "actual_acid_cells_retained":len(retained),"exact_acid_strength_consumed":9*255-sum(retained),
            "complete_registered_material_custody":"PASS","retained_coherent_payloads":"PASS",
            "actual_selected_terrain_retirement":"PASS","release_motion":release,
            "chemical_intervals":len(values),"chemically_loaded_intervals":len(loaded),
            "chemical_idle_intervals":len(idle),"native_tick_seconds":1/60,
            "actual_participating_workers_min":min(workers),"actual_participating_workers_max":max(workers),
            "admission":timing(admission_times,"whole synchronous source-to-native admission; not bounded by pump budget"),
            "owner_interval":timing(all_elapsed,"direct owner call; all raw diagnostics excluded"),
            "chemically_loaded_owner":timing(loaded,"only completed intervals with actual target dissolution"),
            "chemical_idle_owner":timing(idle,"no target dissolution during the measured interval") if idle else None,
            "native_world_tick":timing(native_ns,"nested inside owner interval; never add enclosing scopes"),
            "native_motion":timing(motion_ns,"nested empty-claim lane scope"),
            "native_publication":timing(publication_ns,"nested claim publication scope"),
            "completed_ticks_per_measured_second":len(values)*1_000_000/sum(all_elapsed) if sum(all_elapsed) else None,
            "thermal_energy_continuity":"NOT_CLAIMED","common_405_matched_cases":"NOT_RUN",
            "source_runtime_custody":"REQUIRES_MATCHING_BUILD_AND_LAUNCH_RECEIPTS",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse_controls(report):
    reduce_report(report)
    def acid_change(document):
        cell = next(cell for cell in document["records"][0]["chemical_samples"][0]["cells"] if cell["material"] == 12)
        cell["state_a"] += 1
    def retained_change(document):
        shard = document["records"][0]["chemical_samples"][0]["coherent_payloads"][0]
        raw = shard["states_a"]
        states = json.loads(raw) if isinstance(raw,str) else raw
        materials = shard["materials"]
        materials = json.loads(materials) if isinstance(materials,str) else materials
        states[next(index for index,material in enumerate(materials) if material)] += 1
        shard["states_a"] = json.dumps(states) if isinstance(raw,str) else states
    def target_substitution(document):
        cell = next(cell for cell in document["records"][0]["chemical_samples"][0]["cells"] if cell["material"] == 62)
        cell["material"] = 2
    controls = {
        "invented-acid-strength":acid_change,
        "unregistered-native-sink":lambda d:d["records"][0]["chemical_samples"][0]["material_counts"].__setitem__(43,0),
        "steel-substituted-for-generic-powder":target_substitution,
        "hidden-retained-source-state-change":retained_change,
        "duplicated-chemical-frontier":lambda d:d["records"][0]["chemical_samples"][1].__setitem__("tick",d["records"][0]["chemical_samples"][0]["tick"]),
        "false-acid-source-input":lambda d:next(x for x in d["records"][0]["chemical_inputs"] if x["material"] == 12)["after"].__setitem__("state_a",254),
        "unretired-dissolved-terrain":lambda d:d["records"][0].__setitem__("final_terrain",d["records"][0]["initial_terrain"]),
        "invented-transformation-law":lambda d:d["records"][0].__setitem__("law_id","unregistered-substitution"),
        "fabricated-final-material-loss":lambda d:d["records"][0]["losses"].__setitem__("62",0),
    }
    if len(report["records"][0]["initial_material_readback"]["native_material_counts"]) == 512:
        controls["concealed-wide-material"] = lambda d: d["records"][0]["chemical_samples"][0][
            "material_readback"]["native_material_counts"].__setitem__(256, 1)
    result = []
    for name, mutate in controls.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError,KeyError,TypeError,IndexError):
            result.append({"case":name,"refused":True})
        else:
            raise ValueError("Native chemistry adverse evidence accepted: "+name)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input",type=Path)
    parser.add_argument("--output",type=Path)
    args = parser.parse_args()
    raw = args.input.read_text(encoding="utf-8")
    if raw.lstrip().startswith("{"):
        report = json.loads(raw)
    else:
        rows = [json.loads(line.split(MARKER,1)[1]) for line in raw.splitlines() if MARKER in line]
        require(len(rows) == 1,"Exactly one actual native chemistry report required")
        report = rows[0]
    reduced = reduce_report(report)
    reduced["adverse_controls"] = adverse_controls(report)
    output = json.dumps(reduced,indent=2,sort_keys=True)+"\n"
    if args.output:
        args.output.write_text(output,encoding="utf-8")
    else:
        print(output,end="")


if __name__ == "__main__":
    main()
