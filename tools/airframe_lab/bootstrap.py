#!/usr/bin/env python3
"""Prepare a minimal pinned godot-cpp build for the isolated lab extension."""
import argparse, hashlib, json, os, subprocess, sys, urllib.request
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
PIN="101ae38034304346a46ea9ea84ae156d3e860496"
def run(cmd,cwd=None):
    print("+ "+subprocess.list2cmdline([str(v) for v in cmd]),flush=True)
    subprocess.run([str(v) for v in cmd],cwd=cwd,check=True,timeout=1800)
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--output",type=Path,default=ROOT/"build/airframe-lab/toolchain")
    args=ap.parse_args();out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    lock=json.loads((ROOT/"third_party/workbench-godot.lock.json").read_text())["scons"]
    wheel=out/lock["filename"]
    with urllib.request.urlopen(lock["url"],timeout=180) as response:
        wheel.write_bytes(response.read())
    if wheel.stat().st_size!=lock["bytes"] or hashlib.sha256(wheel.read_bytes()).hexdigest()!=lock["sha256"]:
        raise SystemExit("Pinned SCons wheel mismatch")
    run([sys.executable,"-m","pip","install","--no-deps","--force-reinstall",wheel])
    cpp=out/"godot-cpp";cpp.mkdir(exist_ok=True)
    if not (cpp/".git").exists():
        run(["git","init",cpp])
        run(["git","-C",cpp,"remote","add","origin","https://github.com/godotengine/godot-cpp.git"])
    run(["git","-C",cpp,"fetch","--depth","1","origin",PIN])
    run(["git","-C",cpp,"checkout","--detach",PIN])
    run([sys.executable,"-m","SCons","-j2","platform="+("windows" if os.name=="nt" else "linux"),
         "target=template_debug","arch=x86_64","api_version=4.7","debug_symbols=no","use_static_cpp=yes",
         "build_profile="+str(ROOT/"tools/airframe_lab/build_profile.json")],cwd=cpp)
    print(str(cpp))
if __name__=="__main__":main()
