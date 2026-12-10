#!/usr/bin/env python3
"""Independent policy/custody mutations; no Win32 API is executed here."""
from __future__ import annotations
import argparse
import copy
import json
from pathlib import Path
import sys
import qualification_owner_control_replay as reader


def synchronize_derived(control):
    """Keep descriptive copies coherent so original semantic checks are tested."""
    value = lambda key: {name:control[key][name]["value"] for name in
                        ("relative_thread_priority", "dynamic_boost_disabled", "process_priority_class")}
    hold=(control["restore_begin_qpc"]-control["hold_begin_qpc"])/control["frequency"] if control["frequency"] else 0.0
    changes=control["changes"]
    exposure=(changes[-1]["after_qpc"]-changes[0]["before_qpc"])/control["frequency"] if changes and control["frequency"] else 0.0
    control["actual_hold_seconds"]=hold
    control["changed_policy_exposure_seconds"]=exposure
    control["validation"]={"assigned_policy":control["assigned_policy"],"actual_hold_seconds":hold,
        "changed_policy_exposure_seconds":exposure,"before":value("before"),"applied":value("applied"),
        "restored":value("restored"),"whole_process_policy_changed":False,"production_selection":False}


def main(args):
    sys.path.insert(0,str(args.repo.resolve()/reader.TOOLS))
    import run_fixed_work as fixed
    base=args.campaign.resolve().parent
    document=reader.load(args.campaign)
    positive=reader.load(args.positive)
    producer=positive["producer"]
    inputs=reader.fixed_custody.git_hashes(args.repo.resolve(),fixed.windows.INPUT_SCOPES)
    outer=reader.outer_identity(document,args.repo.resolve(),producer,inputs)
    actual=0
    for group in document["groups"]:
        reader.replay_group(fixed,document,group,base,outer["project"]);actual+=4
    row=document["groups"][0]["executions"][1]
    reference=document["groups"][0]["executions"][0]
    def context(selected=row):
        raw=reader.load(base/selected["directory"]/"actual-fixed-work.json")
        return {"record":copy.deepcopy(selected["control"]),"process":copy.deepcopy(selected["process"]),
                "account":copy.deepcopy(raw["result"]["thread_accounting_begin"]),"execution":selected["execution_id"],
                "assigned":selected["assigned_policy"]}
    def validate(c):return reader.policy(c["record"],c["assigned"],c["execution"],c["process"],c["account"])
    def rc(fn):return lambda c:fn(c["record"])
    controls=[
        ("failed restoration status",rc(lambda r:r.update(status="FAILED"))),
        ("control source substitution",rc(lambda r:r.update(source="0"*40))),
        ("control execution substitution",rc(lambda r:r.update(execution_id="0"*32))),
        ("assignment retagging",rc(lambda r:r.update(assigned_policy="reference"))),
        ("false production selection",rc(lambda r:r.update(production_selection=True))),
        ("retained control error",rc(lambda r:r.update(errors=["injected"]))),
        ("unclosed handles",rc(lambda r:r.update(handles_closed=False))),
        ("application ended during hold",rc(lambda r:r.update(early_application_completion=True))),
        ("changed requested hold",rc(lambda r:r.update(requested_seconds=9.0))),
        ("boolean requested hold",rc(lambda r:r.update(requested_seconds=True))),
        ("boolean QPC frequency",rc(lambda r:r.update(frequency=True))),
        ("zero QPC frequency",rc(lambda r:r.update(frequency=0))),
        ("negative hold begin",rc(lambda r:r.update(hold_begin_qpc=-1))),
        ("float QPC timestamp",rc(lambda r:r.update(hold_begin_qpc=float(r["hold_begin_qpc"])))),
        ("initial relative priority differs",rc(lambda r:r["before"]["relative_thread_priority"].update(value=1))),
        ("initial process priority out of scope",rc(lambda r:r["before"]["process_priority_class"].update(value=0x80))),
        ("changed process priority",rc(lambda r:r["applied"]["process_priority_class"].update(value=0x20))),
        ("changed dynamic boost policy",rc(lambda r:r["applied"]["dynamic_boost_disabled"].update(value=True))),
        ("wrong applied relative priority",rc(lambda r:r["applied"]["relative_thread_priority"].update(value=2))),
        ("relative priority not restored",rc(lambda r:r["restored"]["relative_thread_priority"].update(value=1))),
        ("process policy not restored",rc(lambda r:r["restored"]["process_priority_class"].update(value=0x20))),
        ("boolean priority scalar",rc(lambda r:r["applied"]["relative_thread_priority"].update(value=True))),
        ("policy query failed",rc(lambda r:r["before"]["relative_thread_priority"].update(available=False))),
        ("policy query error",rc(lambda r:r["before"]["relative_thread_priority"].update(error=5))),
        ("boolean query error",rc(lambda r:r["before"]["relative_thread_priority"].update(error=False))),
        ("query-only process mask widened",rc(lambda r:r["before"]["process_query"].update(access_mask=0x1fffff))),
        ("process query missing",rc(lambda r:r["before"]["process_query"].update(available=False))),
        ("changed policy snapshot schema",rc(lambda r:r["before"].update(extra=1))),
        ("boolean owner TID",rc(lambda r:r["native_owner"].update(thread_id=True))),
        ("owner TID differs",rc(lambda r:r["native_owner"].update(thread_id=r["native_owner"]["thread_id"]+1))),
        ("owner PID differs",rc(lambda r:r["native_owner"].update(process_id=r["native_owner"]["process_id"]+1))),
        ("old owner thread lifetime",rc(lambda r:r["native_owner"].update(creation_filetime=r["pre_write_process_join"]["engine_process"]["start_id"]-1))),
        ("unretained owner handle",rc(lambda r:r["native_owner"].update(handle_retained_through_trace=False))),
        ("owner query mask widened",rc(lambda r:r["native_owner"].update(access_mask=0x1fffff))),
        ("owner policy mask widened",rc(lambda r:r["native_owner"].update(policy_handle_access_mask=0x1fffff))),
        ("boolean controller PID",rc(lambda r:r["pre_write_process_join"].update(controller_pid=True))),
        ("controller creation after launcher",rc(lambda r:r["pre_write_process_join"].update(controller_start_id=r["pre_write_process_join"]["engine_process"]["launcher_start_id"]+1))),
        ("wrong controller parent",rc(lambda r:r["pre_write_process_join"].update(launcher_parent_pid=1))),
        ("pre-write engine differs",rc(lambda r:r["pre_write_process_join"]["engine_process"].update(pid=1))),
        ("missing restoration write",rc(lambda r:r["changes"].pop())),
        ("extra restoration write",rc(lambda r:r["changes"].append(copy.deepcopy(r["changes"][-1])))),
        ("raise policy beyond one",rc(lambda r:r["changes"][0].update(requested_relative_priority=2))),
        ("restore API failed",rc(lambda r:r["changes"][1].update(api_success=False,win32_error=5))),
        ("raise API failed",rc(lambda r:r["changes"][0].update(api_success=False,win32_error=5))),
        ("false API error scalar",rc(lambda r:r["changes"][1].update(win32_error=False))),
        ("first write before before-query",rc(lambda r:r["changes"][0].update(before_qpc=r["before"]["begin_qpc"]-1))),
        ("first write ends after applied-query",rc(lambda r:r["changes"][0].update(after_qpc=r["applied"]["end_qpc"]+1))),
        ("applied-query ends after hold",rc(lambda r:r["applied"].update(end_qpc=r["hold_begin_qpc"]+1))),
        ("restore before hold end",rc(lambda r:r["changes"][1].update(before_qpc=r["restore_begin_qpc"]-1))),
        ("restored query predates restore API",rc(lambda r:r["restored"].update(begin_qpc=r["changes"][1]["after_qpc"]-1))),
        ("OS process-tree observer unavailable",lambda c:c["process"]["process_tree_resources"].update(available=False)),
        ("OS process-tree schema changed",lambda c:c["process"]["process_tree_resources"].update(schema="unrelated")),
        ("OS process-tree root lifetime differs",lambda c:c["process"]["process_tree_resources"].update(root_start_id=1)),
        ("OS process lifetime identities absent",lambda c:c["process"]["process_tree_resources"].update(process_identities=[])),
        ("sampled controller parent absent",lambda c:c["process"]["process_tree_resources"].update(samples=[])),
    ]
    def delayed_restore(c):
        r=c["record"];delta=r["frequency"]*2
        for key in ("before_qpc","after_qpc"):r["changes"][1][key]+=delta
        for key in ("begin_qpc","end_qpc"):r["restored"][key]+=delta
    controls.append(("hold remains eight seconds but restore API delayed beyond exposure bound",delayed_restore))
    def coordinated_controller(c):
        r=c["record"]["pre_write_process_join"];r["controller_pid"]+=1;r["launcher_parent_pid"]=r["controller_pid"]
    controls.append(("coordinated controller retag differs from actual launcher samples",coordinated_controller))
    results=[]
    for label, mutate in controls:
        c=context();mutate(c)
        synchronize_derived(c["record"])
        try:validate(c)
        except (ValueError,KeyError,TypeError) as error:results.append({"control":label,"rejected":True,"reason":str(error)})
        else:raise AssertionError("Unsafe policy accepted: "+label)
    for key,value in (("actual_hold_seconds",float("nan")),("changed_policy_exposure_seconds",float("inf"))):
        c=context();c["record"][key]=value
        try:validate(c)
        except (ValueError,KeyError,TypeError) as error:results.append({"control":"nonfinite "+key,"rejected":True,"reason":str(error)})
        else:raise AssertionError("Nonfinite policy timing accepted")
    c=context(reference);c["record"]["changes"]=copy.deepcopy(row["control"]["changes"]);synchronize_derived(c["record"])
    try:validate(c)
    except (ValueError,KeyError,TypeError) as error:results.append({"control":"reference arm silently writes priority","rejected":True,"reason":str(error)})
    else:raise AssertionError("Reference arm policy writes accepted")
    group_controls=[
        ("missing ABBA arm",lambda g:g["executions"].pop()),
        ("wrong arm order",lambda g:g["executions"][1].update(assigned_policy="reference")),
        ("reused execution UUID",lambda g:g["executions"][1].update(execution_id=g["executions"][0]["execution_id"])),
        ("boolean worker count",lambda g:g.update(workers=True)),
        ("wrong physical tick count",lambda g:g.update(ticks=599)),
        ("wrong warmup work",lambda g:g.update(warmup=119)),
        ("changed native binary after process",lambda g:g["executions"][0]["binary_after"]["native"].update(sha256="0"*64)),
        ("selected native wait mode differs",lambda g:g["executions"][0]["selected_environment"].update(CYBERSAND_NATIVE_CADENCE_MODE="native_inner_poll")),
        ("original watchdog scaled",lambda g:g["executions"][0]["selected_environment"].update(CYBERSAND_CI_WATCHDOG_SCALE="2")),
        ("unrelated raw bytes",lambda g:g["executions"][0].update(raw_sha256="0"*64)),
        ("unrelated marker bytes",lambda g:g["executions"][0].update(marker_sha256="0"*64)),
        ("unrelated control bytes",lambda g:g["executions"][0].update(control_sha256="0"*64)),
        ("false observation arm",lambda g:g["executions"][0]["readback"].update(requested_arm="reference")),
        ("duplicate command override",lambda g:g["executions"][0]["process"]["command"].append("--006b-ticks=599")),
        ("supervisor failed",lambda g:g["executions"][0]["process"].update(status="failed")),
        ("false natural completion",lambda g:g["executions"][0]["process"].update(natural_completion=False)),
        ("altered original log",lambda g:g["executions"][0]["process"].update(log_sha256="0"*64)),
        ("engine binary path substitution",lambda g:g["executions"][0]["process"]["engine_process"].update(executable="D:\\other.exe")),
        ("false fixed-work ratio",lambda g:g.update(fixed_work_speed_ratio=2.0)),
    ]
    for label,mutate in group_controls:
        bad=copy.deepcopy(document["groups"][0]);mutate(bad)
        try:reader.replay_group(fixed,document,bad,base,outer["project"])
        except (ValueError,KeyError,TypeError) as error:results.append({"control":label,"rejected":True,"reason":str(error)})
        else:raise AssertionError("Unsafe campaign custody accepted: "+label)
    outer_controls=[
        ("different observer commit",lambda d:d["observer"].update(commit="0"*40)),
        ("different application commit",lambda d:d["source"].update(commit="0"*40)),
        ("different application helper",lambda d:d["application_tools"].update({reader.TOOLS+"run_fixed_work.py":"0"*64})),
        ("different native producer",lambda d:d["runtime"].update(runtime_source_commit="0"*40)),
        ("different engine pin",lambda d:d["engine"].update(runtime_sha256="0"*64)),
        ("plan changes native wait mode",lambda d:d["plan"].update(wait_mode="native_inner_poll")),
        ("plan changes intervention",lambda d:d["plan"].update(priority_hold_seconds=9.0)),
        ("different artifact source run",lambda d:d.update(run_id="0")),
        ("unrequested production selection",lambda d:d.update(production_selection=True)),
        ("missing original group",lambda d:d["groups"].pop()),
    ]
    for label,mutate in outer_controls:
        bad=copy.deepcopy(document);mutate(bad)
        try:reader.outer_identity(bad,args.repo.resolve(),producer,inputs)
        except (ValueError,KeyError,TypeError) as error:results.append({"control":label,"rejected":True,"reason":str(error)})
        else:raise AssertionError("Unsafe outer identity accepted: "+label)
    output={"schema":"cybersand.006b.owner-control-independent-adversaries.v1","status":"PASSED",
            "reader_sha256":reader.sha(reader.__file__),"controls_sha256":reader.sha(__file__),
            "actual_positive_processes":actual,"actual_positive_campaign_sha256":reader.sha(args.campaign),
            "negative_controls_rejected":len(results),"controls":results,
            "scope":"Value/custody adversaries only, no Win32 API execution and no original receipt changes",
            "independent_scope_correction":reader.OBSERVED_SCOPE_CORRECTION}
    reader.require(not args.output.exists(),"Refusing to overwrite evidence")
    args.output.write_text(json.dumps(output,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"status":"PASSED","actual_positive_processes":actual,"negative_controls_rejected":len(results),"sha256":reader.sha(args.output)}))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",type=Path,required=True);p.add_argument("--campaign",type=Path,required=True)
    p.add_argument("--positive",type=Path,required=True);p.add_argument("--output",type=Path,required=True)
    main(p.parse_args())
