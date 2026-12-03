#!/usr/bin/env python3
"""Reopen complete published Workbench observations without rerunning gameplay."""
import argparse
from collections import defaultdict
from datetime import datetime
import hashlib
import importlib
import json
import math
import os
from pathlib import Path, PurePosixPath
from statistics import median
import subprocess
import sys
import urllib.request
import zipfile

APPLICATION = "1d92833f4429a88b2e798f54a9c3758193657da2"
PUBLICATION = "6235af5ef3ee9b15ceb16a2135870b34fd193ff8"
PUBLICATION_TREE = "911c0150beef50be6540728470789084ba6fcae3"
BASE = "15f98748d475ecb07f9db440a095475e89287c49"
BRANCH = "qualification/mainline-convergence-002-evidence-001"
REQUEST = ".github/mainline-final-workbench-readback-request.json"
WORKFLOW = ".github/workflows/mainline-final-workbench-readback.yml"
HELPER = "tools/mainline_convergence/reduce_final_workbench.py"
RUN = 47020087514
ARTIFACTS = {
  "linux": {
    "id": 15679634168,
    "size": 1038983,
    "sha256": "72ba523b58dd52ffa5a0f6e3d313178639641ea058a29d92b84f2d780c3a99aa",
    "job": 143969417691,
    "native": "99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f"
  },
  "windows": {
    "id": 15681195873,
    "size": 888832,
    "sha256": "47a8dbb02070a5c064d4ef6c83dfe5c5f59752f7a72f8501bc448a912a44b164",
    "job": 143969417860,
    "native": "ad3def739d3c50f00eae0525cbab6b060d03db68faaad344582471db7b300c13"
  }
}
LABELS = ("first-air-fire-off","warm-air-fire-off","warm-air-fire-on","near-material-fire-on","scene-replacement","post-replacement-spawn")
KINDS = ("place","reset","reset","place","restore","place")
LATENCIES = ("request_latency_usec","owner_admission_observed_usec","first_completed_step_usec",
 "first_observed_step_upper_bound_usec","first_coherent_draw_observed_usec","input_admission_observed_usec",
 "input_physical_application_observed_usec","input_upward_pose_response_observed_usec")
GAPS = ("physical_gaps","draw_callback_gaps","observed_draw_callback_gaps",
 "process_sampled_completion_gaps_upper_bound","last_second_physical_gaps")

def require(value, message):
    if not value: raise ValueError(message)
def git(root,*args):
    return subprocess.check_output(["git","-C",str(root),*args],text=True,timeout=60).strip()
def sha(path):
    with Path(path).open("rb") as stream: return hashlib.file_digest(stream,"sha256").hexdigest()
def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))
def write(path,value):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8")
def finite(value):
    if isinstance(value,float): require(math.isfinite(value),"Nonfinite observation")
    elif isinstance(value,dict):
        for member in value.values(): finite(member)
    elif isinstance(value,list):
        for member in value: finite(member)
def api(path):
    req=urllib.request.Request("https://api.github.com/repos/techrote/cybersand/"+path,
      headers={"Authorization":"Bearer "+os.environ["GH_TOKEN"],"Accept":"application/vnd.github+json"})
    with urllib.request.urlopen(req,timeout=60) as response: return json.load(response)
def authenticate(args):
    require(os.environ["GITHUB_REF"]=="refs/heads/"+BRANCH and git(Path("."),"rev-parse","HEAD")==args.workflow_sha,"Wrong readback source")
    parents=git(Path("."),"show","-s","--format=%P",args.workflow_sha).split()
    require(len(parents)==1 and git(Path("."),"diff","--name-only",parents[0],args.workflow_sha).splitlines()==[REQUEST],"Request is not isolated")
    require(read(REQUEST)=={"schema":"mainline-published-workbench-readback-v1","expected_parent":parents[0],
      "application_source":APPLICATION,"publication":PUBLICATION,"artifacts":{k:v["id"] for k,v in ARTIFACTS.items()}},"Readback request differs")
    require(git(Path("."),"merge-base",BASE,args.workflow_sha)==BASE
      and set(git(Path("."),"diff","--name-only",BASE,args.workflow_sha).splitlines())=={REQUEST,WORKFLOW,HELPER},"Readback changed unrelated source")
    require(git(args.root,"rev-parse","HEAD")==PUBLICATION and git(args.root,"rev-parse","HEAD^{tree}")==PUBLICATION_TREE,"Frozen reduction implementation differs")
    require(not git(args.root,"diff","--name-only") and not git(args.root,"diff","--cached","--name-only"),"Frozen reduction source is modified")
    stamp=lambda s:datetime.fromisoformat(s.replace("Z","+00:00"))
    receipts={}
    for platform,spec in ARTIFACTS.items():
        job=api("actions/jobs/"+str(spec["job"])); artifact=api("actions/artifacts/"+str(spec["id"]))
        require(job.get("id")==spec["job"] and job.get("run_id")==RUN and job.get("head_sha")==APPLICATION and job.get("run_attempt")==1
          and job.get("name")=="published-workbench / "+platform and job.get("status")=="completed" and job.get("conclusion")=="success","Original observer did not complete")
        require(artifact.get("id")==spec["id"] and artifact.get("name")=="mainline-published-workbench-"+platform+"-"+PUBLICATION+"-"+str(RUN)+"-1"
          and artifact.get("size_in_bytes")==spec["size"] and artifact.get("digest")=="sha256:"+spec["sha256"] and artifact.get("expired") is False
          and artifact.get("workflow_run",{}).get("id")==RUN and artifact["workflow_run"].get("head_sha")==APPLICATION,"Original observation artifact differs")
        require(stamp(job["started_at"])<=stamp(artifact["created_at"])<=stamp(job["completed_at"]),"Artifact outside producer window")
        receipts[platform]={"job":job,"artifact":artifact}
    return receipts

def unpack(archive, output, spec):
    require(archive.stat().st_size==spec["size"] and sha(archive)==spec["sha256"],"Actual archive digest/size differs")
    require(not output.exists(),"Extraction must be fresh")
    with zipfile.ZipFile(archive) as zipped:
        seen=set()
        for entry in zipped.infolist():
            name=entry.filename.replace("\\","/")
            path=PurePosixPath(name)
            require(path.parts and not path.is_absolute() and ".." not in path.parts and ":" not in name
              and name.casefold() not in seen and ((entry.external_attr>>16)&0o170000)!=0o120000,"Archive path differs")
            seen.add(name.casefold())
        require(zipped.testzip() is None,"Archive CRC differs")
        zipped.extractall(output)
    roots=list(output.rglob("COMPLETE.json"))
    require(len(roots)==1,"Missing or ambiguous complete campaign")
    return roots[0].parent

def distribution(values):
    values=list(values)
    require(values and all(type(x) in (int,float) and math.isfinite(x) for x in values),"Invalid distribution")
    return {"values_in_repeat_order":values,"count":len(values),"median":median(values),"minimum":min(values),"maximum":max(values)}

def source_digest_variants(root, relative):
    data=subprocess.check_output(["git","-C",str(root),"show",PUBLICATION+":"+relative])
    require(b"\r\n" not in data,"Committed source has noncanonical line endings")
    return {hashlib.sha256(data).hexdigest(),hashlib.sha256(data.replace(b"\n",b"\r\n")).hexdigest()}

def validate_source_custody(root, directory, platform, native_inputs):
    complete=read(directory/"COMPLETE.json"); custody=read(directory/"PUBLISHED-CUSTODY.json")
    require(complete.get("status")=="passed" and complete.get("publication_sha")==PUBLICATION and complete.get("implementation_sha")==APPLICATION
      and complete.get("processes")==8 and complete.get("admission_cases")==48 and complete.get("physical_owner_acceptance") is False,"Incomplete campaign")
    require(complete.get("repeats")==[{"repeat":i,"recording_order":order,"summary_sha256":sha(directory/("repeat-"+str(i))/"SUMMARY.json")}
      for i,order in ((1,"on-off"),(2,"off-on"))],"Repeat custody differs")
    require(custody.get("publication_sha")==PUBLICATION and custody.get("implementation_sha")==APPLICATION
      and custody.get("publication_tree")==PUBLICATION_TREE and custody.get("source_tree")=="cf017b21a080a15f952a5a74b86c3749fe89d8ee"
      and custody.get("workflow_run")=="https://github.com/techrote/cybersand/actions/runs/"+str(RUN),"Publication custody differs")
    for name,spec in ARTIFACTS.items():
        runtime=custody["runtimes"][name]
        require(runtime["sha256"]==spec["native"] and runtime["source_inputs"]==native_inputs,"Native source/runtime differs")
        relative="godot/addons/cybersand_native/runtime-provenance"+(".linux" if name=="linux" else "")+".json"
        manifest=json.loads(subprocess.check_output(["git","-C",str(root),"show",PUBLICATION+":"+relative]))
        require(runtime["manifest_sha256"] in source_digest_variants(root,relative)
          and runtime["validation_sha256"]==manifest["validation_sha256"],"Published validation custody differs")
        profile=importlib.import_module("mainline_runtime_publication")
        full=profile.verify_native_publication_view(manifest)
        ledgers=profile.input_ledgers(APPLICATION)
        require(full["source_commit"]==APPLICATION and full["build_commit"]==APPLICATION
          and full["source_tree"]=="cf017b21a080a15f952a5a74b86c3749fe89d8ee"
          and full["sha256"]==spec["native"] and full["source_inputs"]==ledgers["source_inputs"]
          and full["build_inputs"]==ledgers["build_inputs"],"Embedded complete fresh-source custody differs")
    return complete,custody

def verify_process(directory, identity, scene, mode, reduction, sampler):
    raw=read(directory/"spawn.json"); process=read(directory/"process.json"); ready=read(directory/"startup.json")
    require(raw.get("schema")=="pubpres-spawn-latency-v1" and raw.get("source")==PUBLICATION and raw.get("scene")==scene
      and raw.get("recording") is (mode=="on") and raw.get("graphical") is True and raw.get("pass") is True and raw.get("failures")==[],"Incomplete/raw process identity differs")
    require(raw["native_sha256"]==identity["native_sha256"] and raw["engine_sha256"]==identity["engine_sha256"],"Observed native/engine differs")
    pid=process["observed_application_pid"]
    require(type(pid) is int and pid>0 and ready["process_id"]==raw["process_id"]==pid
      and process["source_commit"]==PUBLICATION and process["exit_code"]==0 and process["timed_out"] is False
      and not process["surviving_children_at_exit"] and process["interruption"] is None,"Owned process did not complete")
    require(ready["source_commit"]==PUBLICATION and ready["scene"]==scene and ready["main_sha256"]==identity["main_sha256"]
      and ready["observer_sha256"]==identity["fixtures"]["tests/pubpres_spawn_latency.gd"]
      and ready["rapier_sha256"]==identity["native_custody"]["rapier_runtime"]["sha256"],"Startup receipt/source differs")
    require(ready["material_publication"]["backend"]=="full" and ready["material_publication"]["full_image_slots"]==2
      and ready["recovery"]["task_completion"]["mode"]=="all_workers" and ready["flight_pacing_enabled"]
      and ready["coupling_clock_enabled"] and ready["empty_effects_enabled"] and ready["render_thread_inline"]
      and ready["recovery"]["water_requested"]=="1" and ready["recovery"]["water_enabled"] is False
      and ready["recovery"].get("actor_authority")=="physical_owner","Selected production settings differ")
    require([case["label"] for case in raw["cases"]]==list(LABELS) and [case["kind"] for case in raw["cases"]]==list(KINDS),"Six-case inventory differs")
    for case in raw["cases"]:
        require(case["accepted"] is True and case["admitted_usec"]>=case["request_return_usec"]>=case["request_usec"]
          and case["first_input_usec"]>=case["admitted_usec"] and case["end_usec"]>=case["first_input_usec"]+3000000 and case["first_coherent_draw_observed_usec"]>=case["request_usec"]
          and case["input_applied_observed_usec"]>=case["first_input_usec"] and not case["final_paused"] and not case["final_refusal"],
          "Case is refused, incomplete or its observation window regressed: "+str(directory)+":"+case["label"])
        require(case["final_rapier_steps"]-case["admission_rapier_steps"]==case["final_physical_steps"]-case["admission_physical_step"]
          and case["physical_delta_seconds"]>0 and case["final_native_tick"]>=case["admission_native_tick"],"Semantic completion counters differ")
    finite(raw)
    reproduced=reduction.reduce(directory,raw)
    require(reproduced==read(directory/"REDUCED.json"),"Raw-segment recomputation differs from original cadence/admission reduction")
    finite(reproduced)
    if mode=="on": require(reduction.complete_recording(reproduced,True),"Incomplete recorder or lost cadence intervals")
    else: require(not list(directory.glob("segment-*.jsonl")),"Recorder-off process contains recording data")
    cpu=read(directory/"process-cpu.json")
    require(cpu["source_commit"]==PUBLICATION and sha(directory/"process-cpu.json")==process["process_cpu"]["sha256"]
      and cpu["summary"]==process["process_cpu"]["summary"] and cpu["summary"]["complete"] is True,"CPU receipt/custody differs")
    computed=sampler.summarize_cpu(cpu["samples"],expected_pid=pid,errors=cpu["errors"],dropped=cpu["summary"]["dropped"])
    require({k:v for k,v in computed.items() if k!="sampler_sha256"}=={k:v for k,v in cpu["summary"].items() if k!="sampler_sha256"},
      "CPU accounting recomputation differs")
    require(cpu["summary"]["sampler_sha256"]==identity["driver"]["published_observer_inputs"]["tools/pubpres_final_observers/resource_sampler.py"],"CPU sampler source differs")
    memory=read(directory/"process-memory.json")
    require(len(memory)>=2 and all(row.get("pid")==pid for row in memory),"Memory sample PID differs")
    finite(memory)
    require(all(b["elapsed_ms"]>a["elapsed_ms"] for a,b in zip(memory,memory[1:])),"Memory sample clock regressed")
    fields={}
    for field in ("rss_bytes","peak_rss_bytes","virtual_bytes","commit_bytes"):
        values=[row[field] for row in memory if row.get(field) is not None]
        require(not values or all(type(x) is int and x>=0 for x in values),"Memory sample is malformed")
        fields[field]=({"samples":len(values),"first":values[0],"last":values[-1],"maximum":max(values),"minimum":min(values)} if values else None)
    require(fields["rss_bytes"] and process["sampled_peak_rss_bytes"]==(fields["peak_rss_bytes"]["maximum"] if fields["peak_rss_bytes"] else None),"Process peak memory differs")
    return raw,reproduced,{"process_id":pid,"process_seconds":process["elapsed_seconds"],"cpu":cpu["summary"],"memory":fields,
      "memory_scope":process["memory_scope"],"godot_final_static_bytes_by_case":[case["final_static_bytes"] for case in raw["cases"]],
      "native_live_allocation_bytes":None,"native_allocation_scope":"Not measured by this graphical witness; do not infer native allocation from process/Godot bytes."}

def groups(cases):
    result=[]
    by_key=defaultdict(list)
    for case in cases: by_key[(case["scene"],case["recording"],case["label"])].append(case)
    require(len(by_key)==24,"Missing case groups")
    for (scene,recording,label),rows in sorted(by_key.items()):
        rows.sort(key=lambda row:row["repeat"])
        require([row["repeat"] for row in rows]==[1,2],"Missing or duplicate repeat")
        values={}
        for field in LATENCIES:
            sample=[row["observation"][field] for row in rows]
            values[field]=distribution(sample) if all(x is not None for x in sample) else {"available_in_both_repeats":False,"values_in_repeat_order":sample}
        for gap in GAPS:
            for quantile in ("p50_usec","p95_usec","p99_usec","maximum_usec"):
                sample=[row["observation"][gap][quantile] if row["observation"][gap] else None for row in rows]
                values[gap+"."+quantile]=distribution(sample) if all(x is not None for x in sample) else {"available_in_both_repeats":False,"values_in_repeat_order":sample}
        for field in ("physical_steps_per_second","native_ticks_per_second","simulated_seconds_per_wall_second"):
            sample=[row["observation"]["post_admission"][field] for row in rows]
            values["post_admission."+field]=distribution(sample) if all(x is not None for x in sample) else {"available_in_both_repeats":False,"values_in_repeat_order":sample}
        values["godot_final_static_bytes"]=distribution(row["godot_final_static_bytes"] for row in rows)
        result.append({"scene":scene,"recording":recording,"label":label,"kind":rows[0]["kind"],"repeat_count":2,
          "metrics":values,"phase_events_by_repeat":[{"repeat":row["repeat"],"events":row["observation"]["phases"]} for row in rows],
          "scope":"Each run quantile is retained; the displayed median is a median of two run statistics, not a pooled cadence percentile. Phase events may overlap and must not be summed as total admission."})
    return result

def platform_result(root, directory, platform, native_inputs, reduction, sampler, common):
    complete,custody=validate_source_custody(root,directory,platform,native_inputs)
    input_before={p.relative_to(directory).as_posix():sha(p) for p in sorted(directory.rglob("*")) if p.is_file()}
    case_rows=[]; processes=[]
    for repeat,order in ((1,("on","off")),(2,("off","on"))):
        folder=directory/("repeat-"+str(repeat)); summary=read(folder/"SUMMARY.json"); identity=read(folder/"IDENTITY.json")
        require(summary.get("schema")=="pubpres-spawn-qualification-v2" and summary.get("pass") is True
          and summary.get("physical_hardware_acceptance") is False and summary["identity"]==identity,"Repeat summary differs")
        require(identity["source"]==PUBLICATION and identity["source_tree"]==PUBLICATION_TREE and identity["native_sha256"]==ARTIFACTS[platform]["native"]
          and identity["graphical"] is True and identity["selected"]==common.SELECTORS,"Repeat source/runtime/settings differ")
        driver=identity["driver"]
        require(driver["source_commit"]==PUBLICATION and driver["source_tree"]==PUBLICATION_TREE
          and driver["implementation_sha"]==APPLICATION and driver["publication_sha"]==PUBLICATION,"Driver identity differs")
        for mapping in ("files_sha256","published_observer_inputs"):
            for relative,digest in driver[mapping].items():
                require(digest in source_digest_variants(root,relative),"Driver source hash differs: "+relative)
        expected=[(scene,mode) for scene in ("mixed2048","wave512") for mode in order]
        require([(row["scene"],row["recording"]) for row in summary["results"]]==expected
          and all(row["pass"] is True and row["exit_code"]==0 and row["timed_out"] is False and row["execution_error"] is None
            and row.get("failures")==[] and row["recorder_complete"] is (True if row["recording"]=="on" else None) for row in summary["results"]),
          "Complete process order/acceptance differs")
        for scene,mode in expected:
            raw,reproduced,resources=verify_process(folder/(scene+"-"+mode),identity,scene,mode,reduction,sampler)
            require(len(raw["draw_callback_usec"])<20000 and len(raw["observed_completion_usec"])<20000,"Observer capacity exhausted")
            require(identity["native_custody"]["runtime_source_commit"]==APPLICATION
              and identity["native_custody"]["runtime_publication_commit"]==PUBLICATION
              and identity["native_custody"]["native_source_inputs"]==native_inputs,"Native observation custody differs")
            process_row={"repeat":repeat,"scene":scene,"recording":mode,**resources,
              "recorder_closed":reproduced["recorder_closed"],"recorder_loss_intervals":reproduced["recorder_loss_intervals"],
              "recorded_actual_steps":reproduced["recorded_actual_steps"],"recorded_draw_callbacks":reproduced["recorded_draw_callbacks"],
              "whole_recording_physical_gaps":reproduced["whole_recording_physical_gaps"],
              "whole_observer_draw_gaps":reproduced["whole_observer_draw_gaps"]}
            processes.append(process_row)
            for raw_case,observation in zip(raw["cases"],reproduced["cases"]):
                case_rows.append({"repeat":repeat,"scene":scene,"recording":mode,"label":raw_case["label"],"kind":raw_case["kind"],
                  "request_usec":raw_case["request_usec"],"end_usec":raw_case["end_usec"],
                  "godot_final_static_bytes":raw_case["final_static_bytes"],"observation":observation,
                  "actual_case":raw_case})
    require(len(processes)==8 and len(case_rows)==48,"Complete campaign cardinality differs")
    require(input_before=={p.relative_to(directory).as_posix():sha(p) for p in sorted(directory.rglob("*")) if p.is_file()},"Raw files changed during reduction")
    return {"platform":platform,"publication":PUBLICATION,"implementation":APPLICATION,"host":read(directory/"host.json"),
      "complete":complete,"input_files_sha256":input_before,"processes":processes,"cases":case_rows,"groups":groups(case_rows),
      "scope":"Cumulative-only hosted graphical1280x720 ordinary Workbench. Two reversed recording-order repeats; no predecessor/owner250ms inference. Recorder-off completion sampling is an upper bound; actual recorder gaps require recorder-on. CPU callbacks are not GPU time or display scanout. Whole-process memory/CPU include setup/capture; samples are not aligned to Godot case clocks. Godot static bytes are distinct from RSS/commit and do not measure native allocation. No leak inference."}

def compact(value):
    wanted=("owner_admission_observed_usec","request_latency_usec","first_coherent_draw_observed_usec",
      "observed_draw_callback_gaps.p50_usec","observed_draw_callback_gaps.p95_usec","observed_draw_callback_gaps.maximum_usec",
      "physical_gaps.p95_usec","post_admission.native_ticks_per_second","post_admission.physical_steps_per_second","godot_final_static_bytes")
    return {"platform":value["platform"],"publication":PUBLICATION,"implementation":APPLICATION,"case_count":len(value["cases"]),
      "process_count":len(value["processes"]),"host":value["host"],
      "groups":[{k:v for k,v in group.items() if k not in ("metrics","phase_events_by_repeat")} |
        {"metrics":{key:group["metrics"][key] for key in wanted}} for group in value["groups"]],
      "process_resources":[{k:v for k,v in process.items() if k not in ("whole_recording_physical_gaps","whole_observer_draw_gaps")} for process in value["processes"]],
      "scope":value["scope"]}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workflow-sha",required=True)
    parser.add_argument("--root",type=Path,required=True)
    parser.add_argument("--archives",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args(); args.root=args.root.resolve()
    custody=authenticate(args)
    sys.path.insert(0,str(args.root/"tools/ci"))
    profile=importlib.import_module("mainline_runtime_publication")
    native_inputs=profile.input_ledgers(APPLICATION)["source_inputs"]
    sys.path.insert(0,str(args.root/"tools/pubpres_mainline"))
    reduction=importlib.import_module("run_spawn"); common=importlib.import_module("common")
    sys.path.insert(0,str(args.root/"tools/pubpres_final_observers"))
    sampler=importlib.import_module("resource_sampler")
    require(not args.output.exists(),"Output must be fresh");args.output.mkdir(parents=True)
    result={"schema":"mainline-published-workbench-independent-reduction-v1","application_source":APPLICATION,
      "publication":PUBLICATION,"readback_source":args.workflow_sha,"origin_custody":custody,"physical_owner_acceptance":False,"platforms":{}}
    for platform,spec in ARTIFACTS.items():
        original=args.archives/(platform+".zip")
        directory=unpack(original,args.output/(platform+"-raw"),spec)
        value=platform_result(args.root,directory,platform,native_inputs,reduction,sampler,common)
        result["platforms"][platform]=value
        write(args.output/(platform+"-complete.json"),value)
        write(args.output/(platform+"-compact.json"),compact(value))
        view=compact(value)
        print("PUBLISHED_WORKBENCH_PLATFORM "+json.dumps({k:v for k,v in view.items() if k not in ("groups","process_resources")},sort_keys=True,allow_nan=False),flush=True)
        for group in view["groups"]:
            print("PUBLISHED_WORKBENCH_GROUP "+json.dumps({"platform":platform,**group},sort_keys=True,allow_nan=False),flush=True)
        for group in value["groups"]:
            print("PUBLISHED_WORKBENCH_COMPLETE_GROUP "+json.dumps({"platform":platform,
              **{k:v for k,v in group.items() if k!="phase_events_by_repeat"}},sort_keys=True,allow_nan=False),flush=True)
        for process in value["processes"]:
            print("PUBLISHED_WORKBENCH_WHOLE_CADENCE "+json.dumps({"platform":platform,
              **{k:process[k] for k in ("repeat","scene","recording","whole_recording_physical_gaps","whole_observer_draw_gaps")}},
              sort_keys=True,allow_nan=False),flush=True)
            original_stdout=directory/("repeat-"+str(process["repeat"]))/(process["scene"]+"-"+process["recording"])/"stdout.log"
            graphics=[line for line in original_stdout.read_text(encoding="utf-8",errors="replace").splitlines()
              if any(marker in line for marker in ("OpenGL API","ANGLE","llvmpipe","Basic Render","Vulkan API"))]
            print("PUBLISHED_WORKBENCH_GRAPHICS "+json.dumps({"platform":platform,"repeat":process["repeat"],
              "scene":process["scene"],"recording":process["recording"],"process_id":process["process_id"],
              "original_stdout_sha256":sha(original_stdout),"observed_lines":graphics},
              sort_keys=True,allow_nan=False),flush=True)
        for process in view["process_resources"]:
            print("PUBLISHED_WORKBENCH_RESOURCES "+json.dumps({"platform":platform,**process},sort_keys=True,allow_nan=False),flush=True)
        for case in value["cases"]:
            if case["recording"] != "on": continue
            print("PUBLISHED_WORKBENCH_PHASES "+json.dumps({"platform":platform,
              "scene":case["scene"],"recording":case["recording"],"repeat":case["repeat"],
              "label":case["label"],"kind":case["kind"],
              "owner_admission_observed_usec":case["observation"]["owner_admission_observed_usec"],
              "phase_scope":"Original recorder phase events for this request; spans may overlap and must not be summed.",
              "events":[{"phase":event["phase"],"completed_offset_usec":event["completed_usec"]-case["request_usec"],
                "duration_usec":event["duration_usec"],"details":event["details"]}
                for event in case["observation"]["phases"]]},sort_keys=True,allow_nan=False),flush=True)
    result["status"]="passed"
    write(args.output/"combined.json",result)
    print("PUBLISHED_WORKBENCH_READBACK_PASSED "+json.dumps({"source":APPLICATION,"publication":PUBLICATION,
      "admission_cases":96,"processes":16,"recording_modes":["on","off"],"platforms":["linux","windows"],
      "combined_sha256":sha(args.output/"combined.json"),"physical_owner_acceptance":False},sort_keys=True),flush=True)

if __name__=="__main__": main()
