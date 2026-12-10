#!/usr/bin/env python3
"""Synthetic scope-receipt adversaries, never original graphical execution credit."""
from __future__ import annotations
import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import sys

SOURCE = "a"*40
PROCESS = {"engine_process":{"available":True,"pid":42,"start_id":10_000}}


def load(name,path):
    spec=importlib.util.spec_from_file_location(name,path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    return module


def assign(path,value):
    def mutate(rows):
        item=rows
        for key in path[:-1]:item=item[key]
        item[path[-1]]=value
    return mutate


def main(args):
    sys.path.insert(0,str(args.driver.resolve().parent))
    reader=load("original_scope_reader",args.driver)
    controls=load("production_fixture",args.driver.parent/"timing_production_policy_controls.py")
    def fixture(requested="owner_plus_one"):
        before,after,_,accounts,_=controls.fixture(requested=requested)
        for index,a in enumerate(accounts):
            t=200 if index==0 else 1050
            a.update(cycles_valid=False,effective_accounting_resolution_known=False,
                     cpu_nanoseconds=100*(index+1),cycles=0,method="GetThreadTimes",
                     observed_godot_usec=t+1,qpc_valid=True,qpc_frequency=1_000_000,
                     qpc_before=t,qpc_after=t,clock_godot_usec=t)
        accounts[1]["relative_priority"]=0
        return [{"schema":"cybersand.006b.owner-policy-scope-trace.v1","event":event,
                 "source_revision":SOURCE,"worker_instance_id":-9223371937382660462,
                 "policy":policy,"accounting":account,"scope":"Synthetic original-scope control"}
                for event,policy,account in zip(("entered","finished"),(before,after),accounts)]
    def encode(rows):return "\n".join(reader.PREFIX+json.dumps(row,separators=(",",":")) for row in rows)
    def read(rows,requested="owner_plus_one",process=None):
        return reader.scope_trace(encode(rows),SOURCE,requested,process or PROCESS)
    positives=[];rejections=[]
    for requested in ("normal","owner_plus_one"):
        for object_id in (-9223371937382660462,7):
            rows=fixture(requested)
            for row in rows:row["worker_instance_id"]=object_id
            assert read(rows,requested)["complete_scope_count"]==1
            positives.append(requested+"-"+str(object_id))
    rows=fixture();second=copy.deepcopy(rows)
    for row in second:row["policy"]["loop_scope_serial"]=2
    assert read(rows+second)["complete_scope_count"]==2
    positives.append("same-object-joined-restart-serial2")
    cases=[]
    def add(label,mutate,requested="owner_plus_one",process=None):cases.append((label,mutate,requested,process))
    for side in (0,1):
        for key,value in (("valid",1),("cycles_valid",0),("effective_accounting_resolution_known",0),
                          ("priority_valid",1),("dynamic_boost_disabled",0),("qpc_valid",1),
                          ("process_id",True),("thread_id",41.0),("relative_priority",True),
                          ("cpu_nanoseconds",False),("cycles",0.0),("qpc_frequency",1_000_000.0),
                          ("priority_query_error",False),("process_class_query_error",0.0),("boost_query_error",-1),
                          ("process_priority_class",True),("schema","cybersand.native-owner-thread-accounting.v2"),
                          ("method","wall time")):
            add(f"account-{side}-{key}",assign([side,"accounting",key],value))
        add(f"account-{side}-unknown-field",lambda rows,s=side:rows[s]["accounting"].update(unknown=0))
        add(f"trace-{side}-unknown-field",lambda rows,s=side:rows[s].update(unknown=0))
        add(f"wrapper-{side}-unknown-field",lambda rows,s=side:rows[s]["policy"].update(unknown=0))
        for key,value in (("binding_available",1),("instance_available",1),("loop_scope_serial",True),
                          ("requested_environment","normal"),("schema","wrong")):
            add(f"wrapper-{side}-{key}",assign([side,"policy",key],value))
        for key in ("supported","enter_attempted","entered","apply_called","apply_succeeded",
                    "qpc_frequency_valid","binding_identity_checked","binding_identity_valid"):
            add(f"native-{side}-{key}",assign([side,"policy","native",key],False))
        for key in ("main_thread_refused","reenter_refused","thread_terminated","policy_interference","finish_on_other_thread"):
            add(f"native-{side}-{key}",assign([side,"policy","native",key],True))
        for key in reader.owner_reader.ERRORS:
            add(f"native-{side}-{key}",assign([side,"policy","native",key],1))
    for key,value in (("restore_required",False),("handle_open",False),("handle_closed",True),
                      ("restore_called",True),("restore_succeeded",True),("relative_priority_restored",True),
                      ("restore_verified",True),("finish_thread_id",41),("finish_calls",1),
                      ("close_attempts",1),("restore_begin_qpc",1),("exit_code",259)):
        add("active-"+key,assign([0,"policy","native",key],value))
    for key,value in (("restore_required",True),("handle_open",True),("handle_closed",False),
                      ("restore_called",False),("restore_succeeded",False),("relative_priority_restored",False),
                      ("restore_verified",False),("finish_thread_id",42),("restore_attempts",2),
                      ("close_attempts",2),("destructor_restore_attempts",1),("exit_code",0)):
        add("finished-"+key,assign([1,"policy","native",key],value))
    for key in ("before","applied","before_restore","restored"):
        for field,value in (("valid",False),("clock_valid",False),("priority_error",5),("process_priority_class",0x20),
                            ("dynamic_boost_disabled",True),("relative_priority",True)):
            add("snapshot-"+key+"-"+field,assign([1,"policy","native",key,field],value))
    for key in ("process_id","thread_id","thread_creation_filetime","godot_caller_id","godot_main_id","qpc_frequency","apply_begin_qpc","apply_end_qpc"):
        add("copied-"+key,assign([1,"policy","native",key],9999))
    add("actual-engine-pid",lambda rows:None,process={"engine_process":{"available":True,"pid":43,"start_id":10_000}})
    add("thread-predates-engine",lambda rows:None,process={"engine_process":{"available":True,"pid":42,"start_id":20_000}})
    add("unknown-engine-creation",lambda rows:None,process={"engine_process":{"available":True,"pid":42,"start_id":True}})
    add("source-changed",assign([0,"source_revision"],"b"*40))
    add("finish-before-entry",lambda rows:rows.reverse())
    add("missing-finish",lambda rows:rows.pop())
    add("duplicate-entry",lambda rows:rows.insert(1,copy.deepcopy(rows[0])))
    add("overlapping-scope",lambda rows:rows.insert(1,{**copy.deepcopy(rows[0]),"policy":{**rows[0]["policy"],"loop_scope_serial":2}}))
    add("initial-serial2",lambda rows:[row["policy"].update(loop_scope_serial=2) for row in rows])
    add("stale-reused-serial",lambda rows:rows.extend(copy.deepcopy(rows)))
    add("wrong-finished-serial",assign([1,"policy","loop_scope_serial"],2))
    add("boolean-object-id",assign([0,"worker_instance_id"],True))
    add("zero-object-id",assign([0,"worker_instance_id"],0))
    add("out-of-signed-range-object-id",assign([0,"worker_instance_id"],1<<63))
    add("qpc-regressed",assign([1,"accounting","qpc_before"],190))
    add("qpc-godot-no-origin",assign([1,"accounting","clock_godot_usec"],100))
    add("qpc-frequency-changed",assign([1,"accounting","qpc_frequency"],10_000_000))
    add("body-before-apply",lambda rows:rows[0]["accounting"].update(qpc_before=120,qpc_after=120,clock_godot_usec=120,observed_godot_usec=121))
    add("finish-before-restore",lambda rows:rows[1]["accounting"].update(qpc_before=1035,qpc_after=1035,clock_godot_usec=1035,observed_godot_usec=1036))
    add("cpu-regressed",assign([1,"accounting","cpu_nanoseconds"],99))
    add("normal-constructed-instance",assign([0,"policy","instance_available"],True),"normal")
    add("normal-nonnormal-priority",assign([0,"accounting","relative_priority"],1),"normal")
    add("normal-truthy-instance",assign([0,"policy","instance_available"],0),"normal")
    for label,mutate,requested,process in cases:
        rows=fixture(requested);mutate(rows)
        try:read(rows,requested,process)
        except (ValueError,KeyError,TypeError) as error:rejections.append({"label":label,"reason":str(error)})
        else:raise AssertionError("adverse scope accepted: "+label)
    for label,raw in (("duplicate-member",'{"x":0,"x":0}'),("nested-duplicate",'{"x":{"a":0,"a":0}}'),
                      ("NaN",'{"x":NaN}'),("Infinity",'{"x":Infinity}'),("negative-Infinity",'{"x":-Infinity}')):
        try:reader.strict_json(raw)
        except ValueError as error:rejections.append({"label":label,"reason":str(error)})
        else:raise AssertionError("adverse syntax accepted: "+label)
    report={"schema":"cybersand.006b.original-scope-controls.v1","status":"passed",
            "driver_sha256":hashlib.sha256(args.driver.read_bytes()).hexdigest(),
            "policy_reader_sha256":hashlib.sha256(Path(reader.owner_reader.__file__).read_bytes()).hexdigest(),
            "clock_reader_sha256":hashlib.sha256(Path(reader.clock_reader.__file__).read_bytes()).hexdigest(),
            "controls_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "positive_controls":positives,"adverse_rejections":len(rejections),"controls":rejections,
            "scope":"Synthetic scope lifecycle/clock/type/value controls; no actual Windows API, source/binary custody or original graphical fixture credit"}
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:report[k] for k in ("status","adverse_rejections","positive_controls","driver_sha256")}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--driver",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    main(parser.parse_args())
