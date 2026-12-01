#!/usr/bin/env python3
"""Stage a self-contained lab project with the selected existing Rapier runtime."""
import argparse, hashlib, json, os, shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--tests-only",action="store_true",help="Stage only the finite test apparatus, without a graphical entry scene")
    ap.add_argument("--build",type=Path,default=ROOT/"build/airframe-lab")
    ap.add_argument("--output",type=Path,default=ROOT/"build/airframe-lab/project")
    args=ap.parse_args()
    build=args.build.resolve()
    out=args.output.resolve()
    if out==ROOT or not out.is_relative_to(ROOT/"build"):
        raise SystemExit("Stage output must be an owned child of repository build/")
    receipt=json.loads((build/"build-receipt.json").read_text())
    for rel,expected in receipt["source_hashes"].items():
        if sha(ROOT/rel)!=expected:
            raise SystemExit("Stale native receipt: "+rel)
    binary=build/receipt["binary"]
    if sha(binary)!=receipt["binary_sha256"]:
        raise SystemExit("Stale native artifact")
    target="windows" if os.name=="nt" else "linux"
    rapier=ROOT/"godot/addons/godot-rapier2d"
    provenance=json.loads((rapier/("runtime-provenance."+target+".json")).read_text())
    runtime=ROOT/provenance["artifact"]
    if not runtime.is_file() or runtime.stat().st_size!=provenance["size"] or sha(runtime)!=provenance["sha256"]:
        raise SystemExit("Selected Rapier artifact is not materialized or differs from existing provenance")
    if out.exists():
        shutil.rmtree(out)
    (out/"addons/airframe_lab").mkdir(parents=True)
    (out/"addons/godot-rapier2d/bin").mkdir(parents=True)
    settings=(ROOT/"tools/airframe_lab/project/project.godot").read_text()
    if args.tests_only:
        settings=settings.replace('run/main_scene="res://airframe_lab.tscn"\n', "")
    (out/"project.godot").write_text(settings)
    shutil.copy2(ROOT/"tools/airframe_lab/project/airframe_lab.gdextension",out/"addons/airframe_lab/airframe_lab.gdextension")
    shutil.copy2(binary,out/"addons/airframe_lab"/binary.name)
    if not args.tests_only:
        shutil.copy2(ROOT/"godot/airframe_lab.tscn",out/"airframe_lab.tscn")
    for directory in ["scripts/airframe_lab","tests/airframe_lab"]:
        shutil.copytree(ROOT/"godot"/directory,out/directory)
    for name in ["godot-rapier2d.gdextension","LICENSE","THIRDPARTY.txt","plugin.info.cfg","runtime-provenance."+target+".json"]:
        shutil.copy2(rapier/name,out/"addons/godot-rapier2d"/name)
    shutil.copy2(runtime,out/"addons/godot-rapier2d/bin"/runtime.name)
    (out/".godot").mkdir()
    (out/".godot/extension_list.cfg").write_text("res://addons/godot-rapier2d/godot-rapier2d.gdextension\nres://addons/airframe_lab/airframe_lab.gdextension\n")
    files={p.relative_to(out).as_posix():sha(p) for p in sorted(out.rglob("*")) if p.is_file()}
    result=dict(schema=1,status="staged",tests_only=args.tests_only,native=receipt,rapier=provenance,files=files,scope="isolated research evaluator; no production extension or default changes")
    (out/"stage-receipt.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(dict(status="staged",path=str(out),files=len(files),native_sha256=receipt["binary_sha256"],rapier_sha256=provenance["sha256"])))
if __name__=="__main__": main()
