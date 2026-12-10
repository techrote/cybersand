#!/usr/bin/env python3
"""Synthetic adverse controls for terminal actual-worker-population joins.

These challenge observation identity and native-owner boundaries. They perform
no simulation and confer no Windows, genuine binary or physical-work credit.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path
import types

import qualification_population as target


def fixture(fixed):
    account = {"schema":"cybersand.native-owner-thread-accounting.v3", "valid":True,
        "cycles_valid":True,"effective_accounting_resolution_known":False,
        "cpu_nanoseconds":1000,"cycles":100,"thread_id":43,"process_id":42,
        "method":"GetThreadTimes","observed_godot_usec":100002,
        "qpc_valid":True,"qpc_frequency":10000000,"qpc_before":2000000,"qpc_after":2000019,
        "clock_godot_usec":100001,"priority_valid":True,"relative_priority":0,
        "process_priority_class":32,"dynamic_boost_disabled":False,
        "priority_query_error":0,"process_class_query_error":0,"boost_query_error":0}
    later = dict(account, cpu_nanoseconds=2000, cycles=200, qpc_before=2000200,
                 qpc_after=2000219, clock_godot_usec=100020, observed_godot_usec=100022)
    observation = {"execution_id":"a"*32,"source_revision":target.APPLICATION,"workers_requested":3,
        "result":{"thread_accounting_end":account,"world_generation":7,"trace_generation":8,
        "actual_last_tick":300,"target_tick":300,"physical_hash_after_last_tick":"1234567890123456",
        "physical_hash_version":1}}
    readback = {"identity":{"fixture":"sand_water","workers_requested":3,"first_tick":1,"last_tick":300},
        "native_clock_join":{"available":True,"frequency":10000000,"godot_qpc_origin_bounds":[1000000,1000009]}}
    observer = {"commit":"b"*40,"files":{target.PROBE:"c"*64,target.WORKER:"d"*64}}
    helpers = {target.BASE_WORKER:"e"*64}
    values = {k:0 for k in ("resident_chunks","active_chunks","resident_cell_bytes","active_blocks_after",
        "visited_cells","moved_cells","scheduled_cores","worker_threads_observed","chunk_allocations",
        "temperature_field_allocations","deferred_events_processed")}
    values["worker_threads_observed"] = 2
    statistics = {"ok":True,"completed_tick":300,"limits":{"maximum_chunks":10,"active_chunks":10,
        "active_cores":10,"deferred_events":10,"maximum_explosion_radius":10},"values":values,
        "phase_jobs_last_tick":[1,2,3,4],
        "scope":"completed native tick counts and current storage; worker_threads_observed is maximum distinct task-claiming participants in one dispatch, not utilization",
        "unavailable":["total heap allocations","per-worker utilization","per-worker time share",
                       "pending queue occupancy/high-water","per-cell sleeping status"]}
    wave = {"healthy":True,"enabled":True,"completed_tick":300,"workers_requested":3,
        "workers_observed":2,"maximum_participants":3,"ticks":300,"rounds":900,"last_tasks":10,
        "last_solved_chunks":8,"water_quantity":"32768","task_completion":{"schema":"PUBPRES-TASK-COMPLETION-V1",
        "mode":"actual_tasks","completed_dispatches":1200,"completed_tasks":2400}}
    terminal = {"schema":"cybersand.006b.actual-worker-population-terminal.v1","collection_count":1,
        "collection_started_usec":100010,"collection_completed_usec":100023,"accounting":later,
        "backend":"native-phased","world_instance_id":"-123456789012","world_generation":7,"trace_generation":8,
        "completed_tick":300,"actual_worker_capacity":3,"physical_hash":"1234567890123456",
        "physical_hash_version":1,"retirement_requested":True,"wave":wave,"statistics":statistics,"scope":"synthetic control"}
    document = {"schema":"cybersand.006b.actual-worker-population-observer.v1","execution_id":"a"*32,
        "source_revision":target.APPLICATION,"observer_source_revision":"b"*40,"probe_sha256":"c"*64,
        "worker_sha256":"d"*64,"base_worker_sha256":"e"*64,"terminal":terminal}
    return document, observation, readback, observer, helpers


def main(args):
    fixed, _ = target.application_tools(args.application_root)
    pristine = fixture(fixed)
    positive, negative = [], []
    def validate(data):
        return target.validate_sidecar(*data, fixed)
    original = validate(copy.deepcopy(pristine))
    positive.append({"name":"signed_world_identity_and_partial_participation","status":"PASS"})
    altered = copy.deepcopy(pristine)
    altered[0]["terminal"]["world_instance_id"] = "123456789012"
    target.require(validate(altered)["physical_work_identity_sha256"] == original["physical_work_identity_sha256"],
                   "World object identity was mistaken for physical work")
    positive.append({"name":"different_process_local_object_identity_is_not_physical_state","status":"PASS"})
    altered = copy.deepcopy(pristine)
    altered[0]["terminal"]["wave"]["workers_observed"] = 1
    altered[0]["terminal"]["statistics"]["values"]["worker_threads_observed"] = 1
    result = validate(altered)
    target.require(result["physical_work_identity_sha256"] == original["physical_work_identity_sha256"]
                   and result["observed_participation"] != original["observed_participation"], "Participation difference was normalized or hidden")
    positive.append({"name":"observed_participation_difference_retained_separately","status":"PASS"})
    def replace(path, value):
        def mutation(data):
            row = data
            for part in path[:-1]: row = row[part]
            row[path[-1]] = value
        return mutation
    cases = []
    def adverse(name, path, value): cases.append((name, replace(path, value)))
    for key in ("execution_id","source_revision","observer_source_revision","probe_sha256","worker_sha256","base_worker_sha256"):
        adverse("wrong_"+key,(0,key),"0"*64)
    adverse("unknown_sidecar_schema",(0,"schema"),"unknown")
    adverse("unknown_terminal_schema",(0,"terminal","schema"),"unknown")
    adverse("second_terminal_collection",(0,"terminal","collection_count"),2)
    adverse("boolean_collection_count",(0,"terminal","collection_count"),True)
    adverse("owner_still_running",(0,"terminal","retirement_requested"),False)
    adverse("script_fallback_world",(0,"terminal","backend"),"script")
    for value in ("0", "01", "1.5", "-0", str(2**63), 42):
        adverse("invalid_world_id_"+repr(value),(0,"terminal","world_instance_id"),value)
    for key in ("world_generation","trace_generation","completed_tick","physical_hash_version"):
        adverse("wrong_"+key,(0,"terminal",key),2)
        adverse("bool_"+key,(0,"terminal",key),True)
    adverse("wrong_physical_hash",(0,"terminal","physical_hash"),"0"*16)
    adverse("requested_width_is_not_actual_width",(0,"terminal","actual_worker_capacity"),2)
    adverse("boolean_actual_capacity",(0,"terminal","actual_worker_capacity"),True)
    for key,value in (("process_id",99),("thread_id",99),("valid",False),("schema","cybersand.native-owner-thread-accounting.v1"),
                      ("method","CLOCK_THREAD_CPUTIME_ID"),("cpu_nanoseconds",999),("cycles",99),
                      ("qpc_frequency",1000),("qpc_before",False),("clock_godot_usec",200000),("relative_priority",1)):
        adverse("bad_terminal_account_"+key,(0,"terminal","accounting",key),value)
    adverse("collection_before_terminal_account",(0,"terminal","collection_started_usec"),99999)
    adverse("collection_ends_before_account",(0,"terminal","collection_completed_usec"),100021)
    adverse("collection_order_inverted",(0,"terminal","collection_completed_usec"),1)
    for key,value in (("healthy",False),("enabled",False),("completed_tick",299),("workers_requested",2),
                      ("workers_observed",4),("maximum_participants",4),("ticks",299),("rounds",False),
                      ("last_tasks",-1),("last_solved_chunks",1.5),("water_quantity","01")):
        adverse("bad_wave_"+key,(0,"terminal","wave",key),value)
    for key,value in (("schema","unknown"),("mode","unknown"),("completed_dispatches",False),("completed_tasks",-1)):
        adverse("bad_pool_"+key,(0,"terminal","wave","task_completion",key),value)
    adverse("statistics_failed",(0,"terminal","statistics","ok"),False)
    adverse("statistics_other_tick",(0,"terminal","statistics","completed_tick"),301)
    adverse("different_adapter_participation",(0,"terminal","statistics","values","worker_threads_observed"),3)
    adverse("negative_visited_cells",(0,"terminal","statistics","values","visited_cells"),-1)
    adverse("boolean_native_counter",(0,"terminal","statistics","values","moved_cells"),False)
    adverse("missing_phase",(0,"terminal","statistics","phase_jobs_last_tick"),[1,2,3])
    adverse("fractional_phase_jobs",(0,"terminal","statistics","phase_jobs_last_tick"),[1,2,3,4.5])
    adverse("changed_scope_claim",(0,"terminal","statistics","scope"),"all configured workers were utilized")
    adverse("removed_utilization_limit",(0,"terminal","statistics","unavailable"),[])
    adverse("negative_configured_limit",(0,"terminal","statistics","limits","active_chunks"),-1)
    for name, mutation in cases:
        data = copy.deepcopy(pristine)
        mutation(data)
        try: validate(data)
        except (ValueError, KeyError, TypeError) as error:
            negative.append({"name":name,"status":"REJECTED","reason":str(error)})
        else: raise AssertionError("Adverse observation was admitted: "+name)
    for width in range(1,33):
        target.require(target.assignments(width) == (("reference","candidate") if width%2 else ("candidate","reference")), "AB/BA order differs")
    positive.append({"name":"all32_explicit_AB_BA_width_assignments","status":"PASS"})
    for width in (False,True,0,33,1.0,"1"):
        try: target.assignments(width)
        except ValueError: negative.append({"name":"invalid_width_"+repr(width),"status":"REJECTED"})
        else: raise AssertionError("Invalid worker width accepted")
    target.require(not args.output.exists(),"Refusing to overwrite earlier controls")
    report = {"schema":"cybersand.006b.population-observer-controls.v1","status":"PASS",
        "reader_sha256":target.digest(Path(target.__file__)),"control_sha256":target.digest(Path(__file__)),
        "positive_controls":positive,"negative_controls":negative,"actual_simulation_executed":False,
        "scope":"Synthetic identity/clock/physical-work/participation boundary controls only; no actual Windows or genuine binary execution credit"}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"status":"PASS","positive":len(positive),"rejected":len(negative),"sha256":target.digest(args.output)}))
    return 0


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application-root",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    raise SystemExit(main(parser.parse_args()))
