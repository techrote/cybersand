#!/usr/bin/env python3
"""Retained timeout controls: missing completion never becomes a graphical pass."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

import qualification_graphical_failures as reader


def main(args):
    require,sha,load=reader.require,reader.sha,reader.load
    require(not args.output.exists(),"Refusing to overwrite timeout-control evidence")
    workspace=args.workspace.resolve();repo=workspace/"cybersand";application=workspace/"evidence/hosted/graphical-source-02ee"
    fixed,original,_=reader.success.frozen_helpers(repo,application)
    base=workspace/"evidence/hosted/graphical-48586115226/16430224440/original-policy-abba"
    report=original.strict_json((base/"original-policy-abba.json").read_text())
    result={"schema":"cybersand.006b.original-graphical-censored-controls.v1","status":"PASSED",
        "actual_positive_controls":[],"adverse_controls":[],"expected_original_refusals":[],
        "reader_sha256":sha(Path(reader.__file__)),"control_sha256":sha(Path(__file__)),
        "original_records_modified":False,"application_processes_run":False}
    def reject(name,value,mutation,evaluate):
        changed=copy.deepcopy(value);mutation(changed)
        try:evaluate(changed)
        except (ValueError,KeyError,TypeError,FileNotFoundError) as error:
            result["adverse_controls"].append({"name":name,"rejected":True,"reason":str(error)})
        else:raise AssertionError("Censored adverse control admitted: "+name)
    evaluate=lambda r:reader.outer(r,original,fixed,application,repo)
    case,project,checkout=evaluate(report);result["actual_positive_controls"].append("original campaign retains mixed failed outcome")
    changes={"campaign relabeled passed":lambda r:r.update(status="passed"),
        "whole-work equality asserted":lambda r:r.update(equal_physical_work_claim=True),
        "unmodified B credited":lambda r:r.update(unmodified_B_pass=True),
        "watchdog extended":lambda r:r.update(original_watchdog_seconds=1300),
        "failed reference hidden":lambda r:r["executions"][0].update(failed=False),
        "bool population weakened":lambda r:r["executions"][0].update(failed=1),
        "failed candidate substituted":lambda r:r["executions"][1].update(failed=True),
        "missing reference":lambda r:r["executions"].pop(),
        "wrong assignment":lambda r:r.update(sequence=["owner_plus_one","normal","normal","owner_plus_one"]),
        "different fixture":lambda r:r["fixture_sha256"].update({next(iter(r["fixture_sha256"])):"0"*64}),
        "wrong exact source":lambda r:r.update(source="0"*40),
        "wrong case clock":lambda r:r["case"].update(timeout_seconds=1300),
        "another import project":lambda r:r["import"]["command"].__setitem__(3,"D:\\other\\godot")}
    for name,mutation in changes.items():reject(name,report,mutation,evaluate)
    for index in (0,3):
        row=report["executions"][index]
        reader.censored_row(report,row,index,case,project,checkout,base,original,fixed)
        result["actual_positive_controls"].append("actual censored normal arm "+str(index+1))
        raw=(base/row["directory"]/row["process"]["log"]).read_text()
        for label,call in (("unfinished original scope",lambda:original.scope_trace(raw,reader.SOURCE,"normal",row["process"])),
            ("missing original terminal",lambda:original.original.validate_mature_terminal(raw,row["process"],reader.SOURCE))):
            try:call()
            except ValueError as error:result["expected_original_refusals"].append({"arm":index+1,"kind":label,"reason":str(error)})
            else:raise AssertionError("Original failed arm was admitted")
    row=report["executions"][0]
    evaluate_row=lambda r:reader.censored_row(report,r,0,case,project,checkout,base,original,fixed)
    changes={"row relabeled passed":lambda r:r.update(failed=False),"scope error removed":lambda r:r.update(errors=[]),
        "fake completed scope":lambda r:r.update(owner_scope_trace={"complete_scope_count":1}),
        "fake mature terminal":lambda r:r.update(original_mature_terminal={"terminal_ok":True}),
        "fake legacy admission":lambda r:r.update(installed_world={}),
        "owner policy changed":lambda r:r.update(owner_policy="owner_plus_one"),
        "relative path escaped":lambda r:r.update(directory="../01-normal"),
        "wrong post-run DLL":lambda r:r["binary_after"]["native"].update(sha256="0"*64),
        "quiescence added":lambda r:r["selected_environment"].update(CYBERSAND_NATIVE_STEP_QUIESCENCE="1"),
        "domain on substituted":lambda r:r["selected_environment"].update(CYBERSAND_PALETTE_MATERIAL_DOMAIN="1"),
        "deadline result changed":lambda r:r["process"].update(status="passed"),
        "natural exit manufactured":lambda r:r["process"].update(natural_completion=True),
        "zero exit manufactured":lambda r:r["process"].update(returncode=0),
        "watchdog extended":lambda r:r["process"].update(timeout_seconds=1300),
        "timeout cause hidden":lambda r:r["process"].update(timeout_kind=None),
        "observed clock forged":lambda r:r["process"].update(seconds=1200.0),
        "termination diagnostics hidden":lambda r:r["process"].update(timeout_diagnostics=None),
        "capture failure hidden":lambda r:r["process"].update(capture_error="failed"),
        "source log replaced":lambda r:r.update(log_sha256="0"*64),
        "deadline source policy changed":lambda r:r["process"]["execution_policy"].update(scale=2),
        "another launched engine":lambda r:r["process"]["engine_process"].update(executable="D:\\fake.exe"),
        "another engine parent":lambda r:r["process"]["engine_process"].update(parent_pid=999),
        "another owner process":lambda r:r["process"]["engine_process"].update(pid=999)}
    for name,mutation in changes.items():reject(name,row,mutation,evaluate_row)
    raw=(base/row["directory"]/row["process"]["log"]).read_text()
    entry=reader.partial_normal_entry(raw,original,row["process"]["engine_process"])["entry"]
    evaluate_entry=lambda r:reader.partial_normal_entry(original.PREFIX+json.dumps(r),original,row["process"]["engine_process"])
    changes={"finish substituted":lambda r:r.update(event="finished"),"old source retagged":lambda r:r.update(source_revision="0"*40),
        "false policy elevation":lambda r:r["policy"].update(effective="owner_plus_one"),
        "false restored state":lambda r:r["policy"].update(phase="finished"),
        "new native instance invented":lambda r:r["policy"].update(instance_available=True),
        "native scope invented":lambda r:r["policy"].update(native={"restore_verified":True}),
        "reused lifetime serial":lambda r:r["policy"].update(loop_scope_serial=2),
        "bool owner identity":lambda r:r.update(worker_instance_id=True),
        "foreign process":lambda r:r["accounting"].update(process_id=999),
        "zero thread identity":lambda r:r["accounting"].update(thread_id=0),
        "elevated entry hidden":lambda r:r["accounting"].update(relative_priority=1),
        "priority query failed":lambda r:r["accounting"].update(priority_query_error=5),
        "clock reversed":lambda r:r["accounting"].update(qpc_after=r["accounting"]["qpc_before"]-1),
        "bool CPU value":lambda r:r["accounting"].update(cpu_nanoseconds=True),
        "failed current-thread accounting":lambda r:r["accounting"].update(valid=False),
        "unproved boosted metadata":lambda r:r["accounting"].update(dynamic_boost_disabled=1)}
    for name,mutation in changes.items():reject(name,entry,mutation,evaluate_entry)
    candidate=report["executions"][1]
    candidate_raw=(base/candidate["directory"]/candidate["process"]["log"]).read_text()
    terminal=next(line for line in candidate_raw.splitlines() if line.startswith(reader.success.capture_reader.PREFIX))
    try:original.original.validate_mature_terminal(raw+"\n"+terminal,row["process"],reader.SOURCE)
    except ValueError as error:result["adverse_controls"].append({"name":"real candidate terminal pasted onto actual censored reference","rejected":True,"reason":str(error)})
    else:raise AssertionError("Censored process became natural through pasted terminal")
    without_finish="\n".join(line for line in candidate_raw.splitlines() if not
        (line.startswith(original.PREFIX) and original.strict_json(line[len(original.PREFIX):])["event"]=="finished"))
    try:original.scope_trace(without_finish,reader.SOURCE,"owner_plus_one",candidate["process"])
    except ValueError as error:result["adverse_controls"].append({"name":"elevated actual scope loses finish","rejected":True,"reason":str(error)})
    else:raise AssertionError("Elevated scope missing finish was accepted")
    result.update(positive_count=len(result["actual_positive_controls"]),adverse_count=len(result["adverse_controls"]),
        expected_original_refusal_count=len(result["expected_original_refusals"]))
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"positive":result["positive_count"],"adverse":result["adverse_count"],
        "original_refusals":result["expected_original_refusal_count"],"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    main(parser.parse_args())
