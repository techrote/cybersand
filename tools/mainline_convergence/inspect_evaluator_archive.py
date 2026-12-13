#!/usr/bin/env python3
"""Independently read the exact delivered ZIP and both original execution receipts."""
import argparse
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import zipfile
import urllib.request

SOURCE = "20f7486413eae49c62dc81b59a6f006b1daac6d9"
RUN = 47003623266
BASE = "fd2fcb20cb55be466e9d6db8c617f86bf4aae717"
BRANCH = "qualification/mainline-convergence-002-evidence-001"
REQUEST = ".github/mainline-evaluator-inspection-request.json"
WORKFLOW = ".github/workflows/mainline-evaluator-inspection.yml"
HELPER = "tools/mainline_convergence/inspect_evaluator_archive.py"
NATIVE = "9a7601ce1ef38c0a1236fada9bf3c5cd92b52778abf24c4af0e6b568b172e2cf"
ARTIFACTS = {
 "owner": [15673198916, "mainline-convergence-owner-windows-" + SOURCE + "-1", 99126755, "a49b7f3474894f40272a27922bcc43fa968ae1cbd8e9fb931f7f4ef2b190413a", 143918032430, "consolidate complete windows runtime custody"],
 "headless": [15672158838, "mainline-owner-execution-headless-47003623266-1", 18387, "d9195c306f064311499eaadee74544036413f1fe501a771463471666db778142", 143918710510, "execute cumulative evaluator headless"],
 "graphical": [15674135588, "mainline-owner-execution-graphical-47003623266-1", 80710, "b3d66ab18ab5251d9ff7f8aacc594a08be7059e99c5443d7bfdc81fdde97bf28", 143918710577, "execute cumulative evaluator graphical"],
}
def require(value, message):
    if not value:
        raise ValueError(message)
def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()
def sha(path):
    with Path(path).open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()
def api(path):
    req = urllib.request.Request("https://api.github.com/repos/techrote/cybersand/" + path,
      headers={"Authorization":"Bearer " + os.environ["GH_TOKEN"], "Accept":"application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=60) as response:
        return json.load(response)
def checked_archive(path, spec):
    require(path.stat().st_size == spec[2] and sha(path) == spec[3], "Downloaded outer archive differs")
    archive = zipfile.ZipFile(path)
    names = set()
    for member in archive.infolist():
        path = PurePosixPath(member.filename.replace("\\", "/"))
        require(not path.is_absolute() and ".." not in path.parts and str(path).casefold() not in names, "Archive path alias")
        names.add(str(path).casefold())
    require(archive.testzip() is None, "Archive CRC failure")
    return archive
def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workflow-sha", required=True)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args=parser.parse_args()
    require(os.environ["GITHUB_REF"] == "refs/heads/" + BRANCH and git("rev-parse","HEAD") == args.workflow_sha, "Unexpected inspection source")
    parents=git("show","-s","--format=%P",args.workflow_sha).split()
    require(len(parents)==1 and git("diff","--name-only",parents[0],args.workflow_sha).splitlines()==[REQUEST], "Inspection request not isolated")
    require(json.loads(Path(REQUEST).read_text()) == {"schema":"mainline-evaluator-inspection-v1", "expected_parent":parents[0],
      "application_source":SOURCE, "artifact_ids":{k:v[0] for k,v in ARTIFACTS.items()}}, "Inspection request differs")
    require(git("merge-base",BASE,args.workflow_sha)==BASE and set(git("diff","--name-only",BASE,args.workflow_sha).splitlines()) == {REQUEST,WORKFLOW,HELPER}, "Inspection changes unrelated source")
    custody={}
    stamp=lambda s: datetime.fromisoformat(s.replace("Z","+00:00"))
    for role,spec in ARTIFACTS.items():
        artifact=api("actions/artifacts/"+str(spec[0]));job=api("actions/jobs/"+str(spec[4]))
        require(artifact.get("id")==spec[0] and artifact.get("name")==spec[1] and artifact.get("size_in_bytes")==spec[2]
          and artifact.get("digest")=="sha256:"+spec[3] and artifact.get("expired") is False
          and artifact.get("workflow_run",{}).get("id")==RUN and artifact["workflow_run"].get("head_sha")==SOURCE,"Artifact producer differs")
        require(job.get("id")==spec[4] and job.get("run_id")==RUN and job.get("run_attempt")==1 and job.get("head_sha")==SOURCE
          and job.get("name")==spec[5] and job.get("status")=="completed" and job.get("conclusion")=="success","Execution did not pass")
        require(stamp(job["started_at"])<=stamp(artifact["created_at"])<=stamp(job["completed_at"]),"Artifact outside producer")
        custody[role]={"artifact":artifact,"job":job}
    outer=checked_archive(args.directory/"owner.zip",ARTIFACTS["owner"])
    names=outer.namelist()
    inner_names=[name for name in names if name.endswith(".zip")]
    require(len(inner_names)==1 and set(names)=={inner_names[0],inner_names[0]+".sha256"},"Unexpected owner artifact inventory")
    inner_path=args.directory/Path(inner_names[0]).name
    with outer.open(inner_names[0]) as source, inner_path.open("wb") as target:
        while data:=source.read(1024*1024):
            target.write(data)
    inner_hash=sha(inner_path)
    require(outer.read(inner_names[0]+".sha256").decode("utf-8-sig").strip()==inner_hash+"  "+inner_path.name,"Inner owner ZIP checksum differs")
    inventory={}
    with zipfile.ZipFile(inner_path) as inner:
        members={entry.filename.replace("\\","/"):entry for entry in inner.infolist() if not entry.is_dir()}
        require(len(members)==len([e for e in inner.infolist() if not e.is_dir()]),"Inner ZIP aliases")
        for name in members:
            path=PurePosixPath(name)
            require(not path.is_absolute() and ".." not in path.parts,"Inner ZIP path differs")
        manifest_bytes=inner.read(members["candidate-manifest.json"])
        manifest=json.loads(manifest_bytes)
        require(manifest.get("mission")=="MAINLINE-CONVERGENCE-002" and manifest.get("source_commit")==SOURCE
          and manifest.get("owner_acceptance")=="HOLD" and manifest.get("native_sha256")==NATIVE
          and manifest.get("launcher")=="Open Workbench.cmd","Delivered evaluator identity differs")
        for name,entry in members.items():
            if name=="candidate-manifest.json": continue
            with inner.open(entry) as handle:
                inventory[name]=hashlib.file_digest(handle,"sha256").hexdigest()
        require(inventory==manifest["files_sha256"],"Complete ZIP payload differs from sealed manifest")
    manifest_hash=hashlib.sha256(manifest_bytes).hexdigest()
    phases={}
    expected={"headless":["import","test_wave_flow","test_workbench_canvas","test_workbench_wave","launcher"],
      "graphical":["import","test_workbench_canvas_graphical","launcher_graphical"]}
    for phase in ("headless","graphical"):
        with checked_archive(args.directory/(phase+".zip"),ARTIFACTS[phase]) as evidence:
            identity=json.loads(evidence.read("archive-identity.json").decode("utf-8-sig"))
            require(identity["archive"]==inner_path.name and identity["sha256"]==inner_hash and identity["source"]==SOURCE
              and identity["phase"]==phase and identity["owner_acceptance"]=="HOLD","Execution used a different owner ZIP")
            report=json.loads(evidence.read("qualification.json"))
            require(report.get("schema")=="mainline-convergence-windows-package-execution-v1" and report.get("source_commit")==SOURCE
              and report.get("native_sha256")==NATIVE and report.get("manifest_sha256")==manifest_hash
              and report.get("status")=="passed" and report.get("payload_unchanged") is True
              and report.get("execution_phase")==phase and report.get("required_case_names")==expected[phase]
              and [case["name"] for case in report["cases"]]==expected[phase]
              and all(case["status"]=="passed" and case.get("skip_messages")==[] for case in report["cases"]),"Package execution was incomplete")
            require(" " in report["package_path"] and report["launcher_working_directory"]!=report["package_path"],"Independent extraction/cwd contract differs")
            for name,digest in report["log_sha256"].items():
                require(hashlib.sha256(evidence.read(name)).hexdigest()==digest,"Execution log differs")
            if phase=="graphical":
                capture=evidence.read("workbench-canvas.png")
                require(capture.startswith(b"\x89PNG\r\n\x1a\n") and len(capture)>1024
                  and hashlib.sha256(capture).hexdigest()==report["drawn_frame_sha256"],"Actual drawn frame capture differs")
            phases[phase]=report
    result={"schema":"mainline-independent-evaluator-inspection-v1","application_source":SOURCE,
      "inspection_workflow_source":args.workflow_sha,"archive":inner_path.name,"sha256":inner_hash,"bytes":inner_path.stat().st_size,
      "outer_artifact":ARTIFACTS["owner"][0],"outer_sha256":ARTIFACTS["owner"][3],"manifest_sha256":manifest_hash,
      "sealed_file_count":len(inventory),"complete_inventory_verified":True,"files_sha256":inventory,
      "native_sha256":NATIVE,"custody":custody,"execution":phases,"owner_acceptance":"HOLD",
      "scope":"Independent actual archive/complete inventory/receipt readback; original hosted Windows execution retained, no new Windows or physical execution claimed."}
    write(args.output,result)
    print("EVALUATOR_ARCHIVE_IDENTITY "+json.dumps({k:v for k,v in result.items() if k not in ("files_sha256","custody","execution")},sort_keys=True))
    for phase,report in phases.items():
        print("EVALUATOR_ORIGINAL_EXECUTION "+json.dumps({"phase":phase,"status":report["status"],"cases":report["required_case_names"],
          "package_path":report["package_path"],"working_directory":report["launcher_working_directory"],"payload_unchanged":True},sort_keys=True))
if __name__=="__main__":
    main()
