#!/usr/bin/env python3
"""Bounded native material science; no promotion of censored results."""
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "build/material-feasibility-005"
CORE = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery", "render_snapshot", "c_api")
CXX = os.environ.get("CXX", "g++")
FLAGS = ["-std=c++20", "-O2", "-pthread", "-I", "native/include"]
TESTS = ("test_material_renaissance_exotic", "test_material_renaissance_living",
         "material_renaissance002_artistic_tests", "material_renaissance002_living_tests",
         "test_megaflora002_state", "test_material_convergence_prepared",
         "test_material_renaissance_persistence", "test_megaflora_woody",
         "test_megaflora_colonies", "test_megaflora_fungal")
CASES = (("mixed-512",512,512,640,1,30,"active-cut"),
         ("mixed-1024",1024,1024,640,4,40,"none"),
         ("mixed-2048",2048,1024,320,4,45,"none"),
         ("rest-512",512,512,8192,1,90,"rested-cut"),
         ("mixed-4096",4096,1024,128,4,30,"none"))

def git(*args):
    return subprocess.check_output(["git",*args],cwd=ROOT,text=True).strip()

def digest(path):
    with open(path,"rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()

def main():
    OUT.mkdir(parents=True,exist_ok=False)
    build=OUT/"objects";build.mkdir()
    source=git("rev-parse","HEAD")
    if os.environ.get("GITHUB_SHA",source)!=source or git("status","--porcelain","--untracked-files=no"):
        raise SystemExit("source mismatch or dirty tracked files")
    evidence={"schema":"cybersand.material-science-005.v1","source":source,"tree":git("rev-parse","HEAD^{tree}"),
              "disposition":"Draft/HOLD","platform":platform.platform(),"compiler":subprocess.check_output([CXX,"--version"],text=True),
              "flags":FLAGS,"profile":"native default, not Web or optimized-cache build",
              "native_inventory_git":git("ls-tree","-r","HEAD","--","native","tools/material_catalogue"),
              "results":[],"binaries":{},"owner_acceptance":False,"complete_material_admission":False}
    def retain():
        (OUT/"campaign.json").write_text(json.dumps(evidence,indent=2)+"\n")
    def run(name,cmd,timeout,experimental=False):
        log=OUT/(name+".log");start=time.monotonic()
        row={"name":name,"argv":list(map(str,cmd)),"timeout_seconds":timeout,"log":log.name}
        with log.open("wb") as f:
            try:
                rc=subprocess.run(cmd,cwd=ROOT,stdout=f,stderr=subprocess.STDOUT,timeout=timeout).returncode
                row.update(exit_code=rc,status="PASS" if rc==0 else "INCONCLUSIVE" if experimental and rc==2 else "FAIL")
            except subprocess.TimeoutExpired:
                row.update(exit_code=None,status="INCONCLUSIVE",reason="watchdog")
            except OSError as exc:
                f.write(str(exc).encode());row.update(exit_code=None,status="FAIL",reason=str(exc))
        row.update(wall_seconds=time.monotonic()-start,log_sha256=digest(log))
        evidence["results"].append(row);retain();print(json.dumps(row),flush=True)
        return row
    retain()
    # These gates are independent: preserve every failure and run native science anyway.
    for name,args in (
        ("compatibility",["tools/material_catalogue/compatibility.py","--check"]),
        ("compiler",["tools/material_catalogue/compiler.py","--check"]),
        ("negative-controls",["-m","unittest","discover","-s","tools/material_catalogue","-p","test_web_schema5_reconciliation.py"]),
        ("native-parity",["tools/material_catalogue/check_native_parity.py","--output",str(OUT/"native-parity.json")]),
    ):
        run(name,[sys.executable,*args],180)
    objects=[]
    for name in CORE:
        obj=build/(name+".o")
        if run("compile-"+name,[CXX,*FLAGS,"-c","native/src/"+name+".cpp","-o",str(obj)],180)["status"]!="PASS":
            evidence["status"]="FAIL";evidence["results"].append({"name":"native-witnesses","status":"NOT_RUN","reason":"core build unavailable"});retain();return 1
        objects.append(str(obj))
    for name in (*TESTS,"material_feasibility_005"):
        exe=build/name
        src=("native/bench/" if name=="material_feasibility_005" else "native/tests/")+name+".cpp"
        if run("link-"+name,[CXX,*FLAGS,src,*objects,"-o",str(exe)],120)["status"]!="PASS":
            evidence["results"].append({"name":name,"status":"NOT_RUN","reason":"link unavailable"});retain();continue
        evidence["binaries"][name]=digest(exe)
        if name!="material_feasibility_005":
            run(name,[str(exe)],150);continue
        for case,w,h,t,n,sec,protocol in CASES:
            row=run(case,[str(exe),str(OUT/case),str(w),str(h),str(t),str(n),str(sec),protocol],sec+90,True)
            summary=OUT/case/"summary.json"
            if summary.is_file():
                row["summary"]=json.loads(summary.read_text());row["summary_sha256"]=digest(summary);retain()
    evidence["status"]="FAIL" if any(x["status"]=="FAIL" for x in evidence["results"]) else "INCONCLUSIVE" if any(x["status"]!="PASS" for x in evidence["results"]) else "PASS"
    retain()
    return int(evidence["status"]!="PASS")

if __name__=="__main__":
    raise SystemExit(main())
