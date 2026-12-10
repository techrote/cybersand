#!/usr/bin/env python3
"""Read additive actual-Main fixed native work without claiming original Mature credit."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import statistics
import read_production_policy

SCHEMA = "cybersand.006b.fixed-work-application.v2"
TOP = set("schema checks failures fixture recipe workers_requested ticks_requested warmup_requested platform engine "
          "display_server source_revision frame_intervals_usec shutdown_usec result scope execution_id requested_arm "
          "wait_policy_before wait_policy_after".split())
RESULT = set("target_tick first_tick actual_last_tick warmup_ticks world_generation trace_generation "
             "physical_hash_after_first_tick physical_hash_after_last_tick physical_hash_version final_hash_cost_usec "
             "events native_failed terminal_fence production_acceptance trace_dropped thread_accounting_begin thread_accounting_end".split())
EVENT = set("kind start_usec completed_usec worker_turn_started_usec tick_index world_generation revision body_sample "
            "offered_body_sample body_publication offered_body_publication requested_hz requested_interval_usec "
            "sample_wake deadline_usec lateness_usec scheduler_overruns".split())
RECIPE = set("version extent actors next_id selected edits response liquid_policy normalize rule_radius source material brush fire".split())
WAIT_COUNTERS = set("""calls completed_calls requested_total_usec requested_max_usec returned_deadline
returned_notification returned_spurious returned_fallback concurrent_wait_refusals call_duration_total_nsec
call_duration_max_nsec last_call_started_nsec last_call_completed_nsec last_request_usec last_result
event_create_calls event_create_failures event_create_duration_nsec event_create_error timer_create_calls
timer_create_failures timer_create_duration_nsec timer_create_error timer_requested_flags notify_calls
event_set_calls event_set_failures event_set_duration_total_nsec event_set_duration_max_nsec last_event_set_error
arm_calls arm_failures arm_duration_total_nsec arm_duration_max_nsec last_arm_error last_armed_usec
wait_multiple_calls wait_multiple_failures wait_duration_total_nsec wait_duration_max_nsec last_wait_started_nsec
last_wait_completed_nsec last_wait_result last_wait_error cancel_calls cancel_failures last_cancel_error
fallback_calls fallback_requested_total_usec fallback_duration_total_nsec fallback_duration_max_nsec last_fallback_reason
portable_create_calls portable_create_failures portable_create_error portable_wait_calls portable_wait_failures
portable_notify_failures last_portable_error retained_poll_calls retained_poll_requested_total_usec
retained_poll_duration_total_nsec retained_poll_duration_max_nsec""".split())
WAIT_FIELDS = WAIT_COUNTERS | set("""schema sequence available wait_active native_clock_period_numerator
native_clock_period_denominator bridge_calls last_entry_godot_usec last_deadline_godot_usec last_remaining_usec""".split())
# Last-result/error/request gauges may legitimately fall. Accumulating counts,
# maxima and durations must not. A live before snapshot is not a transaction;
# only the joined after snapshot receives exact population equalities.
WAIT_MONOTONIC = {k for k in WAIT_COUNTERS if not k.startswith("last_")} | {"sequence", "bridge_calls"}
THREAD_POLICY_FIELDS = {"priority_valid", "relative_priority", "process_priority_class", "dynamic_boost_disabled",
                        "priority_query_error", "process_class_query_error", "boost_query_error"}
THREAD_CLOCK_FIELDS = {"qpc_valid", "qpc_frequency", "qpc_before", "qpc_after", "clock_godot_usec"}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def unique(pairs):
    out = {}
    for key, value in pairs:
        require(key not in out, "duplicate JSON key: " + key)
        out[key] = value
    return out


def integer(value, low=0, high=2**63-1):
    return type(value) is int and low <= value <= high


def read_thread_clock(accounts, platform, begin_godot_usec, end_godot_usec):
    """Bound the actual paired Windows clocks; preserve legacy no-join records.

    Pinned Godot OS_Windows::get_ticks_usec is floor((QPC-origin)*1e6/F).
    Each v2 native observation brackets that actual Godot call with raw QPC.
    Integer arithmetic retains microsecond quantization and observation width.
    """
    schemas = {a["schema"] for a in accounts}
    require(len(schemas) == 1, "Native accounting schema changed across observation")
    if schemas == {"cybersand.native-owner-thread-accounting.v1"}:
        return None
    require(schemas in ({"cybersand.native-owner-thread-accounting.v2"},{"cybersand.native-owner-thread-accounting.v3"}), "Unknown accounting clock schema")
    for a in accounts:
        require(type(a["qpc_valid"]) is bool and all(integer(a[k]) for k in THREAD_CLOCK_FIELDS-{"qpc_valid"}),
                "Actual native clock witness scalar type")
        if a["qpc_valid"]:
            require(platform=="Windows" and a["qpc_frequency"]>0 and 0<a["qpc_before"]<=a["qpc_after"]
                    and 0<a["clock_godot_usec"]<=a["observed_godot_usec"], "Invalid paired QPC/Godot witness")
        else:
            require(all(a[k]==0 for k in THREAD_CLOCK_FIELDS-{"qpc_valid"}), "Unavailable QPC witness fabricated values")
    require(accounts[0]["qpc_valid"]==accounts[1]["qpc_valid"], "QPC witness availability changed")
    if not accounts[0]["qpc_valid"]:
        return {"available":False,"reason":"Native paired QPC witness unavailable","epoch_equated":False}
    frequency=accounts[0]["qpc_frequency"]
    require(integer(begin_godot_usec,1) and integer(end_godot_usec,begin_godot_usec),
            "Invalid native work clock interval")
    # Below 1 MHz, a microsecond timestamp can be unreachable. Keep the exact
    # quantization domain rather than admitting an empty underlying QPC bin.
    stamps=[a["clock_godot_usec"] for a in accounts]+[begin_godot_usec,end_godot_usec]
    require(all((g*frequency+999_999)//1_000_000 < ((g+1)*frequency+999_999)//1_000_000 for g in stamps),
            "Godot timestamp has no representable QPC tick")
    require(accounts[1]["qpc_frequency"]==frequency
            and accounts[0]["qpc_after"]<accounts[1]["qpc_before"], "Clock frequency/order changed")
    lower=[];upper=[]
    for a in accounts:
        lower.append((a["qpc_before"]*1_000_000-(a["clock_godot_usec"]+1)*frequency)//1_000_000+1)
        upper.append((a["qpc_after"]*1_000_000-a["clock_godot_usec"]*frequency)//1_000_000)
    origin_low,origin_high=max(lower),min(upper)
    require(0<=origin_low<=origin_high, "Paired native clock observations have no consistent origin")
    def bounds(t):
        return [origin_low+(t*frequency+999_999)//1_000_000,
                origin_high+((t+1)*frequency+999_999)//1_000_000-1]
    return {"available":True,"frequency":frequency,"godot_qpc_origin_bounds":[origin_low,origin_high],
            "measured_native_begin_qpc_bounds":bounds(begin_godot_usec),
            "measured_native_end_qpc_bounds":bounds(end_godot_usec),
            "cpu_observation_qpc_brackets":[[a["qpc_before"],a["qpc_after"]] for a in accounts],
            "clock_model":"Actual paired reads and pinned Godot microsecond-quantized QPC offset",
            "epoch_equated":False,"source_clock_implementation":"Godot 5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88 OS_Windows::get_ticks_usec"}


def distribution(values):
    require(values and all(type(v) in (int, float) and math.isfinite(v) for v in values), "invalid distribution")
    ordered = sorted(values)
    return {"count":len(values), "minimum":ordered[0], "mean":statistics.fmean(values),
            "p50":ordered[math.ceil(len(values)*.50)-1], "p95":ordered[math.ceil(len(values)*.95)-1],
            "p99":ordered[math.ceil(len(values)*.99)-1], "worst":ordered[-1], "percentile_method":"nearest-rank"}


def canonical_sha(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def read(path, expected_source=None):
    path = Path(path)
    raw = path.read_bytes()
    require(len(raw) <= 32*1024*1024, "unbounded observation")
    d = json.loads(raw, object_pairs_hook=unique, parse_constant=lambda x: (_ for _ in ()).throw(ValueError(x)))
    modern=type(d) is dict and d.get("schema")=="cybersand.006b.fixed-work-application.v3"
    require(type(d) is dict and ((not modern and set(d)==TOP and d["schema"]==SCHEMA)
            or (modern and set(d)==TOP|{"owner_policy_before","owner_policy_after"})), "observation schema")
    require(integer(d["checks"], 1, 1000) and d["failures"] == [], "failed application observation")
    require(d["fixture"] in ("wall", "sand_water"), "fixture scope")
    require(integer(d["workers_requested"], 1, 32), "worker population")
    count, warmup = d["ticks_requested"], d["warmup_requested"]
    require(integer(count, 2, 3600) and integer(warmup, 2, 600), "fixed-work bounds")
    require(type(d["source_revision"]) is str and re.fullmatch(r"[0-9a-f]{40}", d["source_revision"]), "source identity")
    if expected_source:
        require(d["source_revision"] == expected_source, "unexpected application source")
    require(d["engine"] == "4.7-stable (official)", "original engine version")
    require(type(d["execution_id"]) is str and re.fullmatch(r"[0-9a-f]{32}", d["execution_id"]), "unique execution identity")
    require(d["requested_arm"] in ("observation", "reference", "candidate"), "requested control arm")
    for label in ("wait_policy_before", "wait_policy_after"):
        policy = d[label]
        require(type(policy) is dict and set(policy) in ({"mode", "requested_mode", "slice_usec", "binding_available",
                "instance_available", "deadline_wait_available", "statistics"}, {"mode", "requested_mode", "slice_usec", "binding_available",
                "instance_available", "deadline_wait_available", "statistics", "clip_final_slice"}), "wait policy schema")
        require(policy["mode"] in ("published_poll", "native_inner_poll", "interruptible_sliced_deadline", "interruptible_remaining_deadline")
                and integer(policy["slice_usec"], 1, 16667) and type(policy["binding_available"]) is bool
                and type(policy["statistics"]) is dict, "effective wait policy")
        require(policy["requested_mode"] in ("", "published_poll", "native_inner_poll", "interruptible_sliced_deadline", "interruptible_remaining_deadline")
                and type(policy["instance_available"]) is bool and type(policy["deadline_wait_available"]) is bool,
                "wait instance capability")
        require(policy["mode"] == "published_poll" or policy["binding_available"] is True, "candidate binding unavailable")
        require(policy["mode"] == "published_poll" or policy["instance_available"] is True, "candidate instance unavailable")
        require(policy["mode"] not in ("interruptible_sliced_deadline", "interruptible_remaining_deadline") or policy["deadline_wait_available"] is True,
                "event deadline path unavailable")
        remaining = policy["mode"] == "interruptible_remaining_deadline"
        require(policy["slice_usec"] == (16667 if remaining else 250), "actual wait slice bound changed")
        require(not remaining or "clip_final_slice" in policy, "remaining wait lacks explicit clipping witness")
        if "clip_final_slice" in policy:
            require(type(policy["clip_final_slice"]) is bool and policy["clip_final_slice"] is remaining,
                    "actual final-slice clipping policy changed")
    require(all(d["wait_policy_before"][k] == d["wait_policy_after"][k]
                for k in ("mode", "requested_mode", "slice_usec", "binding_available",
                          "instance_available", "deadline_wait_available")),
            "wait strategy changed during fixed work")
    require(d["requested_arm"] == "observation" or
            (d["requested_arm"] == "reference" and d["wait_policy_after"]["mode"] == "published_poll") or
            (d["requested_arm"] == "candidate" and d["wait_policy_after"]["mode"] != "published_poll"),
            "requested arm differs from effective wait strategy")
    require(d["platform"] in ("Windows", "Linux") and type(d["display_server"]) is str
            and d["display_server"].lower() in ("headless", "windows", "x11", "wayland"), "platform scope")
    policies = [d["wait_policy_before"], d["wait_policy_after"]]
    path_witness = {"available":False, "scope":"No candidate wait instance was used"}
    if policies[0]["instance_available"]:
        require(all(p["binding_available"] for p in policies), "wait instance has no native binding")
        before, after = [p["statistics"] for p in policies]
        for stats, policy in zip((before, after), policies):
            require(set(stats) == WAIT_FIELDS and stats["schema"] == "cybersand.native-cadence-wait.v1",
                    "native wait statistics schema")
            require(type(stats["available"]) is bool and type(stats["wait_active"]) is bool
                    and stats["available"] == policy["deadline_wait_available"], "native wait capability witness")
            require(all(integer(stats[k]) for k in WAIT_FIELDS - {"schema", "available", "wait_active"}),
                    "native wait statistics integer types")
            require(stats["native_clock_period_numerator"] > 0 and stats["native_clock_period_denominator"] > 0,
                    "native wait monotonic clock period")
        require(all(after[k] >= before[k] for k in WAIT_MONOTONIC), "native wait counters decreased")
        require(all(after[k] == before[k] for k in ("native_clock_period_numerator", "native_clock_period_denominator")),
                "native wait clock identity changed")
        require(after["wait_active"] is False, "native wait owner did not join")
        require(after["calls"] == after["completed_calls"] == sum(after[k] for k in
                ("returned_deadline", "returned_notification", "returned_spurious", "returned_fallback", "concurrent_wait_refusals")),
                "joined native wait call accounting")
        require(after["sequence"] == after["notify_calls"], "joined native notification accounting")
        require(after["last_call_started_nsec"] <= after["last_call_completed_nsec"]
                and after["last_wait_started_nsec"] <= after["last_wait_completed_nsec"], "joined native wait clock order")
        for prefix in ("call", "event_set", "arm", "wait", "fallback", "retained_poll"):
            require(after[prefix+"_duration_max_nsec"] <= after[prefix+"_duration_total_nsec"], "native wait duration accounting")
        for prefix in ("event_create", "timer_create", "event_set", "arm", "wait_multiple", "cancel",
                       "portable_create", "portable_wait"):
            require(after[prefix+"_failures"] <= after[prefix+"_calls"], "native wait failure accounting")
        require(after["last_result"] <= 4 and after["last_fallback_reason"] <= 8 and after["last_remaining_usec"] <= 1_000_000,
                "native wait bounded result and remaining budget")
        mode = policies[0]["mode"]
        if mode != "published_poll":
            remaining = mode == "interruptible_remaining_deadline"
            require(policies[0]["slice_usec"] == (16667 if remaining else 250)
                    and policies[0]["requested_mode"] == mode, "candidate bounded policy provenance")
            require(after["bridge_calls"] > before["bridge_calls"] and after["calls"] > before["calls"],
                    "candidate native bridge and slice path did not execute")
            if remaining:
                require(after["calls"] <= after["requested_total_usec"] <= after["calls"]*16667
                        and 1 <= after["requested_max_usec"] <= 16667,
                        "candidate bounded remaining slice accounting")
            else:
                require(after["requested_total_usec"] == after["calls"]*250 and after["requested_max_usec"] == 250,
                        "candidate full250us slice accounting")
            require(after["concurrent_wait_refusals"] == 0, "candidate had concurrent native owners")
            if mode == "native_inner_poll":
                path_counter = "retained_poll_calls"
                require(after[path_counter] > before[path_counter]
                        and after["retained_poll_requested_total_usec"] == after[path_counter]*250,
                        "retained-helper invocation witness absent")
                require(after["wait_multiple_calls"] == after["portable_wait_calls"] == after["arm_calls"] == 0,
                        "retained-helper arm used a different wait mechanism")
            else:
                path_counter = "wait_multiple_calls" if d["platform"] == "Windows" else "portable_wait_calls"
                require(after[path_counter] > before[path_counter] and after["retained_poll_calls"] == 0,
                        "event deadline wait invocation witness absent")
                require(after["portable_wait_calls" if d["platform"] == "Windows" else "wait_multiple_calls"] == 0,
                        "event wait witness belongs to another platform")
            path_witness = {"available":True, "effective_mode":mode,
                "bridge_call_delta":after["bridge_calls"]-before["bridge_calls"],
                "inner_slice_call_delta":after["calls"]-before["calls"],
                "mechanism_counter":path_counter, "mechanism_call_delta":after[path_counter]-before[path_counter],
                "scope":"Pre-arm to post-stop status interval includes warmup and retirement; not measured-tick-only CPU accounting"}
    else:
        require(all(p["statistics"] == {} and p["deadline_wait_available"] is False for p in policies),
                "native wait statistics without an instance")
    require(integer(d["shutdown_usec"]) and d["shutdown_usec"] < 120_000_000, "shutdown observation")
    require(type(d["scope"]) is str and "no original Mature qualification" in d["scope"], "scope statement")
    recipe = d["recipe"]
    require(type(recipe) is dict and set(recipe) == RECIPE, "recipe schema")
    require(all(integer(recipe[k]) for k in ("version", "next_id", "selected", "rule_radius", "material", "brush")), "recipe scalar types")
    require(type(recipe["extent"]) is list and len(recipe["extent"]) == 2
            and all(integer(v, 1) for v in recipe["extent"]), "extent scalar types")
    require(type(recipe["edits"]) is list and all(type(row) is list and len(row) == 5
            and all(integer(v) for v in row) for row in recipe["edits"]), "edit scalar types")
    require(recipe["extent"] == [2048, 1024] and recipe["version"] == 2 and recipe["actors"] == []
            and recipe["source"] == [] and recipe["next_id"] == 1 and recipe["selected"] == 0
            and recipe["response"] == "LA-SELECTIVE" and recipe["normalize"] is False
            and recipe["rule_radius"] == 2 and recipe["material"] == 2 and recipe["brush"] == 8
            and recipe["fire"] is False, "original companion recipe changed")
    edits = [[0,1000,2048,24,58], [0,0,4,1000,58], [2044,0,4,1000,58]]
    if d["fixture"] == "sand_water":
        edits += [[64,256,256,96,2], [512,768,256,128,3]]
    require(recipe["edits"] == edits, "physical fixture geometry changed")
    require(type(recipe["liquid_policy"]) is list and recipe["liquid_policy"]
            and all(integer(v, -(2**31), 2**31-1) for v in recipe["liquid_policy"]), "liquid policy identity")
    result = d["result"]
    require(type(result) is dict and set(result) == RESULT, "completion schema")
    require(result["production_acceptance"] is False and result["native_failed"] is False,
            "observation cannot grant production acceptance")
    require(result["terminal_fence"] == "exclusive_owner_running_false_after_exact_completed_tick", "terminal fence")
    require(all(integer(result[k], 1) for k in ("first_tick", "actual_last_tick", "target_tick", "warmup_ticks")), "completion scalar types")
    require(result["first_tick"] == 1 and result["actual_last_tick"] == count+warmup
            and result["target_tick"] == count+warmup and result["warmup_ticks"] == warmup, "native work count")
    for key in ("world_generation", "trace_generation", "physical_hash_version"):
        require(integer(result[key], 1), "positive completion identity: " + key)
    require(integer(result["trace_dropped"], 0, 0) and integer(result["final_hash_cost_usec"]), "bounded complete trace")
    for key in ("physical_hash_after_first_tick", "physical_hash_after_last_tick"):
        require(type(result[key]) is str and re.fullmatch(r"[0-9a-f]{16}", result[key]), "physical hash: " + key)
    events = result["events"]
    require(type(events) is list and len(events) == count+warmup, "complete actual native executions")
    prior = None
    for i, e in enumerate(events):
        require(type(e) is dict and set(e) in (EVENT, EVENT | {"wait_boundaries"}), "native event schema")
        require(e["kind"] == "native_tick" and e["sample_wake"] is True, "ordinary native owner route")
        for key in EVENT - {"kind", "sample_wake"}:
            require(integer(e[key], -1 if key in ("body_sample", "offered_body_sample") else 0), "native scalar: " + key)
        require(e["tick_index"] == i+1 and e["world_generation"] == result["world_generation"], "contiguous generation-bound native work")
        require(e["body_sample"] == -1 and e["offered_body_sample"] == -1, "unexpected mechanical sample")
        require(e["requested_hz"] == 60 and e["requested_interval_usec"] == 16667, "cadence policy changed")
        require(e["deadline_usec"] <= e["worker_turn_started_usec"] <= e["start_usec"] <= e["completed_usec"], "native clock order")
        require(e["lateness_usec"] == max(0, e["start_usec"]-e["deadline_usec"]), "reported deadline error")
        if prior:
            require(e["start_usec"] >= prior["completed_usec"] and e["scheduler_overruns"] >= prior["scheduler_overruns"],
                    "native monotonic execution")
            resets = e["scheduler_overruns"]-prior["scheduler_overruns"]
            require(resets in (0, 1), "single original debt decision per native turn")
            if resets == 0:
                require(e["deadline_usec"] == prior["deadline_usec"]+16667, "original deadline advancement")
            else:
                require(e["deadline_usec"] > prior["deadline_usec"]+4*16667, "original strict three-interval debt reset")
        prior = e
    frames = d["frame_intervals_usec"]
    require(type(frames) is list and 0 < len(frames) <= 100_000
            and all(integer(v, 1, 120_000_000) for v in frames), "bounded application frame observations")
    measured = events[warmup:]
    elapsed = measured[-1]["completed_usec"]-events[warmup-1]["completed_usec"]
    require(elapsed > 0, "positive fixed-work duration")
    account = [result["thread_accounting_begin"], result["thread_accounting_end"]]
    require(all(type(a) is dict and type(a.get("valid")) is bool and integer(a.get("observed_godot_usec")) for a in account),
            "thread accounting schema")
    require(account[0]["valid"] == account[1]["valid"], "thread accounting availability changed")
    require(account[0]["observed_godot_usec"] >= events[warmup-1]["completed_usec"]
            and account[0]["observed_godot_usec"] <= measured[0]["start_usec"]
            and account[1]["observed_godot_usec"] >= measured[-1]["completed_usec"], "thread accounting window")
    thread_cpu_ms = None
    thread_cycles = None
    clock_witness = None
    if account[0]["valid"]:
        fields = set("schema valid cycles_valid effective_accounting_resolution_known cpu_nanoseconds cycles thread_id process_id method observed_godot_usec".split())
        for a in account:
            expected = fields
            if a.get("schema") in {"cybersand.native-owner-thread-accounting.v2","cybersand.native-owner-thread-accounting.v3"}:
                expected |= THREAD_CLOCK_FIELDS
            if a.get("schema")=="cybersand.native-owner-thread-accounting.v3": expected |= THREAD_POLICY_FIELDS
            require(set(a) == expected and a["schema"] in {"cybersand.native-owner-thread-accounting.v1","cybersand.native-owner-thread-accounting.v2","cybersand.native-owner-thread-accounting.v3"}
                    and type(a["cycles_valid"]) is bool and a["effective_accounting_resolution_known"] is False,
                    "thread accounting provenance")
            require(all(integer(a[k]) for k in ("cpu_nanoseconds", "cycles", "thread_id", "process_id")), "thread accounting scalar")
            require(a["thread_id"] > 0 and a["process_id"] > 0, "actual native-owner identity")
            require(a["method"] == ("GetThreadTimes" if d["platform"] == "Windows" else "CLOCK_THREAD_CPUTIME_ID"),
                    "native-owner accounting method does not match platform")
            require(a["cycles_valid"] or a["cycles"] == 0, "cycles without an available counter")
            require(d["platform"] != "Linux" or a["cycles_valid"] is False, "unsupported Linux cycle counter")
        require(all(p["binding_available"] for p in policies), "thread accounting without native binding")
        require(all(account[0][k] == account[1][k] for k in ("thread_id", "process_id", "method", "cycles_valid")),
                "thread accounting identity changed")
        require(account[1]["cpu_nanoseconds"] >= account[0]["cpu_nanoseconds"], "thread CPU monotonicity")
        thread_cpu_ms = (account[1]["cpu_nanoseconds"]-account[0]["cpu_nanoseconds"])/1e6
        if account[0]["cycles_valid"]:
            require(account[1]["cycles"] >= account[0]["cycles"], "thread cycles monotonicity")
            thread_cycles = account[1]["cycles"]-account[0]["cycles"]
        if account[0]["schema"]=="cybersand.native-owner-thread-accounting.v3":
            read_production_policy.read_account_policy(account,d["platform"])
        clock_witness=read_thread_clock(account,d["platform"],events[warmup-1]["completed_usec"],measured[-1]["completed_usec"])
    else:
        require(all(set(a) == {"valid", "reason", "observed_godot_usec"}
                    and a["reason"] == "accounting_binding_unavailable" for a in account), "unavailable accounting reason")
    gaps = [b["start_usec"]-a["start_usec"] for a,b in zip(measured, measured[1:])]
    identity = {"fixture":d["fixture"], "recipe_sha256":canonical_sha(recipe), "workers_requested":d["workers_requested"],
                "first_tick":result["first_tick"], "last_tick":result["actual_last_tick"], "warmup":warmup,
                "measured_ticks":count, "physical_hash_version":result["physical_hash_version"],
                "physical_hash_after_first_tick":result["physical_hash_after_first_tick"],
                "physical_hash_after_last_tick":result["physical_hash_after_last_tick"]}
    readback={"schema":"cybersand.006b.fixed-work-readback.v1", "raw_sha256":hashlib.sha256(raw).hexdigest(),
            "source":d["source_revision"], "engine":d["engine"], "platform":d["platform"],
            "execution_id":d["execution_id"], "requested_arm":d["requested_arm"],
            "wait_policy_before":d["wait_policy_before"], "wait_policy_after":d["wait_policy_after"],
            "native_wait_path_witness":path_witness,
            "display_server":d["display_server"], "identity":identity, "identity_sha256":canonical_sha(identity),
            "elapsed_seconds":elapsed/1e6, "completed_native_ticks":count,
            "fixed_work_ticks_per_second":count*1e6/elapsed,
            "native_start_cadence_hz":(count-1)*1e6/(measured[-1]["start_usec"]-measured[0]["start_usec"]),
            "native_start_intervals_ms":distribution([v/1000 for v in gaps]),
            "native_computation_ms":distribution([(e["completed_usec"]-e["start_usec"])/1000 for e in measured]),
            "deadline_error_ms":distribution([e["lateness_usec"]/1000 for e in measured]),
            "fixed_schedule_drift_ms":distribution([(e["start_usec"]-measured[0]["start_usec"]-i*16667)/1000
                                                    for i,e in enumerate(measured)]),
            "backlog_resets":measured[-1]["scheduler_overruns"]-events[warmup-1]["scheduler_overruns"],
            "worker_cpu_ms":thread_cpu_ms, "worker_cpu_percent_of_core":None if thread_cpu_ms is None else thread_cpu_ms*100_000/elapsed,
            "worker_cycles":thread_cycles, "effective_cpu_accounting_resolution_known":False,
            "application_frame_intervals_ms":distribution([v/1000 for v in frames]),
            "shutdown_ms":d["shutdown_usec"]/1000, "excluded_final_hash_ms":result["final_hash_cost_usec"]/1000,
            "graphical":d["display_server"].lower() != "headless", "original_mature_qualification":False,
            "timer_expiration_attribution":False, "wake_to_resumption_attribution":False}
    if clock_witness is not None:
        readback.update(schema="cybersand.006b.fixed-work-readback.v2",native_clock_join=clock_witness)
    if modern:
        readback.update(schema="cybersand.006b.fixed-work-readback.v3",
            owner_policy_before=d["owner_policy_before"],owner_policy_after=d["owner_policy_after"],
            owner_policy_witness=read_production_policy.read(d["owner_policy_before"],d["owner_policy_after"],
                d["platform"],account,clock_witness))
    return readback


def compare(paths):
    require(len(paths) == 4, "balanced ABBA requires four actual observations")
    rows = [read(path) for path in paths]
    require(len({r["execution_id"] for r in rows}) == 4 and len({r["raw_sha256"] for r in rows}) == 4,
            "distinct actual executions required")
    require(len({r["identity_sha256"] for r in rows}) == 1, "unequal actual physical work")
    require(len({(r["engine"],r["platform"],r["display_server"]) for r in rows}) == 1, "unequal application environment")
    return {"schema":"cybersand.006b.fixed-work-equality.v1", "status":"EQUAL_WORK_ONLY",
            "observed_order":[r["requested_arm"] for r in rows], "actual_physical_work_equal":True,
            "runs":rows, "host_and_binary_custody":"Must be joined to the campaign execution receipt",
            "balanced_abba_admitted":False, "original_mature_qualification":False}


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("paths", type=Path, nargs="+")
    p.add_argument("--output", type=Path)
    args = p.parse_args()
    result = read(args.paths[0]) if len(args.paths) == 1 else compare(args.paths)
    text = json.dumps(result, indent=2, sort_keys=True)+"\n"
    if args.output:
        args.output.write_text(text)
    else:
        print(text, end="")
