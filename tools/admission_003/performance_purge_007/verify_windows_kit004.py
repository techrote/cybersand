#!/usr/bin/env python3
"""Execute original integrity BATs and PS5 profile/collection controls, without Godot."""
from __future__ import annotations
import argparse,hashlib,json,os,shutil,subprocess,time,traceback,zipfile
from pathlib import Path
from assemble_comparison_004 import download,safe_names,require
from verify_comparison_004 import verify
import package_portable as pack

def run(command,cwd,log,timeout=180):
    began=time.monotonic()
    env={k:v for k,v in os.environ.items() if k.lower() not in ("psmodulepath","github_token","gh_token")}
    with log.open("xb") as stream:
        result=subprocess.run(command,cwd=cwd,stdin=subprocess.DEVNULL,stdout=stream,stderr=subprocess.STDOUT,
                              env=env,timeout=timeout,shell=False)
    row={"command":command,"returncode":result.returncode,"seconds":time.monotonic()-began,
         "log_sha256":pack.sha(log),"application_execution":False}
    require(result.returncode==0,"Integrity/helper control failed; preserve "+str(log))
    return row
def main():
    p=argparse.ArgumentParser();p.add_argument("--output",type=Path,required=True)
    p.add_argument("--artifact",type=int,required=True);p.add_argument("--artifact-sha",required=True);p.add_argument("--kit-sha",required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    receipt={"schema":"cybersand007.kit004.windows-helper-controls.v1","status":"running","controls":[],
             "application_execution":False,"physical_acceptance":False,"merge_authorized":False,"errors":[]}
    target=out/"WINDOWS-CONTROLS.json"
    def save():pack.write_json(target,receipt)
    save()
    try:
        require(os.name=="nt","Windows is required")
        carrier=out/"artifact.zip";download(a.artifact,carrier,a.artifact_sha.removeprefix("sha256:"))
        products=out/"products";products.mkdir()
        with zipfile.ZipFile(carrier) as z:
            safe_names(z.namelist());require(z.testzip() is None,"Product artifact CRC failed");z.extractall(products)
        product=json.loads((products/"KIT004.json").read_text())
        kit=products/product["file"];require(pack.sha(kit)==a.kit_sha==product["sha256"],"Kit identity differs")
        request=json.loads((Path(__file__).resolve().parents[3]/".github/performance-purge-007-kit004-request.json").read_text())
        receipt["independent_readback"]=verify(kit,request,product["profiles"])
        extracted=out/"kit with spaces";extracted.mkdir()
        with zipfile.ZipFile(kit) as z:z.extractall(extracted)
        index=json.loads((extracted/"COMPARISON.json").read_text())
        for arm in index["arms"]:
            bat=extracted/arm["path"]/"003VERIFY.bat"
            command='"'+os.environ["COMSPEC"]+'" /d /s /c ""'+str(bat)+'""'
            receipt["controls"].append({"arm":arm["name"],"actual_bat":"003VERIFY.bat",
                "process":run(command,extracted,out/(arm["name"]+"-verify.log"))})
            save()
        powershell=os.path.join(os.environ["SystemRoot"],"System32/WindowsPowerShell/v1.0/powershell.exe")
        receipt["profile_control"]=run([powershell,"-NoLogo","-NoProfile","-ExecutionPolicy","Bypass","-File",
            str(Path(__file__).with_name("verify_kit_launchers_004.ps1")),"-Kit",str(extracted),"-Output",str(out/"PS5-PROFILES.json")],
            extracted,out/"profiles.log")
        profile=json.loads((out/"PS5-PROFILES.json").read_text(encoding="utf-8-sig"))
        require(profile["status"]=="PASS" and len(profile["profiles"])==25,"Complete seven-arm profile population differs")
        # A known log-only control verifies collection without inventing a gameplay population.
        log=extracted/"arms/selected-007/logs/kit004-collection-control.log";log.parent.mkdir(exist_ok=True)
        log.write_text("Kit004 collection control; no Godot application was executed.\n",encoding="utf-8")
        receipt["collection_process"]=run([powershell,"-NoLogo","-NoProfile","-ExecutionPolicy","Bypass","-File",
            str(extracted/"Collect-Results.ps1")],extracted,out/"collection.log")
        collected=list((extracted/"exports").glob("*.zip"));require(len(collected)==1,"Expected one collected-results archive")
        with zipfile.ZipFile(collected[0]) as z:
            safe_names(z.namelist());require(z.testzip() is None,"Collected ZIP CRC failure")
            record=json.loads(z.read("COLLECTED-RESULTS.json").decode("utf-8-sig"))
            require(len(record["sources"])==7 and record["gameplay_populations"]==0
                    and record["uploaded"] is False,"Collection scope changed")
            for name,expected in record["files_sha256"].items():
                require(hashlib.sha256(z.read(name)).hexdigest()==expected,"Collected original changed: "+name)
            require("arms/selected-007/logs/kit004-collection-control.log" in record["files_sha256"],"Known original log missing")
            require(not any(name.lower().endswith((".dll",".exe")) or "/user-data/" in name for name in z.namelist()),"Collector copied binary or authored user data")
        receipt["collection"]={"status":"PASS","sha256":pack.sha(collected[0]),"files":len(record["files_sha256"]),
            "gameplay_populations":0,"scope":"Functional collection of exact identities and one known log only"}
        receipt["status"]="passed"
    except Exception as error:
        receipt["status"]="failed";receipt["errors"].append(type(error).__name__+": "+str(error));traceback.print_exc()
    save();print("KIT004_WINDOWS",json.dumps(receipt),flush=True)
    return int(receipt["status"]!="passed")
if __name__=="__main__":raise SystemExit(main())
