#!/usr/bin/env python3
"""Independently reduce actual bounded compact Cut button operations."""
from __future__ import annotations
import argparse
import copy
import json
import statistics
from pathlib import Path
from canonical import integer, require
from reduce_compact_ui import selection

MARKER = "M5_RENAISSANCE_COMPACT_UI_PUMP_RESULT "
PHASES_V1 = ["Prepared", "Prepared", "Reserved", "Frozen", "Installed", "Credited",
             "ResourceRetired", "Complete", "Complete"]
PHASES_V2 = ["Prepared", "Prepared", "Reserved", "Frozen", "Frozen", "Frozen", "Installed", "Credited",
             "ResourceRetired", "Complete", "Complete"]
DEFERRED = "micro_split_forward_completion_deferred"
CAPTURES = ["ordinary-prepared", "ordinary-frozen", "ordinary-completed", "fault-held", "retry-completed"]


def material(state, original):
    require(state["native_scan_ok"] is True and len(state["native_counts"]) == 256,
            "Complete actual native census required")
    require(all(state[key] == original[key] for key in ["tick", "physics_step", "native_instance_id", "native_counts", "full"]),
            "Pending cut advances time or changes unaffected material")
    counts = [integer(value, "native count", 0, 1 << 30) for value in state["native_counts"]]
    require(len(state["full"]) == 1, "Unaffected full half missing")
    for full in state["full"]:
        size = full["width"] * full["height"]
        require(all(len(full[key]) == size for key in ["materials", "roles", "states_a", "states_b", "temperature"]),
                "Full payload dimensions differ")
        for index, value in enumerate(full["materials"]):
            if value:
                require(value == 43 and full["roles"][index] == 1 and full["states_a"][index] == full["states_b"][index] == 0
                        and full["temperature"][index] == 200, "Full material payload changed")
                counts[value] += 1
    active = []
    for compact in state["compacts"]:
        require(compact["active"] or not compact["inventory"], "Inactive compact retains matter")
        if compact["active"]:
            active.append(compact)
        require(len({atom["local_index"] for atom in compact["inventory"]}) == len(compact["inventory"]),
                "Compact local geometry duplicates material")
        for atom in compact["inventory"]:
            require(atom["material"] == 43 and atom["role"] == 1 and atom["temperature"] == 200
                    and atom["state_a"] == atom["state_b"] == 0, "Compact payload changed")
            counts[43] += 1
    credited = state["split"].get("material_committed", False)
    expected = [0] * 256
    expected[1], expected[43] = 2048, 37 if credited else 38
    require(counts == state["counts"] == expected and state["accounting"]["authored_destroyed"][43] == (2 if credited else 1),
            "Exact pending material/authoring ledger does not close")
    require(sorted(len(c["inventory"]) for c in active) == ([9, 9] if credited else [19]),
            "Wrong authoritative compact partition")
    require(state["paused"] is True and state["pending"] is state["split_pending"], "Owner barrier hidden")
    resources = state["resources"]
    require(len({r["resource_id"] for r in resources}) == len(resources) and len(resources) <= 3,
            "Physical helper resources duplicated or unbounded")
    require(state["helper"]["authoritative_material_cells"] == 0, "Physical helper claims material authority")
    for raw in resources:
        if "retirement" in raw:
            require(raw["retirement"]["body_freed"] is True and raw["resource_id"] == str(raw["retirement"]["resource_id"]),
                    "Freed source lacks its exact acknowledgement")
        else:
            actual = raw["actual"]
            require(actual["mass"] in [9, 19] and actual["shape_count"] > 0,
                    "Reserved or installed physical child has wrong mass/geometry")
            frozen_source = (state["split"]["phase"] in ["Frozen", "Installed", "Credited"]
                             and raw["resource_id"] == str(state["split"]["source"]["resource_id"]))
            expected_space = str(state["helper"]["space_id"]) if raw["installed"] and not frozen_source else "0"
            require(actual["space"] == expected_space, "Actual source freeze or child installation differs from its custody phase")
    return active


def timeline(row, fault, phases):
    operations = row["completed"]["pipeline"]
    expected = phases.copy()
    if fault:
        expected.insert(3, "Reserved")
    require([r["phase"] for r in operations] == expected, "Bounded stage population or final owner acknowledgement changed")
    require(operations[0]["operation"] == "prepare" and all(r["operation"] == "continue" for r in operations[1:]),
            "Visible Cut preparation/continuation sequence changed")
    frames = [integer(r["process_frame"], "process frame", 0, 1 << 50) for r in operations]
    require(all(a < b for a, b in zip(frames, frames[1:])), "More than one bounded owner call ran in a process frame")
    transaction = row["prepared"]["split"]["transaction"]
    origin = operations[0]["started_usec"]
    for index, op in enumerate(operations):
        started = integer(op["started_usec"], "start", 0, 1 << 60)
        finished = integer(op["finished_usec"], "end", started, 1 << 60)
        elapsed = integer(op["whole_elapsed_usec"], "whole", 0, 1 << 60)
        owner = integer(op["owner_elapsed_usec"], "owner", 0, elapsed)
        require(finished-started == elapsed and op["other_main_thread_elapsed_usec"] == elapsed-owner
                and op["elapsed_since_request_usec"] == finished-origin, "Timing scopes do not close exactly")
        require(index == 0 or started >= operations[index-1]["finished_usec"], "Owner calls overlap")
        require(op["tick_before"] == op["tick_after"] == row["before"]["tick"]
                and op["physics_step_before"] == op["physics_step_after"] == row["before"]["physics_step"]
                and str(op["transaction"]) == str(transaction), "Staged call advances simulation or changes transaction")
        require(op["owner_pending"] is (index < len(operations)-1), "Final native phase was mistaken for owner acknowledgement")
        if index in [0, len(operations)-1]:
            require(op["accepted"] is True and op["deferred"] is False and op["reason"] == "", "Preparation/final acknowledgement failed")
        elif fault and index == 3:
            require(op["accepted"] is False and op["deferred"] is False and op["reason"] == "micro_split_pre_freeze_source_readback",
                    "Deliberate source mismatch was not retained as an actual refusal")
        else:
            require(op["accepted"] is False and op["deferred"] is True and op["reason"] == DEFERRED,
                    "Unexpected stage refusal was treated as forward progress")
    return operations


def reduce_case(row, fault, phases):
    selection(row["selected"])
    before, prepared, after = row["before"], row["prepared"], row["completed"]
    require(before["pending"] is False and not before["pipeline"] and prepared == row["blocked"]
            and prepared["pumping"] is True and prepared["pending"] is True and prepared["cut_disabled"] is True
            and prepared["split"]["phase"] == "Prepared", "Actual visible Cut or time/reset fence failed")
    states = [before, prepared, row["blocked"]]
    require(1 <= len(row["frames"]) <= 12, "Bounded frame population missing")
    for frame in row["frames"] + row.get("fault_frames", []):
        require(frame["once"] == frame["twice"], "Repeated same-frame pump mutated custody")
        states.extend([frame["once"], frame["twice"]])
    if fault:
        require(1 <= len(row["fault_frames"]) <= 6, "Actual failed forward frontier missing")
        failed, restored, retry = row["faulted"], row["restored"], row["explicit_retry"]
        require(failed["pumping"] is False and failed["pending"] is True
                and failed["receipt"]["reason"] == "micro_split_pre_freeze_source_readback"
                and failed["split"]["phase"] == "Reserved", "Fault did not stop scheduled work with retained custody")
        require(restored == row["no_automatic_retry"]["once"] == row["no_automatic_retry"]["twice"],
                "Restored source was retried without explicit Complete")
        require(retry["pending"] is True and retry["pumping"] is True and retry["pipeline"] == restored["pipeline"]
                and retry["split"] == restored["split"], "Explicit retry changes custody or pumps in its own request frame")
        injected = row["test_only_fault"]
        for value, expected in [(failed, injected["injected"]), (restored, injected["prior"])]:
            source = next(r for r in value["resources"] if r["resource_id"] == injected["resource_id"])
            require(source["actual"]["velocity"][:2] == expected, "Test-only physical mismatch/restoration not observed exactly")
        states.extend([failed, restored, retry])
    for state in states + [after]:
        material(state, before)
    operations = timeline(row, fault, phases)
    active = [c for c in after["compacts"] if c["active"]]
    require(after["pending"] is False and after["pumping"] is False and after["target"]["retired"] is True
            and after["cut_disabled"] is True and after["receipt"]["accepted"] is True,
            "Completed cut silently resumes or retargets another owner")
    retirement = after["split"]["source_retirement"]
    require(all(retirement[k] is True for k in ["body_freed", "derived_shape_references_released", "native_material_partition_committed", "slot_released"])
            and after["helper"]["pooled_shape_references"] == 2 and len(after["resources"]) == 2,
            "Exact source resource retirement/shape reuse did not complete")
    source = row["selected"]["source"]
    removed = row["selected"]["target"]["atom"]
    keys = ["source_index", "material", "state_a", "state_b", "temperature", "role", "birth_tick", "next_due_tick", "incarnation"]
    expected_atoms = sorted(tuple(a[k] for k in keys) for a in source["inventory"] if a != removed)
    actual_atoms = sorted(tuple(a[k] for k in keys) for c in active for a in c["inventory"])
    require(actual_atoms == expected_atoms and all(r["resource_id"] != str(source["observation"]["resource_id"]) for r in after["resources"]),
            "Exact selected-cell partition or original RID retirement failed")
    continued = row["continued"]
    require(continued["tick"] == after["tick"]+12 and continued["physics_step"] == after["physics_step"]+48
            and continued["counts"] == after["counts"] and continued["native_counts"] == after["native_counts"]
            and continued["pending"] is False, "Actual children did not continue through all twelve intervals")
    return operations


def reduce_report(report):
    require(report["ok"] is True and not report["failures"] and report["retired"] is True, "Actual staged UI execution failed")
    schemas = {"cybersand.m5.compact-ui-pump.actual-engine.v1":PHASES_V1,
               "cybersand.m5.compact-ui-pump.actual-engine.v2":PHASES_V2}
    require(report.get("schema") in schemas, "Unregistered compact operation budget contract")
    phases = schemas[report["schema"]]
    rows = report["records"]
    require([r["case"] for r in rows] == ["ordinary-visible-cut", "explicit-retry-after-source-mutation"], "Original two cases missing")
    operations = reduce_case(rows[0], False, phases) + reduce_case(rows[1], True, phases)
    summary = {}
    for key in ["owner_elapsed_usec", "other_main_thread_elapsed_usec", "whole_elapsed_usec"]:
        values = [op[key] for op in operations]
        summary[key] = {"population": len(values), "p50": statistics.median(values), "maximum": max(values)}
    rendered = rendering(report)
    return {"schema":"cybersand.m5.compact-ui-pump.independent.v2" if phases is PHASES_V2 else "cybersand.m5.compact-ui-pump.independent.v1", "ok":True, "status":"PASS",
            "source_report_schema":report["schema"], "ordinary_operation_frontiers":len(phases),
            "checks":report["checks"], "engine":report["engine"], "platform":report["platform"], "display":report["display"],
            "bounded_owner_calls":len(operations), "exact_material_custody":"PASS", "pending_time_and_reset_fence":"PASS",
            "explicit_retry_after_actual_fault":"PASS", "per_call_wall_time_usec":summary,
            "request_elapsed_usec":[r["completed"]["pipeline"][-1]["elapsed_since_request_usec"] for r in rows],
            "rendered_frame_completion":rendered["status"], "rendered":rendered,
            "owner_machine_responsiveness":"NOT_RUN", "scope":"Two actual process-frame cases; timings are exploratory wall observations without a matched performance baseline"}


def rendering(report):
    rows = report["records"]
    frames = rows[0]["frames"] + rows[1].get("fault_frames", []) + [rows[1]["no_automatic_retry"]] + rows[1]["frames"]
    if not report.get("rendering_requested", False):
        require(not report.get("captures", []) and report.get("render_checks", 0)==0
                and all(frame.get("rendered", {}).get("status", "NOT_RUN")=="NOT_RUN" for frame in frames),
                "Unrequested rendering acquired partial evidence")
        return {"status":"NOT_RUN", "captures":0, "observed_frames":0}
    require(report["display"] not in ["", "headless"] and report["renderer"]=="gl_compatibility"
            and report["render_checks"]>0, "Actual Compatibility render process required")
    require([item["case"] for item in report["captures"]]==CAPTURES, "All five exact rendered UI stages required")
    expected = [rows[0]["blocked"], next(f["once"] for f in rows[0]["frames"] if f["once"]["split"]["phase"]=="Frozen"),
                rows[0]["completed"], rows[1]["faulted"], rows[1]["completed"]]
    display = report["captures"][0]["display"]
    dimensions = display["rendered_viewport_pixels"]
    require(display["configured_target"]==[1920,1080] and display["logical_size"]==[1920,1080]
            and len(dimensions)==2 and all(type(v) is int and v>0 for v in dimensions)
            and all(dimensions[i]<=display["window_pixels"][i] for i in range(2)), "Rendered pixels differ from actual display")
    for item, state in zip(report["captures"], expected):
        require(item["saved"] is True and item["before"]==item["after"]==state and item["zoom"]==4
                and [item["width"],item["height"]]==dimensions and item["display"]==display,
                "Capture altered authority or differs from exact selected stage/display")
        require(item["frame_post_draw_received"] is True and item["post_draw_usec"]>=item["started_usec"]
                and item["started_usec"]>=state["pipeline"][-1]["finished_usec"]
                and item["drawn_frames_after"]>item["drawn_frames_before"], "Capture lacks an actual completed render boundary")
        require(item["cut_label"]=="Cut compact cell" and item["cut_disabled"] is True
                and item["complete_label"]=="Complete pending transfer" and item["complete_disabled"] is False,
                "Rendered pending/completed compact actions are ambiguous")
        labels = {control["label"] for control in item["controls"]}
        require({"Cut compact cell", "Complete pending transfer", "Resume", "Single interval"}.issubset(labels),
                "Required visible controls missing from capture")
        for control in item["controls"]:
            x,y,width,height = control["rectangle"]
            require(x>=0 and y>=0 and width>0 and height>0 and x+width<=1920 and y+height<=1080,
                    "Actual visible control lies outside the logical viewport")
    rendered = [frame["rendered"] for frame in frames]
    seen = set()
    waits = []
    for frame, observed in zip(frames,rendered):
        require(observed["status"]=="PASS" and observed["frame_post_draw_received"] is True
                and observed["before"]==observed["after"]==frame["once"] and observed["display"]==display,
                "Rendered bounded operation changed the owner frontier")
        require(observed["post_draw_usec"]>=observed["wait_started_usec"]
                and observed["drawn_frames_after"]>=observed["drawn_frames_before"]
                and observed["completed_process_frame"]>=observed["process_frame"], "Rendered clocks reverse")
        op = frame["once"]["pipeline"][-1]
        require(observed["wait_started_usec"]>=op["finished_usec"], "Rendered completion predates its bounded owner call")
        if op["operation"]=="continue" and op["process_frame"]==observed["process_frame"]:
            seen.add((frame["once"]["native_instance_id"], op["process_frame"]))
        waits.append(observed["post_draw_usec"]-observed["wait_started_usec"])
    require(all(a["post_draw_usec"]<b["post_draw_usec"] and a["drawn_frames_after"]<b["drawn_frames_after"]
                for a,b in zip(rendered,rendered[1:])), "Actual distinct post-draw frames are missing or reordered")
    expected_operations = {(row["before"]["native_instance_id"],op["process_frame"])
                           for row in rows for op in row["completed"]["pipeline"] if op["operation"]=="continue"}
    require(seen==expected_operations, "A bounded continuation lacks its actual rendered completion")
    return {"status":"PASS", "captures":len(CAPTURES), "observed_frames":len(rendered),
            "bounded_continuations_rendered":len(seen), "rendered_pixels":dimensions,
            "target_resolution_exercised":dimensions==[1920,1080], "render_checks":report["render_checks"],
            "wait_to_post_draw_usec":{"count":len(waits),"p50":statistics.median(waits),"maximum":max(waits)},
            "boundary":"RenderingServer.frame_post_draw; no GPU fence or physical display scanout"}


def adverse(report):
    mutations = {
        "same_frame_double_owner_call":lambda r:r["records"][0]["completed"]["pipeline"][2].update(process_frame=1),
        "hidden_time_advance":lambda r:r["records"][0]["frames"][2]["once"].update(tick=999),
        "missing_owner_acknowledgement":lambda r:r["records"][0]["completed"]["pipeline"].pop(),
        "invented_owner_time":lambda r:r["records"][0]["completed"]["pipeline"][1].update(owner_elapsed_usec=1<<60),
        "hidden_pending_native_complete":lambda r:r["records"][0]["completed"]["pipeline"][-2].update(owner_pending=False),
        "reset_replaces_world":lambda r:r["records"][0]["blocked"].update(native_instance_id="0"),
        "helper_claims_material":lambda r:r["records"][0]["completed"]["helper"].update(authoritative_material_cells=18),
        "native_material_lost":lambda r:r["records"][0]["completed"]["native_counts"].__setitem__(1,0),
        "bad_child_mass":lambda r:r["records"][0]["completed"]["resources"][0]["actual"].update(mass=10),
        "missing_exact_retirement":lambda r:r["records"][0]["completed"]["split"]["source_retirement"].update(body_freed=False),
        "unattributed_erasure":lambda r:r["records"][0]["completed"]["accounting"]["authored_destroyed"].__setitem__(43,1),
        "fault_is_silently_retried":lambda r:r["records"][1]["faulted"].update(pumping=True),
        "no_failed_frontier":lambda r:r["records"][1].update(fault_frames=[]),
        "automatic_retry_after_restore":lambda r:r["records"][1]["no_automatic_retry"]["once"].update(pumping=True),
        "fake_fault_restoration":lambda r:r["records"][1]["test_only_fault"].update(prior=[0,0]),
        "partial_child_continuation":lambda r:r["records"][0]["continued"].update(physics_step=0),
    }
    if report.get("rendering_requested",False):
        mutations.update({
            "missing_rendered_stage":lambda r:r["captures"].pop(),
            "unobserved_post_draw":lambda r:r["records"][0]["frames"][0]["rendered"].update(frame_post_draw_received=False),
            "altered_capture_custody":lambda r:r["captures"][0]["after"].update(tick=999),
            "invented_capture_pixels":lambda r:r["captures"][0].update(width=999),
            "hidden_complete_button":lambda r:r["captures"][0].update(complete_disabled=True),
            "unreachable_rendered_control":lambda r:r["captures"][0]["controls"][0].update(rectangle=[1900,0,100,30]),
            "incomplete_drawn_frame":lambda r:r["captures"][0].update(drawn_frames_after=0),
        })
    outcomes = []
    for name, mutate in mutations.items():
        value = copy.deepcopy(report)
        mutate(value)
        try:
            reduce_report(value)
        except (ValueError, KeyError, TypeError, AssertionError) as error:
            outcomes.append({"case":name,"refused":True,"reason":str(error)})
        else:
            raise ValueError("Adverse staged UI evidence accepted: "+name)
    return outcomes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    lines = args.log.read_text(encoding="utf-8").splitlines()
    require(not any(line.startswith(("SCRIPT ERROR", "ERROR:")) for line in lines), "Actual engine diagnostics reported")
    reports = [json.loads(line[len(MARKER):]) for line in lines if line.startswith(MARKER)]
    require(len(reports)==1, "Exactly one actual terminal staged UI report required")
    result = reduce_report(reports[0])
    result["adverse_controls"] = adverse(reports[0])
    encoded = json.dumps(result,sort_keys=True,indent=2)+"\n"
    if args.output:
        args.output.write_text(encoded,encoding="utf-8")
    else:
        print(encoded,end="")


if __name__=="__main__":
    main()
