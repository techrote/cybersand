"""Actual Registry-to-compact material admission and same-World inventory oracle."""
from collections import Counter
import math
from canonical import digest_value, integer, require, verify_exact_rectangles
from reduce_engine import (atoms, close, grid_integer, mass_properties, quantiles,
                           reduce_source_partition, reduce_transfer, vector)
from reduce_lifecycle import counts, motion_ledger
from periodic_readback import periodic_rotation_difference


def coherent(value):
    require(isinstance(value, list), "Missing coherent inventory")
    result = {}
    for atom in value:
        key = (digest_value(atom["source_id"]), integer(atom["local_index"], "coherent local coordinate", 0, 65535))
        require(key[0] > 0 and key not in result, "Duplicate coherent material identity")
        result[key] = tuple(integer(atom[k], k, lo, hi) for k, lo, hi in
                            (("material", 1, 255), ("state_a", 0, 255), ("state_b", 0, 255),
                             ("temperature", -32768, 32767), ("role", 0, 255), ("incarnation", 0, (1 << 32)-1)))
    return result


def inventory(value):
    native, complete = counts(value["world_material_counts"]), counts(value["complete_material_counts"])
    full = coherent(value["coherent_atoms"])
    require(isinstance(value["held_atoms"], list) and isinstance(value["micro_atoms"], list),
            "Inventory atom fields must be arrays, including empty custody")
    held = atoms(value["held_atoms"]) if value["held_atoms"] else []
    micro = atoms(value["micro_atoms"]) if value["micro_atoms"] else []
    computed = list(native)
    for payload in full.values():
        computed[payload[0]] += 1
    for atom in held + micro:
        computed[atom["material"]] += 1
    require(computed == complete, "World/full/micro/held complete material inventory does not close")
    return {"native": native, "complete": complete, "coherent": full, "held": held, "micro": micro}


def raw_physical(record, capture, resource, space, pose):
    require(record.get("direct_state_available") is True and digest_value(record["resource_id"]) == resource and
            digest_value(record["space_id"]) == space, "Compact resource is absent or in a shadow space")
    width = capture["bounds"][2]
    mass, x, y, inertia = mass_properties(capture["atoms"], width)
    for key, value in (("mass", mass), ("inertia", inertia), ("effective_inverse_mass", 1/mass),
                       ("effective_inverse_inertia", 1/inertia)):
        close(record[key], value, "compact "+key)
    for key in ("com", "effective_local_com"):
        for got, expected in zip(vector(record[key], 2, key), (x, y)):
            close(got, expected, "compact "+key)
    for index, (got, expected) in enumerate(zip(vector(record["pose"], 3, "compact pose") +
                                               vector(record["velocity"], 3, "compact velocity"), pose)):
        if index == 2:
            # Preserve the existing absolute 1e-5 readback gate on the local
            # orientation difference, without a winding-dependent tolerance.
            close(periodic_rotation_difference(got, expected), 0.0, "completed compact physical orientation")
        else:
            close(got, expected, "completed compact physical pose")
    rectangles, shape_ids = [], set()
    for shape in record["shapes"]:
        rid = digest_value(shape["resource_id"])
        require(rid > 0 and rid not in shape_ids, "Missing or duplicate compact shape resource")
        shape_ids.add(rid)
        hx, hy = vector(shape["half_extents"], 2, "compact shape half extents")
        a, b, c, d, tx, ty = vector(shape["transform"], 6, "compact shape transform")
        for got, expected in zip((a, b, c, d), (1, 0, 0, 1)):
            close(got, expected, "compact exact rectangle basis")
        rectangles.append([grid_integer(v, "compact rectangle") for v in (tx-hx, ty-hy, hx*2, hy*2)])
    require(len(rectangles) <= 16, "Compact experimental shape budget exceeded")
    geometry = verify_exact_rectangles(capture["atoms"], width, rectangles)
    return {"geometry": geometry, "mass": mass, "com": [x, y], "inertia": inertia,
            "resource": str(resource), "space": str(space)}


def reduce_micro_transfer(record, actual, motion_domain="stationary"):
    source = reduce_source_partition(record, motion_domain)
    capture = source["capture"]
    require(record.get("destination") == "microfragment" and record["native_credit"] == [] and
            record["held_inventory"] == [] and record["full_body_count"] == record["active_full_body_count"] == 16,
            "Compact destination owns wrong matter or changes full-body roster")
    slot = record["microfragment"]
    require(slot.get("active") is True and slot.get("quarantined") is False and
            slot["capacity_slots"] in (1, 4) and (slot["capacity_atoms"], slot["capacity_shapes"]) == (64, 16),
            "Compact material slot is inactive or changed its declared budget")
    require(atoms(slot["inventory"]) == capture["atoms"], "Compact material credit differs from exact Registry capture")
    installation, observation = slot["installation"], slot["observation"]
    resource = digest_value(installation["resource_id"])
    require(resource > 0 and resource != source["resource"] and installation.get("installed") is True and
            installation.get("verified") is True and digest_value(installation["space_id"]) ==
            digest_value(installation["admitted_space_id"]) == source["space"], "Actual compact installation missing")
    for key, expected in (("transaction", record["transaction"]), ("destination_generation", record["destination_generation"]),
                          ("owner_generation", record["owner_generation"]), ("resource_id", resource),
                          ("space_id", source["space"]), ("component_digest", capture["component_digest"])):
        require(digest_value(observation[key]) == digest_value(expected), "Compact observation identity mismatch: "+key)
    require(digest_value(observation["completed_tick"]) == digest_value(slot["completed_native_tick"]) == source["tick"],
            "Compact admission invents native time")
    pose = vector(capture["proposed_pose"], 6, "captured child pose")
    for got, expected in zip(vector(installation["pose"], 6, "installed child pose"), pose):
        close(got, expected, "compact installed inherited pose")
    physical = raw_physical(actual, capture, resource, source["space"], pose)
    require(digest_value(actual["component_digest"]) == digest_value(capture["component_digest"]) and
            digest_value(actual["owner_generation"]) == digest_value(record["owner_generation"]) and
            digest_value(actual["destination_generation"]) == digest_value(record["destination_generation"]),
            "Independent backend readback lost destination generation or payload identity")
    return source, {"transaction": str(record["transaction"]), "world_identity": str(record["world_identity"]),
                    "atoms": source["count"], "component_digest": source["canonical"]["canonical_component_digest"],
                    "source_partition": "PASS", "micro_credit": "PASS", "parent_geometry": "PASS",
                    "actual_physical": physical, "native_tick": source["tick"],
                    "budget": {"slots": slot["capacity_slots"], "atoms": 64, "shapes": 16},
                    "initial_parent_motion": motion_domain.upper()}


def reduce_compact_disposal(disposal, capture, resource, space, owner_generation, tick, shape_count):
    require(disposal.get("raw_resources_empty") is True and disposal.get("natural_material_retirement") is False and
            disposal.get("retained_micro_atoms_before") == len(capture["atoms"]),
            "Whole-owner disposal must preserve material until explicit World disposal")
    retirement = disposal["resource_retirement"]
    require(retirement.get("body_freed") is True and retirement.get("natural_material_retirement") is False and
            retirement.get("scope") == "explicit_whole_owner_disposal" and retirement["shape_count"] == shape_count,
            "Actual compact physical retirement is missing or relabelled as material retirement")
    for key, expected in (("resource_id", resource), ("space_id", space), ("owner_generation", owner_generation),
                          ("completed_tick", tick)):
        require(digest_value(retirement[key]) == digest_value(expected), "Physical retirement identity mismatch: "+key)
    require(atoms(disposal["inventory_after_physical_retirement"]) == capture["atoms"],
            "Physical resource retirement erased or changed authoritative compact material")
    return {"actual_body_resource_freed": str(resource), "exact_material_atoms_retained_until_world_disposal": len(capture["atoms"]),
            "native_tick": tick, "natural_material_retirement": False, "scope": "Explicit whole-owner disposal"}


def reduce_micro_report(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual micro-material campaign failed")
    periodic_rows = report.get("orientation_readback_contract") == "periodic-principal-v1"
    expected = {"M5-supp-actual-micro-material-001", "M5-supp-actual-micro-native-mixed-001"}
    rows = [r for r in report["records"] if "micro_transfer" in r]
    require(len(rows) == 2 and {r["case_id"] for r in rows} == expected, "Missing actual micro and mixed specimens")
    all_rows = {r["case_id"]: r for r in report["records"]}
    require(len(all_rows) == len(report["records"]) == 4 and set(all_rows) == expected | {x+"-disposal" for x in expected},
            "Missing or duplicate actual compact disposal record")
    result = []
    for row in rows:
        transfer = row["micro_transfer"]
        source, reduced = reduce_micro_transfer(transfer, row["initial_actual_physical"])
        initial, installed, final = (inventory(row[k]) for k in ("initial", "installed", "final_inventory"))
        require(initial["complete"] == installed["complete"] == final["complete"] and
                not initial["micro"] and not initial["held"] and not installed["held"] and not final["held"],
                "Complete transfer inventory lost, duplicated or unaccounted")
        require(installed["micro"] == final["micro"] == source["capture"]["atoms"], "Compact-owned atom state changed")
        expected_full = dict(initial["coherent"])
        for atom in source["capture"]["atoms"]:
            key = (digest_value(source["capture"]["source_id"]), atom["source_index"])
            payload = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
            require(expected_full.pop(key, None) == payload, "Global coherent source inventory did not own captured compact atom")
        native_result = None
        expected_native = list(initial["native"])
        if row["native_transfer"]:
            native = row["native_transfer"]
            native_result = reduce_transfer(native)
            require(native["world_identity"] == transfer["world_identity"] and native["transaction"] != transfer["transaction"],
                    "Mixed transfer did not use one World and distinct transactions")
            for atom in atoms(native["capture"]["atoms"]):
                key = (digest_value(native["capture"]["source_id"]), atom["source_index"])
                payload = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
                require(expected_full.pop(key, None) == payload, "Mixed native source overlaps previous debit")
                expected_native[atom["material"]] += 1
            lane = motion_ledger(row["final_status"])
            require(digest_value(row["final_status"]["debris"]["relocations"]) > 0, "Mixed native matter did not move")
            native_result.update(motion=lane, relocations=digest_value(row["final_status"]["debris"]["relocations"]))
        require(expected_full == installed["coherent"] == final["coherent"] and
                expected_native == installed["native"] == final["native"], "Global retained/native material partition changed")
        roster = row["physical_full_roster"]
        resources = {digest_value(b["rid"]) for b in roster}
        require(len(roster) == len(resources) == 16 and source["resource"] in resources and
                digest_value(reduced["actual_physical"]["resource"]) not in resources and
                all(b.get("installed") is True and digest_value(b["space"]) == source["space"] and b["shapes"] > 0 for b in roster),
                "Actual sixteen-body same-space roster or separate compact resource absent")
        refusal = row["native_capacity_refusal"]
        require(refusal.get("accepted") is False and
                ((transfer["microfragment"]["capacity_slots"] == 1 and refusal.get("outcome") == "Capacity") or
                 (transfer["microfragment"]["capacity_slots"] == 4 and refusal.get("reason") == "m5_source_missing")),
                "Historical one-slot capacity or successor missing-source refusal did not occur")
        completed, segments = row["completed_intervals"], row["segments"]
        require(completed == len(row["rows"]) == len(row["interval_usec"]) == len(row["observation_usec"]) == 180 and segments == 4,
                "Actual completed micro interval population changed")
        initial_step = digest_value(transfer["microfragment"]["observation"]["physics_step"])
        start_pose = row["initial_actual_physical"]["pose"]
        rotations, contacts = [], 0
        for i, observed in enumerate(row["rows"]):
            require(observed["native_tick"] == source["tick"]+i+1 and observed["physics_step"] == initial_step+(i+1)*segments,
                    "Compact physics/native frontier skipped or double stepped")
            pose = vector(observed["pose"], 3, "completed compact pose")
            velocity = vector(observed["velocity"], 3, "completed compact velocity")
            if periodic_rows:
                native_pose = vector(observed["native_pose"], 6, "completed native compact pose")
                for axis, (actual_value, native_value) in enumerate(zip(pose+velocity, native_pose)):
                    if axis == 2:
                        close(periodic_rotation_difference(actual_value, native_value), 0.0,
                              "completed interval compact orientation")
                    else:
                        close(actual_value, native_value, "completed interval compact motion")
            rotations.append(abs(pose[2]-start_pose[2]))
            contacts += integer(observed["contacts"], "actual sampled contacts", 0, 1000000)
        require(max(rotations) > .1 and row["translated"] is True and row["rotated"] is True and
                contacts == row["cumulative_contact_samples"] > 0 and row["actual_full_body_contact"] is True and
                row["actual_terrain_contact"] is True, "Actual continuing compact mechanics missing")
        slot = row["final_status"]["microfragment"]
        require(slot["active"] is True and slot["quarantined"] is False and atoms(slot["inventory"]) == installed["micro"],
                "Final authoritative compact custody disappeared")
        final_tick = source["tick"] + completed
        observation = slot["observation"]
        require(digest_value(slot["completed_native_tick"]) == row["final_inventory"]["tick"] == final_tick and
                digest_value(observation["completed_tick"]) == final_tick-1 and
                digest_value(observation["physics_step"]) == initial_step+completed*segments,
                "Mechanical observation/native completion frontiers inconsistent")
        require(observation["transaction"] == transfer["transaction"] and
                observation["resource_id"] == reduced["actual_physical"]["resource"] and
                digest_value(observation["component_digest"]) == digest_value(source["capture"]["component_digest"]),
                "Retained compact custody lost its admission identity")
        last = row["rows"][-1]
        final_physical = raw_physical(row["final_actual_physical"], source["capture"],
                                     digest_value(reduced["actual_physical"]["resource"]), source["space"], last["pose"]+last["velocity"])
        reduced.update(case_id=row["case_id"], full_body_count=16, completed_native_intervals=completed,
                       mechanical_segments=segments, complete_per_material_census="PASS",
                       retained_coherent_atom_partition="PASS", final_physical=final_physical,
                       sampled_contact_total=contacts, maximum_observed_rotation=max(rotations),
                       completed_native_pose_readbacks=completed if periodic_rows else 0,
                       contact_classification="Actual source assertions; per-contact resource histories not exported",
                       native_destination=native_result, whole_owner_timing=quantiles(row["interval_usec"]),
                       ordinary_refusal_observed=row["ordinary_refusal"].get("outcome"),
                       ordinary_refusal_scope="Not used as independent full-rigid capacity proof",
                       natural_material_retirement=False, final_material_custody="ACTIVE_SLOT_RETAINED")
        result.append(reduced)
    disposal = [all_rows[case+"-disposal"] for case in expected]
    require(all(r.get("raw_resources_empty") is True and r.get("natural_material_retirement") is False
                and r.get("retained_micro_atoms_before") == 9 for r in disposal), "Whole-owner disposal observation incomplete")
    return {"schema": "cybersand.m5.micro-material-independent-reduction.v1", "ok": True,
            "records": result, "G5": "PASS_SCOPED_ONE_AUTHORITATIVE_COMPACT_SLOT",
            "G6": "PASS_SCOPED_SAME_WORLD_FULL_MICRO_NATIVE_DESTRUCTION",
            "runtime_custody": "REQUIRES_SOURCE_MATCHED_BUILD_AND_EXECUTION",
            "natural_material_retirement": "NOT_IMPLEMENTED_WHOLE_OWNER_DISPOSAL_ONLY",
            "complete_native_material_state_census": "PER_MATERIAL_COUNTS_ONLY",
            "canonical_405_matched_cases": "NOT_RUN", "physical_fidelity": "INCONCLUSIVE",
            "disposition": "EXPERIMENTAL_DRAFT_HOLD"}
