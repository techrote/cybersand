#!/usr/bin/env python3
"""Build source-pinned native World diagnostics and bounded research variants."""
from __future__ import annotations
import argparse, datetime, hashlib, itertools, json, os, pathlib, platform, shutil, subprocess
import wave_phase_intervention

BASELINE="2e8d81dd9510657e537e52a6e9e493e9576bf89c"
HERE=pathlib.Path(__file__).resolve().parent

def sha(data): return hashlib.sha256(data).hexdigest()
def now(): return datetime.datetime.now(datetime.timezone.utc).isoformat()
def save(path,value): path.write_text(json.dumps(value,indent=2,sort_keys=True)+"\n")

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--repo",type=pathlib.Path,default=HERE.parents[2])
    ap.add_argument("--output",type=pathlib.Path,required=True)
    ap.add_argument("--build-dir",type=pathlib.Path,default=pathlib.Path("/tmp/rr002-hydro-native-build"))
    ap.add_argument("--compiler",default="g++")
    ap.add_argument("--workers",default="1,4")
    ap.add_argument("--scenarios",default="flat,stone,quench,reactive")
    ap.add_argument("--masks",default="none,static,moving")
    ap.add_argument("--warmup",type=int,default=60)
    ap.add_argument("--measured",type=int,default=240)
    ap.add_argument("--repeats",type=int,default=2)
    ap.add_argument("--timeout",type=int,default=180)
    ap.add_argument("--build-only",action="store_true")
    ap.add_argument("--sanitize",action="store_true")
    ap.add_argument("--phase-intervention",type=int,help="EXPERIMENTAL: patch a temporary source copy; reset only Wave round at reactivation (-1 is instrumentation-only control)")
    ap.add_argument("--conditions",default="Hosted Linux; peer investigators coordinated timing; no owner-hardware claim")
    args=ap.parse_args();repo=args.repo.resolve();out=args.output.resolve()
    out.mkdir(parents=True,exist_ok=False);args.build_dir.mkdir(parents=True,exist_ok=True)
    subprocess.run(["git","diff","--exit-code",BASELINE,"--","native"],cwd=repo,check=True,capture_output=True)
    paths=subprocess.check_output(["git","ls-files","native/src","native/include"],cwd=repo,text=True).splitlines()
    inputs={p:sha((repo/p).read_bytes()) for p in paths if pathlib.Path(p).suffix in {".cpp",".hpp",".h",".inc"}}
    source_repo=repo;variant=None
    if args.phase_intervention is not None:
        if not -1<=args.phase_intervention<=2**32-1: raise ValueError("Wave phase intervention outside uint32 range or -1 control")
        if args.scenarios!="dry_reactivation": raise ValueError("Wave phase intervention only admitted for the bounded reactivation fixture")
        source_repo=args.build_dir/"phase-source"
        variant=wave_phase_intervention.prepare(repo,source_repo)
        (out/"wave-phase-intervention.py").write_bytes((HERE/"wave_phase_intervention.py").read_bytes())
    probe=HERE/"native_water_probe.cpp"
    binary_name="native-water"+("-wave-phase" if variant else "")+("-asan" if args.sanitize else "")
    binary=args.build_dir/binary_name
    compiler_version=subprocess.check_output([args.compiler,"--version"],text=True).splitlines()[0]
    flags=["-std=c++20","-O2","-pthread","-Wall","-Wextra","-Wpedantic"]
    if args.sanitize: flags=["-std=c++20","-O1","-g","-pthread","-fsanitize=address,undefined","-fno-omit-frame-pointer"]
    if variant: flags.append("-DCYBERSAND_RR002_WAVE_PHASE=1")
    command=[args.compiler,*flags,"-I",str(source_repo/"native/include"),str(probe),*[str(source_repo/p) for p in
        ["native/src/world.cpp","native/src/material_rules.cpp","native/src/scheduler_geometry.cpp","native/src/settled_world_discovery.cpp"]],"-o",str(binary)]
    identity={"inputs":inputs,"probe":sha(probe.read_bytes()),"compiler":compiler_version,"command":command,"variant":variant}
    cache=args.build_dir/(binary.name+".identity.json")
    cached=json.loads(cache.read_text()) if cache.exists() else {}
    meta={"schema":"rr002.native-water-run.v1","classification":"standalone diagnostic build of unchanged accepted-main native World",
        "baseline_source":BASELINE,"source_input_hashes":inputs,"probe_sha256":identity["probe"],"runner_sha256":sha(pathlib.Path(__file__).read_bytes()),
        "compiler":compiler_version,"compile_command":command,"host":platform.platform(),"machine":platform.machine(),
        "cpu_affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None,
        "started_utc":now(),"conditions":args.conditions,"owner_hardware":False,"warmup":args.warmup,"measured":args.measured,
        "diagnostics":"World phase counters and per-tick ledger/contact readbacks; timed ranges only World.tick and mask preparation",
        "limitations":["No live rigid-body mechanics","No overlap ejection","No Godot/Rapier/renderer","Diagnostic build differs from accepted native library bytes","Prescribed mask stores authoritative overlapped cells without displacement"]}
    if "dry_reactivation" in args.scenarios.split(","):
        meta["limitations"].append("Per-tick content hashes sweep stored cells outside timers; use these runs for causality, not direct timing comparison with earlier lightly instrumented runs")
    (out/"native-water-probe.cpp").write_bytes(probe.read_bytes());(out/"native-water-runner.py").write_bytes(pathlib.Path(__file__).read_bytes())
    if variant:
        meta["classification"]=variant["classification"]
        meta["native_variant"]=variant
        meta["research_phase_reset"]=args.phase_intervention
    if cached.get("identity")!=identity or not binary.exists() or cached.get("binary_sha256")!=sha(binary.read_bytes()):
        try:
            build=subprocess.run(command,capture_output=True,text=True,timeout=1200)
            (out/"build-diagnostics.txt").write_text(build.stdout+build.stderr)
            meta["build_return_code"]=build.returncode
            if build.returncode: save(out/"native-metadata.json",meta);return 1
        except subprocess.TimeoutExpired as exc:
            meta["build_timed_out"]=True
            (out/"build-diagnostics.txt").write_bytes((exc.stdout or b"")+(exc.stderr or b""))
            save(out/"native-metadata.json",meta);return 1
        save(cache,{"identity":identity,"binary_sha256":sha(binary.read_bytes())})
    else: meta["reused_matching_build"]=True
    meta["binary_sha256"]=sha(binary.read_bytes())
    save(out/"native-metadata.json",meta)
    if args.build_only: print(json.dumps({"build_passed":True,"binary_sha256":meta["binary_sha256"]}));return 0
    cases=list(itertools.product(args.scenarios.split(","),args.masks.split(","),map(int,args.workers.split(","))))
    rows=[];failures=[]
    with (out/"native-results.jsonl").open("w") as output:
        for repeat in range(args.repeats):
            for scenario,mask,workers in (cases if repeat%2==0 else list(reversed(cases))):
                cmd=[str(binary),scenario,mask,str(workers),str(args.warmup),str(args.measured)]
                if variant: cmd.append(str(args.phase_intervention))
                entry={"repeat":repeat,"command":cmd,"started_utc":now()}
                try:
                    run=subprocess.run(cmd,capture_output=True,text=True,timeout=args.timeout)
                    entry.update(return_code=run.returncode,stderr=run.stderr)
                    if run.returncode: entry["stdout"]=run.stdout;failures.append(entry)
                    else:
                        entry["result"]=json.loads(run.stdout);rows.append(entry)
                except subprocess.TimeoutExpired:
                    entry["timed_out"]=True;failures.append(entry)
                entry["finished_utc"]=now();output.write(json.dumps(entry,sort_keys=True)+"\n");output.flush()
                print(json.dumps({"scenario":scenario,"mask":mask,"workers":workers,"repeat":repeat,"passed":"result" in entry}),flush=True)
    equivalence=[]
    for scenario,mask in itertools.product(args.scenarios.split(","),args.masks.split(",")):
        selected=[r["result"] for r in rows if r["result"]["scenario"]==scenario and r["result"]["mask"]==mask]
        equivalence.append({"scenario":scenario,"mask":mask,"rows":len(selected),"physical_hashes":sorted({r["physical_hash"] for r in selected}),
            "content_hashes":sorted({r["content_hash"] for r in selected}),"contact_tuples":sorted({(r["contacts"],r["contact_impulse_x"],r["contact_impulse_y"]) for r in selected})})
    meta.update(finished_utc=now(),completed_runs=len(rows),failed_runs=len(failures),source_worker_repeat_equivalence=equivalence,
        passed=not failures and all(len(e["physical_hashes"])==1 for e in equivalence))
    save(out/"native-metadata.json",meta);save(out/"native-failures.json",failures)
    return 0 if meta["passed"] else 1

if __name__=="__main__": raise SystemExit(main())
