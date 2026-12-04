#!/usr/bin/env python3
"""Matched native and standalone Node WASM World specimens; not browser app evidence."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ["native/src/"+p for p in ("world.cpp","material_rules.cpp","scheduler_geometry.cpp","settled_world_discovery.cpp")]
FIXTURE = "tools/web/convergence_world_probe.cpp"

def run(args):
    return subprocess.run([str(x) for x in args],cwd=ROOT,text=True,capture_output=True,check=True,timeout=900)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--profile",choices=("compat","threaded"),required=True)
    p.add_argument("--output",type=Path,required=True)
    args=p.parse_args()
    out={"schema":"cybersand-convergence-world-v1","profile":args.profile,
         "source":run(["git","rev-parse","HEAD"]).stdout.strip(),
         "tree":run(["git","rev-parse","HEAD^{tree}"]).stdout.strip(),
         "fixture_sha256":hashlib.sha256((ROOT/FIXTURE).read_bytes()).hexdigest(),
         "status":"FAIL","executions":[]}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    try:
        with tempfile.TemporaryDirectory() as tmp:
            baseline=None
            targets=["native","sanitized",args.profile] if args.profile=="compat" else ["native",args.profile]
            for target in targets:
                wasm=target in ("compat","threaded")
                cc="em++" if wasm else os.environ.get("CXX","g++")
                binary=Path(tmp)/(target+(".js" if wasm else ""))
                flags=["-std=c++20","-O2","-DCYBERSAND_PHYSICAL_HASH_ORACLE","-I","native/include"]
                if wasm:
                    flags+=["-sENVIRONMENT=node","-sEXIT_RUNTIME=1","-sALLOW_MEMORY_GROWTH=1",
                            "-sINITIAL_MEMORY=67108864","-sMAXIMUM_MEMORY=536870912",
                            "-sSTACK_SIZE=2097152","-fwasm-exceptions","-sWASM_LEGACY_EXCEPTIONS=1"]
                    if target=="threaded":
                        flags+=["-pthread","-sPTHREAD_POOL_SIZE=4"]
                else:
                    flags+=["-pthread"]
                if target=="sanitized":
                    flags+=["-O1","-g","-fno-omit-frame-pointer","-fsanitize=address,undefined","-fno-sanitize-recover=all"]
                cmd=[cc,*flags,*SOURCES,FIXTURE,"-o",binary]
                record={"target":target,"compiler":run([cc,"--version"]).stdout.splitlines()[0],
                        "compile_command":[str(x) for x in cmd],"runs":[]}
                out["executions"].append(record)
                start=time.monotonic()
                result=run(cmd)
                record["compile_seconds"]=time.monotonic()-start
                record["compile_stderr"]=result.stderr
                record["binary_sha256"]=hashlib.sha256(binary.read_bytes()).hexdigest()
                if wasm:
                    record["wasm_sha256"]=hashlib.sha256(binary.with_suffix(".wasm").read_bytes()).hexdigest()
                    record["node"]=run(["node","--version"]).stdout.strip()
                for count in ([1,4] if args.profile=="threaded" else [1]):
                    cmd=["node",binary,str(count)] if wasm else [binary,str(count)]
                    start=time.monotonic()
                    result=run(cmd)
                    rows=result.stdout.splitlines()
                    record["runs"].append({"workers":count,"rows":rows,"stderr":result.stderr,"elapsed_seconds":time.monotonic()-start})
                    if len(rows)!=19 or any(len(row.split(","))!=11 for row in rows):
                        raise ValueError("Incomplete fixed-width World observations")
                    if baseline is None:
                        baseline=rows
                    if rows!=baseline:
                        raise ValueError(f"Canonical World observations differ: {target}, workers={count}")
            out["status"]="PASS"
    except (OSError,ValueError,subprocess.SubprocessError) as exc:
        out["error"]=str(exc)
        if isinstance(exc,subprocess.CalledProcessError):
            out["stdout"]=exc.stdout
            out["stderr"]=exc.stderr
        raise
    finally:
        args.output.write_text(json.dumps(out,indent=2)+"\n",encoding="utf-8")

if __name__=="__main__":
    main()
