#!/usr/bin/env python3
"""Compile exact frozen Registry source, optionally with declared phase clocks."""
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

from native_fixtures import SEED, fixtures
from native_instrumentation import instrument
from run_physics import sha, atomic_json, atomic_bytes, distribution


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output",required=True,type=Path)
    p.add_argument("--compiler",default="g++")
    p.add_argument("--repetitions",type=int,default=31)
    p.add_argument("--instrumented",action="store_true")
    p.add_argument("--sanitize",action="store_true")
    p.add_argument("--fixtures",nargs="+")
    args = p.parse_args()
    if args.output.exists():p.error("output exists; choose a new evidence identity")
    if not 2 <= args.repetitions <= 101:p.error("need2..101 repetitions including one warm-up")
    local = Path(__file__).resolve().parent
    frozen = local / "frozen"
    source_manifest = json.loads((frozen / "manifest.json").read_text())
    for entry in source_manifest["files"]:
        if sha(frozen / entry["path"]) != entry["sha256"]:p.error("frozen source identity mismatch")
    source = (frozen / "native/src/object_shard.cpp").read_text()
    variant = instrument(source) if args.instrumented else source
    args.output.parent.mkdir(parents=True,exist_ok=True)
    raw_dir = args.output.parent / (args.output.stem+"-traces")
    raw_dir.mkdir()
    compiler = subprocess.run([args.compiler,"--version"],check=True,capture_output=True,text=True).stdout
    flags = ["-std=c++20","-O2","-Wall","-Wextra"]
    if args.sanitize:flags = ["-std=c++20","-O1","-g","-fsanitize=address,undefined","-fno-omit-frame-pointer"]
    env = dict(os.environ)
    if args.sanitize:env["ASAN_OPTIONS"] = "detect_leaks=0"
    selected = [f for f in fixtures() if args.fixtures is None or f["id"] in args.fixtures]
    if not selected or (args.fixtures and set(args.fixtures) != {f["id"] for f in selected}):p.error("unknown fixture name")
    snapshot = {str(path.relative_to(local)):path.read_bytes() for path in local.rglob("*")
                if path.is_file() and "__pycache__" not in path.parts and path.suffix in [".py",".cpp",".hpp",".json"]}
    snapshot["generated/object_shard.cpp"] = variant.encode()
    manifest = {name:hashlib.sha256(raw).hexdigest() for name,raw in sorted(snapshot.items())}
    digest = hashlib.sha256(json.dumps(manifest,sort_keys=True).encode()).hexdigest()
    capsule = args.output.parent / ("native-apparatus-"+digest[:20]+".zip")
    if not capsule.exists():
        with zipfile.ZipFile(capsule,"w",zipfile.ZIP_DEFLATED) as archive:
            for name,raw in sorted(snapshot.items()):
                info = zipfile.ZipInfo(name,date_time=(1980,1,1,0,0,0));info.compress_type=zipfile.ZIP_DEFLATED
                archive.writestr(info,raw)
    result = {"schema":"cybersand.rr002.structural.native.v2","started_utc":dt.datetime.now(dt.timezone.utc).isoformat(),
        "complete":False,"ok":False,"evidence_class":"measured_frozen_native_registry_with_synthetic_physics_receipts",
        "source":source_manifest["bridge"],"source_manifest":source_manifest,
        "variant":{"instrumented":args.instrumented,"source_sha256":hashlib.sha256(variant.encode()).hexdigest(),
                   "source_capsule":capsule.name,"capsule_sha256":sha(capsule),"apparatus_manifest":manifest},
        "toolchain":{"compiler":compiler,"flags":flags,"sanitizer_environment":{
            key:env[key] for key in ["ASAN_OPTIONS","UBSAN_OPTIONS","LSAN_OPTIONS"] if key in env}},
        "host":{"platform":platform.platform(),"processor":platform.processor(),"cpu_count":os.cpu_count(),
                "affinity":sorted(os.sched_getaffinity(0)) if hasattr(os,"sched_getaffinity") else None},
        "method":{"seed":SEED,"repetitions":args.repetitions,"warmup_repetitions":1,
                  "phase_columns":["rebuild_cover","connectivity","mass_and_inertia","digests","publication","batch_preflight_cover"],
                  "physics":"synthetic receipt state transitions only; no World, Godot or Rapier",
                  "geometry_timing":"source geometry_ns includes the preflight cover plus subsequent coherent rebuild; mutation_ns covers the cell writes",
                  "sanitizer_scope":"address/undefined only; leak detector explicitly disabled" if args.sanitize else "not a sanitizer run",
                  "allocation_scope":"source reported storage only; not a global malloc/new profiler"},"results":[]}
    atomic_json(args.output,result)
    with tempfile.TemporaryDirectory(prefix="rr002-native-structural-") as directory:
        stage = Path(directory)
        cpp = stage / "object_shard.cpp";cpp.write_text(variant)
        binary = stage / "native_geometry_probe"
        command = [args.compiler,*flags,"-I",str(frozen/"native/include"),"-I",str(local),
                   str(cpp),str(local/"native_geometry_probe.cpp"),"-o",str(binary)]
        build = subprocess.run(command,capture_output=True,text=True,timeout=120)
        result["build"] = {"command":command,"returncode":build.returncode,"stdout":build.stdout,"stderr":build.stderr}
        if build.returncode == 0:
            result["binary_sha256"] = sha(binary)
            for f in selected:
                inp = stage / "fixture.txt"
                inp.write_text(f'{f["width"]} {f["height"]}\n' + "\n".join("".join("1" if v else "0" for v in row) for row in f["mask"])
                    +f'\n{len(f["erases"])}\n'+" ".join(map(str,f["erases"]))+"\n")
                command = [str(binary),str(inp),str(f["shape_cap"]),str(f["max_area"]),str(f["max_shards"]),
                           str(args.repetitions),"instrumented" if args.instrumented else "control"]
                done = subprocess.run(command,capture_output=True,text=True,timeout=120,env=env)
                rows = [json.loads(line) for line in done.stdout.splitlines() if line.startswith("{")]
                payload = {"fixture":f,"returncode":done.returncode,"stdout":done.stdout,"stderr":done.stderr,"rows":rows}
                archive = raw_dir / (f["id"]+".json.gz")
                atomic_bytes(archive,gzip.compress(json.dumps(payload,separators=(",",":")).encode(),mtime=0))
                measured = rows[1:]
                summary = {"initial_outcome":rows[0]["initial_outcome"] if rows else None}
                for key in ["preparation_ns","initial_geometry_ns","clean256_ns","batch_ns","source_mutation_ns",
                            "source_geometry_ns","sequential_ns","registry_retained_bytes","shard_retained_bytes"]:
                    if measured and key in measured[0]:summary[key]=distribution([row[key] for row in measured])
                for key in ["initial_phase_ns","batch_phase_ns"]:
                    if measured and key in measured[0]:summary[key]=[distribution([row[key][i] for row in measured]) for i in range(6)]
                if rows and "before" in rows[0]:
                    summary.update({key:rows[0][key] for key in ["before","after","retained_rectangles","batch_outcome",
                                                               "sequential_outcome","sequential_completed","sequential_equivalent_work"]})
                cover_matches = True
                if "expected_cover" in f and rows:
                    cover_matches = rows[0].get("before",{}).get("rectangles") == f["expected_cover"] and rows[0].get("after",{}).get("rectangles") == f["expected_changed_cover"]
                record = {"id":f["id"],"fixture":{k:v for k,v in f.items() if k not in ["mask","expected_cover","expected_changed_cover"]},
                    "returncode":done.returncode,"rows":len(rows),"trace_file":str(archive.relative_to(args.output.parent)),
                    "trace_sha256":sha(archive),"stderr":done.stderr,"summary":summary,"python_native_cover_agreement":cover_matches,
                    "ok":done.returncode==0 and len(rows)==args.repetitions and all(row["ok"] for row in rows) and cover_matches}
                result["results"].append(record);atomic_json(args.output,result)
                print(json.dumps({"fixture":f["id"],"ok":record["ok"],"outcome":summary["initial_outcome"]}),flush=True)
    result["finished_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
    result["complete"] = True
    result["ok"] = bool(result["results"]) and all(r["ok"] for r in result["results"])
    atomic_json(args.output,result)
    print(json.dumps({"output":str(args.output),"ok":result["ok"],"fixtures":len(result["results"])}))
    return 0 if result["ok"] else 1


if __name__ == "__main__":raise SystemExit(main())
