"""Independent committed-custody, physical-fault and forward-completion oracle."""
from canonical import digest_value, require, verify_exact_rectangles
from reduce_engine import atoms, close, grid_integer, mass_properties, reduce_source_partition, vector
from reduce_micro_material import inventory, reduce_micro_transfer, reduce_compact_disposal


def partition(before, after, source):
    require(before["complete"] == after["complete"] and before["native"] == after["native"] and
            not before["micro"] and not before["held"] and not after["held"] and
            after["micro"] == source["capture"]["atoms"], "Global compact recovery inventory does not close")
    retained = dict(before["coherent"])
    for atom in source["capture"]["atoms"]:
        key = (digest_value(source["capture"]["source_id"]), atom["source_index"])
        value = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
        require(retained.pop(key, None) == value, "Global coherent inventory did not own the compact debit")
    require(retained == after["coherent"], "Unrelated coherent material changed during recovery")


def held_custody(value, completed, source):
    require(value["phase"] == "SourceGeometryInstalled" and value["pending"] is True and
            value["held_atoms"] == value["committed_atoms"] == source["count"] and
            value["world_credited_atoms"] == 0 and value["native_credit"] == [] and
            atoms(value["held_inventory"]) == source["capture"]["atoms"] and
            value["microfragment"]["active"] is False and value["microfragment"]["inventory"] == [],
            "Postdebit fault lost custody or credited material before physical acceptance")
    for key in ("capture", "source_before", "source_after", "physical_before", "physical_frozen", "physical_after"):
        require(value[key] == completed[key], "Forward completion altered committed source witness: "+key)
    for key in ("transaction", "world_identity", "owner_generation", "destination_generation", "source_resource_id", "tick"):
        require(str(value[key]) == str(completed[key]), "Forward completion changed time or transaction identity: "+key)


def reduce_micro_lifecycle(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual compact lifecycle campaign failed")
    rows = {r["case_id"]: r for r in report["records"]}
    require(len(rows) == len(report["records"]) == 4, "Missing or duplicate compact lifecycle rows")
    recovered = rows["M5-supp-micro-installation-recovery-001"]
    completed = recovered["forward_completed"]
    source, reduced = reduce_micro_transfer(completed, recovered["actual_installation"])
    require(str(recovered["resource_id"]) == reduced["actual_physical"]["resource"], "Recovery replaced the installed physical resource")
    for value in (recovered["held"], recovered["after_refusal"], recovered["physical_refusal"]["custody"]):
        held_custody(value, completed, source)
    for key, reason in (("stale", "stale_transaction_resource"), ("physical_refusal", "micro_actual_installation_readback"),
                        ("duplicate", "micro_installation_order"), ("late", "micro_installation_order")):
        require(recovered[key].get("accepted") is False and recovered[key].get("ok") is False and
                recovered[key].get("reason") == reason, "Missing attributable compact refusal: "+key)
    before, after = inventory(recovered["initial"]), inventory(recovered["final"])
    partition(before, after, source)
    require(recovered["initial"]["tick"] == source["tick"] and recovered["final"]["tick"] == source["tick"]+1,
            "Recovery duplicated or lost completed native time")
    reduced.update(case_id=recovered["case_id"], postdebit_exclusive_custody="PASS", same_resource_forward_completion="PASS",
                   stale_duplicate_late_refusal="PASS", complete_per_material_inventory="PASS", continuation_native_intervals=1)
    mutated = rows["M5-supp-micro-active-mutation-001"]
    transfer, retained = mutated["transfer"], mutated["retained"]
    mutated_source = reduce_source_partition(transfer)
    slot = transfer["microfragment"]
    require(transfer["destination"] == "microfragment" and slot["active"] is True and
            atoms(slot["inventory"]) == mutated_source["capture"]["atoms"], "Mutation fixture lacks actual compact authority")
    installation = slot["installation"]
    require(installation.get("verified") is True and installation.get("installed") is True and
            digest_value(installation["space_id"]) == mutated_source["space"] and
            digest_value(installation["resource_id"]) != mutated_source["resource"], "Mutation fixture compact physical resource absent")
    mass, x, y, inertia = mass_properties(mutated_source["capture"]["atoms"], mutated_source["capture"]["bounds"][2])
    for got, expected in zip([installation["mass"], *vector(installation["com"], 2, "compact COM"), installation["inertia"]], (mass, x, y, inertia)):
        close(got, expected, "pre-mutation installed compact mass properties")
    verify_exact_rectangles(mutated_source["capture"]["atoms"], mutated_source["capture"]["bounds"][2],
                            [[grid_integer(v, "compact rectangle") for v in s["rectangle"]] for s in installation["shapes"]])
    require(mutated["actual_mutated_mass"] == 10 and mass == 9 and
            mutated["refusal"].get("accepted") is False and mutated["refusal"].get("material_credit") is False and
            mutated["refusal"].get("reason") == mutated["helper"]["fault"] == "live_geometry_or_space_changed" and
            mutated["helper"]["authoritative_material_cells"] == 0,
            "Actual derived-resource fault did not stop mechanics without claiming material")
    require(mutated["replacement_accepted"] is False and mutated["demo_replacement_accepted"] is False,
            "Active compact authority allowed unacknowledged World replacement")
    for key in ("transaction", "world_identity", "tick", "owner_generation", "destination_generation"):
        require(str(retained[key]) == str(transfer[key]), "Active physical refusal changed time or material identity")
    require(retained["microfragment"]["active"] is True and
            atoms(retained["microfragment"]["inventory"]) == mutated_source["capture"]["atoms"] and
            retained["held_inventory"] == [] and retained["native_credit"] == [],
            "Physical quarantine lost or double-counted admitted compact inventory")
    census = inventory(mutated["inventory"])
    require(census["micro"] == mutated_source["capture"]["atoms"] and not census["held"],
            "Active mutation census disagrees with authoritative compact inventory")
    retirements = [reduce_compact_disposal(rows[recovered["case_id"]+"-disposal"], source["capture"],
                    reduced["actual_physical"]["resource"], source["space"], completed["owner_generation"],
                    recovered["final"]["tick"], len(recovered["actual_installation"]["shapes"])),
                   reduce_compact_disposal(rows[mutated["case_id"]+"-disposal"], mutated_source["capture"],
                    installation["resource_id"], mutated_source["space"], transfer["owner_generation"],
                    retained["tick"], len(installation["shapes"]))]
    return {"schema": "cybersand.m5.micro-lifecycle-reduction.v1", "ok": True, "recovery": reduced,
            "active_fault": {"case_id": mutated["case_id"], "derived_mass_before": mass,
                "derived_mass_after": mutated["actual_mutated_mass"], "actual_advance_refusal": "PASS",
                "replacement_refusal": "PASS", "retained_authoritative_atoms": len(census["micro"]),
                "native_time_advanced": 0, "helper_owns_material": False,
                "complete_inventory_scope": "Initial all-material partition exported; unchanged final census additionally asserted by fixture"},
            "natural_micro_material_retirement": False, "physical_resource_retirement": retirements,
            "common_405_matched_cases": "NOT_RUN", "source_runtime_custody": "Requires external exact-source manifests"}
