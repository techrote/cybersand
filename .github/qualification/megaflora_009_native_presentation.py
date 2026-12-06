#!/usr/bin/env python3
"""Native-only displayed control/C comparison. Preserve old reader and original predicates."""
import argparse, json, os, hashlib, shutil, statistics, subprocess
from pathlib import Path
import megaflora_presentation_008_compare as old

def main():
    p=argparse.ArgumentParser()
    for name in ("checkout","candidate-checkout","apparatus","engine","payload","output"):
        p.add_argument("--"+name,type=Path,required=True)
    p.add_argument("--mode",choices=("abba","pixels"),required=True)
    a=p.parse_args()
    root,candidate,apparatus,engine,payload,out=(getattr(a,n).resolve() for n in ("checkout","candidate_checkout","apparatus","engine","payload","output"))
    out.mkdir(parents=True,exist_ok=False)
    request_path=apparatus/".github/megaflora-009-native-presentation.json"
    request=json.loads(request_path.read_text())
    previous=json.loads((apparatus/".github/megaflora-008-presentation.json").read_text())
    require=old.require
    sha=old.digest
    control_source, control_sha=old.SOURCE,old.NATIVE
    require(request["control_source"]==control_source and request["order"]==list(old.ORDER) and request["semantic_ticks"]==4096 and request["deadline_seconds"]==1200 and request["process_cap_seconds"]==2400 and request["certificate_flag"]==0,"registered native-only population changed")
    require(request["post_reopen_ticks"]==128 and request["post_reopen_watchdog_seconds"]==120,"post-reopen contract changed")
    head=lambda path: subprocess.check_output(["git","rev-parse","HEAD"],cwd=path,text=True).strip()
    require(head(root)==control_source and head(candidate)==request["candidate_producer"],"source checkout differs")
    for ref, paths in ((request["candidate_product"],["native","godot","examples","materials"]),(control_source,["godot","examples","materials"])):
        subprocess.run(["git","diff","--exit-code",ref,"HEAD","--",*paths],cwd=candidate,check=True)
    require(sha(engine)==old.ENGINE and sha(payload/"Godot_v4.7-stable_win64.exe")==old.ENGINE_EXECUTED,"engine changed")
    require(sha(payload/"candidate-manifest.json")==previous["sealed_payload"]["manifest_sha256"],"sealed payload manifest differs")
    require(sha(payload/"godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll")==previous["sealed_payload"]["rapier_sha256"],"Rapier changed")
    relative=Path("godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll")
    control_runtime=payload/relative
    candidate_dir=candidate/"build/renaissance-windows"
    manifest=candidate_dir/"material-audition-candidate.json"
    m=json.loads(manifest.read_text(encoding="utf-8"))
    candidate_runtime=candidate_dir/relative.name
    candidate_sha=sha(candidate_runtime)
    require(sha(control_runtime)==control_sha and candidate_sha==m["native_sha256"] and m["source_commit"]==head(candidate),"native source or bytes differ")
    require(m["source_tree"]==subprocess.check_output(["git","rev-parse","HEAD^{tree}"],cwd=candidate,text=True).strip(),"candidate manifest tree differs")
    for name,expected in previous["frozen_inputs_lf_sha256"].items():
        def lf(path): return hashlib.sha256(path.read_bytes().replace(b"\r\n",b"\n")).hexdigest()
        require(lf(root/name)==lf(candidate/name)==lf(payload/name)==expected,"displayed input differs: "+name)
    # Test helpers must remain the exact versions in the frozen candidate producer.
    for name in ("megaflora_008_app.gd","megaflora_008_witnesses.gd","megaflora_presentation_008_hdr_readback.gd","megaflora_presentation_008_compare.py"):
        rel=Path(".github/qualification")/name
        require((apparatus/rel).read_bytes().replace(b"\r\n",b"\n")== (candidate/rel).read_bytes().replace(b"\r\n",b"\n"),"original observer changed: "+name)
    require(sha(apparatus/previous["lossless_observer"]["apparatus_path"])==previous["lossless_observer"]["sha256"],"lossless observer changed")
    report={"schema":"cybersand.megaflora009.native-presentation-isolation-result.v1","request":request,"request_sha256":sha(request_path),"apparatus_commit":os.environ.get("GITHUB_SHA"),"candidate_manifest_sha256":sha(manifest),"control_native_sha256":control_sha,"candidate_native_sha256":candidate_sha,"engine_sha256":sha(engine),"mode":a.mode,"runs":[],"status":"incomplete","full_eight_scene_portable_consumer_required":True}
    old.write(out/"review.json",report)
    for index,role in enumerate(("pixels",) if a.mode=="pixels" else old.ORDER):
        is_control=role=="control"
        source,expected,runtime=(control_source,control_sha,control_runtime) if is_control else (head(candidate),candidate_sha,candidate_runtime)
        old.SOURCE,old.NATIVE=source,expected
        label=f"{index:02d}-{role}"
        evidence=out/label
        private=out/("private-"+label)
        evidence.mkdir(); private.mkdir()
        for name in ("godot","examples","materials"):
            shutil.copytree(payload/name,private/name,ignore=shutil.ignore_patterns(".godot"))
        project=private/"godot"
        shutil.copy2(runtime,private/relative)
        require(sha(private/relative)==expected,"private native copy differs")
        for name in ("megaflora_008_app.gd","megaflora_008_witnesses.gd"):
            target="test_living_landscapes_008_app.gd" if name.endswith("_app.gd") else name
            shutil.copy2(apparatus/".github/qualification"/name,project/"tests"/target)
        profile=private/"profile"; profile.mkdir()
        env=old.clean_environment(profile,1 if role=="pixels" else 0)
        imported=old.run([engine,"--headless","--audio-driver","Dummy","--path",project,"--editor","--import","--quit"],private,env,evidence/"import.log",300)
        require(imported["returncode"]==0,"private import failed")
        flags=[engine,"--audio-driver","Dummy","--rendering-method","gl_compatibility","--rendering-driver","opengl3_angle","--max-fps","30","--path",project]
        if role=="pixels":
            captures=evidence/"pixels"; captures.mkdir()
            env.update(CYBERSAND_SHADER_CAPTURE=str(captures),CYBERSAND_SHADER_NONCE=os.urandom(16).hex())
            result=old.run(flags+["--script","res://tests/test_material_presentation_render.gd"],private,env,evidence/"pixels.log",1200)
            require(result["returncode"]==0,"original actual pixel test failed")
            report["pixels"]=old.review_pixels(evidence/"pixels.log",captures)
            report["pixels"]["execution"]=result
            report["glow"]=old.glow_proof(root,apparatus,project,private,evidence,flags,env)
        else:
            env.update(MEGAFLORA_007_SCENE=old.SCENE,MEGAFLORA_APP_EVIDENCE_DIR=str(evidence))
            result=old.run(flags+["--script","res://tests/test_living_landscapes_008_app.gd"],private,env,evidence/"application.log",2400)
            require(result["returncode"]==0,"full functional displayed Valley failed")
            readback=evidence/"megaflora-app-readback.json"
            window=old.review_window(json.loads(readback.read_text()))
            report["runs"].append({"role":role,"order":index,"source_commit":source,"native_sha256":expected,"certificate_enabled":False,"execution":result,"window":window,"readback_sha256":sha(readback)})
        require(sha(private/relative)==expected and sha(control_runtime)==control_sha and sha(candidate_runtime)==candidate_sha and sha(engine)==old.ENGINE,"runtime or engine changed")
        old.write(out/"review.json",report)
        shutil.rmtree(private)
    if a.mode=="pixels":
        report["status"]="passed"
    else:
        controls=[x["window"]["elapsed_seconds"] for x in report["runs"] if x["role"]=="control"]
        candidates=[x["window"]["elapsed_seconds"] for x in report["runs"] if x["role"]=="candidate"]
        require(len(controls)==len(candidates)==2,"complete ABBA missing")
        report["candidate_over_control_elapsed"]=statistics.median(candidates)/statistics.median(controls)
        report["candidate_original_deadlines_passed"]=all(x<=1200 for x in candidates)
        report["control_original_deadlines_passed"]=[x<=1200 for x in controls]
        report["status"]="passed" if report["candidate_original_deadlines_passed"] and report["candidate_over_control_elapsed"]<1 else "failed"
    old.write(out/"review.json",report)
    return 0 if report["status"]=="passed" else 1

if __name__=="__main__": raise SystemExit(main())
