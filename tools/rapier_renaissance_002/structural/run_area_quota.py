#!/usr/bin/env python3
"""Execute the current M4 storage-area admission counterexample with exact source."""
import argparse
import datetime as dt
import gzip
import json
import os
from pathlib import Path
import platform
import subprocess
import tempfile

from run_physics import atomic_json,atomic_bytes,capsule,sha


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--cycles",type=int,default=3)
    parser.add_argument("--compiler",default="g++")
    parser.add_argument("--sanitize",action="store_true")
    args=parser.parse_args()
    if args.output.exists():parser.error("output exists")
    if not 2<=args.cycles<=8:parser.error("cycles must be2..8")
    local=Path(__file__).resolve().parent;frozen=local/"frozen"
    manifest=json.loads((frozen/"manifest.json").read_text())
    for entry in manifest["files"]:
        if sha(frozen/entry["path"])!=entry["sha256"]:parser.error("frozen source mismatch")
    args.output.parent.mkdir(parents=True,exist_ok=True)
    sources=capsule(local,{},args.output.parent)
    flags=["-std=c++20","-O2","-Wall","-Wextra"]
    if args.sanitize:flags=["-std=c++20","-O1","-g","-fsanitize=address,undefined","-fno-omit-frame-pointer"]
    env=dict(os.environ)
    if args.sanitize:env["ASAN_OPTIONS"]="detect_leaks=0"
    output={"schema":"cybersand.rr002.structural.area-quota.v1","started_utc":dt.datetime.now(dt.timezone.utc).isoformat(),
        "complete":False,"ok":False,"source_manifest":manifest,"source_capsule":sources,
        "evidence_class":"executed_frozen_registry_with_synthetic_physics_receipts",
        "toolchain":{"compiler":subprocess.check_output([args.compiler,"--version"],text=True),"flags":flags,
                    "sanitizer_environment":{"ASAN_OPTIONS":env.get("ASAN_OPTIONS")}},
        "host":{"platform":platform.platform(),"cpu_count":os.cpu_count(),
                "affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None},
        "method":{"cycles":args.cycles,"warmup_cycles":1,"local_area_limit":65536,"per_body_area_limit":16384,
                  "body_limit":16,"shape_limit":512,"parents":4,"parent_bounds":[128,128],
                  "structural_cells_per_parent":256,"islands_per_parent":64,
                  "authority":"actual Registry; no World material debit or Rapier lifecycle instantiated",
                  "retirement":"explicit authored deletion of256 material cells before releasing a parent allocation",
                  "sanitizer_scope":"address/undefined; leak detection disabled" if args.sanitize else "not a sanitizer run"}}
    atomic_json(args.output,output)
    with tempfile.TemporaryDirectory(prefix="rr002-area-quota-") as name:
        binary=Path(name)/"area_quota"
        command=[args.compiler,*flags,"-I",str(frozen/"native/include"),"-I",str(local),
                 str(frozen/"native/src/object_shard.cpp"),str(local/"native_area_quota_probe.cpp"),"-o",str(binary)]
        build=subprocess.run(command,capture_output=True,text=True,timeout=120)
        output["build"]={"command":command,"returncode":build.returncode,"stdout":build.stdout,"stderr":build.stderr}
        if build.returncode==0:
            output["binary_sha256"]=sha(binary)
            run=subprocess.run([str(binary),str(args.cycles)],capture_output=True,text=True,timeout=120,env=env)
            rows=[json.loads(line) for line in run.stdout.splitlines() if line.startswith("{")]
            archive=args.output.with_suffix(".trace.json.gz")
            atomic_bytes(archive,gzip.compress(json.dumps({"rows":rows,"stdout":run.stdout,"stderr":run.stderr,
                "returncode":run.returncode},separators=(",",":")).encode(),mtime=0))
            output["result"]={"returncode":run.returncode,"stderr":run.stderr,"rows":rows,
                "trace_file":archive.name,"trace_sha256":sha(archive)}
            output["ok"]=run.returncode==0 and len([r for r in rows if r["event"]=="cycle_summary"])==args.cycles and all(r["ok"] for r in rows)
    output["complete"]=True;output["finished_utc"]=dt.datetime.now(dt.timezone.utc).isoformat();atomic_json(args.output,output)
    print(json.dumps({"output":str(args.output),"ok":output["ok"]}))
    return 0 if output["ok"] else 1


if __name__=="__main__":raise SystemExit(main())
