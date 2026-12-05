#!/usr/bin/env python3
"""Independently check visible compact cancellation and exact resource recovery."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import require
from reduce_compact_ui import selection
from reduce_compact_ui_pump import material, PHASES_V1, PHASES_V2

MARKER = "M5_RENAISSANCE_COMPACT_UI_CANCEL_RESULT "
CASES = ["cancel-prepared", "cancel-reserved", "cleanup-retry", "cancel-frozen", "cancel-credited"]
CAPTURES = ["prepared-cancelled", "reserved-cancelled", "cancelled-cleanup-held",
            "cancelled-cleanup-completed", "frozen-refusal", "credited-refusal"]


def authority(row):
    return row["authority"]


def conserved(left, right):
    keys = ["tick", "physics_step", "native_instance_id", "native_scan_ok", "native_counts", "counts",
            "full", "compacts", "resources", "helper", "accounting", "pending", "split_pending"]
    require(all(left[key] == right[key] for key in keys), "Cancellation changed retained authoritative custody")


def complete(row, original, phases):
    state = authority(row["completed"])
    material(state, original)
    require(state["split"]["phase"] == "Complete" and state["pending"] is False
            and state["pumping"] is False and state["receipt"]["accepted"] is True
            and row["completed"]["cancel_disabled"] is True,
            "Retained or fresh cut did not finish actual owner acknowledgement")
    retirement = state["split"]["source_retirement"]
    require(all(retirement.get(key) is True for key in ["body_freed", "derived_shape_references_released",
            "native_material_partition_committed", "slot_released"]), "Completed recut lacks actual source retirement")
    old_resource = str(row["selected"]["source"]["observation"]["resource_id"])
    require(len(state["resources"]) == 2 and all(resource["resource_id"] != old_resource for resource in state["resources"]),
            "Completed recut retains original source resource")
    wanted = sorted(tuple(atom[key] for key in ["source_index", "material", "state_a", "state_b", "temperature",
                                               "role", "birth_tick", "next_due_tick", "incarnation"])
                    for atom in row["selected"]["source"]["inventory"] if atom != row["selected"]["target"]["atom"])
    got = sorted(tuple(atom[key] for key in ["source_index", "material", "state_a", "state_b", "temperature",
                                           "role", "birth_tick", "next_due_tick", "incarnation"])
                 for compact in state["compacts"] for atom in compact["inventory"])
    require(got == wanted, "Recovery cut changed source material beyond its one selected authored cell")
    operations = state["pipeline"]
    require([op["phase"] for op in operations] == phases and operations[0]["operation"] == "prepare"
            and all(op["operation"] == "continue" for op in operations[1:]),
            "Recovery cut omitted or added an authoritative operation frontier")
    require(all(a["process_frame"] < b["process_frame"] for a, b in zip(operations, operations[1:])),
            "Recovery cut executes more than one owner operation per process frame")
    require(all(op["tick_before"] == op["tick_after"] == original["tick"]
                and op["physics_step_before"] == op["physics_step_after"] == original["physics_step"]
                and 0 <= op["owner_elapsed_usec"] <= op["whole_elapsed_usec"]
                and op["other_main_thread_elapsed_usec"] + op["owner_elapsed_usec"] == op["whole_elapsed_usec"]
                for op in operations), "Recovery cut clocks, material boundary or operation timing differ")
    continued = authority(row["continued"])
    require(continued["tick"] == state["tick"] + 12 and continued["physics_step"] == state["physics_step"] + 48
            and continued["counts"] == state["counts"] and continued["native_counts"] == state["native_counts"]
            and continued["pending"] is False, "Recovered children did not execute all twelve continuation intervals")


def cancellation(row, phases):
    selection(row["selected"])
    before, prepared, held, first = [authority(row[key]) for key in ["before", "prepared", "held", "first_cancel"]]
    require(before["counts"][43] == 38 and before["pending"] is False
            and row["before"]["cancel_disabled"] is True, "Cancellation fixture starts in another custody domain")
    for state in [before, prepared, held, first]:
        material(state, before)
    require(prepared["split"]["phase"] == "Prepared" and prepared["pending"] is True
            and prepared["pumping"] is True and row["prepared"]["cancel_disabled"] is False,
            "Visible prepare did not expose retained cancellation")
    require(held["split"]["phase"] == row["requested_phase"] and first["pumping"] is False,
            "Cancel callback skipped its requested phase or left automatic forward work active")
    for frame in row["preparation_frames"] + row["completion_frames"]:
        require(frame["once"] == frame["twice"], "Repeated frame call advanced custody twice")
        material(frame["once"], before)
    if row["requested_phase"] in ["Prepared", "Reserved"]:
        done = authority(row["cancelled"])
        material(done, before)
        require(done["split"]["phase"] == "Cancelled" and done["split"]["material_committed"] is False
                and done["split"]["pending"] is False and done["pending"] is False
                and done["split_pending"] is False and done["receipt"]["accepted"] is True
                and row["cancelled"]["cancel_disabled"] is True,
                "Cancellation cleared the visible barrier before native and helper acknowledgement")
        require(done["resources"] == before["resources"] and done["counts"] == before["counts"]
                and done["full"] == before["full"] and done["accounting"] == before["accounting"]
                and [compact for compact in done["compacts"] if compact["active"]]
                    == [compact for compact in before["compacts"] if compact["active"]],
                "Cancellation changed original resources, material or authored sinks")
        require(all(done["helper"][key] == before["helper"][key]
                    for key in ["slots_cells_shapes", "pooled_shapes", "pooled_shape_references"]),
                "Cancelled reservations leak physical shapes or references")
        released = done["split"]["source_retirement"].get("cancelled_children", [])
        expected_ids = {resource["resource_id"] for resource in held["resources"]} - {resource["resource_id"] for resource in before["resources"]}
        require({str(child["resource_id"]) for child in released} == expected_ids
                and all(child["body_freed"] is True for child in released),
                "Native cancellation omitted or invented a reserved resource acknowledgement")
        selection(row["reselected"])
        fresh = authority(row["fresh_request"])
        require(fresh["pending"] is True and fresh["pumping"] is True and fresh["split"]["phase"] == "Prepared"
                and int(fresh["split"]["transaction"]) > int(held["split"]["transaction"]),
                "Cancelled resources were reused without a fresh transaction")
        for old in held["split"]["children"]:
            new = next(child for child in fresh["split"]["children"] if child["slot"] == old["slot"])
            require(int(new["destination_generation"]) > int(old["destination_generation"]),
                    "Cancelled child slot generation did not advance before reuse")
        if row["cleanup_retry"]:
            require(row["test_only_fault"] == {"kind":"detached_helper_owner_binding", "prior_live":True}
                    and row["native_cancelled"]["accepted"] is True,
                    "Cleanup retry did not use the registered real native-acknowledgement fault")
            require(first["split"]["phase"] == "Cancelled" and first["split"]["pending"] is False
                    and first["pending"] is True and first["split_pending"] is True
                    and first["receipt"]["accepted"] is False and first["receipt"]["pending"] is True
                    and row["first_cancel"]["cancel_disabled"] is False,
                    "Derived cleanup refusal hid retained owner custody")
            require(first == authority(row["blocked_completion"]) == authority(row["blocked_controls"])
                    == row["no_automatic_retry"]["once"] == row["no_automatic_retry"]["twice"],
                    "Cancelled cleanup was advanced, reset or retried without a new Cancel action")
            conserved(first, authority(row["restored"]))
            require(authority(row["retried_cancel"]) == done, "Explicit cleanup retry did not provide the final acknowledgement")
    else:
        require(row["requested_phase"] in ["Frozen", "Credited"] and first["pending"] is True
                and first["receipt"]["accepted"] is False and first["receipt"]["reason"] == "micro_split_cancel_after_freeze"
                and first["split"] == held["split"], "Post-freeze cancellation accepted or altered committed custody")
        conserved(first, held)
        require(first == row["no_automatic_retry"]["once"] == row["no_automatic_retry"]["twice"],
                "Refused post-freeze cancellation resumed automatically")
        resumed = authority(row["explicit_completion"])
        require(resumed["pending"] is True and resumed["pumping"] is True
                and resumed["split"] == first["split"], "Explicit Complete changed transaction instead of resuming it")
    complete(row, before, phases)


def rendering(report):
    frames = []
    for row in report["records"]:
        frames.extend(row["preparation_frames"])
        if "no_automatic_retry" in row:
            frames.append(row["no_automatic_retry"])
        frames.extend(row["completion_frames"])
    if not report.get("rendering_requested", False):
        require(not report["captures"] and report["render_checks"] == 0
                and all(frame["rendered"]["status"] == "NOT_RUN" for frame in frames),
                "Headless cancellation report contains unrequested rendering")
        return {"status":"NOT_RUN", "captures":0}
    require(report["display"] not in ["", "headless"] and report["renderer"] == "gl_compatibility"
            and report["render_checks"] > 0 and [item["case"] for item in report["captures"]] == CAPTURES,
            "Cancellation needs all six actual Compatibility capture stages")
    for capture in report["captures"]:
        observed = capture["display"]
        require(capture["saved"] is True and capture["before"] == capture["after"]
                and [capture["width"],capture["height"]] == observed["rendered_viewport_pixels"]
                and observed["logical_size"] == observed["configured_target"] == [1920,1080]
                and capture["frame_post_draw_received"] is True
                and capture["post_draw_usec"] >= capture["started_usec"]
                and capture["drawn_frames_after"] > capture["drawn_frames_before"],
                "Cancellation capture is not an unchanged completed rendered frontier")
        labels = {control["label"]:control for control in capture["controls"]}
        require({"Cancel pending cut", "Complete pending transfer", "Cut compact cell"}.issubset(labels)
                and labels["Cancel pending cut"]["disabled"] is capture["after"]["cancel_disabled"],
                "Rendered cancellation controls differ from actual pending state")
        for control in capture["controls"]:
            x,y,width,height = control["rectangle"]
            require(x>=0 and y>=0 and width>0 and height>0 and x+width<=1920 and y+height<=1080,
                    "Visible cancellation control extends beyond the logical viewport")
    for frame in frames:
        rendered = frame["rendered"]
        require(rendered["status"] == "PASS" and rendered["frame_post_draw_received"] is True
                and rendered["before"] == rendered["after"] == frame["once"]
                and rendered["post_draw_usec"] >= rendered["wait_started_usec"],
                "Cancellation continuation has no actual unchanged rendered completion")
    return {"status":"PASS", "captures":len(CAPTURES), "observed_frames":len(frames),
            "rendered_pixels":report["captures"][0]["display"]["rendered_viewport_pixels"],
            "render_checks":report["render_checks"]}


def reduce_report(report):
    schemas = {"cybersand.m5.compact-ui-cancel.actual-engine.v1":PHASES_V1,
               "cybersand.m5.compact-ui-cancel.actual-engine.v2":PHASES_V2,
               "cybersand.m5.compact-ui-cancel.actual-engine.v3":PHASES_V2}
    require(report.get("schema") in schemas
            and report["ok"] is True and not report["failures"] and report["retired"] is True,
            "Actual cancellation UI execution or owner retirement failed")
    require([row["case"] for row in report["records"]] == CASES, "Original five cancellation cases are incomplete")
    for row in report["records"]:
        cancellation(row, schemas[report["schema"]])
    if report["schema"].endswith(".v3"):
        for row in report["records"]:
            for name in ["prepared", "held", "first_cancel", "blocked_completion", "blocked_controls", "cancelled", "completed"]:
                if name not in row:
                    continue
                state = row[name]
                phase = authority(state)["split"].get("phase", "unknown")
                message = ""
                if authority(state)["split_pending"]:
                    message = ("Cut cleanup held. Retry Cancel pending cut." if phase == "Cancelled" else
                               "Cut pending at %s. Simulation and reset remain held." % phase)
                require(state["pending_message"] == message, "A refused input hides the current pending cleanup action")
    rendered = rendering(report)
    return {"schema":"cybersand.m5.compact-ui-cancel.independent.v3", "ok":True, "status":"PASS",
            "source_report_schema":report["schema"],
            "checks":report["checks"], "cases":CASES, "engine":report["engine"], "platform":report["platform"],
            "display":report["display"], "precommit_cancellation":"PASS", "cancelled_cleanup_retry":"PASS",
            "post_freeze_refusal_and_forward_completion":"PASS", "source_material_preserved":"PASS",
            "physical_resource_retirement_and_generation_reuse":"PASS", "rendered":rendered,
            "owner_physical_acceptance":"NOT_RUN",
            "scope":"Five actual visible-button cases with independent material/resource/frontier readback"}


def adverse(report):
    def row(value, index):
        return value["records"][index]
    mutations = {
        "omitted_original_case":lambda v:v["records"].pop(),
        "hidden_cancel_control":lambda v:row(v,0)["prepared"].update(cancel_disabled=True),
        "cancel_still_pumps":lambda v:authority(row(v,0)["first_cancel"]).update(pumping=True),
        "cancel_authors_away_matter":lambda v:authority(row(v,0)["cancelled"])["accounting"]["authored_destroyed"].__setitem__(43,2),
        "source_rid_replaced":lambda v:authority(row(v,1)["cancelled"])["resources"][0].update(resource_id="0"),
        "unacknowledged_child_retirement":lambda v:authority(row(v,1)["cancelled"])["split"]["source_retirement"]["cancelled_children"][0].update(body_freed=False),
        "leaked_shape_reference":lambda v:authority(row(v,1)["cancelled"])["helper"].update(pooled_shape_references=999),
        "old_transaction_reused":lambda v:authority(row(v,0)["fresh_request"])["split"].update(transaction=authority(row(v,0)["held"])["split"]["transaction"]),
        "premature_cleanup_barrier_release":lambda v:authority(row(v,2)["first_cancel"]).update(pending=False),
        "cancelled_native_reenters_forward_path":lambda v:authority(row(v,2)["blocked_completion"]).update(pumping=True),
        "cancelled_cleanup_resets_world":lambda v:authority(row(v,2)["blocked_controls"]).update(native_instance_id="0"),
        "cleanup_automatically_retried":lambda v:row(v,2)["no_automatic_retry"]["once"].update(pending=False),
        "frozen_cancel_accepted":lambda v:authority(row(v,3)["first_cancel"])["receipt"].update(accepted=True),
        "credited_matter_rolled_back":lambda v:authority(row(v,4)["first_cancel"])["split"].update(material_committed=False),
        "missing_final_retirement":lambda v:authority(row(v,4)["completed"])["split"]["source_retirement"].update(slot_released=False),
        "missing_continuation_intervals":lambda v:authority(row(v,4)["continued"]).update(tick=0),
    }
    if report["schema"].endswith(".v3"):
        mutations["hidden_cleanup_guidance"] = lambda v:row(v,2)["blocked_controls"].update(pending_message="")
    if report.get("rendering_requested", False):
        mutations.update({
            "missing_capture_stage":lambda v:v["captures"].pop(),
            "fabricated_post_draw":lambda v:v["captures"][0].update(frame_post_draw_received=False),
            "unreachable_cancel_control":lambda v:v["captures"][0]["controls"][0].update(rectangle=[1900,0,100,30]),
            "drawing_advances_material":lambda v:authority(v["captures"][0]["after"]).update(tick=999),
        })
    outcomes = []
    for name, mutation in mutations.items():
        candidate = copy.deepcopy(report)
        mutation(candidate)
        try:
            reduce_report(candidate)
        except (ValueError, KeyError, TypeError, AssertionError) as error:
            outcomes.append({"case":name, "refused":True, "reason":str(error)})
        else:
            raise ValueError("Invalid cancellation evidence accepted: " + name)
    return outcomes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    lines = args.log.read_text(encoding="utf-8").splitlines()
    require(not any(line.startswith(("SCRIPT ERROR", "ERROR:")) for line in lines), "Actual engine diagnostics reported")
    reports = [json.loads(line[len(MARKER):]) for line in lines if line.startswith(MARKER)]
    require(len(reports) == 1, "Exactly one actual terminal cancellation report required")
    result = reduce_report(reports[0])
    result["adverse_controls"] = adverse(reports[0])
    encoded = json.dumps(result, sort_keys=True, indent=2) + "\n"
    if args.output:
        args.output.write_text(encoded, encoding="utf-8")
    else:
        print(encoded, end="")


if __name__ == "__main__":
    main()
