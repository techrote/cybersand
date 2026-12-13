#!/usr/bin/env python3
"""Independently close actual pending navigation, material and resource custody."""
from __future__ import annotations
import argparse
import copy
import json
from pathlib import Path
from canonical import digest_value, integer, require
from reduce_compact_ui import selection
from reduce_compact_ui_pump import material, PHASES_V2

MARKER = "M5_RENAISSANCE_NAVIGATION_RETIREMENT_RESULT "
CASES = [(phase, destination) for phase in ("Prepared", "Frozen", "Cancelled") for destination in ("f2", "ordinary")]
EMPTY_METADATA = {"feature_present": False, "feature": "", "recovery_present": False, "recovery": {}}


def state(row, original, case):
    value = row["authority"]
    material(value, original["authority"])
    require(row["scene_id"] == row["current_scene_id"] == original["scene_id"] and
            row["owner_id"] == original["owner_id"] and row["helper_id"] == original["helper_id"] and
            row["scene_path"] == "res://object_shard_m5_destruction.tscn" and row["processing"] is False,
            "Navigation changed scene/owner/helper identity or the held frontier")
    require(row["leases"] == original["leases"] == [str(value["helper"]["space_id"])] and
            row["metadata"] == original["metadata"] == {
                "feature_present": True, "feature": "object_shard_destruction", "recovery_present": True,
                "recovery": {"test_only_navigation_marker": case}},
            "Pending navigation removed its selected-space lease or recovery metadata")
    return value


def reduce_report(report):
    require(report.get("schema") == "cybersand.m5.navigation-retirement.actual-engine.v1" and
            report.get("ok") is True and report.get("failures") == [] and report.get("final_leases") == [],
            "Incomplete or failed actual navigation execution")
    records = report["records"]
    require([(row["phase"], row["destination"]) for row in records] == CASES, "Six navigation cases changed")
    inputs = report["inputs"]
    require(all(row["kind"] in ("key", "button") and row["case"] in {r["case"] for r in records} for row in inputs), "Unregistered navigation input")
    reductions, all_scene_ids = [], set()
    fixture_checks = pump_checks = completion_checks = refusal_checks = native_cancel_checks = 0
    for row in records:
        phase, destination = row["phase"], row["destination"]
        case = phase.lower() + "-" + destination
        require(row["case"] == case, "Navigation case identity differs")
        selection(row["selected"])
        before = row["before"]
        all_scene_ids.add(before["scene_id"])
        original = state(before, before, case)
        require(original["pending"] is False and original["counts"][43] == 38 and original["tick"] == 25 and
                original["physics_step"] == 96 and len(original["resources"]) == 1, "Navigation fixture differs")
        require(row["interval_blocks"] == [{"count": 24, "tick": 25, "physics_step": 96, "segments": 4}], "Actual fixture intervals changed")
        fixture_checks += 2 + sum(block["count"] for block in row["interval_blocks"])
        prepared = state(row["prepared"], before, case)
        require(prepared["pending"] is True and prepared["split"]["phase"] == "Prepared" and prepared["pumping"] is True, "Cut did not prepare a retained transaction")
        held = state(row["held"], before, case)
        require(held["pending"] is True and held["split_pending"] is True and held["split"]["phase"] == phase, "Navigation refusal frontier differs")
        expected_preparation = [] if phase == "Prepared" else PHASES_V2[1:(4 if phase == "Frozen" else 3)]
        require([frame["once"]["split"]["phase"] for frame in row["preparation_frames"]] == expected_preparation, "Preparation operation population changed")
        for frame in row["preparation_frames"] + row["completion_frames"]:
            require(frame["once"] == frame["twice"], "Two owner operations occurred in one process frame")
            material(frame["once"], original)
            pump_checks += 1
        if phase == "Cancelled":
            native_cancel_checks += 1
            require(row["native_cancelled"]["accepted"] is True and row["test_only_fault"] == {
                "kind": "detached_helper_owner_binding", "prior_live": True}, "Cleanup hold was not the declared native cancellation case")
            require(held["split"]["pending"] is False and held["receipt"]["pending"] is True and held["receipt"]["accepted"] is False and
                    held["pumping"] is False and len(held["resources"]) == 3, "Native-cancelled cleanup barrier was hidden")
            state(row["restored"], before, case)
            keys = ("tick", "physics_step", "native_instance_id", "native_counts", "counts", "full", "compacts", "resources", "accounting", "pending", "split_pending")
            require(all(row["restored"]["authority"][key] == held[key] for key in keys), "Restoring helper binding changed material custody")
        require([(r["repeat"], r["route"]) for r in row["refusals"]] == [(n, route) for n in (0, 1) for route in ("ordinary", "f2")], "Repeated refusal population changed")
        for refusal in row["refusals"]:
            state(refusal["before"], before, case)
            state(refusal["after"], before, case)
            require(refusal["before"] == refusal["after"] == row["held"] and refusal["original_scene_alive"] is True and
                    refusal["current_scene_path"] == "res://object_shard_m5_destruction.tscn", "Refused navigation altered source custody, scene or metadata")
            refusal_checks += 2
        ready = state(row["ready"], before, case)
        require(ready["pending"] is False and ready["split_pending"] is False and ready["pumping"] is False and ready["receipt"]["accepted"] is True, "Exit preceded transaction/resource acknowledgement")
        cancelled_releases = []
        if phase == "Frozen":
            completion_checks += 1
            require(ready["split"]["phase"] == "Complete" and ready["counts"][43] == 37 and
                    [r["phase"] for r in ready["pipeline"]] == PHASES_V2 and len(ready["resources"]) == 2, "Frozen cut did not complete its original bounded operations")
            require([f["once"]["split"]["phase"] for f in row["completion_frames"]] == PHASES_V2[4:], "Completion operation population differs")
            source_retired = ready["split"]["source_retirement"]
            require(all(source_retired.get(k) is True for k in ("body_freed", "slot_released", "derived_shape_references_released", "native_material_partition_committed")), "Completed source lacks physical retirement")
            atom_keys = ("source_index", "material", "state_a", "state_b", "temperature", "role", "birth_tick", "next_due_tick", "incarnation")
            wanted = sorted(tuple(a[k] for k in atom_keys) for a in row["selected"]["source"]["inventory"] if a != row["selected"]["target"]["atom"])
            actual = sorted(tuple(a[k] for k in atom_keys) for compact in ready["compacts"] for a in compact["inventory"])
            require(actual == wanted, "Completed cut altered matter beyond its authored cell")
        else:
            require(row["completion_frames"] == [] and ready["split"]["phase"] == "Cancelled" and
                    ready["split"]["material_committed"] is False and ready["counts"] == original["counts"] and
                    ready["resources"] == original["resources"] and ready["accounting"] == original["accounting"], "Cancelled exit changed source matter or physical reservations")
            released = ready["split"]["source_retirement"].get("cancelled_children", [])
            expected_releases = {r["resource_id"] for r in held["resources"]} - {r["resource_id"] for r in original["resources"]}
            uninstalled = {r["resource_id"]: r for r in held["resources"] if not r["installed"]}
            require({str(r["resource_id"]) for r in released} == expected_releases == set(uninstalled) and
                    len(released) == len(expected_releases) and released == held["split"]["source_retirement"].get("cancelled_children", []),
                    "Cancellation lacks unique retained child-resource acknowledgements")
            for receipt in released:
                resource = uninstalled[str(receipt["resource_id"])]
                child = next(c for c in held["split"]["children"] if str(c["transaction"]) == resource["transaction"])
                require(receipt == resource["retirement"] and receipt["body_freed"] is True and
                        receipt["scope"] == "cancelled_uncredited_compact_split_child" and
                        all(str(receipt[k]) == resource[k] == str(child[k]) for k in ("transaction", "destination_generation")),
                        "Cancelled child acknowledgement differs from held resource/generation")
            cancelled_releases = released
            require(all(ready["helper"][k] == original["helper"][k] for k in ("slots_cells_shapes", "pooled_shapes", "pooled_shape_references")), "Cancelled exit leaks helper shapes")
        exited = row["exit"]
        require(exited["scene_path"] == ("res://object_shard_workshop.tscn" if destination == "ordinary" else "res://feature_launcher.tscn") and
                exited["scene_id"] != before["scene_id"] and exited["old_scene_alive"] is False and
                exited["owner_initialized"] is False and exited["owner_native_world_present"] is False and
                exited["owner_material_retirement_pending"] is False and exited["helper_empty"] is True, "Scene replacement preceded owner/resource disposal")
        require(not (set(before["leases"]) & set(exited["leases"])) and
                exited["helper_diagnostics"]["pooled_shapes"] == exited["helper_diagnostics"]["pooled_shape_references"] == 0 and
                row["observer_release"] == {"owner_alive": False, "helper_alive": False}, "Old lease, shape or owner lifetime retained")
        native = exited["native_retirement"]
        require(native.get("accepted") is True and native.get("reason") == "native_owner_retired" and
                native["native_tick"] == ready["tick"] and native["physics_step"] == ready["physics_step"] and
                str(native["identity"]["native_instance_id"]) == ready["native_instance_id"], "Native retirement belongs to another owner/frontier")
        resource_ack = native["m5_micro_resource_retirement"]
        require(resource_ack["all_bodies_freed"] is True and all(r["body_freed"] is True for r in resource_ack["resources"]), "Physical-body acknowledgement missing")
        owner_cancellations = [r for r in resource_ack["resources"] if r["scope"] == "cancelled_uncredited_compact_split_child"]
        require(sorted(owner_cancellations, key=lambda r: str(r["resource_id"])) ==
                sorted(cancelled_releases, key=lambda r: str(r["resource_id"])),
                "Whole-owner disposal changed or duplicated prior child cancellation acknowledgements")
        active = {str(c["observation"]["resource_id"]): c for c in ready["compacts"] if c["active"]}
        disposal = [r for r in resource_ack["resources"] if r["scope"] == "explicit_whole_owner_disposal"]
        require({str(r["resource_id"]) for r in disposal} == set(active) == {r["resource_id"] for r in ready["resources"]} and len(disposal) == len(active), "Active compact disposal population differs")
        for receipt in disposal:
            compact = active[str(receipt["resource_id"])]
            observed = compact["observation"]
            require(receipt["material_slot_active_at_disposal"] is True and receipt["natural_material_retirement"] is False and
                    receipt["slot"] == compact["slot"] and digest_value(receipt["completed_tick"]) == ready["tick"] and
                    all(digest_value(receipt[k]) == digest_value(observed[k]) for k in ("destination_generation", "owner_generation", "space_id", "transaction")), "Compact disposal identity differs")
        if destination == "ordinary":
            require(exited["metadata"] == before["metadata"] and len(exited["leases"]) == 1 and
                    row["legacy_return"] == {"scene_path": "res://feature_launcher.tscn", "ordinary_scene_alive": False,
                                              "leases": [], "metadata": EMPTY_METADATA}, "Ordinary/legacy F2 behavior changed")
        else:
            require(exited["metadata"] == EMPTY_METADATA and exited["leases"] == [] and "legacy_return" not in row, "Successful F2 cleanup differs")
        require(row["final"] == {"leases": [], "metadata": EMPTY_METADATA}, "Navigation final cleanup incomplete")
        actual_inputs = [x for x in inputs if x["case"] == case]
        expected_buttons = ["Cut compact cell"] + (["Cancel pending cut"] if phase == "Cancelled" else [])
        expected_buttons += ["Ordinary material workshop"] * 2
        expected_buttons += ["Complete pending transfer" if phase == "Frozen" else "Cancel pending cut"]
        if destination == "ordinary": expected_buttons += ["Ordinary material workshop"]
        buttons = [x for x in actual_inputs if x["kind"] == "button"]
        require([x["label"] for x in buttons] == expected_buttons and all(int(x["button_id"]) > 0 and x["scene_id"] == before["scene_id"] for x in buttons), "Actual button population or scene binding differs")
        keys = [x for x in actual_inputs if x["kind"] == "key"]
        require(len(keys) == 6 and [x["pressed"] for x in keys] == [True, False] * 3 and all(x["key"] == "F2" for x in keys) and
                all(x["scene_id"] == before["scene_id"] for x in keys[:4]) and
                all(x["scene_id"] == (exited["scene_id"] if destination == "ordinary" else before["scene_id"]) for x in keys[4:]), "Actual F2 input/scene binding differs")
        frames = [integer(x["process_frame"], "input process frame", 0, 1 << 60) for x in actual_inputs]
        require(frames == sorted(frames), "Navigation input order differs")
        reductions.append({"case": case, "pending_refusals": 4, "native_intervals": 24,
                           "native_instance_id": ready["native_instance_id"], "old_scene_id": before["scene_id"],
                           "old_space_lease": before["leases"][0], "disposed_active_compacts": len(disposal),
                           "final_redbrick_before_world_disposal": ready["counts"][43], "successful_destination": exited["scene_path"]})
    require(len(all_scene_ids) == 6, "Independent fixtures reused an old scene")
    assertion_population = {"fixture": fixture_checks, "fixed_case_checks": 5 * len(records), "global_cleanup": 1,
        "button_inputs": sum(x["kind"] == "button" for x in inputs), "native_cancellation": native_cancel_checks,
        "refusal_checks": refusal_checks, "pump_frames": pump_checks, "completed_cuts": completion_checks,
        "legacy_returns": sum(r["destination"] == "ordinary" for r in records)}
    require(report["checks"] == sum(assertion_population.values()), "Assertion population differs from declared controls/frontiers")
    return {"schema": "cybersand.m5.navigation-retirement-reduction.v1", "ok": True,
            "evidence_reduction": "PASS", "actual_assertions": report["checks"], "assertion_population": assertion_population,
            "cases": reductions, "actual_fixture_intervals": 144, "pending_navigation_refusals": 24,
            "acknowledged_scene_exits": 6, "ordinary_legacy_returns": 3, "actual_input_records": len(inputs),
            "final_selected_space_leases": 0, "owner_physical_acceptance": False,
            "scope": "Actual pending navigation and explicit whole-owner disposal; no natural-deposition or general physical equivalence claim"}


def adverse(report):
    def case(r, index=0): return r["records"][index]
    mutations = {
        "missing_case": lambda r: r["records"].pop(),
        "missing_repeated_refusal": lambda r: case(r)["refusals"].pop(),
        "f2_replaced_pending_scene": lambda r: case(r)["refusals"][1].update(original_scene_alive=False),
        "pending_scene_identity_changed": lambda r: case(r)["refusals"][1]["after"].update(scene_id="1"),
        "pending_metadata_removed": lambda r: case(r)["refusals"][1]["after"]["metadata"].update(recovery_present=False),
        "pending_lease_released": lambda r: case(r)["refusals"][1]["after"].update(leases=[]),
        "pending_native_tick_advanced": lambda r: case(r)["refusals"][1]["after"]["authority"].update(tick=26),
        "cleanup_barrier_hidden": lambda r: case(r, 4)["held"]["authority"].update(pending=False),
        "unacknowledged_native_cancel": lambda r: case(r, 4)["native_cancelled"].update(accepted=False),
        "cancelled_child_generation_changed": lambda r: case(r, 4)["ready"]["authority"]["split"]["source_retirement"]["cancelled_children"][0].update(destination_generation="999"),
        "cancelled_child_receipt_duplicated": lambda r: case(r, 4)["ready"]["authority"]["split"]["source_retirement"]["cancelled_children"].append(copy.deepcopy(case(r, 4)["ready"]["authority"]["split"]["source_retirement"]["cancelled_children"][0])),
        "owner_cancellation_receipt_changed": lambda r: case(r, 4)["exit"]["native_retirement"]["m5_micro_resource_retirement"]["resources"][-1].update(transaction="999"),
        "cancelled_source_material_lost": lambda r: case(r, 4)["ready"]["authority"]["counts"].__setitem__(43, 37),
        "frozen_cut_incomplete": lambda r: case(r, 2)["ready"]["authority"]["split"].update(phase="Frozen"),
        "native_owner_retirement_refused": lambda r: case(r)["exit"]["native_retirement"].update(accepted=False),
        "wrong_native_owner_disposed": lambda r: case(r)["exit"]["native_retirement"]["identity"].update(native_instance_id=1),
        "compact_disposal_missing": lambda r: case(r)["exit"]["native_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
        "compact_body_not_freed": lambda r: case(r)["exit"]["native_retirement"]["m5_micro_resource_retirement"]["resources"][0].update(body_freed=False),
        "wrong_resource_generation": lambda r: case(r)["exit"]["native_retirement"]["m5_micro_resource_retirement"]["resources"][0].update(destination_generation="999"),
        "helper_shapes_retained": lambda r: case(r)["exit"]["helper_diagnostics"].update(pooled_shape_references=1),
        "old_owner_survives_exit": lambda r: case(r)["observer_release"].update(owner_alive=True),
        "legacy_navigation_regression": lambda r: case(r, 1)["legacy_return"].update(ordinary_scene_alive=True),
        "final_lease_leaked": lambda r: r.update(final_leases=["1"]),
        "missing_actual_f2_input": lambda r: r["inputs"].pop(),
        "reduced_assertion_population": lambda r: r.update(checks=r["checks"] - 1),
    }
    rejected = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report); mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError, KeyError, TypeError, AssertionError, StopIteration) as error:
            rejected.append({"case": name, "refused": True, "reason": str(error)})
        else:
            raise ValueError("Adverse navigation evidence accepted: " + name)
    return rejected


def read_report(log):
    lines = Path(log).read_text(encoding="utf-8").splitlines()
    require(not any(line.lstrip().startswith(("SCRIPT ERROR:", "ERROR:", "FATAL:", "WARNING:")) for line in lines),
            "Actual navigation engine diagnostics reported")
    reports = [json.loads(line[len(MARKER):]) for line in lines if line.startswith(MARKER)]
    require(len(reports) == 1, "Exactly one actual navigation terminal required")
    return reports[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    report = read_report(args.log)
    result = reduce_report(report); result["adverse_controls"] = adverse(report)
    encoded = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output: args.output.write_text(encoded, encoding="utf-8")
    else: print(encoded, end="")


if __name__ == "__main__":
    main()
