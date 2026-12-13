#!/usr/bin/env python3
"""Compile current ObjectShard value interfaces against current and #961 metadata.

The overlay is isolated in the output directory. No production material source
is replaced, and this receipt grants no combined-World physics qualification.
"""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
DONOR="314b2a2e54d49d75c189fbb5701ff5dabdc65fc8"
METADATA=("material.hpp","material_capabilities.hpp","liquid_policy_catalogue.hpp")

def sha(raw):return hashlib.sha256(raw).hexdigest()
def git(*args):return subprocess.check_output(["git","-C",str(ROOT),*args])

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--compiler",default="g++")
    args=parser.parse_args();out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    source=git("rev-parse","HEAD").decode().strip()
    tree=git("rev-parse","HEAD^{tree}").decode().strip()
    donor_tree=git("rev-parse",DONOR+"^{tree}").decode().strip()
    paths=git("ls-tree","-r","--name-only",source,"--","native/include",
        "tools/objectshard_m5/synthesis_qualification/material_boundary_probe.cpp").decode().splitlines()
    inputs={}
    for relative in paths:
        raw=(ROOT/relative).read_bytes()
        if raw!=git("show",source+":"+relative):raise ValueError("Uncommitted boundary input: "+relative)
        inputs[relative]=sha(raw)
    overlay=out/"cumulative-overlay"/"cybersand";overlay.mkdir(parents=True,exist_ok=True)
    donor_inputs={}
    for name in METADATA:
        relative="native/include/cybersand/"+name;raw=git("show",DONOR+":"+relative)
        (overlay/name).write_bytes(raw);donor_inputs[relative]=sha(raw)
    if "Source schema 5;" not in (overlay/"material_capabilities.hpp").read_text():
        raise ValueError("Expected authenticated schema5 capability metadata")
    probe=ROOT/"tools/objectshard_m5/synthesis_qualification/material_boundary_probe.cpp"
    results={};msvc=Path(args.compiler).name.lower() in ("cl","cl.exe")
    for name,includes in (("current",[ROOT/"native/include"]),
            ("cumulative198",[overlay.parent,ROOT/"native/include"])):
        binary=out/(name+(".exe" if msvc else ""))
        command=([args.compiler,"/nologo","/std:c++20","/EHsc","/O2",
            *["/I"+str(p) for p in includes],str(probe),"/Fe:"+str(binary),"/Fo:"+str(out/(name+".obj"))]
            if msvc else [args.compiler,"-std=c++20","-O2","-pthread",
                *["-I"+str(p) for p in includes],str(probe),"-o",str(binary)])
        compiled=subprocess.run(command,capture_output=True,timeout=180)
        log=compiled.stdout+compiled.stderr;(out/(name+".compiler.log")).write_bytes(log)
        if compiled.returncode:raise RuntimeError(name+" compile failed; see retained compiler log")
        execution=subprocess.run([str(binary)],capture_output=True,timeout=60)
        (out/(name+".execution.log")).write_bytes(execution.stdout+execution.stderr)
        result=json.loads(execution.stdout);result["binary_sha256"]=sha(binary.read_bytes())
        result["compiler_log_sha256"]=sha(log)
        if execution.returncode or not result.get("ok"):raise RuntimeError(name+" boundary checks failed")
        results[name]=result
    current=results["current"];cumulative=results["cumulative198"]
    prefix_equal=current["descriptors"]==cumulative["descriptors"][:len(current["descriptors"])]
    ok=(current["descriptor_slots"]==132 and cumulative["descriptor_slots"]==198 and prefix_equal
        and current["structural_materials"]==cumulative["structural_materials"]==14
        and current["compact_materials"]==cumulative["compact_materials"]==1)
    receipt={"schema":"cybersand.objectshard004.cumulative-material-boundary.v1","ok":ok,
        "source":source,"tree":tree,"donor_source":DONOR,"donor_tree":donor_tree,
        "inputs":inputs,"donor_inputs":donor_inputs,"existing_id_name_validity_preserved":prefix_equal,
        "results":results,"compiler":args.compiler,
        "scope":"Compiled current storage and eligibility interfaces with isolated authenticated metadata. "
            "No cumulative World runtime, chemistry, material expansion or physical equivalence admission."}
    (out/"qualification.json").write_text(json.dumps(receipt,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"ok":ok,"current_slots":current["descriptor_slots"],
        "cumulative_slots":cumulative["descriptor_slots"],"checks":sum(r["checks"] for r in results.values()),
        "existing_ids_preserved":prefix_equal,"source":source},sort_keys=True))
    if not ok:raise SystemExit(1)

if __name__=="__main__":main()
