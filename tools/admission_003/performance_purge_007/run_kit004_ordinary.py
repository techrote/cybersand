#!/usr/bin/env python3
"""Ordinary READY/natural-exit controls for new kit004 donor/ABC arms only."""
from __future__ import annotations
import argparse,hashlib,json,os,re,shutil,subprocess,time,traceback,zipfile
from pathlib import Path
from assemble_comparison_004 import download,safe_names,require
from verify_comparison_004 import verify
from hosted_windows import validate_ready
import package_portable as pack

CASES=[("donor-006a","literal",True),("donor-006c","literal",True),
       ("donor-006b","normal",True),("optional-abc","normal",True),
       ("donor-006b","owner-plus-one",False),("optional-abc","owner-plus-one",False)]
def owned(command,cwd,log,limit):
    began=time.monotonic();expired=False
    env={k:v for k,v in os.environ.items() if k.lower() not in ("psmodulepath","github_token","gh_token")}
    with log.open("xb") as stream:
        process=subprocess.Popen(command,cwd=cwd,stdin=subprocess.DEVNULL,stdout=stream,stderr=subprocess.STDOUT,
                                 env=env,creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
        try:process.wait(timeout=limit)
        except subprocess.TimeoutExpired:
            expired=True
            subprocess.run(["taskkill","/PID",str(process.pid),"/T","/F"],stdout=stream,stderr=stream,timeout=20)
            process.wait(timeout=20)
    return {"command":command,"returncode":process.returncode,"timed_out":expired,
        "natural_zero_exit":not expired and process.returncode==0,"seconds":time.monotonic()-began,
        "log_sha256":pack.sha(log),"scope":"Ordinary launch/import/READY/retirement; not sustained gameplay"}
def main():
    p=argparse.ArgumentParser();p.add_argument("--request",type=Path,required=True);p.add_argument("--output",type=Path,required=True)
    a=p.parse_args();request=json.loads(a.request.read_text());out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    report={"schema":"cybersand007.kit004.new-arms-ordinary.v1","status":"running","cases":[],
        "not_run":[],"errors":[],"physical_acceptance":False,"original_gate_acceptance":False,"merge_authorized":False,
        "repeated_core_arms":[],"scope":"Only new A/C/006B/ABC source arms; original readiness and natural zero exit"}
    receipt=out/"ORDINARY-CONTROLS.json"
    def save():pack.write_json(receipt,report)
    save();began=time.monotonic()
    try:
        require(os.name=="nt","Actual Windows required")
        require(request["schema"]=="cybersand007.kit004.ordinary-request.v1"
                and request["cases"]==[{"arm":arm,"profile":profile,"required":required} for arm,profile,required in CASES],
                "Unreviewed ordinary execution scope")
        archive=out/"artifact.zip";download(request["artifact"],archive,request["artifact_sha256"])
        product=out/"product";product.mkdir()
        with zipfile.ZipFile(archive) as z:safe_names(z.namelist());require(z.testzip() is None,"Artifact CRC failure");z.extractall(product)
        identity=json.loads((product/"KIT004.json").read_text());kit=product/identity["file"]
        require(pack.sha(kit)==request["kit_sha256"]==identity["sha256"],"Sealed kit changed")
        kit_request=json.loads((Path(__file__).resolve().parents[3]/".github/performance-purge-007-kit004-request.json").read_text())
        report["input_readback"]=verify(kit,kit_request,identity["profiles"])
        extracted=out/"ordinary kit with spaces";extracted.mkdir()
        with zipfile.ZipFile(kit) as z:z.extractall(extracted)
        index=json.loads((extracted/"COMPARISON.json").read_text());report["kit_sha256"]=request["kit_sha256"]
        report["validator_source"]="cb372da107f94e37d151ad29543889fec035fc38"
        report["validator_file_sha256"]=pack.sha(Path(__file__).with_name("hosted_windows.py"))
        for arm,profile,required in CASES:
            remaining=1200-(time.monotonic()-began)
            limit=300 if required else 120
            if remaining<limit+60:
                report["not_run"].append({"arm":arm,"profile":profile,"required":required,"reason":"bounded aggregate allowance","remaining_seconds":remaining})
                save();continue
            source=next(row for row in index["arms"] if row["name"]==arm)
            root=extracted/source["path"];folder=out/(arm+"-"+profile);folder.mkdir()
            row={"arm":arm,"profile":profile,"source":source["source"],"required":required,"status":"failed"}
            report["cases"].append(row);save()
            manifest=json.loads((root/"PACKAGE.json").read_text())
            row["runtime"]=manifest["runtime"];row["requested_environment"]=next(x for x in identity["profiles"][arm]["profiles"] if x["name"]==profile)["environment"]
            ready_path=root/"logs/ordinary-play-ready.json"
            if ready_path.exists():ready_path.unlink()
            try:
                bat=root/"000PLAY.bat"
                command='"'+os.environ["COMSPEC"]+'" /d /s /c ""'+str(bat)+'" -Smoke -Workers 1 -Profile '+profile+'"'
                row["process"]=owned(command,root,folder/"ordinary-play.log",limit)
                require(row["process"]["natural_zero_exit"],"Ordinary process did not retire naturally at zero")
                ready=json.loads(ready_path.read_text(encoding="utf-8-sig"));validate_ready(ready,source["source"])
                raw=(folder/"ordinary-play.log").read_text(encoding="utf-8",errors="replace")
                markers=[json.loads(line.split(" ",1)[1]) for line in raw.splitlines() if line.startswith("WORKBENCH_LAUNCH_READY ")]
                require(markers and markers[-1]==ready,"Original raw READY does not match its retained receipt")
                require(re.search(r"(?m)^(?:ERROR:|SCRIPT ERROR:|Parse Error:)",raw) is None,"Engine error in ordinary log")
                row["ready"]=ready;row["actual_ready_rows"]=len(markers)
                row["effective_owner_policy"]="Not independently measured by ordinary READY; requested profile and exact source/native identities retained"
                row["status"]="passed"
            except Exception as error:row["error"]=type(error).__name__+": "+str(error)
            finally:
                if ready_path.exists():shutil.copyfile(ready_path,folder/"original-ready.json")
                first_import=root/"logs/first-import.log"
                if first_import.exists() and not (folder/"first-import.log").exists():shutil.copyfile(first_import,folder/"first-import.log")
                changed=[name for name,digest in manifest["files_sha256"].items()
                         if pack.sha(extracted/"engine"/name if name in index["shared_files_sha256"] else root/name)!=digest]
                row["post_run_immutable_files"]={"checked":len(manifest["files_sha256"]),"changed":changed}
                if changed:row["status"]="failed";row["error"]="Immutable product inputs changed"
                pack.write_json(folder/"case.json",row);save();print("KIT004_ORDINARY_CASE",json.dumps(row),flush=True)
        required_rows=[r for r in report["cases"] if r["required"]]
        report["status"]="passed" if len(required_rows)==4 and all(r["status"]=="passed" for r in report["cases"]) and not any(r["required"] for r in report["not_run"]) else "failed"
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error));traceback.print_exc()
    report["seconds"]=time.monotonic()-began;save()
    print("KIT004_ORDINARY_RESULT",json.dumps({k:report[k] for k in ("status","not_run","errors","seconds")}),flush=True)
    return int(report["status"]!="passed")
if __name__=="__main__":raise SystemExit(main())
