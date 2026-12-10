#!/usr/bin/env python3
"""Adverse value-join controls for the separate paused-Step reader.

This does not replace the immutable original cadence reader/adversaries. It
mutates only in-memory copies of new companion observations. Repeated fields
are changed together when necessary to challenge the actual semantic join.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path


READER = Path(__file__).with_name("scheduler_read_step_boundaries.py")
spec = importlib.util.spec_from_file_location("paused_step_reader", READER)
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def set_path(document, path, value):
    at = document
    for key in path[:-1]:
        at = at[key]
    at[path[-1]] = value


def change(path, value):
    return lambda document: set_path(document, path, value)


def publication(document, phase, row, key, value):
    document["phases"][phase]["rows"][row]["publication"][key] = copy.deepcopy(value)
    document["phases"][phase]["publications"]["rows"][row][key] = copy.deepcopy(value)


def pub(phase, row, key, value):
    return lambda document: publication(document, phase, row, key, value)


def observation(document, phase, row, key, value):
    rows = document["phases"][phase]["rows"]
    rows[row]["observed"][key] = copy.deepcopy(value)
    if row+1 < len(rows):
        rows[row+1]["before"][key] = copy.deepcopy(value)


def obs(phase, row, key, value):
    return lambda document: observation(document, phase, row, key, value)


def native(document, phase=0, row=0):
    return [event for event in document["phases"][phase]["trace"]["events"]
            if event.get("kind") == "native_tick"][row]


def trace(key, value, phase=0, row=0):
    return lambda document: native(document, phase, row).__setitem__(key, value)


def combined(*changes):
    def apply(document):
        for mutate in changes:
            mutate(document)
    return apply


def accounting_samples(document):
    return [phase[boundary][name] for phase in document["phases"]
            for boundary in ("initial_physical", "final_physical")
            for name in ("owner_cpu_before", "owner_cpu_after")]


def additive_controls(fixtures, reference_identity):
    """Synthetic value controls only; these are never new application runs."""
    positives = []
    rejected = []

    def positive(label, document):
        result = reader.validate(document, document["source_revision"])
        assert result["actual_work_identity_sha256"] == reference_identity
        positives.append(label)
        return document

    def reject(label, document, mutate, reason):
        changed = copy.deepcopy(document)
        mutate(changed)
        try:
            reader.validate(changed, changed["source_revision"])
        except (ValueError, KeyError) as error:
            if reason not in str(error):
                raise AssertionError(label+": wrong rejection: "+str(error)) from error
            rejected.append({"label": label, "reason": str(error)})
        else:
            raise AssertionError(label+": adverse additive value accepted")

    linux = copy.deepcopy(fixtures["reference"])
    for sample in accounting_samples(linux):
        sample.update(schema="cybersand.native-owner-thread-accounting.v2", qpc_valid=False,
                      qpc_frequency=0, qpc_before=0, qpc_after=0, clock_godot_usec=0)
    positive("linux_v2_explicit_qpc_unavailable", linux)
    windows = copy.deepcopy(linux)
    windows.update(platform="Windows", display_server="headless")
    for sample in accounting_samples(windows):
        time = sample["observed_godot_usec"]
        sample.update(method="GetThreadTimes", qpc_valid=True, qpc_frequency=10_000_000,
                      qpc_before=1_000_000_000+10*time-2, qpc_after=1_000_000_000+10*time+2,
                      clock_godot_usec=time)
    positive("windows_v2_four_consistent_clock_brackets_per_phase", windows)
    unavailable = copy.deepcopy(windows)
    for sample in accounting_samples(unavailable):
        sample.update(qpc_valid=False, qpc_frequency=0, qpc_before=0, qpc_after=0, clock_godot_usec=0)
    positive("windows_v2_explicit_qpc_unavailable", unavailable)
    start = ["phases", 0, "initial_physical", "owner_cpu_before"]
    end = ["phases", 0, "final_physical", "owner_cpu_after"]
    for key, value, reason in (
        ("qpc_valid", 1, "Invalid paired QPC availability"),
        ("qpc_frequency", True, "Invalid integer"),
        ("qpc_frequency", 10_000_000.0, "Invalid integer"),
        ("qpc_frequency", 0, "Invalid paired QPC/Godot witness"),
        ("qpc_before", -1, "Invalid integer"),
        ("qpc_after", 1, "Invalid paired QPC/Godot witness"),
        ("clock_godot_usec", windows["phases"][0]["initial_physical"]["owner_cpu_before"]["observed_godot_usec"]+1,
         "Invalid paired QPC/Godot witness"),
        ("schema", "cybersand.native-owner-thread-accounting.v3", "CPU accounting schema changed"),
        ("schema", "cybersand.native-owner-thread-accounting.v1", "CPU accounting schema changed"),
    ):
        reject("v2_"+key+"_"+str(value), windows, change(start+[key], value), reason)
    reject("v2_frequency_changed", windows, change(end+["qpc_frequency"], 10_000_001),
           "Paired QPC frequency or order changed")
    reject("v2_no_shared_origin", windows,
           change(end+["clock_godot_usec"], windows["phases"][0]["final_physical"]["owner_cpu_after"]["clock_godot_usec"]-100_000),
           "Paired QPC/Godot observations have no common origin")
    reject("v2_qpc_time_regressed", windows,
           combined(change(end+["qpc_before"], 10), change(end+["qpc_after"], 11)),
           "Paired QPC frequency or order changed")
    reject("v2_unavailable_has_values", unavailable, change(start+["qpc_before"], 1),
           "Unavailable paired QPC witness fabricated values")
    reject("v2_availability_changed", windows,
           lambda d: accounting_samples(d)[0].update(qpc_valid=False, qpc_frequency=0,
                       qpc_before=0, qpc_after=0, clock_godot_usec=0),
           "Paired QPC availability changed")
    reject("v2_false_linux_qpc_claim", linux,
           lambda d: accounting_samples(d)[0].update(qpc_valid=True, qpc_frequency=10_000_000,
                       qpc_before=1, qpc_after=2, clock_godot_usec=1),
           "Invalid paired QPC/Godot witness")
    reject("v2_downgrade_retains_clock_fields", windows,
           lambda d: [sample.update(schema="cybersand.native-owner-thread-accounting.v1")
                      for sample in accounting_samples(d)],
           "V1 CPU accounting includes unvalidated v2 clock fields")

    # A 500 kHz QPC can produce only even Godot microseconds. Wide
    # brackets cannot authenticate the odd timestamp between physical ticks.
    submhz = copy.deepcopy(windows)
    for sample in accounting_samples(submhz):
        time = sample["clock_godot_usec"] // 2 * 2
        sample.update(qpc_frequency=500_000, clock_godot_usec=time,
                      qpc_before=1_000_000_000+time//2-1, qpc_after=1_000_000_000+time//2+1)
    positive("windows_v2_submegahertz_representable_bins", submhz)
    reject("v2_submegahertz_empty_quantization_bin", submhz,
           change(start+["clock_godot_usec"], accounting_samples(submhz)[0]["clock_godot_usec"]-1),
           "Godot timestamp has no representable QPC tick")

    modern_linux = copy.deepcopy(linux)
    modern_windows = copy.deepcopy(windows)
    for document in (modern_linux, modern_windows):
        for sample in accounting_samples(document):
            is_windows = document["platform"] == "Windows"
            sample.update(schema="cybersand.native-owner-thread-accounting.v3", priority_valid=is_windows,
                          relative_priority=0, process_priority_class=0x8000 if is_windows else 0,
                          dynamic_boost_disabled=False, priority_query_error=0,
                          process_class_query_error=0, boost_query_error=0)
    positive("linux_v3_inapplicable_policy", modern_linux)
    positive("windows_v3_normal_policy", modern_windows)
    modern_one = copy.deepcopy(modern_windows)
    for sample in accounting_samples(modern_one):
        sample["relative_priority"] = 1
    positive("windows_v3_actual_plus_one_policy", modern_one)
    modern_unavailable = copy.deepcopy(modern_windows)
    for sample in accounting_samples(modern_unavailable):
        sample.update(priority_valid=False, relative_priority=0, process_priority_class=0, priority_query_error=5)
    positive("windows_v3_explicit_policy_query_unavailable", modern_unavailable)
    for key, value, reason in (
        ("priority_valid", 1, "Invalid v3 owner policy availability"),
        ("dynamic_boost_disabled", 0, "Invalid v3 owner policy availability"),
        ("relative_priority", True, "Invalid integer"),
        ("relative_priority", 1.0, "Invalid integer"),
        ("relative_priority", 3, "Invalid actual owner policy witness"),
        ("process_priority_class", True, "Invalid integer"),
        ("process_priority_class", 1, "Invalid actual owner policy witness"),
        ("priority_query_error", False, "Invalid integer"),
        ("process_class_query_error", 0.0, "Invalid integer"),
        ("boost_query_error", -1, "Invalid integer"),
        ("priority_query_error", 5, "Invalid actual owner policy witness"),
        ("relative_priority", 1, "Actual owner scheduling policy changed"),
        ("dynamic_boost_disabled", True, "Actual owner scheduling policy changed"),
        ("process_priority_class", 0x20, "Actual owner scheduling policy changed"),
    ):
        reject("v3_"+key+"_"+str(value), modern_windows, change(start+[key], value), reason)
    reject("v3_unavailable_values", modern_unavailable, change(start+["relative_priority"], 1),
           "Unavailable owner policy contains fabricated values")
    reject("v3_missing_policy_field", modern_windows,
           lambda d: accounting_samples(d)[0].pop("priority_query_error"), "Invalid v3 owner policy availability")
    reject("v3_availability_changed", modern_windows,
           lambda d: accounting_samples(d)[0].update(priority_valid=False, process_priority_class=0),
           "Owner policy availability changed")
    reject("v3_linux_query_error", modern_linux, change(start+["priority_query_error"], 1),
           "Linux owner policy contains Windows state")
    reject("v3_linux_fake_windows_policy", modern_linux,
           lambda d: accounting_samples(d)[0].update(priority_valid=True, process_priority_class=0x8000),
           "Invalid actual owner policy witness")
    for version in (1,2):
        downgraded = copy.deepcopy(modern_windows)
        for sample in accounting_samples(downgraded):
            sample["schema"] = "cybersand.native-owner-thread-accounting.v"+str(version)
            if version==1:
                for key in reader.QPC_FIELDS:
                    sample.pop(key)
        reject("v3_policy_downgrade_to_v"+str(version), downgraded, lambda d: None,
               "Legacy CPU accounting includes unvalidated v3 policy fields")

    explicit = copy.deepcopy(fixtures["reference"])
    def policies(document):
        return [document["wait_policy_after_join"]]+[phase[key] for phase in document["phases"]
                                                    for key in ("wait_policy_before", "wait_policy_after")]
    for value in policies(explicit):
        value["clip_final_slice"] = False
    positive("v1_policy_accepts_explicit_false_clipping", explicit)
    reject("old_policy_cannot_claim_clipping", explicit,
           change(["wait_policy_after_join", "clip_final_slice"], True), "Exact polling policy changed final clipping")
    remaining = copy.deepcopy(fixtures["event"])
    for value in policies(remaining):
        value.update(mode="interruptible_remaining_deadline", requested_mode="interruptible_remaining_deadline",
                     slice_usec=16667, clip_final_slice=True)
    positive("bounded_remaining_mode_uses_explicit_clipped_event_policy", remaining)
    path = ["wait_policy_after_join"]
    stats = remaining["wait_policy_after_join"]["statistics"]
    for key, value, reason in (
        ("clip_final_slice", False, "Remaining deadline mode lacks explicit final clipping"),
        ("clip_final_slice", 1, "Remaining deadline mode lacks explicit final clipping"),
        ("slice_usec", 250, "Effective mode or slice changed"),
        ("deadline_wait_available", False, "Event capability unavailable"),
    ):
        reject("remaining_"+key+"_"+str(value), remaining, change(path+[key], value), reason)
    for key, value in (
        ("requested_max_usec", 16668), ("requested_max_usec", 0),
        ("requested_total_usec", stats["calls"]-1),
        ("requested_total_usec", stats["calls"]*stats["requested_max_usec"]+1),
        ("completed_calls", stats["calls"]-1),
    ):
        reject("remaining_"+key+"_"+str(value), remaining, change(path+["statistics", key], value),
               "Invalid integer" if value == 0 else "Joined remaining-deadline requests exceeded")
    reject("remaining_cannot_enter_retained_poll", remaining,
           change(path+["statistics", "retained_poll_calls"], 1), "Event candidate silently entered retained polling")
    return {"scope": "Synthetic additive schema/policy controls derived from retained valid observations; no new application executions",
            "valid_positive_controls": positives, "adverse_rejections": len(rejected), "controls": rejected}


def controls(fixtures):
    ref = fixtures["reference"]
    first = ref["phases"][0]["rows"][0]
    water = ref["phases"][1]["rows"][0]
    cases = []

    def add(label, mutate, reason, fixture="reference"):
        cases.append((label, fixture, mutate, reason))

    add("schema", change(["schema"], "other"), "Wrong Step schema")
    add("application_assertion", change(["failures"], ["failure"]), "Application assertions failed")
    add("bool_check_count", change(["checks"], True), "Invalid integer")
    add("wrong_application_source", change(["source_revision"], "0"*40), "Application source differs")
    add("unbound_observer", change(["observer_source_revision"], ""), "Invalid digest")
    add("invalid_execution", change(["execution_id"], "0"*31), "Invalid digest")
    add("invalid_probe_digest", change(["probe_sha256"], "invalid"), "Invalid digest")
    add("invalid_observer_digest", change(["worker_observer_sha256"], "invalid"), "Invalid digest")
    add("wrong_actual_engine", change(["engine"], "4.6-stable (official)"), "Wrong actual engine")
    add("wrong_actual_platform", change(["platform"], "unknown"), "Unsupported actual platform")
    add("wrong_actual_display", change(["display_server"], "unknown"), "Display server does not match")
    add("changed_original_wave", change(["original_wave_sha256"], "0"*64), "Original source changed")
    add("changed_original_step", change(["original_material_step_sha256"], "0"*64), "Original source changed")
    add("changed_wave_tuning", change(["wave_tuning", "substeps"], 1), "Original Wave tuning changed")
    add("unbounded_steps", change(["steps_per_phase_requested"], 129), "Unbounded input")
    add("bool_render_rate", change(["render_hz"], True), "Invalid integer")
    add("unbounded_workers", change(["workers_requested"], 17), "Unbounded input")
    add("missing_phase", lambda d: d["phases"].pop(), "Missing or reordered Step fixture")
    add("reordered_phase", lambda d: d["phases"].reverse(), "Missing or reordered Step fixture")
    add("wrong_arm", change(["requested_arm"], "candidate"), "Arm and actual mode disagree")
    add("different_requested_mode", change(["wait_policy_after_join", "requested_mode"], "native_inner_poll"), "Requested and actual mode differ")
    add("wrong_slice", change(["wait_policy_after_join", "slice_usec"], 500), "Effective mode or slice changed")
    add("default_instantiated_experiment", change(["wait_policy_after_join", "instance_available"], True), "Published polling unexpectedly instantiated")
    add("phase_count_changed", change(["phases", 0, "count_requested"], 1), "Phase input changed")
    add("extent_changed", change(["phases", 0, "recipe", "extent"], [1024, 1024]), "Fixed physical recipe changed")
    add("extra_physical_edit", lambda d: d["phases"][1]["recipe"]["edits"].append([0, 0, 1, 1, 3]), "Fixed physical recipe changed")
    add("hidden_actor", change(["phases", 1, "recipe", "actors"], [{"type":"box"}]), "Fixed physical recipe changed")
    add("frame_censorship", change(["phases", 0, "frames_dropped"], 1), "Censored or refused observation")
    add("trace_censorship", change(["phases", 0, "trace", "dropped"], 1), "Censored or refused observation")
    add("publication_refusal", change(["phases", 0, "publications", "errors"], ["wrong generation"]), "Censored or refused observation")
    add("missing_row", lambda d: d["phases"][0]["rows"].pop(), "Incomplete exact native population")
    add("missing_publication", lambda d: d["phases"][0]["publications"]["rows"].pop(), "Incomplete exact native population")
    add("extra_native_tick", lambda d: d["phases"][0]["trace"]["events"].append(copy.deepcopy(native(d))), "Incomplete exact native population")
    add("duplicate_native_tick", lambda d: native(d, row=1).update(copy.deepcopy(native(d))), "Original native trace disagrees")
    add("initial_nonzero_tick", change(["phases", 0, "initial", "tick"], 1), "Fixture did not start")
    add("initial_water_changed", change(["phases", 1, "initial", "water_quantity"], "2937601"), "Initial physical Water quantity differs")
    add("initial_stale_image", change(["phases", 0, "initial", "current_sha256"], "0"*64), "Initial image is not")
    add("hash_wrong_generation", change(["phases", 0, "initial_physical", "generation"], 999), "Physical hash owner/tick fence changed")
    add("hash_wrong_tick", change(["phases", 0, "final_physical", "tick"], 65), "Physical hash owner/tick fence changed")
    add("hash_invalid_digest", change(["phases", 0, "final_physical", "physical_hash"], "0"*15), "Invalid digest")
    add("hash_version_changed", change(["phases", 0, "final_physical", "physical_hash_version"], 999), "Physical hash version changed")
    add("row_bool_index", change(["phases", 0, "rows", 0, "index"], False), "Invalid integer")
    add("disconnected_history", change(["phases", 0, "rows", 1, "before", "tick"], 999), "Request/publication history changed")
    add("old_generation_completion", pub(0, 0, "generation", first["publication"]["generation"]-1), "Wrong generation or Step work count")
    add("skip_native_tick", pub(0, 0, "tick", 2), "Wrong generation or Step work count")
    add("bool_native_tick", pub(0, 0, "tick", True), "Invalid integer")
    add("wrong_step_serial", pub(0, 0, "step_serial", 2), "Wrong generation or Step work count")
    add("ack_old_generation", obs(0, 0, "generation", first["observed"]["generation"]-1), "Wrong generation or Step work count")
    add("ack_pending", obs(0, 0, "step_pending", True), "Stale or failed UI acknowledgement")
    add("ack_failed_worker", obs(0, 0, "native_failed", True), "Stale or failed UI acknowledgement")
    add("old_publication", pub(0, 0, "snapshot_serial", first["before"]["snapshot_serial"]), "Stale immutable publication")
    add("stale_snapshot_ack", obs(0, 0, "snapshot_serial", first["publication"]["snapshot_serial"]-1), "Stale immutable publication")
    add("wrong_actual_population", pub(0, 0, "workers_capacity", 2), "Actual native capacity changed")
    add("request_float", change(["phases", 0, "rows", 0, "request_usec"], float(first["request_usec"])), "Invalid integer")
    add("request_returned_before_request", change(["phases", 0, "rows", 0, "request_returned_usec"], first["request_usec"]-1), "Impossible request/native")
    add("ack_before_native", change(["phases", 0, "rows", 0, "ui_ack_upper_observed_usec"], first["request_usec"]), "Impossible request/native")
    add("ack_interval_reversed", change(["phases", 0, "rows", 0, "ui_ack_lower_observed_usec"], first["ui_ack_upper_observed_usec"]+1), "Impossible request/native")
    add("completion_before_start", pub(0, 0, "native_completed_usec", first["publication"]["native_start_usec"]-1), "Impossible request/native")
    add("handoff_before_native_end", pub(0, 0, "worker_handoff_usec", first["publication"]["native_completed_usec"]-1), "Impossible request/native")
    add("receipt_before_handoff", obs(0, 0, "main_receipt_usec", first["publication"]["worker_handoff_usec"]-1), "Impossible request/native")
    add("trace_wrong_tick", trace("tick_index", 2), "Original native trace disagrees")
    add("trace_wrong_generation", trace("world_generation", 999), "Original native trace disagrees")
    add("trace_wrong_start", trace("start_usec", first["publication"]["native_start_usec"]+1), "Original native trace disagrees")
    add("trace_rate_changed", trace("requested_hz", 120), "Original native trace disagrees")
    add("trace_interval_changed", trace("requested_interval_usec", 8333), "Original native trace disagrees")
    add("body_work_inserted", trace("body_sample", 1), "Original native trace disagrees")
    add("lateness_not_recomputed", trace("lateness_usec", native(ref)["lateness_usec"]+1), "Original native deadline/lateness join failed")
    add("worker_start_after_native", trace("worker_turn_started_usec", first["publication"]["native_start_usec"]+1), "Original native deadline/lateness join failed")
    add("image_revision_not_completed_revision", obs(0, 0, "simulation_revision", first["observed"]["simulation_revision"]+1), "Native/publication/image revision join failed")
    add("publication_wrong_render_identity", pub(0, 0, "render_serial", first["publication"]["render_serial"]+1), "Completed publication does not identify")
    add("image_old_render_generation", obs(0, 0, "render_generation", first["observed"]["render_generation"]-1), "Completed publication does not identify")
    add("missing_step_ticket", lambda d: d["phases"][0]["rows"][0]["admission"].pop("token"), "token")
    reused_disposition = copy.deepcopy(ref["phases"][0]["rows"][1]["publication"]["disposition"])
    reused_disposition["token"] = first["admission"]["token"]
    add("stale_token_retagged_with_new_serial", combined(
        change(["phases", 0, "rows", 1, "admission", "token"], first["admission"]["token"]),
        pub(0, 1, "disposition", reused_disposition)), "Step admission token did not advance")
    wrong_disposition = copy.deepcopy(first["publication"]["disposition"])
    wrong_disposition["token"] += 1
    add("different_token_completed", pub(0, 0, "disposition", wrong_disposition), "Wrong Step token completed")
    wrong_disposition = copy.deepcopy(first["publication"]["disposition"])
    wrong_disposition["state"] = "admitted"
    add("admission_mislabelled_completion", pub(0, 0, "disposition", wrong_disposition), "Accepted token did not complete")
    add("old_uploaded_revision", obs(0, 0, "uploaded_revision", first["observed"]["uploaded_revision"]-1), "Acknowledged image is stale")
    add("different_current_bytes", obs(0, 0, "current_sha256", "0"*64), "Image identity differs")
    add("water_quantity_lost", obs(1, 0, "water_quantity", "2937599"), "Water quantity changed")
    add("water_quantity_numeric", obs(1, 0, "water_quantity", 2937600), "Water quantity changed")
    changed_wave = copy.deepcopy(water["observed"]["wave_status"])
    changed_wave["parameters"]["gain"] += 1
    add("actual_wave_gain_changed", obs(1, 0, "wave_status", changed_wave), "Actual Wave settings differ")
    changed_wave = copy.deepcopy(water["observed"]["wave_status"])
    changed_wave["construction_options"]["pressure_bulk_domain"] = True
    add("actual_policy_changed", obs(1, 0, "wave_status", changed_wave), "Actual Wave settings differ")
    for key, value in [("ticks", 0), ("completed_tick", 0), ("water_quantity", "2937599")]:
        changed_wave = copy.deepcopy(water["observed"]["wave_status"])
        changed_wave[key] = value
        add("actual_wave_"+key+"_not_joined", obs(1, 0, "wave_status", changed_wave), "Actual Wave completion does not join")
    changed_wave = copy.deepcopy(water["observed"]["wave_status"])
    changed_wave["capacity_refusals"] = 1
    add("actual_wave_capacity_refusal", obs(1, 0, "wave_status", changed_wave), "Actual Wave participation/capacity/substeps differ")
    changed_wave = copy.deepcopy(water["observed"]["wave_status"])
    changed_wave["workers_observed"] = 2
    add("actual_wave_participation_impossible", obs(1, 0, "wave_status", changed_wave), "Actual Wave participation/capacity/substeps differ")
    changed_wave = copy.deepcopy(water["observed"]["wave_status"])
    changed_wave["task_completion"]["mode"] = "observed_workers"
    add("actual_wave_completion_policy_changed", obs(1, 0, "wave_status", changed_wave), "Actual Wave task-completion policy changed")
    add("water_unchanged_image", combined(obs(1, 0, "image_sha256", water["before"]["image_sha256"]), obs(1, 0, "current_sha256", water["before"]["image_sha256"])), "Water Step did not change material")
    add("wall_changed_image", combined(obs(0, 0, "image_sha256", "0"*64), obs(0, 0, "current_sha256", "0"*64)), "Unchanged Wall Step changed image")
    upload = copy.deepcopy(water["observed"]["upload"])
    upload["native_tick"] -= 1
    add("stale_upload_tick", obs(1, 0, "upload", upload), "Upload/ACK does not belong")
    upload = copy.deepcopy(water["observed"]["upload"])
    upload["completed_usec"] = water["ui_ack_upper_observed_usec"]+1
    add("upload_after_ui_ack", obs(1, 0, "upload", upload), "Image not completed and uploaded")
    add("render_ack_before_upload", obs(1, 0, "last_render_ack_usec", water["observed"]["upload"]["completed_usec"]-1), "Image not completed and uploaded")
    add("old_material_render_tick", combined(pub(1, 0, "render_tick", 0), obs(1, 0, "render_tick", 0)), "Image not completed and uploaded")
    add("negative_observer_cost", pub(0, 0, "observer_copy_usec", -1), "Invalid integer")
    add("negative_physical_work", pub(0, 0, "moves", -1), "Invalid integer")
    add("hash_inside_request", change(["phases", 0, "initial_physical", "observed_usec"], first["request_usec"]+1), "Native hash work was placed inside")
    add("phase_elapsed_censored", change(["phases", 0, "measured_phase_elapsed_usec"], 1), "Request windows exceed")
    add("cpu_owner_changed", change(["phases", 0, "final_physical", "owner_cpu_before", "thread_id"], 999999), "CPU owner changed")
    add("cpu_bool_thread", change(["phases", 0, "final_physical", "owner_cpu_before", "thread_id"], True), "Invalid integer")
    add("cpu_float_process", change(["phases", 0, "final_physical", "owner_cpu_before", "process_id"], 7.0), "Invalid integer")
    add("cpu_forged_method", change(["phases", 0, "final_physical", "owner_cpu_before", "method"], "wall time"), "CPU accounting method does not match")
    add("cpu_unknown_availability", change(["phases", 0, "final_physical", "owner_cpu_before", "valid"], 1), "Invalid CPU availability witness")
    add("cpu_fake_resolution", change(["phases", 0, "final_physical", "owner_cpu_before", "effective_accounting_resolution_known"], True), "Invalid CPU accounting-resolution witness")
    add("cpu_incomplete_time_window", change(["phases", 0, "final_physical", "owner_cpu_before", "observed_godot_usec"], first["request_usec"]), "CPU accounting window does not surround")
    add("cpu_regressed", change(["phases", 0, "final_physical", "owner_cpu_before", "cpu_nanoseconds"], 0), "CPU clock regressed")
    add("empty_frame_population", change(["phases", 0, "frame_intervals_usec"], []), "Missing timing population")
    add("nonfinite_frame", change(["phases", 0, "frame_intervals_usec", 0], float("nan")), "Invalid integer")

    for kind in ("inner", "event"):
        fixture = fixtures[kind]
        stats = fixture["wait_policy_after_join"]["statistics"]
        def add_wait(label, mutate, reason):
            add(kind+"_"+label, mutate, reason, kind)
        add_wait("no_binding", change(["wait_policy_after_join", "binding_available"], False), "Candidate binding was not instantiated")
        add_wait("no_instance", change(["wait_policy_after_join", "instance_available"], False), "Candidate binding was not instantiated")
        add_wait("unjoined", change(["wait_policy_after_join", "statistics", "wait_active"], True), "Joined wait statistics are not quiescent")
        add_wait("missing_completion", change(["wait_policy_after_join", "statistics", "completed_calls"], stats["completed_calls"]-1), "Joined candidate did not retain exact")
        add_wait("longer_slice", change(["wait_policy_after_join", "statistics", "requested_total_usec"], stats["requested_total_usec"]+1), "Joined candidate did not retain exact")
        add_wait("missing_result", change(["wait_policy_after_join", "statistics", "returned_deadline"], stats["returned_deadline"]-1), "Joined wait return accounting is incomplete")
        add_wait("fallback", change(["wait_policy_after_join", "statistics", "fallback_calls"], 1), "Selected comparison entered a failed wait")
        add_wait("notification_failure", change(["wait_policy_after_join", "statistics", "event_set_failures"], 1), "Selected comparison entered a failed wait")
        add_wait("no_phase_calls", change(["phases", 0, "wait_policy_after", "statistics", "calls"], fixture["phases"][0]["wait_policy_before"]["statistics"]["calls"]), "Candidate had no calls during the phase")
    add("inner_unwitnessed_waits", combined(change(["wait_policy_after_join", "statistics", "retained_poll_calls"], 1), change(["wait_policy_after_join", "statistics", "retained_poll_requested_total_usec"], 250)), "Joined requested/actual wait difference lacks", "inner")
    add("inner_changed_wait_api", change(["wait_policy_after_join", "statistics", "portable_wait_calls"], 1), "Retained-helper comparison changed", "inner")
    add("event_no_capability", change(["wait_policy_after_join", "deadline_wait_available"], False), "Event capability unavailable", "event")
    add("event_hidden_poll", change(["wait_policy_after_join", "statistics", "retained_poll_calls"], 1), "Event candidate silently entered", "event")
    return cases


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--inner", type=Path, required=True)
    parser.add_argument("--event", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    paths = {key: getattr(args, key) for key in ("reference", "inner", "event")}
    fixtures = {key: reader.strict_json(path.read_text()) for key, path in paths.items()}
    originals = {key: reader.validate(value, value["source_revision"]) for key, value in fixtures.items()}
    assert len({value["actual_work_identity_sha256"] for value in originals.values()}) == 1
    results = []
    for label, fixture, mutate, reason in controls(fixtures):
        document = copy.deepcopy(fixtures[fixture])
        mutate(document)
        try:
            reader.validate(document, fixtures[fixture]["source_revision"])
        except (ValueError, KeyError, TypeError) as error:
            detail = str(error)
            if reason not in detail:
                raise AssertionError(f"{label}: wrong refusal: {detail!r}; expected {reason!r}") from error
            results.append({"control": label, "fixture": fixture, "rejected": True,
                            "exception": type(error).__name__, "reason": detail})
        else:
            raise AssertionError(label+": adverse observation accepted")
    syntax_cases = [
        ("duplicate_root_member", '{"schema":1,"schema":2}', "Duplicate JSON member"),
        ("duplicate_nested_member", '{"nested":{"value":1,"value":2}}', "Duplicate JSON member"),
        ("nan_anywhere", '{"unused":NaN}', "Nonfinite JSON number"),
        ("positive_infinity_anywhere", '{"unused":Infinity}', "Nonfinite JSON number"),
        ("negative_infinity_anywhere", '{"unused":-Infinity}', "Nonfinite JSON number"),
        ("finite_token_overflow", '{"unused":1e999}', "Nonfinite JSON number"),
    ]
    for label, source, reason in syntax_cases:
        try:
            reader.strict_json(source)
        except ValueError as error:
            assert reason in str(error), label
            results.append({"control": label, "fixture": "raw_json_syntax", "rejected": True,
                            "exception": type(error).__name__, "reason": str(error)})
        else:
            raise AssertionError(label+": adverse JSON syntax accepted")
    unavailable = copy.deepcopy(fixtures["reference"])
    for phase in unavailable["phases"]:
        for hash_name in ("initial_physical", "final_physical"):
            for cpu_name in ("owner_cpu_before", "owner_cpu_after"):
                phase[hash_name][cpu_name]["valid"] = False
                phase[hash_name][cpu_name]["cpu_nanoseconds"] = 0
    unavailable_result = reader.validate(unavailable, unavailable["source_revision"])
    assert unavailable_result["actual_work_identity_sha256"] == originals["reference"]["actual_work_identity_sha256"]
    assert all(phase["worker_cpu_ms_between_hash_boundaries"] is None
               and phase["owner_cpu_accounting"]["available"] is False for phase in unavailable_result["phases"])
    # Valid per-run values can still describe different actual work. Preserve
    # these differences in the equality key; do not normalize participation or
    # treat a self-reported hash string as independently recomputed physics.
    reference = fixtures["reference"]
    changed_rounds = copy.deepcopy(reference["phases"][0]["rows"][0]["observed"]["wave_status"])
    changed_rounds["rounds"] += 1
    changed_participation = copy.deepcopy(reference["phases"][0]["rows"][-1]["observed"]["wave_status"])
    changed_participation["workers_observed"] = 1
    changed_tasks = copy.deepcopy(reference["phases"][0]["rows"][0]["observed"]["wave_status"])
    changed_tasks["task_completion"]["completed_tasks"] += 1
    unequal = [
        ("Wave rounds", obs(0, 0, "wave_status", changed_rounds)),
        ("Observed worker participation", obs(0, len(reference["phases"][0]["rows"])-1, "wave_status", changed_participation)),
        ("Completed Wave tasks", obs(0, 0, "wave_status", changed_tasks)),
        ("Native scheduled work", pub(0, 0, "scheduled_jobs", reference["phases"][0]["rows"][0]["publication"]["scheduled_jobs"]+1)),
        ("Final physical hash", change(["phases", 0, "final_physical", "physical_hash"], "0"*16)),
        ("Catalogue policy input", change(["phases", 0, "recipe", "liquid_policy", 0], 0)),
    ]
    unequal_results = []
    for label, mutate in unequal:
        document = copy.deepcopy(reference)
        mutate(document)
        changed = reader.validate(document, document["source_revision"])
        assert changed["actual_work_identity_sha256"] != originals["reference"]["actual_work_identity_sha256"], label
        unequal_results.append({"changed_input_or_work": label, "equality_refused": True,
                                "changed_identity_sha256": changed["actual_work_identity_sha256"]})
    additive = additive_controls(fixtures, originals["reference"]["actual_work_identity_sha256"])
    report = {"schema": "cybersand.006b.paused-step-reader-controls.v1", "status": "passed",
              "reader_sha256": digest(READER), "controls_sha256": digest(Path(__file__)),
              "fixtures": {key: {"path": str(path), "sha256": digest(path)} for key, path in paths.items()},
              "valid_fixtures": len(originals), "explicit_cpu_unavailable_positive": True,
              "adverse_rejections": len(results), "controls": results,
              "additive_v2_and_remaining_policy_controls": additive,
              "unequal_work_comparisons_rejected": len(unequal_results), "unequal_work_controls": unequal_results,
              "scope": "New additive Step value-reader adversaries; original cadence reader and 73 controls remain unchanged; no process/native/source custody or application acceptance implied"}
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print(json.dumps({key: report[key] for key in ("status", "valid_fixtures", "adverse_rejections",
                                                  "unequal_work_comparisons_rejected", "reader_sha256", "controls_sha256")}))


if __name__ == "__main__":
    main()
