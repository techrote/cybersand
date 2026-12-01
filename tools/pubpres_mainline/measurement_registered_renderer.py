#!/usr/bin/env python3
"""Measurement-only renderer oracle derived from the frozen c90 V3.

The caller must explicitly supply the expected actual render owner. This is a
separate registration/schema, not a modification of historical V3 acceptance.
The supplemental observer validates real executions, semantic ticks and optional
material packets. The original renderer arithmetic and Water/framebuffer checks
are retained here; historical readers remain unchanged.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import tempfile
from contextlib import contextmanager
from requested_capture import validate_requested_renderer as frozen_requested_renderer
from results import (SNAPSHOT_CAPABILITIES, WAVE_CORE_PARAMETERS, canonical,
    check_framebuffer, check_material_status, check_water_ledger, digest,
    distribution, expected_material, gameplay_parameters, integer, need,
    number, vector, wave_match, window as legacy_window)


from measurement_observer import adapt_trace


def bound_main_source(data, project=None):
    """Read actual project bytes or exact committed bytes, never infer a policy from its label."""
    identity=data.get("source_identity",{})
    if project is not None:
        raw=(Path(project)/"scripts/main.gd").read_bytes()
    else:
        try:
            raw=subprocess.check_output(["git","-C",str(ROOT),"show",identity["source_sha"]+":godot/scripts/main.gd"],stderr=subprocess.PIPE)
        except (KeyError,subprocess.CalledProcessError) as error:
            raise ValueError("Source-bound Main resource is unavailable") from error
    need(hashlib.sha256(raw).hexdigest()==identity.get("files",{}).get("res://scripts/main.gd"),
         "Observed Main resource differs from source-bound presentation contract")
    return raw


def effective_presentation_contract(data, source_role, project=None):
    need(source_role in ("P","C"),"Modern presentation contract requires explicit P/C role")
    registration=json.loads((ROOT/"tools/pubpres_mainline/performance-registration.json").read_bytes())
    if source_role=="P":
        need(data["source_identity"]["source_sha"]==registration["owner_reference"],"Foreign P presentation source")
        return {"requested":"coherent","effective":"coherent","source_role":"P"}
    need(data["source_identity"]["source_sha"] not in (registration["owner_reference"],registration["accepted_main"]),
         "Historical source cannot claim current C physical-owner contract")
    raw=bound_main_source(data,project)
    source=raw.decode("utf8").replace("\r\n","\n")
    def body(name):
        marker="func "+name+"("
        need(source.count(marker)==1,"Unrecognised source presentation contract: "+name)
        return source.split(marker,1)[1].split("\nfunc ",1)[0]
    authority=body("workbench_actor_authority")
    resolver=body("_resolve_workbench_actor_poses")
    water=body("_workbench_water_composition_enabled")
    need(authority.strip().endswith('return "physical_owner"')
         and 'return "material_history"' in authority
         and 'resolved.policy = "physical_owner"' in resolver
         and 'resolved.actor_authority = "completed_physics"' in resolver
         and 'workbench_actor_authority() == "material_history"' in water,
         "C source does not implement the recognised physical-owner presentation contract")
    return {"requested":"coherent","effective":"physical_owner","source_role":"C",
            "main_sha256":hashlib.sha256(raw).hexdigest(),
            "scope":"Current C actor-frame policy; source material-history Water composition is a different authority. Requests remain separately recorded."}


def validate_requested_measurement_renderer(data, case, campaign, source, nonce, engine_sha256, thread, *, expected_driver, source_role, project=None):
    need(data.get("source_identity",{}).get("source_sha")==source
         and campaign.get("measurement_sources",{}).get(source_role)==source,"Foreign registered renderer source role")
    contract=effective_presentation_contract(data,source_role,project)
    for phase in ("selectors_before","selectors_after"):
        need(data[phase]["requested"].get("CYBERSAND_DIAG_PRESENTATION")==contract["requested"],
             "Requested source-bound presentation policy differs")
    if source_role=="P":
        frozen_requested_renderer(data,case,campaign,source,nonce,engine_sha256,thread,expected_driver=expected_driver)
        return contract
    need(thread in ("safe","separate"),"Unregistered render owner")
    need(data.get("case_nonce")==nonce and data["source_identity"]["engine_sha256"]==engine_sha256,"Captured executable/nonce differs")
    expected={"renderer":expected_driver,"render_thread":{"requested":thread,"runtime":thread},
        "camera":case["camera"],"workers":case["workers"],"water_law":case["water_law"],
        "water_profile":case.get("water_profile",campaign["measurement"]["water_profile"]),
        "water_variant":case.get("water_variant","reference"),"input_mode":case.get("input_mode","tape"),
        "command_mode":"repeated_callback","observer_mode":"full"}
    need(data["fixture"]["name"]==case["fixture"],"Requested renderer fixture differs")
    need(all(data.get(key)==value for key,value in expected.items()),"Requested measurement renderer population differs")
    for phase in ("selectors_before","selectors_after"):
        status=data[phase]
        need(status["requested"].get("CYBERSAND_DIAG_PRESENTATION")==contract["requested"]
             and status["physics"]=="early" and status["presentation"]==contract["effective"]
             and status["cadence"]=="repaired" and status["rendezvous"]["mode"]=="off"
             and status["rendezvous"]["separate_render_thread"] is (thread=="separate"),
             "Source-bound physical-owner renderer policy or actual render owner differs")
    return contract


@contextmanager
def sampling_paths(data, project):
    if project is not None:
        yield Path(project)/HOOK_RESOURCE.removeprefix("res://"),Path(project)/"scripts/main.gd"
    else:
        with tempfile.TemporaryDirectory(prefix="pubpres-source-sampling-") as directory:
            main=Path(directory)/"main.gd";main.write_bytes(bound_main_source(data))
            yield ROOT/"tools/pubpres003/pubpres_causal_gameplay.gd",main


def receipt_clock_measurements(data,events,project):
    with sampling_paths(data,project) as (hook,main):
        return clock_measurements(data,events,hook_path=hook,main_path=main)


def validate_measurement_trace(data, campaign, events):
    role = next((role for role, commit in campaign["measurement_sources"].items()
                 if commit == data["source_identity"]["source_sha"]), None)
    coverage = adapt_trace(data, events, source_role=role)
    limits = campaign["measurement"]
    start, end = data["capture_start_usec"], data["capture_end_usec"]
    need(limits["minimum_capture_usec"] <= end-start <= limits["maximum_capture_usec"], "Capture duration outside registration")
    for field,key in (("minimum_capture_usec","minimum_capture_usec"),("maximum_capture_usec","maximum_capture_usec"),
                      ("target_physical_steps","minimum_real_steps"),("setup_timeout_msec","setup_timeout_msec"),
                      ("maximum_events_per_owner","maximum_events_per_owner")):
        need(data.get(field)==limits[key], "Receipt measurement limit differs: "+field)
    roster=data.get("actor_roster_before")
    need(isinstance(roster,list) and len(roster)==1 and roster==data.get("actor_roster_after"), "Actor roster changed")
    expected=limits["required_actor"]
    need(all(roster[0].get(k)==expected[k] for k in ("actor_slot","instance_id","model","producer")), "Actor ownership differs")
    bodies=roster[0].get("bodies",[])
    need(len(bodies)==expected["body_count"]==1 and bodies[0].get("node_class")=="RigidBody2D"
         and integer(bodies[0].get("body_rid"),1) and bodies[0]["body_rid"]==bodies[0].get("bridge_rid"), "Rapier actor body ownership differs")
    for row in (r for r in events if r["event"]=="rapier_step"):
        poses=row.get("bodies", [])
        need(isinstance(poses,list) and len(poses)==1 and poses[0].get("slot")==0
             and poses[0].get("instance_id")==1 and vector(poses[0].get("xy"))
             and vector(poses[0].get("velocity")) and number(poses[0].get("angle"))
             and integer(poses[0].get("contacts")), "Completed actor pose missing or nonfinite")
        need(number(row.get("solver_usec")) and row["solver_usec"]>=0
             and number(row.get("observer_usec")) and row["observer_usec"]>=0, "Step duration invalid")
        need(row.get("body_ownership")==[{"slot":0,"body_rid":bodies[0]["body_rid"]}], "Completed body ownership differs")
    main_kinds={"main_callback","physics_callback","physics_continuation","held_service_execution","rapier_step","texture_upload","framebuffer_draw"}
    worker_kinds={"native_completion_observed","worker_snapshot","worker_participation","native_render_capture"}
    kinds=main_kinds|worker_kinds|{"command_attempt"}
    need(events and all(r.get("event") in kinds and integer(r.get("time_usec")) for r in events),"Unknown event or invalid observation clock")
    maximum=limits["maximum_events_per_owner"]
    for owner in (main_kinds,worker_kinds,{"command_attempt"}):
        need(sum(r["event"] in owner for r in events)<=maximum,"Registered event capacity exceeded")
    need(all(start<=r["time_usec"]<=end for r in events if r["event"] in main_kinds|{"command_attempt"}),"Main/step/input observation outside capture bounds")
    need(all(integer(r["start_usec"]) and r["start_usec"]<=r["time_usec"] for r in events if "start_usec" in r),"Observation clock chronology is invalid")
    inside=[r for r in events if start<=r["time_usec"]<=end]
    counts={kind:sum(r["event"]==kind for r in inside) for kind in kinds}
    if data["observer_mode"]=="full":
        need(all(counts[k]>0 for k in (main_kinds|worker_kinds)-{"physics_continuation","held_service_execution"}),"Full observer is missing a real publication, draw, physics or worker channel")
    else:
        need(all(counts[k]==0 for k in (main_kinds|worker_kinds)-{"rapier_step","physics_callback","physics_continuation","held_service_execution"}),"Reduced observer unexpectedly contains detailed channels")
    need(sum(r["event"]=="rapier_step" for r in inside)>=limits["minimum_real_steps"], "Insufficient genuine physical completions")
    return coverage


def validate_continuations(data, campaign, events, letter):
    need(not any(r["event"]=="physics_continuation" for r in events), "Unregistered same-frame continuation")
    return {"enabled":False, "scope":"Actual callback and held-service executions validated by measurement observer"}


def severe_gap_runs(gaps_ms):
    """Count strictly over-threshold intervals and runs within this window."""
    report = {}
    for threshold in (100, 250, 500, 1000):
        count = chains = longest = consecutive = 0
        for gap in gaps_ms:
            if gap > threshold:
                chains += int(consecutive == 0)
                consecutive += 1
                count += 1
                longest = max(longest, consecutive)
            else:
                consecutive = 0
        report[str(threshold)] = {"count": count, "chains": chains, "longest_chain": longest}
    return report


ROOT = Path(__file__).resolve().parents[2]
HOOK_CLOCK = "post_complete_hook_entry_upper_bound"
SOURCE_CLOCK = "source_completed_step_usec"
HOOK_RESOURCE = "res://tests/pubpres003_causal_gameplay.gd"
HOOK_POINT = "ObservedMain._record_completed_playable_course_step entry"
SOURCE_POINT = "Main immediately after physical_actor_session.complete_step"


def sampling_sources(hook_path, main_path):
    """Recognise the reviewed sampling sites in the actual hash-bound sources."""
    def inspect(path, marker, required):
        path = Path(path) if path else None
        if path is None or not path.is_file(): return {"sha256":None,"verified":False}
        text = path.read_text(encoding="utf8").replace("\r\n","\n")
        return {"sha256":digest(path),"verified":marker in text and required in text}
    hook = inspect(hook_path,
        "func _record_completed_playable_course_step() -> void:\n\t\tvar completed_usec := Time.get_ticks_usec()\n\t\tsuper._record_completed_playable_course_step()",
        '\"time_usec\":completed_usec')
    main = inspect(main_path,
        "physical_actor_session.complete_step()\n\t\t\tvar cadence_step_completed_usec: int = Time.get_ticks_usec()",
        "_workbench_completed_step_usec = cadence_step_completed_usec")
    main["post_completion_hook_verified"] = False
    if main_path and Path(main_path).is_file():
        text=Path(main_path).read_text(encoding="utf8")
        complete="physical_actor_session.complete_step()"
        hook_call="\n\t\t\t\t_record_completed_playable_course_step()"
        if text.count(complete)==1 and text.count(hook_call)==1:
            completed_at=text.index(complete);hook_at=text.index(hook_call)
            next_function=text.find("\nfunc ",completed_at)
            main["post_completion_hook_verified"] = (completed_at<hook_at and (next_function<0 or hook_at<next_function)
                and "if physical_actor_session.tick > before_completed_tick:" in text[completed_at:hook_at])
    return hook, main


def clock_measurements(data, events, *, hook_path, main_path):
    """Parallel timing views over the same genuine steps; raw events stay intact."""
    steps = sorted((row for row in events if row["event"]=="rapier_step"), key=lambda row:row["step"])
    need(len(steps)>=144, "Clock views require first 144 genuine steps")
    hook_source, main_source = sampling_sources(hook_path, main_path)
    files=data["source_identity"]["files"]
    hook_hash=files.get(HOOK_RESOURCE)
    main_hash=files.get("res://scripts/main.gd")
    protocols={HOOK_CLOCK:{"clock":HOOK_CLOCK,"sampling_point":HOOK_POINT,
        "sampling_source_sha256":hook_hash,
        "sampling_point_verified":bool(hook_source["verified"] and hook_hash==hook_source["sha256"]
            and main_source["post_completion_hook_verified"] and main_hash==main_source["sha256"]),
        "completion_call_site_verified":main_source["post_completion_hook_verified"],
        "completion_call_source_sha256":main_hash,
        "scope":"Same recorded hook entry on every source; an upper bound on solver completion, including source completion-to-hook work. No GPU/scanout clock."}}
    if all(row["measurement_execution"]["completed_clock"]==SOURCE_CLOCK for row in steps):
        main_hash=files.get("res://scripts/main.gd")
        protocols[SOURCE_CLOCK]={"clock":SOURCE_CLOCK,"sampling_point":SOURCE_POINT,
            "sampling_source_sha256":main_hash,
            "sampling_point_verified":bool(main_source["verified"] and main_hash==main_source["sha256"]),
            "scope":"Recorded source clock immediately after complete_step; available on P/C only."}
    for clock, protocol in protocols.items():
        stamp=lambda row: row["time_usec"] if clock==HOOK_CLOCK else row["measurement_execution"]["completed_usec"]
        clocks=[stamp(row) for row in steps]
        need(all(integer(value,1) and data["capture_start_usec"]<=value<=data["capture_end_usec"] for value in clocks)
             and all(b>=a for a,b in zip(clocks,clocks[1:])), "Physical clock is invalid, outside capture or regresses")
        views={}
        for name,end in (("first_10s",data["capture_start_usec"]+10000000),
                         ("first_144_steps",clocks[143]),("whole_capture",data["capture_end_usec"])):
            selected=steps[:144] if name=="first_144_steps" else [row for row in steps if data["capture_start_usec"]<=stamp(row)<=end]
            elapsed=(end-data["capture_start_usec"])/1e6
            need(elapsed>0,"Invalid physical-clock window")
            gaps=[(stamp(b)-stamp(a))/1000 for a,b in zip(selected,selected[1:])]
            views[name]={"physical_completion_clock":clock,"start_usec":data["capture_start_usec"],"end_usec":end,
                "duration_seconds":elapsed,"completed_rapier_steps":len(selected),"rapier_steps_per_second":len(selected)/elapsed,
                "physical_gap_ms":distribution(gaps),"physical_severe_gaps_ms":severe_gap_runs(gaps),
                "physical_no_step_prefix_ms":(stamp(selected[0])-data["capture_start_usec"])/1000 if selected else elapsed*1000,
                "physical_no_step_suffix_ms":(end-stamp(selected[-1]))/1000 if selected else elapsed*1000}
        protocol["windows"]=views
    return protocols


def window(events, data, end):
    # Native/publication/body windows use the unchanged common arithmetic.
    # V3 names physical execution separately because its start can now be a
    # continuation inside Main, rather than a new engine physics callback.
    events = [dict(row, time_usec=row["measurement_execution"]["completed_usec"], start_usec=row["measurement_execution"]["start_usec"])
              if row["event"] == "rapier_step" else row for row in events]
    result = legacy_window(events,data,end)
    result["rapier_execution_to_completion_ms"] = result.pop("rapier_callback_to_completion_ms")
    result["first_physics_handoff_to_execution_start_ms"] = result.pop("first_physics_handoff_to_callback_start_ms")
    rows = [r for r in events if data["capture_start_usec"] <= r["time_usec"] <= end]
    callbacks = [r for r in rows if r["event"] == "physics_callback"]
    attempts = [r for r in rows if r["event"] == "physics_continuation"]
    result["physics_callback_count"] = len(callbacks)
    result["physics_callback_ms"] = distribution((r["time_usec"]-r["start_usec"])/1000 for r in callbacks)
    result["physical_callbacks_without_step"] = sum(r["before_step"] == r["after_step"] for r in callbacks)
    result["physical_callbacks_with_pending_terrain"] = sum(r["pending_hard_chunks"] > 0 for r in callbacks)
    result["same_frame_attempts"] = len(attempts)
    # A completed Rapier step can precede its enclosing attempt-end observation.
    # Exact first-N and elapsed-time windows count the actual step timestamp,
    # while attempt-duration distributions require a completed observation.
    result["same_frame_completed_steps"] = sum(r["event"] == "rapier_step" and
        r.get("execution_kind") == "physics_continuation" for r in rows)
    result["same_frame_attempts_started"] = sum(r["event"] == "physics_continuation" and
        data["capture_start_usec"] <= r["start_usec"] <= end for r in events)
    result["same_frame_attempts_censored_at_end"] = sum(r["event"] == "physics_continuation" and
        data["capture_start_usec"] <= r["start_usec"] <= end < r["time_usec"] for r in events)
    result["same_frame_attempt_count_scope"] = "same_frame_attempts counts completed attempt observations; physical completions use Rapier step timestamps independently"
    result["same_frame_attempt_ms"] = distribution((r["time_usec"]-r["start_usec"])/1000 for r in attempts)
    result["same_frame_hold_to_attempt_ms"] = distribution((r["start_usec"]-r["held_usec"])/1000 for r in attempts)
    steps = sorted((r for r in rows if r["event"] == "rapier_step"), key=lambda r:r["step"])
    gaps = [(b["time_usec"]-a["time_usec"])/1000 for a,b in zip(steps,steps[1:])]
    result["physical_severe_gaps_ms"] = severe_gap_runs(gaps)
    result["physical_completion_clock"] = next(iter({row["measurement_execution"]["completed_clock"] for row in events if row["event"]=="rapier_step"}))
    return result


def reduce_receipt(path, campaign, project=None, engine=None, *, source_role, expected_render_thread):
    need(campaign["schema"] == "pubpres-playability-campaign-v3", "Unknown same-frame campaign")
    path = Path(path)
    data = json.loads(path.read_text())
    need(data["schema"] == "pubpres-playability-gameplay-v3" and data["complete"] and not data["failures"], "Incomplete gameplay receipt")
    need(expected_render_thread in ("safe", "separate") and data["render_thread"]["runtime"] == data["render_thread"]["requested"] == expected_render_thread, "Actual rendering owner differs from explicit renderer-isolation registration")
    need(data["command_mode"] in ("repeated_callback","once_per_step") and data["observer_mode"] in ("full","reduced"), "Unknown apparatus mode")
    need(data["gpu_history"]["current_matches_cpu"] and not data["gpu_history"]["previous_verified"], "GPU parity/history scope differs")
    need(data["display"]["server"] != "headless" and data["display"]["window"] == [1600, 900] and data["display"]["fps_cap"] == 60 and data["display"]["physics_callbacks_hz"] == 60 and data["display"]["vsync_mode"] == 0, "Registered graphical/VSync condition differs")
    for relative, expected in campaign["overlay_sha256"].items():
        need(data["source_identity"]["files"]["res://" + relative] == expected, f"Overlay hash differs: {relative}")
    if project:
        for resource, expected in data["source_identity"]["files"].items():
            local = Path(project) / resource.removeprefix("res://")
            need((digest(local) if local.is_file() else None) == expected, f"Project source/runtime changed: {resource}")
    if engine:
        need(digest(engine) == data["source_identity"]["engine_sha256"], "Pinned engine changed")
    fixture = campaign["fixtures"][data["fixture"]["name"]]
    for key in ("setup_sha256", "json_sha256", "generated_sha256", "receipts"):
        if key in fixture:
            need(data["fixture"].get(key) == fixture[key], f"Registered fixture {key} differs")
    expected_tape = campaign["measurement"]["input_tape"]
    if data["input_mode"] == "neutral":
        expected_tape = [{"tick":r["tick"],"move":[0.0,0.0]} for r in expected_tape]
    need(data["input_tape"] == expected_tape, "Registered tape changed")
    need(len(data["input_events"]) == len(data["input_tape"]) == 11, "Input tape incomplete")
    for index, (actual, expected) in enumerate(zip(data["input_events"], data["input_tape"])):
        need(actual["input_index"] == index and actual["requested_physical_tick"] == actual["accepted_physical_tick"] == expected["tick"] and actual["move"] == expected["move"], "Input was not admitted at exact real step")
    need(source_role in campaign["measurement_sources"] and data["source_identity"]["source_sha"] == campaign["measurement_sources"][source_role], "Receipt source differs from explicitly registered role")
    letter = "M" if source_role == "M" else "C"
    if letter in ("M","I"):
        need(data["source_identity"]["source_sha"]==campaign["source_commits"]["main" if letter=="M" else "integration"],"Receipt source differs from selected historical arm")
    need(data.get("snapshot_capabilities")=={k:letter!="M" for k in SNAPSHOT_CAPABILITIES},"Snapshot capabilities differ from frozen source protocol")
    arm = campaign["arms"][letter]
    material_expected = expected_material(data, arm)
    presentation_contract = effective_presentation_contract(data,source_role,project) if letter!="M" else {"requested":"legacy","effective":None,"source_role":"M"}
    for selectors in (data["selectors_before"], data["selectors_after"]):
        for key, field in (("CYBERSAND_MATERIAL_PUBLICATION", "material"), ("CYBERSAND_DIAG_PHYSICS_PUBLICATION", "physics"), ("CYBERSAND_DIAG_PRESENTATION", "presentation"), ("CYBERSAND_DIAG_MATERIAL_TIMING", "timing")):
            need(selectors["requested"][key] == arm[field], f"Requested selector differs: {key}")
        if letter == "M":
            need(all(selectors[k] is None for k in ("material", "physics", "presentation")), "Accepted main acquired integrated diagnostic behavior")
        else:
            check_material_status(selectors["material"], arm, material_expected)
            need(selectors["physics"] == arm["physics"] and selectors["presentation"] == presentation_contract["effective"] and selectors["material_timing"] not in (None, "legacy_requested") and selectors["cadence"] == arm["cadence"] and selectors["rendezvous"]["mode"] == "off", "Requested integration treatment did not reach runtime")
        expected_pool = arm.get("material_pool_policy")
        need(selectors["requested"].get("CYBERSAND_DIAG_MATERIAL_POOL_POLICY","") == (expected_pool or ""), "Requested staging pool experiment differs")
        if expected_pool is not None:
            need(selectors["material"].get("staging_pool_policy") == expected_pool, "Staging pool experiment did not reach runtime")
        expected_columns = arm.get("wave_column_tiles")
        expected_probe = arm.get("wave_column_probe")
        for field, expected in (("CYBERSAND_PLAYABILITY_WAVE_COLUMN_TILES",expected_columns),("CYBERSAND_PLAYABILITY_WAVE_COLUMN_PROBE",expected_probe)):
            need(selectors["requested"].get(field,"") == ("" if expected is None else "1" if expected else "0"), "Requested Wave experiment differs")
        probe = selectors.get("wave_column_probe")
        if data["water_law"] == "wave_flow_v1" and expected_probe:
            need(probe is not None and probe["schema"] == "PUBPRES-WAVE-COLUMNS-V1" and probe["experimental_column_tiles"] == expected_columns, "Wave column experiment did not reach native runtime")
        elif not expected_probe:
            need(probe is None, "Disabled or historical source acquired candidate Wave probe")
    trace = path.with_name(path.stem + "-events.jsonl")
    need(digest(trace) == data["trace_sha256"], "Original event trace changed")
    rows = [json.loads(line) for line in trace.read_text().splitlines()]
    need(rows[0]["event"] == "identity" and rows[0]["source"] == data["source_identity"], "Trace/receipt identity differs")
    events = rows[1:]
    coverage=validate_measurement_trace(data,campaign,events)
    continuation=validate_continuations(data,campaign,events,letter)
    commands = sorted((r for r in events if r["event"] == "command_attempt"), key=lambda r:r["time_usec"])
    counts = data["command_counts"]
    need(len(commands) == counts["attempted"] == counts["accepted"] and counts["rejected"] == 0, "Actual attempted/admitted command accounting differs")
    need(commands and all(r["accepted"] and r["accepted_after"] == r["accepted_before"]+1 and r["rejected_after"] == r["rejected_before"] and r["sequence_after"] == r["sequence_before"]+1 and r["deadline_tick"] == r["absolute_tick"]+6 for r in commands), "Ordinary command admission or six-tick lease changed")
    need(all(b["accepted_before"] == a["accepted_after"] and b["sequence_before"] == a["sequence_after"] for a,b in zip(commands,commands[1:])), "Unrecorded or reordered commands")
    need(all(0 <= r["input_index"] < len(data["input_tape"]) and r["move"] == data["input_tape"][r["input_index"]]["move"] for r in commands), "Command differs from registered tape")
    if data["command_mode"] == "once_per_step":
        need(len({r["physical_tick"] for r in commands}) == len(commands), "Repeated command in once-per-step diagnostic")
    for upload in (r for r in events if r["event"] == "texture_upload"):
        if letter == "M":
            need(upload.get("material") is None, "Accepted main acquired integrated material telemetry")
        else:
            check_material_status(upload.get("material"), arm, material_expected)
    steps = sorted((r for r in events if r["event"] == "rapier_step"), key=lambda r: r["step"])
    native = sorted((r for r in events if r["event"] == "native_completion_observed"), key=lambda r: r["tick_index"])
    need(len(steps) >= 144 and steps[0]["step"] == data["capture_physical_tick_start"] + 1, "Missing actual progression")
    need(all(abs(r["fixed_delta"] - 1 / 60) <= 1e-12 for r in steps), "Rapier fixed simulation timestep changed")
    need(all(r["pending_hard_chunks"] == 0 and r["required_hard_revision"] == r["packet_hard_revision"] == r["installed_hard_revision"] for r in steps), "Physical step used incomplete native terrain")
    need(all(b["step"] == a["step"] + 1 and b["manual_steps"] == a["manual_steps"] + 1 and b["time_usec"] >= a["time_usec"] for a, b in zip(steps, steps[1:])), "Missing or reordered physical completion")
    need(all(b["tick_index"] == a["tick_index"] + 1 and b["time_usec"] >= a["time_usec"] for a, b in zip(native, native[1:])), "Missing native completion observation")
    need((data["observer_mode"] == "reduced" or len({r["world_generation"] for r in native}) == 1) and len({(r["session"], r["epoch"]) for r in steps}) == 1, "World or physical owner changed during registered capture")
    participation = [r["sample"] for r in events if r["event"] == "worker_participation"]
    if data["observer_mode"] == "full":
        need(any(r["workers_observed"] > 0 and r["worker_capacity"] > 0 for r in participation), "No actual native worker participation")
    need(all(r["worker_capacity"] == data["workers"] for r in participation), "Native worker capacity did not equal the registered request")
    need(len(data["framebuffers"]) == 2 and {r["label"] for r in data["framebuffers"]}=={"before","after"}, "Missing original before/after framebuffers")
    for image in data["framebuffers"]:
        framebuffer=path.with_name(path.stem + "-" + image["label"] + ".png")
        need(image["outside_timing"] and digest(framebuffer) == image["sha256"], "Framebuffer evidence changed")
        check_framebuffer(framebuffer,image,data["display"]["window"])
    before, after = data["water_before"], data["water_after"]
    check_water_ledger(before, "Initial")
    check_water_ledger(after, "Final")
    quantities = []
    for row in sorted((r for r in events if r["event"] == "worker_snapshot"), key=lambda r: r["time_usec"]):
        check_water_ledger(row, "Published")
        quantity = {"tick_index": row["tick_index"], "completed_body_sample": row["completed_body_sample"], "world_generation": row["world_generation"], "water": row["water_ledger"]}
        if not quantities or quantities[-1] != quantity:
            quantities.append(quantity)
    if data["water_law"] == "wave_flow_v1":
        a, b = before["wave_flow"], after["wave_flow"]
        need(a["enabled"] and b["enabled"] and b["healthy"] and a["session_generation"] == b["session_generation"], "Wave source or health differs")
        need(data["water_profile"] in (campaign["measurement"]["water_profile"],"gameplay_main846f"), "Water workload profile changed")
        gameplay = data["water_profile"] == "gameplay_main846f"
        for state in (a,b):
            need(state["substeps"] == (2 if gameplay else 1) and state["spill"]["enabled"] == gameplay and state["spill"]["parcels"] == gameplay and state["construction_options"]["workbench_ballistic"] == gameplay, "Wave profile acquired different rounds/spill/ballistic semantics")
            need(all(state["parameters"].get(k) == v for k,v in (gameplay_parameters() if gameplay else WAVE_CORE_PARAMETERS).items()), "Native Wave profile parameters changed or unsupported")
            if gameplay:
                spill = {"sheet_rate":64,"coyote_ticks":4,"full_face":True,"fall":3,"draw":127,"draw_head":255,"deep_draw":64,"launch_budget":128}
                need(all(state["spill"].get(k) == v for k,v in spill.items()), "Current owner gameplay spill settings changed or unsupported")
            else:
                need(all(state["parameters"].get(k,0) == 0 for k in ("deep_gain","floor_gain","flux_smoothing")), "Later Wave additions were enabled in historical reference cohort")
        if data["fixture"]["name"] in ("landscape2048x1024","basin512"):
            need(a["water_quantity"] == b["water_quantity"], "Closed landscape Water quantity changed")
        need(b["ticks"] > a["ticks"] and b["rounds"] - a["rounds"] == (b["ticks"] - a["ticks"]) * b["substeps"], "Wave did not complete real rounds")
        need(before["construction"]["receipt_hash"] == after["construction"]["receipt_hash"] and after["policy"]["effective_water_solver"] == "wave_flow_v1", "Wave construction or policy changed")
    else:
        for state in (before,after):
            assignments = [r for r in state["policy"]["assignments"] if r["material"] == 3]
            need(len(assignments) == 1 and assignments[0]["applied_family"] == data["water_law"] and assignments[0]["applied_variant"] == data["water_variant"], "Native Water family/variant did not match request")
    if data["fixture"]["name"] in ("landscape2048x1024","basin512"):
        need(before["water_ledger"]["total"] == after["water_ledger"]["total"], "Closed authored basin lost Water")
    return {
        "analysis_schema":"pubpres-measurement-registered-renderer-analysis-v1", "same_frame_continuation":continuation,
        "process_id": data["process_id"], "source": data["source_identity"]["source_sha"], "trace_sha256": data["trace_sha256"],
        "match": {"engine": data["source_identity"]["engine_sha256"], "platform": data.get("platform"), "renderer": data["renderer"], "adapter": data["adapter"], "cpu": data["cpu"],
                  "logical_processors": data["logical_processors"], "display": data["display"], "fixture": data["fixture"], "tape": data["input_tape"],
                  "render_thread":data["render_thread"],"water_law":data["water_law"],"water_variant":data["water_variant"],"water_profile":data["water_profile"],"command_mode":data["command_mode"],
                  "workers_requested": data["workers"], "worker_capacities": sorted({r["worker_capacity"] for r in participation}),
                  "water_policy_hash": before["policy"]["policy_hash"], "wave_reference": wave_match(before) if data["water_law"] == "wave_flow_v1" else None,
                  "initial_body_state_sha256": before["construction"]["initial_body_state_sha256"], "prepared_payload_hash": before["construction"]["prepared_payload_hash"],
                  "prepared_setup_hash": before["construction"]["prepared_setup_hash"]},
        "windows": {"first_10s": window(events, data, data["capture_start_usec"] + 10000000), "first_144_steps": window(events, data, steps[143]["measurement_execution"]["completed_usec"]), "whole_capture": window(events, data, data["capture_end_usec"])},
        "actual_worker_participation": participation,
        "measurement_coverage":coverage,
        "presentation_contract":presentation_contract,
        "comparison_clock_measurements":receipt_clock_measurements(data,events,project),
        "memory": {"godot_static_peak_bytes": data["static_memory_peak_bytes"], "reported_video_final_bytes": data["video_memory_bytes"]},
        "water_quantity_before": before["wave_flow"].get("water_quantity"), "water_quantity_after": after["wave_flow"].get("water_quantity"),
        "water_ledger_before": before["water_ledger"], "water_ledger_after": after["water_ledger"], "water_by_native_tick": quantities,
        "selectors_before": data["selectors_before"], "selectors_after": data["selectors_after"], "gpu_history": data["gpu_history"],
        "registered_material_treatment": material_expected,
        "first_144_body_trajectory_sha256": hashlib.sha256(canonical([r["bodies"] for r in steps[:144]]).encode()).hexdigest(),
        "first_144_admitted_moves_sha256": hashlib.sha256(canonical([r["admitted_move"] for r in steps[:144]]).encode()).hexdigest(),
        "command_counts":counts,"command_mode":data["command_mode"],"observer_mode":data["observer_mode"],
        "command_repeat_count":len(commands)-len({r["physical_tick"] for r in commands}),
        "complete_native_water_configuration":{"before":before,"after":after},
        "observation_limits": campaign["measurement"]["limits"],
    }
