#!/usr/bin/env python3
"""Independently read actual final hosted Windows execution receipts."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import zipfile
SOURCE="1d92833f4429a88b2e798f54a9c3758193657da2"
NATIVE="ad3def739d3c50f00eae0525cbab6b060d03db68faaad344582471db7b300c13"
MANIFEST="814fb191cc435eb660b8c11428cf1517d2f177ebc27e8628de0346775a2c9aa4"
INNER="f1ef771930ae1cbc3a2960b6de7102781cf14d244860edbd1d225cd9ca841cbd"
ARCHIVE="CyberSand-Mainline-Convergence-Windows-1d92833f4429.zip"
RUN=47020087514
SPECS={
 "headless":{"artifact":15680175495,"job":143964608738,"bytes":18387,
  "sha256":"ea3d2f72d2bcbf239aacc9f9722c59b34785341e03708a0b0bdd5ee5ebe56e54",
  "cases":["import","test_wave_flow","test_workbench_canvas","test_workbench_wave","launcher"]},
 "graphical":{"artifact":15680622041,"job":143964608760,"bytes":80707,
  "sha256":"71f859afd248f96c4a9688326d4ce8b41c4dc824fa16d7338efa16c8c4f76a7d",
  "cases":["import","test_workbench_canvas_graphical","launcher_graphical"]},
}
def require(value,message):
    if not value: raise ValueError(message)
def sha(data): return hashlib.sha256(data).hexdigest()
def verify(path,phase):
    spec=SPECS[phase];raw=path.read_bytes()
    require(len(raw)==spec["bytes"] and sha(raw)==spec["sha256"],"Actual execution ZIP differs")
    with zipfile.ZipFile(path) as archive:
        names=set();members={}
        for info in archive.infolist():
            name=info.filename;parts=PurePosixPath(name)
            require(not parts.is_absolute() and ".." not in parts.parts and ":" not in name and "\\" not in name
                    and name.casefold() not in names and ((info.external_attr>>16)&0o170000)!=0o120000,
                    "Unsafe or aliased execution archive")
            names.add(name.casefold())
            if not info.is_dir():
                data=archive.read(info);members[name]={"bytes":len(data),"sha256":sha(data)}
        identity=json.loads(archive.read("archive-identity.json").decode("utf-8-sig"))
        require(identity["archive"]==ARCHIVE and identity["sha256"]==INNER and identity["source"]==SOURCE
                and identity["phase"]==phase and identity["owner_acceptance"]=="HOLD","Different delivered archive")
        report=json.loads(archive.read("qualification.json"))
        require(report.get("schema")=="mainline-convergence-windows-package-execution-v1"
                and report.get("source_commit")==SOURCE and report.get("native_sha256")==NATIVE
                and report.get("manifest_sha256")==MANIFEST and report.get("status")=="passed"
                and report.get("payload_unchanged") is True and report.get("graphical_required") is True
                and report.get("owner_acceptance")=="HOLD" and report.get("execution_phase")==phase,
                "Hosted execution identity or completion differs")
        require(report.get("required_case_names")==spec["cases"]
                and [row["name"] for row in report["cases"]]==spec["cases"],"Incomplete execution inventory")
        require(" " in report["package_path"] and report["launcher_working_directory"]!=report["package_path"],
                "Extracted path/cwd contract differs")
        logs={}
        for row in report["cases"]:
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
                require("SHARED_WORKBENCH_LAUNCH_READY" in text
                        and row.get("working_directory")==report["launcher_working_directory"]
                        and any("Open Workbench.cmd" in part for part in row["command"]),"Shipped launcher/cwd witness missing")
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
    parser.add_argument("--headless",type=Path,required=True)
    parser.add_argument("--graphical",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    results={phase:verify(getattr(args,phase),phase) for phase in SPECS}
    result={"schema":"mainline-final-evaluator-execution-readback-v1","status":"passed","source":SOURCE,
            "native_sha256":NATIVE,"manifest_sha256":MANIFEST,"delivered_archive_sha256":INNER,
            "physical_owner_acceptance":False,"windows_execution_run":RUN,"phases":results,
            "scope":"Actual hosted Windows execution receipts independently read; this reader does not execute Windows."}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    require(not args.output.exists(),"Refusing to replace earlier evidence")
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8")
    for phase,value in results.items():
        report=value["report"]
        print("FINAL_EVALUATOR_EXECUTION_READBACK "+json.dumps({"phase":phase,"artifact":value["artifact_id"],
            "cases":report["required_case_names"],"natural_completion":True,"payload_unchanged":True,
            "source":SOURCE,"native_sha256":NATIVE,"manifest_sha256":MANIFEST,
            "package_path":report["package_path"],"working_directory":report["launcher_working_directory"],
            "case_seconds":{row["name"]:row["seconds"] for row in report["cases"]},
            "drawn_frame_sha256":report.get("drawn_frame_sha256")},sort_keys=True))
    print("FINAL_EVALUATOR_RECEIPT_SHA256 "+sha(args.output.read_bytes()))
if __name__=="__main__": main()
