#!/usr/bin/env python3
"""Independent same-World natural recut/retirement/reuse stress reduction.

This is a separately registered 512x1024 fixture, not an extension or relabelling
of the original 405 comparisons. Original rest/projection predicates are reused.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path
from canonical import digest_value, require
from reduce_engine import atoms, capture, close, grid_integer, reduce_source_partition, reduce_transfer
from reduce_compact_recut import geometry, plan
from reduce_compact_envelope_reuse import direct_native
from reduce_dynamic_destruction import compact_transfer, full_resource_key, physical, selected_transfer
from reduce_micro_retirement import reduce_retirement
from reduce_micro_roster import roster_inventory

MARKER = "M5_RECUT_CONTINUING_STRESS_RESULT "
CASE = "M5-R3-same-world-recut-natural-reuse-003"


def read_log(path):
    result = None
    with Path(path).open(encoding="utf-8") as stream:
        for line in stream:
            require(not line.lstrip().startswith(("SCRIPT ERROR:", "ERROR:", "FATAL:")), "Actual-engine error retained")
            if line.startswith(MARKER):
                require(result is None, "Duplicate terminal")
                result = json.loads(line[len(MARKER):])
    require(result is not None, "Missing terminal")
    return result


def native_claims(row, expected, retirement_prepared=False):
    status = row["m5"]
    if "debris" not in status:
        require(not expected and not status.get("motion", []) and row["native_readback"] == [], "Missing native claim authority")
        return {}
    lane = status["debris"]; claims = status["motion"]
    require(len(claims) == digest_value(lane["active"]) == digest_value(status["motion_active"]) <= 4096,
            "Active native population differs")
    require(status.get("motion_held") is False and status.get("pending") is retirement_prepared,
            "Native observation has an unregistered held or pending frontier")
    result = {}; points = set(); momentum = [0, 0]
    for cell in claims:
        serial = digest_value(cell["serial"])
        point = tuple(grid_integer(v, "native claim coordinate") for v in cell["position"])
        velocity = tuple(grid_integer(v, "native q256 velocity") for v in cell["velocity_q"])
        require(serial > 0 and serial not in result and point not in points and len(point) == len(velocity) == 2,
                "Duplicate or invalid native claim")
        require(0 <= point[0] < 512 and 0 <= point[1] < 1024 and
                all(-2048 <= v <= 2048 for v in velocity) and cell["material"] == 43,
                "Native claim left declared source/material/motion bounds")
        points.add(point); result[serial] = (point, velocity, 43)
        momentum[0] += velocity[0]; momentum[1] += velocity[1]
    require(set(result) == expected, "Earlier native serial cohort changed or retired")
    signed = {key: int(lane[key]) for key in ("launch_x", "launch_y", "gravity_y", "clamp_y", "contact_x", "contact_y", "revoked_x", "revoked_y")}
    require(momentum == [signed["launch_x"] + signed["contact_x"] + signed["revoked_x"],
                         signed["launch_y"] + signed["gravity_y"] + signed["clamp_y"] + signed["contact_y"] + signed["revoked_y"]],
            "Native represented momentum does not close")
    require(digest_value(lane["admitted"]) == len(expected) and digest_value(lane["deposited"]) == digest_value(lane["revoked"]) == 0 and
            digest_value(status["motion_frontier"]) == row["tick"], "Earlier native admission or frontier changed")
    readbacks = row["native_readback"]
    require(len(readbacks) == len(result), "Incomplete direct native material readback")
    seen = set()
    for read in readbacks:
        serial = digest_value(read["serial"]); point = (read["x"], read["y"]); actual = read["actual"]
        require(serial in result and serial not in seen and point == result[serial][0], "Direct native serial/position changed")
        require(read["stored_material"] == 43 and read["mask"] == 0 and actual.get("ok") is True and
                actual["material"] == 43 and actual["state_a"] == actual["state_b"] == 0 and actual["temperature"] == 200,
                "Direct native material differs from earlier claim")
        seen.add(serial)
    return result


def reduce_report(report):
    require(report.get("schema") == "cybersand.m5.recut-continuing-stress.v1" and report.get("ok") is True and
            report.get("failures") == [] and len(report["records"]) == 1, "Actual continuing stress failed")
    case = report["records"][0]
    require(case["case_id"] == CASE and case["extent"] == [512, 1024] and case["cycle_count"] == 3 and
            case["rest_interval_limit"] == 60 and case["segments"] == 4 and case["workers_configured"] == 2 and
            len(case["cycles"]) == 3, "Predeclared actual stress population changed")
    prep = case["preparation"]; initial = prep["authored"]
    initial_inv = roster_inventory(initial["inventory"])
    full = dict(initial_inv["full"]); native = [0] * 256; native[1] = 2048
    total = native.copy(); total[43] = 548
    require(initial_inv["complete"] == total and initial_inv["native"] == native and len(full) == 548 and
            (initial["tick"], initial["physics_step"]) == (1, 0), "Exact authored stress population changed")
    active = {}; earlier = set(); resources = set(); generations = set(); freed = set(); slot_generations = {}
    sinks = 0; intervals = 0; observed = 0; contacts = {}; retirements = []; recuts = []; reuses = []
    admitted_parents = set(); previous_claims = {}; native_origin = {}; maximum_compacts = 0
    lane_identity = None; deposited = {}

    def observe(row, retirement_prepared=False):
        nonlocal observed, maximum_compacts
        inv = roster_inventory(row["inventory"])
        require(inv["full"] == full and inv["native"] == native and inv["complete"] == total and not inv["held"] and
                set(inv["compact"]) == set(active), "Complete material custody changed")
        require(row["full_count"] == len(row["full_resources"]) == len(row["full_physical"]) == len(row["native_shards"]) == 16 and
                full_resource_key(row) == full_resource_key(initial), "Actual sixteen-full-body roster changed")
        require(row["tick"] == row["inventory"]["tick"] == int(row["m5"]["tick"]), "Mixed completed native frontiers")
        for body in row["full_physical"]:
            identity = digest_value(body["id"])
            shard = next(s for s in row["native_shards"] if digest_value(s["id"]) == identity)
            require(shard["owns_inventory"] is True and shard["has_body"] is True and shard["geometry_pending"] is False and
                    digest_value(shard["generation"]) > 0 and 0 < shard["width"] * shard["height"] <= 16384,
                    "Full source authority or storage bounds changed")
            payload = {cell[0]: tuple(cell[1:]) for cell in shard["occupied"]}
            require(len(payload) == len(shard["occupied"]) and all(len(cell) == 7 and 0 <= cell[0] < shard["width"] * shard["height"]
                    and all(type(value) is int for value in cell) for cell in shard["occupied"]), "Sparse material carrier lost or duplicated source cells")
            require(payload == {index: value for (owner, index), value in full.items() if owner == identity},
                    "Full material carrier differs from complete inventory")
            geometry(body["physical"], [(i % shard["width"], i // shard["width"]) for i in payload])
        actual = {digest_value(p["resource_id"]): p for p in row["actual"]}
        require(len(actual) == len(row["actual"]) == len(active) and
                set(actual) == {item["resource"] for item in active.values()} and not freed.intersection(actual),
                "Actual compact resource missing, aliased or already freed")
        shapes = {}
        for tx, item in active.items():
            slot, payload = inv["compact"][tx]; observation = slot["observation"]
            require(payload == item["capture"]["atoms"] and slot["slot"] == item["slot"] and
                    digest_value(observation["resource_id"]) == item["resource"] and
                    digest_value(observation["destination_generation"]) == item["generation"] and
                    digest_value(observation["component_digest"]) == digest_value(item["capture"]["component_digest"]),
                    "Compact source payload or generation changed")
            require(int(slot["completed_native_tick"]) == row["tick"] and
                    int(observation["physics_step"]) == row["physics_step"] and row["tick"] - int(observation["completed_tick"]) in (0, 1),
                    "Compact observation is stale")
            dimensions = physical(actual[item["resource"]], payload, item["capture"]["bounds"][2], item["resource"],
                                  item["space"], observation["pose"], shapes)
            require(dimensions["rectangles"] <= 16 and len(payload) <= 64 and
                    actual[item["resource"]]["sleeping"] is observation["sleeping"], "Existing per-slot envelope changed")
            if actual[item["resource"]]["contacts"]: contacts.setdefault(item["resource"], set()).add(row["physics_step"])
        status = row["m5"]
        if status.get("enabled"):
            require((status["microfragment_capacity_slots"], status["microfragment_capacity_atoms"], status["microfragment_capacity_shapes"]) == (4, 256, 64) and
                    status["microfragment_count"] == len(active), "Existing cumulative compact envelope changed")
        maximum_compacts = max(maximum_compacts, len(active))
        refs = sum(len(p["shapes"]) for p in row["actual"])
        dimensions = {tuple(shape["half_extents"]) for p in row["actual"] for shape in p["shapes"]}
        require(row["helper"].get("pooled_shape_references", 0) == refs and row["helper"].get("pooled_shapes", 0) == len(dimensions) and
                row["helper"].get("authoritative_material_cells", 0) == 0, "Physical shape custody differs")
        accounting = row["accounting"]
        require(accounting["authored_created"][43] == 548 and accounting["authored_destroyed"][43] == sinks, "Explicit authored sources/sinks changed")
        for material in range(1, 256):
            expected = sum(accounting[k][material] for k in ("setup_created", "authored_created", "world_tick_delta", "created"))
            expected -= sum(accounting[k][material] for k in ("authored_destroyed", "destroyed", "expired", "reset_disposed"))
            require(expected == total[material], "Lifetime material accounting does not close")
        observed += 1
        if lane_identity is not None:
            require(tuple(digest_value(row["m5"][key]) for key in ("world_identity", "world_incarnation", "owner_generation",
                    "native_instance_id", "motion_lane_generation")) == lane_identity, "Same-World native owner or lane identity changed")
        return native_claims(row, earlier, retirement_prepared)

    def same_time(before, after):
        require((before["tick"], before["physics_step"]) == (after["tick"], after["physics_step"]), "Transaction advanced simulation time")
        require(before["m5"].get("motion", []) == after["m5"].get("motion", []), "Transaction changed earlier native claims")

    def advance(before, entry):
        nonlocal intervals, previous_claims
        require(entry["receipt"].get("accepted") is True, "Continuing owner interval refused")
        after = entry["after"]; claims = observe(after)
        require(after["tick"] == before["tick"] + 1 and after["physics_step"] == before["physics_step"] + 4,
                "Skipped, duplicated or relabelled interval")
        require(all(claims[s][0][1] >= previous_claims[s][0][1] for s in earlier), "Earlier native fall reverses without an authored input")
        previous_claims = claims; intervals += 1
        return after

    def add_compact(item, tx):
        require(tx not in active and item["resource"] not in resources and item["generation"] not in generations,
                "A transaction, actual RID or generation was reused")
        old = slot_generations.get(item["slot"])
        if old is not None:
            require(item["generation"] > old[0] and old[1] in freed, "Slot reused before physical retirement or without generation advancement")
            reuses.append({"slot": item["slot"], "old_generation": old[0], "new_generation": item["generation"]})
        slot_generations[item["slot"]] = (item["generation"], item["resource"])
        active[tx] = item; resources.add(item["resource"]); generations.add(item["generation"])

    observe(initial)
    require(len(prep["cuts"]) == 4, "Authored bridge population changed")
    for cut in prep["cuts"]:
        receipt = cut["receipt"]
        require(receipt.get("ok") is True and receipt["operation"] == "erase" and cut["installed"].get("accepted") is True and
                full.pop((digest_value(receipt["owner"]), receipt["cell"]), None) == (43, 0, 0, 200, 1, 2),
                "Bridge sink lacks exact material or acknowledged geometry")
        sinks += 1; total[43] -= 1
    observe(prep["native_before"])
    native_receipt = prep["native_transfer"]
    reduced_native = reduce_transfer(native_receipt)
    source = reduce_source_partition(native_receipt)
    require(native_receipt["dynamic"] is True and reduced_native["atoms"] == 15, "Earlier fifteen-cell native cohort changed")
    parent = digest_value(source["capture"]["source_id"])
    for atom in source["capture"]["atoms"]:
        require(full.pop((parent, atom["source_index"]), None) == tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation")),
                "Earlier native credit differs from exact source debit")
    native[43] += 15
    earlier = {digest_value(c["serial"]) for c in prep["native_after"]["m5"]["motion"]}
    require(len(earlier) == 15, "Earlier native identity population changed")
    lane_identity = tuple(digest_value(prep["native_after"]["m5"][key]) for key in ("world_identity", "world_incarnation",
                          "owner_generation", "native_instance_id", "motion_lane_generation"))
    previous_claims = observe(prep["native_after"]); native_origin = dict(previous_claims)
    previous = prep["native_after"]
    require((previous["tick"], previous["physics_step"]) == (1, 0), "Initial authoring or transfer advanced time")
    for number, cycle in enumerate(case["cycles"]):
        require(cycle["index"] == number and len(cycle["separation"]) == 13 and len(cycle["waits"]) <= 60 and
                len(cycle["retirements"]) == 2, "Predeclared cycle population changed")
        same_time(previous, cycle["before"]); observe(cycle["before"])
        receipt = selected_transfer(cycle["transfer"])
        rid = digest_value(receipt["microfragment"]["observation"]["resource_id"])
        actual = next(p for p in cycle["transferred"]["actual"] if digest_value(p["resource_id"]) == rid)
        item = compact_transfer(receipt, actual); parent = digest_value(item["capture"]["source_id"])
        require(len(item["capture"]["atoms"]) == 15 and parent not in admitted_parents and not active, "Independent compact source changed")
        admitted_parents.add(parent)
        for atom in item["capture"]["atoms"]:
            require(full.pop((parent, atom["source_index"]), None) == tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation")),
                    "Compact source debit differs from exact credit")
        add_compact(item, digest_value(receipt["transaction"])); observe(cycle["transferred"])
        same_time(cycle["before"], cycle["transferred"]); previous = cycle["transferred"]
        mass = sum(key[0] == parent for key in full)
        for index, entry in enumerate(cycle["separation"]):
            commands = entry["commands"]
            if index in (0, 12):
                require(len(commands) == 1 and commands[0]["kind"] == "impulse" and digest_value(commands[0]["body_id"]) == parent and
                        commands[0]["torque"] == 0.0, "Unregistered parent command")
                impulse = [float(x.strip()) for x in commands[0]["impulse"].strip("()").split(",")]
                require(impulse == [(-60 if index == 0 else 60) * mass, 0], "Bounded parent separation impulse changed")
            else: require(commands == [], "Unexpected physical command")
            previous = advance(previous, entry)
        same_time(previous, cycle["recut_before"]); observe(cycle["recut_before"])
        split = cycle["recut"]["compact_split"]
        require(cycle["recut"].get("accepted") is True and split["phase"] == "Complete" and split["pending"] is False,
                "Recut did not complete")
        prepared = copy.deepcopy(split); prepared.update(phase="Prepared", pending=True)
        reduced = plan(prepared, cycle["recut_before"])
        require(reduced["source_atoms"] == 15 and reduced["child_atoms"] == [7, 7] and abs(split["source"]["pose"][4]) > 1 and
                abs(split["source"]["pose"][5]) < 1e-5, "Registered moving zero-angular recut changed")
        old = active.pop(digest_value(split["source"]["transaction"]))
        require(old["capture"]["atoms"] == atoms(split["source_atoms"]), "Wrong recut source material")
        retired_source = split["source_retirement"]
        require(all(retired_source.get(k) is True for k in ("body_freed", "slot_released", "derived_shape_references_released", "native_material_partition_committed")) and
                retired_source["natural_material_retirement"] is False and digest_value(retired_source["resource_id"]) == old["resource"],
                "Recut source physical retirement missing")
        freed.add(old["resource"]); sinks += 1; total[43] -= 1
        for child in split["children"]:
            captured = capture(child); slot = cycle["recut_after"]["m5"]["microfragments"][child["slot"]]; observation = slot["observation"]
            for got, wanted in zip(observation["pose"], captured["proposed_pose"]): close(got, wanted, "actual child inherited motion")
            add_compact({"capture": captured, "slot": child["slot"], "resource": digest_value(observation["resource_id"]),
                         "space": old["space"], "generation": digest_value(captured["destination_generation"]), "observation": observation},
                        digest_value(captured["transaction"]))
        observe(cycle["recut_after"]); same_time(cycle["recut_before"], cycle["recut_after"])
        recuts.append(reduced); previous = cycle["recut_after"]
        attempts = cycle["attempts"]; accepted = 0
        for waited in range(len(cycle["waits"]) + 1):
            expected_slots = sorted(item["slot"] for item in active.values())
            group = [a for a in attempts if a["waited_intervals"] == waited]
            require(sorted(a["slot"] for a in group) == expected_slots, "Natural retirement attempt omitted, duplicated or reordered")
            for attempt in group:
                same_time(previous, attempt["before"]); observe(attempt["before"])
                accepted_preparation = attempt["receipt"].get("accepted") is True
                if accepted_preparation:
                    require(attempt["receipt"]["retirement"]["phase"] == "Prepared" and
                            attempt["receipt"]["retirement"]["pending"] is True, "Accepted preparation lacks explicit pending custody")
                observe(attempt["after"], retirement_prepared=accepted_preparation)
                same_time(attempt["before"], attempt["after"])
                if not attempt["receipt"].get("accepted"):
                    require(attempt["receipt"].get("reason") == "Unsupported", "Unregistered natural retirement refusal")
                    continue
                retirement = cycle["retirements"][accepted]; accepted += 1
                require(retirement["slot"] == attempt["slot"] and retirement["waited_intervals"] == waited and
                        retirement["prepared"] == attempt["receipt"] and retirement["complete"].get("accepted") is True,
                        "Accepted retirement differs from observed attempt")
                tx, natural = next((tx, a) for tx, a in active.items() if a["slot"] == attempt["slot"])
                complete = retirement["complete"]["retirement"]
                reduced = reduce_retirement(complete, natural["capture"], natural["observation"])
                require(contacts.get(natural["resource"]) and complete["physical_before"]["pose"][1] > natural["capture"]["proposed_pose"][1] + 1,
                        "Natural retirement lacks actual fall and support contacts")
                points = {(credit["x"], credit["y"]): credit for credit in complete["native_credit"]}
                require(len(points) == reduced["atoms"] == 7, "Exact child native deposition changed")
                direct_native(retirement["native_cells"], points)
                require(not set(points).intersection(deposited), "A later retirement overwrote earlier deposited material")
                deposited.update(points)
                del active[tx]; freed.add(natural["resource"]); native[43] += 7
                observe(retirement["after"]); same_time(retirement["before"], retirement["after"])
                require(not retirement["after"]["m5"]["microfragments"][natural["slot"]]["active"] and
                        not retirement["after"]["m5"]["microfragments"][natural["slot"]]["retirement_pending"],
                        "Retired slot still owns pending resources")
                retirements.append(reduced); previous = retirement["after"]
            if waited < len(cycle["waits"]): previous = advance(previous, cycle["waits"][waited])
        require(len(attempts) == sum(len([a for a in attempts if a["waited_intervals"] == n]) for n in range(len(cycle["waits"]) + 1)) and
                accepted == 2 and not active, "Retirement attempts outside declared completed interval population")
        observe(cycle["after"]); same_time(previous, cycle["after"]); previous = cycle["after"]
    observe(case["final"]); same_time(previous, case["final"])
    require(len(full) == 484 and native[43] == 57 and total[43] == 541 and sinks == 7 and len(retirements) == 6 and
            len(recuts) == 3 and len(reuses) == 6 and len(resources) == len(freed) == 9 and maximum_compacts == 2,
            "Final exact lifecycle or resource population differs")
    require(all(previous_claims[s][0][1] > native_origin[s][0][1] for s in earlier), "Earlier native cohort did not actually continue falling")
    require(len(deposited) == 42, "Natural deposited-cell identity population changed")
    direct_native(case["final_deposited_native_cells"], deposited)
    expected_checks = 563 + sum(20 + len(c["waits"]) + sum(not a["receipt"].get("accepted", False) for a in c["attempts"]) for c in case["cycles"]) + 3
    require(report["checks"] == expected_checks, "Actual assertion population changed")
    owner_retirement = case["whole_owner_retirement"]
    require(case["helper_empty"] is True and case["final"]["raw_resources"] == [] and
            case["final"]["helper"]["pooled_shapes"] == case["final"]["helper"]["pooled_shape_references"] == 0 and
            owner_retirement.get("accepted") is True and owner_retirement.get("phase") == "held" and
            owner_retirement.get("reason") == "native_owner_retired" and "m5_micro_resource_retirement" not in owner_retirement,
            "Empty compact helper or explicit final owner retirement differs")
    return {"schema": "cybersand.m5.recut-continuing-stress-reduction.v1", "ok": True,
            "evidence_reduction": "PASS", "physical_disposition": "PASS_BOUNDED_DOMAIN", "checks": report["checks"],
            "cycles": 3, "recuts": recuts, "natural_retirements": retirements, "slot_reuses": reuses,
            "actual_native_intervals": intervals, "independent_snapshots": observed, "earlier_active_native_claims": len(earlier),
            "native_claim_minimum_fall_cells": min(previous_claims[s][0][1] - native_origin[s][0][1] for s in earlier),
            "actual_compact_resources_created_and_freed": len(resources), "maximum_compacts_at_completed_observations": maximum_compacts,
            "compact_slot_capacity": 4, "final_exact_deposited_native_cells": len(deposited),
            "natural_refusals": sum(not a["receipt"].get("accepted", False) for c in case["cycles"] for a in c["attempts"]),
            "final_material_partition": {"authored": 548, "authored_sinks": 7, "coherent": 484, "compact": 0, "native": 57},
            "original405_new_comparison_identities": 0, "representation_equivalence": "INCONCLUSIVE",
            "disposition": "EXPERIMENTAL_DRAFT_HOLD", "owner_physical_acceptance": False}


def adverse(report):
    mutations = [
        ("missing_cycle", lambda r: r["records"][0]["cycles"].pop()),
        ("changed_rest_bound", lambda r: r["records"][0].update(rest_interval_limit=61)),
        ("dropped_native_readback", lambda r: r["records"][0]["cycles"][1]["before"]["native_readback"].pop()),
        ("native_material_changed", lambda r: r["records"][0]["cycles"][1]["before"]["native_readback"][0].update(stored_material=1)),
        ("native_claim_retired", lambda r: r["records"][0]["cycles"][2]["after"]["m5"]["motion"].pop()),
        ("child_material_lost", lambda r: r["records"][0]["cycles"][1]["recut_after"]["inventory"]["micro_atoms"].pop()),
        ("unforced_rest_omitted", lambda r: r["records"][0]["cycles"][0]["waits"].pop()),
        ("sleep_forged", lambda r: r["records"][0]["cycles"][0]["retirements"][0]["complete"]["retirement"]["physical_before"].update(sleeping=False)),
        ("native_credit_incomplete", lambda r: r["records"][0]["cycles"][2]["retirements"][1]["complete"]["retirement"]["native_credit"].pop()),
        ("resource_not_freed", lambda r: r["records"][0]["cycles"][1]["recut"]["compact_split"]["source_retirement"].update(body_freed=False)),
        ("unknown_parent_impulse", lambda r: r["records"][0]["cycles"][2]["separation"][1].update(commands=[{"kind": "impulse"}])),
        ("lost_retirement_refusal", lambda r: r["records"][0]["cycles"][0]["attempts"].pop(0)),
        ("wrong_final_census", lambda r: r["records"][0]["final"]["inventory"]["complete_material_counts"].__setitem__(43, 540)),
        ("pending_completed_interval", lambda r: r["records"][0]["cycles"][0]["waits"][0]["after"]["m5"].update(pending=True)),
        ("hidden_pending_preparation", lambda r: next(a for a in r["records"][0]["cycles"][0]["attempts"] if a["receipt"].get("accepted"))["after"]["m5"].update(pending=False)),
        ("pooled_shape_leak", lambda r: r["records"][0]["final"]["helper"].update(pooled_shape_references=1)),
        ("owner_retirement_not_acknowledged", lambda r: r["records"][0]["whole_owner_retirement"].update(accepted=False)),
        ("substituted_native_lane", lambda r: r["records"][0]["cycles"][1]["after"]["m5"].update(motion_lane_generation="999")),
        ("lost_prior_native_deposit", lambda r: r["records"][0]["final_deposited_native_cells"].pop()),
        ("changed_prior_native_deposit", lambda r: r["records"][0]["final_deposited_native_cells"][0]["actual"].update(temperature=201)),
    ]
    rejected = []
    for name, mutation in mutations:
        changed = copy.deepcopy(report); mutation(changed)
        try: reduce_report(changed)
        except (AssertionError, ValueError, KeyError, IndexError, TypeError, StopIteration) as error:
            rejected.append({"control": name, "rejected": True, "reason": str(error)})
        else: raise AssertionError("Accepted adverse evidence: " + name)
    return rejected


def main():
    parser = argparse.ArgumentParser(); parser.add_argument("log", type=Path); parser.add_argument("--output", type=Path); parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args(); report = read_log(args.log); result = reduce_report(report)
    result["log_sha256"] = hashlib.sha256(args.log.read_bytes()).hexdigest()
    if args.adverse: result["adverse_controls"] = adverse(report)
    rendered = json.dumps(result, indent=2) + "\n"
    if args.output: args.output.write_text(rendered)
    else: print(rendered, end="")


if __name__ == "__main__": main()
