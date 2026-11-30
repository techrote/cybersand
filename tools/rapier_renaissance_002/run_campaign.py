#!/usr/bin/env python3
"""Execute an explicitly ordered, bounded set of research application runs."""
from __future__ import annotations
import argparse, hashlib, json, re, subprocess, sys
from pathlib import Path

def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument("--godot",type=Path,required=True);p.add_argument("--out",type=Path,required=True)
 p.add_argument("--request",type=Path,required=True);p.add_argument("--render",action="store_true")
 p.add_argument("--project",type=Path);p.add_argument("--load-note",default="GitHub-hosted or shared-host research; not owner hardware.")
 a=p.parse_args();request=json.loads(a.request.read_text())
 cases=request["cases"]
 if not 1<=len(cases)<=60:raise ValueError("Campaign must contain1..60 explicit cases")
 out=a.out.resolve();out.mkdir(parents=True,exist_ok=False)
 (out/"request.json").write_bytes(a.request.read_bytes())
 script=Path(__file__).with_name("run_application.py")
 fixtures=Path(__file__).parent/"fixtures/application"
 records=[]
 for index,case in enumerate(cases):
  fixture=case["fixture"]
  if not re.fullmatch(r"app-[a-z0-9-]+",fixture):raise ValueError("Invalid fixture identifier")
  config=json.loads((fixtures/(fixture+".json")).read_text())
  overrides=case.get("overrides",{})
  if set(overrides)-{"native_workers","warmup_steps","measurement_steps","detailed","body_trace_limit","max_fps","lifecycle","pilot","physics_callback_hz"}:
   raise ValueError("Unrecognized research override")
  config.update(overrides);config["campaign_case"]=index;config["variant_label"]=case.get("label",fixture)
  cfg=out/(f"case-{index:02d}-config.json");cfg.write_text(json.dumps(config,indent=2)+"\n")
  run=out/(f"case-{index:02d}-"+fixture)
  cmd=[sys.executable,str(script),"--godot",str(a.godot),"--config",str(cfg),"--out",str(run),"--compact","--load-note",a.load_note]
  if a.project:cmd+=["--project",str(a.project)]
  if a.render:cmd+=["--render"]
  child=subprocess.run(cmd,text=True,capture_output=True)
  record={"case":index,"fixture":fixture,"label":config["variant_label"],"exit_code":child.returncode,
          "runner_stdout":child.stdout,"runner_stderr":child.stderr,"config_sha256":hashlib.sha256(cfg.read_bytes()).hexdigest()}
  for name in ("metadata","summary"):
   file=run/(name+".json")
   if file.exists():record[name]=json.loads(file.read_text())
  records.append(record)
  (out/"campaign.json").write_text(json.dumps({"schema":"rr002-application-campaign-v1","request":request,"runs":records},indent=2)+"\n")
  s=record.get("summary",{})
  print("RR002_CAMPAIGN_CASE "+json.dumps({"case":index,"fixture":fixture,"label":config["variant_label"],
    "exit_code":child.returncode,"physical_steps":s.get("completed_physical_steps"),
    "steps_per_second":s.get("physical_steps_per_second"),"native_tick_ms":s.get("native_tick_ms"),
    "space_step_ms":s.get("space_step_ms"),"sample_age":s.get("applied_sample_age"),
    "failures":s.get("failures",[])}),flush=True)
  if record.get("metadata",{}).get("preflight_failures"):
   print("Remaining cases not attempted after common runtime/source preflight refusal.",flush=True);break
 passed=len(records)==len(cases) and all(r["exit_code"]==0 for r in records)
 print(json.dumps({"passed":passed,"completed_cases":len(records),"requested_cases":len(cases)}))
 return 0 if passed else 1

if __name__=="__main__":raise SystemExit(main())
