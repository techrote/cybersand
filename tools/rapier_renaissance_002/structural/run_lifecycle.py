#!/usr/bin/env python3
"""Actual frozen Registry transfers with independent rigid-field moment oracles.

The kinematics are a reference implementation of the public coordinator formula,
not an executed coordinator or Rapier step.  Synthetic physics receipts are
explicit.  Material clocks/ownership and geometry execute the unmodified source.
"""
from __future__ import annotations
import argparse
import datetime as dt
import gzip
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import tempfile
import zipfile

from run_physics import sha, atomic_json, atomic_bytes


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output",required=True,type=Path)
    p.add_argument("--compiler",default="g++")
    p.add_argument("--cycles",type=int,default=3)
    p.add_argument("--sanitize",action="store_true")
    args = p.parse_args()
    if args.output.exists():p.error("output exists; choose a new evidence identity")
    if not 2 <= args.cycles <= 8:p.error("cycles must be2..8 including warm-up")
    local = Path(__file__).resolve().parent
    frozen = local / "frozen"
    source_manifest = json.loads((frozen/"manifest.json").read_text())
    for entry in source_manifest["files"]:
        if sha(frozen/entry["path"]) != entry["sha256"]:p.error("frozen source mismatch")
    args.output.parent.mkdir(parents=True,exist_ok=True)
    raw_dir = args.output.parent/(args.output.stem+"-traces");raw_dir.mkdir()
    sources = {str(path.relative_to(local)):path.read_bytes() for path in local.rglob("*") if path.is_file()
               and "__pycache__" not in path.parts and path.suffix in [".py",".cpp",".hpp",".json"]}
    source_hashes = {path:hashlib.sha256(raw).hexdigest() for path,raw in sorted(sources.items())}
    digest = hashlib.sha256(json.dumps(source_hashes,sort_keys=True).encode()).hexdigest()
    capsule = args.output.parent/("lifecycle-apparatus-"+digest[:20]+".zip")
    if not capsule.exists():
        with zipfile.ZipFile(capsule,"w",zipfile.ZIP_DEFLATED) as archive:
            for path,raw in sorted(sources.items()):
                info=zipfile.ZipInfo(path,date_time=(1980,1,1,0,0,0));info.compress_type=zipfile.ZIP_DEFLATED
                archive.writestr(info,raw)
    compiler = subprocess.run([args.compiler,"--version"],check=True,capture_output=True,text=True).stdout
    flags = ["-std=c++20","-O2","-Wall","-Wextra"]
    if args.sanitize:flags=["-std=c++20","-O1","-g","-fsanitize=address,undefined","-fno-omit-frame-pointer"]
    env=dict(os.environ)
    if args.sanitize:env["ASAN_OPTIONS"]="detect_leaks=0"
    payload = {"schema":"cybersand.rr002.structural.lifecycle.v1","started_utc":dt.datetime.now(dt.timezone.utc).isoformat(),
        "complete":False,"ok":False,"source":source_manifest["bridge"],"source_manifest":source_manifest,
        "evidence_class":"executed_frozen_registry_plus_independent_reference_kinematics",
        "source_capsule":{"file":capsule.name,"sha256":sha(capsule),"files":source_hashes},
        "host":{"platform":platform.platform(),"processor":platform.processor(),"cpu_count":os.cpu_count(),
                "affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None},
        "toolchain":{"compiler":compiler,"flags":flags,"sanitizer_environment":{
            key:env[key] for key in ["ASAN_OPTIONS","UBSAN_OPTIONS","LSAN_OPTIONS"] if key in env}},
        "method":{"islands":64,"structural_cells":256,"cargo_cells":4,"product_cells":4,
                  "cycles":args.cycles,"warmup_cycles":1,"initial_pose":{"origin":[100,200],"angle":.37,"velocity":[3,-2],"omega":.75},
                  "receipts":"synthetic storage-phase acknowledgements only; no World/Godot/Rapier",
                  "kinematics":"source-informed reference formulas; compared against per-original-cell momentum/angular momentum/energy",
                  "scope":"16 slots within M4 source limit;64 slots are a prospective storage-only variant",
                  "retirement":"explicit authored deletion before retirement; never represented as conservation of deleted material",
                  "sanitizer_scope":"address/undefined only; leak detection disabled" if args.sanitize else "not a sanitizer run"},"results":[]}
    atomic_json(args.output,payload)
    with tempfile.TemporaryDirectory(prefix="rr002-structural-lifecycle-") as directory:
        binary=Path(directory)/"native_lifecycle_probe"
        command=[args.compiler,*flags,"-I",str(frozen/"native/include"),"-I",str(local),
                 str(frozen/"native/src/object_shard.cpp"),str(local/"native_lifecycle_probe.cpp"),"-o",str(binary)]
        build=subprocess.run(command,capture_output=True,text=True,timeout=120)
        payload["build"]={"command":command,"returncode":build.returncode,"stdout":build.stdout,"stderr":build.stderr}
        if build.returncode==0:
            payload["binary_sha256"]=sha(binary)
            for width,slots,recover in [(32,16,False),(128,16,False),(32,16,True),(128,16,True),(32,64,False),(128,64,False)]:
                identity=f"bbox{width}-slots{slots}-recover{int(recover)}"
                done=subprocess.run([str(binary),str(width),str(slots),str(args.cycles),str(int(recover))],
                                    capture_output=True,text=True,timeout=120,env=env)
                rows=[json.loads(line) for line in done.stdout.splitlines() if line.startswith("{")]
                summaries=[row for row in rows if row["event"]=="cycle_summary"]
                archive=raw_dir/(identity+".json.gz")
                atomic_bytes(archive,gzip.compress(json.dumps({"rows":rows,"returncode":done.returncode,
                    "stdout":done.stdout,"stderr":done.stderr},separators=(",",":")).encode(),mtime=0))
                record={"id":identity,"bbox":width,"slots":slots,"capacity_recovery":recover,
                    "trace_file":str(archive.relative_to(args.output.parent)),"trace_sha256":sha(archive),
                    "returncode":done.returncode,"stderr":done.stderr,"rows":len(rows),"cycle_summaries":summaries,
                    "ok":done.returncode==0 and len(summaries)==args.cycles and all(row["ok"] for row in rows)}
                payload["results"].append(record);atomic_json(args.output,payload)
                print(json.dumps({"id":identity,"ok":record["ok"],"rows":len(rows)}),flush=True)
    payload["finished_utc"]=dt.datetime.now(dt.timezone.utc).isoformat();payload["complete"]=True
    payload["ok"]=bool(payload["results"]) and all(r["ok"] for r in payload["results"])
    atomic_json(args.output,payload)
    print(json.dumps({"output":str(args.output),"ok":payload["ok"]}))
    return 0 if payload["ok"] else 1


if __name__=="__main__":raise SystemExit(main())
