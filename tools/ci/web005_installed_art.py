#!/usr/bin/env python3
"""Actual installed source-built Art owner witness, separate from retained package admission."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--package",required=True,type=Path)
    p.add_argument("--scratch",required=True,type=Path)
    p.add_argument("--evidence",required=True,type=Path)
    a=p.parse_args()
    if os.name!="nt":
        raise ValueError("Windows graphical candidate witness requires Windows")
    package=a.package.resolve()
    scratch=a.scratch.resolve()
    evidence=a.evidence.resolve()
    if scratch.exists() or any((x/".git").exists() for x in (scratch,*scratch.parents)):
        raise ValueError("Require a fresh non-Git installation")
    evidence.mkdir(parents=True,exist_ok=False)
    manifest=json.loads((package/"candidate-manifest.json").read_text(encoding="utf-8"))
    if manifest["source_commit"]!=subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip():
        raise ValueError("Candidate source does not match the execution checkout")
    if manifest["source_tree"]!=subprocess.check_output(["git","rev-parse","HEAD^{tree}"],text=True).strip():
        raise ValueError("Candidate tree does not match the execution checkout")
    def verify(root):
        for relative,expected in manifest["files_sha256"].items():
            path=root/relative
            if not path.resolve().is_relative_to(root) or not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest()!=expected:
                raise ValueError("Package payload differs: "+relative)
    verify(package)
    shutil.copytree(package,scratch)
    verify(scratch)
    env=dict(os.environ,APPDATA=str(scratch/"profile"),LOCALAPPDATA=str(scratch/"profile-local"),
             CYBERSAND_SOURCE_REVISION=manifest["source_commit"],WB_ART_EVALUATOR_SMOKE_SECONDS="5",
             WB_ART_EVALUATOR_SOFTWARE="1",WB_ART_DIAGNOSTIC_PATH=str(evidence/"art-responsiveness.json"))
    exe=scratch/"Godot_v4.7-stable_win64_console.exe"
    project=scratch/"godot"
    result={"schema":"web005-installed-art-v1","source_commit":manifest["source_commit"],"source_tree":manifest["source_tree"],
            "native_sha256":manifest["native_sha256"],"status":"failed","cases":[]}
    def run(label,command):
        log=evidence/(label+".log")
        with log.open("w",encoding="utf-8") as stream:
            child=subprocess.Popen(command,cwd=scratch,env=env,stdout=stream,stderr=subprocess.STDOUT)
            try:
                code=child.wait(timeout=240)
            except subprocess.TimeoutExpired:
                subprocess.run(["taskkill","/PID",str(child.pid),"/T","/F"],stdout=stream,stderr=subprocess.STDOUT,timeout=30,check=False)
                child.wait(timeout=30)
                result["cases"].append({"label":label,"timed_out":True})
                raise RuntimeError(label+" timed out")
        text=log.read_text(encoding="utf-8",errors="replace")
        result["cases"].append({"label":label,"exit_code":code,"log_sha256":hashlib.sha256(log.read_bytes()).hexdigest()})
        if code or any(s in text for s in ("SCRIPT ERROR:","Parse Error:","Failed to load script")):
            raise RuntimeError(label+" failed")
    try:
        run("import",[str(exe),"--headless","--path",str(project),"--editor","--import"])
        run("displayed-art",[str(exe),"--path",str(project),"--resolution","1280x720","--rendering-driver","opengl3_angle","--script","res://tests/run_art_owner_evaluator.gd"])
        timing=json.loads((evidence/"art-responsiveness.json").read_text(encoding="utf-8"))
        if timing.get("source_commit")!=manifest["source_commit"] or timing.get("display") in (None,"headless"):
            raise ValueError("Art source/display receipt mismatch")
        if not any(row.get("event")=="workbench_ready" for row in timing["events"]) or not timing.get("teardown_completed"):
            raise ValueError("Installed Art readiness/retirement not observed")
        verify(package)
        result["status"]="passed"
    finally:
        (evidence/"result.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    return 0

if __name__=="__main__":
    raise SystemExit(main())
