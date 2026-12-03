#!/usr/bin/env python3
"""Read hosted evaluator receipts against an independently authenticated expected-spec JSON."""
import argparse
from datetime import datetime
import math
import stat
import hashlib
import json
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import zipfile

CASES={
    "headless":["import","test_wave_flow","test_workbench_canvas","test_workbench_wave","launcher"],
    "graphical":["import","test_workbench_canvas_graphical","launcher_graphical"],
}
JOB_NAMES={
    "headless":"execute cumulative evaluator headless",
    "graphical":"execute cumulative evaluator graphical",
}
MAX_ARCHIVE_BYTES=64*1024*1024
MAX_EXPANDED_BYTES=128*1024*1024
def require(value,message):
    if not value: raise ValueError(message)
def sha(data): return hashlib.sha256(data).hexdigest()

def strict_json(data):
    def pairs(items):
        result={}
        for key,value in items:
            require(key not in result,"Duplicate JSON member")
            result[key]=value
        return result
    def invalid(value):
        raise ValueError("Non-finite JSON constant: "+value)
    return json.loads(data,object_pairs_hook=pairs,parse_constant=invalid)

def check_provider(artifact,job,*,expected_id,expected_job,name,run,source):
    require(type(expected_id) is int and expected_id>0 and type(expected_job) is int and expected_job>0,
            "Invalid immutable producer identifiers")
    require(artifact.get("id")==expected_id and artifact.get("name")==name
            and artifact.get("expired") is False and type(artifact.get("size_in_bytes")) is int
            and 0<artifact["size_in_bytes"]<=256*1024*1024
            and re.fullmatch(r"sha256:[0-9a-f]{64}",artifact.get("digest",""))
            and artifact.get("workflow_run",{}).get("id")==run["id"]
            and artifact["workflow_run"].get("head_sha")==source,"Expected artifact custody differs")
    require(job.get("id")==expected_job and job.get("run_id")==run["id"]
            and job.get("run_attempt")==run["run_attempt"] and job.get("head_sha")==source
            and job.get("status")=="completed" and job.get("conclusion")=="success",
            "Expected successful producer custody differs")
    stamp=lambda value:datetime.fromisoformat(value.replace("Z","+00:00"))
    require(stamp(job["started_at"])<=stamp(artifact["created_at"])<=stamp(job["completed_at"]),
            "Expected artifact is outside producer execution")

def validate_expected(expected):
    require(expected.get("schema")=="mainline-evaluator-execution-expected-v1",
            "Unregistered expected-spec schema")
    require(set(expected)=={"schema","source","source_tree","native_sha256","manifest_sha256",
            "inner_archive","execution_run","executions","package_provider","provenance"},
            "Expected-spec fields differ")
    for key in ("source","source_tree"):
        require(isinstance(expected[key],str) and re.fullmatch(r"[0-9a-f]{40}",expected[key]),
                "Expected Git identity is invalid")
    for key in ("native_sha256","manifest_sha256"):
        require(isinstance(expected[key],str) and re.fullmatch(r"[0-9a-f]{64}",expected[key]),
                "Expected payload identity is invalid")
    inner=expected["inner_archive"]
    require(set(inner)=={"name","sha256","bytes"}
            and inner["name"]=="CyberSand-Mainline-Convergence-Windows-"+expected["source"][:12]+".zip"
            and re.fullmatch(r"[0-9a-f]{64}",inner["sha256"])
            and type(inner["bytes"]) is int and 0<inner["bytes"]<=1024**3,
            "Expected inner archive differs")
    run=expected["execution_run"]
    require(type(run.get("id")) is int and run["id"]>0
            and type(run.get("run_attempt")) is int and run["run_attempt"]>0
            and run.get("head_sha")==expected["source"],"Expected execution run differs")
    require(expected["provenance"].get("expected_values_origin")==
            "authenticated provider metadata and independently verified package",
            "Expected values must originate outside tested execution receipts")
    require(set(expected["executions"])==set(CASES),"Expected phase inventory differs")
    artifact_ids=[];job_ids=[]

    for phase,cases in CASES.items():
        value=expected["executions"][phase]
        require(set(value)=={"artifact","job","bytes","sha256","cases","provider_artifact","provider_job"},
                "Expected execution phase fields differ")
        require(value["cases"]==cases,"Expected execution inventory removes a required case")
        require(type(value["bytes"]) is int and 0<value["bytes"]<=MAX_ARCHIVE_BYTES
                and re.fullmatch(r"[0-9a-f]{64}",value["sha256"]),"Expected execution ZIP pin is invalid")
        artifact=value["provider_artifact"];job=value["provider_job"]
        check_provider(artifact,job,expected_id=value["artifact"],expected_job=value["job"],
            name=f"mainline-owner-execution-{phase}-{run['id']}-{run['run_attempt']}",
            run=run,source=expected["source"])
        require(artifact["size_in_bytes"]==value["bytes"] and artifact["digest"]=="sha256:"+value["sha256"]
                and job["name"]==JOB_NAMES[phase],"Expected ZIP or job name differs from provider")
        artifact_ids.append(value["artifact"]);job_ids.append(value["job"])
    require(len(set(artifact_ids))==len(CASES) and len(set(job_ids))==len(CASES),
            "Expected phases alias the same execution")
    package=expected["package_provider"]
    require(set(package)=={"artifact","job","provider_artifact","provider_job"},
            "Expected package provider fields differ")
    check_provider(package["provider_artifact"],package["provider_job"],
        expected_id=package["artifact"],expected_job=package["job"],
        name=f"mainline-convergence-owner-windows-{expected['source']}-{run['run_attempt']}",
        run=run,source=expected["source"])
    require(package["provider_job"]["name"]=="consolidate complete windows runtime custody"
            and package["artifact"] not in artifact_ids and package["job"] not in job_ids,
            "Expected package producer differs")
    return expected


def verify_launcher_locations(report):
    package=PureWindowsPath(report["package_path"])
    working=PureWindowsPath(report["launcher_working_directory"])
    require(package.is_absolute() and working.is_absolute()
            and ".." not in package.parts and ".." not in working.parts
            and " " in str(package) and package!=working
            and package not in working.parents and working not in package.parents,
            "Extracted package and launcher cwd must be absolute, spaced and unrelated")
    return package,working

def verify_launcher_command(row,report,phase):
    package,working=verify_launcher_locations(report)
    mode="--headless" if phase=="headless" else "--graphical-smoke"
    expected=["cmd.exe","/d","/c","call",str(package/"Open Workbench.cmd"),mode]
    require(row.get("command")==expected
            and row.get("working_directory")==report["launcher_working_directory"],
            "Exact shipped launcher, invocation mode or cwd differs")

def verify(path,phase,expected):
    SOURCE=expected["source"]
    NATIVE=expected["native_sha256"]
    MANIFEST=expected["manifest_sha256"]
    INNER=expected["inner_archive"]["sha256"]
    ARCHIVE=expected["inner_archive"]["name"]
    RUN=expected["execution_run"]["id"]
    spec=expected["executions"][phase];raw=path.read_bytes()
    require(len(raw)==spec["bytes"] and sha(raw)==spec["sha256"],"Actual execution ZIP differs")
    with zipfile.ZipFile(path) as archive:
        names=set();members={};expanded=0
        require(0<len(archive.infolist())<=4096,"Execution member count exceeds bound")
        for info in archive.infolist():
            name=info.filename;parts=PurePosixPath(name)
            expanded+=info.file_size
            require(info.orig_filename==name and expanded<=MAX_EXPANDED_BYTES
                    and info.file_size<=MAX_ARCHIVE_BYTES and not info.flag_bits&1,
                    "Unsafe or oversized execution archive")
            require(not parts.is_absolute() and ".." not in parts.parts and ":" not in name and "\\" not in name
                    and name.casefold() not in names and ((info.external_attr>>16)&0o170000)!=0o120000,
                    "Unsafe or aliased execution archive")
            names.add(name.casefold())
            if not info.is_dir():
                data=archive.read(info);members[name]={"bytes":len(data),"sha256":sha(data)}
        identity=strict_json(archive.read("archive-identity.json").decode("utf-8-sig"))
        require(identity["archive"]==ARCHIVE and identity["sha256"]==INNER and identity["source"]==SOURCE
                and identity["phase"]==phase and identity["owner_acceptance"]=="HOLD","Different delivered archive")
        report=strict_json(archive.read("qualification.json"))
        require(report.get("schema")=="mainline-convergence-windows-package-execution-v1"
                and report.get("source_commit")==SOURCE and report.get("native_sha256")==NATIVE
                and report.get("manifest_sha256")==MANIFEST and report.get("status")=="passed"
                and report.get("payload_unchanged") is True and report.get("graphical_required") is True
                and report.get("owner_acceptance")=="HOLD" and report.get("execution_phase")==phase,
                "Hosted execution identity or completion differs")
        require(report.get("required_case_names")==spec["cases"]
                and [row["name"] for row in report["cases"]]==spec["cases"],"Incomplete execution inventory")
        verify_launcher_locations(report)
        logs={}
        for row in report["cases"]:
            require(type(row.get("seconds")) in (int,float) and math.isfinite(row["seconds"]) and row["seconds"]>=0,
                    "Case duration is absent or invalid")
            require(row.get("status")=="passed" and row.get("natural_completion") is True
                    and row.get("returncode")==0 and row.get("skip_messages")==[]
                    and not any(row.get(key) for key in ("diagnostic_error","launch_error","capture_error","timeout_kind")),
                    "Hosted case did not complete naturally")
            name=row["log"]
            require(name in members and row["log_sha256"]==members[name]["sha256"],"Case log changed")
            text=archive.read(name).decode("utf-8",errors="replace");logs[name]=members[name]["sha256"]
            if row["name"] in ("test_workbench_canvas","test_workbench_canvas_graphical"):
                require(len(re.findall(r"(?m)^WORKBENCH_CANVAS [1-9][0-9]* checks, 0 failures\s*$",text))==1,"Canvas marker differs")
            if row["name"]=="test_wave_flow":
                require(len(re.findall(r"(?m)^WAVE_FLOW: [1-9][0-9]* assertions; 0 failures; completed=",text))==1,"Wave marker differs")
            if row["name"]=="test_workbench_wave":
                values=re.findall(r"(?m)^WORKBENCH_WAVE_RESULT (\{[^\n]+\})",text)
                require(len(values)==1 and json.loads(values[0])["assertions"]>0
                        and json.loads(values[0])["failures"]==0,"Workbench Wave marker differs")
            if row["name"].startswith("launcher"):
                require("SHARED_WORKBENCH_LAUNCH_READY" in text,"Shipped launcher ready witness missing")
                verify_launcher_command(row,report,phase)
        require(report["log_sha256"]==logs,"Complete execution log inventory differs")
        if phase=="graphical":
            frame=archive.read("workbench-canvas.png")
            require(frame.startswith(b"\x89PNG\r\n\x1a\n") and len(frame)>1024
                    and sha(frame)==report["drawn_frame_sha256"],"Actual graphical PNG differs")
    return {"phase":phase,"artifact_id":spec["artifact"],"job_id":spec["job"],"run_id":RUN,
            "archive_sha256":spec["sha256"],"archive_bytes":spec["bytes"],
            "report":report,"archive_identity":identity,"member_inventory":members}
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected",type=Path,required=True,
        help="Immutable expected-spec JSON from authenticated provider/package evidence, never derived from tested receipts")
    parser.add_argument("--headless",type=Path,required=True)
    parser.add_argument("--graphical",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    expected_bytes=args.expected.read_bytes()
    expected=validate_expected(strict_json(expected_bytes))
    results={phase:verify(getattr(args,phase),phase,expected) for phase in CASES}
    require(args.expected.read_bytes()==expected_bytes,"Expected specification changed during readback")
    result={"schema":"mainline-evaluator-execution-readback-v2","status":"passed",
            "source":expected["source"],"source_tree":expected["source_tree"],
            "expected_spec_sha256":sha(expected_bytes),
            "expected_spec":expected,
            "native_sha256":expected["native_sha256"],
            "manifest_sha256":expected["manifest_sha256"],
            "delivered_archive_sha256":expected["inner_archive"]["sha256"],
            "physical_owner_acceptance":False,"windows_execution_run":expected["execution_run"]["id"],
            "phases":results,
            "scope":"Actual hosted Windows execution receipts independently read against external immutable pins; this reader does not execute Windows or reacquire provider metadata."}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    require(not args.output.exists(),"Refusing to replace earlier evidence")
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8")
    for phase,value in results.items():
        report=value["report"]
        print("EVALUATOR_EXECUTION_READBACK "+json.dumps({"phase":phase,"artifact":value["artifact_id"],
            "cases":report["required_case_names"],"natural_completion":True,"payload_unchanged":True,
            "source":expected["source"],"native_sha256":expected["native_sha256"],
            "manifest_sha256":expected["manifest_sha256"],
            "expected_spec_sha256":sha(expected_bytes),
            "package_path":report["package_path"],"working_directory":report["launcher_working_directory"],
            "case_seconds":{row["name"]:row["seconds"] for row in report["cases"]},
            "drawn_frame_sha256":report.get("drawn_frame_sha256")},sort_keys=True))
    print("EVALUATOR_RECEIPT_SHA256 "+sha(args.output.read_bytes()))
if __name__=="__main__": main()
