#!/usr/bin/env python3
"""Synthetic command/runtime/process-custody adversaries for the ABBA reader.

Actual companion raws seed the physical-record shape, but every execution
receipt here is manufactured and receives no application or performance credit.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path, PureWindowsPath
import sys
import tempfile


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main(args):
    project = args.project.resolve()
    for relative in ("tools/ci", "tools/admission_003/completion_002/qualification", "tools/admission_003/native_cadence_006b"):
        sys.path.insert(0, str(project / relative))
    spec = importlib.util.spec_from_file_location("fixed_campaign_under_test", args.driver)
    module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
    module.ROOT = project
    seeds = {mode:json.loads((args.smoke_root / mode / "raw.json").read_bytes())
             for mode in ("published_poll", "native_inner_poll", "interruptible_sliced_deadline")}
    report = {"schema":"cybersand.006b.independent-fixed-campaign-controls.v1", "status":"running",
        "driver_sha256":sha(args.driver), "reader_sha256":sha(module.read_fixed_work.__file__), "controls_sha256":sha(__file__),
        "scope":"Manufactured process/command receipts only; no actual ABBA, timing or application qualification.",
        "seed_raw_sha256":{m:sha(args.smoke_root / m / "raw.json") for m in seeds},
        "positive_controls":[], "adverse_controls":[]}
    with tempfile.TemporaryDirectory(prefix="006b-campaign-controls-") as temporary:
        root = Path(temporary)
        def fixture(target="linux", mode="native_inner_poll"):
            source = {"commit":seeds["published_poll"]["source_revision"], "tree":"a"*40, "inputs":{"fixture":"b"*64}}
            engine = {"runtime_sha256":"c"*64}; runtime = {"native_sha256":"d"*64}; host = {"hostname":"synthetic-control"}
            declared = PureWindowsPath("C:/synthetic-campaign") if target == "windows" else root
            binaries = {name:{"path":str(path),"bytes":123,"sha256":str(i+1)*64} for i,(name,path) in enumerate([
                ("godot_launcher", "C:/Godot/Godot_console.exe" if target == "windows" else "/synthetic/Godot"),
                ("godot_engine", "C:/Godot/Godot.exe" if target == "windows" else "/synthetic/Godot"),
                ("native", "/synthetic/native"), ("rapier", "/synthetic/rapier")])}
            original = seeds["published_poll"]
            group = dict(fixture=original["fixture"], workers=original["workers_requested"], ticks=original["ticks_requested"],
                warmup=original["warmup_requested"], candidate_mode=mode, platform=target, graphical=False,
                group_index=1,evidence_root=str(declared), project_path="C:/synthetic/godot" if target=="windows" else str(project/"godot"), executions=[])
            documents = []
            for index, arm in enumerate(("reference", "candidate", "candidate", "reference")):
                selected = "published_poll" if arm == "reference" else mode
                document = copy.deepcopy(seeds[selected]); execution = f"{index+1:032x}"
                document.update(execution_id=execution, requested_arm=arm, platform="Windows" if target=="windows" else "Linux")
                owner_pid = 1000+index*10; launcher_pid = owner_pid-1 if target=="windows" else owner_pid
                creation = 100000+index*1000
                for key in ("thread_accounting_begin", "thread_accounting_end"):
                    document["result"][key].update(process_id=owner_pid,thread_id=owner_pid+1,
                        method="GetThreadTimes" if target=="windows" else "CLOCK_THREAD_CPUTIME_ID")
                if target == "windows" and selected != "published_poll":
                    for p in (document["wait_policy_before"], document["wait_policy_after"]):
                        stats=p["statistics"]
                        stats["wait_multiple_calls"]=stats["portable_wait_calls"]
                        stats["portable_wait_calls"]=0
                        stats["arm_calls"]=stats["wait_multiple_calls"]
                label=f"01-{group['fixture']}-w{group['workers']}-{mode}-{index}-{arm}"
                actual=root/label/"actual-fixed-work.json";actual.parent.mkdir(exist_ok=True);actual.write_text(json.dumps(document))
                command=module.runner.case_command(binaries["godot_launcher"]["path"],
                    module.companion_case(group,str(declared/label/"actual-fixed-work.json"),execution,arm),
                    platform="win32" if target=="windows" else "linux")
                command[command.index("--path")+1]=group["project_path"]
                process=dict(pid=launcher_pid,status="passed",returncode=0,natural_completion=True,diagnostic_error=None,
                    command=command,timeout_seconds=240,requires_display=False,
                    process_tree_resources=dict(schema="cybersand.cumulative-recovery.process-tree-observation.v1",available=True,
                        root_pid=owner_pid,root_start_id=creation,process_identities=[[owner_pid,creation]],original_acceptance_unchanged=True))
                if target=="windows":
                    process["engine_process"] = dict(schema="cybersand.workbench.engine-process.v1", available=True, errors=[],
                        observation="Win32 Toolhelp32/GetProcessTimes/QueryFullProcessImageNameW", launcher_pid=launcher_pid,
                        launcher_start_id=creation-1,launcher_executable=binaries["godot_launcher"]["path"],
                        pid=owner_pid,parent_pid=launcher_pid,start_id=creation,executable=binaries["godot_engine"]["path"])
                entry=dict(order=index,execution_id=execution,requested_arm=arm,source=source,engine=engine,runtime=runtime,host=host,
                    process=process,failed=False,raw_file=str(declared/label/"actual-fixed-work.json"),
                    binary_before=copy.deepcopy(binaries),binary_after=copy.deepcopy(binaries),
                    selected_environment=dict(CYBERSAND_NATIVE_CADENCE_MODE=selected,CYBERSAND_SOURCE_REVISION=source["commit"],
                        CYBERSAND_CI_WATCHDOG_SCALE="1"),readback=module.read_fixed_work.read(actual),
                    worker_process_join=module.worker_process_join(document,process))
                group["executions"].append(entry);documents.append(document)
            return group,source,engine,runtime,host,binaries,documents
        def check(name, scenario, adverse, mutate=None):
            group,source,engine,runtime,host,binaries,documents=copy.deepcopy(scenario)
            if mutate:mutate(group,documents)
            # Recreate the exact documents for each control; one rejected
            # mutation can never contaminate the following positive baseline.
            for index,(entry,document) in enumerate(zip(group["executions"],documents)):
                arm=("reference","candidate","candidate","reference")[index]
                label=f"01-{scenario[0]['fixture']}-w{scenario[0]['workers']}-{scenario[0]['candidate_mode']}-{index}-{arm}"
                path=root/label/"actual-fixed-work.json";path.write_text(json.dumps(document))
                if mutate and entry.pop("_recompute_readback",False):entry["readback"]=module.read_fixed_work.read(path)
                if mutate and entry.pop("_recompute_join",False):entry["worker_process_join"]=module.worker_process_join(document,entry["process"])
            error=None
            try:
                result=module.validate_campaign_group(group,source,engine,runtime,host,binaries,replay_root=root)
                assert result["balanced_abba_admitted"] is True and result["original_mature_qualification"] is False
            except (ValueError,KeyError,TypeError,IndexError,AssertionError) as exc:error=type(exc).__name__+": "+str(exc)
            report["adverse_controls" if adverse else "positive_controls"].append(dict(name=name,accepted=error is None,error=error))
        for target,mode in (("linux","native_inner_poll"),("linux","interruptible_sliced_deadline"),("windows","native_inner_poll")):
            scenario=fixture(target,mode);prefix=target+"-"+mode+"-"
            check(prefix+"synthetic-complete-custody",scenario,False)
            def legacy_join(g,d):
                for row in g["executions"]:row["worker_process_join"].pop("native_owner_start_id",None)
            check(prefix+"exact-legacy-derived-join-with-original-os-receipt",scenario,False,legacy_join)
            for key,replacement in (("workers",32),("ticks",2),("warmup",2),("graphical",True),("group_index",True)):
                check(prefix+"wrong-plan-"+key,scenario,True,lambda g,d,k=key,v=replacement:g.__setitem__(k,v))
            for field,replacement in (("order",True),("failed",0),("requested_arm","reference")):
                check(prefix+"wrong-row-"+field,scenario,True,lambda g,d,k=field,v=replacement:g["executions"][1].__setitem__(k,v))
            for field,replacement in (("returncode",True),("natural_completion",1),("status","failed"),("timeout_seconds",241)):
                check(prefix+"wrong-process-"+field,scenario,True,lambda g,d,k=field,v=replacement:g["executions"][1]["process"].__setitem__(k,v))
            check(prefix+"reused-execution",scenario,True,lambda g,d:g["executions"][1].__setitem__("execution_id",g["executions"][0]["execution_id"]))
            check(prefix+"changed-binary-after",scenario,True,lambda g,d:g["executions"][1]["binary_after"]["native"].__setitem__("sha256","0"*64))
            check(prefix+"changed-engine-before",scenario,True,lambda g,d:g["executions"][1]["binary_before"]["godot_engine"].__setitem__("sha256","0"*64))
            check(prefix+"wrong-mode-env",scenario,True,lambda g,d:g["executions"][1]["selected_environment"].__setitem__("CYBERSAND_NATIVE_CADENCE_MODE","published_poll"))
            check(prefix+"scaled-watchdog",scenario,True,lambda g,d:g["executions"][1]["selected_environment"].__setitem__("CYBERSAND_CI_WATCHDOG_SCALE","2"))
            check(prefix+"duplicate-command-override",scenario,True,lambda g,d:g["executions"][1]["process"]["command"].append("--006b-ticks=2"))
            check(prefix+"unassigned-raw-path",scenario,True,lambda g,d:g["executions"][1].__setitem__("raw_file","/tmp/unassigned.json"))
            def wrong_owner(g,d):
                for key in ("thread_accounting_begin","thread_accounting_end"):d[1]["result"][key]["process_id"]+=1
                g["executions"][1]["_recompute_readback"]=True
            check(prefix+"unrelated-owner-process",scenario,True,wrong_owner)
            def duplicate_process(g,d):
                prior=g["executions"][0]["process"];current=g["executions"][1]["process"]
                current["pid"]=prior["pid"];current["process_tree_resources"]=copy.deepcopy(prior["process_tree_resources"])
                if target=="windows":current["engine_process"]=copy.deepcopy(prior["engine_process"])
                for key in ("thread_accounting_begin","thread_accounting_end"):
                    d[1]["result"][key]["process_id"]=d[0]["result"][key]["process_id"]
                g["executions"][1].update(_recompute_readback=True,_recompute_join=True)
            check(prefix+"retagged-same-os-process",scenario,True,duplicate_process)
            def legacy_duplicate_process(g,d):
                duplicate_process(g,d)
                for row in g["executions"]:row["worker_process_join"].pop("native_owner_start_id",None)
            check(prefix+"legacy-retagged-same-os-process",scenario,True,legacy_duplicate_process)
            def legacy_changed_scalar(g,d):
                legacy_join(g,d)
                row=g["executions"][1]["worker_process_join"]
                row["native_owner_process_id"]=float(row["native_owner_process_id"])
            check(prefix+"legacy-derived-pid-float",scenario,True,legacy_changed_scalar)
            if target=="windows":
                check(prefix+"missing-engine-child",scenario,True,lambda g,d:g["executions"][1]["process"].pop("engine_process"))
                check(prefix+"wrong-engine-parent",scenario,True,lambda g,d:g["executions"][1]["process"]["engine_process"].__setitem__("parent_pid",1))
                check(prefix+"wrong-engine-executable",scenario,True,lambda g,d:g["executions"][1]["process"]["engine_process"].__setitem__("executable","C:/other.exe"))
            else:
                check(prefix+"missing-os-creation-identity",scenario,True,lambda g,d:g["executions"][1]["process"]["process_tree_resources"].__setitem__("root_start_id",None))
    report["unexpectedly_accepted"]=[r["name"] for r in report["adverse_controls"] if r["accepted"]]
    report["unexpectedly_rejected"]=[r["name"] for r in report["positive_controls"] if not r["accepted"]]
    report["status"]="FAIL" if report["unexpectedly_accepted"] or report["unexpectedly_rejected"] else "PASS"
    args.output.parent.mkdir(parents=True,exist_ok=True);args.output.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:report[k] for k in ("status","unexpectedly_accepted","unexpectedly_rejected")}))
    print(json.dumps(dict(adverse_count=len(report["adverse_controls"]),positive_count=len(report["positive_controls"]))))
    return int(report["status"]!="PASS")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--driver",type=Path,required=True)
    parser.add_argument("--project",type=Path,required=True)
    parser.add_argument("--smoke-root",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    raise SystemExit(main(parser.parse_args()))
