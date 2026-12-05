"""Independent exact custody and timing oracle for the existing value batch queue."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path
import sys

from canonical import digest_value, integer, require
from metrics import timing
from reduce_engine import atoms, capture, grid_integer, reduce_source_partition, vector
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_roster import roster_inventory
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "native_debris"))
from reduce_renaissance_native import check_transfer, motion, owner_identity

MARKER = "M5_RENAISSANCE_BATCH_RESULT "
CASES = {
    "four-distinct": (4, 0, ("compact", "native", "compact", "native"), (True, True, True, True), 2, 18),
    "stale-capture": (1, 0, ("native",), (False,), 0, 0),
    "capacity-after-success": (6, 3, ("compact", "compact", "native"), (True, False, True), 4, 9),
}
PAYLOAD = ("material", "state_a", "state_b", "temperature", "role", "incarnation")


def tuple_payload(atom):
    return tuple(atom[key] for key in PAYLOAD)


def compact_transfer(receipt, actual):
    value = copy.deepcopy(receipt)
    selected = [r for r in value["microfragments"] if r["slot"] == value["micro_slot"]]
    require(len(selected) == 1 and selected[0]["active"] is True, "Missing exact selected material slot")
    value["microfragment"] = selected[0]
    source, reduced = reduce_micro_transfer(value, actual)
    return source, reduced, selected[0]["observation"]


def claim_values(status, material_pending=False):
    if "debris" not in status:
        require(not status.get("motion", []), "Unowned native claim observations")
        return {}
    # Motion claims own zero additional matter. The independent material
    # partition below retains the actual pending holder and source prefix.
    # Normalize only this separate claim-observation check, never the evidence.
    detached = dict(status)
    if status.get("pending") is True:
        require(material_pending, "Unexplained pending material custody")
        detached["pending"] = False
    if "motion" not in status:
        # The first native credit changes the World before terrain ack admits
        # any motion. The existing lane correctly refuses a completed readback
        # at that boundary. Zero cumulative claims can be established from
        # every actual counter; an unavailable nonempty cohort never qualifies.
        require(material_pending and status.get("pending") is True and
                status.get("phase") == "WorldCommitted" and status.get("dynamic") is True and
                status.get("motion_observation_available") is False and
                status.get("motion_held") is False and
                digest_value(status["motion_active"]) == digest_value(status["motion_admitted"]) == 0 and
                all(digest_value(value) == 0 for value in status["debris"].values()),
                "Unavailable motion is not an empty, unadmitted first-credit boundary")
        return {}
    return motion(detached)


def direct_motion(row, material_pending=False):
    observed = claim_values(row["m5_status"], material_pending)
    rows = row["live_native_readback"]
    require(isinstance(rows, list) and len(rows) == len(observed), "Incomplete actual native claim readback")
    seen = set()
    for cell in rows:
        serial = digest_value(cell["serial"])
        require(serial in observed and serial not in seen, "Unknown or duplicated actual native motion cell")
        seen.add(serial)
        position, _, material = observed[serial]
        require((grid_integer(cell["x"], "native x"), grid_integer(cell["y"], "native y")) == position and
                cell["mask"] == 0 and cell["stored_material"] == material,
                "Native claim does not identify its actual unprotected World cell")
        actual = cell["actual"]
        require(actual.get("ok") is True and actual.get("owner") == "World" and
                tuple(actual[key] for key in ("material", "state_a", "state_b", "temperature")) ==
                (material, 0, 0, 200), "Actual claimed material payload changed")
    return observed


def physical_cohort(row, inventory, captured, compact, full_resources, tick, step, interval):
    resources = {digest_value(value["resource_id"]): value for value in row["actual_physical"]}
    require(len(resources) == len(row["actual_physical"]) == len(inventory["compact"]) and
            not full_resources.intersection(resources), "Actual compact resource cohort missing or duplicated")
    require(len(row["full_resources"]) == len(set(map(digest_value, row["full_resources"]))) == 16 and
            set(map(digest_value, row["full_resources"])) == full_resources,
            "Source freeze/refusal replaced an ordinary allocated full-body resource")
    seen_slots, seen_generations = set(), set()
    for tx, (slot, payload) in inventory["compact"].items():
        require(tx in compact and tx in captured, "Unknown material-owning compact transaction")
        original = compact[tx]; observation = slot["observation"]; source = captured[tx]
        resource = digest_value(observation["resource_id"])
        generation = digest_value(observation["destination_generation"])
        require(slot["slot"] == original["slot"] and slot["slot"] not in seen_slots and
                generation not in seen_generations and generation == original["generation"] and
                resource == original["resource"] and resource in resources and
                payload == source["capture"]["atoms"] and slot.get("retirement_pending") is False,
                "Compact slot, generation, resource or exact material payload changed")
        seen_slots.add(slot["slot"]); seen_generations.add(generation)
        require(digest_value(slot["completed_native_tick"]) == tick and
                digest_value(observation["completed_tick"]) == tick-int(interval) and
                digest_value(observation["physics_step"]) == step,
                "Compact observation mixes native or selected-backend physical frontiers")
        actual = resources[resource]
        raw_physical(actual, source["capture"], resource, source["space"],
                     vector(observation["pose"], 6, "completed compact pose"))
        require(digest_value(actual["owner_generation"]) == original["owner"] and
                digest_value(actual["destination_generation"]) == generation and
                digest_value(actual["component_digest"]) == digest_value(source["capture"]["component_digest"]),
                "Independent actual compact identity differs from authoritative material slot")
    return resources


def partition(row, basis, captured, compact, full_resources):
    current = roster_inventory(row["inventory"])
    state, queue = row["m5_status"], row["queue"]
    request = queue["current"]
    require(type(row["owner_pending"]) is bool and row["owner_pending"] == bool(request) and
            (not state.get("pending", False) or row["owner_pending"]),
            "Queue/app/native pending material boundaries disagree")
    require(current["complete"] == basis["complete"], "Intermediate complete material census changed")
    expected_full = dict(basis["full"]); native = list(basis["native"]); removed = set()

    def debit(source, selected, label):
        parent = digest_value(source["capture"]["source_id"])
        for atom in selected:
            key = (parent, atom["source_index"])
            require(key not in removed and expected_full.pop(key, None) == tuple_payload(atom),
                    "Missing, duplicated or altered exact source debit: "+label)
            removed.add(key)

    for tx, (_, payload) in current["compact"].items():
        require(tx in captured, "Unregistered compact source custody")
        debit(captured[tx], payload, "compact")
    credits = []
    for outcome in row["results"]:
        if outcome["accepted"] and outcome["destination"] == "native":
            receipt = outcome["receipt"]; tx = digest_value(receipt["transaction"])
            require(tx in captured, "Unregistered completed native source")
            credits.append((tx, captured[tx], receipt["native_credit"]))
    if request:
        tx = digest_value(state["transaction"])
        require(tx in captured and digest_value(state["capture"]["source_id"]) == request["id"] and
                capture(state["capture"]) == captured[tx]["capture"], "Current owner no longer holds the queued canonical capture")
        # A prepared reservation owns zero matter; a completed destination may
        # also have exhausted the holder before the app clears its request.
        # Canonical source captures remain subject to the nonempty atom rule.
        held = atoms(state["held_inventory"]) if state["held_inventory"] else []
        require(held == current["held"], "Current held suffix differs from actual Registry inventory")
        debit(captured[tx], current["held"], "committed holder")
        live_credits = state["native_credit"]
        require((request["destination"] == "native" or not live_credits) and
                len(live_credits) <= len(captured[tx]["capture"]["atoms"]), "Wrong or excessive pending destination credit")
        if request["destination"] == "native":
            credits.append((tx, captured[tx], live_credits))
        if state["phase"] != "Complete":
            require(state["held_atoms"] == len(current["held"]) and
                    state["world_credited_atoms"] == len(live_credits) and
                    state["committed_atoms"] == len(current["held"])+len(live_credits),
                    "Known committed prefix and held suffix counters do not close")
        else:
            require(not current["held"] and state["held_atoms"] == state["committed_atoms"] == state["world_credited_atoms"] == 0,
                    "Completed native holder retained material twice")
    else:
        require(not current["held"] and not state.get("pending", False), "Unexplained committed holder outside a current request")
    expected_readback = {}
    for tx, source, credited in credits:
        selected = {atom["source_index"]: atom for atom in source["capture"]["atoms"]}
        indices = [integer(cell["source_index"], "credited source index", 0, 16383) for cell in credited]
        require(indices == [atom["source_index"] for atom in source["capture"]["atoms"][:len(indices)]],
                "Native committed credit is not its exact canonical prefix")
        observed = [selected[index] for index in indices]
        require(all(all(cell[key] == atom[key] for key in ("material", "state_a", "state_b", "temperature"))
                    for cell, atom in zip(credited, observed)), "Native prefix payload differs from captured matter")
        debit(source, observed, "native")
        for credit in credited:
            atom = selected[credit["source_index"]]
            native[atom["material"]] += 1
            position = (grid_integer(credit["x"], "credit x"), grid_integer(credit["y"], "credit y"))
            index = atom["source_index"]; pose = source["pose"]
            require(position == (int(pose[0])+index%source["width"], int(pose[1])+index//source["width"]) and
                    credit["native_occupancy"] is False, "Native credit projection or protected occupancy changed")
            key = (tx, index)
            require(key not in expected_readback, "Native transfer credited twice")
            expected_readback[key] = (position, atom)
    require(expected_full == current["full"] and native == current["native"],
            "Complete source/native/held/compact material partition does not close")
    rows = row["native_readback"]; seen = set()
    require(len(rows) == len(expected_readback), "Incomplete actual World readback of credited material")
    for cell in rows:
        key = (digest_value(cell["transaction"]), integer(cell["source_index"], "source index", 0, 16383))
        require(key in expected_readback and key not in seen, "Unknown or duplicated direct native credit witness")
        seen.add(key); position, atom = expected_readback[key]; actual = cell["actual"]
        require((cell["x"], cell["y"]) == position and cell["mask"] == 0 and
                cell["stored_material"] == atom["material"] and actual.get("ok") is True and
                actual.get("owner") == "World" and
                all(actual[k] == atom[k] for k in ("material", "state_a", "state_b", "temperature")),
                "Actual World credit differs from exact source payload")
    require(row["full_body_count"] == (15 if request and state["phase"] != "Prepared" else 16),
            "Only the current frozen full source may temporarily leave the admitted ordinary roster")
    physical_cohort(row, current, captured, compact, full_resources, row["native_tick"], row["physics_step"], False)
    claims = direct_motion(row, bool(request))
    if "debris" in state:
        motion_count = sum(len(outcome["receipt"]["native_credit"]) for outcome in row["results"]
                           if outcome["accepted"] and outcome["destination"] == "native")
        if request and request["destination"] == "native" and state["phase"] == "Complete":
            motion_count += len(state["native_credit"])
        require(digest_value(state["debris"]["admitted"]) == motion_count and len(claims) == motion_count and
                digest_value(state["debris"]["deposited"]) == 0, "Motion authority must follow terrain acknowledgement, with no deposition before time")
    return current, claims


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual queued batch qualification failed")
    records = report["records"]
    require(len(records) == 3 and {r["kind"] for r in records} == set(CASES), "Missing or duplicated batch specimens")
    summaries = []
    for case in records:
        kind = case["kind"]; cuts, seeds, destinations, expected_results, compact_count, native_count = CASES[kind]
        require(case["case_id"] == "M5-R8-queue-"+kind+"-001" and case["owns_material"] is False and
                case["atomic"] is False and case["ordinary_capacity"] == 16 and
                case["authored_initial_cuts"] == cuts, "Changed batch research scope or source fixture")
        initial = roster_inventory(case["initial"])
        expected_initial = [0]*256; expected_initial[1] = 2048; expected_initial[43] = 304-cuts
        require(initial["complete"] == expected_initial and not initial["compact"] and not initial["held"] and
                initial["native"][43] == 0 and len({key[0] for key in initial["full"]}) == 16,
                "Initial complete sixteen-body material partition changed")
        bodies = case["physical_full_roster"]
        full_resources = {digest_value(body["rid"]) for body in bodies}
        full_ids = {digest_value(body["id"]): digest_value(body["rid"]) for body in bodies}
        spaces = {digest_value(body["space"]) for body in bodies}
        require(len(bodies) == len(full_resources) == len(full_ids) == 16 and min(full_resources) > 0 and
                len(spaces) == 1 and min(spaces) > 0, "Missing distinct actual full resources in one selected space")
        enqueue = case["enqueue"]; requests = enqueue["requests"]
        require(enqueue.get("accepted") is True and enqueue.get("owns_material") is False and
                isinstance(requests, list) and len(requests) == len(destinations) <= 4,
                "Bounded value preparation owns matter or omits requests")
        ids = [integer(r["id"], "queued source", 1, (1 << 63)-1) for r in requests]
        require(ids == sorted(set(ids)) and tuple(r["destination"] for r in requests) == destinations,
                "Distinct parents are not canonically ordered with explicit destinations")
        requested = sorted((r["id"], r["destination"]) for r in case["requested"])
        require(requested == [(r["id"], r["destination"]) for r in requests],
                "Published value batch changed requested parent or destination")
        require(case["duplicate_parent_refusal"].get("accepted") is False and
                case["duplicate_parent_refusal"].get("reason") == "batch_distinct_parent_and_explicit_destination_required" and
                case["busy_enqueue_refusal"].get("accepted") is False and
                case["busy_enqueue_refusal"].get("reason") == "batch_owner_busy" and
                case["capacity_enqueue_refusal"].get("accepted") is False and
                case["capacity_enqueue_refusal"].get("reason") == "batch_capacity",
                "Duplicate, busy replacement or oversized value batch was accepted")
        outcomes = case["results"]
        require(len(outcomes) == len(requests) and
                tuple(result["accepted"] for result in outcomes) == expected_results and
                all(type(result["accepted"]) is bool for result in outcomes),
                "Individual request results were collapsed, omitted or relabelled")
        after = case["after_batch"]
        actual = {digest_value(r["resource_id"]): r for r in after["actual_physical"]}
        require(len(actual) == len(after["actual_physical"]) == compact_count, "Missing actual final compact resources")
        captured, compact, parents, generations = {}, {}, set(), set()
        native_previous = {}
        known_claims = {}
        native_identity = (owner_identity(case["after_enqueue"]["m5_status"])
                           if "debris" in case["after_enqueue"]["m5_status"] else None)
        all_receipts = [("compact", r, None) for r in case["seed_transfers"]]
        require(len(all_receipts) == seeds, "Initial authoritative compact population differs")
        for request, outcome in zip(requests, outcomes):
            require(outcome["id"] == request["id"] and outcome["destination"] == request["destination"],
                    "Individual receipt was attributed to the wrong queued parent")
            if outcome["accepted"]:
                all_receipts.append((outcome["destination"], outcome["receipt"], request))
            elif kind == "stale-capture":
                refusal = outcome["receipt"]
                require(refusal.get("reason") == "batch_capture_changed" and
                        (str(refusal["observation"]["capture"]["component_digest"]) != request["component_digest"] or
                         str(refusal["observation"]["capture"]["material_revision"]) != request["material_revision"]),
                        "Changed queued source was not refused before authoritative preparation")
            else:
                refusal = outcome["receipt"]
                require(refusal.get("outcome", refusal.get("reason")) == "Capacity",
                        "Expected material-slot capacity refusal was replaced with an unrelated failure")
        world_identity = None
        for destination, receipt, request in all_receipts:
            tx = digest_value(receipt["transaction"])
            require(tx > 0 and tx not in captured, "Duplicate independently committed transaction")
            if destination == "compact":
                slot = next(r for r in receipt["microfragments"] if r["slot"] == receipt["micro_slot"])
                resource = digest_value(slot["observation"]["resource_id"])
                require(resource in actual, "Actual compact resource absent from final installed cohort")
                source, _, observation = compact_transfer(receipt, actual[resource])
                generation = digest_value(observation["destination_generation"])
                require(generation not in generations, "Compact destination generation duplicated")
                generations.add(generation)
                compact[tx] = {"slot": slot["slot"], "resource": resource, "generation": generation,
                               "owner": digest_value(observation["owner_generation"])}
                if "debris" in native_previous:
                    require(claim_values(receipt) == claim_values(native_previous) and
                            owner_identity(receipt) == native_identity, "Compact admission changed previous native claims")
            else:
                source = reduce_source_partition(receipt)
                _, added = check_transfer(receipt, native_previous, 43)
                claims = claim_values(receipt)
                if native_identity is None:
                    native_identity = owner_identity(receipt)
                require(owner_identity(receipt) == native_identity, "Native admissions replaced owner or lane")
                for serial in added:
                    require(serial not in known_claims, "Native serial introduced twice")
                    known_claims[serial] = claims[serial]
            parent = digest_value(source["capture"]["source_id"])
            require(parent in full_ids and parent not in parents and source["resource"] == full_ids[parent] and
                    source["space"] in spaces and source["count"] == 9, "Wrong actual source resource, reused parent or fragment size")
            parents.add(parent)
            require(source["tick"] == case["before_batch"]["native_tick"], "Admission advanced native semantic time")
            identity = digest_value(receipt["world_identity"])
            if world_identity is None:
                world_identity = identity
            require(identity == world_identity, "Batch transfers crossed native World identities")
            if request is not None:
                require(parent == request["id"] and
                        digest_value(source["capture"]["source_generation"]) == request["generation"] and
                        str(source["capture"]["component_digest"]) == request["component_digest"] and
                        str(source["capture"]["material_revision"]) == request["material_revision"],
                        "Executed capture differs from queued source value/generation")
            captured[tx] = source
            native_previous = receipt
        require(len(compact) == compact_count and len(known_claims) == native_count,
                "Successful batch did not create the declared real representation population")
        basis = {"native": list(initial["native"]), "full": dict(initial["full"]), "complete": list(initial["complete"])}
        partition(case["after_enqueue"], basis, captured, compact, full_resources)
        if kind == "stale-capture":
            edited = roster_inventory(case["before_batch"]["inventory"]); edit = case["external_edit"]
            key = (digest_value(edit["source_id"]), integer(edit["cell"], "edited source cell", 0, 16383))
            require(edit["receipt"].get("ok") is True and edit["installed"].get("accepted") is True and
                    key in basis["full"] and basis["full"][key][:5] == (43, 0, 0, 200, 1),
                    "Stale-source control lacks an actual single ambient structural erase")
            del basis["full"][key]; basis["complete"][43] -= 1
            require(edited["full"] == basis["full"] and edited["native"] == basis["native"] and
                    not edited["compact"] and not edited["held"] and edited["complete"] == basis["complete"],
                    "Source-staleness control changed unrelated matter")
        else:
            require("external_edit" not in case, "Unregistered material edit inside batch")
        partition(case["before_batch"], basis, captured, compact, full_resources)
        tick = case["before_batch"]["native_tick"]; step = case["before_batch"]["physics_step"]
        require(case["after_enqueue"]["native_tick"] == tick and case["after_enqueue"]["physics_step"] == step,
                "Value capture or deliberate source edit consumed simulation time")
        pumps = case["pumps"]
        require(isinstance(pumps, list) and 1 <= len(pumps) <= 96, "Missing bounded actual Main pump observations")
        previous_count, previous_claims, worst, overruns, total_operations = 0, {}, 0, 0, 0
        pump_times, native_stage_times = [], []
        witnessed_pending = 0
        for row in pumps:
            current, claims = partition(row, basis, captured, compact, full_resources)
            queue, pump = row["queue"], row["pump"]; count = integer(queue["completed_count"], "completed requests", 0, len(requests))
            require(row["native_tick"] == tick and row["physics_step"] == step and
                    previous_count <= count and row["results"] == outcomes[:count],
                    "A pump advanced semantic time or discarded/replaced earlier individual outcomes")
            require(queue["atomic"] is False and queue["stalled"] is False and
                    queue["main_budget_usec"] == 8000 and queue["individual_stage_budget_guaranteed"] is False and
                    pump["atomic"] is False and pump["individual_stage_budget_guaranteed"] is False,
                    "Sequential partial outcomes were mislabelled atomic or guaranteed within the Main budget")
            current_request = queue["current"]
            if current_request:
                expected_request = requests[count]
                require(all(current_request[key] == expected_request[key] for key in expected_request),
                        "Current queued capture changed at a pump boundary")
                witnessed_pending += 1
            require(queue["queued"] == len(requests)-count-int(bool(current_request)) and
                    queue["active"] == (count < len(requests)), "Actual queued/current/completed counts disagree")
            require(all(claims.get(serial) == value for serial, value in previous_claims.items()) and
                    all(serial in known_claims and known_claims[serial] == value for serial, value in claims.items()),
                    "A later queued operation revoked, moved, invented or replaced an earlier native claim")
            if "debris" in row["m5_status"]:
                status = row["m5_status"]
                if "motion" in status:
                    require(owner_identity(status) == native_identity, "Batch replaced actual native owner/lane identity")
                else:
                    # claim_values has proved the unadmitted empty boundary;
                    # no lane-generation readback exists yet, but its actual
                    # World and native owner must already match later credit.
                    require(tuple(digest_value(status[key]) for key in
                                  ("world_identity", "world_incarnation", "owner_generation", "native_instance_id")) ==
                            native_identity[:4], "Unadmitted lane changed actual World/native owner")
            previous_claims = claims; previous_count = count
            duration = integer(row["external_pump_usec"], "external pump duration", 0, (1 << 63)-1)
            internal = integer(pump["pump_usec"], "queue pump duration", 0, (1 << 63)-1)
            operations = integer(pump["operations"], "bounded queue operations", 1, 8)
            require(internal <= duration+2 and row["requested_budget_usec"] in (1, 8000),
                    "Actual pump timing or requested budget is inconsistent")
            observed_worst = integer(pump["worst_indivisible_stage_usec"], "worst measured stage", 0, (1 << 63)-1)
            observed_overruns = integer(pump["indivisible_budget_overruns"], "stage budget overruns", 0, 768)
            total_operations += operations
            require(observed_worst >= worst and observed_overruns >= overruns and
                    observed_overruns <= total_operations and
                    observed_worst <= max(pump_times+[duration])+2 and
                    ((observed_worst > 8000) == (observed_overruns > 0)),
                    "Worst stage/overrun accounting exceeds independently measured containing pumps")
            worst, overruns = observed_worst, observed_overruns
            stages = row["native_stages"]
            measured_native = sum(integer(r["duration_usec"], "native bridge stage", 0, (1 << 63)-1) for r in stages)
            require(measured_native <= duration+2 and all(type(r["accepted"]) is bool for r in stages),
                    "Nested native admission timings exceed whole Main pump")
            pump_times.append(duration); native_stage_times.append(measured_native)
        final_queue = case["queue_final"]
        require(previous_count == len(requests) and final_queue == after["queue"] and
                final_queue["active"] is False and final_queue["current"] == {} and final_queue["queued"] == 0 and
                final_queue["stalled"] is False and final_queue["worst_indivisible_stage_usec"] == worst and
                final_queue["indivisible_budget_overruns"] == overruns,
                "Batch did not finish every attributable outcome")
        if kind == "capacity-after-success":
            require(witnessed_pending > 0 and any(r["results"][:1] == outcomes[:1] for r in pumps),
                    "Capacity specimen never exposed retained earlier successful material custody")
        final_batch, final_claims = partition(after, basis, captured, compact, full_resources)
        partition(case["after_refusals"], basis, captured, compact, full_resources)
        require(final_claims == known_claims and len(final_batch["compact"]) == compact_count and
                final_batch["native"][43] == native_count and
                case["idle_pump"] == final_queue, "Final refusal/idle pump changed admitted representation custody")

        intervals = case["intervals"]
        require(len(intervals) == 12, "Missing actual continuation after mixed successful/refused batch")
        previous_live, retired, owner_times = dict(final_claims), set(), []
        expected_compact = {tx: payload for tx, (_, payload) in final_batch["compact"].items()}
        for offset, row in enumerate(intervals, 1):
            require(row["native_tick"] == tick+offset and row["physics_step"] == step+4*offset and row["segments"] == 4,
                    "Batch continuation skipped, repeated or independently stepped a semantic frontier")
            current = roster_inventory(row["inventory"])
            require(current["complete"] == final_batch["complete"] and current["full"] == final_batch["full"] and
                    current["native"] == final_batch["native"] and not current["held"] and
                    {tx: payload for tx, (_, payload) in current["compact"].items()} == expected_compact,
                    "Later simulation lost an earlier successful or explicitly refused source partition")
            physical_cohort(row, current, captured, compact, full_resources, row["native_tick"], row["physics_step"], True)
            observed = direct_motion(row)
            require(all(serial in known_claims and value[2] == known_claims[serial][2] and serial not in retired
                        for serial, value in observed.items()), "Unknown, changed or resurrected post-batch native claim")
            retired.update(set(previous_live)-set(observed)); previous_live = observed
            state = row["m5_status"]
            require(not state.get("pending", False) and digest_value(state.get("tick", row["native_tick"])) == row["native_tick"],
                    "Continuing World retained a pending transaction or stale native frontier")
            if "debris" in state:
                require(owner_identity(state) == native_identity and
                        digest_value(state["debris"]["admitted"]) == native_count and
                        digest_value(state["debris"]["deposited"]) == len(retired),
                        "Post-batch owner or exact native lifetime accounting changed")
            owner_times.append(integer(row["owner_usec"], "whole owner interval", 0, (1 << 63)-1))
        final = roster_inventory(case["final"])
        last = intervals[-1]
        require(final == roster_inventory(last["inventory"]) and case["final_status"] == last["m5_status"] and
                case["final_actual"] == last["actual_physical"], "Unobserved final material or physical mutation")
        require(case["helper_resources_retired"] is True, "Derived compact resources retained after actual owner shutdown")
        retired_resources = set()
        if compact_count:
            disposal = case["whole_owner_retirement"]["m5_micro_resource_retirement"]
            receipts = disposal["resources"]
            require(disposal.get("all_bodies_freed") is True and len(receipts) == compact_count,
                    "Missing actual compact whole-owner retirement receipts")
            for receipt in receipts:
                resource = digest_value(receipt["resource_id"])
                require(resource in actual and resource not in retired_resources and receipt["body_freed"] is True and
                        receipt["natural_material_retirement"] is False and receipt["scope"] == "explicit_whole_owner_disposal" and
                        digest_value(receipt["completed_tick"]) == tick+12,
                        "Resource was not actually freed or was relabelled natural material retirement")
                retired_resources.add(resource)
        summaries.append({"case_id": case["case_id"], "value_requests": len(requests),
                          "individually_accepted": sum(expected_results), "individually_refused": len(requests)-sum(expected_results),
                          "ordinary_allocated_full_resources": 16, "authoritative_compacts": compact_count,
                          "admitted_native_cells": native_count, "complete_material_custody": "PASS",
                          "successful_outcomes_retained_across_later_refusal": "PASS" if kind == "capacity-after-success" else "NOT_APPLICABLE",
                          "stale_capture_preparation_refusal": "PASS" if kind == "stale-capture" else "NOT_APPLICABLE",
                          "prepared_or_committed_pump_boundaries": witnessed_pending,
                          "native_ticks_during_admission": 0, "mechanical_steps_during_admission": 0,
                          "subsequent_shared_intervals": 12, "actual_compact_resources_freed_at_close": len(retired_resources),
                          "enqueue_usec": integer(case["enqueue_usec"], "value enqueue duration", 0, (1 << 63)-1),
                          "pump": timing(pump_times, "complete Main queue pump; excludes detached evidence inspection"),
                          "nested_native_admission": timing(native_stage_times, "nested inside queue pump; do not add to containing pump"),
                          "worst_indivisible_stage_usec": worst, "indivisible_stage_overruns_8000_usec": overruns,
                          "continuing_owner": timing(owner_times, "complete shared native/mechanical owner interval"),
                          "main_budget_usec": 8000, "individual_stage_budget_guaranteed": False, "atomic": False})
    return {"schema": "cybersand.m5.renaissance-transition-queue-reduction.v1", "ok": True, "cases": summaries,
            "material_owner": "Existing single Registry/Coordinator; queue owns zero material",
            "atomic_multi_holder_transaction": "NOT_CLAIMED",
            "source_runtime_custody": "REQUIRES_MATCHING_BUILD_AND_LAUNCH_RECEIPTS",
            "allocation_process_rss_rendering": "NOT_INSTRUMENTED",
            "common_405_matched_cases": "NOT_RUN", "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    reduce_report(report)
    def case(value, kind):
        return next(row for row in value["records"] if row["kind"] == kind)
    def native_pump(value):
        return next(row for row in case(value, "four-distinct")["pumps"] if row["live_native_readback"])
    def held_pump(value):
        return next(row for row in case(value, "capacity-after-success")["pumps"] if row["inventory"]["held_atoms"])
    def unadmitted_pump(value):
        # The 8ms pump can end at different safe stages on each platform. The
        # 1us capacity specimen also captures this same actual first-credit
        # boundary, so select the witness from the complete executed record.
        return next(row for record in value["records"] for row in record["pumps"]
                    if "debris" in row["m5_status"] and row["m5_status"].get("phase") == "WorldCommitted"
                    and digest_value(row["m5_status"]["motion_active"]) == 0
                    and digest_value(row["m5_status"]["motion_admitted"]) == 0)
    controls = {
        "lost_full_material": lambda d: case(d, "four-distinct")["after_batch"]["inventory"]["coherent_atoms"].pop(),
        "lost_compact_material": lambda d: case(d, "four-distinct")["after_batch"]["inventory"]["micro_slots"][0]["inventory"].pop(),
        "duplicated_actual_compact_resource": lambda d: case(d, "four-distinct")["after_batch"]["actual_physical"][1].update(
            resource_id=case(d, "four-distinct")["after_batch"]["actual_physical"][0]["resource_id"]),
        "stale_compact_generation": lambda d: case(d, "four-distinct")["intervals"][0]["inventory"]["micro_slots"][0]["observation"].update(destination_generation="99999"),
        "changed_native_credit_payload": lambda d: case(d, "four-distinct")["results"][1]["receipt"]["native_credit"][0].update(material=7),
        "changed_actual_native_payload": lambda d: native_pump(d)["live_native_readback"][0]["actual"].update(temperature=201),
        "unavailable_active_motion": lambda d: native_pump(d)["m5_status"].pop("motion"),
        "unadmitted_lane_has_claims": lambda d: unadmitted_pump(d)["m5_status"]["debris"].update(active="1"),
        "unadmitted_lane_wrong_owner": lambda d: unadmitted_pump(d)["m5_status"].update(owner_generation="99999"),
        "missing_individual_result": lambda d: case(d, "four-distinct")["results"].pop(),
        "capacity_refusal_relabelled_success": lambda d: case(d, "capacity-after-success")["results"][1].update(accepted=True),
        "stale_capture_relabelled_success": lambda d: case(d, "stale-capture")["results"][0].update(accepted=True),
        "changed_canonical_order": lambda d: case(d, "four-distinct")["enqueue"]["requests"].reverse(),
        "duplicate_queued_parent": lambda d: case(d, "four-distinct")["enqueue"]["requests"][1].update(
            id=case(d, "four-distinct")["enqueue"]["requests"][0]["id"]),
        "duplicated_held_atom": lambda d: held_pump(d)["inventory"]["held_atoms"].append(
            copy.deepcopy(held_pump(d)["inventory"]["held_atoms"][0])),
        "admission_consumed_native_time": lambda d: case(d, "four-distinct")["pumps"][0].update(native_tick=99999),
        "duplicated_mechanical_frontier": lambda d: case(d, "four-distinct")["intervals"][1].update(
            physics_step=case(d, "four-distinct")["intervals"][0]["physics_step"]),
        "negative_pump_timing": lambda d: case(d, "four-distinct")["pumps"][0].update(external_pump_usec=-1),
        "invented_worst_stage": lambda d: case(d, "four-distinct")["pumps"][0]["pump"].update(worst_indivisible_stage_usec=1 << 60),
        "lost_prior_native_claim": lambda d: native_pump(d)["m5_status"]["motion"].pop(),
        "replaced_full_resource": lambda d: case(d, "four-distinct")["intervals"][0]["full_resources"].__setitem__(0, "999999"),
        "missing_actual_retirement": lambda d: case(d, "four-distinct")["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
        "atomic_outcome_claim": lambda d: case(d, "four-distinct")["queue_final"].update(atomic=True),
    }
    # The corrected bridge publishes even the empty first-credit cohort.
    # Historical raw reports may retain the strict unavailable-zero boundary.
    if "motion" in unadmitted_pump(report)["m5_status"]:
        controls["unavailable_reconciled_empty_motion"] = lambda d: unadmitted_pump(d)["m5_status"].pop("motion")
    rejected = []
    for name, mutate in controls.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (AssertionError, ValueError, KeyError, TypeError, IndexError):
            rejected.append(name)
        else:
            raise ValueError("Adverse queue evidence accepted: "+name)
    return rejected


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args()
    records = [json.loads(line.split(MARKER, 1)[1]) for line in
               args.log.read_text(encoding="utf-8", errors="strict").splitlines() if MARKER in line]
    require(len(records) == 1, "Exactly one actual queue terminal record required")
    result = reduce_report(records[0])
    if args.adverse:
        result["adverse_controls"] = adverse(records[0])
    text = json.dumps(result, indent=2, sort_keys=True)+"\n"
    if args.output:
        args.output.write_text(text, encoding="utf-8")
    else:
        print(text, end="")


if __name__ == "__main__":
    main()
