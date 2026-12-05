#!/usr/bin/env python3
"""Matched mounted Strata original gallery. Exact composite and two fresh arms."""
import argparse,json,os,sys
from pathlib import Path
import qualify
from compare import telemetry,quantiles
ROOT=qualify.ROOT
sys.path.insert(0,str(ROOT/"tools"));sys.path.insert(0,str(ROOT/"tools/ci"))
from qualify_strata_worldgen import SCENES,case_environment,metrics
DONOR="3af38ea9635445c4e415fef8acd688859fd26649"
PRESENTATION="561d2161955a3a380e6097c95d0bdbeac33ca3eb"

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--prepared",type=Path,required=True);p.add_argument("--output",type=Path,required=True)
    p.add_argument("--group",type=int,choices=(0,1,2),required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    prepared=json.loads(a.prepared.read_text());source=qualify.git("rev-parse","HEAD").decode().strip()
    engine=Path(prepared["engine_path"])
    if prepared["head"]!=source or qualify.digest(engine)!=prepared["engine_sha256"] or not prepared["cases"]["import"]["passed"]:
        raise RuntimeError("wrong exact-source preparation")
    scenes=SCENES[a.group::3]
    report={"source":source,"strata_parent":DONOR,"presentation":PRESENTATION,"group":a.group,
            "registered_scenes":list(scenes),"scenes":{},"errors":[],"telemetry":[telemetry(out)]}
    def save(): (out/"gallery-comparison.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    cmd=[str(engine),"--audio-driver","Dummy","--rendering-method","gl_compatibility",
         "--rendering-driver","opengl3","--path",str(ROOT/"godot"),"--script","res://tools/qualify_strata_presentation_pair.gd"]
    for scene in scenes:
        case=report["scenes"][scene]={}
        order=("full","compact") if SCENES.index(scene)%2==0 else ("compact","full")
        for mode in order:
            folder=out/scene/mode;folder.mkdir(parents=True)
            env=case_environment(folder/"userdata")
            env.update(CYBERSAND_SOURCE_REVISION=source,CYBERSAND_MATERIAL_PUBLICATION="full",
                       CYBERSAND_RENDER_PENDING_COMPACT="0",CYBERSAND_DEPTH_PUBLICATION="compact" if mode=="compact" else "baseline",
                       CYBERSAND_STRATA_GEOMETRY_CACHE="1" if mode=="compact" else "0")
            arm=case[mode]={}
            for phase in ("install","reopen"):
                evidence=folder/phase/"evidence";evidence.mkdir(parents=True);receipt=evidence/"report.json"
                row=arm[phase]={}
                try:
                    row["process"]=metrics.execute(cmd,folder/phase/"process",
                        dict(env,STRATA_SCENE=scene,STRATA_PHASE=phase,STRATA_EVIDENCE=str(evidence),STRATA_REPORT=str(receipt)),600)
                    if row["process"]["status"]!="passed": raise RuntimeError("actual process failed")
                    x=json.loads(receipt.read_text())
                    if x["source_revision"]!=source or x["scene"]!=scene or x["phase"]!=phase or not x["completed"] or x["failures"]:
                        raise RuntimeError("wrong or incomplete original gallery witness")
                    if set(x["plane_native_hashes"])!={"play","scripted","effects","background"} or not x["framebuffers"]:
                        raise RuntimeError("missing exact native and framebuffer witness")
                    if phase=="install":
                        if [p["profile"] for p in x.get("matched_profiles",[])]!=["classic","diorama"]:
                            raise RuntimeError("missing matched optical windows")
                        if any(len(p["frame_intervals_usec"])!=45 for p in x["matched_profiles"]):
                            raise RuntimeError("incomplete frame interval population")
                        row["optical_frame_quantiles"]={p["profile"]:quantiles(p["frame_intervals_usec"]) for p in x["matched_profiles"]}
                    row["receipt"]=x;row["status"]="passed"
                except Exception as error:
                    row["status"]="failed";report["errors"].append(f"{scene}/{mode}/{phase}: {error}")
                report["telemetry"].append(telemetry(out));save()
                if row["status"]!="passed":break
        try:
            for mode in ("full","compact"):
                first=case[mode]["install"]["receipt"];second=case[mode]["reopen"]["receipt"]
                if first["process_id"]==second["process_id"] or first["plane_native_hashes"]!=second["plane_native_hashes"]:
                    raise RuntimeError("fresh reopen changes native bytes")
                if first["save"]["sha256"]!=second["save"]["sha256"]: raise RuntimeError("fresh reopen changes authored save")
            for phase in ("install","reopen"):
                full=case["full"][phase]["receipt"];compact=case["compact"][phase]["receipt"]
                if full["plane_native_hashes"]!=compact["plane_native_hashes"] or full["rendering_adapter"]!=compact["rendering_adapter"]:
                    raise RuntimeError("matched native or renderer identity differs")
                if phase=="install":
                    for f,c in zip(full["matched_profiles"],compact["matched_profiles"],strict=True):
                        if f["profile"]!=c["profile"] or f["camera"]!=c["camera"] or f["plane_native_hashes"]!=c["plane_native_hashes"]:
                            raise RuntimeError("matched profile/camera/native state differs")
            case["status"]="passed"
        except Exception as error:
            case["status"]="failed";report["errors"].append(f"{scene}: {error}")
        save()
    print(json.dumps({"source":source,"group":a.group,"scenes":{k:v.get("status") for k,v in report["scenes"].items()},"errors":report["errors"]}),flush=True)
    return int(bool(report["errors"]))
if __name__=="__main__":sys.exit(main())
