#!/usr/bin/env python3
"""Read authenticated failed application evidence without executing CyberSand."""
from __future__ import annotations
import argparse, hashlib, json, tempfile, zipfile
from pathlib import Path
from read_retained_evidence import acquire, require, write
ARTIFACT=("water-application",16485171874,10600402,"5574ab430d114ca217f29ce27927d60278cc10416dd24aac78290ce3c8975aa9")
SOURCE="8eed45faa2033888e109a1a907e84950cec386f6"
def bounded(value, depth=0):
    if isinstance(value,dict):
        return {k:bounded(v,depth+1) for k,v in value.items()}
    if isinstance(value,list):
        if len(value)>40:
            return {"retained_in_raw":True,"array_length":len(value),"first":bounded(value[0],depth+1) if value else None,"last":bounded(value[-1],depth+1) if value else None}
        return [bounded(x,depth+1) for x in value]
    if isinstance(value,str) and len(value)>2500:
        return {"retained_in_raw":True,"string_length":len(value),"start":value[:600],"end":value[-600:]}
    return value
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--output",type=Path,required=True)
    args=ap.parse_args()
    args.output.mkdir(parents=True,exist_ok=False)
    report={"schema":"cybersand007.water-application-failure-readback.v1","status":"running","source":SOURCE,"artifact":ARTIFACT[1],"artifact_sha256":ARTIFACT[3],"application_executed":False,"source_modified":False,"physical_gpu_acceptance":False,"original_application_status":"failed","json":[],"errors":[]}
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand007-failed-app-") as tmp:
            archive=Path(tmp)/"original.zip"
            acquire(ARTIFACT,archive)
            with zipfile.ZipFile(archive) as z:
                names=z.namelist()
                require(len(names)==len(set(names)) and z.testzip() is None,"ZIP integrity")
                controls=0
                cells=0
                for name in names:
                    if not name.endswith(".json"): continue
                    raw=z.read(name)
                    value=json.loads(raw.decode("utf-8-sig"))
                    index=len(report["json"])
                    target="raw-%03d.json"%index
                    (args.output/target).write_bytes(raw)
                    row={"member":name,"copy":target,"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),"schema":value.get("schema") if isinstance(value,dict) else None}
                    report["json"].append(row)
                    if not isinstance(value,dict): continue
                    if value.get("schema")=="cybersand007.water-transition-application-controls.v1":
                        require(value.get("source")==SOURCE and value.get("status")=="failed","Unexpected application receipt")
                        controls+=1
                        keys=("schema","source","source_tree","compiled_source","native_sha256","status","errors","source_runtime_unchanged","original_tests_unchanged","original_watchdogs_unchanged","cases","originals","readback","waterlab","native_build_in_consumer","accepted_runtime_publication")
                        out={k:value[k] for k in keys if k in value}
                        out["all_top_level_keys"]=list(value)
                        print("WATER_APP_CONTROL",json.dumps(bounded(out),allow_nan=False),flush=True)
                    if value.get("schema")=="cybersand.performance-purge007.gameplay.v1":
                        require(value.get("source")==SOURCE,"Unexpected gameplay source")
                        cells+=1
                        out={k:v for k,v in value.items() if k not in ("frames","uploads","timed_upload_calls","sampled_frames","snapshots","images")}
                        out["all_top_level_keys"]=list(value)
                        out["raw_member"]=name
                        out["raw_sha256"]=row["sha256"]
                        out["frame_count"]=len(value.get("frames",[]))
                        print("WATER_APP_OPERANDS",json.dumps(bounded(out),allow_nan=False),flush=True)
                    if any(k in name.lower() for k in ("terminal","census","lifecycle","owner")):
                        print("WATER_APP_SIDECAR",json.dumps({"member":name,"value":bounded(value)},allow_nan=False),flush=True)
                require(controls==1 and cells==4,"Expected one application receipt and four gameplay records")
                report.update({"control_receipts":controls,"gameplay_records":cells,"status":"passed"})
    except Exception as error:
        report["status"]="failed"
        report["errors"].append(type(error).__name__+": "+str(error) if not type(error).__module__.startswith("urllib") else type(error).__name__)
    write(args.output/"readback.json",report)
    print("WATER_APP_READBACK",json.dumps(report,allow_nan=False),flush=True)
    return int(report["status"]!="passed")
if __name__=="__main__": raise SystemExit(main())
