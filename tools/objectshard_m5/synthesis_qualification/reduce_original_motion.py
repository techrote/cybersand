"""Independent 60-pair original-ID moving partial comparisons; no tolerance promotion."""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from collections import Counter
from canonical import digest_value, require
from common_register import register
from original_motion_inputs import inputs
from reduce_common_subset import physical, same_fixture
from reduce_engine import atoms, close, reduce_source_partition
from reduce_lifecycle import counts
from reduce_micro_material import coherent
from reduce_matched_contacts import (PARAMETERS, actual_full, exact_inventory, full_cohort,
                                    pose_equal, prepared, reduce_execution, schedules, terrain_geometry, tuple_payload)

MARKER = "M5_ORIGINAL_MOTION_RESULT "
PAIR_MARKER = "M5_ORIGINAL_MOTION_PAIR_RESULT "


def metrics(values, units):
    require(0 < len(values) <= 120 and all(math.isfinite(v) and v >= 0 for v in values),
            "Original moving partial comparison has invalid observed-prefix differences")
    ordered = sorted(values)
    return {"samples": len(values), "requested_samples": 120,
            "p50": ordered[max(0,math.ceil(len(values)*.50)-1)],
            "p95": ordered[max(0,math.ceil(len(values)*.95)-1)], "p99": ordered[max(0,math.ceil(len(values)*.99)-1)],
            "maximum": ordered[-1], "rms": math.sqrt(sum(v*v for v in values)/len(values)), "units": units}


def reduce_refusal(row, entry):
    """Read a genuine compact quarantine without relabelling it completion.

    Accepted prefixes retain the same full-cohort predicates as completed runs.
    The failed segment is actual uncommitted mechanics: its pose must remain
    distinct from the last authoritative native cohort, with material held and
    the raw resource subsequently disposed. No pose or clock is rolled back.
    """
    spec = entry["input"]
    same_fixture(row["input"], spec)
    require(row["input_sha256"] == entry["input_sha256"] and row["representation"] == "compact",
            "Unregistered or unsupported failure population")
    domain = prepared(row,spec)
    selected, source, space = domain["capture"], domain["source"], domain["space"]
    prefix = len(row["rows"])
    require(0 < prefix < 120 and row["failure"]["interval"] == prefix, "Refused trajectory prefix relabelled as completion")
    transfer = reduce_source_partition(row["admission"],"coherent_micro")
    require(transfer["capture"] == selected and transfer["resource"] == domain["resource"] and transfer["space"] == space,
            "Refused compact admission lacks its exact source debit and child credit")
    expected_full = dict(domain["full"])
    for atom in selected["atoms"]:
        require(expected_full.pop((source,atom["source_index"]),None) == tuple_payload(atom), "Refused compact source partition changed")
    require(len(expected_full) == 93, "Refused trajectory lost its retained parent")
    initial = row["initial"]
    initial_physical = physical(initial["physical"],selected,space=space)
    pose_equal(initial_physical["pose"]+initial_physical["velocity"],selected["proposed_pose"],"refused trajectory inherited initial motion")
    transaction = digest_value(row["admission"]["transaction"])
    terrain_resources,_ = terrain_geometry(row["initial_terrain"],spec,space)
    observations, contacts = [], Counter()
    for offset, observation in enumerate([initial]+row["rows"]):
        tick, step = domain["tick"]+offset, domain["step"]+spec["segments_per_interval"]*offset
        require(observation["tick"] == tick and observation["physics_step"] == step and
                digest_value(observation["world_identity"]) == domain["world"] and
                digest_value(observation["space_id"]) == space and digest_value(observation["target_full_id"]) == 0,
                "Refused trajectory accepted prefix changed owner or completed clocks")
        inv = exact_inventory(observation["inventory"],expected_full,selected["atoms"],domain["native"],domain["total"])
        cohort = full_cohort(observation,expected_full)
        actual_full(observation["retained_physical"],cohort[source],domain["resource"],space)
        actual = physical(observation["physical"],selected,initial_physical["resource"],space)
        slot = inv["compact"][transaction][0]
        completed = slot["observation"]
        require(slot["slot"] == 0 and digest_value(slot["completed_native_tick"]) == tick and
                digest_value(completed["physics_step"]) == step and
                digest_value(completed["completed_tick"]) == tick-(1 if offset else 0) and
                digest_value(completed["resource_id"]) == initial_physical["resource"] and
                digest_value(completed["destination_generation"]) == digest_value(row["admission"]["destination_generation"]),
                "Refused trajectory accepted prefix has stale compact authority")
        pose_equal(completed["pose"],actual["pose"]+actual["velocity"],"accepted compact prefix readback")
        category = Counter()
        for contact in observation["physical"]["contacts"]:
            contact = digest_value(contact)
            require(contact == domain["resource"] or contact in terrain_resources.values(), "Unattributed prefix contact")
            category["retained_full" if contact == domain["resource"] else "native_terrain"] += 1
        for name in ("physical","retained_physical"):
            for key in PARAMETERS:
                require(observation[name][key] == initial[name][key], "Prefix mechanical parameter changed")
        if offset:
            contacts.update(category)
            observations.append({**actual,"sleeping":observation["physical"]["sleeping"],"contacts":dict(category)})
    initial_cohort = full_cohort(initial,expected_full)
    schedules(row["initial_retained_payload"],initial_cohort[source],initial["retained_physical"],domain["tick"],domain["step"],domain["world"])
    receipt = row["failure"]["receipt"]
    native = receipt["status"]["last_native_receipt"]
    result = native["native_result"]
    require(receipt.get("accepted") is False and receipt.get("partial") is True and
            receipt.get("reason") == "native_commit_native_material_motion_refused" and
            native.get("material_effects_committed") is False and result.get("outcome") == "Quarantined" and
            result.get("detail") == "actual compact motion outside admitted envelope; time is not rolled back",
            "Unrecognised adverse trajectory outcome")
    last, final = row["rows"][-1], row["final"]
    require(final["tick"] == last["tick"] and final["physics_step"] > last["physics_step"] and
            final["physics_step"] <= last["physics_step"]+spec["segments_per_interval"] and
            digest_value(native["identity"]["physics_step"]) == final["physics_step"],
            "Rejected actual mechanical time was erased or attributed to a completed native interval")
    actual_final = physical(final["physical"],selected,initial_physical["resource"],space)
    pose_equal(result["microfragment_physical"]["pose"],actual_final["pose"]+actual_final["velocity"],"rejected actual compact resource readback")
    pose_equal(result["microfragment_observation"]["pose"],last["physical"]["pose"]+last["physical"]["velocity"],"last accepted compact observation retained")
    translation = math.dist(actual_final["pose"][:2],last["physical"]["pose"][:2])
    rotation = abs(math.remainder(actual_final["pose"][2]-last["physical"]["pose"][2],2*math.pi))
    width = selected["bounds"][2]
    radius = max(math.hypot(atom["local_index"]%width+.5,atom["local_index"]//width+.5)+math.sqrt(.5)
                 for atom in selected["atoms"])
    require(translation>4 or rotation>.25 or translation+radius*rotation>4,
            "Adverse actual observation does not exceed the unchanged mechanical motion envelope")
    inv = final["inventory"]
    require(counts(inv["world_material_counts"]) == domain["native"] and counts(inv["complete_material_counts"]) == domain["total"] and
            coherent(inv["coherent_atoms"]) == expected_full and not inv["held_atoms"] and atoms(inv["micro_atoms"]) == selected["atoms"],
            "Quarantine altered authoritative material custody")
    slots = inv["micro_slots"]
    require(len(slots) == 4 and [slot["slot"] for slot in slots] == list(range(4)) and
            slots[0]["active"] is True and slots[0]["quarantined"] is True and
            atoms(slots[0]["inventory"]) == selected["atoms"] and all(not slot["active"] and not slot["inventory"] for slot in slots[1:]),
            "Failed compact slot was freed or lost quarantine authority")
    pose_equal(slots[0]["observation"]["pose"],last["physical"]["pose"]+last["physical"]["velocity"],"quarantined authoritative pose remains last completed cohort")
    require(row["final_retained_payload"].get("accepted") is False and
            row["final_retained_payload"].get("reason") == "mechanical_interval_pending",
            "Uncommitted mechanical state masquerades as a completed full schedule observation")
    retirement = row["whole_owner_retirement"]
    disposed = retirement["m5_micro_resource_retirement"]
    require(retirement.get("ok") is True and row["raw_resources_retired"] is True and disposed["all_bodies_freed"] is True and
            len(disposed["resources"]) == 1, "Quarantined actual owner resources were not disposed")
    shutdown = disposed["resources"][0]
    require(digest_value(shutdown["resource_id"]) == initial_physical["resource"] and shutdown["body_freed"] is True and
            shutdown["natural_material_retirement"] is False and shutdown["scope"] == "explicit_whole_owner_disposal" and
            digest_value(shutdown["completed_tick"]) == last["tick"], "Quarantine disposal was relabelled natural material retirement")
    return {"case_id":row["case_id"],"representation":"compact","input_sha256":row["input_sha256"],
            "execution_disposition":"FAIL","supported_continuation_domain":"EXCEEDED_ACTUAL_MOTION_ENVELOPE",
            "requested_native_intervals":120,"native_intervals":prefix,"mechanical_segments_per_interval":spec["segments_per_interval"],
            "material_partition":"PASS","actual_geometry_and_mass":"PASS","actual_resource_shutdown":"PASS",
            "failed_interval":prefix+1,"actual_uncommitted_physics_steps":final["physics_step"]-last["physics_step"],
            "actual_translation_cells":translation,"actual_rotation_radians":rotation,
            "actual_translation_plus_rotated_radius_cells":translation+radius*rotation,
            "unchanged_motion_envelope":{"translation_cells":4,"rotation_radians":.25,"combined_cells":4},
            "refusal_detail":result["detail"],"last_accepted_pose":last["physical"]["pose"],
            "rejected_actual_pose":actual_final["pose"],"rejected_actual_velocity":actual_final["velocity"],
            "reported_contact_samples":dict(contacts),"final_full_schedule":"UNAVAILABLE_PENDING_MECHANICAL_INTERVAL"},observations,domain


def reduce_pair(records, entry):
    specification = entry["input"]
    original = json.loads(specification["original_fixture_json"])
    identifier = original["case_id"]
    selected = [row for row in records if row["case_id"] == identifier]
    pair = {row["representation"]: row for row in selected}
    require(len(selected) == 2 and set(pair) == {"full", "compact"},
            "Original moving identity lacks its two separate actual representation executions")
    contract = (120, original["segments_per_interval"], False)
    require("failure" not in pair["full"], "Unexpected full-body refusal requires its own independently admitted failure reader")
    full_result, full, full_domain = reduce_execution(pair["full"], entry, trajectory_contract=contract)
    if "failure" in pair["compact"]:
        compact_result, compact, compact_domain = reduce_refusal(pair["compact"], entry)
    else:
        compact_result, compact, compact_domain = reduce_execution(pair["compact"], entry, trajectory_contract=contract)
    full_result["execution_disposition"] = "COMPLETED"
    compact_result.setdefault("execution_disposition","COMPLETED")
    for key in ("atoms", "source_bounds", "bounds", "component_root", "mass", "parent_mass", "parent_pose", "proposed_pose"):
        same_fixture(full_domain["capture"][key], compact_domain["capture"][key])
    same_fixture(full_domain["full_atoms"], compact_domain["full_atoms"])
    for key in ("full", "native", "total", "tick", "step"):
        require(full_domain[key] == compact_domain[key], "Actual paired initial custody or time differs")
    for label in ("physical", "retained_physical"):
        a, b = (pair[representation]["initial"][label] for representation in ("full", "compact"))
        for key in PARAMETERS:
            close(a[key], b[key], "paired actual initial parameter " + label + " " + key)
        pose_equal(a["pose"]+a["velocity"], b["pose"]+b["velocity"], "paired actual initial mechanics")
    position = [math.dist(a["world_com"], b["world_com"]) for a,b in zip(full,compact)]
    rotation = [abs(math.remainder(a["pose"][2]-b["pose"][2], 2*math.pi)) for a,b in zip(full,compact)]
    velocity = [math.dist(a["velocity"][:2], b["velocity"][:2]) for a,b in zip(full,compact)]
    spin = [abs(a["velocity"][2]-b["velocity"][2]) for a,b in zip(full,compact)]
    clocks = sorted({(a["incarnation"],a["birth_tick"],a["next_due_tick"]) for a in full_domain["capture"]["atoms"]})
    require(all(value != (1,0,1) for value in clocks), "Actual lineage mismatch was silently removed")
    initial = pair["full"]["initial"]["physical"]
    observed_deviations = {
        "initial_world_com_distance_cells": math.dist(initial["world_com"], original["initial_com_world"]),
        "initial_orientation_difference_radians": abs(math.remainder(initial["pose"][2]-original["angle_rad"], 2*math.pi)),
        "initial_linear_velocity_difference_cells_s": math.dist(initial["velocity"][:2], original["velocity_cells_s"]),
        "initial_angular_velocity_difference_rad_s": abs(initial["velocity"][2]-original["omega_rad_s"]),
        "actual_initial_atom_clocks": [list(clock) for clock in clocks],
        "original_initial_atom_clocks": [[1,0,1]],
        "additional_retained_source_cells": 93,
        "completed_native_launch_intervals": 1,
        "completed_mechanical_launch_segments": 4,
        "actual_parent_pose": full_domain["capture"]["parent_pose"],
        "original_parent_com_world": original["parent_com_world"],
    }
    result = {"case_id": identifier, "fixture_sha256": specification["original_fixture_sha256"],
              "derived_input_sha256": entry["input_sha256"], "execution_disposition": "PARTIAL_COMPARISON",
              "matched_status": "NOT_RUN", "physical_disposition": "INCONCLUSIVE", "intervals": min(len(full),len(compact)),
              "requested_intervals":120,"execution_completed":len(full)==len(compact)==120,
              "physical_execution_disposition":"FAIL" if "failure" in pair["compact"] else "COMPLETED",
              "input_deviations": specification["original_input_deviations"],
              "observed_original_input_deviations": observed_deviations,
              "actual_paired_initial_preparation": "MATCHED", "actual_material_and_schedule_custody": "PASS",
              "original_motion": original["motion"], "requested_native_workers": original["native_workers"],
              "mechanical_segments_per_interval": original["segments_per_interval"],
              "position_error": metrics(position,"cells"), "orientation_error": metrics(rotation,"radians"),
              "linear_velocity_error": metrics(velocity,"cells/second"), "angular_velocity_error": metrics(spin,"radians/second"),
              "equal_exported_motion_samples": sum(all(v==0 for v in sample) for sample in zip(position,rotation,velocity,spin)),
              "sleep_disagreement_intervals": sum(a["sleeping"]!=b["sleeping"] for a,b in zip(full,compact)),
              "contact_category_disagreement_intervals": sum(a["contacts"]!=b["contacts"] for a,b in zip(full,compact)),
              "interpretation": "All differences retained. Exact source custody and actual mass readbacks do not establish general trajectory equivalence."}
    for execution in (full_result,compact_result):
        execution["original_fixture_sha256"] = specification["original_fixture_sha256"]
        execution["worker_observation_scope"] = "Native get_wave_flow_status workers_observed; not proof of every pool member participating in every phase"
    return result, [full_result,compact_result]


def validate_population(report, expected):
    require(type(report.get("ok")) is bool and isinstance(report.get("failures"),list) and
            report.get("original405_matched_execution_count") == 0,
            "Original moving partial execution lacks a terminal outcome or claims exact original matching")
    require(report.get("common_registry_sha256") == expected["common_registry_sha256"], "Original405 registry identity changed")
    same_fixture(report["original405_admission_matrix"], expected["original405_admission_matrix"])
    require(report.get("streamed_pairs") == 60,
            "Declared all-sixty moving population was dropped or replaced")


def assemble(report, expected, pairs, executions):
    validate_population(report,expected)
    require(len(pairs)==60 and len(executions)==120 and
            [pair["case_id"] for pair in pairs]==[entry["input"]["case_id"] for entry in expected["cases"]],
            "Prescribed streamed pair population changed or is out of order")
    failed = [value for value in executions if value["execution_disposition"]=="FAIL"]
    require(report["ok"] == (not failed) and report["failures"] ==
            [message for _ in failed for message in ("paired shared native and mechanical continuation",
                                                     "complete original-motion partial trajectory and disposal")],
            "Unattributed test failure or hidden adverse trajectory outcome")
    original_register = register()
    require(original_register["matched_executions"] == 0 and all(row["matched_status"] == "NOT_RUN" for row in original_register["cases"]),
            "Frozen original matched status changed")
    return {"schema": "cybersand.m5.original-motion-partial-reduction.v1", "ok": True,
            "evidence_reduction":"PASS","campaign_execution_completed":True,
            "physical_execution_disposition":"FAIL" if failed else "COMPLETED",
            "fully_completed_trajectories":120-len(failed),"refused_trajectories":len(failed),
            "fully_completed_pairs":sum(pair["execution_completed"] for pair in pairs),
            "successor_selection": expected["schema"], "case_count": 405, "partial_original_ids": 60,
            "matched_executions": 0, "physical_disposition": "INCONCLUSIVE",
            "common_registry_sha256": expected["common_registry_sha256"],
            "original_fixture_generator_blob": expected["original_fixture_generator_blob"],
            "executions": executions, "pairs": pairs,
            "requested_native_intervals":14400,"actual_native_intervals":sum(value["native_intervals"] for value in executions),
            "actual_launch_native_intervals": 120, "selection_counts": expected["selection_counts"],
            "original405_admission_matrix": expected["original405_admission_matrix"],
            "prior_fifteen_rest_comparisons": "Separate historical evidence retained unchanged; this population adds sixty nonrest identities",
            "historical_failed_trajectories_and_divergences": "PRESERVED; no new trajectory-equivalence tolerance",
            "source_runtime_custody": "EXTERNAL_EXACT_SOURCE_MANIFEST_REQUIRED",
            "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    expected = inputs()
    entry = expected["cases"][0]
    identifier = entry["input"]["case_id"]
    originals = [row for row in report["records"] if row["case_id"] == identifier]
    def record(value, representation="full"):
        return next(row for row in value if row["representation"] == representation)
    mutations = {
        "changed_original_fixture": lambda v: record(v)["input"].update(original_fixture_json="{}"),
        "changed_original_fixture_hash": lambda v: record(v)["input"].update(original_fixture_sha256="0"*64),
        "changed_registered_worker": lambda v: record(v)["input"].update(native_workers=6),
        "changed_registered_segment_count": lambda v: record(v)["input"].update(segments_per_interval=16),
        "shortened_original_duration": lambda v: record(v)["rows"].pop(),
        "hidden_launch_interval": lambda v: record(v)["preparation"].update(initial_tick=0),
        "changed_exact_cell_schedule": lambda v: record(v)["initial_target_payload"]["source"]["atoms"][0].update(birth_tick="0"),
        "lost_material_during_continuation": lambda v: record(v)["rows"][12]["inventory"]["coherent_atoms"].pop(),
        "wrong_actual_mass": lambda v: record(v)["rows"][12]["physical"].update(mass=999),
        "lost_actual_shape": lambda v: record(v,"compact")["rows"][12]["physical"]["shapes"].pop(),
        "wrong_compact_cohort": lambda v: record(v,"compact")["rows"][12]["inventory"]["micro_slots"][0]["observation"].update(physics_step="1"),
        "duplicated_completed_time": lambda v: record(v)["rows"][12].update(tick=1),
        "wrong_final_schedule_frontier": lambda v: record(v)["final_target_payload"].update(completed_tick="1"),
        "missing_actual_shutdown": lambda v: record(v,"compact")["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
        "invented_natural_retirement": lambda v: record(v,"compact")["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"][0].update(natural_material_retirement=True),
    }
    refused = []
    for label, mutate in mutations.items():
        changed = copy.deepcopy(originals)
        mutate(changed)
        try:
            reduce_pair(changed, entry)
        except (AssertionError,ValueError,KeyError,TypeError,IndexError):
            refused.append(label)
        else:
            raise ValueError("Adverse original moving evidence accepted: " + label)
    for label, mutate in {
        "relabelled_original405": lambda v: v.update(original405_matched_execution_count=60),
        "dropped_original_population": lambda v: v.update(streamed_pairs=59),
        "hidden_unsupported_original": lambda v: v.update(original405_admission_matrix=v["original405_admission_matrix"][:-1]),
    }.items():
        changed = dict(report)
        mutate(changed)
        try:
            validate_population(changed, expected)
        except (AssertionError,ValueError,KeyError,TypeError,IndexError):
            refused.append(label)
        else:
            raise ValueError("Adverse original population evidence accepted: " + label)
    return refused


def reduce_log(path, *, run_adverse=False):
    """Stream one raw engine log; resident diagnostic material stays bounded.

    A valid complete comparative campaign can include physical FAIL records.
    Caller must publish physical_execution_disposition separately from this
    reader's evidence-reduction outcome and process return code.
    """
    expected = inputs()
    pairs, executions, summaries = [], [], []
    first_records = None
    adverse_refusal_records = None
    for line in Path(path).open(encoding="utf-8"):
        require("SCRIPT ERROR" not in line and "Parse Error" not in line, "Actual engine script error cannot qualify a comparative execution")
        if line.startswith(PAIR_MARKER):
            require(len(pairs)<60,"Duplicate extra original moving pair")
            packet=json.loads(line[len(PAIR_MARKER):])
            entry=expected["cases"][len(pairs)]
            require(packet["case_id"]==entry["input"]["case_id"],"Streamed original pair identity differs")
            pair, results=reduce_pair(packet["records"],entry)
            pairs.append(pair);executions.extend(results)
            if first_records is None:first_records=packet["records"]
            if not pair["execution_completed"] and adverse_refusal_records is None:
                adverse_refusal_records=(packet["records"],entry)
        elif line.startswith(MARKER):
            summaries.append(json.loads(line[len(MARKER):]))
    require(len(summaries)==1,"Exactly one completed comparative campaign terminal is required")
    result=assemble(summaries[0],expected,pairs,executions)
    if run_adverse:
        result["adverse_controls"]=adverse({**summaries[0],"records":first_records})
        if adverse_refusal_records is not None:
            original,entry=adverse_refusal_records
            for label,mutate in {
                "hidden_quarantined_material":lambda row:row["final"]["inventory"]["micro_atoms"].pop(),
                "hidden_failed_physics_time":lambda row:row["final"].update(physics_step=row["rows"][-1]["physics_step"]),
                "fabricated_completed_schedule":lambda row:row["final_retained_payload"].update(accepted=True),
                "hidden_compact_quarantine":lambda row:row["final"]["inventory"]["micro_slots"][0].update(quarantined=False),
            }.items():
                changed=copy.deepcopy(original)
                mutate(next(row for row in changed if row["representation"]=="compact"))
                try:reduce_pair(changed,entry)
                except (AssertionError,ValueError,KeyError,TypeError,IndexError):result["adverse_controls"].append(label)
                else:raise ValueError("Adverse quarantine evidence accepted: "+label)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args()
    result = reduce_log(args.log,run_adverse=args.adverse)
    rendered = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    else:
        print(rendered,end="")


if __name__ == "__main__":
    main()
