#!/usr/bin/env python3
"""Independent outer custody of genuine 02ee production-policy ABBA artifacts."""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import io
import itertools
import json
from pathlib import Path, PureWindowsPath
import re
import subprocess
import sys

import qualification_production_custody as producer_reader
import qualification_fixed_work_replay as earlier
from qualification_read_application import process_success

SOURCE,TREE,RUN=producer_reader.SOURCE,producer_reader.TREE,producer_reader.RUN
TOOLS="tools/admission_003/native_cadence_006b/"
require,sha,load=producer_reader.require,producer_reader.sha,producer_reader.load
ENGINES=producer_reader.ENGINES


def helpers(application, repo):
    directory=application/TOOLS
    sys.path.insert(0,str(directory))
    spec=importlib.util.spec_from_file_location("_006b_exact_production_policy",directory/"run_production_policy_abba.py")
    fixed=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixed)
    require(fixed.ROOT==application and Path(fixed.read_fixed_work.__file__).resolve().parent==directory
            and Path(fixed.read_production_policy.__file__).resolve().parent==directory
            and Path(fixed.runner.__file__).resolve().parents[2]==application,"Frozen replay helper imports escaped application")
    paths={directory/"run_production_policy_abba.py",Path(fixed.read_fixed_work.__file__),
           Path(fixed.read_production_policy.__file__),Path(fixed.runner.__file__),Path(fixed.windows.__file__)}
    # Include every imported application Python helper, without copying or
    # rebinding its ROOT. All execute from the separate immutable source tree.
    for module in list(sys.modules.values()):
        filename=getattr(module,"__file__",None)
        if filename:
            path=Path(filename).resolve()
            if path.is_relative_to(application) and path.suffix==".py":paths.add(path)
    identities={}
    for path in paths:
        name=path.relative_to(application).as_posix()
        expected=hashlib.sha256(producer_reader.science.git(repo,"show",SOURCE+":"+name)).hexdigest()
        require(sha(path)==expected,"Frozen application helper differs: "+name)
        identities[name]=expected
    policy=application/"godot/tests/support/ci_execution_policy.json"
    require(sha(policy)==hashlib.sha256(producer_reader.science.git(repo,"show",SOURCE+":godot/tests/support/ci_execution_policy.json")).hexdigest(),
            "Original execution policy changed")
    identities["godot/tests/support/ci_execution_policy.json"]=sha(policy)
    return fixed,identities


def application_inputs(repo,scopes,import_descriptors=()):
    names=producer_reader.science.git(repo,"ls-tree","-r","--name-only",SOURCE,"--",*scopes).decode().splitlines()
    names=sorted(p for p in names if not p.startswith("godot/.godot/"))
    require(len(names)==len(set(names))==2010,"Frozen application input population differs")
    raw=subprocess.check_output(
        ["git","-C",str(repo),"cat-file","--batch"],input="".join(SOURCE+":"+p+"\n" for p in names).encode(),timeout=90)
    stream=io.BytesIO(raw)
    attrs=subprocess.check_output(["git","-C",str(repo),"check-attr","--source="+SOURCE,"-z","text","eol","filter","--stdin"],
        input=b"\0".join(p.encode() for p in names)+b"\0",timeout=60).split(b"\0")
    require(attrs[-1]==b"","Unterminated exact source attributes")
    attributes={p:{} for p in names}
    for i in range(0,len(attrs)-1,3):
        path,key,value=[v.decode() for v in attrs[i:i+3]]
        require(path in attributes and key not in attributes[path],"Duplicate/unknown source attribute")
        attributes[path][key]=value
    result={}
    for path in names:
        fields=stream.readline().split()
        require(len(fields)==3 and fields[1]==b"blob","Missing exact frozen input: "+path)
        data=stream.read(int(fields[2]));require(stream.read(1)==b"\n","Truncated frozen source input")
        original_data=data
        if path in import_descriptors:data=data.replace(b"\r\n",b"\n")
        require(set(attributes[path])=={"text","eol","filter"},"Incomplete exact source attributes")
        result[path]={"git_sha256":hashlib.sha256(data).hexdigest(),
            "original_git_blob_sha256":hashlib.sha256(original_data).hexdigest(),
            "frozen_import_descriptor_lf_rule":data!=original_data,
            "windows_crlf_sha256":hashlib.sha256(data.replace(b"\n",b"\r\n")).hexdigest(),
            "text":b"\0" not in data and b"\r\n" not in data,"attributes":attributes[path]}
    require(not stream.read(),"Trailing source bytes")
    return result


def source_runtime(document,platform,inputs,producer):
    require(document["source"]["commit"]==SOURCE and document["source"]["tree"]==TREE
            and set(document["source"])=={"commit","tree","inputs"},"Actual frozen application source differs")
    require(document["engine"]==ENGINES[platform],"Actual pinned engine differs")
    native_path,rapier_path=((earlier.WINDOWS_NATIVE,earlier.WINDOWS_RAPIER) if platform=="windows"
                            else (earlier.LINUX_NATIVE,earlier.LINUX_RAPIER))
    native_sha=producer[platform+"_native_sha256"]
    rapier_sha=producer[platform+"_rapier_sha256"]
    runtime=document["runtime"]
    if platform=="windows":
        require(runtime["runtime_source_commit"]==runtime["runtime_build_commit"]==SOURCE
            and runtime["native_source_inputs"]==producer["source_inputs"]
            and runtime["cybersand_runtime"]=={"path":native_path,"sha256":native_sha,"size":producer["windows_native_bytes"]}
            and runtime["rapier_runtime"]=={"path":rapier_path,"sha256":rapier_sha,"size":9985536}
            and runtime["runtime_provenance"]=={"path":"source-built-candidate-provenance.json","sha256":producer["windows_manifest_sha256"]},
            "Actual Windows runtime differs from genuine producer")
    else:
        require(runtime["authority"]=="same-run-build-artifact" and runtime["source_sha"]==SOURCE
                and runtime["native_sha256"]==native_sha and runtime["rapier_sha256"]==rapier_sha
                and runtime["manifest_sha256"]==producer["linux_manifest_sha256"],"Actual Linux runtime differs from genuine producer")
    observed=document["source"]["inputs"]
    require(set(observed)==set(inputs),"Actual complete application input population differs")
    crlf=[]
    for path,value in observed.items():
        if path in (native_path,rapier_path):
            require(value==(native_sha if path==native_path else rapier_sha),"Materialized actual runtime differs")
        elif value!=inputs[path]["git_sha256"]:
            expected=inputs[path]
            require(platform=="windows" and expected["text"] is True
                and expected["attributes"]["text"] in ("set","auto")
                and expected["attributes"]["eol"] in ("unspecified","crlf")
                and expected["attributes"]["filter"]=="unspecified" and value==expected["windows_crlf_sha256"],
                "Actual input differs beyond exact frozen checkout representation: "+path)
            crlf.append({"path":path,"git_sha256":expected["git_sha256"],"observed_sha256":value,"attributes":expected["attributes"]})
    require(len(crlf)==(110 if platform=="windows" else 0),"Exact checkout CRLF population differs")
    require(all(observed[p]==value for p,value in producer["source_inputs"].items()),"Actual native inputs differ from genuine compiled source")
    binaries=document["binary_identity"]
    require(set(binaries)=={"native","rapier","godot_launcher","godot_engine"},"Four binary custody table required")
    expected={"native":(native_sha,producer[platform+"_native_bytes"]),
        "rapier":(rapier_sha,9985536 if platform=="windows" else 117219088),
        "godot_engine":(ENGINES[platform]["runtime_sha256"],178485256 if platform=="windows" else 144186224),
        "godot_launcher":(ENGINES[platform].get("console_sha256",ENGINES[platform]["runtime_sha256"]),198152 if platform=="windows" else 144186224)}
    path_type=PureWindowsPath if platform=="windows" else Path
    for name,(value,size) in expected.items():
        actual=binaries[name]
        require(set(actual)=={"path","sha256","bytes"} and actual["sha256"]==value
            and type(actual["bytes"]) is int and actual["bytes"]==size and type(actual["path"]) is str
            and path_type(actual["path"]).is_absolute(),"Actual binary identity differs: "+name)
    return {"application_inputs":2010,"genuine_compiled_inputs":157,"exact_checkout_crlf":crlf,
            "materialized_runtime_paths":[native_path,rapier_path],
            "source_inventory_sha256":earlier.canonical_sha(inputs)}


def validate_outer(document,platform,graphical,inputs,producer,identities):
    require(document["schema"]=="cybersand.006b.production-policy-campaign.v1" and document["status"]=="passed"
        and document["errors"]==[] and document["full_qualification"] is False
        and document["production_selection"] is False and document["original_mature_qualification"] is False,
        "Original production policy campaign status/scope differs")
    modes=["owner_priority","owner_wait","owner_combined"] if graphical else ["owner_priority","owner_combined"]
    plan={"fixtures":["wall","sand_water"],"workers":[1,4],"modes":modes,"ticks":600,"warmup":120,"order":["A","B","B","A"]}
    require(earlier.canonical_sha(document["plan"])==earlier.canonical_sha(plan)
        and document["run_id"]==str(RUN) and document["run_attempt"]=="1"
        and document["graphical_requested"] is graphical,"Actual production experiment plan/run differs")
    require(document["driver_sha256"]==identities[TOOLS+"run_production_policy_abba.py"]
        and document["reader_sha256"]==identities[TOOLS+"read_fixed_work.py"]
        and document["policy_reader_sha256"]==identities[TOOLS+"read_production_policy.py"],"Frozen production/clock/policy readers differ")
    host=document["host"]
    require(type(host["cpu_count"]) is int and host["cpu_count"]==4
        and type(host["process_id"]) is int and host["process_id"]>0
        and all(type(host[k]) is str and host[k] for k in ("hostname","system","runner_name")),"Actual host identity differs")
    require(document["execution_budget"]=={"admission":"full-case-watchdog-plus-readback-cleanup-and-terminal-reserve",
        "execution_seconds":16800,"terminal_reserve_seconds":900.0},"Original full-case execution budget changed")
    custody=source_runtime(document,platform,inputs,producer)
    groups=list(itertools.product(plan["fixtures"],plan["workers"],modes))
    require(len(document["groups"])==len(groups),"Actual production cohort population differs")
    path_type=PureWindowsPath if platform=="windows" else Path
    project=path_type(document["groups"][0]["project_path"])
    native_path,rapier_path=custody["materialized_runtime_paths"]
    require(project.is_absolute() and path_type(document["binary_identity"]["native"]["path"])==project.parent/native_path
            and path_type(document["binary_identity"]["rapier"]["path"])==project.parent/rapier_path,
            "Actual addon paths do not join launched project")
    require(len({g["project_path"] for g in document["groups"]})==1
            and len({g["evidence_root"] for g in document["groups"]})==1,"Actual project/evidence root changed across campaign")
    for index,(group,triple) in enumerate(zip(document["groups"],groups),1):
        require((group["fixture"],group["workers"],group["candidate_mode"])==triple
            and type(group["workers"]) is int and type(group["group_index"]) is int and group["group_index"]==index
            and type(group["ticks"]) is int and group["ticks"]==600 and type(group["warmup"]) is int and group["warmup"]==120
            and group["platform"]==platform and group["graphical"] is graphical and group["status"]=="passed", "Production group work/order/status changed")
    return custody


def replay_campaign(repo,root,artifact_row,fixed,identities,inputs,producer):
    name=artifact_row["name"]
    if "windows-headless" in name:platform,graphical="windows",False
    elif "windows-angle" in name:platform,graphical="windows",True
    elif name.startswith("006b-fixed-work-linux-"):platform,graphical="linux",False
    else:raise ValueError("Unknown production fixed-work artifact")
    expected_name="006b-fixed-work-"+("windows-"+("angle" if graphical else "headless") if platform=="windows" else "linux")+f"-{SOURCE}-{RUN}-1"
    require(name==expected_name and artifact_row["workflow_run"]["id"]==RUN
        and artifact_row["workflow_run"]["head_sha"]==SOURCE and artifact_row["workflow_run"]["head_branch"]==producer_reader.BRANCH,
        "Fixed-work artifact source/run/route differs")
    custody=producer_reader.artifact(root,artifact_row)
    base=root/str(artifact_row["id"])/"cadence-fixed-work"
    path=base/"fixed-work-campaign.json"
    document=load(path)
    outer=validate_outer(document,platform,graphical,inputs,producer,identities)
    result={"artifact":custody,"platform":platform,"graphical":graphical,"original_campaign_sha256":sha(path),
        "outer_source_runtime_join":outer,"host":document["host"],"groups":[],"original_records_modified":False}
    result["import"]=earlier.inspect_process(fixed,document["import"],base/"00-import","import",1200,platform,document["binary_identity"])
    require(document["import"]["command"]==[document["binary_identity"]["godot_launcher"]["path"],"--headless","--path",
        document["groups"][0]["project_path"],"--editor","--quit"],"Original import command changed")
    executions,lifetimes=set(),set()
    for group in document["groups"]:
        comparison=fixed.validate_campaign_group(group,document["source"],document["engine"],document["runtime"],
            document["host"],document["binary_identity"],replay_root=base)
        require(comparison==group["comparison"],"Original production comparison differs on independent replay")
        selected={"fixture":group["fixture"],"workers":group["workers"],"experiment":group["candidate_mode"],
            "comparison":comparison,"executions":[]}
        for row,join in zip(group["executions"],comparison["independent_process_creation_joins"]):
            execution=row["execution_id"]
            require(type(execution) is str and re.fullmatch(r"[0-9a-f]{32}",execution) and execution not in executions,
                "Repeated or malformed actual execution identity")
            executions.add(execution)
            lifetime=(join["native_owner_process_id"],join["native_owner_start_id"])
            require(lifetime not in lifetimes,"Reused actual engine creation identity across campaign")
            lifetimes.add(lifetime)
            directory=base/(PureWindowsPath(row["raw_file"]) if platform=="windows" else Path(row["raw_file"])).parent.name
            process=earlier.inspect_process(fixed,row["process"],directory,"test_native_cadence_fixed_work",240,platform,document["binary_identity"])
            raw=directory/"actual-fixed-work.json"
            require(sha(raw)==row["readback"]["raw_sha256"],"Actual fixed-work raw bytes differ")
            selected["executions"].append({"execution_id":execution,"assigned_arm":row["requested_arm"],
                "raw_sha256":sha(raw),"owner_process_join":join,"process":process,
                **{k:row["readback"][k] for k in ("identity_sha256","elapsed_seconds","native_start_cadence_hz","worker_cpu_ms",
                    "worker_cpu_percent_of_core","native_computation_ms","native_start_intervals_ms","deadline_error_ms",
                    "backlog_resets","fixed_schedule_drift_ms","application_frame_intervals_ms","shutdown_ms",
                    "native_wait_path_witness","native_clock_join","owner_policy_witness")}})
        result["groups"].append(selected)
    require(len(executions)==len(lifetimes)==4*len(document["groups"]),"Actual complete process population differs")
    result.update(status="PASSED",actual_processes=len(executions),actual_measured_ticks=len(executions)*600,
        actual_warmup_ticks=len(executions)*120,original_derived_comparisons_reproduced=True)
    return result


def main(args):
    require(not args.output.exists(),"Refusing to overwrite an independent actual application receipt")
    repo,root,application=args.repo.resolve(),args.artifacts.resolve(),args.application_root.resolve()
    producer=producer_reader.producers(repo,root,load(args.metadata/"production-02ee-github-run.json"),
        load(args.metadata/"production-02ee-github-jobs.json"),load(args.metadata/"production-02ee-github-artifacts.json"))
    fixed,identities=helpers(application,repo)
    inputs=application_inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    index={r["id"]:r for r in load(args.artifact_metadata)["artifacts"]}
    require(len(args.artifact_id)==len(set(args.artifact_id)),"Repeated selected artifact")
    result={"schema":"cybersand.006b.independent-02ee-production-replay.v1","status":"PASSED",
        "source":SOURCE,"tree":TREE,"reader_sha256":sha(Path(__file__)),"producer_reader_sha256":sha(Path(producer_reader.__file__)),
        "producer":producer,"frozen_helpers":identities,"campaigns":[],"production_selection":False,
        "original_mature_qualification":False,"authenticated_artifact_metadata_sha256":sha(args.artifact_metadata),
        "limits":["Two actual observations per arm per group","Same-host balanced order does not eliminate external contention",
                  "Whole-process CPU and frame observers have wider scopes than measured native-thread work",
                  "No timer-expiration or ETW attribution from application brackets","Original graphical Mature routes remain separate"]}
    for aid in args.artifact_id:result["campaigns"].append(replay_campaign(repo,root,index[aid],fixed,identities,inputs,producer))
    result["actual_processes"]=sum(r["actual_processes"] for r in result["campaigns"])
    result["balanced_groups"]=sum(len(r["groups"]) for r in result["campaigns"])
    result["actual_measured_ticks"]=result["actual_processes"]*600
    result["actual_warmup_ticks"]=result["actual_processes"]*120
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":"PASSED","processes":result["actual_processes"],"groups":result["balanced_groups"],"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifacts","application-root","metadata","artifact-metadata","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    parser.add_argument("--artifact-id",type=int,action="append",required=True)
    main(parser.parse_args())
