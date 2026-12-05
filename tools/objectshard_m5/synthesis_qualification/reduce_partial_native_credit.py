"""Independent known-prefix native credit, custody and forward-completion oracle.

Consumes only exported material and actual backend observations. A deliberate
write budget is not an allocation exception, crash recovery or rollback test.
Exact source/runtime attribution requires the separate hosted build manifests.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import ATOM_FIELDS, digest_value, integer, require, verify_exact_rectangles
from reduce_engine import (atoms, close, mass_properties, rectangle_rows,
                           reduce_source_partition, reduce_transfer, vector)
from reduce_lifecycle import motion_ledger
from reduce_micro_material import inventory


MARKER = "M5_PARTIAL_NATIVE_CREDIT_RESULT "
CASE = "M5-supp-native-partial-credit-forward-completion-001"
REFUSALS = {
    "duplicate_cursor", "future_cursor", "stale_transaction", "zero_budget",
    "over_budget", "missing_cursor", "early_terrain_acknowledgement", "actual_frozen_mass_changed",
}
IDENTITIES = ("transaction", "world_identity", "world_incarnation", "owner_generation",
              "destination_generation", "source_resource_id", "source_object_id", "native_instance_id")
UNCHANGED_NATIVE = (
    "phase", "pending", *IDENTITIES, "capture", "source_before", "source_after", "held_inventory",
    "held_atoms", "committed_atoms", "world_credited_atoms", "native_credit", "installed_terrain", "motion_admitted",
)


def atom_list(value):
    require(isinstance(value, list), "Missing exact atom array")
    return atoms(value) if value else []


def projected(source, atom):
    index = atom["source_index"]
    return [int(source["pose"][0]) + index % source["width"],
            int(source["pose"][1]) + index // source["width"]]


def raw_source(actual, source, frozen=True, changed_mass=False):
    require(digest_value(actual["resource_id"]) == source["resource"] and
            digest_value(actual["instance_id"]) == source["instance"] and
            digest_value(actual["space_id"]) == (0 if frozen else source["space"]),
            "Actual source resource or space changed")
    require((actual["mode"], actual["layer"], actual["mask"]) == ((0, 0, 0) if frozen else (2, 1, 1)),
            "Actual source freeze/collision state differs")
    for got, expected in zip(vector(actual["pose"], 6, "actual retained source pose"), source["retained_pose"]):
        close(got, expected, "actual retained source pose")
    mass, x, y, inertia = mass_properties(source["source_after"], source["width"])
    close(actual["mass"], mass + int(changed_mass), "actual retained source mass")
    close(actual["inertia"], inertia, "actual retained source inertia")
    for got, expected in zip(vector(actual["com"], 2, "actual retained COM"), (x, y)):
        close(got, expected, "actual retained COM")
    verify_exact_rectangles(source["source_after"], source["width"], rectangle_rows(actual["shapes"]))


def current_native_targets(observation, source, credited):
    expected_atoms = source["capture"]["atoms"]
    rows = observation["targets"]
    require(isinstance(rows, list) and len(rows) == len(expected_atoms), "Missing actual native target readback")
    for index, (row, atom) in enumerate(zip(rows, expected_atoms)):
        require(row["source_index"] == atom["source_index"] and row["position"] == projected(source, atom),
                "Readback changed native placement or canonical atom order")
        actual = row["inspection"]
        require(actual.get("ok") is True and actual.get("owner") == "World" and row["rigid_body_id"] == 0,
                "Placement point lacks native ownership or intersects a coherent mask")
        expected_material = atom["material"] if index < credited else 0
        require(row["stored_material"] == actual["material"] == expected_material,
                "Actual native material differs from known credited prefix")
        if index < credited:
            require(all(actual[k] == atom[k] for k in ("state_a", "state_b", "temperature")),
                    "Credited native payload was changed")


def complete_partition(observed, initial, source, credited, retired=False):
    actual = inventory(observed)
    expected_full = dict(initial["coherent"])
    for atom in source["capture"]["atoms"]:
        key = (digest_value(source["capture"]["source_id"]), atom["source_index"])
        expected = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
        require(expected_full.pop(key, None) == expected, "Original full inventory did not own the selected atom")
    expected_native = list(initial["native"])
    expected_native[43] += credited
    require(actual["coherent"] == expected_full and actual["native"] == expected_native and
            actual["complete"] == initial["complete"] and actual["micro"] == [],
            "Complete World/full/custody partition changed")
    expected_held = [] if retired else source["capture"]["atoms"][credited:]
    require(actual["held"] == expected_held, "Known native prefix is missing, replayed or counted again as held")
    return actual


def phase(observation, source, initial, transfer, credited, expected_phase, changed_mass=False, *, motion_admission_on_completion=9):
    status = observation["status"]
    retired = expected_phase == "Complete"
    require(status.get("ok") is True and status["phase"] == expected_phase and
            status["pending"] is (not retired), "Wrong actual partial-credit phase")
    for key in IDENTITIES:
        require(digest_value(status[key]) == digest_value(transfer[key]), "Transaction/World/source identity changed: " + key)
    for key in ("capture", "source_before", "source_after", "physical_before", "physical_frozen", "physical_after"):
        require(status[key] == transfer[key], "Partial credit changed the authenticated source tuple set")
    total = len(source["capture"]["atoms"])
    counts = tuple(integer(status[key], "actual holder " + key, 0, 256)
                   for key in ("held_atoms", "committed_atoms", "world_credited_atoms"))
    require(counts ==
            ((0, 0, 0) if retired else (total-credited, total, credited)),
            "Actual holder counters disagree with native prefix and suffix")
    require(atom_list(status["held_inventory"]) == source["capture"]["atoms"][credited:],
            "Held inventory is not the exact canonical uncredited suffix")
    credits = status["native_credit"]
    require(isinstance(credits, list) and len(credits) == credited, "Wrong prefix readback population")
    captured_credit = atom_list([{k: item[k] for k in ATOM_FIELDS} for item in credits])
    require(captured_credit == source["capture"]["atoms"][:credited], "Credited audit lineage differs from canonical prefix")
    for actual, atom in zip(credits, source["capture"]["atoms"]):
        point = projected(source, atom)
        require([actual["x"], actual["y"]] == point and actual["position"] == point and
                actual["native_occupancy"] is False, "Invalid native credited coordinates or protected occupancy")
    require(observation["tick"] == status["tick"] == source["tick"] and
            observation["physics_step"] == 0 and observation["full_body_count"] == 16 and
            observation["active_full_body_count"] == (16 if retired else 15),
            "Partial credit consumed time or changed ordinary roster")
    require(status["motion_admitted"] == (motion_admission_on_completion if retired else 0) and
            (retired or status["installed_terrain"] == []), "Motion or terrain acknowledged before complete credit")
    if credited:
        require(status["physical_credit_source"] == transfer["physical_after"],
                "Resumed native credit lacks the actual authenticated frozen-source observation")
    current_native_targets(observation, source, credited)
    complete_partition(observation["inventory"], initial, source, credited, retired)
    raw_source(observation["source_resource"], source, not retired, changed_mass)


def no_write(before, after):
    for key in ("inventory", "targets", "source_resource", "terrain_resources", "tick", "physics_step",
                "world_hash", "full_body_count", "active_full_body_count"):
        require(before[key] == after[key], "Refused continuation mutated actual " + key)
    for key in UNCHANGED_NATIVE:
        require(before["status"][key] == after["status"][key], "Refused continuation mutated native " + key)


def progress(value, before, after, expected, budget, complete, source):
    counts = tuple(integer(value[key], "bounded credit progress " + key, 0, 256)
                   for key in ("credited_before", "credited_after", "total_atoms"))
    require(value["contract_version"] == 1 and value["outcome"] == "Accepted" and
            counts == (before, after, 9) and
            value["world_committed"] is complete and
            digest_value(value["requested_expected_credited"]) == expected and
            digest_value(value["requested_max_additional"]) == budget and
            digest_value(value["completed_tick"]) == source["tick"] and
            digest_value(value["placement_transaction"]) > 0 and digest_value(value["watch_revision"]) > 0,
            "Missing attributable bounded native-credit progress")


def reduce_partial_native_credit(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual partial-credit fixture failed")
    require(isinstance(report["records"], list) and len(report["records"]) == 1 and
            report["records"][0]["case_id"] == CASE, "Missing or duplicate partial-credit specimen")
    row = report["records"][0]
    require((row["bounded_prefix"], row["total_atoms"], row["segments"]) == (4, 9, 4),
            "Unregistered partial-credit fixture")
    transfer = row["transfer"]
    source, final_transfer = reduce_source_partition(transfer), reduce_transfer(transfer)
    require(source["count"] == 9 and transfer["dynamic"] is True and transfer["destination"] == "native_lattice" and
            transfer["full_body_count"] == transfer["active_full_body_count"] == 16,
            "Wrong actual source, destination or ordinary roster")
    initial = inventory(row["initial_inventory"])
    require(initial["complete"][43] == 303 and initial["native"][43] == 0 and
            initial["held"] == initial["micro"] == [], "Wrong pre-transfer complete inventory")
    roster = row["physical_roster"]
    resources = [digest_value(x["rid"]) for x in roster]
    require(len(roster) == len(set(resources)) == 16 and min(resources) > 0 and
            source["resource"] in resources and all(x["installed"] is True and x["shapes"] > 0 and
                digest_value(x["space"]) == source["space"] for x in roster),
            "Sixteen actual independently installed full-body resources are missing")
    ordinary = row["ordinary_rigid_refusal"]
    require(ordinary["fragment_refusal_delta"] == 1 and ordinary["full_body_count"] == 16 and
            ordinary["source"]["fragment_deferred"] is True and ordinary["source"]["split_pending"] is True and
            digest_value(ordinary["source"]["payload_digest"]) == digest_value(source["capture"]["parent_payload_digest"]),
            "Actual ordinary full-rigid deferral is missing")
    for name, credited, stage in (("reservation", 0, "DestinationReserved"),
                                  ("partial", 4, "WorldPartiallyCommitted"),
                                  ("credited", 9, "WorldCommitted"), ("completed", 9, "Complete")):
        phase(row[name], source, initial, transfer, credited, stage)
    require(row["prefix_result"]["ok"] is True and row["prefix_result"]["phase"] == "WorldPartiallyCommitted",
            "Known bounded prefix was not actually accepted")
    progress(row["partial"]["status"]["last_credit_progress"], 0, 4, 0, 4, False, source)
    progress(row["credited"]["status"]["last_credit_progress"], 4, 9, 4, 256, True, source)
    first_progress = row["partial"]["status"]["last_credit_progress"]
    last_progress = row["credited"]["status"]["last_credit_progress"]
    require(first_progress["placement_transaction"] == last_progress["placement_transaction"] and
            digest_value(last_progress["watch_revision"]) > digest_value(first_progress["watch_revision"]),
            "Forward completion lacks a new attributable post-prefix material frontier")
    terrain = row["reservation"]["terrain_resources"]
    require(terrain == row["partial"]["terrain_resources"] == row["credited"]["terrain_resources"],
            "Actual terrain changed before explicit final physical installation")
    for chunk in terrain:
        require(digest_value(chunk["resource_id"]) > 0 and digest_value(chunk["space_id"]) == source["space"],
                "Initial terrain resource is absent or in another space")
        for x, y, width, height in rectangle_rows(chunk["shapes"]):
            require(not any(x <= px < x+width and y <= py < y+height
                            for px, py in (projected(source, a) for a in source["capture"]["atoms"])),
                    "Pre-acknowledgement terrain already contains credited destination geometry")
    refusals = {item["id"]: item for item in row["refusals"]}
    require(len(row["refusals"]) == len(refusals) == len(REFUSALS) and set(refusals) == REFUSALS,
            "Missing or duplicate consequential refusal")
    for name, refusal in refusals.items():
        require(refusal["result"].get("ok") is False, "Refused cursor/resource operation was accepted")
        arguments = {
            "duplicate_cursor": {"expected_credited": 0, "max_additional": 4},
            "future_cursor": {"expected_credited": 5, "max_additional": 1},
            "stale_transaction": {"transaction": digest_value(transfer["transaction"])+1,
                                  "expected_credited": 4, "max_additional": 1},
            "zero_budget": {"expected_credited": 4, "max_additional": 0},
            "over_budget": {"expected_credited": 4, "max_additional": 257},
            "missing_cursor": {"max_additional": 1},
            "early_terrain_acknowledgement": {},
            "actual_frozen_mass_changed": {"expected_credited": 4, "max_additional": 5},
        }[name]
        require(refusal["arguments"] == arguments and refusal["operation"] ==
                ("terrain" if name == "early_terrain_acknowledgement" else "commit_placement"),
                "Consequential refusal was substituted with another request")
        changed = name == "actual_frozen_mass_changed"
        for state in ("before", "after"):
            phase(refusal[state], source, initial, transfer, 4, "WorldPartiallyCommitted", changed)
        no_write(refusal["before"], refusal["after"])
        if changed:
            require(refusal["result"]["reason"] == "actual_frozen_credit_source_readback",
                    "Changed actual frozen source was not observed on resumed credit")
    for name in ("pending_before", "pending_after"):
        phase(row[name], source, initial, transfer, 4, "WorldPartiallyCommitted")
    no_write(row["pending_before"], row["pending_after"])
    pending = row["pending_results"]
    require(pending["interval"].get("accepted") is False and pending["diagnostic_reset"] is False and
            pending["reset_demo_world"] is False and pending["mechanical_retire"].get("accepted") is False and
            pending["owner_retained"] is True, "Partial native credit escaped an owner/time/replacement fence")
    continuation = row["progression"]
    require(isinstance(continuation, list) and len(continuation) == 12, "Missing actual continued physical/native intervals")
    observations = 0
    for number, value in enumerate(continuation, 1):
        require(value["interval"] == number and value["tick"] == source["tick"]+number and
                value["physics_step"] == 4*number, "Continued shared native/mechanical frontier mismatch")
        state = value["status"]
        require(state["phase"] == "Complete" and state["pending"] is False and
                state["held_inventory"] == [] and state["tick"] == value["tick"] and
                digest_value(state["debris"]["intervals"]) == number,
                "Known prefix recovery duplicated or skipped a native semantic interval")
        for key in IDENTITIES:
            require(state[key] == transfer[key], "Continuing release changed transaction or World identity")
        complete_partition(value["inventory"], initial, source, 9, True)
        ledger = motion_ledger(state)
        require(ledger["admitted"] == 9 and ledger["revoked"] == 0, "Destination motion was lost during continuation")
        actual = value["actual_motion"]
        require(len(actual) == len(state["motion"]) and [x["claim"] for x in actual] == state["motion"],
                "Missing detached native claim readback")
        for item in actual:
            cell = item["inspection"]
            require(cell.get("ok") is True and cell.get("owner") == "World" and
                    item["stored_material"] == cell["material"] == 43 and item["rigid_body_id"] == 0 and
                    (cell["state_a"], cell["state_b"], cell["temperature"]) == (0, 0, 200),
                    "Continuing claimed native material is absent or changed")
            observations += 1
    require(digest_value(continuation[-1]["status"]["debris"]["relocations"]) > 0,
            "No real material-preserving native relocation followed recovery")
    timing = {key: integer(row["timing_usec"][key], "whole owner call time", 0, (1 << 53)-1)
              for key in ("bounded_prefix_owner_call", "known_suffix_owner_call", "terrain_acknowledgement_and_reactivation")}
    return {"schema": "cybersand.m5.partial-native-credit-reduction.v1", "ok": True,
            "case_id": CASE, "transfer": final_transfer, "native_prefix": 4, "held_suffix": 5,
            "full_body_resources": 16, "exact_global_material_partition": "PASS",
            "attributable_known_prefix_forward_completion": "PASS", "refusals": sorted(refusals),
            "completed_native_intervals": 12, "completed_mechanical_segments": 48,
            "actual_native_motion_payload_readbacks": observations,
            "single_whole_main_owner_call_usec": timing,
            "timing_scope": "Includes readback and final reconstruction; no pure native-credit or 8-ms guarantee",
            "native_lineage_scope": "Canonical audit association; native World has no added persistent lineage fields",
            "scope": "Deterministic budget interruption; unknown exceptional commitment remains quarantined",
            "source_runtime_custody": "Requires external exact-source build and execution manifests"}


def read_report(path):
    text = Path(path).read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        return json.loads(text)
    lines = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
    require(len(lines) == 1, "Expected one actual partial-credit terminal")
    require(not any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in text.splitlines()),
            "Actual partial-credit log contains engine diagnostics")
    return json.loads(lines[0])


def adverse_controls(report):
    def row(r):
        return r["records"][0]

    controls = [
        ("lost_held_atom", lambda r: row(r)["partial"]["status"]["held_inventory"].pop()),
        ("boolean_holder_counter", lambda r: row(r)["reservation"]["status"].__setitem__("world_credited_atoms", False)),
        ("boolean_progress_counter", lambda r: row(r)["partial"]["status"]["last_credit_progress"].__setitem__("credited_before", False)),
        ("replayed_native_prefix", lambda r: row(r)["partial"]["status"]["native_credit"].append(
            copy.deepcopy(row(r)["partial"]["status"]["native_credit"][0]))),
        ("missing_actual_native_atom", lambda r: row(r)["partial"]["targets"][0].__setitem__("stored_material", 0)),
        ("wrong_native_temperature", lambda r: row(r)["partial"]["targets"][0]["inspection"].__setitem__("temperature", 201)),
        ("uncredited_suffix_written", lambda r: row(r)["partial"]["targets"][4].__setitem__("stored_material", 43)),
        ("protected_native_credit", lambda r: row(r)["partial"]["targets"][0].__setitem__("rigid_body_id", 1)),
        ("prefix_advances_native_time", lambda r: row(r)["partial"].__setitem__("tick", 2)),
        ("prefix_advances_physics", lambda r: row(r)["partial"].__setitem__("physics_step", 1)),
        ("changed_world_identity", lambda r: row(r)["partial"]["status"].__setitem__("world_identity", "999999")),
        ("lost_source_resource", lambda r: row(r)["partial"]["source_resource"].__setitem__("resource_id", "0")),
        ("early_motion_admission", lambda r: row(r)["partial"]["status"].__setitem__("motion_admitted", 4)),
        ("prefix_falsely_complete", lambda r: row(r)["partial"]["status"]["last_credit_progress"].__setitem__("world_committed", True)),
        ("resume_from_wrong_cursor", lambda r: row(r)["credited"]["status"]["last_credit_progress"].__setitem__("credited_before", 0)),
        ("unchanged_material_frontier", lambda r: row(r)["credited"]["status"]["last_credit_progress"].__setitem__(
            "watch_revision", row(r)["partial"]["status"]["last_credit_progress"]["watch_revision"])),
        ("duplicate_cursor_accepted", lambda r: row(r)["refusals"][0]["result"].__setitem__("ok", True)),
        ("refusal_wrote_native_material", lambda r: row(r)["refusals"][0]["after"]["inventory"]["world_material_counts"].__setitem__(43, 5)),
        ("changed_refusal_request", lambda r: row(r)["refusals"][0]["arguments"].__setitem__("expected_credited", 4)),
        ("replacement_accepted", lambda r: row(r)["pending_results"].__setitem__("diagnostic_reset", True)),
        ("owner_disposed_with_custody", lambda r: row(r)["pending_results"].__setitem__("owner_retained", False)),
        ("missing_physical_terrain", lambda r: row(r)["transfer"].__setitem__("installed_terrain", [])),
        ("all_credit_double_counted", lambda r: row(r)["credited"]["inventory"]["held_atoms"].append(
            copy.deepcopy(row(r)["partial"]["inventory"]["held_atoms"][0]))),
        ("changed_complete_material_census", lambda r: row(r)["initial_inventory"]["complete_material_counts"].__setitem__(43, 304)),
        ("changed_canonical_digest", lambda r: row(r)["transfer"]["capture"].__setitem__("component_digest", "1")),
        ("duplicate_full_body_resource", lambda r: row(r)["physical_roster"][0].__setitem__("rid", row(r)["physical_roster"][1]["rid"])),
        ("missing_motion_readback", lambda r: row(r)["progression"][0]["actual_motion"].pop()),
        ("lost_continuation_cell", lambda r: row(r)["progression"][0]["actual_motion"][0].__setitem__("stored_material", 0)),
        ("extra_continuation_time", lambda r: row(r)["progression"][-1].__setitem__("tick", 999)),
        ("duplicate_specimen", lambda r: r["records"].append(copy.deepcopy(row(r)))),
    ]
    refused = []
    for name, mutate in controls:
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_partial_native_credit(changed)
        except (ValueError, KeyError, TypeError):
            refused.append(name)
        else:
            raise ValueError("Independent reducer accepted adverse control: " + name)
    return {"count": len(controls), "refused": refused}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    report = read_report(args.input)
    result = reduce_partial_native_credit(report)
    if args.self_test:
        result["adverse_controls"] = adverse_controls(report)
    rendered = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")


if __name__ == "__main__":
    main()
