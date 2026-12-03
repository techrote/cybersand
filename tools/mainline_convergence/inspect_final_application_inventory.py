#!/usr/bin/env python3
"""Independently read the complete final-source application archive population."""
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
import shutil
import sys
import subprocess
import tempfile
import urllib.request
import zipfile

REPO="techrote/cybersand"
BRANCH="qualification/mainline-convergence-002-evidence-001"
REQUEST=".github/mainline-final-application-inventory-request.json"
INDEX="docs/audits/mainline-convergence-002/final-application-inventory-inputs.json"
HELPER="tools/mainline_convergence/inspect_final_application_inventory.py"
WORKFLOW=".github/workflows/mainline-final-application-inventory.yml"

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
    require(request=={"schema":"mainline-final-application-inventory-request-v1","sequence":1,
                      "inspector_source":parents[0],"index_sha256":digest(Path(INDEX).read_bytes()),
                      "original_run":47020087562,"archives":71,"supplemental_runtime_archives":1,"selected_shards":70,"platform_cases":1106},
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


def extract_checked(path, target, flatten=False):
    target.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path) as zipped:
        inventory = members(zipped)
        names = set()
        for name in inventory:
            relative = PurePosixPath(name).name if flatten else name
            require(relative not in names, "Flattened archive aliases")
            names.add(relative)
            destination = target / relative
            require(not destination.exists(), "Extraction would overwrite a file")
            destination.parent.mkdir(parents=True, exist_ok=True)
            with zipped.open(name) as source, destination.open("xb") as sink:
                shutil.copyfileobj(source, sink, length=1024*1024)
            require(digest(destination.read_bytes()) == inventory[name]["sha256"], "Extracted member changed")
    return inventory

def prepare_canonical(source_root, index, output):
    source_root = source_root.resolve()
    require(subprocess.check_output(["git","-C",str(source_root),"rev-parse","HEAD"],text=True).strip()
            == index["original_source"], "Canonical root is not exact original source")
    require(subprocess.check_output(["git","-C",str(source_root),"diff","--name-only","HEAD"],text=True).strip()
            == "", "Canonical root has tracked changes")
    sys.path.insert(0, str(source_root/"tools/ci"))
    import godot_attempt_custody as frozen_custody
    class Client:
        def json(self, path):
            prefix = "/repos/"+REPO+"/"
            require(path.startswith(prefix), "Foreign custody API request")
            return api(path[len(prefix):])
    client = Client()
    run_id = str(index["original_run"])
    jobs = frozen_custody.inventory(client, REPO, run_id, "jobs")
    artifacts = frozen_custody.inventory(client, REPO, run_id, "artifacts")
    custody = frozen_custody.select_coverage(jobs, artifacts, platform="linux", run_id=run_id,
        attempt=1, source=index["original_source"], shard_count=index["expected_shards"]["linux"],
        job_prefix="full-godot / ")
    require(custody["plan"]["artifact_id"] == index["plan"]["artifact_id"]
            and custody["runtime"]["artifact_id"] == index["recovery_runtime"]["artifact_id"],
            "Frozen resolver selected foreign plan/runtime")
    for entry in index["entries"]:
        if entry["platform"] == "linux":
            require(custody["shards"][str(entry["shard"])]["artifact_id"] == entry["artifact_id"],
                    "Frozen resolver selected a different shard")
    for key in ("required_art_job", "original_failed_aggregate"):
        expected = index[key]
        selected = [job for job in jobs if job["id"] == expected["id"]]
        require(len(selected) == 1, "Original gating job is missing")
        job = selected[0]
        require(job["name"] == expected["name"] and job["conclusion"] == expected["conclusion"]
                and job["status"] == "completed" and job["run_id"] == index["original_run"]
                and job["run_attempt"] == 1 and job["head_sha"] == index["original_source"],
                "Original gating job identity changed")
        write(output/(key+".json"), job)
    write(output/"original-provider-inventory.json", {"jobs":jobs,"artifacts":artifacts})
    write(source_root/"build/linux-custody.json", custody)
    write(output/"linux-custody.json", custody)
    return custody

def finish_canonical(source_root, index, output):
    runtime = source_root/"build/linux-runtime"
    checked = subprocess.run(["sha256sum","--check","--strict","runtime.sha256"],
        cwd=runtime, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    (output/"runtime-sha256-check.log").write_text(checked.stdout, encoding="utf-8")
    require(checked.returncode == 0, "Original runtime checksum inventory failed")
    require((runtime/"source-sha.txt").read_text().strip() == index["original_source"],
            "Original built runtime source differs")
    source = index["original_source"]
    command = [sys.executable,"tools/ci/verify_linux_godot_shards.py",
        "--root","build/linux-coverage-input","--runtime","build/linux-runtime",
        "--source-sha",source,"--run-id",str(index["original_run"]),"--attempt","1",
        "--custody","build/linux-custody.json","--execution-plan","build/coverage-plan/execution-plan.json",
        "--shard-count",str(index["expected_shards"]["linux"]),
        "--godot-version","4.7.stable.official.5b4e0cb0f","--output","build/linux-coverage.json"]
    completed = subprocess.run(command, cwd=source_root, text=True, stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT, timeout=1200)
    (output/"canonical-linux-verifier.log").write_text(completed.stdout,encoding="utf-8")
    coverage_path = source_root/"build/linux-coverage.json"
    if coverage_path.is_file():
        shutil.copyfile(coverage_path,output/"canonical-linux-coverage.json")
    readbacks = source_root/"build/linux-play-readback"
    if readbacks.exists():
        shutil.copytree(readbacks,output/"linux-play-readback",dirs_exist_ok=False)
    require(completed.returncode == 0, "Frozen canonical Linux verifier failed")
    coverage = json.loads(coverage_path.read_bytes())
    require(coverage["status"] == "passed" and coverage["source_sha"] == source
            and coverage["source_tree"] == index["original_tree"]
            and coverage["run_id"] == str(index["original_run"]) and coverage["run_attempt"] == "1"
            and coverage["shard_count"] == 36 and coverage["case_count"] == 569,
            "Canonical Linux completion differs")
    require(subprocess.check_output(["git","-C",str(source_root),"diff","--name-only","HEAD"],text=True).strip()
            == "", "Canonical source changed during readback")
    result = {"status":"passed","original_run_relabelled":False,
        "original_failed_aggregate_job":index["original_failed_aggregate"]["id"],
        "original_source":source,"original_tree":index["original_tree"],
        "original_run":index["original_run"],"original_attempt":1,
        "canonical_verifier_command":command,
        "canonical_verifier_sha256":digest((source_root/"tools/ci/verify_linux_godot_shards.py").read_bytes()),
        "canonical_custody_sha256":digest((source_root/"tools/ci/godot_attempt_custody.py").read_bytes()),
        "coverage_sha256":digest(coverage_path.read_bytes()),
        "case_count":coverage["case_count"],"shard_count":coverage["shard_count"],
        "art_graphical_job":index["required_art_job"]["id"],
        "scope":"Original exact source, complete original shards, plan, runtime and Art gate; unchanged canonical verifier; auxiliary read-only recovery after original acquisition failure."}
    write(output/"canonical-linux-recovery.verified.json",result)
    print("CANONICAL_LINUX_RECOVERY_COMPLETE "+json.dumps(result),flush=True)
    return result



def exercise_permanent_downloader(correction_root, source_root, index, custody, output):
    import importlib.util
    correction_source="25b57710bac52adbfc0511acb2b274b0b9279f07"
    require(subprocess.check_output(["git","-C",str(correction_root),"rev-parse","HEAD"],text=True).strip()
            == correction_source, "Permanent downloader checkout differs")
    require(subprocess.check_output(["git","-C",str(correction_root),"diff","--name-only","HEAD"],text=True).strip()
            == "", "Permanent downloader source is dirty")
    helper=correction_root/"tools/ci/download_godot_custody.py"
    spec=importlib.util.spec_from_file_location("corrective_downloader",helper)
    module=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    receipts=[]
    for group,key in (("plan","plan"),("runtime","recovery_runtime")):
        expected=index[key]
        receipt=module.download(module.GitHub(os.environ["GH_TOKEN"]),REPO,custody,group,
            output/"permanent-downloader"/group,run_id=str(index["original_run"]),
            source=index["original_source"],attempt="1")
        require(len(receipt["artifacts"])==1,"Permanent downloader returned unexpected inventory")
        row=receipt["artifacts"][0]
        require(row["artifact_id"]==expected["artifact_id"] and row["name"]==expected["artifact_name"]
                and row["sha256"]==expected["archive_sha256"] and row["bytes"]==expected["archive_bytes"],
                "Permanent downloader accepted different original bytes")
        receipts.append(receipt)
    result={"status":"passed","helper_source":correction_source,"helper_sha256":digest(helper.read_bytes()),
        "original_run":index["original_run"],"original_source":index["original_source"],
        "explicit_original_arguments":True,"environment_identity_overridden":False,
        "scope":"Exact proposed permanent downloader executed against original plan/runtime IDs beyond the first artifact page. Duplicate transfers of the same two authenticated archives; no new application execution.",
        "receipts":receipts}
    result["extracted_files"]={path.relative_to(output/"permanent-downloader").as_posix():{"bytes":path.stat().st_size,"sha256":digest(path.read_bytes())} for path in sorted((output/"permanent-downloader").rglob("*")) if path.is_file()}
    write(output/"permanent-downloader.verified.json",result)
    shutil.rmtree(output/"permanent-downloader")
    print("PERMANENT_DIRECT_DOWNLOADER_COMPLETE "+json.dumps(result),flush=True)
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workflow-sha",required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--source-root",type=Path,required=True)
    parser.add_argument("--correction-root",type=Path,required=True)
    args=parser.parse_args()
    args.output=args.output.resolve()
    args.source_root=args.source_root.resolve()
    request=admit(args.workflow_sha)
    index=json.loads(Path(INDEX).read_bytes())
    require(index["schema"]=="mainline-final-application-inventory-inputs-v1" and len(index["entries"])==70,
            "Input inventory shape differs")
    require(len({row["artifact_id"] for row in index["entries"]})==70,"Duplicate input artifacts")
    args.output.mkdir(parents=True,exist_ok=False)
    write(args.output/"request.json",request)
    write(args.output/"inputs.json",index)
    custody=prepare_canonical(args.source_root,index,args.output)
    direct_download=exercise_permanent_downloader(args.correction_root.resolve(),args.source_root,index,custody,args.output)
    with tempfile.TemporaryDirectory(prefix="mainline-application-archives-") as temporary:
        temporary=Path(temporary)
        path=acquire(index["plan"],temporary,args.output)
        with zipfile.ZipFile(path) as zipped:
            inventory=members(zipped)
            names=[name for name in inventory if PurePosixPath(name).name=="execution-plan.json"]
            require(len(names)==1,"Plan archive has no unique complete inventory")
            plan_bytes=zipped.read(names[0])
            plan=json.loads(plan_bytes)
            canonical_plan=args.source_root/"build/coverage-plan/execution-plan.json"
            canonical_plan.parent.mkdir(parents=True,exist_ok=True)
            require(not canonical_plan.exists(),"Canonical plan already exists")
            canonical_plan.write_bytes(plan_bytes)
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
            row=inspect(entry,path,plan,index,args.output)
            if entry["platform"]=="linux":
                extract_checked(path,args.source_root/"build/linux-coverage-input"/custody["shards"][str(entry["shard"])]["name"])
            return row
        with ThreadPoolExecutor(max_workers=4) as executor:
            rows=list(executor.map(work,index["entries"]))
        runtime_path=acquire(index["recovery_runtime"],temporary,args.output)
        runtime_inventory=extract_checked(runtime_path,args.source_root/"build/linux-runtime",flatten=True)
        write(args.output/"members"/(str(index["recovery_runtime"]["artifact_id"])+".json"),runtime_inventory)
        canonical_recovery=finish_canonical(args.source_root,index,args.output)
    for platform in ("linux","windows"):
        selected=sorted((row for row in rows if row["platform"]==platform and row["selected"]),key=lambda row:row["shard"])
        require([row["shard"] for row in selected]==list(range(index["expected_shards"][platform])),
                "Selected shard inventory has a gap or overlap")
        actual=[case["name"] for row in selected for case in row["cases"]]
        expected=[case["name"] for shard in plan[platform]["shards"] for case in shard["cases"]]
        require(actual==expected and len(actual)==len(set(actual))==index["expected_cases"][platform],
                "Selected platform inventory is incomplete or duplicated")
    result={"schema":"mainline-final-application-inventory-readback-v1","status":"passed",
        "inspector_source":args.workflow_sha,"inspector_run":os.environ["GITHUB_RUN_ID"],
        "inspector_attempt":os.environ["GITHUB_RUN_ATTEMPT"],"original_run":index["original_run"],
        "original_run_relabelled":False,"archives_verified":72,"application_archives_verified":71,"supplemental_runtime_archives_verified":1,"original_shards":70,"original_success_shards":70,
        "original_failed_shards":0,"selected_shards":70,"platform_cases":index["expected_cases"],
        "selected_executions":sum(len(row["cases"]) for row in rows if row["selected"]),
        "selected_source_scopes":{"complete_exact_source_platform_inventory":1106},
        "physical_owner_acceptance":False,"single_source_campaign_claim":True,"canonical_linux_recovery":canonical_recovery,"permanent_direct_downloader":direct_download,
        "scope":"Complete final application source inventory; actual per-platform full-suite binary identities remain distinct from published Windows metadata bytes.",
        "shards":rows}
    require(result["selected_executions"]==1106,"Complete platform total differs")
    write(args.output/"application-inventory.verified.json",result)
    print("FINAL_APPLICATION_INVENTORY_COMPLETE "+json.dumps({key:value for key,value in result.items() if key!="shards"}),flush=True)

if __name__=="__main__":
    main()
