#!/usr/bin/env python3
"""Read every original application shard archive and explicit supplemental result."""
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import tempfile
import urllib.request
import zipfile

REPO="techrote/cybersand"
BRANCH="qualification/mainline-convergence-002-evidence-001"
REQUEST=".github/mainline-application-inventory-request.json"
INDEX="docs/audits/mainline-convergence-002/application-inventory-inputs.json"
HELPER="tools/mainline_convergence/inspect_application_inventory.py"
WORKFLOW=".github/workflows/mainline-application-inventory.yml"

def require(value, message):
    if not value:
        raise ValueError(message)

def canonical(value):
    return (json.dumps(value, indent=2, sort_keys=True, allow_nan=False)+"\n").encode()

def digest(data):
    return hashlib.sha256(data).hexdigest()

def write(path,value):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(canonical(value))

def git(*args):
    return subprocess.check_output(["git",*args],timeout=60).decode().strip()

def api(path):
    req=urllib.request.Request("https://api.github.com/repos/"+REPO+"/"+path,
        headers={"Authorization":"Bearer "+os.environ["GH_TOKEN"],
                 "Accept":"application/vnd.github+json","X-GitHub-Api-Version":"2022-11-28"})
    with urllib.request.urlopen(req,timeout=90) as response:
        return json.load(response)

def admit(expected):
    require(os.environ.get("GITHUB_REPOSITORY")==REPO and os.environ.get("GITHUB_REF")=="refs/heads/"+BRANCH,
            "Unregistered repository or auxiliary branch")
    require(git("rev-parse","HEAD")==expected,"Inspector checkout differs")
    parents=git("show","-s","--format=%P","HEAD").split()
    require(len(parents)==1,"Inspector request must have one parent")
    request=json.loads(Path(REQUEST).read_bytes())
    require(request=={"schema":"mainline-application-inventory-request-v1","sequence":1,
                      "inspector_source":parents[0],"index_sha256":digest(Path(INDEX).read_bytes()),
                      "original_run":47003623589,"archives":74,"selected_shards":70,"platform_cases":1106},
            "Inspector request differs")
    require(git("diff-tree","--no-commit-id","--name-only","-r","HEAD").splitlines()==[REQUEST],
            "Request checkpoint includes unrelated changes")
    require(git("status","--porcelain","--untracked-files=no")=="","Tracked inspector source is dirty")
    return request

def metadata(entry):
    artifact=api("actions/artifacts/"+str(entry["artifact_id"]))
    job=api("actions/jobs/"+str(entry["job_id"]))
    run=api("actions/runs/"+str(entry["run_id"]))
    require(run["id"]==entry["run_id"] and run["run_attempt"]==entry["run_attempt"]
            and run["head_sha"]==entry["workflow_source"],"Producer run differs")
    require(job["id"]==entry["job_id"] and job["run_id"]==entry["run_id"]
            and job["run_attempt"]==entry["run_attempt"] and job["head_sha"]==entry["workflow_source"]
            and job["name"]==entry["job_name"] and job["status"]=="completed"
            and job["conclusion"]==entry["job_conclusion"],"Producer job differs")
    require(artifact["id"]==entry["artifact_id"] and artifact["name"]==entry["artifact_name"]
            and artifact["size_in_bytes"]==entry["archive_bytes"]
            and artifact["digest"]=="sha256:"+entry["archive_sha256"] and artifact["expired"] is False
            and artifact["workflow_run"]["id"]==entry["run_id"]
            and artifact["workflow_run"]["head_sha"]==entry["workflow_source"],"Artifact identity differs")
    stamp=lambda text:datetime.fromisoformat(text.replace("Z","+00:00"))
    require(stamp(job["started_at"])<=stamp(artifact["created_at"])<=stamp(job["completed_at"]),
            "Artifact is outside exact producer job interval")
    return {"artifact":artifact,"job":job,"run":{key:run[key] for key in
        ("id","run_attempt","head_sha","head_branch","status","conclusion","created_at","updated_at")}}

def acquire(entry, temporary, output):
    custody=metadata(entry)
    target=temporary/(str(entry["artifact_id"])+".zip")
    with target.open("xb") as handle:
        subprocess.run(["gh","api","repos/"+REPO+"/actions/artifacts/"+str(entry["artifact_id"])+"/zip"],
                       stdout=handle,check=True,timeout=600)
    data=target.read_bytes()
    require(len(data)==entry["archive_bytes"] and digest(data)==entry["archive_sha256"],
            "Downloaded archive differs")
    write(output/"custody"/(str(entry["artifact_id"])+".json"),custody)
    return target

def members(zipped):
    result={}
    casefold=set()
    total=0
    for info in zipped.infolist():
        name=info.filename
        path=PurePosixPath(name)
        require(not path.is_absolute() and ".." not in path.parts and "\\" not in name
                and ":" not in name and "\x00" not in name,"Unsafe archive member")
        require(name not in result and name.casefold() not in casefold,"Duplicate archive member")
        casefold.add(name.casefold())
        require(not stat.S_ISLNK(info.external_attr>>16),"Archive contains a symlink")
        if info.is_dir():
            continue
        total+=info.file_size
        require(total<=2*1024**3 and info.file_size<=256*1024**2,"Archive decompression exceeds inspector bound")
        hasher=hashlib.sha256()
        with zipped.open(info) as handle:
            for block in iter(lambda:handle.read(1024*1024),b""):
                hasher.update(block)
        result[name]={"bytes":info.file_size,"sha256":hasher.hexdigest()}
    require(result,"Empty archive")
    return result

def identity(report,platform):
    return report if platform=="windows" else report["identity"]

def choose_report(zipped, inventory, entry):
    matches=[]
    filename="windows-execution.json" if entry["platform"]=="windows" else "timings.json"
    for name in inventory:
        if PurePosixPath(name).name!=filename:
            continue
        report=json.loads(zipped.read(name))
        ident=identity(report,entry["platform"])
        if str(ident.get("run_id"))==str(entry["run_id"]) and ident.get("shard_index")==entry["shard"]:
            matches.append((name,report))
    require(len(matches)==1,"Missing or ambiguous exact execution report")
    return matches[0]

def verify_report(report,name,inventory,entry,plan,index):
    platform=entry["platform"]
    ident=identity(report,platform)
    source_key="source_commit" if platform=="windows" else "source_sha"
    require(ident.get(source_key)==entry["application_source"] and ident.get("source_tree")==entry["application_tree"]
            and str(ident.get("run_id"))==str(entry["run_id"])
            and str(ident.get("run_attempt"))==str(entry["run_attempt"]),"Report source or run differs")
    require(ident.get("shard_index")==entry["shard"] and ident.get("shard_count")==index["expected_shards"][platform],
            "Report shard coordinates differ")
    require(ident["cybersand_runtime"]["sha256"]==entry["native_sha256"]
            and ident["rapier_runtime"]["sha256"]==index["rapier_sha256"][platform],"Actual runtime hashes differ")
    require(ident.get("godot_version")=="4.7.stable.official.5b4e0cb0f","Official engine version differs")
    require(isinstance(ident.get("tested_inputs"),dict) and ident["tested_inputs"],"Tested input ledger missing")
    required_cases=plan[platform]["shards"][entry["shard"]]["cases"]
    assigned=[case["name"] for case in required_cases]
    require(report.get("assigned_cases")==assigned,"Ordered assigned inventory differs")
    rows=report.get("results",[])
    actual=[row for row in rows if row.get("role")=="case"]
    require([row["name"] for row in actual]==assigned,"Ordered executed inventory differs")
    require(len(rows)==len(actual)+1 and rows[0]["name"]=="import" and rows[0]["role"]=="preflight",
            "Missing or unexpected import/case execution")
    require(report.get("completed") is True and report.get("source_drift")==[],"Incomplete or changed-source execution")
    if platform=="windows":
        require(report.get("case_plan")==required_cases and report.get("executed_case_count")==len(assigned),
                "Windows complete plan or count differs")
    for row,case in zip(actual,required_cases):
        require(row["timeout_seconds"]==case["timeout_seconds"]
                and row["requires_display"]==case["requires_display"],"Case budget or display contract changed")
    parent=PurePosixPath(name).parent
    logs={}
    for row in rows:
        relative=PurePosixPath(row["log"])
        require(not relative.is_absolute() and ".." not in relative.parts and "\\" not in str(relative),
                "Unsafe log path")
        logname=(parent/relative).as_posix()
        require(logname in inventory and inventory[logname]["sha256"]==row["log_sha256"],"Actual case log differs")
        logs[row["log"]]=row["log_sha256"]
        if row.get("status")=="passed":
            require(row.get("natural_completion") is True and row.get("returncode")==0
                    and not any(row.get(key) for key in ("diagnostic_error","launch_error","capture_error",
                               "skip_messages","timeout_kind","failed_context_producers")),"Claimed pass lacks natural clean completion")
            if "independent_evidence" in row:
                require(row["independent_evidence"].get("status")=="passed","Independent raw-case verification failed")
    if platform=="windows":
        require(report.get("log_sha256")==logs,"Windows complete log hash map differs")
    failures=[row["name"] for row in rows if row.get("status")!="passed"]
    if entry["selected"]:
        require(report.get("status")=="passed" and not failures,"Selected execution did not pass")
    else:
        expected=[row[2] for row in index["expected_original_failures"] if row[:2]==[platform,entry["shard"]]]
        require(report.get("status")=="failed" and failures==expected,"Original failure population differs")
    return {"platform":platform,"shard":entry["shard"],"artifact_id":entry["artifact_id"],"job_id":entry["job_id"],
            "run_id":entry["run_id"],"workflow_source":entry["workflow_source"],"application_source":entry["application_source"],
            "application_tree":entry["application_tree"],"native_sha256":entry["native_sha256"],
            "rapier_sha256":index["rapier_sha256"][platform],"kind":entry["kind"],"selected":entry["selected"],
            "report_member":name,"report_sha256":inventory[name]["sha256"],
            "tested_inputs_sha256":digest(canonical(ident["tested_inputs"])),
            "cases":[{"name":row["name"],"status":row["status"],"seconds":row["seconds"],
                      "natural_completion":row["natural_completion"],"returncode":row["returncode"],
                      "log_sha256":row["log_sha256"],"timeout_seconds":row["timeout_seconds"],
                      "requires_display":row["requires_display"],
                      "independent_evidence_status":row.get("independent_evidence",{}).get("status")}
                     for row in actual],"failures":failures}

def controls(report,name,inventory,entry,plan,index):
    mutations=[
        ("foreign_source",lambda r:r.update(source_commit="0"*40)),
        ("incomplete_window",lambda r:r.update(completed=False)),
        ("missing_case",lambda r:r["results"].pop()),
        ("duplicate_case",lambda r:r["results"].append(copy.deepcopy(r["results"][-1]))),
        ("nonzero_exit",lambda r:r["results"][-1].update(returncode=3)),
        ("unnatural_completion",lambda r:r["results"][-1].update(natural_completion=False)),
        ("changed_log",lambda r:r["results"][-1].update(log_sha256="0"*64)),
    ]
    require(entry["platform"]=="windows" and entry["selected"],"Control fixture must be an actual complete Windows pass")
    results=[]
    for label,mutate in mutations:
        altered=copy.deepcopy(report);mutate(altered)
        try:
            verify_report(altered,name,inventory,entry,plan,index)
        except (ValueError,KeyError):
            results.append({"control":label,"rejected":True})
        else:
            raise ValueError("Adversarial control was accepted: "+label)
    return results

def inspect(entry,path,plan,index,output):
    with zipfile.ZipFile(path) as zipped:
        inventory=members(zipped)
        name,report=choose_report(zipped,inventory,entry)
        row=verify_report(report,name,inventory,entry,plan,index)
        write(output/"members"/(str(entry["artifact_id"])+".json"),inventory)
        write(output/"reports"/(str(entry["artifact_id"])+".json"),report)
        if entry["platform"]=="windows" and entry["shard"]==0 and entry["selected"]:
            write(output/"adversarial-controls.json",controls(report,name,inventory,entry,plan,index))
        if not entry["selected"]:
            for failure in row["failures"]:
                record=next(item for item in report["results"] if item["name"]==failure)
                logname=(PurePosixPath(name).parent/record["log"]).as_posix()
                target=output/"original-failures"/(str(entry["job_id"])+"-"+failure+".log")
                target.parent.mkdir(parents=True,exist_ok=True)
                target.write_bytes(zipped.read(logname))
    print("APPLICATION_SHARD_READBACK "+json.dumps({key:row[key] for key in
        ("platform","shard","artifact_id","run_id","kind","selected","failures")}),flush=True)
    return row

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workflow-sha",required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    request=admit(args.workflow_sha)
    index=json.loads(Path(INDEX).read_bytes())
    require(index["schema"]=="mainline-application-inventory-inputs-v1" and len(index["entries"])==73,
            "Input inventory shape differs")
    require(len({row["artifact_id"] for row in index["entries"]})==73,"Duplicate input artifacts")
    args.output.mkdir(parents=True,exist_ok=False)
    write(args.output/"request.json",request)
    write(args.output/"inputs.json",index)
    with tempfile.TemporaryDirectory(prefix="mainline-application-archives-") as temporary:
        temporary=Path(temporary)
        path=acquire(index["plan"],temporary,args.output)
        with zipfile.ZipFile(path) as zipped:
            inventory=members(zipped)
            names=[name for name in inventory if PurePosixPath(name).name=="execution-plan.json"]
            require(len(names)==1,"Plan archive has no unique complete inventory")
            plan=json.loads(zipped.read(names[0]))
            write(args.output/"execution-plan.json",plan)
            write(args.output/"members"/(str(index["plan"]["artifact_id"])+".json"),inventory)
        for platform in ("linux","windows"):
            value=plan[platform]
            require(value["case_count"]==index["expected_cases"][platform]
                    and value["shard_count"]==index["expected_shards"][platform]
                    and value["source"]["commit"]==index["original_source"]
                    and value["source"]["tree"]==index["original_tree"]
                    and value["source"]["tracked_delta_sha256"] is None,"Original complete plan differs")
            require([shard["index"] for shard in value["shards"]]==list(range(value["shard_count"])),"Plan shard coordinates differ")
            cases=[case["name"] for shard in value["shards"] for case in shard["cases"]]
            require(len(cases)==len(set(cases))==value["case_count"],"Plan is not a complete unique inventory")
        def work(entry):
            path=acquire(entry,temporary,args.output)
            return inspect(entry,path,plan,index,args.output)
        with ThreadPoolExecutor(max_workers=4) as executor:
            rows=list(executor.map(work,index["entries"]))
    for platform in ("linux","windows"):
        selected=sorted((row for row in rows if row["platform"]==platform and row["selected"]),key=lambda row:row["shard"])
        require([row["shard"] for row in selected]==list(range(index["expected_shards"][platform])),
                "Selected shard inventory has a gap or overlap")
        actual=[case["name"] for row in selected for case in row["cases"]]
        expected=[case["name"] for shard in plan[platform]["shards"] for case in shard["cases"]]
        require(actual==expected and len(actual)==len(set(actual))==index["expected_cases"][platform],
                "Selected platform inventory is incomplete or duplicated")
    result={"schema":"mainline-application-inventory-readback-v1","status":"passed",
        "inspector_source":args.workflow_sha,"inspector_run":os.environ["GITHUB_RUN_ID"],
        "inspector_attempt":os.environ["GITHUB_RUN_ATTEMPT"],"original_run":index["original_run"],
        "original_run_relabelled":False,"archives_verified":74,"original_shards":70,"original_success_shards":67,
        "original_failed_shards":3,"selected_shards":70,"platform_cases":index["expected_cases"],
        "selected_executions":sum(len(row["cases"]) for row in rows if row["selected"]),
        "selected_source_scopes":{"original_success":1064,"unchanged_retry":10,"corrected_fixture_on_published_runtime":32},
        "physical_owner_acceptance":False,"single_source_campaign_claim":False,
        "scope":"Complete retained platform inventory; original and supplemental source/runtime identities remain distinct.",
        "shards":rows}
    require(result["selected_executions"]==1106,"Complete platform total differs")
    write(args.output/"application-inventory.verified.json",result)
    print("APPLICATION_INVENTORY_COMPLETE "+json.dumps({key:value for key,value in result.items() if key!="shards"}),flush=True)

if __name__=="__main__":
    main()
