#!/usr/bin/env python3
"""Measure copied accepted Workbench packing with an exact packet/history oracle."""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import random
import shutil
import subprocess
import tempfile
from run_server_probe import ACCEPTED_GODOT, ACCEPTED_RAPIER
from run_worker_pool import host,sha,summary,save

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
MAIN="2e8d81dd9510657e537e52a6e9e493e9576bf89c"
SOURCE="godot/scripts/workbench_physics_bridge.gd"
SCAFFOLD='''extends RefCounted
const SAMPLE_SERIAL_LIMIT: int = 1000000
var _initialized: bool = true
var _session: int = 1
var _epoch: int = 1
var _serial: int = 0
var _bodies: Array[RigidBody2D] = []
var _body_rids: Array[RID] = []
var _members: Array[Dictionary] = []
var _rects: Array = []
var _geometry := PackedFloat64Array()
var _history: Array[Dictionary] = []
var step_count: int = 0
func fixed_delta() -> float: return 1.0/60.0
func manual_step_count() -> int: return step_count

'''

def methods():
    source=subprocess.check_output(["git","show",MAIN+":"+SOURCE],cwd=ROOT,text=True)
    anchor="func pack_sample(drives: Array[bool]) -> Dictionary:\n"
    if source.count(anchor)!=1:raise RuntimeError("pack method identity anchor changed")
    start=source.index(anchor);end=source.index("\n\n# Copied sample geometry",start)
    control=source[start:end]+"\n"
    if control.count("direct.linear_velocity")!=3 or control.count("direct.angular_velocity")!=2:
        raise RuntimeError("expected direct-property sites changed")
    cached=control.replace("direct.linear_velocity","linear_velocity").replace("direct.angular_velocity","angular_velocity")
    pose="\t\tvar pose: Transform2D = direct.transform\n"
    if cached.count(pose)!=1:raise RuntimeError("pose anchor changed")
    cached=cached.replace(pose,pose+"\t\tvar linear_velocity: Vector2 = direct.linear_velocity\n\t\tvar angular_velocity: float = direct.angular_velocity\n")
    return source,control,cached

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot",required=True);p.add_argument("--runtime-repo",type=Path,default=ROOT)
    p.add_argument("--output",type=Path,required=True);p.add_argument("--repetitions",type=int,default=3,choices=range(1,6))
    p.add_argument("--steps",type=int,default=300);p.add_argument("--smoke",action="store_true")
    p.add_argument("--runtime-role",choices=["accepted-control","experimental-candidate"],default="accepted-control")
    p.add_argument("--candidate-label",default="")
    p.add_argument("--contention-note",default="Shared hosted machine; unrelated activity is not controlled.")
    args=p.parse_args()
    if args.output.exists():p.error("Output already exists; use a new evidence filename")
    if not 1<=args.steps<=600:p.error("--steps must be 1..600")
    system="windows" if os.name=="nt" else "linux"
    provenance_path=args.runtime_repo/f"godot/addons/godot-rapier2d/runtime-provenance.{system}.json"
    provenance=json.loads(provenance_path.read_text());library=args.runtime_repo/provenance["artifact"]
    library_sha=sha(library);godot_sha=sha(args.godot)
    version=subprocess.check_output([args.godot,"--version"],text=True).strip()
    if library_sha!=provenance["sha256"]:p.error("Library differs from selected runtime provenance")
    if args.runtime_role=="accepted-control":
        if godot_sha not in ACCEPTED_GODOT[system] or library_sha!=ACCEPTED_RAPIER[system]:p.error("Accepted runtime bytes differ")
    elif not args.candidate_label:p.error("Candidate requires an identity label and its own provenance")
    source,control,cached=methods()
    digest=lambda text:hashlib.sha256(text.encode()).hexdigest()
    data={"schema":"rr002-workbench-pack-experiment-v1","evidence_class":"measured-isolated-source-method-experiment",
          "started_utc":dt.datetime.now(dt.timezone.utc).isoformat(),"host_before":host(),
          "checkout_commit":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
          "application_reference":MAIN,"source_path":SOURCE,"source_sha256":digest(source),
          "copied_method_sha256":digest(control),"cached_method_sha256":digest(cached),
          "control_script":SCAFFOLD+control,"cached_script":SCAFFOLD+cached,
          "apparatus_sha256":{f.name:sha(f) for f in [HERE/"workbench_pack_probe.gd",Path(__file__),HERE/"run_server_probe.py",HERE/"run_worker_pool.py"]},
          "godot":{"version":version,"sha256":godot_sha},"rapier":{"sha256":library_sha,"provenance":provenance},
          "runtime_role":args.runtime_role,"candidate_label":args.candidate_label,"contention_note":args.contention_note,
          "source_scope":"Copied pack_sample only in a field scaffold; actual RigidBody2D/PhysicsServer state, not a full admitted Workbench owner",
          "variant_scope":"Cache one linear velocity and one angular velocity read locally per body within this synchronous method; no state retained between calls",
          "source_derived_direct_getter_counts":{"control":"8*B+3*P","cached":"8*B","scope":"Explicit PhysicsServer calls plus direct-state property getters; excludes ProjectSettings, Node properties, local math and Variant allocation"},
          "runs":[],"failures":[]}
    cases=[{"id":f"bodies{count}-proxies{proxies}","bodies":count,"proxies_per_body":proxies} for count in [1,16,128] for proxies in [1,8]]
    if args.smoke:cases=[{"id":"smoke-bodies2-proxies8","bodies":2,"proxies_per_body":8,"warmup":2,"steps":8}]
    with tempfile.TemporaryDirectory(prefix="rr002-pack-") as temporary:
        project=Path(temporary);(project/".godot").mkdir()
        (project/"project.godot").write_text('config_version=5\n[application]\nconfig/name="RR002 source-method research"\n[physics]\n2d/physics_engine="Rapier2D"\n2d/default_gravity=156.0\n2d/default_linear_damp=0.0\n2d/default_angular_damp=0.0\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        (project/".godot/extension_list.cfg").write_text("res://rapier.gdextension\n")
        try:os.link(library,project/library.name)
        except OSError:shutil.copy2(library,project/library.name)
        (project/"rapier.gdextension").write_text('[configuration]\nentry_symbol="rapier_2d_init"\ncompatibility_minimum="4.7"\n[libraries]\n'+f'{system}.debug.x86_64="{library.name}"\n{system}.release.x86_64="{library.name}"\n')
        (project/"pack_control.gd").write_text(SCAFFOLD+control)
        (project/"pack_cached.gd").write_text(SCAFFOLD+cached)
        shutil.copy2(HERE/"workbench_pack_probe.gd",project/"probe.gd")
        randomizer=random.Random(2002)
        for repeat in range(args.repetitions):
            ordered=list(cases);randomizer.shuffle(ordered)
            for case in ordered:
                config={"warmup":60,"steps":args.steps,**case,"output":str(project/"result.json")}
                (project/"config.json").write_text(json.dumps(config));(project/"result.json").unlink(missing_ok=True)
                command=[args.godot,"--headless","--audio-driver","Dummy","--path",str(project),"--script","res://probe.gd","--","--config="+str(project/"config.json")]
                env=os.environ.copy();env.update(GODOT_SILENCE_ROOT_WARNING="1",XDG_DATA_HOME=str(project/"private-data"),
                    XDG_CONFIG_HOME=str(project/"private-config"),APPDATA=str(project/"private-roaming"),LOCALAPPDATA=str(project/"private-local"))
                row={"case":case["id"],"repeat":repeat,"command":command,"config":config}
                try:
                    done=subprocess.run(command,capture_output=True,text=True,timeout=90,env=env)
                    row.update(returncode=done.returncode,stdout=done.stdout,stderr=done.stderr)
                    m=json.loads((project/"result.json").read_text());row["measurement"]=m
                    row["summary"]={name:summary([sample[i] for sample in m["samples"]]) for i,name in enumerate(m["columns"])}
                    if done.returncode or not m["pass"] or "ERROR:" in done.stderr:data["failures"].append({"case":case["id"],"repeat":repeat,"reason":"runtime or packet equivalence failure"})
                except (OSError,subprocess.TimeoutExpired,json.JSONDecodeError,KeyError) as error:
                    row["error"]=str(error);data["failures"].append({"case":case["id"],"repeat":repeat,"reason":type(error).__name__})
                data["runs"].append(row);save(args.output,data)
                print(case["id"],repeat,"PASS" if row.get("measurement",{}).get("pass") else "FAIL",flush=True)
    data["pass"]=not data["failures"];data["host_after"]=host();data["finished_utc"]=dt.datetime.now(dt.timezone.utc).isoformat()
    save(args.output,data)
    return int(not data["pass"])

if __name__=="__main__":raise SystemExit(main())
