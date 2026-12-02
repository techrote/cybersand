#!/usr/bin/env python3
"""Accepted-main terrain publication, exact reuse and indivisible-budget probe.

The bridge and coupling helper execute verbatim. A constants-only compile-time
CellWorld stand-in is explicitly generated from pinned source; no cellular World
is instantiated. Shape work, queries and manual steps execute accepted Rapier.
"""
import argparse
import datetime as dt
import gzip
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import tempfile
import time

from run_physics import GODOT_VERSION, atomic_json, atomic_bytes, sha, capsule


def terrain_fixture(count):
    a=[];b=[]
    for y in range(64):
        for x in range(64):
            (a if (x+y)%2==0 else b).append([x,y,1,1])
    a=a[:count];b=b[:count]
    assert len(a)==len(b)==count<=2048
    return {"shape_count":count,"chunk_extent":[64,64],"continuous_cell_area":count,
        "query_points":[[.5,.5],[1.5,.5],[a[-1][0]+.5,a[-1][1]+.5]],
        "operations":[{"name":name,"rectangles":rects,"expected_hits":expected} for name,rects,expected in [
            ("initial_install",a,[True,False,True]),("unchanged_snapshot",a,[True,False,True]),
            ("erase_one_cell",a[1:],[False,False,True]),("restore_one_cell",a,[True,False,True]),
            ("replace_entire_chunk",b,[False,True,False]),("clear_chunk",[],[False,False,False])]],
        "scope":"one adversarial but admissible pixel chunk; no moving mechanical body or native cell tick"}


def constants_only_cell_world(source):
    names=["WALL","CLONER","WOOD","ICE","METAL","CONCRETE","GLASS","LIMESTONE_BLOCK","LAST_MATERIAL"]
    lines=["class_name CyberCellWorld","extends RefCounted", "# RESEARCH compile-time constants only. No World implementation or material authority."]
    for name in names:
        found=re.findall(r"^const "+name+r": int = [0-9]+$",source,re.M)
        if len(found)!=1:raise ValueError("constant source identity/grammar changed: "+name)
        lines.extend(found)
    return "\n".join(lines)+"\n"


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",required=True,type=Path)
    parser.add_argument("--rapier-library",required=True,type=Path)
    parser.add_argument("--output",required=True,type=Path)
    parser.add_argument("--counts",nargs="+",type=int,choices=[64,128,256,512,1024,2048],default=[64,512,1024])
    parser.add_argument("--repetitions",type=int,default=3)
    parser.add_argument("--budget-usec",type=int,default=4000,help="accepted-main Workbench default cooperative budget")
    parser.add_argument("--timeout",type=int,default=90)
    args=parser.parse_args()
    if args.output.exists():parser.error("output exists")
    if not 1<=args.repetitions<=10 or not 1<=args.timeout<=300 or not 1<=args.budget_usec<=100000:
        parser.error("bounded repetitions, timeout or budget exceeded")
    local=Path(__file__).resolve().parent
    frozen=local/"frozen";main_frozen=local/"frozen_main"
    manifest=json.loads((main_frozen/"manifest.json").read_text())
    for entry in manifest["files"]:
        if sha(main_frozen/entry["path"])!=entry["sha256"]:parser.error("accepted-main frozen source mismatch")
    host="windows" if platform.system()=="Windows" else "linux"
    if platform.system() not in ["Windows","Linux"]:parser.error("Windows/Linux accepted artifacts only")
    provenance=json.loads((frozen/f"godot/addons/godot-rapier2d/runtime-provenance.{host}.json").read_text())
    if sha(args.rapier_library)!=provenance["sha256"]:parser.error("accepted Rapier artifact identity mismatch")
    version=subprocess.run([str(args.godot),"--version"],capture_output=True,text=True,check=True).stdout.strip()
    if version!=GODOT_VERSION:parser.error("Godot version mismatch")
    args.output.parent.mkdir(parents=True,exist_ok=True)
    raw_dir=args.output.parent/(args.output.stem+"-traces");raw_dir.mkdir()
    standin=constants_only_cell_world((main_frozen/"godot/scripts/cell_world.gd").read_text())
    source_capsule=capsule(local,{"generated/cell_world_constants.gd":standin},args.output.parent)
    output={"schema":"cybersand.rr002.structural.terrain.v1","started_utc":dt.datetime.now(dt.timezone.utc).isoformat(),
        "complete":False,"ok":False,"evidence_class":"executed_accepted_main_terrain_bridge_isolated_server",
        "source_manifest":manifest,"source_capsule":source_capsule,
        "runtime":{"godot_version":version,"godot_sha256":sha(args.godot),"rapier":provenance,"native_extension":None},
        "host":{"platform":platform.platform(),"cpu_count":os.cpu_count(),
                "affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None},
        "method":{"counts":args.counts,"repetitions":args.repetitions,"budget_usec":args.budget_usec,
                  "main_workbench_budget_source":"main.gd WORKBENCH_HARD_SURFACE_FRAME_BUDGET_USEC=4000 at accepted source",
                  "measurement_order":"queue; indivisible chunk update; eight manual steps; shape readback and point queries",
                  "constant_only_standin":"Only otherwise-unexecuted hard-material predicates require CyberCellWorld constants.",
                  "limits":["No native preparation, ordinary application scheduling, dynamic contacts or rendering.",
                    "A cooperative budget checked after one chunk is not a hard per-call deadline.",
                    "Shape readbacks and spatial probes follow the first eight steps to avoid moving deferred work ahead of the timing window.",
                    "Query checks establish post-eight-step coherence, not immediate pre-step coherence."]},"results":[]}
    atomic_json(args.output,output)
    with tempfile.TemporaryDirectory(prefix="rr002-terrain-") as name:
        stage=Path(name);(stage/"scripts").mkdir();(stage/"research").mkdir();(stage/".godot").mkdir()
        for filename in ["rapier_physics_bridge.gd","rigid_body_coupling.gd"]:
            shutil.copyfile(main_frozen/"godot/scripts"/filename,stage/"scripts"/filename)
        (stage/"scripts/cell_world.gd").write_text(standin)
        shutil.copyfile(local/"terrain_probe.gd",stage/"research/terrain_probe.gd")
        addon=stage/"addons/godot-rapier2d";addon.mkdir(parents=True)
        shutil.copyfile(frozen/"godot/addons/godot-rapier2d/godot-rapier2d.gdextension",addon/"godot-rapier2d.gdextension")
        (addon/"bin").mkdir();binary=addon/"bin"/Path(provenance["artifact"]).name
        if host=="linux":binary.symlink_to(args.rapier_library.resolve())
        else:shutil.copyfile(args.rapier_library,binary)
        (stage/".godot/extension_list.cfg").write_text("res://addons/godot-rapier2d/godot-rapier2d.gdextension\n")
        (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="RR002 Accepted Terrain Research"\n[physics]\n2d/physics_engine="Rapier2D"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        command=[str(args.godot),"--headless","--path",str(stage),"--import"]
        imported=subprocess.run(command,capture_output=True,text=True,timeout=args.timeout)
        output["import"]={"command":command,"returncode":imported.returncode,"stdout":imported.stdout,"stderr":imported.stderr}
        atomic_json(args.output,output)
        if imported.returncode==0:
            for repetition in range(args.repetitions):
                for count in (args.counts if repetition%2==0 else list(reversed(args.counts))):
                    identity=f"r{repetition:02d}-n{count:04d}"
                    spec=terrain_fixture(count);spec.update(id=identity,budget_usec=args.budget_usec)
                    inp,out=stage/"input.json",stage/"output.json"
                    inp.write_text(json.dumps(spec));out.unlink(missing_ok=True)
                    command=[str(args.godot),"--headless","--path",str(stage),"--script","res://research/terrain_probe.gd","--",str(inp),str(out)]
                    started=time.monotonic()
                    try:
                        done=subprocess.run(command,capture_output=True,text=True,timeout=args.timeout)
                        returncode,stdout,stderr,timeout=done.returncode,done.stdout,done.stderr,False
                    except subprocess.TimeoutExpired as error:
                        returncode,timeout=None,True
                        stdout=error.stdout.decode(errors="replace") if isinstance(error.stdout,bytes) else error.stdout or ""
                        stderr=error.stderr.decode(errors="replace") if isinstance(error.stderr,bytes) else error.stderr or ""
                    trace=json.loads(out.read_text()) if out.exists() else {}
                    archive=raw_dir/(identity+".json.gz")
                    atomic_bytes(archive,gzip.compress(json.dumps({"trace":trace,"spec":spec,"returncode":returncode,
                        "stdout":stdout,"stderr":stderr,"timeout":timeout},separators=(",",":")).encode(),mtime=0))
                    result={"id":identity,"count":count,"repetition":repetition,"returncode":returncode,
                        "elapsed_seconds":time.monotonic()-started,"timeout":timeout,"trace_file":str(archive.relative_to(args.output.parent)),
                        "trace_sha256":sha(archive),"ok":trace.get("ok",False) and returncode==0,
                        "operations":trace.get("rows",[]),"errors":trace.get("errors",[]),"stderr":stderr[-4000:]}
                    output["results"].append(result);atomic_json(args.output,output)
                    print(json.dumps({"id":identity,"ok":result["ok"],"errors":result["errors"]}),flush=True)
    output["complete"]=True;output["finished_utc"]=dt.datetime.now(dt.timezone.utc).isoformat()
    output["ok"]=bool(output["results"]) and all(r["ok"] for r in output["results"])
    atomic_json(args.output,output)
    return 0 if output["ok"] else 1


if __name__=="__main__":raise SystemExit(main())
