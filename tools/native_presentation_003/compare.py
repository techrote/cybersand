#!/usr/bin/env python3
"""Matched fresh-process synthetic publication ABBA; no native/GPU speed claim."""
from __future__ import annotations
import argparse, hashlib, json, math, os, platform, subprocess, sys, time, shutil
from datetime import datetime, timezone
from pathlib import Path
import qualify
ROOT = qualify.ROOT
sys.path.insert(0,str(ROOT/"tools"))
sys.path.insert(0,str(ROOT/"tools/ci"))
import strata_process_metrics as metrics

EXTENTS = ("512x512","2048x1024","2048x2048","4096x1024","8192x1024")
FIELDS = ("frame_interval_usec","synthetic_produce_usec","handoff_usec","main_upload_usec",
          "upload_to_observed_draw_usec","input_to_observed_draw_usec")

def quantiles(seq):
    a=sorted(seq)
    return {k:a[max(0,math.ceil(len(a)*p)-1)] for k,p in
            (("p50",.5),("p95",.95),("p99",.99),("max",1))}

def telemetry(location):
    d=shutil.disk_usage(location)
    result={"utc":datetime.now(timezone.utc).isoformat(),"host":platform.platform(),
            "cpu_count":os.cpu_count(),"disk_total":d.total,"disk_free":d.free}
    if hasattr(os,"statvfs"):
        v=os.statvfs(location)
        result["inodes_free"]=v.f_favail
    for key,path in {"memory_limit":"/sys/fs/cgroup/memory.max","memory_current":"/sys/fs/cgroup/memory.current",
                     "cpu_quota":"/sys/fs/cgroup/cpu.max","meminfo":"/proc/meminfo"}.items():
        p=Path(path)
        if p.exists(): result[key]=p.read_text()[:2048].strip()
    if Path("/dev/shm").exists(): result["shm_free"]=shutil.disk_usage("/dev/shm").free
    return result

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--prepared",type=Path,required=True);p.add_argument("--output",type=Path,required=True)
    p.add_argument("--extent",choices=EXTENTS,required=True)
    a=p.parse_args(); out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    prepared=json.loads(a.prepared.read_text());head=qualify.git("rev-parse","HEAD").decode().strip()
    engine=Path(prepared["engine_path"])
    if prepared["head"]!=head or not prepared["cases"]["import"]["passed"] or qualify.digest(engine)!=prepared["engine_sha256"]:
        raise RuntimeError("wrong source or engine preparation")
    spec=qualify.WINDOWS if os.name=="nt" else qualify.LINUX
    report={"source":head,"extent":a.extent,"prepared":prepared,"arms":[],"errors":[],"telemetry":[telemetry(out)],
            "scope":"Same-host synthetic captures through actual worker/Main and actual draw; native full recapture emulated; not physical GPU."}
    def save(): (out/"comparison.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    for candidate in ("compact","adaptive"):
        reference=None
        for i,mode in enumerate(("full",candidate,candidate,"full")):
            folder=out/f"{candidate}-{i}-{mode}";folder.mkdir()
            data=folder/"userdata";data.mkdir()
            receipt=folder/"receipt.json"
            env=dict(os.environ,CYBERSAND_SOURCE_REVISION=head,CYBERSAND_PRESENTATION_BENCH_MODE=mode,
                     CYBERSAND_PRESENTATION_BENCH_EXTENT=a.extent,CYBERSAND_PRESENTATION_BENCH_OUTPUT=str(receipt),
                     CYBERSAND_DIAG_FULL_IMAGE_SLOTS="2",CYBERSAND_DIAG_RENDER_CADENCE="repaired",
                     CYBERSAND_MATERIAL_PUBLICATION="full",CYBERSAND_RENDER_PENDING_COMPACT="0",
                     XDG_DATA_HOME=str(data),XDG_CONFIG_HOME=str(data),APPDATA=str(data),LOCALAPPDATA=str(data))
            command=[str(engine),"--path",str(ROOT/"godot"),"--rendering-method","gl_compatibility",
                     "--rendering-driver",spec["driver"],"--audio-driver","Dummy",
                     "--script","res://tools/benchmark_native_presentation_003.gd"]
            entry={"candidate":candidate,"arm":i,"mode":mode}
            report["arms"].append(entry);save()
            try:
                entry["process"]=metrics.execute(command,folder/"process",env,900,maximum_timeout=900)
                if entry["process"]["status"]!="passed": raise RuntimeError("process failed")
                x=json.loads(receipt.read_text()); w,h=map(int,a.extent.split("x"))
                if x["source"]!=head or x["mode"]!=mode or x["extent"]!=[w,h] or x["failures"] or len(x["rows"])!=96:
                    raise RuntimeError("incomplete or wrong-source receipt")
                if [row["index"] for row in x["rows"]]!=list(range(96)): raise RuntimeError("frame population")
                identity=tuple(x[k] for k in ("current_hash","previous_hash","frame_hash","driver","adapter"))
                if not all(identity): raise RuntimeError("missing material/frame/driver evidence")
                if reference is None: reference=identity
                if identity!=reference: raise RuntimeError("matched byte/frame/adapter identity differs")
                entry["summary"]={k:quantiles([row[k] for row in x["rows"]]) for k in FIELDS}
                entry["summary"].update({k:x[k] for k in ("startup_usec","synthetic_input_bytes","recovery_captures","pending_compactions","pending_compaction_usec")})
                entry["summary"]["logical_submitted_bytes"]=sum(int(row["publication"].get("submitted_bytes",0)) for row in x["rows"])
                entry["summary"]["logical_patch_bytes"]=sum(row["patch_bytes"] for row in x["rows"])
                entry["summary"]["tracked_memory_peak"]=max(row["godot_memory_bytes"] for row in x["rows"])
                entry["identity"]=identity
                entry["status"]="passed"
            except Exception as e:
                entry["status"]="failed";report["errors"].append(f"{candidate}/{i}/{mode}: {e}")
            report["telemetry"].append(telemetry(out));save()
    print(json.dumps({"source":head,"extent":a.extent,"arms":len(report["arms"]),"errors":report["errors"],
                      "summaries":[{k:v for k,v in e.items() if k in ("candidate","arm","mode","summary","status")} for e in report["arms"]]}),flush=True)
    return int(bool(report["errors"]) or len(report["arms"])!=8)

if __name__=="__main__": sys.exit(main())
