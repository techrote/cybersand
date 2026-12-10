#!/usr/bin/env python3
"""Strict joins for the additive paused-Step companion, never Mature admission.

Raw application values alone are not source/process custody. A campaign runner
must separately authenticate the clean application, external observer, native
producer, actual launch environment, host and natural process completion.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re

WAVE_SHA = "e393bfb652b2b28049b4e7af004fefd25f5aa2992de8b7c4b0ff35624e7ca812"
MATERIAL_SHA = "3bf92bdc00692c30e3bf7dec29ecb90b6adb942e8be50c4c981b8ced471175f5"
TUNING = {"substeps": 2, "active_rows": 24, "gain": 48, "gain_confined": 12,
          "stiffness": 512, "damp_shift": 9, "coast": 40, "level_shift": 2,
          "sleep_after": 47, "wake_peak": 2, "rest_head": 3, "stick": 256,
          "calm": 768, "calm_damp_shift": 4, "maximum_mass": 30600,
          "empty_pour_shift": 3, "flow_share_shift": 2, "adhesion_shift": 2}
MODES = {"published_poll", "native_inner_poll", "interruptible_sliced_deadline", "interruptible_remaining_deadline"}
QPC_FIELDS = {"qpc_valid", "qpc_frequency", "qpc_before", "qpc_after", "clock_godot_usec"}
OWNER_POLICY_FIELDS = {"priority_valid", "relative_priority", "process_priority_class", "dynamic_boost_disabled",
                       "priority_query_error", "process_class_query_error", "boost_query_error"}


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def integer(value, label, minimum=0):
    require(type(value) is int and minimum <= value <= (1 << 63)-1, "Invalid integer: " + label)
    return value


def strict_json(text):
    def members(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "Duplicate JSON member: "+key)
            result[key] = value
        return result

    def nonfinite(value):
        raise ValueError("Nonfinite JSON number: "+value)

    def finite_float(value):
        result = float(value)
        require(math.isfinite(result), "Nonfinite JSON number: "+value)
        return result

    return json.loads(text, object_pairs_hook=members, parse_constant=nonfinite, parse_float=finite_float)


def sha_text(value, label, digits=64):
    require(isinstance(value, str) and re.fullmatch(r"[0-9a-f]{%d}" % digits, value),
            "Invalid digest: " + label)
    return value


def distribution(values):
    require(bool(values), "Missing timing population")
    require(all(type(v) in (int, float) and math.isfinite(v) and v >= 0 for v in values),
            "Invalid timing population")
    ordered = sorted(values)
    return {"count": len(values), "mean": sum(values) / len(values),
            **{f"p{p}": ordered[max(0, math.ceil(p * len(values) / 100) - 1)] for p in (50, 95, 99)},
            "worst": ordered[-1]}


def policy(value, mode):
    remaining = mode == "interruptible_remaining_deadline"
    require(value["mode"] == mode and integer(value["slice_usec"], "slice") == (16667 if remaining else 250),
            "Effective mode or slice changed")
    if remaining:
        require(value.get("clip_final_slice") is True, "Remaining deadline mode lacks explicit final clipping")
    elif "clip_final_slice" in value:
        require(value["clip_final_slice"] is False, "Exact polling policy changed final clipping")
    require(value.get("requested_mode") == mode, "Requested and actual mode differ")
    require(all(type(value.get(key)) is bool for key in ("binding_available", "instance_available", "deadline_wait_available")),
            "Wait availability witness is not Boolean")
    if mode != "published_poll":
        require(value.get("binding_available") is True and value.get("instance_available") is True,
                "Candidate binding was not instantiated")
    if mode in ("interruptible_sliced_deadline", "interruptible_remaining_deadline"):
        require(value.get("deadline_wait_available") is True, "Event capability unavailable")


def physical(value, generation, tick):
    require(value.get("ok") is True and integer(value["generation"], "hash generation", 1) == generation
            and integer(value["tick"], "hash tick") == tick,
            "Physical hash owner/tick fence changed")
    sha_text(value["physical_hash"], "native physical hash", 16)
    integer(value["physical_hash_version"], "physical hash version", 1)
    integer(value["hash_cost_usec"], "hash elapsed")
    integer(value["observed_usec"], "hash observation", 1)
    return {"hash": value["physical_hash"], "version": value["physical_hash_version"], "tick": tick}


def joined_wait_statistics(value, mode, platform):
    """Exact accounting is legitimate here only after stop_worker has joined."""
    if mode == "published_poll":
        require(value.get("instance_available") is False and value.get("deadline_wait_available") is False
                and value["statistics"] == {},
                "Published polling unexpectedly instantiated an experimental wait")
        return {"calls": 0, "actual_wait_calls": 0}
    stats = value["statistics"]
    require(stats["schema"] == "cybersand.native-cadence-wait.v1" and stats["wait_active"] is False,
            "Joined wait statistics are not quiescent")
    calls = integer(stats["calls"], "joined inner calls", 1)
    if mode == "interruptible_remaining_deadline":
        requested_total = integer(stats["requested_total_usec"], "joined requested total", 1)
        requested_maximum = integer(stats["requested_max_usec"], "joined requested maximum", 1)
        require(integer(stats["completed_calls"], "joined completed calls") == calls
                and 1 <= requested_maximum <= 16667
                and max(calls, requested_maximum) <= requested_total <= calls*requested_maximum,
                "Joined remaining-deadline requests exceeded their explicit bound")
    else:
        require(integer(stats["completed_calls"], "joined completed calls") == calls
                and integer(stats["requested_total_usec"], "joined requested total") == calls*250
                and integer(stats["requested_max_usec"], "joined requested maximum") == 250,
                "Joined candidate did not retain exact 250 microsecond slices")
    results = ["returned_deadline", "returned_notification", "returned_spurious", "returned_fallback", "concurrent_wait_refusals"]
    require(sum(integer(stats[k], "joined "+k) for k in results) == calls,
            "Joined wait return accounting is incomplete")
    failures = ["fallback_calls", "concurrent_wait_refusals", "event_create_failures", "timer_create_failures",
                "event_set_failures", "arm_failures", "wait_multiple_failures", "cancel_failures",
                "portable_create_failures", "portable_notify_failures", "portable_wait_failures"]
    require(all(integer(stats[k], "joined "+k) == 0 for k in failures),
            "Selected comparison entered a failed wait or fallback path")
    if mode == "native_inner_poll":
        actual = integer(stats["retained_poll_calls"], "joined retained helper calls", 1)
        require(integer(stats["retained_poll_requested_total_usec"], "joined retained requests") == actual*250
                and integer(stats["portable_wait_calls"], "joined portable waits") == 0
                and integer(stats["wait_multiple_calls"], "joined Windows waits") == 0,
                "Retained-helper comparison changed its OS wait path")
    else:
        require(integer(stats["retained_poll_calls"], "joined retained helper calls") == 0,
                "Event candidate silently entered retained polling")
        key = "wait_multiple_calls" if platform == "Windows" else "portable_wait_calls"
        actual = integer(stats[key], "joined platform waits", 1)
    # A notification can arrive after slice accounting begins and before the
    # actual wait call. It still counts as a request, but never as a wait.
    require(0 < actual <= calls and calls-actual <= stats["returned_notification"],
            "Joined requested/actual wait difference lacks a notification witness")
    return {"calls": calls, "actual_wait_calls": actual}


def actual_wave_work(status, tick, quantity, generation, workers):
    require(status.get("enabled") is True and status.get("healthy") is True
            and status.get("water_quantity") == quantity and status.get("extent") == "(2048, 1024)"
            and integer(status["session_generation"], "Wave generation", 1) == generation
            and integer(status["ticks"], "Wave native ticks") == tick
            and integer(status["completed_tick"], "Wave completed tick") == tick
            and integer(status["workers_requested"], "Wave requested workers", 1) == workers,
            "Actual Wave completion does not join native tick/quantity/generation")
    keys = ("rounds", "workers_observed", "maximum_participants", "last_solved_chunks", "last_tasks",
            "active_chunks", "capacity_refusals", "chunks", "substeps")
    result = {key: integer(status[key], "Wave "+key) for key in keys}
    require(result["workers_observed"] <= result["maximum_participants"] <= workers
            and result["capacity_refusals"] == 0 and result["substeps"] == TUNING["substeps"],
            "Actual Wave participation/capacity/substeps differ")
    tasks = status["task_completion"]
    require(tasks["schema"] == "PUBPRES-TASK-COMPLETION-V1" and tasks["mode"] == "all_workers",
            "Actual Wave task-completion policy changed")
    result["task_completion"] = {"schema": tasks["schema"], "mode": tasks["mode"],
        "completed_dispatches": integer(tasks["completed_dispatches"], "Wave dispatches"),
        "completed_tasks": integer(tasks["completed_tasks"], "Wave completed tasks")}
    return result


def owner_paired_clock(samples, platform):
    """Validate additive v2 brackets; Step events remain in Godot's own clock.

    The integer origin intersection follows the pinned Godot Windows clock's
    floor((QPC-origin)*1e6/frequency) conversion, just as the fixed-work reader.
    No timer expiration, ready event or per-Step QPC timestamp is invented.
    """
    present = [sample for sample in samples if sample.get("reason") != "accounting_binding_unavailable"]
    if not present:
        return None
    schemas = {sample.get("schema") for sample in present}
    require(len(present) == len(samples) and len(schemas) == 1, "CPU accounting schema changed")
    if schemas == {"cybersand.native-owner-thread-accounting.v1"}:
        require(all(not (QPC_FIELDS & set(sample)) for sample in samples),
                "V1 CPU accounting includes unvalidated v2 clock fields")
        return None
    require(schemas in ({"cybersand.native-owner-thread-accounting.v2"}, {"cybersand.native-owner-thread-accounting.v3"}),
            "Unknown CPU accounting schema")
    for sample in samples:
        require(type(sample.get("qpc_valid")) is bool, "Invalid paired QPC availability")
        for key in QPC_FIELDS - {"qpc_valid"}:
            integer(sample[key], "paired QPC "+key)
        if sample["qpc_valid"]:
            require(platform == "Windows" and sample["qpc_frequency"] > 0
                    and 0 < sample["qpc_before"] <= sample["qpc_after"]
                    and 0 < sample["clock_godot_usec"] <= sample["observed_godot_usec"],
                    "Invalid paired QPC/Godot witness")
        else:
            require(all(sample[key] == 0 for key in QPC_FIELDS - {"qpc_valid"}),
                    "Unavailable paired QPC witness fabricated values")
    require(all(sample["qpc_valid"] == samples[0]["qpc_valid"] for sample in samples),
            "Paired QPC availability changed")
    if not samples[0]["qpc_valid"]:
        return {"available": False, "epoch_equated": False}
    frequency = samples[0]["qpc_frequency"]
    require(all(sample["qpc_frequency"] == frequency for sample in samples)
            and all(a["qpc_after"] < b["qpc_before"] for a, b in zip(samples, samples[1:])),
            "Paired QPC frequency or order changed")
    require(all((sample["clock_godot_usec"]*frequency+999_999)//1_000_000
                < ((sample["clock_godot_usec"]+1)*frequency+999_999)//1_000_000 for sample in samples),
            "Godot timestamp has no representable QPC tick")
    lower = [(sample["qpc_before"]*1_000_000-(sample["clock_godot_usec"]+1)*frequency)//1_000_000+1
             for sample in samples]
    upper = [(sample["qpc_after"]*1_000_000-sample["clock_godot_usec"]*frequency)//1_000_000
             for sample in samples]
    origin_low, origin_high = max(lower), min(upper)
    require(0 <= origin_low <= origin_high, "Paired QPC/Godot observations have no common origin")
    return {"available": True, "frequency": frequency, "godot_qpc_origin_bounds": [origin_low, origin_high],
            "epoch_equated": False,
            "scope": "Four actual owner accounting brackets; Step timing remains in Godot microseconds"}


def owner_policy_observation(samples, platform):
    """Read-only policy witnesses; never infer a scope restoration from samples."""
    present = [sample for sample in samples if sample.get("reason") != "accounting_binding_unavailable"]
    if not present:
        return None
    modern = samples[0]["schema"] == "cybersand.native-owner-thread-accounting.v3"
    if not modern:
        require(all(not (OWNER_POLICY_FIELDS & set(sample)) for sample in samples),
                "Legacy CPU accounting includes unvalidated v3 policy fields")
        return None
    errors = ("priority_query_error", "process_class_query_error", "boost_query_error")
    for sample in samples:
        require(OWNER_POLICY_FIELDS <= set(sample)
                and type(sample["priority_valid"]) is bool and type(sample["dynamic_boost_disabled"]) is bool,
                "Invalid v3 owner policy availability")
        integer(sample["relative_priority"], "owner relative priority", -15)
        integer(sample["process_priority_class"], "owner process class")
        for key in errors:
            integer(sample[key], "owner "+key)
        if sample["priority_valid"]:
            require(platform == "Windows" and sample["relative_priority"] in (-15,-2,-1,0,1,2,15)
                    and sample["process_priority_class"] in (0x40,0x4000,0x20,0x8000,0x80,0x100)
                    and all(sample[key] == 0 for key in errors), "Invalid actual owner policy witness")
        else:
            require(sample["relative_priority"] == sample["process_priority_class"] == 0
                    and sample["dynamic_boost_disabled"] is False,
                    "Unavailable owner policy contains fabricated values")
        if platform == "Linux":
            require(sample["priority_valid"] is False and all(sample[key] == 0 for key in errors),
                    "Linux owner policy contains Windows state")
    require(all(sample["priority_valid"] == samples[0]["priority_valid"] for sample in samples),
            "Owner policy availability changed")
    if not samples[0]["priority_valid"]:
        return {"available": False, "query_errors": [{key: sample[key] for key in errors} for sample in samples]}
    fields = ("relative_priority", "process_priority_class", "dynamic_boost_disabled")
    require(all(all(sample[key] == samples[0][key] for key in fields) for sample in samples),
            "Actual owner scheduling policy changed during Step phase")
    return {"available": True, **{key: samples[0][key] for key in fields},
            "scope": "Four read-only owner policy samples; native scope and restoration require separate process receipts"}


def owner_cpu_window(phase, platform, rows, binding_available):
    initial, final = phase["initial_physical"], phase["final_physical"]
    samples = [initial["owner_cpu_before"], initial["owner_cpu_after"],
               final["owner_cpu_before"], final["owner_cpu_after"]]
    times = [integer(sample["observed_godot_usec"], "CPU observation time", 1) for sample in samples]
    require(times[0] <= times[1] <= initial["observed_usec"] <= rows[0]["request_usec"]
            and rows[-1]["ui_ack_upper_observed_usec"] <= times[2] <= times[3] <= final["observed_usec"]
            and times[1]-times[0] >= initial["hash_cost_usec"]
            and times[3]-times[2] >= final["hash_cost_usec"], "CPU accounting window does not surround only the measured phase")
    method = "GetThreadTimes" if platform == "Windows" else "CLOCK_THREAD_CPUTIME_ID"
    for sample in samples:
        require(type(sample.get("valid")) is bool, "Invalid CPU availability witness")
        if sample.get("reason") == "accounting_binding_unavailable":
            require(sample["valid"] is False and binding_available is False,
                    "Unavailable CPU binding contradicts actual capability")
            continue
        require(sample.get("schema") in ("cybersand.native-owner-thread-accounting.v1", "cybersand.native-owner-thread-accounting.v2",
                                        "cybersand.native-owner-thread-accounting.v3")
                and sample.get("method") == method, "CPU accounting method does not match the platform")
        integer(sample["thread_id"], "CPU thread identity", 1)
        integer(sample["process_id"], "CPU process identity", 1)
        integer(sample["cpu_nanoseconds"], "CPU elapsed counter")
        require(type(sample["cycles_valid"]) is bool and sample["effective_accounting_resolution_known"] is False,
                "Invalid CPU accounting-resolution witness")
        integer(sample["cycles"], "thread cycle counter")
    paired_clock = owner_paired_clock(samples, platform)
    observed_policy = owner_policy_observation(samples, platform)
    if not all(sample["valid"] for sample in samples):
        result = {"milliseconds": None, "available": False,
                  "reason": "One or more actual owner CPU accounting samples explicitly unavailable"}
        if paired_clock is not None:
            result["paired_clock"] = paired_clock
        if observed_policy is not None:
            result["observed_owner_policy"] = observed_policy
        return result
    require(all(all(sample[key] == samples[0][key] for key in ("thread_id", "process_id", "method"))
                for sample in samples), "CPU owner changed")
    counters = [sample["cpu_nanoseconds"] for sample in samples]
    require(counters == sorted(counters), "CPU clock regressed")
    result = {"milliseconds": (counters[2]-counters[1])/1e6, "available": True,
              "method": method, "thread_id": samples[0]["thread_id"], "process_id": samples[0]["process_id"],
              "initial_godot_usec": times[1], "final_godot_usec": times[2],
              "effective_accounting_resolution_known": False}
    if paired_clock is not None:
        result["paired_clock"] = paired_clock
    if observed_policy is not None:
        result["observed_owner_policy"] = observed_policy
    return result


def validate(document, expected_source=None):
    require(document["schema"] == "cybersand.006b.paused-step-boundaries.v1", "Wrong Step schema")
    require(document["failures"] == [] and integer(document["checks"], "checks", 1) > 0,
            "Application assertions failed")
    if expected_source is not None:
        require(document["source_revision"] == expected_source, "Application source differs")
    sha_text(document["source_revision"], "application commit", 40)
    sha_text(document["observer_source_revision"], "observer commit", 40)
    sha_text(document["execution_id"], "execution id", 32)
    sha_text(document["probe_sha256"], "probe")
    sha_text(document["worker_observer_sha256"], "worker observer")
    require(document["engine"] == "4.7-stable (official)", "Wrong actual engine")
    require(document["platform"] in ("Windows", "Linux"), "Unsupported actual platform")
    displays = {"Windows": {"headless", "Windows"}, "Linux": {"headless", "X11", "Wayland"}}
    require(document["display_server"] in displays[document["platform"]], "Display server does not match the platform")
    require(document["original_wave_sha256"] == WAVE_SHA
            and document["original_material_step_sha256"] == MATERIAL_SHA, "Original source changed")
    require(document["wave_tuning"] == TUNING, "Original Wave tuning changed")
    count = integer(document["steps_per_phase_requested"], "Step count", 1)
    workers = integer(document["workers_requested"], "worker count", 1)
    require(count <= 128 and workers <= 16 and integer(document["render_hz"], "render Hz", 1) in (1, 60),
            "Unbounded input")
    phases = document["phases"]
    require(len(phases) == 2 and [p["fixture"] for p in phases] == ["wall", "falling_water"],
            "Missing or reordered Step fixture")
    mode = document["wait_policy_after_join"]["mode"]
    require(mode in MODES, "Unknown actual wait mode")
    policy(document["wait_policy_after_join"], mode)
    joined_waits = joined_wait_statistics(document["wait_policy_after_join"], mode, document["platform"])
    arm = document["requested_arm"]
    require(arm == "observation" or (arm == "reference" and mode == "published_poll")
            or (arm == "candidate" and mode != "published_poll"), "Arm and actual mode disagree")
    output = []
    physical_identity = []
    previous_token = 0
    for phase in phases:
        moving = phase["fixture"] == "falling_water"
        require(phase["moving"] is moving and phase["count_requested"] == count
                and phase["workers_requested"] == workers and phase["render_hz"] == document["render_hz"],
                "Phase input changed")
        recipe = phase["recipe"]
        expected_edits = [[0, 1000, 2048, 24, 58], [0, 0, 4, 1000, 58], [2044, 0, 4, 1000, 58]]
        if moving:
            expected_edits.append([64, 128, 96, 120, 3])
        require(recipe["extent"] == [2048, 1024] and recipe["edits"] == expected_edits
                and recipe["actors"] == [] and recipe["fire"] is False and recipe["normalize"] is False,
                "Fixed physical recipe changed")
        policy(phase["wait_policy_before"], mode)
        policy(phase["wait_policy_after"], mode)
        require(integer(phase["frames_dropped"], "frame drops") == 0
                and integer(phase["trace"]["dropped"], "trace drops") == 0
                and phase["publications"]["errors"] == [], "Censored or refused observation")
        rows = phase["rows"]
        pubs = phase["publications"]["rows"]
        natives = [e for e in phase["trace"]["events"] if e.get("kind") == "native_tick"]
        require(len(rows) == len(pubs) == len(natives) == count, "Incomplete exact native population")
        initial = phase["initial"]
        generation = integer(initial["generation"], "generation", 1)
        first_tick = integer(initial["tick"], "initial tick")
        first_serial = integer(initial["step_serial"], "initial Step serial")
        require(first_tick == 0 and initial["step_pending"] is False and initial["native_failed"] is False,
                "Fixture did not start at an acknowledged healthy zero tick")
        require(initial["water_quantity"] == ("2937600" if moving else "0"), "Initial physical Water quantity differs")
        initial_wave_work = actual_wave_work(initial["wave_status"], first_tick,
                                            initial["water_quantity"], generation, workers)
        require(initial["render_generation"] == initial["uploaded_generation"] == generation
                and initial["simulation_revision"] == initial["render_revision"] == initial["uploaded_revision"]
                and sha_text(initial["image_sha256"], "initial image") == sha_text(initial["current_sha256"], "initial bytes"),
                "Initial image is not the completed authoritative image")
        initial_physical = physical(phase["initial_physical"], generation, first_tick)
        final_physical = physical(phase["final_physical"], generation, first_tick + count)
        require(initial_physical["version"] == final_physical["version"], "Physical hash version changed")
        timings = {key: [] for key in ("request_to_native_start_ms", "native_call_ms",
            "deadline_budget_after_request_ms", "native_start_after_request_and_deadline_ms",
            "native_completion_to_handoff_ms", "handoff_to_observed_main_receipt_ms",
            "request_to_ui_ack_upper_ms", "native_completion_to_ui_ack_upper_ms",
            "ui_ack_interval_width_ms", "image_upload_ms", "observer_copy_ms")}
        coalesced = 0
        direct = 0
        work = []
        previous = initial
        previous_snapshot = integer(initial["snapshot_serial"], "initial snapshot", 1)
        for index, (row, publication, native) in enumerate(zip(rows, pubs, natives)):
            require(integer(row["index"], "Step index") == index and row["before"] == previous and row["publication"] == publication,
                    "Request/publication history changed")
            observed = row["observed"]
            tick = first_tick + index + 1
            serial = first_serial + index + 1
            for packet in (publication, observed):
                require(integer(packet["generation"], "Step generation", 1) == generation
                        and integer(packet["tick"], "Step tick", 1) == tick
                        and integer(packet["step_serial"], "Step serial", 1) == serial,
                        "Wrong generation or Step work count")
                for key in ("simulation_revision", "render_generation", "render_revision", "render_serial", "render_tick"):
                    integer(packet[key], key)
            require(observed["step_pending"] is False and observed["native_failed"] is False,
                    "Stale or failed UI acknowledgement")
            require(integer(publication["snapshot_serial"], "completed snapshot", 1) > previous_snapshot
                    and integer(observed["snapshot_serial"], "observed snapshot", 1) >= publication["snapshot_serial"],
                    "Stale immutable publication")
            previous_snapshot = publication["snapshot_serial"]
            coalesced += int(observed["snapshot_serial"] != publication["snapshot_serial"])
            require(integer(publication["workers_capacity"], "actual workers", 1) == workers, "Actual native capacity changed")
            request = integer(row["request_usec"], "request", 1)
            returned = integer(row["request_returned_usec"], "request return", 1)
            lower = integer(row["ui_ack_lower_observed_usec"], "pending observation", 1)
            upper = integer(row["ui_ack_upper_observed_usec"], "cleared observation", 1)
            start = integer(publication["native_start_usec"], "native start", 1)
            completed = integer(publication["native_completed_usec"], "native completion", 1)
            handoff = integer(publication["worker_handoff_usec"], "worker handoff", 1)
            receipt = integer(observed["main_receipt_usec"], "Main receipt", 1)
            integer(row["pending_samples"], "pending observations", 1)
            require(request <= returned <= lower <= upper and request <= start <= completed <= handoff <= receipt <= upper,
                    "Impossible request/native/publication/ack clock order")
            require(integer(native["tick_index"], "trace tick", 1) == tick
                    and integer(native["world_generation"], "trace generation", 1) == generation
                    and native["start_usec"] == start and native["completed_usec"] == completed
                    and integer(native["requested_hz"], "native Hz", 1) == 60
                    and integer(native["requested_interval_usec"], "native interval", 1) == 16667
                    and type(native["body_sample"]) is int and native["body_sample"] == -1
                    and native["sample_wake"] is True,
                    "Original native trace disagrees with completed Step")
            tick_deadline = integer(native["deadline_usec"], "tick deadline", 1)
            require(integer(native["lateness_usec"], "native lateness") == max(0, start-tick_deadline)
                    and integer(native["worker_turn_started_usec"], "worker turn", 1) <= start,
                    "Original native deadline/lateness join failed")
            require(integer(native["revision"], "native revision") == publication["simulation_revision"]
                    == observed["simulation_revision"], "Native/publication/image revision join failed")
            require(publication["render_generation"] == observed["render_generation"] == generation
                    and publication["render_revision"] == observed["render_revision"] == publication["simulation_revision"]
                    and publication["render_serial"] == observed["render_serial"] == observed["uploaded_serial"]
                    and publication["render_tick"] == observed["render_tick"],
                    "Completed publication does not identify the acknowledged image")
            admission = row["admission"]
            require(integer(admission["token"], "admission token", 1) > previous_token,
                    "Step admission token did not advance in the same worker lifetime")
            previous_token = admission["token"]
            direct += 1
            disposition = publication["disposition"]
            require(disposition.get("state") == "completed" and disposition.get("reason") == "healthy_publication",
                    "Accepted token did not complete healthy publication")
            require(all(integer(admission[k], "admission "+k) == integer(disposition[k], "completion "+k)
                        for k in ("token", "generation", "tick", "serial")), "Wrong Step token completed")
            require(admission["generation"] == generation and admission["tick"] == tick - 1
                    and admission["serial"] == serial, "Admission fence changed")
            require(observed["render_generation"] == observed["uploaded_generation"] == generation
                    and observed["simulation_revision"] == observed["render_revision"] == observed["uploaded_revision"],
                    "Acknowledged image is stale")
            image = sha_text(observed["image_sha256"], "CPU image")
            require(image == sha_text(observed["current_sha256"], "current material bytes"), "Image identity differs")
            require(isinstance(observed["water_quantity"], str) and observed["water_quantity"].isdigit()
                    and observed["water_quantity"] == previous["water_quantity"], "Water quantity changed")
            actual_wave = observed["wave_status"]
            wave_work = actual_wave_work(actual_wave, tick, observed["water_quantity"], generation, workers)
            require(actual_wave.get("enabled") is True and actual_wave.get("healthy") is True
                    and actual_wave.get("substeps") == TUNING["substeps"]
                    and all(actual_wave.get("parameters", {}).get(k) == v
                            for k, v in TUNING.items() if k != "substeps")
                    and actual_wave.get("workers_requested") == workers
                    and actual_wave.get("session_generation") == generation
                    and actual_wave.get("parameters") == initial["wave_status"]["parameters"]
                    and actual_wave.get("construction_options") == initial["wave_status"]["construction_options"],
                    "Actual Wave settings differ from fixed inputs")
            if moving:
                require(observed["simulation_revision"] > previous["simulation_revision"]
                        and image != previous["image_sha256"]
                        and observed["uploaded_serial"] > previous["uploaded_serial"], "Water Step did not change material")
                upload = observed["upload"]
                require(upload["native_completed_usec"] == completed and upload["native_tick"] == tick
                        and upload["world_generation"] == generation and upload["revision"] == observed["simulation_revision"]
                        and upload["render_serial"] == observed["uploaded_serial"] == observed["last_render_ack_serial"],
                        "Upload/ACK does not belong to completed Step")
                upload_start = integer(upload["start_usec"], "upload start", 1)
                upload_end = integer(upload["completed_usec"], "upload completion", 1)
                ack = integer(observed["last_render_ack_usec"], "render ACK", 1)
                generated = integer(publication["render_generated_usec"], "completed material generation", 1)
                require(publication["render_tick"] == tick and completed <= generated <= handoff
                        <= upload_start <= upload_end <= ack <= upper,
                        "Image not completed and uploaded before observed acknowledgement")
                timings["image_upload_ms"].append((upload_end - upload_start) / 1000)
            else:
                require(observed["simulation_revision"] == previous["simulation_revision"]
                        and image == previous["image_sha256"] and observed["uploaded_serial"] == previous["uploaded_serial"],
                        "Unchanged Wall Step changed image or publication")
            values = {"request_to_native_start_ms": start-request, "native_call_ms": completed-start,
                      "deadline_budget_after_request_ms": max(0, tick_deadline-request),
                      "native_start_after_request_and_deadline_ms": start-max(tick_deadline, request),
                      "native_completion_to_handoff_ms": handoff-completed,
                      "handoff_to_observed_main_receipt_ms": receipt-handoff,
                      "request_to_ui_ack_upper_ms": upper-request,
                      "native_completion_to_ui_ack_upper_ms": upper-completed,
                      "ui_ack_interval_width_ms": upper-lower,
                      "observer_copy_ms": integer(publication["observer_copy_usec"], "observer cost")}
            for key, value in values.items():
                timings[key].append(value / 1000)
            work.append({"tick": tick, "revision": observed["simulation_revision"], "image_sha256": image,
                         "water_quantity": observed["water_quantity"], "wave_work": wave_work,
                         **{key: integer(publication[key], key) for key in ("moves", "scanned", "scheduled_jobs")}})
            previous = observed
        require(phase["initial_physical"]["observed_usec"] <= rows[0]["request_usec"]
                and phase["final_physical"]["observed_usec"] >= rows[-1]["ui_ack_upper_observed_usec"],
                "Native hash work was placed inside a measured request")
        measured_phase = integer(phase["measured_phase_elapsed_usec"], "measured phase", 1)
        measured_requests = sum(row["ui_ack_upper_observed_usec"]-row["request_usec"] for row in rows)
        require(measured_phase >= measured_requests, "Request windows exceed complete measured phase")
        outside_requests = [rows[i]["request_usec"]-rows[i-1]["ui_ack_upper_observed_usec"] for i in range(1, count)]
        before_stats = phase["wait_policy_before"].get("statistics", {})
        after_stats = phase["wait_policy_after"].get("statistics", {})
        wait_calls = after_stats.get("calls", 0) - before_stats.get("calls", 0)
        if mode != "published_poll":
            require(integer(after_stats["calls"], "phase end calls")
                    > integer(before_stats["calls"], "phase start calls"), "Candidate had no calls during the phase")
            key = "retained_poll_calls" if mode == "native_inner_poll" else (
                "wait_multiple_calls" if document["platform"] == "Windows" else "portable_wait_calls")
            require(integer(after_stats[key], "phase end actual waits")
                    > integer(before_stats[key], "phase start actual waits"), "Candidate did not actually wait during the phase")
        cpu = owner_cpu_window(phase, document["platform"], rows,
                               document["wait_policy_after_join"]["binding_available"])
        phase_identity = {"fixture": phase["fixture"], "recipe": phase["recipe"], "count": count,
                          "actual_wave_parameters": initial["wave_status"]["parameters"],
                          "actual_construction_options": initial["wave_status"]["construction_options"],
                          "initial_wave_work": initial_wave_work,
                          "initial_physical": initial_physical, "final_physical": final_physical, "work": work}
        physical_identity.append(phase_identity)
        output.append({"fixture": phase["fixture"], "actual_steps": count,
                       "direct_token_steps": direct, "coalesced_publications_at_observation": coalesced,
                       "timing": {key: distribution(values) for key, values in timings.items() if values},
                       "frame_time_ms": distribution([integer(v, "frame interval")/1000 for v in phase["frame_intervals_usec"]]),
                       "worker_cpu_ms_between_hash_boundaries": cpu["milliseconds"], "owner_cpu_accounting": cpu,
                       "measured_phase_ms": measured_phase/1000,
                       "summed_request_to_ack_upper_ms": measured_requests/1000,
                       "phase_outside_request_windows_ms": (measured_phase-measured_requests)/1000,
                       "between_request_windows_ms": distribution([value/1000 for value in outside_requests]) if outside_requests else None,
                       "observer_scope": "Main image/current-byte SHA256 hashing occurs after each observed ACK and before the next request; phase elapsed, frame intervals and process CPU include this substantial observer work. Per-request ACK upper bounds exclude subsequent hashing.",
                       "worker_cpu_scope": "Actual owner CPU after initial hash through before final hash; includes ordinary paused/status turns and observer cost; effective accounting resolution may be unknown",
                       "candidate_inner_wait_calls": wait_calls,
                       "phase_counter_scope": "Individual monotonically increasing counters sampled live; no transactional equality is claimed. Exact request/result/path accounting is checked only after worker join.",
                       "native_work_totals": {key: sum(row[key] for row in work) for key in ("moves", "scanned", "scheduled_jobs")}})
    identity = {"phases": physical_identity, "workers": workers, "render_hz": document["render_hz"],
                "wave_tuning": document["wave_tuning"], "original_wave_sha256": WAVE_SHA,
                "original_material_step_sha256": MATERIAL_SHA}
    encoded = json.dumps(identity, sort_keys=True, separators=(",", ":")).encode()
    return {"schema": "cybersand.006b.paused-step-readback.v1", "status": "passed",
            "execution_id": document["execution_id"], "requested_arm": arm, "mode": mode,
            "source_revision": document["source_revision"], "observer_source_revision": document["observer_source_revision"],
            "probe_sha256": document["probe_sha256"], "worker_observer_sha256": document["worker_observer_sha256"],
            "platform": document["platform"], "engine": document["engine"], "display_server": document["display_server"],
            "actual_work_identity_sha256": hashlib.sha256(encoded).hexdigest(), "identity": identity,
            "joined_candidate_waits": joined_waits,
            "phases": output, "shutdown_usec": integer(document["shutdown_usec"], "shutdown"),
            "original_mature_acceptance": False, "production_selection": False,
            "scope": "Strict additive Step value joins only; independent process/source/native/host custody required; UI ACK timing remains a polling interval, no GPU completion or continuous cadence claim"}


def read(path, expected_source=None):
    return validate(strict_json(Path(path).read_text()), expected_source)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw", type=Path)
    parser.add_argument("--expected-source")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = read(args.raw, args.expected_source)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({k: result[k] for k in ("status", "mode", "actual_work_identity_sha256", "phases")}))


if __name__ == "__main__":
    main()
