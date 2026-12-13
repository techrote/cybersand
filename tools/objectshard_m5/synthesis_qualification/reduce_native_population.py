#!/usr/bin/env python3
"""Reduce actual Registry-to-native population evidence without relaxing custody.

Loaded intervals, exact immediate transfers and native chemical observations
have different oracles. Chemistry remains outside the closed-inventory proof.
Build/source/runtime authenticity must be supplied by the campaign manifest.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path

from canonical import MASK64, digest_value, integer, require
from metrics import timing
from reduce_engine import atoms, close, grid_integer, reduce_transfer
from reduce_lifecycle import closed_inventory, counts, motion_ledger


MAX_EXACT = (1 << 53)-1
TRANSFER_CASES = {
    "synthesis-population-native-64-transfer": 64,
    "synthesis-population-native-256-transfer": 256,
    "synthesis-population-repeat-first-64": 64,
    "synthesis-population-repeat-second-64": 64,
}


def amount(value, label, minimum=0, maximum=MAX_EXACT):
    return integer(value, label, minimum, maximum)


def same_owner(left, right, transaction=True):
    keys = ["world_identity", "world_incarnation", "owner_generation",
            "native_instance_id", "motion_lane_generation"]
    if transaction:
        keys += ["transaction", "destination_generation"]
    require(all(digest_value(left[k]) == digest_value(right[k]) > 0 for k in keys),
            "Native population changed owner, World, lane or transaction identity")


def full_roster(row, receipt, expected):
    roster = row["physical_full_roster"]
    require(isinstance(roster, list) and len(roster) == expected <= 16,
            "Missing bounded actual full-body roster")
    ids, resources = set(), set()
    space = digest_value(receipt["physical_before"]["admitted_space_id"])
    for body in roster:
        identifier = amount(body["id"], "full body ID", 1)
        resource = digest_value(body["rid"])
        require(identifier not in ids and resource > 0 and resource not in resources and
                body.get("installed") is True and digest_value(body["space"]) == space and
                1 <= amount(body["shapes"], "actual shape count") <= 512,
                "Duplicate, uninstalled or foreign-space full-body resource")
        ids.add(identifier)
        resources.add(resource)
    require(digest_value(receipt["source_resource_id"]) in resources and
            digest_value(receipt["capture"]["source_id"]) in ids and
            receipt["full_body_count"] == receipt["active_full_body_count"] == expected,
            "Transferred source is absent from the actual full-body roster")
    return ids


def snapshot_payload(snapshot):
    width = amount(snapshot["width"], "snapshot width", 1, 65536)
    height = amount(snapshot["height"], "snapshot height", 1, 65536)
    require(width*height <= 16384 and snapshot.get("owns_inventory") is True,
            "Snapshot is not bounded authoritative full-body material")
    arrays = {}
    for key in ("materials", "states_a", "states_b", "temperature", "roles", "incarnations"):
        value = snapshot[key]
        if key == "materials" and isinstance(value, str):
            value = json.loads(value)  # Godot PackedByteArray JSON representation.
        require(isinstance(value, list) and len(value) == width*height,
                "Incomplete actual snapshot array: "+key)
        arrays[key] = value
    result = {}
    for index, material in enumerate(arrays["materials"]):
        amount(material, "snapshot material", 0, 255)
        if material == 0:
            continue
        a = amount(arrays["states_a"][index], "snapshot state A", 0, 255)
        b = amount(arrays["states_b"][index], "snapshot state B", 0, 255)
        temp = grid_integer(arrays["temperature"][index], "snapshot numerical temperature")
        role = amount(arrays["roles"][index], "snapshot role", 1, 3)
        incarnation = amount(arrays["incarnations"][index], "snapshot incarnation", 1)
        require((material, a, b, temp, role) == (43, 0, 0, 200, 1),
                "Retained source left the registered ambient RedBrick domain")
        result[index] = (material, a, b, temp, role, incarnation)
    require(len(result) == amount(snapshot["structural"], "retained structural cells", 1),
            "Retained source structural count differs from actual payload")
    return result


def stable_snapshot(before, after):
    require(snapshot_payload(before) == snapshot_payload(after),
            "Retained actual source payload changed")
    for key in ("id", "generation", "session", "body_generation", "width", "height",
                "geometry_revision", "material_revision", "topology_revision", "payload_digest"):
        require(digest_value(before[key]) == digest_value(after[key]),
                "Retained source identity or revision changed: "+key)


def match_snapshot_atoms(snapshot, captured):
    selected = atoms(captured)
    expected = {a["source_index"]: tuple(a[k] for k in
                ("material", "state_a", "state_b", "temperature", "role", "incarnation")) for a in selected}
    require(snapshot_payload(snapshot) == expected,
            "Completed retained snapshot differs from authenticated transfer atoms")


def deposited_payloads(payloads, quantity, columns):
    require(isinstance(payloads, list) and len(payloads) == quantity,
            "Incomplete deposited native payload readback")
    positions = set()
    for cell in payloads:
        point = (grid_integer(cell["x"], "deposited x"), grid_integer(cell["y"], "deposited y"))
        require(point not in positions and point[0] in columns and 0 <= point[1] < 220 and
                tuple(cell[k] for k in ("material", "state_a", "state_b", "temperature")) == (43, 0, 0, 200),
                "Duplicate, displaced or changed deposited native payload")
        positions.add(point)
    top = min(y for _, y in positions)
    require(positions == {(x, y) for x in columns for y in range(top, 220)},
            "Native deposition does not form the observed supported occupied columns")
    return positions


def loaded_retirement(rest, receipt, inventory, full_count):
    require(rest.get("ok") is True, "Loaded native population failed to retire")
    initial, final = motion_ledger(receipt), motion_ledger(rest["status"])
    status = rest["status"]
    same_owner(receipt, status)
    require(status.get("pending") is False and status.get("motion_held") is False and
            final["active"] == final["revoked"] == 0 and final["admitted"] == final["deposited"] == initial["admitted"] and
            initial["revoked"] == 0, "Retirement revoked material motion or invented new admission")
    start = amount(rest["initial_tick"], "initial retirement frontier", 0)
    finish = amount(rest["final_tick"], "final retirement frontier", 0)
    samples = rest["samples"]
    require(isinstance(samples, list) and 1 <= len(samples) <= 800 and
            rest["loaded_intervals"] == len(samples) and start == receipt["tick"] and
            finish == start+len(samples) == status["tick"] == digest_value(status["motion_frontier"]),
            "Loaded native and mechanical semantic frontiers differ")
    require(digest_value(status["debris"]["intervals"]) == digest_value(receipt["debris"]["intervals"])+len(samples),
            "Native lane ticked independently of the authoritative interval")
    source_cells = len(atoms(receipt["source_after"]["atoms"]))
    active = initial["active"]
    owner_us, motion_us, world_us, publication_us, remaining_us = [], [], [], [], []
    relocations = contacts = live_readbacks = active_updates = 0
    for offset, sample in enumerate(samples, 1):
        before = amount(sample["active_before"], "loaded population before", 1, 4096)
        after = amount(sample["active_after"], "loaded population after", 0, before)
        require(before == active and sample["native_tick"] == start+offset and
                sample["mechanical_segments"] == 4 and sample["full_body_count"] == full_count and
                sample["source_structural_cells"] == source_cells,
                "Loaded sample lost its active population, source or native frontier")
        require(counts(sample["material_counts"]) == inventory,
                "Complete per-material census changed during loaded native motion")
        active, active_updates = after, active_updates+before
        live_readbacks += after
        relocations += amount(sample["relocations_delta"], "authoritative relocations")
        contacts += amount(sample["contacts_delta"], "native contacts")
        whole = amount(sample["owner_interval_usec"], "whole owner duration")
        motion = amount(sample["motion_ns"], "lane motion nanoseconds")/1000
        native = amount(sample["native_world_tick_ns"], "single World tick nanoseconds", 1)/1000
        publication = amount(sample["publication_ns"], "lane publication nanoseconds")/1000
        require(sample.get("native_ns_is_instrumented") is True,
                "Zero or uninstrumented native World time cannot support cost separation")
        remainder = whole-motion-native-publication
        require(remainder >= -1, "Nested measured scopes exceed their owner interval")
        owner_us.append(whole); motion_us.append(motion); world_us.append(native)
        publication_us.append(publication); remaining_us.append(max(0, remainder))
    require(active == 0 and rest["peak_active"] == initial["active"] and
            sum(owner_us) > 0 and relocations > 0 and contacts > 0,
            "No complete loaded population, authoritative motion or contact")
    for key, delta in (("relocations", relocations), ("contacts", contacts), ("updates", active_updates)):
        require(digest_value(status["debris"][key])-digest_value(receipt["debris"][key]) == delta,
                "Per-interval observations disagree with cumulative native "+key)
    for sample_key, lane_key in (("motion_ns", "motion_ns"), ("native_world_tick_ns", "native_ns"),
                                 ("publication_ns", "publication_ns")):
        require(digest_value(status["debris"][lane_key]) == samples[-1][sample_key],
                "Final lane timing differs from its completed interval observation")
    return {"initial_tick": start, "final_tick": finish, "loaded_intervals": len(samples),
            "peak_active": initial["active"], "mean_active_before": active_updates/len(samples),
            "live_native_payload_readbacks": live_readbacks, "authoritative_relocations": relocations,
            "native_contact_events": contacts, "natural_motion_retirement": final,
            "complete_per_material_census_each_interval": "PASS",
            "whole_owner": timing(owner_us, "Complete direct owner call; diagnostics sampled afterward"),
            "native_motion": timing(motion_us, "Lane begin_interval motion; nested inside whole owner"),
            "native_world_tick": timing(world_us, "Exactly one existing World::tick; nested inside whole owner"),
            "lane_publication": timing(publication_us, "Lane detached publication; nested inside whole owner"),
            "remaining_owner": timing(remaining_us, "Whole owner minus three disjoint nested scopes; attribution unresolved; 1-us outer timer resolution"),
            "completed_intervals_per_summed_owner_second": len(samples)*1000000/sum(owner_us),
            "rate_scope": "Loaded completed calls only; excludes fixture setup and diagnostics; not wall FPS or production throughput"}


def completed_transport(row, first, second, roster_ids):
    before, after = row["source_before_transport"], row["source_after_transport"]
    stable_snapshot(before, after)
    match_snapshot_atoms(before, first["source_after"]["atoms"])
    match_snapshot_atoms(after, second["source_before"]["atoms"])
    earlier = atoms(first["source_after"]["atoms"])
    later = atoms(second["source_before"]["atoms"])
    # Normal native progression may change next_due_tick. Every other captured
    # atom field, including birth tick and incarnation, must survive transport.
    require([{k: v for k, v in a.items() if k != "next_due_tick"} for a in earlier] ==
            [{k: v for k, v in a.items() if k != "next_due_tick"} for a in later],
            "Repeated release lost retained component lineage or payload")
    source_id = digest_value(first["capture"]["source_id"])
    require(source_id == digest_value(second["capture"]["source_id"]) == before["id"] == after["id"],
            "Repeated release substituted a different coherent source")
    require(before["structural"] == after["structural"] == 128,
            "Wrong retained parent population during transport")
    start = row["first_retirement"]["final_tick"]
    previous_serial = amount(before["pose_serial"], "initial completed pose serial", 1)
    for offset, key, segments, vx in ((1, "actual_transport", 16, -540), (2, "actual_stop", 4, 0)):
        step = row[key]
        native = step["native_receipt"]
        readback = native["readback"]
        identity = native["identity"]
        require(step.get("accepted") is True and native.get("accepted") is True and
                native.get("owner_bound") is True and native.get("native_tick_completed") is True and
                native.get("phase") == "complete" and native.get("material_frontier_recorded") is True and
                step["completed_segments"] == step["segment_count"] == native["completed_segments"] == segments and
                native["native_tick_before"] == start+offset-1 and
                step["native_tick"] == native["native_tick"] == readback["native_tick"] == start+offset,
                "Parent transport lacks an actual completed common-owner interval")
        for value in (step["consumed_delta"], step["native_consumed_delta"], native["consumed_delta"]):
            close(value, 1/60, "transport physical duration")
        require(digest_value(first["owner_generation"]) == identity["generation"] == step["generation"] and
                digest_value(first["world_incarnation"]) == identity["world_incarnation"] == readback["world_incarnation"] and
                digest_value(first["native_instance_id"]) == (amount(identity["native_instance_id"],
                    "signed native ObjectID", -(1 << 63), (1 << 63)-1) & MASK64),
                "Parent transport changed actual native owner identity")
        cohort = readback["cohort"]
        require(isinstance(cohort, list) and len(cohort) == 16 and
                {x["id"] for x in cohort} == roster_ids and readback["active_bodies"] == 16,
                "Parent transport lacks all sixteen actual completed body observations")
        actual = next(x for x in cohort if x["id"] == source_id)
        require(actual["pose_serial"] == previous_serial+segments and
                actual["generation"] == before["generation"] and actual["session"] == before["session"] and
                actual["body_generation"] == before["body_generation"] and
                actual["geometry_revision"] == before["geometry_revision"],
                "Parent transport lost completed mechanical generation or pose progression")
        previous_serial = actual["pose_serial"]
        for field, expected in (("x", before["position_x"]-9), ("y", before["position_y"]),
                                ("vx", vx), ("vy", 0), ("rotation", 0), ("angular_velocity", 0)):
            close(actual[field], expected, "actual completed transport "+field)
    require(after["pose_serial"] == previous_serial and second["tick"] == start+2 and
            after["payload_digest"] == second["source_before"]["payload_digest"],
            "Repeated transfer did not use the completed transported source")
    for key, expected in (("position_x", before["position_x"]-9), ("position_y", before["position_y"]),
                          ("vx", 0), ("vy", 0), ("rotation", 0), ("angular_velocity", 0)):
        close(after[key], expected, "retained stopped source "+key)
    return {"completed_native_intervals": 2, "mechanical_segments": [16, 4],
            "displacement_cells": [-9, 0], "retained_cells": 128,
            "material_state_incarnation_and_birth_lineage": "PASS",
            "cell_schedule_scope": "Exact at each transfer; normal intervening native rescheduling allowed",
            "same_actual_source_resource": "PASS"}


def chemical_observation(row, prior, receipt):
    require(row.get("chemical_closed_inventory_oracle") == "NOT_REGISTERED",
            "Unregistered native chemistry was promoted to conservation")
    initial, final = counts(row["initial_material_counts"]), counts(row["final_material_counts"])
    before, after = row["coherent_parent_before"], row["coherent_parent_after"]
    stable_snapshot(before, after)
    match_snapshot_atoms(before, receipt["source_after"]["atoms"])
    require(before["id"] == after["id"] == digest_value(receipt["capture"]["source_id"]) and
            before["structural"] == 64 and initial[43] == 128 and 64 <= final[43] < initial[43],
            "Acid observation lacks retained coherent payload and removed deposited RedBrick")
    authored = row["authored_inputs"]
    require(isinstance(authored, list) and len(authored) == 28,
            "Chemical source authoring differs from registered bounded enclosure")
    additions, seen = [0]*256, set()
    for cell in authored:
        position = (grid_integer(cell["x"], "authored x"), grid_integer(cell["y"], "authored y"))
        material = amount(cell["material"], "authored material", 1, 255)
        require(position not in seen and material in (1, 12) and cell["state_b"] == 0 and
                cell["temperature"] == 200 and cell["state_a"] == (255 if material == 12 else 0),
                "Unregistered or duplicate chemical authoring payload")
        seen.add(position)
        additions[material] += 1
    require(additions[1] == 20 and additions[12] == 8 and
            initial == [a+b for a, b in zip(counts(prior["final_material_counts"]), additions)],
            "Chemical initial inventory does not join prior deposition and explicit authored sources")
    start = amount(row["initial_tick"], "chemical initial frontier")
    intervals = amount(row["completed_native_intervals"], "chemical native intervals", 1)
    status = row["motion"]
    same_owner(receipt, status)
    ledger = motion_ledger(status)
    require(start == prior["retirement"]["final_tick"] and intervals == 120 and
            row["final_tick"] == start+intervals == status["tick"] == digest_value(status["motion_frontier"]) and
            digest_value(status["debris"]["intervals"]) == digest_value(prior["retirement"]["status"]["debris"]["intervals"])+intervals and
            ledger["active"] == ledger["revoked"] == 0 and ledger["admitted"] == ledger["deposited"] == 64,
            "Chemical continuation invented motion, replacement or independent native time")
    return {"case_id": row["case_id"], "completed_native_intervals": intervals,
            "authored_material_inputs": {str(i): n for i, n in enumerate(additions) if n},
            "observed_material_deltas": {str(i): final[i]-initial[i] for i in range(256) if initial[i] != final[i]},
            "retained_coherent_cells": 64, "deposited_redbrick_before": initial[43]-64,
            "deposited_redbrick_after": final[43]-64, "retained_source_payload": "PASS",
            "automatic_native_wake": False,
            "chemical_scope": "EXISTING_NATIVE_WORLD_LAW_OBSERVATION_ONLY",
            "chemical_closed_inventory_oracle": "NOT_REGISTERED"}


def reduce_native_population(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("canonical_405_matched_cases") == "NOT_RUN" and
            report.get("chemical_transformations_are_separate_observations") is True,
            "Native population campaign failed or changed its registered scope")
    raw_transfers = report["completed_transfers"]
    require(isinstance(raw_transfers, list) and len(raw_transfers) == 4,
            "Four immediate exact transfer receipts required")
    transfers, receipts, identities = [], {}, set()
    for row in raw_transfers:
        case_id = row["case_id"]
        require(case_id in TRANSFER_CASES and case_id not in receipts,
                "Unregistered or duplicate native population transfer")
        receipt = row["transfer"]
        reduced = reduce_transfer(receipt)
        identity = (reduced["world_identity"], reduced["transaction"])
        require(identity not in identities and reduced["atoms"] == TRANSFER_CASES[case_id] and
                receipt["destination"] == "native_lattice" and receipt["dynamic"] is True and
                receipt["motion_capacity"] == 4096 and receipt["transfer_atom_limit"] == 256,
                "Transfer identity, exact quantity or experimental budget changed")
        ledger = motion_ledger(receipt)
        require(ledger["active"] == reduced["atoms"] and ledger["revoked"] == 0 and
                digest_value(receipt["motion_frontier"]) == receipt["tick"],
                "Immediate native material credit lacks complete motion publication")
        claims = {tuple(m["position"]): m for m in receipt["motion"]}
        for credit in receipt["native_credit"]:
            key = (credit["x"], credit["y"])
            require(key in claims and credit["motion_admission"] == 0 and
                    credit["initial_velocity_q"] == claims[key]["velocity_q"] == [0, 0],
                    "Stationary source native launch does not match its exact credited cells")
        identities.add(identity)
        receipts[case_id] = receipt
        transfers.append({"case_id": case_id, **reduced, "immediate_motion": ledger})
    raw_rows = report["records"]
    rows = {r["case_id"]: r for r in raw_rows}
    expected_rows = {"synthesis-population-native-64", "synthesis-population-native-256",
                     "synthesis-population-repeat-64-at16", "synthesis-population-native-64-acid-continuation"}
    require(len(rows) == len(raw_rows) == 4 and set(rows) == expected_rows,
            "Missing, duplicate or unregistered native population specimen")
    records, loaded = [], []
    for quantity, workers in ((64, 1), (256, 2)):
        case_id = "synthesis-population-native-"+str(quantity)
        row, receipt = rows[case_id], receipts[case_id+"-transfer"]
        inventory = closed_inventory(row)
        expected = counts(row["initial_material_counts"])
        require(row["atoms"] == quantity and row["workers_requested"] == workers and
                row["full_body_count"] == 1 and expected[43] == 2*quantity,
                "Native population specimen lost its actual structural partition")
        full_roster(row, receipt, 1)
        require(digest_value(receipt["debris"]["admitted"]) == quantity and
                digest_value(receipt["debris"]["deposited"]) == digest_value(receipt["debris"]["intervals"]) == 0,
                "Single release started with unregistered prior native claims")
        rest = loaded_retirement(row["retirement"], receipt, expected, 1)
        columns = {credit["x"] for credit in receipt["native_credit"]}
        settled = deposited_payloads(row["native_deposited_payloads"], quantity, columns)
        storage = digest_value(row["motion_storage_lower_bound"])
        require(storage > 0 and storage == digest_value(receipt["motion_storage_lower_bound"]),
                "Sparse storage estimate differs from admission observation")
        loaded.append(rest)
        records.append({"case_id": case_id, "atoms": quantity, "workers_requested": workers,
                        "worker_participation": "NOT_MEASURED", "actual_full_bodies": 1,
                        "inventory": inventory, "retirement": rest,
                        "independent_deposited_payloads": len(settled),
                        "deposition_bounds": [min(columns), min(y for _, y in settled), len(columns),
                                               220-min(y for _, y in settled)],
                        "admission_call": timing([amount(row["transfer_usec"], "complete transfer duration")],
                            "One whole owner transition call; capture, debit, native credit, geometry and acknowledgements overlap this scope"),
                        "sparse_storage_lower_bound_bytes": storage,
                        "memory_scope": "Lane estimate only; excludes World, backend, allocator overhead and process RSS"})
    repeated = rows["synthesis-population-repeat-64-at16"]
    first, second = (receipts["synthesis-population-repeat-"+part+"-64"] for part in ("first", "second"))
    same_owner(first, second, transaction=False)
    require(first["transaction"] != second["transaction"] and
            digest_value(first["source_resource_id"]) == digest_value(second["source_resource_id"]),
            "Repeated destruction substituted its source or reused a retired transaction")
    roster = full_roster(repeated, first, 16)
    full_roster(repeated, second, 16)
    refusal = repeated["ordinary_refusal"]
    require(refusal.get("ok") is False and refusal.get("outcome") in ("Busy", "Capacity") and
            refusal.get("fragment_refusal_delta") == 1 and refusal.get("parent_fragment_deferred") is True,
            "Repeated sixteen-body relief lacks actual ordinary full-rigid deferral")
    inventory = closed_inventory(repeated)
    expected = counts(repeated["initial_material_counts"])
    require(expected[43] == 15*19+3*64 and repeated["workers_requested"] == 4 and
            repeated.get("automatic_wake") is False,
            "Repeated release altered the admitted population or wake policy")
    first_rest = loaded_retirement(repeated["first_retirement"], first, expected, 16)
    second_rest = loaded_retirement(repeated["second_retirement"], second, expected, 16)
    require(motion_ledger(first)["admitted"] == 64 and motion_ledger(second)["admitted"] == 128 and
            motion_ledger(second)["deposited"] == 64 and
            first_rest["natural_motion_retirement"]["deposited"] == 64 and
            second_rest["natural_motion_retirement"]["deposited"] == 128,
            "Second release reused capacity before acknowledged natural retirement")
    transport = completed_transport(repeated, first, second, roster)
    columns = {c["x"] for c in first["native_credit"]}
    require(columns == {c["x"] for c in second["native_credit"]},
            "Second actual release was not aligned above the existing deposit")
    first_deposit = deposited_payloads(repeated["first_native_deposited_payloads"], 64, columns)
    final_deposit = deposited_payloads(repeated["final_native_deposited_payloads"], 128, columns)
    require(first_deposit < final_deposit and
            min(y for _, y in final_deposit) == min(y for _, y in first_deposit)-8,
            "Later native release displaced or failed to accumulate on prior deposited payload")
    loaded.extend((first_rest, second_rest))
    records.append({"case_id": repeated["case_id"], "inventory": inventory,
                    "workers_requested": 4, "worker_participation": "NOT_MEASURED",
                    "actual_full_bodies": 16, "ordinary_capacity_relief": "PASS",
                    "first_retirement": first_rest, "second_retirement": second_rest,
                    "actual_parent_transport": transport, "independent_deposited_payloads": [64, 128],
                    "supported_accumulation_added_rows": 8, "prior_deposit_payload_retained": "PASS",
                    "automatic_native_wake": False})
    chemical = chemical_observation(rows["synthesis-population-native-64-acid-continuation"],
                                    rows["synthesis-population-native-64"],
                                    receipts["synthesis-population-native-64-transfer"])
    readbacks = sum(x["live_native_payload_readbacks"] for x in loaded)
    require(amount(report["independent_native_motion_readbacks"], "live native readbacks") == readbacks,
            "Live native payload readback count differs from actual active intervals")
    return {"schema": "cybersand.m5.native-population-independent-reduction.v1", "ok": True,
            "transfers": transfers, "records": records, "chemical_observation": chemical,
            "loaded_native_intervals": sum(x["loaded_intervals"] for x in loaded),
            "live_native_payload_readbacks": readbacks,
            "live_readback_scope": "Fixture executes native payload and coherent-mask queries for each active claim; individual live tuples are not exported",
            "complete_material_census": "PASS_EACH_CLOSED_LOADED_INTERVAL",
            "destination_lineage_scope": "Canonical transfer capture; native runtime per-cell lineage is not persisted",
            "chemical_closed_inventory_oracle": "NOT_REGISTERED",
            "postlaunch_physical_fidelity": "INCONCLUSIVE; experimental gravity, lattice motion and inelastic contact",
            "native_claim_budget": 4096, "transfer_atom_limit": 256, "ordinary_full_body_limit": 16,
            "simultaneous_release_batches": "NOT_QUALIFIED; each prior motion population retires first",
            "common_405_matched_cases": "NOT_RUN", "process_rss_and_allocations": "NOT_MEASURED",
            "source_runtime_custody": "REQUIRES_EXTERNAL_EXACT_SOURCE_BUILD_AND_EXECUTION_MANIFESTS",
            "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--marker", default="M5_SYNTHESIS_NATIVE_POPULATION")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    text = args.input.read_text(encoding="utf-8")
    if args.input.suffix == ".log":
        rows = [s[len(args.marker)+1:] for s in text.splitlines() if s.startswith(args.marker+" ")]
        require(len(rows) == 1, "Expected one native population terminal")
        report = json.loads(rows[0])
    else:
        report = json.loads(text)
    result = reduce_native_population(report)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n", encoding="utf-8")
    print(json.dumps({"ok": True, "transfers": len(result["transfers"]),
                      "loaded_intervals": result["loaded_native_intervals"],
                      "live_native_payload_readbacks": result["live_native_payload_readbacks"],
                      "chemistry": result["chemical_closed_inventory_oracle"]}))


if __name__ == "__main__":
    main()
