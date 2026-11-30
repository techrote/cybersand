#!/usr/bin/env python3
"""Compare actual frozen Registry Cargo moments with the physics fixture oracle."""
import argparse
import datetime as dt
import json
from pathlib import Path
import platform
import subprocess
import tempfile
from run_physics import atomic_json,capsule,sha
from fixture_geometry import fixture,cargo_cells,oracle


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--output",required=True,type=Path);p.add_argument("--compiler",default="g++")
    p.add_argument("--family",choices=["cargo_shift","cargo_frame"],default="cargo_shift")
    args=p.parse_args()
    if args.output.exists():p.error("output exists")
    local=Path(__file__).resolve().parent;frozen=local/"frozen"
    manifest=json.loads((frozen/"manifest.json").read_text())
    for entry in manifest["files"]:assert sha(frozen/entry["path"])==entry["sha256"]
    args.output.parent.mkdir(parents=True,exist_ok=True)
    count=4 if args.family=="cargo_frame" else 512
    before,after,dimensions=fixture(count,args.family);a,b=cargo_cells(args.family)
    expected={"before":oracle(before,*dimensions,extra_mass_cells=a),"after":oracle(after,*dimensions,extra_mass_cells=b)}
    output={"schema":"cybersand.rr002.structural.native-cargo.v1","started_utc":dt.datetime.now(dt.timezone.utc).isoformat(),
        "ok":False,"complete":False,"source_manifest":manifest,"source_capsule":capsule(local,{},args.output.parent),
        "host":platform.platform(),"compiler":subprocess.check_output([args.compiler,"--version"],text=True),
        "family":args.family,"expected":expected,"scope":"Native publication/moment compatibility only; no live coordinator, World or Rapier."}
    atomic_json(args.output,output)
    with tempfile.TemporaryDirectory(prefix="rr002-cargo-") as name:
        binary=Path(name)/"cargo"
        command=[args.compiler,"-std=c++20","-O2","-Wall","-Wextra","-I",str(frozen/"native/include"),"-I",str(local),
            str(frozen/"native/src/object_shard.cpp"),str(local/"native_mass_only_probe.cpp"),"-o",str(binary)]
        built=subprocess.run(command,capture_output=True,text=True,timeout=120)
        output["build"]={"command":command,"returncode":built.returncode,"stdout":built.stdout,"stderr":built.stderr}
        if built.returncode==0:
            output["binary_sha256"]=sha(binary)
            run=subprocess.run([str(binary)]+(["--frame"] if args.family=="cargo_frame" else []),capture_output=True,text=True,timeout=30)
            output["run"]={"returncode":run.returncode,"stdout":run.stdout,"stderr":run.stderr}
            if run.returncode==0:
                result=json.loads(run.stdout);output["result"]=result
                for name in ["before","after"]:
                    got,want=result[name],expected[name]
                    assert got["mass"]==want["mass"] and got["rectangles"]==before
                    assert max(abs(x-y) for x,y in zip(got["com"],want["com"]))<1e-10
                    assert abs(got["inertia"]-want["inertia"])<1e-7
                output["ok"]=bool(result["ok"])
    output["finished_utc"]=dt.datetime.now(dt.timezone.utc).isoformat();output["complete"]=True;atomic_json(args.output,output)
    print(json.dumps({"output":str(args.output),"ok":output["ok"]}));return 0 if output["ok"] else 1


if __name__=="__main__":raise SystemExit(main())
