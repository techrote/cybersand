#!/usr/bin/env python3
"""Supplemental owner-entrypoint/UI checks; never replace ordinary launch or admission."""
import argparse,json,os,pathlib,shutil,sys
from windows_recovery import batch_command,read_json,run_owned,sha,write_json,validate_ready
HERE=pathlib.Path(__file__).resolve().parent
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--water-only",action="store_true",help="Reuse prior benchmark results; import via ordinary launcher then check only Water Lab navigation")
    args=parser.parse_args()
    output=pathlib.Path("build/windows-recovery").resolve()
    extracted=output/"extracted"
    manifest=read_json(extracted/"PACKAGE.json")
    if read_json(output/"receipts/B-integrity.json")["status"]!="PASS":raise ValueError("Product integrity must pass first")
    if manifest["arm"]!="selected-007" or manifest["source_commit"]!="cb372da107f94e37d151ad29543889fec035fc38":raise ValueError("Wrong selected product")
    receipts=output/"receipts/supplemental";receipts.mkdir()
    report={"schema":"cybersand.windows-recovery.supplemental.v1","source":manifest["source_commit"],"tree":manifest["source_tree"],"benchmark":[],"water_controls":{"status":"NOT RUN"},"physical_acceptance":False,"original_gate_acceptance":False,"merge_authorized":False}
    report["scope"]="Water UI only; benchmark results retained from run48688432479" if args.water_only else "Benchmark owner routes and Water UI"
    if args.water_only:
        folder=receipts/"ordinary-preparation";folder.mkdir()
        preparation=run_owned(batch_command(extracted,"000PLAY.bat","-Smoke","-Workers","1"),extracted,folder/"ordinary-play.log",300)
        report["ordinary_preparation"]=preparation
        write_json(receipts/"supplemental-execution.json",report)
        print("ORDINARY_PREPARATION",json.dumps(preparation),flush=True)
        if preparation["status"]!="PASS":raise ValueError("Original ordinary import/launch preparation failed")
        ready=read_json(extracted/"logs/ordinary-play-ready.json")
        validate_ready(ready,manifest["source_commit"])
        write_json(folder/"original-readiness.json",ready)
    for profile in (() if args.water_only else ("candidate","literal","render-union")):
        folder=receipts/profile;folder.mkdir()
        existing=set((extracted/"results").glob("*/"))
        row={"profile":profile,"fixture":"water","workers":1,"seconds":10,"status":"FAIL"}
        try:
            row["process"]=run_owned(batch_command(extracted,"002BENCHMARK.bat","-Profile",profile,"-Fixture","water","-View","source-default","-Workers","1","-Seconds","10","-Repetitions","1"),extracted,folder/"benchmark.log",240)
            if row["process"]["status"]!="PASS":raise ValueError("Actual supplemental benchmark launcher failed")
            campaigns=set((extracted/"results").glob("*/"))-existing
            if len(campaigns)!=1:raise ValueError("Expected exactly one new campaign")
            campaign=campaigns.pop()
            raw=list(campaign.glob("*/gameplay.json"))
            summaries=list(campaign.glob("*/summary.json"))
            if len(raw)!=1 or len(summaries)!=1:raise ValueError("Incomplete supplemental result")
            observation=read_json(raw[0]);summary=read_json(summaries[0])
            if observation.get("ok") is not True or observation.get("source")!=manifest["source_commit"] or observation.get("native_sha256")!=manifest["runtime"]["native"]["sha256"]:raise ValueError("Supplemental application identity mismatch")
            row.update(status="PASS",summary=summary,raw_sha256=sha(raw[0]),campaign=campaign.name)
            shutil.copytree(campaign,folder/"raw-campaign")
        except Exception as e:row["error"]=type(e).__name__+": "+str(e)
        report["benchmark"].append(row)
        write_json(receipts/"supplemental-execution.json",report)
        print("SUPPLEMENTAL_CASE",json.dumps(row),flush=True)
    folder=receipts/"water-controls";folder.mkdir()
    for key in list(os.environ):
        if key.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_")):del os.environ[key]
    profiles=read_json(extracted/"profiles.json")
    selected=[p for p in profiles if p["name"]=="candidate"]
    if len(selected)!=1:raise ValueError("Unique candidate missing")
    os.environ.update({k:str(v) for k,v in selected[0]["environment"].items()})
    os.environ.update(CYBERSAND_SOURCE_REVISION=manifest["source_commit"],CYBERSAND_007_ARM="selected-007",CYBERSAND_007_PROFILE="candidate",CYBERSAND_007_WATER_UI_OUTPUT=str(folder),GODOT_SILENCE_ROOT_WARNING="1",APPDATA=str(extracted/"user-data/AppData"),LOCALAPPDATA=str(extracted/"user-data/LocalAppData"))
    command=[str(extracted/"Godot_v4.7-stable_win64_console.exe"),"--audio-driver","Dummy","--path",str(extracted/"godot"),"--rendering-method","gl_compatibility","--rendering-driver","opengl3_angle","--resolution","1920x1080","--script",str(HERE/"water_ui_smoke.gd"),"--","--workbench"]
    row={"status":"FAIL","scope":"Actual Water Lab availability/navigation only; no solver Apply, pointer-device or physical acceptance"}
    try:
        row["process"]=run_owned(command,extracted,folder/"process.log",180)
        result=read_json(folder/"water-controls.json")
        row["result"]=result
        if row["process"]["status"]!="PASS":raise ValueError("Water UI helper process failed")
        if result.get("ok") is not True or result.get("source")!=manifest["source_commit"]:raise ValueError("Water controls witness failed")
        row.update(status="PASS",result=result)
    except Exception as e:row["error"]=type(e).__name__+": "+str(e)
    changed=[name for name,digest in manifest["files_sha256"].items() if sha(extracted/name)!=digest]
    row["post_run_immutable_inputs"]={"status":"PASS" if not changed else "FAIL","files":len(manifest["files_sha256"]),"changed":changed}
    if changed:
        row["status"]="FAIL"
        row["error"]="Immutable product changed during supplemental execution"
    report["water_controls"]=row
    report["status"]="PASS" if all(r["status"]=="PASS" for r in report["benchmark"]) and row["status"]=="PASS" else "FAIL"
    write_json(receipts/"supplemental-execution.json",report)
    print("WATER_CONTROLS",json.dumps(row),flush=True)
    print("SUPPLEMENTAL_RESULT",report["status"],flush=True)
    return 0 if report["status"]=="PASS" else 1
if __name__=="__main__":sys.exit(main())
