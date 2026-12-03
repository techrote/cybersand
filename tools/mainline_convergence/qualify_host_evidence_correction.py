#!/usr/bin/env python3
"""Qualify complete affected shards with unchanged published runtime bytes."""
import argparse
from datetime import datetime
import hashlib
import importlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import zipfile
import urllib.request
APPLICATION="20f7486413eae49c62dc81b59a6f006b1daac6d9"
PUBLICATION="a21e66ddc63c26546677da8a2476bd41674adccd"
CORRECTION="28ae53dc73950dd9559ac2ce6cf394ae13ad8d85"
TEST_SOURCE="ca88fd10af322a8e5ea2b65d8a059841c8025c63"
TEST_TREE="4174ebe41b9e86e844fd85fff8c036b2dce8b4f0"
BASE="d1c8e0c4a92efe6fe3915742390d9f5cd54240ca"
BRANCH="qualification/mainline-convergence-002-evidence-001"
REQUEST=".github/mainline-host-corrective-request.json"
WORKFLOW=".github/workflows/mainline-host-corrective.yml"
HELPER="tools/mainline_convergence/qualify_host_evidence_correction.py"
RUN=47003623589
PLAN={"id":15671920120,"size":19955,"sha256":"92c7e156eb76ade7de060ee0e286be1406298b00e548c6e1b3006b3107329de3","job":143903864572}
FIXES={"godot/tests/test_liquid_host_evidence.gd":"3e85099f2782294906d222075789dabcfd85f38d",
 "godot/tests/fixtures/wb800_native_only_runtime_provenance.json":"d826897c9067d8ae5e38477af73715b2e06cab56"}
SPECS={
 "linux":{"index":6,"shards":36,"cases":569,"original_job":143910265306,
  "native":"godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
  "native_sha256":"99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f","native_size":5703728,
  "rapier":"godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
  "rapier_sha256":"566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a",
  "manifest":"godot/addons/cybersand_native/runtime-provenance.linux.json"},
 "windows":{"index":16,"shards":34,"cases":537,"original_job":143909394600,
  "native":"godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
  "native_sha256":"9a7601ce1ef38c0a1236fada9bf3c5cd92b52778abf24c4af0e6b568b172e2cf","native_size":6995968,
  "rapier":"godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
  "rapier_sha256":"b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7",
  "manifest":"godot/addons/cybersand_native/runtime-provenance.json"},
}
def require(value,message):
    if not value: raise ValueError(message)
def git(root,*args):
    return subprocess.check_output(["git","-C",str(root),*args],text=True,timeout=60).strip()
def digest(path):
    with Path(path).open("rb") as stream: return hashlib.file_digest(stream,"sha256").hexdigest()
def read(path): return json.loads(Path(path).read_text(encoding="utf-8-sig"))
def write(path,value):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8")
def request(parent):
    return {"schema":"mainline-host-evidence-corrective-shards-v1","expected_parent":parent,
      "application_source":APPLICATION,"publication":PUBLICATION,"test_correction":CORRECTION,"test_source":TEST_SOURCE,
      "original_run":RUN,"plan_artifact":PLAN["id"],"shards":{"linux":6,"windows":16},
      "scope":"Complete affected inventories; unchanged published native and application implementation; test-only correction."}
def api(path):
    q=urllib.request.Request("https://api.github.com/repos/techrote/cybersand/"+path,
      headers={"Authorization":"Bearer "+os.environ["GH_TOKEN"],"Accept":"application/vnd.github+json"})
    with urllib.request.urlopen(q,timeout=60) as response: return json.load(response)
def source(args):
    root=args.root.resolve()
    require(git(root,"rev-parse","HEAD")==TEST_SOURCE and git(root,"rev-parse","HEAD^{tree}")==TEST_TREE,"Test checkout differs")
    require(git(root,"show","-s","--format=%P",TEST_SOURCE).split()==[PUBLICATION,CORRECTION],"Corrective merge parents differ")
    require(git(root,"show","-s","--format=%P",CORRECTION)==APPLICATION,"Test correction parent differs")
    for base,head in ((PUBLICATION,TEST_SOURCE),(APPLICATION,CORRECTION)):
        require(set(git(root,"diff","--name-only",base,head).splitlines())==set(FIXES),"Correction changes production source")
    for path,blob in FIXES.items():
        require(git(root,"rev-parse",TEST_SOURCE+":"+path)==blob and git(root,"rev-parse",CORRECTION+":"+path)==blob,
          "Corrected fixture bytes differ")
        actual=(root/path).read_bytes().replace(b"\r\n",b"\n")
        committed=subprocess.check_output(["git","-C",str(root),"show",TEST_SOURCE+":"+path])
        require(actual==committed,"Corrected fixture changed on disk")
    require(git(root,"show","-s","--format=%P",PUBLICATION)==APPLICATION,"Published parent differs")
    allowed={"godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
      "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
      "godot/addons/cybersand_native/runtime-provenance.linux.json",
      "godot/addons/cybersand_native/runtime-provenance.json"}
    require(set(git(root,"diff","--name-only",APPLICATION,PUBLICATION).splitlines())==allowed,"Publication changes application source")
    sys.path.insert(0,str(root/"tools/ci"))
    profile=importlib.import_module("mainline_runtime_publication")
    native=profile.input_ledgers(TEST_SOURCE)["source_inputs"]
    for path,sha256 in native.items():
        require(hashlib.sha256((root/path).read_bytes().replace(b"\r\n",b"\n")).hexdigest()==sha256,"Native source differs")
    return root,native
def prepare(args):
    require(os.environ["GITHUB_REF"]=="refs/heads/"+BRANCH and git(Path("."),"rev-parse","HEAD")==args.workflow_sha,"Wrong orchestration source")
    parent=git(Path("."),"show","-s","--format=%P",args.workflow_sha).split()
    require(len(parent)==1 and read(REQUEST)==request(parent[0]),"Request differs")
    require(git(Path("."),"diff","--name-only",parent[0],args.workflow_sha).splitlines()==[REQUEST],"Request is not isolated")
    require(git(Path("."),"merge-base",BASE,args.workflow_sha)==BASE
      and set(git(Path("."),"diff","--name-only",BASE,args.workflow_sha).splitlines())=={REQUEST,WORKFLOW,HELPER},"Orchestration changes unrelated files")
    root,native=source(args)
    job=api("actions/jobs/"+str(PLAN["job"]));artifact=api("actions/artifacts/"+str(PLAN["id"]))
    require(job["run_id"]==RUN and job["head_sha"]==APPLICATION and job["run_attempt"]==1
      and job["name"]=="full-godot / complete execution budgets" and job["status"]=="completed" and job["conclusion"]=="success","Original plan job differs")
    require(artifact["workflow_run"]["id"]==RUN and artifact["workflow_run"]["head_sha"]==APPLICATION
      and artifact["name"]=="godot-execution-plan-47003623589-1" and artifact["size_in_bytes"]==PLAN["size"]
      and artifact["digest"]=="sha256:"+PLAN["sha256"] and artifact["expired"] is False,"Original plan artifact differs")
    stamp=lambda s:datetime.fromisoformat(s.replace("Z","+00:00"))
    require(stamp(job["started_at"])<=stamp(artifact["created_at"])<=stamp(job["completed_at"]),"Plan outside producer interval")
    require(args.plan.stat().st_size==PLAN["size"] and digest(args.plan)==PLAN["sha256"],"Actual plan archive differs")
    with zipfile.ZipFile(args.plan) as zipped:
        names=zipped.namelist()
        require(len(names)==len(set(names)) and all(not PurePosixPath(n).is_absolute() and ".." not in PurePosixPath(n).parts for n in names),"Unsafe plan archive")
        entries=[n for n in names if PurePosixPath(n).name=="execution-plan.json"]
        require(len(entries)==1 and zipped.testzip() is None,"Ambiguous or corrupt plan")
        original=json.loads(zipped.read(entries[0]))
    runner=importlib.import_module("run_godot_regressions");planner=importlib.import_module("godot_job_plan")
    cases=runner.discover_cases()
    if args.platform=="windows": cases=[c for c in cases if runner.architecture_context.windows_applicable(c)]
    derived=planner.plan(cases,platform=args.platform);original=original[args.platform];spec=SPECS[args.platform]
    require({k:v for k,v in derived.items() if k!="source"}=={k:v for k,v in original.items() if k!="source"},"Original case plan or budgets changed")
    require(original["source"]["commit"]==APPLICATION and original["source"]["run_id"]==str(RUN)
      and original["source"]["run_attempt"]=="1" and original["shard_count"]==spec["shards"] and original["case_count"]==spec["cases"],"Plan source or inventory differs")
    assigned=original["shards"][spec["index"]]["cases"]
    require(len(assigned)==16 and sum(c["name"]=="test_liquid_host_evidence" for c in assigned)==1,"Affected inventory differs")
    tail=api("actions/jobs/"+str(spec["original_job"]))
    require(tail["run_id"]==RUN and tail["head_sha"]==APPLICATION and tail["run_attempt"]==1,"Original tail source differs")
    write(args.output,{"schema":"mainline-host-corrective-plan-v1","application_source":APPLICATION,"publication":PUBLICATION,
      "test_correction":CORRECTION,"test_source":TEST_SOURCE,"test_tree":TEST_TREE,"workflow_source":args.workflow_sha,
      "original_plan_job":job,"original_plan_artifact":artifact,"original_tail_observed":tail,
      "platform":args.platform,"shard_index":spec["index"],"shard_count":spec["shards"],"complete_platform_cases":spec["cases"],
      "assigned_cases":assigned,"original_plan":original,"native_inputs":native,"test_files":FIXES,"status":"prepared-not-executed"})
    print("HOST_CORRECTIVE_PREPARED "+json.dumps({"platform":args.platform,"cases":16,"test_source":TEST_SOURCE,
      "native_build_source":APPLICATION,"publication":PUBLICATION,"execution_minutes":original["execution_minutes"]}),flush=True)
def runtime(args):
    root,native=source(args);spec=SPECS[args.platform]
    manifest=read(root/spec["manifest"])
    require(manifest["source_commit"]==APPLICATION and manifest["source_tree"]=="74898038a0b34ea35bcd360a22a75b5c8103fe8f"
      and manifest["source_inputs"]==native and manifest["sha256"]==spec["native_sha256"]
      and manifest["size"]==spec["native_size"],"Published native provenance differs")
    committed=subprocess.check_output(["git","-C",str(root),"show",PUBLICATION+":"+spec["manifest"]])
    require((root/spec["manifest"]).read_bytes()==committed,"Published manifest changed")
    require(digest(root/spec["native"])==spec["native_sha256"] and (root/spec["native"]).stat().st_size==spec["native_size"]
      and digest(root/spec["rapier"])==spec["rapier_sha256"],"Published runtime bytes differ")
    for field in ("native","rapier"):
        pointer=git(root,"show",PUBLICATION+":"+spec[field])
        require("oid sha256:"+spec[field+"_sha256"] in pointer,"Committed runtime pointer differs")
    if args.platform=="windows":
        check=importlib.import_module("run_windows_godot_regressions").verify_retained_runtime(root)
        require(check["cybersand_runtime"]["sha256"]==spec["native_sha256"],"Existing Windows runtime verifier differs")
    else:
        from check_repository import verify_rapier_overrides
        require(not verify_rapier_overrides(root,read(root/"godot/third_party/rapier2d.lock.json")),"Selected Rapier provenance differs")
    write(args.output,{"status":"verified-not-executed","platform":args.platform,"test_source":TEST_SOURCE,
      "application_source":APPLICATION,"runtime_publication":PUBLICATION,"native_build_source":APPLICATION,
      "native_sha256":spec["native_sha256"],"rapier_sha256":spec["rapier_sha256"],"manifest_sha256":digest(root/spec["manifest"]),
      "native_inputs":native,"test_only_exception":FIXES})
    print("HOST_CORRECTIVE_RUNTIME "+json.dumps({"platform":args.platform,"native_sha256":spec["native_sha256"],
      "runtime_publication":PUBLICATION,"test_source":TEST_SOURCE}),flush=True)
def result(args):
    root,native=source(args);spec=SPECS[args.platform];plan=read(args.plan)
    require(plan["test_source"]==TEST_SOURCE and plan["test_files"]==FIXES,"Prepared source closure differs")
    file=args.results/("windows-execution.json" if args.platform=="windows" else "timings.json")
    report=read(file);assigned=[c["name"] for c in plan["assigned_cases"]]
    require(report.get("status")=="passed" and report.get("completed") is True and report.get("source_drift")==[]
      and report.get("assigned_cases")==assigned,"Corrected complete shard failed or changed source")
    rows=[r for r in report["results"] if r.get("role")=="case"]
    require(len(rows)==16 and [r["name"] for r in rows]==assigned and all(r["status"]=="passed" for r in rows),
      "Corrected inventory did not finish exactly once")
    identity=report if args.platform=="windows" else report["identity"]
    source_key="source_commit" if args.platform=="windows" else "source_sha"
    require(identity[source_key]==TEST_SOURCE and identity["source_tree"]==TEST_TREE
      and identity["run_id"]==os.environ["GITHUB_RUN_ID"] and identity["run_attempt"]==os.environ["GITHUB_RUN_ATTEMPT"],
      "Executed source/run differs")
    require(identity["cybersand_runtime"]["sha256"]==spec["native_sha256"]
      and identity["rapier_runtime"]["sha256"]==spec["rapier_sha256"],"Executed runtime differs")
    require(identity["shard_count"]==spec["shards"] and identity["shard_index"]==spec["index"],"Executed shard differs")
    logs={}
    for row in report["results"]:
        relative=Path(row["log"])
        require(not relative.is_absolute() and ".." not in relative.parts,"Unsafe case log")
        logs[relative.as_posix()]=digest(args.results/relative)
    if args.platform=="windows": require(logs==report["log_sha256"],"Windows log identities differ")
    host=(args.results/"test_liquid_host_evidence.log").read_text(encoding="utf-8",errors="replace")
    matches=re.findall(r"(?m)^LIQUID_HOST_EVIDENCE: ([0-9]+) assertions, ([0-9]+) failures\s*$",host)
    require(len(matches)==1 and int(matches[0][0])>1024 and int(matches[0][1])==0,"Host-evidence fixture did not complete")
    require(digest(root/spec["native"])==spec["native_sha256"] and digest(root/spec["rapier"])==spec["rapier_sha256"],"Runtime changed during execution")
    write(args.output,{"schema":"mainline-host-corrective-shard-result-v1","status":"passed","platform":args.platform,
      "application_source":APPLICATION,"publication":PUBLICATION,"test_correction":CORRECTION,"test_source":TEST_SOURCE,
      "test_tree":TEST_TREE,"workflow_source":args.workflow_sha,"actual_run":os.environ["GITHUB_RUN_ID"],
      "actual_attempt":os.environ["GITHUB_RUN_ATTEMPT"],"original_run":RUN,"original_job":spec["original_job"],
      "original_job_relabelled":False,"assigned_cases":assigned,"executed_cases":16,"host_assertions":int(matches[0][0]),
      "native_sha256":spec["native_sha256"],"rapier_sha256":spec["rapier_sha256"],"report_sha256":digest(file),
      "log_sha256":logs,"test_only_exception":FIXES,"physical_owner_acceptance":False,
      "scope":"Complete original affected inventory on published a21 bytes with only the two declared qualification files corrected. Original attempts remain separate."})
    print("HOST_CORRECTIVE_COMPLETE "+json.dumps({"platform":args.platform,"cases":16,"test_source":TEST_SOURCE,
      "publication":PUBLICATION,"host_assertions":int(matches[0][0]),"original_attempt_relabelled":False}),flush=True)
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command",choices=("prepare","runtime","result"))
    parser.add_argument("--root",type=Path,required=True)
    parser.add_argument("--platform",choices=tuple(SPECS),required=True)
    parser.add_argument("--workflow-sha",required=True)
    parser.add_argument("--plan",type=Path)
    parser.add_argument("--results",type=Path)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    {"prepare":prepare,"runtime":runtime,"result":result}[args.command](args)
if __name__=="__main__": main()
