#!/usr/bin/env python3
"""Build isolated 2D corrective arms over the already qualified M0 source lineage."""
from __future__ import annotations
import argparse
import difflib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tomllib

HERE = Path(__file__).resolve().parent
M0 = HERE.parent / "rapier-0361-migration-lab-001"
sys.path.insert(0,str(M0))
from build import ROOT, LOCK, UP, PLATFORM, acquire_godot, blob, digest, require, save, run, output, prepare_core, prepare_lock, replace_once

PLAN = json.loads((HERE/"corrections.json").read_text(encoding="utf-8"))
FEATURES = "serde-serialize,parallel,single-dim2,api-custom,register-docs"

def patch_sources(addon, core, variant, evidence):
    records=[]
    for spec in PLAN["patches"]:
        if spec["name"] not in PLAN["variants"][variant]:
            continue
        path={"addon":addon,"core":core}[spec["root"]]/spec["path"]
        before=path.read_text(encoding="utf-8")
        require(blob(before)==spec["base_blob"],"Wrong upstream source: "+spec["path"])
        after=before
        for replacement in spec["replacements"]:
            after=replace_once(after,replacement["before"],replacement["after"])
        path.write_text(after,encoding="utf-8",newline="\n")
        diff=evidence/(spec["name"]+".diff")
        diff.write_text("".join(difflib.unified_diff(before.splitlines(True),after.splitlines(True),
            fromfile="a/"+spec["path"],tofile="b/"+spec["path"])),encoding="utf-8",newline="\n")
        records.append({"name":spec["name"],"root":spec["root"],"path":spec["path"],
              "before_blob":blob(before),"after_blob":blob(after),"after_sha256":digest(path),"diff_sha256":digest(diff)})
    require({r["name"] for r in records}==set(PLAN["variants"][variant]),"Wrong corrective arm")
    return records

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--variant",choices=tuple(PLAN["variants"]),required=True)
    p.add_argument("--work",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    a=p.parse_args()
    work,out=a.work.resolve(),a.output.resolve()
    work.mkdir(parents=True,exist_ok=False);out.mkdir(parents=True,exist_ok=False)
    receipt={"schema":1,"disposition":"experimental-draft-hold","variant":a.variant,"status":"incomplete",
       "source":output(["git","rev-parse","HEAD"],ROOT),"source_tree":output(["git","rev-parse","HEAD^{tree}"],ROOT),
       "platform":PLATFORM,"base_runtime_source":PLAN["base_runtime_source"],"upstream":UP,"features":FEATURES.split(","),
       "inputs":{"m0":{f.name:digest(f) for f in M0.iterdir() if f.is_file()},
                 "corrective":{f.name:digest(f) for f in HERE.iterdir() if f.is_file()}}}
    dest=out/"build-receipt.json"
    save(dest,receipt)
    try:
        godot=acquire_godot(work)
        addon=work/"addon"
        run(["git","init",addon],work)
        run(["git","config","core.autocrlf","false"],addon)
        run(["git","remote","add","origin",UP["repository"]],addon)
        run(["git","fetch","--depth=1","origin",UP["commit"]],addon)
        run(["git","checkout","--detach","FETCH_HEAD"],addon)
        require(output(["git","rev-parse","HEAD"],addon)==UP["commit"],"Wrong addon commit")
        core,m0_changes=prepare_core(work,addon,out)
        receipt["m0_patches"]=m0_changes
        receipt["corrections"]=patch_sources(addon,core,a.variant,out)
        resolved=prepare_lock(addon,core)
        env=dict(os.environ,GDRUST_GODOT_BIN=str(godot),CARGO_BUILD_JOBS="2",CARGO_INCREMENTAL="0")
        toolchain="+"+LOCK["toolchain"]["rust"]
        receipt["rustc"]=output(["rustc",toolchain,"-Vv"],addon)
        receipt["godot"]=output([godot,"--version"],work)
        save(dest,receipt)
        run(["cargo",toolchain,"fetch","--locked"],addon,env)
        (out/"feature-tree.txt").write_text(output(["cargo",toolchain,"tree","--locked","-e","features",
                                                    "--features",FEATURES],addon,env,180)+"\n",encoding="utf-8")
        harness=work/"join-regression"
        (harness/"src").mkdir(parents=True)
        (harness/"src/lib.rs").write_text((M0/"cooperative-helper.rs").read_text(encoding="utf-8"),encoding="utf-8")
        (harness/"Cargo.toml").write_text('[package]\nname="migration-join-regression"\nversion="0.0.0"\n'
           'edition="2024"\n[features]\ndefault=["parallel"]\nparallel=[]\n[dependencies]\nrayon="=1.12.0"\n',encoding="utf-8")
        run(["cargo",toolchain,"generate-lockfile","--offline"],harness,env)
        allowed=tomllib.loads(resolved)["package"]
        require(all(p in allowed for p in tomllib.loads((harness/"Cargo.lock").read_text())["package"]
                    if "source" in p),"Join harness lock drift")
        with (out/"join-tests.log").open("wb") as log:
            test=subprocess.run(["cargo",toolchain,"test","--locked","--","--nocapture"],
                      cwd=harness,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=300)
        require(test.returncode==0,"Cooperative helper regression failed")
        receipt["join_tests_exit"]=test.returncode
        save(dest,receipt)
        run(["cargo",toolchain,"build","--locked","--release","--no-default-features","--features",FEATURES],addon,env)
        require((addon/"Cargo.lock").read_text(encoding="utf-8")==resolved,"Build changed dependency graph")
        bin=addon/"target/release"/("godot_rapier.dll" if PLATFORM=="windows" else "libgodot_rapier.so")
        shutil.copy2(bin,out/bin.name)
        for name in ("Cargo.lock","Cargo.toml","LICENSE"):
            shutil.copy2(addon/name,out/name)
        receipt.update(status="built-not-qualified",binary=bin.name,binary_sha256=digest(out/bin.name),
                       resolved_lock_sha256=digest(out/"Cargo.lock"),godot_binary=str(godot))
    except BaseException as error:
        receipt.update(status="failed",error=repr(error))
        raise
    finally:
        save(dest,receipt)

if __name__=="__main__":
    main()
