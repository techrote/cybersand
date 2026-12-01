#!/usr/bin/env python3
"""Run actual native World/Rapier session cases; reject incomplete or dirty exits."""
import argparse, hashlib, json, os, platform, re, shutil, statistics, subprocess, time
from pathlib import Path

def sha(path):
    h=hashlib.sha256()
    with Path(path).open("rb") as f:
        for part in iter(lambda:f.read(1048576),b""): h.update(part)
    return h.hexdigest()

def write(path,data):
    Path(path).write_text(json.dumps(data,indent=2,sort_keys=True)+"\n",encoding="utf-8")

def output(args,root):
    return subprocess.check_output(args,cwd=root,text=True).strip()

def stats(values):
    values=sorted(values)
    def q(p):
        i=(len(values)-1)*p; low=int(i); high=min(low+1,len(values)-1)
        return values[low]+(values[high]-values[low])*(i-low)
    return {"count":len(values),"median":statistics.median(values),"p95":q(.95),"p99":q(.99),"max":max(values)}

def identities(root,engine,allow_mismatch):
    expected=json.loads((root/"third_party/godot-runtime.lock.json").read_text())["godot_version"]
    version=output([str(engine),"--version"],root)
    if version!=expected and not allow_mismatch: raise SystemExit("Engine pin mismatch: "+version)
    artifacts=[]
    for package in ["cybersand_native","godot-rapier2d"]:
        suffix="windows" if os.name=="nt" else "linux"
        receipt=root/f"godot/addons/{package}/runtime-provenance.{suffix}.json"
        if not receipt.exists() and package=="cybersand_native" and suffix=="windows":
            receipt=root/f"godot/addons/{package}/runtime-provenance.json"
        p=json.loads(receipt.read_text()); binary=root/p["artifact"]; actual=sha(binary)
        if actual!=p["sha256"]: raise SystemExit("Selected runtime mismatch: "+str(binary))
        artifacts.append({"path":p["artifact"],"sha256":actual,"bytes":binary.stat().st_size,"receipt_sha256":sha(receipt)})
    paths=["tools/rapier_synthesis/workload_probe.gd","tools/rapier_synthesis/run_workloads.py",
        "tools/rapier_synthesis/workloads.json","godot/scripts/rapier_owned_session.gd",
        "godot/scripts/rapier_physics_bridge.gd","godot/scripts/rigid_body_coupling.gd",
        "godot/native_extension/cyber_native_cell_world.cpp"]
    return {"head":output(["git","rev-parse","HEAD"],root),"tree":output(["git","rev-parse","HEAD^{tree}"],root),
        "tracked_delta":output(["git","status","--short","--untracked-files=no"],root),
        "source_sha256":{p:sha(root/p) for p in paths},"artifacts":artifacts,
        "engine":{"version":version,"expected":expected,"sha256":sha(engine),"pin_match":version==expected},
        "host":{"platform":platform.platform(),"logical_cpus":os.cpu_count()},"owner_physical_acceptance":False}

def run(root,engine,directory,case,attempt,timeout):
    directory=directory/f"{case['id']}-r{attempt:02}"; directory.mkdir()
    config=dict(case,output=str(directory/"result.json")); write(directory/"config.json",config)
    cmd=[str(engine),"--headless","--audio-driver","Dummy","--path",str(root/"godot"),
        "--script",str(root/"tools/rapier_synthesis/workload_probe.gd"),"--","--config="+str(directory/"config.json")]
    receipt={"command":cmd,"config":config,"attempt":attempt,"timeout_seconds":timeout,
        "started_utc":time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime()),"status":"running"}
    write(directory/"attempt.json",receipt); start=time.monotonic()
    with (directory/"stdout.txt").open("wb") as out, (directory/"stderr.txt").open("wb") as err:
        try: receipt["returncode"]=subprocess.run(cmd,cwd=root,stdout=out,stderr=err,timeout=timeout).returncode
        except subprocess.TimeoutExpired: receipt.update(returncode=None,timed_out=True)
    receipt["elapsed_seconds"]=time.monotonic()-start
    out=(directory/"stdout.txt").read_text(errors="replace"); err=(directory/"stderr.txt").read_text(errors="replace")
    errors=[line for line in (out+"\n"+err).splitlines() if re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:)",line)]
    problems=[]; result={}; path=directory/"result.json"
    if path.exists():
        try: result=json.loads(path.read_text())
        except ValueError: problems.append("invalid_result")
    else: problems.append("missing_result")
    if receipt["returncode"]!=0: problems.append("process_failed")
    if errors: problems.append("runtime_diagnostics")
    if not result.get("ok"): problems.append("fixture_failed")
    if "RAPIER_SYNTHESIS_WORKLOAD " not in out: problems.append("terminal_marker_missing")
    ticks=case["warmup"]+case["steps"]
    if result.get("completed_ticks")!=ticks or result.get("manual_steps")!=ticks: problems.append("incomplete_work")
    if len(result.get("timings",[]))!=case["steps"]: problems.append("incomplete_samples")
    if result.get("body_count")!=case["bodies"]: problems.append("admission_mismatch")
    receipt.update(status="fail" if problems else "pass",problems=problems,runtime_diagnostics=errors,
        fixture_failures=result.get("failures",[]),result_sha256=sha(path) if path.exists() else None,
        stdout_sha256=sha(directory/"stdout.txt"),stderr_sha256=sha(directory/"stderr.txt"))
    if not problems:
        rows=result["timings"]
        receipt["timing_us"]={name:stats([r[i] for r in rows]) for i,name in enumerate(result["timing_columns"]) if name.endswith("_us")}
        total=sum(r[5] for r in rows)
        receipt["transaction_steps_per_second"]=len(rows)*1e6/total if total else None
        for key in ["trace_sha256","setup_us","teardown_us","maximum_anchor_error_pixels"]: receipt[key]=result[key]
    write(directory/"attempt.json",receipt); return receipt

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",type=Path,default=Path(__file__).resolve().parents[2])
    p.add_argument("--godot",default="godot"); p.add_argument("--output",type=Path,required=True)
    p.add_argument("--cases",nargs="*"); p.add_argument("--repetitions",type=int,default=2)
    p.add_argument("--workers",type=int,choices=range(1,33))
    p.add_argument("--backend",choices=["owned","legacy"],default="owned")
    p.add_argument("--timeout",type=float,default=180); p.add_argument("--allow-engine-mismatch",action="store_true")
    args=p.parse_args()
    if not 2<=args.repetitions<=10: p.error("qualification repetitions must be 2..10")
    root=args.repo.resolve(); engine=Path(shutil.which(args.godot) or args.godot).resolve()
    source=identities(root,engine,args.allow_engine_mismatch)
    manifest=json.loads((root/"tools/rapier_synthesis/workloads.json").read_text())
    cases=[dict(manifest["defaults"],**case) for case in manifest["cases"]]
    for case in cases:
        case["backend"]=args.backend
        if args.workers is not None: case["workers"]=args.workers
    if args.cases:
        unknown=set(args.cases)-{case["id"] for case in cases}
        if unknown: p.error("unknown cases: "+str(sorted(unknown)))
        cases=[case for case in cases if case["id"] in args.cases]
    directory=args.output.resolve(); directory.mkdir(parents=True,exist_ok=False)
    write(directory/"source.json",source); records=[]
    for attempt in range(args.repetitions):
        for case in cases if attempt%2==0 else list(reversed(cases)):
            record=run(root,engine,directory,case,attempt,args.timeout); records.append(record)
            print(case["id"],attempt,record["status"],flush=True)
    repeats={}
    for case in cases:
        selected=[r for r in records if r["config"]["id"]==case["id"]]
        repeats[case["id"]]={"attempts":len(selected),"all_pass":all(r["status"]=="pass" for r in selected),
            "exact_sample_repeat":len({r.get("trace_sha256") for r in selected})==1 and all(bool(r.get("trace_sha256")) for r in selected)}
    summary={"schema":"cybersand-rapier-synthesis-workload-campaign/v1","source":source,"runs":records,
        "repeats":repeats,"ok":all(r["status"]=="pass" for r in records) and
            all(r["attempts"]>=2 and r["exact_sample_repeat"] for r in repeats.values()),
        "scope":"Headless real-World prototype; no ordinary Workbench frame-rate or owner hardware claim"}
    write(directory/"summary.json",summary); return 0 if summary["ok"] else 1

if __name__=="__main__":
    raise SystemExit(main())
