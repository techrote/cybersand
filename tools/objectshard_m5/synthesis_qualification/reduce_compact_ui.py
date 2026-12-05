#!/usr/bin/env python3
"""Independent material and target-binding checks for actual compact UI recuts."""
from __future__ import annotations
import argparse
import copy
import json
from pathlib import Path
from canonical import integer, require

MARKER = "M5_RENAISSANCE_COMPACT_UI_RESULT "


def census(state, expected_brick, pending=False, expected_wall=2048):
    require(state["native_scan_ok"] is True and len(state["native_counts"]) == 256,
            "Complete actual native resident census required")
    counts = [integer(value, "native material count", 0, 1 << 30) for value in state["native_counts"]]
    require(len(state["full"]) == state["full_count"], "Full owner population differs")
    for body in state["full"]:
        require(all(len(body[key]) == body["width"] * body["height"] for key in
                    ["materials", "roles", "states_a", "states_b", "temperature"]), "Full payload bounds differ")
        for index, material in enumerate(body["materials"]):
            if material:
                require(material == 43 and body["roles"][index] == 1 and body["states_a"][index] == body["states_b"][index] == 0
                        and body["temperature"][index] == 200, "Authored module changed material/state")
                counts[material] += 1
    active = []
    for compact in state["compacts"]:
        if compact["active"]:
            active.append(compact)
            require(len(compact["inventory"]) <= 64 and len({atom["local_index"] for atom in compact["inventory"]})
                    == len(compact["inventory"]), "Compact inventory duplicated or exceeds ordinary capacity")
        else:
            require(not compact["inventory"], "Inactive compact retains material")
        for atom in compact["inventory"]:
            require(atom["material"] == 43 and atom["state_a"] == atom["state_b"] == 0
                    and atom["temperature"] == 200 and atom["role"] == 1, "Compact module changed material/state")
            counts[43] += 1
    expected = [0] * 256
    expected[1], expected[43] = expected_wall, expected_brick
    require(counts == state["counts"] == expected, "Native/full/compact custody does not close")
    require(len(state["physical"]) == len(active), "Actual compact resources differ from material slots")
    require(state["pending"] is pending and state["authoring_queue"] == 0, "UI hides pending custody")
    return active


def selection(row):
    source, target, inspected = row["source"], row["target"], row["inspection"]
    atom = next((atom for atom in source["inventory"] if atom["local_index"] == row["index"]), None)
    require(source["active"] is True and len(source["inventory"]) == 19 and atom is not None
            and target["observation"] == source["observation"] and target["atom"] == atom
            and target["slot"] == row["slot"] == source["slot"]
            and target["generation"] == str(source["observation"]["destination_generation"]),
            "Selected UI target is not the exact completed compact source/atom")
    require(inspected["representation"] == "compact" and inspected["local_index"] == row["index"]
            and inspected["slot"] == row["slot"] and inspected["generation"] == target["generation"]
            and inspected["payload"]["material"] == 43 and inspected["owns_material"] is False,
            "Clicked material inspector is not bound to its exact target")
    require(row["paused"] is True and row["cut_label"] == "Cut compact cell" and row["cut_disabled"] is False
            and all(row[key] is True for key in ["release_disabled", "native_release_disabled", "impulse_disabled", "component_disabled"])
            and row["heading"] == "SELECTED COMPACT MATERIAL", "Compact and full-parent actions remain ambiguous")


def reduce_report(report):
    require(report.get("ok") is True and not report["failures"] and report["retired"] is True,
            "Actual UI execution or owner retirement failed")
    require(report["recut_status"] == "PASS", "Actual new-backend compact recut did not execute")
    r = report["record"]
    expected_counts = {"before": 0, "authored": 39, "after_refusals": 39, "promoted": 39, "cut_full": 38,
                       "before_full_action_refusals": 38, "after_full_action_refusals": 38,
                       "before_stale": 38, "after_stale": 38, "before_recut": 38, "after_recut": 37, "continued": 37}
    for name, expected in expected_counts.items():
        census(r[name], expected)
    require(r["authored"] == r["after_refusals"] and r["occupied_refusal"] == {"accepted": False, "reason": "recut_module_destination_occupied"}
            and r["edge_refusal"] == {"accepted": False, "reason": "recut_module_outside_world"},
            "Occupied or out-of-World module stamp performed writes")
    require(len(r["queued"]) == 39 and all(item["material"] == 43 and item["expected_material"] == 0 for item in r["queued"]),
            "Stamp population or native precondition changed")
    require(r["before"]["full_count"] == 0 and r["promoted"]["full_count"] == 1
            and r["transfer"].get("accepted") is True and r["transfer"]["phase"] == "Complete",
            "Ordinary authoring/promotion/compact transfer did not complete")
    selection(r["selected"])
    selection(r["reselected"])
    require(r["before_full_action_refusals"] == r["after_full_action_refusals"]
            and r["route_refusal"] == r["inspect_refusal"] == {"accepted": False, "reason": "selected_target_is_compact"},
            "Full-parent controls mutate another owner behind a compact target")
    require(r["before_stale"] == r["after_stale"] and r["stale_receipt"]["accepted"] is False
            and r["stale_receipt"]["reason"] == "micro_split_stale_selection"
            and r["reselected"]["target"]["observation"] != r["selected"]["target"]["observation"],
            "Stale compact click was accepted or silently refreshed")
    return recut_result(report, r)


def recut_result(report, r):
    receipt = r["cut_receipt"]
    require(receipt["accepted"] is True and receipt["phase"] == "Complete" and receipt["pending"] is False
            and receipt["material_committed"] is True, "Actual compact cut did not finish its ownership transaction")
    require(all(receipt["source_retirement"][key] is True for key in
                ["body_freed", "derived_shape_references_released", "native_material_partition_committed", "slot_released"]),
            "Actual compact retirement acknowledgement is incomplete")
    before, after = r["before_recut"], r["after_recut"]
    children = [row for row in after["compacts"] if row["active"]]
    require(before["tick"] == after["tick"] and before["physics_step"] == after["physics_step"]
            and before["native_instance_id"] == after["native_instance_id"]
            and before["native_counts"] == after["native_counts"] and before["full"] == after["full"]
            and len(children) == 2 and [len(child["inventory"]) for child in children] == [9, 9],
            "Recut changed unaffected material/time or did not create two exact nine-cell children")
    old_rid = r["reselected"]["source"]["observation"]["resource_id"]
    require(all(str(row["resource_id"]) != str(old_rid) for row in after["physical"])
            and not after["compacts"][r["reselected"]["slot"]]["active"], "Original compact resource/slot still appears active")
    require(before["accounting"]["authored_destroyed"][43] == 1 and after["accounting"]["authored_destroyed"][43] == 2,
            "The removed neck cell is not an exact attributed authored sink")
    require(r["continued"]["tick"] == after["tick"] + 12 and r["continued"]["physics_step"] == after["physics_step"] + 48,
            "Both children did not continue through all 12 original requested intervals")
    require(r["retired_selection"]["target"]["retired"] is True and r["retired_selection"]["cut_disabled"] is True
            and r["retired_selection"]["cut_label"] == "Cut compact cell", "Completed cut silently retargeted another owner")
    restored = r["full_selection_restored"]
    require(not restored["target"] and restored["cut_label"] == "Cut selected"
            and all(restored[key] is False for key in ["cut_disabled", "release_disabled", "impulse_disabled"]),
            "Explicit full-body selection did not restore its controls")
    pending_control(r["pending_control"])
    return {"schema": "cybersand.m5.compact-ui.independent.v1", "ok": True, "status": "PASS",
            "checks": report["checks"], "engine": report["engine"], "platform": report["platform"],
            "authored_cells": 39, "full_cut_sink": 1, "compact_cut_sink": 1, "compact_children": [9, 9],
            "stale_selection": "PASS", "unaffected_material_and_time": "PASS",
            "explicit_pending_completion": "PASS",
            "scope": "Actual laboratory handlers and target binding; native recut mechanics and OS gestures qualify separately"}


def pending_control(row):
    census(row["before"], 0)
    selection(row["selected"])
    census(row["held"], 38, pending=True)
    census(row["completed"], 37)
    prepared, completed = row["prepared_receipt"], row["completed_receipt"]
    require(prepared["accepted"] is True and prepared["pending"] is True and prepared["phase"] == "Prepared"
            and prepared["material_committed"] is False and row["held_ui"]["paused"] is True
            and row["held_ui"]["cut_disabled"] is True, "Prepared transaction is not visibly retained")
    require(row["held"] == row["after_blocked_controls"], "Pending controls resume time, replace the World or implicitly advance custody")
    require(completed["accepted"] is True and completed["phase"] == "Complete" and completed["pending"] is False
            and completed["transaction"] == prepared["transaction"]
            and all(row["held"][key] == row["completed"][key] for key in
                    ["tick", "physics_step", "native_instance_id", "native_counts", "full"])
            and row["completed_ui"]["paused"] is True and row["completed_ui"]["target"]["retired"] is True
            and row["completed_ui"]["cut_disabled"] is True,
            "Explicit completion switches transaction, changes unaffected matter or resumes simulation")


def adverse(report):
    mutations = {
        "missing_actual_backend": lambda r: r.update(recut_status="UNSUPPORTED"),
        "native_custody_lost": lambda r: r["record"]["after_recut"]["native_counts"].__setitem__(1, 0),
        "stale_click_accepted": lambda r: r["record"]["stale_receipt"].update(accepted=True),
        "source_atom_replaced": lambda r: r["record"]["selected"]["target"]["atom"].update(material=1),
        "source_observation_replaced": lambda r: r["record"]["selected"]["target"]["observation"].update(resource_id="0"),
        "hidden_full_action": lambda r: r["record"]["selected"].update(impulse_disabled=False),
        "pending_custody_hidden": lambda r: r["record"]["cut_receipt"].update(pending=True),
        "unattributed_erasure": lambda r: r["record"]["after_recut"]["accounting"]["authored_destroyed"].__setitem__(43, 1),
        "implicit_retarget": lambda r: r["record"]["retired_selection"].update(cut_disabled=False),
        "partial_continuation": lambda r: r["record"]["continued"].update(tick=1),
        "missing_source_retirement": lambda r: r["record"]["cut_receipt"]["source_retirement"].update(body_freed=False),
        "pending_auto_resumed": lambda r: r["record"]["pending_control"]["after_blocked_controls"].update(tick=1),
        "pending_wrong_transaction": lambda r: r["record"]["pending_control"]["completed_receipt"].update(transaction="999"),
        "pending_completion_resumed_time": lambda r: r["record"]["pending_control"]["completed_ui"].update(paused=False),
    }
    result = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError, KeyError, TypeError, AssertionError) as error:
            result.append({"case": name, "refused": True, "reason": str(error)})
        else:
            raise ValueError("Adverse compact UI evidence accepted: " + name)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    lines = args.log.read_text(encoding="utf-8").splitlines()
    require(not any(line.startswith(("SCRIPT ERROR", "ERROR:")) for line in lines), "Actual engine reported runtime diagnostics")
    reports = [json.loads(line[len(MARKER):]) for line in lines if line.startswith(MARKER)]
    require(len(reports) == 1, "Exactly one actual compact UI terminal report required")
    result = reduce_report(reports[0])
    result["adverse_controls"] = adverse(reports[0])
    encoded = json.dumps(result, sort_keys=True, indent=2) + "\n"
    if args.output:
        args.output.write_text(encoded, encoding="utf-8")
    else:
        print(encoded, end="")


if __name__ == "__main__":
    main()
