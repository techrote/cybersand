#!/usr/bin/env python3
"""Independent oracle for opt-in policy over actual scene/owner operations.

Copied-frontier controls below concern detached bookkeeping only. Material and
physical qualification comes from the actual scene captures, resource readback,
native credit and acknowledged retirement, never a policy decision Boolean.
"""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from canonical import digest_value, integer, require
from reduce_engine import close, grid_integer, quantiles, reduce_source_partition, reduce_transfer, vector
from reduce_lifecycle import counts
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_reuse import selected_transfer
from reduce_micro_retirement import reduce_retirement
from reduce_destruction_tools import (PAYLOAD, as_array, claim_cohort, disposal,
    observed_snapshot, one_cut, owner_identity, paused, preserve,
    promotion_authority, snapshot_payload, world_key, motion)

MARKER = "M5_RENAISSANCE_POLICY_RESULT "
CASE = "M5-R13-scene-representation-policy-001"
MANUAL = ["stationary-manual-cut", "moving-manual-cut", "stationary-manual-compact",
          "first-automatic-native-cut", "continuing-automatic-native-cut",
          "manual-reuse-cut", "manual-reused-compact"]
ROUTES = ["moving-compact-candidate", "first-automatic-native", "continuing-automatic-native"]


def policy_status(value):
    require(value["minimum_residence_intervals"] == 60 and value["minimum_rest_intervals"] == 30 and
            value["reevaluation_intervals"] == 12 and value["refusal_cooldown_intervals"] == 60,
            "Declared experimental policy envelope changed")
    require(value.get("owns_material") is False and value.get("admission_granted") is False,
            "Detached policy invents material or admission authority")
    integer(value["evaluations"], "policy evaluations", 0, 100000)
    integer(value["attempts"], "policy attempts", 0, 100000)
    return {int(key): state for key, state in value["slots"].items()}


def layout(value):
    viewport = vector(value["viewport"], 2, "actual logical viewport")
    position = vector(value["scroll_position"], 2, "actual scroll position")
    size = vector(value["scroll_size"], 2, "actual scroll size")
    content = vector(value["content_size"], 2, "actual detail content")
    require(viewport == [1920, 1080] and value.get("clip_contents") is True and
            value["horizontal_mode"] == 0 and value["vertical_mode"] == 1,
            "Actual requested logical layout lacks clipped vertical scrolling")
    require(all(position[i] >= 0 and size[i] > 0 and position[i]+size[i] <= viewport[i]
                for i in range(2)) and 0 < content[0] <= size[0], "Detail control is outside actual logical viewport")
    require(value["maximum"] >= value["page"] > 0 and value["value"] >= 0 and
            value["value"] <= value["maximum"]-value["page"], "Invalid actual scroll range")
    if content[1] > size[1]:
        require(value.get("vertical_bar_visible") is True and value["maximum"] > value["page"],
                "Overflow content has no reachable scroll range")
    return {"logical_viewport": viewport, "scroll_position": position, "scroll_size": size,
            "content_size": content, "scope": "Actual headless Control geometry; rendered pixels and OS gestures not observed"}


def detached_controls(rows):
    names = ["repeat", "skipped_tick", "wake", "replacement", "world_replacement", "stale_attempt"]
    require([row["case"] for row in rows] == names, "Missing detached policy boundary control")
    for row in rows:
        before, after, frontier = row["before"], row["after"], row["frontier"]
        old, new = policy_status(before), policy_status(after)
        active = [s for s in frontier["slots"] if s["active"]]
        require(active and "detached policy only" in row["scope"], "Copied controls misrepresent owner execution")
        selected = active[0]; slot = selected["slot"]; tick = digest_value(frontier["completed_tick"])
        if row["case"] in ("repeat", "stale_attempt"):
            require(before == after, "Repeated/stale detached input changes established policy history")
            if row["case"] == "repeat":
                require(row["response"].get("accepted") is True and row["response"]["candidate"] == {},
                        "Repeated paused input produced a candidate")
            else:
                require(digest_value(row["candidate"]["owner_generation"]) != digest_value(before["owner_generation"]),
                        "Stale owner-attempt control is not stale")
            continue
        require(row["response"].get("accepted") is True and row["response"]["candidate"] == {},
                "Metadata reset admits an unaged candidate")
        if row["case"] == "skipped_tick":
            require(tick == before["completed_tick"]+2 and
                    all(state["rest_since"] in (-1, tick) for state in new.values()),
                    "Skipped observations retain unobserved continuous rest")
        elif row["case"] == "wake":
            require(selected["observation"]["sleeping"] is False and new[slot]["rest_since"] == -1,
                    "Actual wake-shaped detached observation retains rest history")
        elif row["case"] == "replacement":
            require(new[slot]["first_tick"] == tick and new[slot]["rest_since"] in (-1, tick) and
                    digest_value(new[slot]["generation"]) != digest_value(old[slot]["generation"]) and
                    digest_value(new[slot]["resource"]) != digest_value(old[slot]["resource"]),
                    "New slot incarnation inherited old residence/rest")
        else:
            require(digest_value(after["world_identity"]) != digest_value(before["world_identity"]) and
                    digest_value(after["world_incarnation"]) != digest_value(before["world_incarnation"]) and
                    all(state["first_tick"] == tick and state["rest_since"] in (-1, tick) for state in new.values()) and
                    after["attempts"] == 0, "New World inherited detached history")
    return len(rows)


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and len(report["records"]) == 1,
            "Actual scene representation policy failed")
    row = report["records"][0]
    require(row["case_id"] == CASE and [e["label"] for e in row["manual_events"]] == MANUAL and
            [r["label"] for r in row["routes"]] == ROUTES, "Registered policy sequence changed")
    events, routes = row["manual_events"], row["routes"]
    active = {}; initial, bodies, full_resources = observed_snapshot(row["initial"], active, 16)
    key = world_key(row["initial"]); space = key[0]
    require(min(key) > 0 and initial["complete"][43] == 816 and initial["complete"][1] == 2048 and
            sum(initial["complete"]) == 2864 and initial["native"][43] == 0,
            "Actual initial ordinary roster/terrain changed")
    expected_points = {(20+28*i+x, 40+(i%4)*28+y) for i in range(16) for y in range(5)
                       for x in range(11) if x != 5 or y == 2}
    points = set()
    for body in bodies.values():
        require(body["rotation"] == 0 and body["structural"] == 51, "Initial full geometry changed")
        x, y = (grid_integer(body[k], k) for k in ("position_x", "position_y"))
        for index, payload in snapshot_payload(body).items():
            point = (x+index % body["width"], y+index // body["width"])
            require(point not in points and payload[:5] == (43, 0, 0, 200, 1), "Initial source payload changed")
            points.add(point)
    require(points == expected_points, "Initial exact authored source footprint differs")
    full, native, complete = dict(initial["full"]), list(initial["native"]), list(initial["complete"])
    resources = set(full_resources.values()); generations = set(); admitted = {}; native_claims = {}
    cut_sources = set(); transfers = []; native_identity = None

    def snapshot(value):
        nonlocal native_identity
        inv, bs, physical = observed_snapshot(value, active, 16)
        require(world_key(value) == key and physical == full_resources and inv["full"] == full and
                inv["native"] == native and inv["complete"] == complete,
                "Unobserved material partition, World or full resource change")
        if "debris" in value["m5"]:
            identity = owner_identity(value["m5"])
            if native_identity is None: native_identity = identity
            require(identity == native_identity, "Policy changed the native owner/lane identity")
        return inv, bs

    def cut(event):
        require(event["kind"] == "cut", "Expected actual cut handler")
        before, before_bodies = snapshot(event["before"])
        after, after_bodies, physical = observed_snapshot(event["after"], active, 16)
        parent = digest_value(event["source"])
        removed, payload = one_cut(event["before"], event["after"], before, after, parent)
        require(parent not in cut_sources and physical == full_resources, "Cut reuses an unregistered source/resource")
        cut_sources.add(parent); require(full.pop(removed) == payload, "Cut exact payload ledger disagrees")
        complete[43] -= 1
        for field in ("geometry_revision", "material_revision", "topology_revision"):
            require(digest_value(after_bodies[parent][field]) > digest_value(before_bodies[parent][field]),
                    "Actual source cut revision did not advance")
        snapshot(event["after"])

    def transfer(event, destination, expected_slot=None):
        before, _ = snapshot(event["before"])
        receipt = event["receipt"]; tx = digest_value(receipt["transaction"])
        require(receipt.get("accepted") is True and tx not in admitted and
                receipt["ordinary_full_body_limit"] == 16 and digest_value(receipt["world_identity"]) == key[3],
                "Repeated or unacknowledged actual transfer")
        if destination == "compact":
            selected = selected_transfer(receipt); observed = selected["microfragment"]["observation"]
            resource = digest_value(observed["resource_id"]); generation = digest_value(observed["destination_generation"])
            actual = [p for p in event["after"]["actual_physical"] if digest_value(p["resource_id"]) == resource]
            require(len(actual) == 1 and resource not in resources and generation not in generations and
                    selected["micro_slot"] == expected_slot, "Compact resource/generation/slot is not fresh")
            source, result = reduce_micro_transfer(selected, actual[0], "coherent_micro")
            item = {"source": source, "resource": resource, "generation": generation,
                    "slot": expected_slot, "observation": copy.deepcopy(observed)}
            active[tx] = item; admitted[tx] = item; resources.add(resource); generations.add(generation)
            earlier_status, later_status = event["before"]["m5"], event["after"]["m5"]
            require(("debris" in earlier_status) == ("debris" in later_status),
                    "Compact admission creates or removes the observed native lane")
            require(claim_cohort(earlier_status) == claim_cohort(later_status),
                    "Compact admission changes an earlier native claim")
            if "debris" in later_status:
                require(owner_identity(earlier_status) == owner_identity(later_status) and
                        not preserve(earlier_status, later_status),
                        "Compact admission changes the native owner/lane or admits claims")
            else:
                # The first compact-only transitions precede any native release.
                # Their actual status has no published motion observation. Bind
                # that empty domain without inventing a synthetic zero lane.
                require(not native_claims and all(
                    not status.get("motion", []) and
                    digest_value(status.get("motion_active", 0)) == 0 and
                    status.get("motion_held", False) is False
                    for status in (earlier_status, later_status)),
                    "Unobserved native motion before the first native admission")
        else:
            source = reduce_source_partition(receipt); result = reduce_transfer(receipt)
            added = preserve(event["before"]["m5"], receipt); cohort = claim_cohort(receipt)
            credits = {(grid_integer(c["x"], "native credit x"), grid_integer(c["y"], "native credit y"), c["material"])
                       for c in receipt["native_credit"]}
            require(len(added) == len(credits) == 25 and not added.intersection(native_claims) and
                    {(cohort[s][0][0], cohort[s][0][1], cohort[s][2]) for s in added} == credits and
                    claim_cohort(event["after"]["m5"]) == cohort, "Native claims differ from exact actual credit")
            native_claims.update({s: cohort[s][2] for s in added}); native[43] += 25
            admitted[tx] = {"source": source, "destination": "native"}
        require(source["count"] == 25 and source["resource"] == full_resources[digest_value(source["capture"]["source_id"])] and
                source["space"] == space, "Transfer does not originate in the actual ordinary full roster")
        for atom in source["capture"]["atoms"]:
            coordinate = (digest_value(source["capture"]["source_id"]), atom["source_index"])
            require(full.pop(coordinate, None) == tuple(atom[k] for k in PAYLOAD), "Actual source debit lacks exact material")
        paused(event["before"], event["after"]); snapshot(event["after"])
        for prior, (slot, _) in before["compact"].items():
            require(slot["observation"] == next(s for s in event["after"]["inventory"]["micro_slots"]
                    if s["active"] and digest_value(s["observation"]["transaction"]) == prior)["observation"],
                    "Paused transition changes an earlier compact observation")
        pumps = event.get("pumps", event.get("stages", []))
        require(event["queued"].get("accepted") is True and 0 < len(pumps) <= 32,
                "Policy candidate did not execute through bounded owner queue")
        transfers.append(result)
        return tx, source

    def route(event, destination, slot=None):
        inspection = event["inspection"]; decision = event["queued"]["policy"]
        require(decision.get("accepted") is True and decision["destination"] == destination and
                decision.get("admission_granted") is False and decision.get("owns_material") is False,
                "Policy decision is not a detached candidate")
        for field in ("source_generation", "material_revision", "component_digest", "captured_tick"):
            require(digest_value(decision[field]) == digest_value(inspection["capture"][field]), "Policy candidate capture fence differs")
        require(decision["native_refusals"] == inspection["native_refusals"] and
                decision["compact_refusals"] == inspection["compact_refusals"], "Policy refusal explanations differ")
        if destination == "native":
            require(inspection["native_refusals"] == [], "Policy ignores an explicit native refusal")
        else:
            require(inspection["native_refusals"] and inspection["compact_refusals"] == [],
                    "Compact fallback does not preserve native ineligibility")
        tx, source = transfer(event, destination, slot)
        require(inspection["capture"] == event["receipt"]["capture"], "Actual owner executed a different policy component capture")
        return tx, source

    cut(events[0]); cut(events[1]); first_tx, _ = transfer(events[2], "compact", 0)
    launch = row["launch"]; snapshot(launch["before"]); snapshot(launch["after"])
    require(launch["after"]["tick"] == launch["before"]["tick"]+1 and
            launch["after"]["physics_step"] == launch["before"]["physics_step"]+4,
            "One-shot actual launch did not consume one shared native interval")
    parent = digest_value(launch["source"])
    before_body = next(b for b in launch["before"]["full_snapshot"]["shards"] if digest_value(b["id"]) == parent)
    close(launch["impulse"][0], 15*before_body["mass"], "one-shot inherited translation impulse")
    require(launch["impulse"][1] == launch["torque"] == 0, "Unregistered parent launch input")
    second_tx, moving = route(routes[0], "compact", 1)
    require(any(abs(v-round(v)) > 1e-6 for v in moving["capture"]["parent_pose"][:2]) and
            moving["capture"]["parent_pose"][3] > 0, "Compact fallback lacks actual off-grid parent translation")
    deferred = row["deferred"]; snapshot(deferred["before"]); snapshot(deferred["after"])
    paused(deferred["before"], deferred["after"])
    require(deferred["receipt"].get("accepted") is False and
            deferred["receipt"]["policy"]["destination"] == "deferred" and
            deferred["receipt"]["policy"]["reason"] == "fresh_component_inspection_required" and
            promotion_authority(deferred["before"]) == promotion_authority(deferred["after"]),
            "Uncaptured connected source did not retain exact deferred custody")
    cut(events[3]); route(routes[1], "native")
    enabled = row["enabled_state"]
    require(policy_status(enabled) == {} and enabled["completed_tick"] == -1 and enabled["attempts"] == 0,
            "Enabling policy while paused grants residence/rest history")
    require([p["label"] for p in row["paused_probes"]] ==
            ["initial-paused-frontier", "naturally-resting-paused-frontier"], "Missing actual paused/resting observation controls")
    initial_policy = row["paused_probes"][0]["state_before_repeats"]
    first_seen = {int(k): (digest_value(s["generation"]), s["first_tick"]) for k, s in initial_policy["slots"].items()}
    rest_since = {int(k): s["rest_since"] for k, s in initial_policy["slots"].items()}
    require(initial_policy["completed_tick"] == routes[1]["after"]["tick"] and
            all(t == initial_policy["completed_tick"] for _, t in first_seen.values()), "Policy pre-aged admitted resources")
    samples = row["samples"]; require(20 <= len(samples) <= 432, "Missing bounded loaded policy progression")
    first_phase = len(samples)-12; previous_tick = routes[1]["after"]["tick"]
    previous_step = routes[1]["after"]["physics_step"]; seen_attempts = {}; last_attempt = -1000
    last_per_generation = {}; retired_claims = set(); previous_claims = claim_cohort(routes[1]["after"]["m5"])
    retirement_results = []; successful = False; retained_refusals = 0; contacts = 0; maximum_active = 0
    retirement_rows = {r["tick"]: r for r in row["retirements"]}
    require(len(retirement_rows) == len(row["retirements"]) == 1, "Expected one acknowledged automatic retirement")
    reused_tx = None
    for index, sample in enumerate(samples):
        if index == 8:
            cut(events[4]); route(routes[2], "native")
            previous_claims = claim_cohort(routes[2]["after"]["m5"])
        if index == first_phase:
            snapshot(row["before_reuse"])
            require(successful and retained_refusals > 0 and set(active) == {second_tx}, "Reusable capacity released without retained conservative counterexample")
            cut(events[5]); reused_tx, _ = transfer(events[6], "compact", 0)
            require(active[reused_tx]["generation"] > admitted[first_tx]["generation"], "Reused slot kept old generation")
            snapshot(row["reused"])
        tick, step = sample["tick"], sample["physics_step"]
        require(tick == previous_tick+1 and step == previous_step+4 and digest_value(sample["world_identity"]) == key[3] and
                counts(as_array(sample["complete_material_counts"])) == complete, "Policy duplicates/skips actual time or material census")
        previous_tick, previous_step = tick, step
        frontier = sample["frontier"]; state = sample["policy"]; states = policy_status(state)
        require(frontier.get("ok") is True and frontier["schema"] == "cybersand.m5.compact-frontier.v1" and
                frontier.get("owns_material") is False and frontier.get("admission_granted") is False and
                digest_value(frontier["world_identity"]) == key[3] and digest_value(frontier["completed_tick"]) == tick and
                digest_value(frontier["physics_step"]) == step and state["completed_tick"] == tick,
                "Cold compact policy readback is not the actual completed cohort")
        for field in ("world_identity", "world_incarnation", "owner_generation"):
            require(digest_value(state[field]) == digest_value(frontier[field]) == digest_value(initial_policy[field]),
                    "Policy history changed World/owner identity")
        actual = {digest_value(p["resource_id"]): p for p in sample["actual_physical"]}
        slots = [s for s in sample["compact"] if s["active"]]
        require(len(actual) == len(slots) == len(active) and set(states) == {v["slot"] for v in active.values()},
                "Policy lacks complete same-space compact resources")
        frontier_slots = {s["slot"]: s for s in frontier["slots"]}
        require(set(frontier_slots) == set(range(4)), "Cold policy roster is incomplete")
        for slot in slots:
            obs = slot["observation"]; tx = digest_value(obs["transaction"])
            require(tx in active and slot["slot"] == active[tx]["slot"] and slot["world_credited_atoms"] == 0,
                    "Policy sample loses compact custody")
            item = active[tx]; s = states[slot["slot"]]; f = frontier_slots[slot["slot"]]
            require(f["active"] is True and f["observation"] == obs and f["eligible_payload"] is True and f["atom_count"] == 25 and
                    digest_value(slot["completed_native_tick"]) == digest_value(f["completed_native_tick"]) == tick and
                    digest_value(obs["physics_step"]) == step and digest_value(obs["completed_tick"]) == tick-1,
                    "Policy cold/actual material frontiers disagree")
            for field in ("resource_id", "destination_generation", "owner_generation", "transaction", "reservation_generation", "component_digest", "geometry_revision"):
                require(digest_value(obs[field]) == digest_value(item["observation"][field]), "Policy changed actual compact incarnation")
            physical = actual[item["resource"]]; pose = vector(obs["pose"], 6, "actual completed policy pose")
            raw_physical(physical, item["source"]["capture"], item["resource"], space, pose)
            require(physical["sleeping"] is obs["sleeping"], "Policy resting Boolean disagrees with actual backend")
            contacts += len(physical["contacts"])
            number = slot["slot"]; generation = item["generation"]
            if number not in first_seen or first_seen[number][0] != generation:
                first_seen[number] = (generation, tick); rest_since[number] = -1
            resting = bool(obs["sleeping"]) and all(v == 0 for v in pose[3:])
            if not resting: rest_since[number] = -1
            elif rest_since[number] < 0: rest_since[number] = tick
            require(s["first_tick"] == first_seen[number][1] and s["rest_since"] == rest_since[number] and
                    digest_value(s["generation"]) == generation and digest_value(s["resource"]) == item["resource"] and
                    digest_value(s["transaction"]) == tx and s["observation"] == obs,
                    "Policy age/rest history differs from independent completed physical observations")
        native_status = copy.deepcopy(sample["native_status"])
        require(owner_identity(native_status) == native_identity and native_status["pending"] is sample["pending"] and
                digest_value(native_status["tick"]) == tick == digest_value(native_status["motion_frontier"]),
                "Actual native owner/lane or pending boundary changed")
        if sample["pending"]:
            require(tick in retirement_rows and retirement_rows[tick]["prepared"]["retirement"]["phase"] == "Prepared" and
                    retirement_rows[tick]["prepared"]["retirement"]["world_credited_atoms"] == 0,
                    "Only zero-credit actual prepared retirement may hold this completed native observation")
            native_status["pending"] = False
        cohort = motion(native_status)
        require(len(sample["native_readback"]) == len(cohort), "Direct native claim readback population differs")
        current = {}
        for witness in sample["native_readback"]:
            claim = witness["claim"]; serial = digest_value(claim["serial"]); material = claim["material"]
            require(serial in native_claims and serial not in current and serial not in retired_claims and
                    serial in cohort and tuple(claim["position"]) == cohort[serial][0] == (witness["x"],witness["y"]) and
                    tuple(claim["velocity_q"]) == cohort[serial][1] and material == cohort[serial][2] and
                    native_claims[serial] == material == witness["stored_material"] == witness["actual"]["material"] == 43 and
                    witness["actual"].get("ok") is True and witness["actual"].get("owner") == "World" and
                    witness["actual"]["state_a"] == witness["actual"]["state_b"] == 0 and
                    witness["actual"]["temperature"] == 200 and witness["mask"] == 0,
                    "Policy progression loses, changes or resurrects actual native claim material")
            current[serial] = claim
        retired_claims.update(set(previous_claims)-set(current)); previous_claims = current
        require(digest_value(native_status["debris"]["admitted"]) == len(native_claims) and
                digest_value(native_status["debris"]["deposited"]) == len(retired_claims),
                "Actual native admission/deposition counters do not close across policy progression")
        maximum_active = max(maximum_active, len(current))
        for event in sample["events"]:
            value = event["receipt"]; candidate = value["candidate"]; receipt = value["receipt"]
            identity = (candidate["completed_tick"], candidate["slot"], digest_value(candidate["destination_generation"]))
            if identity in seen_attempts:
                require(seen_attempts[identity] == value, "Published policy attempt changed retrospectively")
                continue
            seen_attempts[identity] = copy.deepcopy(value)
            require(candidate.get("admission_granted") is False and identity[0] == tick == event["native_tick"] and
                    tick-last_attempt >= 12 and identity[1] in states,
                    "Policy attempted unobserved, repeated or prematurely reevaluated retirement")
            s = states[identity[1]]; genkey = identity[1:]
            require(candidate["residence_intervals"] == tick-s["first_tick"] >= 60 and
                    candidate["rest_intervals"] == tick-s["rest_since"] >= 30 and s["rest_since"] >= 0 and
                    tick-last_per_generation.get(genkey, -1000) >= 60,
                    "Candidate bypasses minimum residence/rest or generation refusal cooldown")
            for field in ("world_identity", "world_incarnation", "owner_generation"):
                require(digest_value(candidate[field]) == digest_value(frontier[field]), "Candidate owner identity differs")
            require(digest_value(candidate["resource_id"]) == digest_value(s["resource"]) and
                    digest_value(candidate["transaction"]) == digest_value(s["transaction"]) and
                    digest_value(candidate["destination_generation"]) == digest_value(s["generation"]) and
                    s["next_attempt"] == tick+60, "Candidate fails current actual resource/cooldown binding")
            last_attempt = tick; last_per_generation[genkey] = tick
            if receipt.get("accepted") is not True:
                require(identity[1] == 1 and receipt.get("pending", False) is False,
                        "Conservative actual preparation refusal loses pending custody")
                retained_refusals += 1
        require(state["attempts"] == len(seen_attempts), "Detached attempt count differs from actual owner attempts")
        if tick in retirement_rows:
            retirement = retirement_rows[tick]; prepared = retirement["prepared"]; pr = prepared["retirement"]
            item = active[first_tx]
            require(sample["pending"] is True and sample["paused"] is True and sample["resume_intent"] is True and
                    prepared["pending"] is True and pr["phase"] == "Prepared" and pr["world_credited_atoms"] == 0 and
                    pr["slot"] == 0 and digest_value(pr["original_transaction"]) == first_tx and
                    retirement["blocked"].get("accepted") is False and retirement["was_running"] is True and
                    retirement["paused_after"] is False, "Actual staged policy retirement does not fence time/resume intent")
            done = retirement["after"]["m5"]["retirement"]
            retirement_results.append(reduce_retirement(done, item["source"]["capture"], item["observation"]))
            require(digest_value(done["transaction"]) == digest_value(pr["transaction"]) and
                    done["source_observation"] == pr["source_observation"] and
                    done["native_support_prepared"] == pr["native_support_prepared"] and
                    retirement["after"]["tick"] == tick and retirement["after"]["physics_step"] == step,
                    "Actual acknowledged retirement changes preparation identity or consumes semantic time")
            native[43] += 25; del active[first_tx]; first_seen.pop(0); rest_since.pop(0)
            snapshot(retirement["after"]); successful = True
        else:
            require(sample["pending"] is False, "Policy leaves unreported pending custody")
    require(successful and retained_refusals > 0 and maximum_active == 50 and contacts > 0 and len(cut_sources) == 5 and
            len(transfers) == 5 and complete[43] == 811 and native[43] == 75 and len(active) == 2,
            "Actual continuing policy lifecycle/census/population proof is incomplete")
    snapshot(row["final"])
    for probe in row["paused_probes"]:
        before, after = probe["before"], probe["after"]
        paused(before, after)
        require(promotion_authority(before) == promotion_authority(after) and probe["first"].get("accepted") is True and
                len(probe["answers"]) == 20 and all(a.get("accepted") is True and a["candidate"] == {} for a in probe["answers"]) and
                probe["state_before_repeats"] == probe["state_after_repeats"],
                "Paused policy reads consume time, change authority or age/reset existing history")
        policy_status(probe["state_before_repeats"])
        if probe["label"] == "naturally-resting-paused-frontier":
            require(any(p["sleeping"] and all(v == 0 for v in p["velocity"]) for p in before["actual_physical"]),
                    "Paused resting test lacks actual backend rest")
    controls = detached_controls(row["detached_controls"])
    require(row["raw_resources_retired"] is True, "Policy owner/helper shutdown leaks live resources")
    disposal(row["disposal"], active, row["final"]["tick"], space)
    query_cost = quantiles([s["policy_query_usec"] for s in samples])
    query_cost["scope"] = "Actual bounded compact-frontier query plus detached policy observation; excludes subsequent actual preparation and scene presentation"
    return {"schema": "cybersand.m5.renaissance.policy-reduction.v1", "ok": True, "case_id": CASE,
        "actual_native_intervals": len(samples)+1, "one_shot_parent_launch": "PASS", "actual_policy_candidates": 3,
        "native_candidate_admissions": 2, "moving_off_grid_compact_candidate": "PASS", "explicit_source_deferral": "PASS",
        "five_exact_cut_sinks": "PASS", "final_redbrick_atoms": 811, "maximum_active_native_claims": maximum_active,
        "actual_rest_retirement": retirement_results, "conservative_preparation_refusals": retained_refusals,
        "actual_preparation_attempts": len(seen_attempts), "paused_repeated_reads": 40,
        "minimum_residence_intervals": 60, "minimum_observed_rest_intervals": 30,
        "reevaluation_intervals": 12, "refusal_cooldown_intervals": 60,
        "live_slot_reuse": {"slot": 0, "old_generation": str(admitted[first_tx]["generation"]),
                           "new_generation": str(active[reused_tx]["generation"]), "continued_intervals": 12},
        "copied_frontier_metadata_controls": controls,
        "policy_observation_cost": query_cost,
        "layout": {"initial": layout(row["initial_layout"]), "final": layout(row["final_layout"])},
        "source_runtime_custody": "EXTERNAL_MANIFEST_REQUIRED",
        "scope": "Actual opt-in scene routing and conservative owner retirement. Copied controls are detached metadata only; no production admission or general physical equivalence."}


def adverse(report):
    def mutate(name, operation):
        changed = copy.deepcopy(report); operation(changed["records"][0])
        try: reduce_report(changed)
        except (AssertionError, ValueError, KeyError, TypeError, IndexError, StopIteration): return name
        raise AssertionError("Independent policy oracle accepted adverse mutation: "+name)
    def hide_existing_lane(row):
        for side in ("before", "after"):
            row["manual_events"][-1][side]["m5"].pop("debris")
    controls = [
        ("initial-material", lambda r: r["initial"]["inventory"]["complete_material_counts"].__setitem__(43, 817)),
        ("compact-before-native-invented-claims", lambda r: r["manual_events"][2]["after"]["m5"].__setitem__("motion", [{"serial":"99999"}])),
        ("compact-before-native-hidden-active", lambda r: r["manual_events"][2]["after"]["m5"].__setitem__("motion_active", "1")),
        ("compact-created-native-lane", lambda r: r["manual_events"][2]["after"]["m5"].__setitem__("debris", {})),
        ("compact-existing-lane-disappeared", lambda r: r["manual_events"][-1]["after"]["m5"].pop("debris")),
        ("compact-existing-lane-hidden-both", hide_existing_lane),
        ("compact-existing-lane-generation", lambda r: r["manual_events"][-1]["after"]["m5"].__setitem__("motion_lane_generation", "99999")),
        ("route-authority", lambda r: r["routes"][0]["queued"]["policy"].__setitem__("admission_granted", True)),
        ("route-digest", lambda r: r["routes"][1]["queued"]["policy"].__setitem__("component_digest", "1")),
        ("route-choice", lambda r: r["routes"][0]["queued"]["policy"].__setitem__("destination", "native")),
        ("native-refusal-bypass", lambda r: r["routes"][1]["inspection"]["native_refusals"].append("controlled_refusal")),
        ("deferral-acceptance", lambda r: r["deferred"]["receipt"].__setitem__("accepted", True)),
        ("pre-aged-enable", lambda r: r["enabled_state"].__setitem__("completed_tick", 50)),
        ("paused-age", lambda r: r["paused_probes"][1]["state_after_repeats"].__setitem__("completed_tick", 99999)),
        ("paused-physical-clock", lambda r: r["paused_probes"][0]["after"].__setitem__("physics_step", 99999)),
        ("paused-payload", lambda r: r["paused_probes"][0]["after"]["full_snapshot"]["shards"][0].__setitem__("material_revision", "99999")),
        ("native-tick", lambda r: r["samples"][0].__setitem__("tick", 99999)),
        ("mechanical-step", lambda r: r["samples"][0].__setitem__("physics_step", 99999)),
        ("full-census", lambda r: r["samples"][0]["complete_material_counts"].__setitem__(43, 99999)),
        ("cold-frontier-authority", lambda r: r["samples"][0]["frontier"].__setitem__("admission_granted", True)),
        ("cold-world", lambda r: r["samples"][0]["frontier"].__setitem__("world_identity", "1")),
        ("rest-limit", lambda r: r["samples"][0]["policy"].__setitem__("minimum_rest_intervals", 0)),
        ("actual-compact-mass", lambda r: r["samples"][0]["actual_physical"][0].__setitem__("mass", 1)),
        ("actual-compact-space", lambda r: r["samples"][0]["actual_physical"][0].__setitem__("space_id", "1")),
        ("actual-claim-material", lambda r: r["samples"][0]["native_readback"][0].__setitem__("stored_material", 7)),
        ("actual-claim-position", lambda r: r["samples"][0]["native_readback"][0].__setitem__("x", 1)),
        ("native-lane-generation", lambda r: r["samples"][0]["native_status"].__setitem__("motion_lane_generation", "99999")),
        ("native-stale-completed-clock", lambda r: r["samples"][0]["native_status"].update(tick=1,motion_frontier="1")),
        ("native-deposition-counter", lambda r: r["samples"][0]["native_status"]["debris"].__setitem__("deposited", "99999")),
        ("retirement-interval-accepted", lambda r: r["retirements"][0]["blocked"].__setitem__("accepted", True)),
        ("retirement-unacknowledged-free", lambda r: r["retirements"][0]["after"]["m5"]["retirement"]["receipt"].__setitem__("body_freed", False)),
        ("retirement-time", lambda r: r["retirements"][0]["after"].__setitem__("tick", 99999)),
        ("retirement-resume", lambda r: r["retirements"][0].__setitem__("paused_after", True)),
        ("detached-stale-attempt", lambda r: r["detached_controls"][-1]["after"].__setitem__("attempts", 99999)),
        ("detached-repeat-age", lambda r: r["detached_controls"][0]["after"].__setitem__("completed_tick", 99999)),
        ("unclipped-detail", lambda r: r["final_layout"].__setitem__("clip_contents", False)),
        ("detail-below-viewport", lambda r: r["final_layout"]["scroll_size"].__setitem__(1, 1500)),
        ("shutdown-leak", lambda r: r.__setitem__("raw_resources_retired", False)),
    ]
    return [mutate(name, operation) for name, operation in controls]


def main():
    parser = argparse.ArgumentParser(); parser.add_argument("input", type=Path)
    parser.add_argument("--output", type=Path); parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args(); text = args.input.read_text()
    if text.lstrip().startswith("{"): report = json.loads(text)
    else:
        rows = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
        require(len(rows) == 1, "Missing or duplicate policy terminal")
        report = json.loads(rows[0])
    result = reduce_report(report)
    if args.adverse: result["adverse_controls"] = adverse(report)
    encoded = json.dumps(result, indent=2, sort_keys=True)
    if args.output: args.output.write_text(encoded+"\n")
    else: print(encoded)


if __name__ == "__main__": main()
