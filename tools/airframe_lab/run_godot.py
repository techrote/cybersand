#!/usr/bin/env python3
"""Run actual isolated Godot/Rapier witnesses; retain errors and exact identities."""
import argparse, hashlib, json, os, platform, re, subprocess, time
from pathlib import Path
from types import SimpleNamespace
ROOT=Path(__file__).resolve().parents[2]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def reported_pass(value):
    if not isinstance(value,dict):
        return False
    has_status="status" in value
    has_passed="passed" in value
    return (has_status or has_passed) and (not has_status or value["status"] in ["pass","passed","PASS","ok"]) and (not has_passed or value["passed"] is True) and not value.get("failures",[])
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--engine",type=Path,required=True)
    ap.add_argument("--project",type=Path,default=ROOT/"build/airframe-lab/project")
    ap.add_argument("--output",type=Path,default=ROOT/"build/airframe-lab/godot-results")
    ap.add_argument("--capture",action="store_true")
    ap.add_argument("--suite",choices=["all","native_bridge","session_codec","crash_physics","host_physics"],default="all")
    args=ap.parse_args()
    engine=args.engine.resolve(); project=args.project.resolve(); out=args.output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    stage=json.loads((project/"stage-receipt.json").read_text())
    for rel,digest in stage["files"].items():
        if rel.startswith(".godot/"):
            continue
        if not (project/rel).is_file() or sha(project/rel)!=digest:
            raise SystemExit("Stage identity mismatch: "+rel)
    version=subprocess.check_output([str(engine),"--version"],text=True,timeout=30).strip()
    if version!="4.7.stable.official.5b4e0cb0f":
        raise SystemExit("Pinned engine required: "+version)
    rows=[]
    suites=["native_bridge","session_codec","crash_physics","host_physics"] if args.suite=="all" else [args.suite]
    if args.capture: suites=["capture"]
    for suite in suites:
        if suite=="capture":
            command=[str(engine),"--path",str(project),"--rendering-method","gl_compatibility","--audio-driver","Dummy","--","--capture="+str(out/"evaluator.png")]
        else:
            command=[str(engine),"--headless","--path",str(project),"--script","res://tests/airframe_lab/test_"+suite+".gd"]
        start=time.perf_counter()
        try:
            result=subprocess.run(command,cwd=project,capture_output=True,text=True,timeout=60 if suite=="capture" else 300)
        except subprocess.TimeoutExpired as exc:
            def decoded(value):
                return value if isinstance(value,str) else (value or b"").decode("utf-8",errors="replace")
            result=SimpleNamespace(returncode=124,stdout=decoded(exc.stdout),stderr=decoded(exc.stderr)+"\nERROR: test process exceeded its deadline\n")
        output=result.stdout+result.stderr
        (out/(suite+".log")).write_text(output,encoding="utf-8")
        lines=re.findall(r"^AIRFRAME_[A-Z_]+_RESULT=(.*)$",output,re.M)
        errors=[line for line in output.splitlines() if re.match(r"^(SCRIPT ERROR:|ERROR:|FATAL:)",line.strip())]
        row=dict(suite=suite,command=command,exit_code=result.returncode,seconds=time.perf_counter()-start,errors=errors,status="failed")
        if result.returncode==0 and len(lines)==1 and not errors:
            try:
                row["result"]=json.loads(lines[0],parse_constant=lambda x: (_ for _ in ()).throw(ValueError(x)))
                if reported_pass(row["result"]):
                    row["status"]="passed"
            except (ValueError,AttributeError) as exc: row["error"]=str(exc)
        if suite=="capture" and row["status"]=="passed":
            from PIL import Image
            im=Image.open(out/"evaluator.png").convert("RGB")
            colors=im.getcolors(im.width*im.height)
            if im.size!=(1440,900) or not colors or len(colors)<64:
                row["status"]="failed"; row["error"]="Empty or wrong-size rendered evaluator"
            row["image_sha256"]=sha(out/"evaluator.png")
            if os.environ.get("AIRFRAME_PRINT_PREVIEW")=="1":
                import base64, io
                preview=im.resize((960,600)); buffer=io.BytesIO()
                preview.save(buffer,format="JPEG",quality=82)
                print("AIRFRAME_PREVIEW_JPEG_BASE64="+base64.b64encode(buffer.getvalue()).decode(),flush=True)
        rows.append(row); print(output,flush=True)
    report=dict(schema=1,status="passed" if all(r["status"]=="passed" for r in rows) else "failed",
        engine=version,engine_sha256=sha(engine),platform=platform.platform(),native_sha256=stage["native"]["binary_sha256"],
        source_commit=stage["native"]["source_commit"],stage_receipt_sha256=sha(project/"stage-receipt.json"),suites=rows,
        physical_owner_acceptance=False)
    (out/"results.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print("AIRFRAME_GODOT_CAMPAIGN="+json.dumps(report))
    raise SystemExit(0 if report["status"]=="passed" else 1)
if __name__=="__main__": main()
