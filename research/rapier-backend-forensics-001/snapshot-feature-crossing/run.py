#!/usr/bin/env python3
"""Six captures and eighteen bounded same-version sequential/parallel replays."""
from __future__ import annotations
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import time
import tomllib

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
BASE = HERE.parent/"version-api"
PROFILES = ("sequential","parallel-1","parallel-4")
FEATURES = ["--features","forensics-version-035/parallel,forensics-version-036/parallel"]
FILES = ["Cargo.toml","Cargo.lock","versions/v035/Cargo.toml","versions/v036/Cargo.toml",
         "src/main.rs","src/fixture_exports.rs","fixture-manifest.json","run.py"]

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def audit_graph(manifest):
    before = tomllib.loads((BASE/"Cargo.lock").read_text())["package"]
    after = tomllib.loads((HERE/"Cargo.lock").read_text())["package"]
    keyed = lambda values: {(p["name"],p["version"]):p for p in values}
    a,b = keyed(before),keyed(after)
    expected = keyed(manifest["expected_added_registry_packages"])
    if set(a)-set(b) or set(b)-set(a) != set(expected):
        raise ValueError("Unexpected package additions or removals")
    for key,identity in expected.items():
        if any(b[key][field] != value for field,value in identity.items()):
            raise ValueError(f"Unexpected parallel dependency identity: {key}")
    changed = []
    for key in sorted(a):
        old,new = a[key],b[key]
        if old == new: continue
        if key[0] not in {"rapier2d","parry2d","forensics-version-035","forensics-version-036"}:
            raise ValueError(f"Unexpected existing package change: {key}")
        if {k:v for k,v in old.items() if k!="dependencies"} != {k:v for k,v in new.items() if k!="dependencies"}:
            raise ValueError(f"Version/source/checksum changed: {key}")
        if sorted(new["dependencies"]) != sorted(old["dependencies"]+["rayon"]):
            raise ValueError(f"Unexpected dependency edge change: {key}")
        changed.append({"name":key[0],"version":key[1],"added_dependency":"rayon"})
    return {"all_existing_versions_sources_checksums_preserved":True,
            "added_registry_packages":manifest["expected_added_registry_packages"],
            "existing_package_edge_changes":changed}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work-dir",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--prepare-only",action="store_true")
    parser.add_argument("--build-timeout",type=int,default=1200)
    parser.add_argument("--run-timeout",type=int,default=30)
    args = parser.parse_args()
    work,output = args.work_dir.resolve(),args.output.resolve()
    for path in (work,output):
        if path == REPO or REPO in path.parents:
            parser.error("Generated output must remain outside the repository")
    if work == output or work in output.parents or output in work.parents:
        parser.error("Use separate work and result directories")
    if work.exists() and any(work.iterdir()):
        parser.error("Use a new or empty work directory")
    manifest = json.loads((HERE/"fixture-manifest.json").read_text())
    if sha(REPO/manifest["frozen_source_path"]) != manifest["frozen_source_sha256"]:
        raise ValueError("Frozen seven-body fixture source changed")
    if sha(BASE/"Cargo.lock") != manifest["baseline_lock_sha256"]:
        raise ValueError("Original dependency graph changed")
    graph_audit = audit_graph(manifest)
    work.mkdir(parents=True,exist_ok=True);output.mkdir(parents=True,exist_ok=True)
    for name in FILES:
        destination = work/name;destination.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(HERE/name,destination)
    generated = work/"src/frozen_fixture.rs"
    generated.write_bytes((REPO/manifest["frozen_source_path"]).read_bytes()+b"\n"+(HERE/"src/fixture_exports.rs").read_bytes())
    env = os.environ.copy()
    env.update(CARGO_TARGET_DIR=str(work/"target"),CARGO_BUILD_JOBS="1",
               CARGO_PROFILE_RELEASE_OPT_LEVEL="0",CARGO_PROFILE_RELEASE_CODEGEN_UNITS="256")
    result = {"schema":1,"mission":"RAPIER-BACKEND-FORENSICS-001",
        "date_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"platform":platform.platform(),
        "state":"prepared","source_sha256":{name:sha(HERE/name) for name in FILES},
        "frozen_fixture":manifest,"generated_fixture_module_sha256":sha(generated),"graph_audit":graph_audit,
        "profile":{"opt_level":0,"codegen_units":256,"cargo_jobs":1,
            "common":"f32,dim2,default block solver,serde-serialize,enhanced-determinism",
            "variable":"parallel feature absent/present; global Rayon capacity 1/4 when present",
            "RUSTFLAGS":env.get("RUSTFLAGS")},
        "scope":"Finite same-version feature-profile snapshot interchange on the recorded host. No four-worker utilization claim, cross-version opaque codec, native/WASM byte exchange or production save guarantee.",
        "processes":{},"feature_graphs":{},"binaries":{},"captures":[],"replays":[]}
    def save():
        (output/"summary.json").write_text(json.dumps(result,indent=2)+"\n")
    def run(command,name,timeout):
        started=time.monotonic();stdout=output/f"{name}.stdout.txt";stderr=output/f"{name}.stderr.txt"
        with stdout.open("wb") as out,stderr.open("wb") as err:
            try:
                code=subprocess.run(command,cwd=work,env=env,stdout=out,stderr=err,timeout=timeout,check=False).returncode
                timed_out=False
            except subprocess.TimeoutExpired:
                code,timed_out=None,True
        result["processes"][name]={"command":command,"returncode":code,"timed_out":timed_out,
            "timeout_seconds":timeout,"elapsed_seconds":time.monotonic()-started,
            "stdout_sha256":sha(stdout),"stderr_sha256":sha(stderr)}
        save();return code==0
    save()
    if args.prepare_only: return 0
    result["rustc"]=subprocess.check_output(["rustc","-Vv"],env=env,text=True).strip()
    if not result["rustc"].startswith("rustc 1.100.1 "):
        raise ValueError("Use the campaign's pinned Rust 1.100.1")
    binaries={}
    for label,flags,profiles in [("sequential",[],["sequential"]),("parallel",FEATURES,["parallel-1","parallel-4"])]:
        name=f"metadata-{label}"
        if not run(["cargo","metadata","--locked","--format-version","1"]+flags,name,120):return 1
        metadata=json.loads((output/f"{name}.stdout.txt").read_text())
        packages={p["id"]:p for p in metadata["packages"]}
        nodes=[]
        for node in metadata["resolve"]["nodes"]:
            p=packages[node["id"]]
            nodes.append({"name":p["name"],"version":p["version"],"source":p["source"],"features":node["features"]})
        nodes.sort(key=lambda p:(p["name"],p["version"]))
        for node in nodes:
            if node["name"] in {"rapier2d","parry2d"}:
                if ("parallel" in node["features"]) != (label=="parallel"):
                    raise ValueError(f"Unexpected activated core feature profile: {node}")
        result["feature_graphs"][label]=nodes
        result["state"]=f"building-{label}"
        if not run(["cargo","build","--release","--locked","--workspace"]+flags,f"build-{label}",args.build_timeout):return 1
        for version in ("035","036"):
            suffix=".exe" if os.name=="nt" else ""
            binary=work/f"bin/snapshot-feature-{version}-{label}{suffix}"
            binary.parent.mkdir(exist_ok=True)
            shutil.copyfile(work/f"target/release/snapshot-feature-{version}{suffix}",binary)
            binary.chmod(0o755);binaries[(version,label)]=binary
            result["binaries"][f"{version}-{label}"]={"sha256":sha(binary),"bytes":binary.stat().st_size}
            for profile in profiles:
                directory=output/f"captures/{version}-{profile}"
                name=f"capture-{version}-{profile}"
                if run([str(binary),"capture",profile,str(directory)],name,args.run_timeout):
                    result["captures"].append({"version":version,"profile":profile,
                        "report":json.loads((directory/"capture.json").read_text()),
                        "files":{p.name:{"sha256":sha(p),"bytes":p.stat().st_size} for p in directory.iterdir() if p.is_file()}})
                save()
    for version in ("035","036"):
        for producer in PROFILES:
            directory=output/f"captures/{version}-{producer}"
            if not (directory/"capture.json").is_file():continue
            for consumer in PROFILES:
                binary=binaries[(version,"sequential" if consumer=="sequential" else "parallel")]
                name=f"replay-{version}-{producer}-to-{consumer}"
                path=output/f"{name}.json"
                if run([str(binary),"replay",consumer,str(directory),str(path)],name,args.run_timeout):
                    result["replays"].append({"version":version,"producer":producer,"consumer":consumer,
                        "report_sha256":sha(path),"report":json.loads(path.read_text())})
                save()
    if sha(work/"Cargo.lock") != sha(HERE/"Cargo.lock"):
        raise ValueError("Locked dependency graph changed during execution")
    shutil.copyfile(work/"Cargo.lock",output/"Cargo.lock")
    result["all_processes_completed"]=all(p["returncode"]==0 for p in result["processes"].values())
    result["all_specimens_completed"]=len(result["captures"])==6 and len(result["replays"])==18
    result["all_replays_exact"]=result["all_specimens_completed"] and all(
        r["report"].get("decode_ok") and r["report"].get("immediate_serialized_bytes_equal")
        and r["report"].get("initial_body_observations_equal")
        and r["report"].get("first_body_difference_step") is None
        and r["report"].get("first_serialized_difference_step") is None for r in result["replays"])
    result["state"]="complete";save()
    print(json.dumps({k:result[k] for k in ("all_processes_completed","all_specimens_completed","all_replays_exact")}))
    return 0 if result["all_processes_completed"] and result["all_specimens_completed"] else 1

if __name__=="__main__":
    raise SystemExit(main())
