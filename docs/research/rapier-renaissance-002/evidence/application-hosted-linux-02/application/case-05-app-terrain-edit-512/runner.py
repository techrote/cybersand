#!/usr/bin/env python3
"""Run an isolated ordinary-Workbench observation with source/runtime custody."""
from __future__ import annotations
import argparse, datetime as dt, gzip, hashlib, json, os
from pathlib import Path
import platform, shutil, statistics, subprocess, tempfile, time
try:
 import resource
except ImportError:
 resource=None

ROOT=Path(__file__).resolve().parents[2]
ACCEPTED_MAIN="2e8d81dd9510657e537e52a6e9e493e9576bf89c"
PINS={
 "Linux":{"godot":{"f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"},
 "native":"c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d",
 "rapier":"566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a"},
 "Windows":{"godot":{"d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
 "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"},
 "native":"0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8",
 "rapier":"b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7"}}

def sha(path):
 h=hashlib.sha256()
 with Path(path).open("rb") as f:
  for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
 return h.hexdigest()

def git(root,*args):
 p=subprocess.run(["git","-C",str(root),*args],capture_output=True,text=True)
 return p.stdout.strip() if p.returncode==0 else ""

def host_limits():
 out={}
 for name in ("cpu.max","cpu.weight","cpuset.cpus.effective","memory.max"):
  path=Path("/sys/fs/cgroup")/name
  if path.is_file():out[name]=path.read_text().strip()
 if Path("/proc/cpuinfo").is_file():
  for line in Path("/proc/cpuinfo").read_text().splitlines():
   if line.startswith("model name"):
    out["reported_cpu_model"]=line.split(":",1)[1].strip();break
 return out

def dist(values):
 a=sorted(map(float,values))
 if not a:return {"n":0}
 def q(p):return a[min(len(a)-1,int((len(a)-1)*p))]
 return {"n":len(a),"min":a[0],"median":statistics.median(a),"mean":statistics.fmean(a),
         "p95":q(.95),"p99":q(.99),"max":a[-1]}

def process_sample(pid,started):
 """Linux process residency, including all its threads, not CPU utilisation."""
 status=Path("/proc")/str(pid)/"status"
 if not status.is_file():return None
 try:
  fields=dict(line.split(":",1) for line in status.read_text().splitlines() if ":" in line)
  row={"elapsed_seconds":time.monotonic()-started}
  for source,target in (("VmRSS","rss_kib"),("VmHWM","peak_rss_kib"),("VmSize","virtual_kib"),("Threads","threads")):
   if source in fields:row[target]=int(fields[source].split()[0])
  return row
 except (OSError,ValueError):return None

def run_process(command,cwd,env,log,timeout,monitor_path,interval):
 started=time.monotonic();deadline=started+timeout;timed_out=False
 child=subprocess.Popen(command,cwd=cwd,env=env,stdout=log,stderr=subprocess.STDOUT)
 with monitor_path.open("w",encoding="utf-8") as monitor:
  monitor.write(json.dumps({"event":"begin","method":"Linux /proc/<pid>/status sampled by external runner",
    "available":platform.system()=="Linux" and (Path("/proc")/str(child.pid)/"status").is_file(),
    "scope":"whole Godot process; resident threads are not simultaneous CPU demand", "interval_seconds":interval})+"\n")
  monitor.flush()
  while child.poll() is None:
   row=process_sample(child.pid,started)
   if row is not None:monitor.write(json.dumps(row)+"\n");monitor.flush()
   remaining=deadline-time.monotonic()
   if remaining<=0:
    child.kill();child.wait();timed_out=True;break
   try:child.wait(timeout=min(interval,remaining))
   except subprocess.TimeoutExpired:pass
 return child.returncode,timed_out

def summarize(r):
 rows=r.get("steps",[])
 elapsed=(r.get("measurement_finished_usec",0)-r.get("measurement_started_usec",0))/1e6
 n=r.get("actual_physical_steps",len(rows))
 out={"completed_physical_steps":n,"observed_rows":len(rows),"measurement_clock":r.get("measurement_clock"),
      "measurement_wall_seconds":elapsed,"physical_steps_per_second":n/elapsed if elapsed>0 else None,
      "native_ticks":r.get("native_tick_end",-1)-r.get("native_tick_start",-1),
      "checks":r.get("checks",0),"failures":r.get("failures",[]),
      "worker_joined":r.get("worker_joined",False),"workload":r.get("workload",{}),
      "lifecycle":r.get("lifecycle",{})}
 for key in ("physics_callbacks_seen","process_callbacks_seen","callback_sample_capacity"):
  if key in r:out[key]=r[key]
 for key in ("space_step_ms","flush_queries_ms","native_tick_ms","worker_step_ms","terrain_build_ms",
             "apply_results_usec","publish_body_usec","active_bodies","native_contacts","native_displaced",
             "native_unresolved","scanned_cells","active_blocks","scheduler_jobs"):
  out[key]=dist([x[key] for x in rows if key in x])
 intervals=[b["wall_usec"]-a["wall_usec"] for a,b in zip(rows,rows[1:])]
 deltas=[b.get("step",0)-a.get("step",0) for a,b in zip(rows,rows[1:])]
 out["retained_sample_interval_usec"]=dist(intervals)
 out["retained_sample_step_delta"]=dist(deltas)
 if r.get("trace_stride",1)==1:out["completion_interval_usec"]=dist(intervals)
 else:out["mean_completed_step_interval_within_retained_spans_usec"]=dist([v/d for v,d in zip(intervals,deltas) if d>0])
 out["native_completion_to_rapier_completion_usec"]=dist([
  x["wall_usec"]-x["native_completed_usec"] for x in rows if x.get("native_completed_usec",0)>0])
 out["native_handoff_to_rapier_completion_usec"]=dist([
  x["wall_usec"]-x["first_physics_handoff_usec"] for x in rows if x.get("first_physics_handoff_usec",0)>0])
 responses=[x.get("native_response",{}) for x in rows if "native_response" in x]
 out["response_association"]={"explicitly_matched":sum(x.get("associated_with_observed_snapshot") is True for x in responses),
   "explicitly_unmatched":sum(x.get("associated_with_observed_snapshot") is False for x in responses),
   "historical_unobserved":sum("associated_with_observed_snapshot" not in x for x in responses)}
 actions=[a for x in responses if x.get("associated_with_observed_snapshot",True) for a in x.get("bodies",[])]
 out["applied_sample_age"]=dist([a["age"] for a in actions if "age" in a])
 out["response_refusals"]={}
 for a in actions:
  if "refusal" in a:
   key=a["refusal"];out["response_refusals"][key]=out["response_refusals"].get(key,0)+1
 for key in ("physics_callbacks","process_callbacks"):
  out[key+"_inclusive_usec"]=dist([x[1] for x in r.get(key,[])])
 if "response_totals" in r:out["all_completed_step_response_totals"]=r["response_totals"]
 if "longitudinal" in r:
  cycles=r["longitudinal"].get("cycles",[])
  out["longitudinal"]={"completed":r["longitudinal"].get("completed",False),"cycles":len(cycles),
   "cycle_steps":sum(x.get("actual_physical_steps",0) for x in cycles),
   "reset_adoption_usec":dist([x["reset_adoption_usec"] for x in cycles if "reset_adoption_usec" in x]),
   "selected_spawn_error_pixels":dist([x["selected_spawn_error_pixels"] for x in cycles if "selected_spawn_error_pixels" in x]),
   "maximum_peer_position_change_pixels":dist([x["maximum_peer_position_change_pixels"] for x in cycles if "maximum_peer_position_change_pixels" in x])}
 return out

def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument("--godot",type=Path,required=True)
 p.add_argument("--project",type=Path,default=ROOT/"godot")
 p.add_argument("--config",type=Path,required=True)
 p.add_argument("--out",type=Path,required=True)
 p.add_argument("--timeout",type=float,default=240)
 p.add_argument("--render",action="store_true")
 p.add_argument("--compact",action="store_true",help="Losslessly gzip large original result/log after hashing")
 p.add_argument("--monitor-seconds",type=float,default=0,help="Optional whole-process /proc residency sampling interval; zero disables")
 p.add_argument("--application-source",default=ACCEPTED_MAIN)
 p.add_argument("--runtime-role",choices=("accepted-control","experimental-candidate"),default="accepted-control")
 p.add_argument("--candidate-label",default="")
 p.add_argument("--load-note",default="Shared hosted machine; unrelated missions may run.")
 args=p.parse_args()
 out=args.out.resolve();out.mkdir(parents=True,exist_ok=False)
 project=args.project.resolve();app_root=project.parent
 config=json.loads(args.config.read_text())
 (out/"config.json").write_text(json.dumps(config,indent=2)+"\n")
 script=out/"apparatus.gd"
 shutil.copyfile(Path(__file__).with_name("application_probe.gd"),script)
 shutil.copyfile(Path(__file__),out/"runner.py")
 profile=Path(tempfile.mkdtemp(prefix="rr002-private-profile-"))
 env=os.environ.copy()
 env.update(XDG_DATA_HOME=str(profile/"data"),XDG_CONFIG_HOME=str(profile/"config"),
            APPDATA=str(profile/"roaming"),LOCALAPPDATA=str(profile/"local"),
            RR002_APP_SOURCE=args.application_source,GODOT_SILENCE_ROOT_WARNING="1")
 command=[str(args.godot.resolve())]+([] if args.render else ["--headless"])+[
  "--audio-driver","Dummy","--path",str(project),"--script",str(script),"--",
  "--rr002-config="+str(out/"config.json"),"--rr002-output="+str(out/"result.json")]
 native=project/"addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
 rapier=project/"addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
 if platform.system()=="Windows":
  native=project/"addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
  rapier=project/"addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
 meta={"schema":"rr002-process-v2","evidence_class":"measured-current-host",
 "started_at_utc":dt.datetime.now(dt.timezone.utc).isoformat(),"application_source":args.application_source,
 "runtime_role":args.runtime_role,"candidate_label":args.candidate_label,
 "checkout_head":git(app_root,"rev-parse","HEAD"),"checkout_tree":git(app_root,"rev-parse","HEAD^{tree}"),
 "apparatus_sha256":sha(script),"runner_sha256":sha(out/"runner.py"),
 "config_sha256":sha(out/"config.json"),"godot_sha256":sha(args.godot),
 "native_sha256":sha(native),"rapier_sha256":sha(rapier),
 "platform":platform.platform(),"machine":platform.machine(),"logical_cpus":os.cpu_count(),
 "host_limits":host_limits(),
 "affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None,
 "command":command,"timeout_seconds":args.timeout,"render_requested":args.render,
 "concurrent_load":args.load_note,"private_profile":str(profile),
 "environment_selectors":{k:env.get(k,"") for k in sorted(
 set(k for k in env if k.startswith("CYBERSAND_DIAG_"))|{"CYBERSAND_WORKBENCH_COUPLING_CLOCK","CYBERSAND_DIAG_PHYSICS_PUBLICATION"})},
 "production_delta_paths":git(app_root,"diff","--name-only",args.application_source,"--",
 "godot/scripts","godot/native_extension","native","godot/project.godot","godot/third_party")}
 failures=[]
 if args.runtime_role=="accepted-control":
  pins=PINS.get(platform.system(),{})
  for kind in ("godot","native","rapier"):
   expected=pins.get(kind,set() if kind=="godot" else "")
   actual=meta[kind+"_sha256"]
   if not (actual in expected if kind=="godot" else actual==expected):failures.append("Accepted "+kind+" bytes differ")
  if args.application_source!=ACCEPTED_MAIN:failures.append("Accepted application source differs")
  if meta["production_delta_paths"]:failures.append("Tracked production source differs")
  if not meta["checkout_head"]:failures.append("Accepted control requires a verified source checkout")
 elif not args.candidate_label:failures.append("Experimental candidate needs an identity label")
 meta["preflight_failures"]=failures
 (out/"metadata.json").write_text(json.dumps(meta,indent=2)+"\n")
 started=time.monotonic();success=False
 usage_before=resource.getrusage(resource.RUSAGE_CHILDREN) if resource is not None else None
 try:
  with (out/"process.log").open("w",encoding="utf-8") as log:
   if failures:
    log.write("Preflight refused: "+"; ".join(failures)+"\n");meta.update(exit_code=None,timed_out=False)
   else:
    try:
     if args.monitor_seconds>0:
      code,timed_out=run_process(command,app_root,env,log,args.timeout,out/"process-monitor.jsonl",max(.1,args.monitor_seconds))
      meta.update(exit_code=code,timed_out=timed_out,process_monitor_interval_seconds=max(.1,args.monitor_seconds))
     else:
      child=subprocess.run(command,cwd=app_root,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=args.timeout)
      meta.update(exit_code=child.returncode,timed_out=False)
    except subprocess.TimeoutExpired:meta.update(exit_code=None,timed_out=True)
  meta["process_wall_seconds"]=time.monotonic()-started
  if usage_before is not None:
   usage_after=resource.getrusage(resource.RUSAGE_CHILDREN)
   user_cpu=usage_after.ru_utime-usage_before.ru_utime
   system_cpu=usage_after.ru_stime-usage_before.ru_stime
   meta["child_process_cpu"]={"scope":"whole Godot process including startup, warm-up, measurement and teardown",
    "user_seconds":user_cpu,"system_seconds":system_cpu,"total_seconds":user_cpu+system_cpu,
    "average_occupied_cores":(user_cpu+system_cpu)/meta["process_wall_seconds"],
    "method":"RUSAGE_CHILDREN delta around only the Godot subprocess; not a GPU measurement"}
  else:meta["child_process_cpu"]={"scope":"unavailable on this runner platform"}
  meta["process_log_sha256"]=sha(out/"process.log")
  log_text=(out/"process.log").read_text(encoding="utf-8",errors="replace")
  meta["runtime_error_lines"]=[line for line in log_text.splitlines() if "SCRIPT ERROR:" in line or "ERROR:" in line]
  if (out/"result.json").exists():
   meta["result_sha256"]=sha(out/"result.json")
   result=json.loads((out/"result.json").read_text())
   summary=summarize(result)
   incomplete=[]
   if config.get("terrain_edit") and result.get("terrain_edit",{}).get("completed") is not True:
    incomplete.append("requested terrain/save/reload procedure did not complete")
   if config.get("owner_hold_seconds",0)>0 and "manual_end" not in result.get("owner_interactive",{}):
    incomplete.append("requested owner interval did not complete")
   if config.get("longitudinal_cycles",0)>0 and result.get("longitudinal",{}).get("completed") is not True:
    incomplete.append("requested longitudinal reset cycles did not complete")
   meta["incomplete_procedures"]=incomplete
   summary["runner_runtime_error_lines"]=meta["runtime_error_lines"]
   summary["runner_incomplete_procedures"]=incomplete
   (out/"summary.json").write_text(json.dumps(summary,indent=2)+"\n")
   success=meta["exit_code"]==0 and not result.get("failures") and result.get("worker_joined",False) \
    and not meta["runtime_error_lines"] and not incomplete
  meta["process_and_assertions_passed"]=bool(success)
  for name in ("step-journal.jsonl","process-monitor.jsonl","progress.json"):
   if (out/name).exists():meta[name+"_sha256"]=sha(out/name)
  if args.compact:
   for name in ("result.json","process.log","step-journal.jsonl","process-monitor.jsonl","progress.json"):
    file=out/name
    if file.exists():
     data=file.read_bytes();compressed=gzip.compress(data,compresslevel=6,mtime=0)
     assert gzip.decompress(compressed)==data
     (out/(name+".gz")).write_bytes(compressed);file.unlink()
 finally:
  shutil.rmtree(profile)
 meta["private_profile_removed"]=True
 (out/"metadata.json").write_text(json.dumps(meta,indent=2)+"\n")
 print(json.dumps({"out":str(out),"passed":bool(success),"exit_code":meta["exit_code"],
                   "wall_seconds":meta["process_wall_seconds"],"preflight":failures}))
 return 0 if success else 1

if __name__=="__main__":raise SystemExit(main())
