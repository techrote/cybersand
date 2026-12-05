"""Independent actual material-owning compact roster and cohort reducer.

No candidate simulation code is imported. Exact source/runtime attribution stays
with the external build and execution manifests.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import digest_value, require
from reduce_engine import atoms, quantiles, vector
from reduce_lifecycle import counts
from reduce_micro_material import coherent, raw_physical, reduce_micro_transfer

MARKER = "M5_RENAISSANCE_COMPACT_RESULT "


def roster_inventory(value):
    native = counts(value["world_material_counts"])
    complete = counts(value["complete_material_counts"])
    full = coherent(value["coherent_atoms"])
    held = atoms(value["held_atoms"]) if value["held_atoms"] else []
    require(isinstance(value["micro_slots"], list) and
            (len(value["micro_slots"]) == 4 or (len(value["micro_slots"]) == 0 and value.get("m5_enabled") is False)),
            "Complete four-slot authoritative inventory missing")
    inventory, identities, flattened = {}, set(), []
    for row in value["micro_slots"]:
        slot = row["slot"]
        require(type(slot) is int and 0 <= slot < 4 and slot not in identities,
                "Missing, duplicate or invalid compact slot")
        identities.add(slot)
        payload = atoms(row["inventory"]) if row["inventory"] else []
        require(row["active"] is True or not payload, "Inactive compact owns material")
        if row["active"]:
            require(row["quarantined"] is False and len(payload) <= 64, "Invalid live compact custody")
            transaction = digest_value(row["observation"]["transaction"])
            require(transaction > 0 and transaction not in inventory, "Duplicate compact transaction")
            inventory[transaction] = (row, payload)
        flattened.extend(row["inventory"])
    require(flattened == value["micro_atoms"], "Flattened material view differs from authoritative slots")
    computed = list(native)
    for payload in full.values():
        computed[payload[0]] += 1
    for atom in held:
        computed[atom["material"]] += 1
    for _, payload in inventory.values():
        for atom in payload:
            computed[atom["material"]] += 1
    require(computed == complete, "Complete native/full/held/compact material census does not close")
    return {"native": native, "full": full, "held": held, "compact": inventory, "complete": complete}


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [],
            "Actual authoritative compact campaign failed")
    cases = report["records"]
    require(len(cases) == 2 and {c["case_id"] for c in cases} ==
            {"M5-R2-authoritative-compact-2-s1-001", "M5-R2-authoritative-compact-4-s4-001"},
            "Missing or duplicate registered compact roster specimen")
    reduced = []
    for case in cases:
        population, segments = case["population"], case["segments"]
        require((population, segments) in ((2, 1), (4, 4)), "Unexpected research population")
        initial, installed, final = (roster_inventory(case[k]) for k in ("initial", "installed", "final"))
        require(initial["complete"] == installed["complete"] == final["complete"] and
                not initial["compact"] and not initial["held"] and not installed["held"] and not final["held"],
                "Global inventory or held custody changed")
        require(len(case["transfers"]) == len(case["actual_installed"]) == len(installed["compact"]) ==
                len(final["compact"]) == population, "Actual compact population missing")
        actual = {digest_value(r["resource_id"]): r for r in case["actual_installed"]}
        require(len(actual) == population, "Duplicate physical resource")
        full_resources = {digest_value(r["rid"]) for r in case["physical_full_roster"]}
        require(len(full_resources) == len(case["physical_full_roster"]) == 16 and
                not full_resources.intersection(actual), "Compact masquerades as a full coherent body")
        expected_full = dict(initial["full"])
        admitted, generations, slots, shape_ids = {}, set(), set(), set()
        for original in case["transfers"]:
            transfer = copy.deepcopy(original)
            selected = [r for r in transfer["microfragments"] if r["slot"] == transfer["micro_slot"]]
            require(len(selected) == 1 and selected[0]["active"] is True, "Reserved material slot not observed")
            transfer["microfragment"] = selected[0]
            resource = digest_value(selected[0]["observation"]["resource_id"])
            require(resource in actual, "Installed resource absent from independent backend readback")
            source, credit = reduce_micro_transfer(transfer, actual[resource])
            tx = digest_value(transfer["transaction"])
            generation = digest_value(transfer["destination_generation"])
            require(tx not in admitted and generation not in generations and transfer["micro_slot"] not in slots,
                    "Compact transaction, slot or destination generation reused")
            admitted[tx] = {"source": source, "credit": credit, "resource": resource, "generation": generation}
            generations.add(generation)
            slots.add(transfer["micro_slot"])
            for atom in source["capture"]["atoms"]:
                key = (digest_value(source["capture"]["source_id"]), atom["source_index"])
                payload = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
                require(expected_full.pop(key, None) == payload, "Material debit missing or duplicated")
            require(installed["compact"][tx][1] == final["compact"][tx][1] == source["capture"]["atoms"],
                    "Compact payload changed after authoritative credit")
            shape_ids.update(digest_value(s["resource_id"]) for s in actual[resource]["shapes"])
        require(len(shape_ids) == 1, "Equal immutable rectangle geometry was not shared")
        require(expected_full == installed["full"] == final["full"] and
                initial["native"] == installed["native"] == final["native"],
                "Retained coherent/native partition changed")
        if population == 4:
            require(case["capacity_refusal"].get("accepted") is False and
                    case["capacity_refusal"].get("outcome") == "Capacity",
                    "Fifth authoritative slot was not refused before debit")
        rows = case["rows"]
        require(len(rows) == case["completed_intervals"] == len(case["interval_usec"]) == 180,
                "Incomplete same-space continuation population")
        require(len(case["admission_usec"]) == population, "Admission measurement population missing")
        start_tick = next(iter(admitted.values()))["source"]["tick"]
        start_step = digest_value(case["transfers"][0]["microfragment"]["observation"]["physics_step"])
        loaded = []
        contact_samples = 0
        for offset, row in enumerate(rows, 1):
            require(row["native_tick"] == start_tick + offset and row["physics_step"] == start_step + offset * segments,
                    "Native or mechanical frontier skipped or repeated")
            observations = row["compact_observations"]
            physics = {digest_value(r["resource_id"]): r for r in row["actual_physical"]}
            require(len(observations) == len(physics) == population and set(physics) == set(actual),
                    "Missing or duplicate actual completed compact cohort")
            seen = set()
            active = False
            for observation in observations:
                tx = digest_value(observation["transaction"])
                require(tx in admitted and tx not in seen, "Missing/duplicate compact observation")
                seen.add(tx)
                item = admitted[tx]
                require(digest_value(observation["resource_id"]) == item["resource"] and
                        digest_value(observation["destination_generation"]) == item["generation"] and
                        digest_value(observation["completed_tick"]) == row["native_tick"] - 1 and
                        digest_value(observation["physics_step"]) == row["physics_step"],
                        "Compact cohort mixes stale resources or different completed frontiers")
                pose = vector(observation["pose"], 6, "completed compact pose")
                raw_physical(physics[item["resource"]], item["source"]["capture"], item["resource"],
                             item["source"]["space"], pose)
                contact_samples += len(physics[item["resource"]]["contacts"])
                active = active or observation["sleeping"] is False
            if active:
                loaded.append(case["interval_usec"][offset-1])
        retirement = case["whole_owner_retirement"]["m5_micro_resource_retirement"]
        receipts = retirement["resources"]
        require(retirement.get("all_bodies_freed") is True and case["helper_resources_retired"] is True and
                len(receipts) == population, "Actual complete multi-resource disposal missing")
        retired = set()
        for receipt in receipts:
            resource = digest_value(receipt["resource_id"])
            require(resource in actual and resource not in retired and receipt["body_freed"] is True and
                    receipt["natural_material_retirement"] is False and receipt["scope"] == "explicit_whole_owner_disposal" and
                    digest_value(receipt["completed_tick"]) == start_tick + 180,
                    "Invalid, duplicated or relabelled physical retirement")
            retired.add(resource)
        admission_timing = quantiles(case["admission_usec"])
        admission_timing["scope"] = ("Complete synchronous compact admission: reservation, source debit, "
                                     "actual geometry installation, compact material credit and acknowledgement")
        reduced.append({"case_id": case["case_id"], "material_owning_compacts": population,
                        "ordinary_full_bodies": 16, "native_intervals": 180, "mechanical_segments": segments,
                        "exact_source_partition": "PASS", "complete_per_material_census": "PASS",
                        "actual_same_space_resource_cohorts": "PASS", "actual_resource_disposal": "PASS",
                        "shared_rectangle_resources": len(shape_ids), "loaded_intervals": len(loaded),
                        "sampled_contacts": contact_samples, "admission_usec": admission_timing,
                        "all_interval_usec": quantiles(case["interval_usec"]),
                        "loaded_interval_usec": quantiles(loaded) if loaded else None,
                        "natural_retirement": "NOT_EVALUATED_IN_THIS_SPECIMEN"})
    return {"schema": "cybersand.m5.renaissance.compact-roster-reduction.v1", "ok": True,
            "cases": reduced, "source_runtime_custody": "EXTERNAL_MANIFEST_REQUIRED"}


def adverse(report):
    mutations = {
        "lost_material": lambda r: r["records"][0]["final"]["micro_slots"][0]["inventory"].pop(),
        "duplicated_resource": lambda r: r["records"][1]["actual_installed"][1].update(
            resource_id=r["records"][1]["actual_installed"][0]["resource_id"]),
        "missing_cohort": lambda r: r["records"][1]["rows"][12]["compact_observations"].pop(),
        "duplicated_observation": lambda r: r["records"][1]["rows"][12]["compact_observations"].__setitem__(
            1, copy.deepcopy(r["records"][1]["rows"][12]["compact_observations"][0])),
        "stale_generation": lambda r: r["records"][1]["rows"][12]["compact_observations"][0].update(destination_generation="999999"),
        "stale_native_frontier": lambda r: r["records"][0]["rows"][12].update(native_tick=1),
        "changed_mass": lambda r: r["records"][0]["rows"][12]["actual_physical"][0].update(mass=10.0),
        "failed_capacity_refusal": lambda r: r["records"][1]["capacity_refusal"].update(accepted=True),
        "missing_retirement": lambda r: r["records"][1]["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
        "invented_natural_retirement": lambda r: r["records"][0]["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"][0].update(
            natural_material_retirement=True),
    }
    refused = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (AssertionError, ValueError, KeyError, TypeError):
            refused.append(name)
        else:
            raise AssertionError("Adverse evidence was accepted: " + name)
    return refused


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args()
    matches = [json.loads(line.split(MARKER, 1)[1]) for line in args.log.read_text(encoding="utf-8").splitlines() if MARKER in line]
    require(len(matches) == 1, "Exactly one actual-engine report is required")
    result = reduce_report(matches[0])
    if args.adverse:
        result["adverse_evidence_refused"] = adverse(matches[0])
    rendered = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    else:
        print(rendered, end="")


if __name__ == "__main__":
    main()
