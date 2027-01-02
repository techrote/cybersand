#!/usr/bin/env python3
"""Replay original 0.35.2/0.36.1 runtime bytes against unchanged donor oracles."""
from __future__ import annotations
import argparse
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "rapier-0361-migration-lab-001"))
from build import ROOT, LOCK, PLATFORM, acquire_godot, blob, digest, require, save
from compare import stage
sys.path.insert(0, str(HERE.parent / "rapier-0361-qualification-001"))
from qualification import bind, PINS
sys.path.insert(0, str(HERE))
import machinery_diagnostics as machinery

PLAN = json.loads((HERE / "plan.json").read_text(encoding="utf-8"))
ERRORS = re.compile(r"^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:|Parse Error:)|panicked at", re.M)

def execute(godot, project, args, workers, output, name):
    env = dict(os.environ)
    env.pop("GODOT_RAPIER_NUM_THREADS", None)
    if workers:
        env["GODOT_RAPIER_NUM_THREADS"] = str(workers)
    cmd = [str(godot), "--headless", "--path", str(project)] + args
    log = output / "runtime.log"
    record = {"name":name,"command":cmd,"returncode":None,"timed_out":False}
    start=time.monotonic()
    with log.open("wb") as stream:
        child=subprocess.Popen(cmd,env=env,cwd=output,stdout=stream,stderr=subprocess.STDOUT)
        try:
            record["returncode"]=child.wait(timeout=90)
        except subprocess.TimeoutExpired:
            record["timed_out"]=True
            if PLATFORM=="windows":
                subprocess.run(["taskkill","/PID",str(child.pid),"/T","/F"],stdout=stream,stderr=stream,timeout=20,check=False)
            else:
                child.kill()
            record["returncode"]=child.wait(timeout=20)
    text=log.read_text(encoding="utf-8",errors="replace")
    record.update(runtime_errors=ERRORS.findall(text),seconds=time.monotonic()-start,log_sha256=digest(log))
    return record,text

def read_receipt(path):
    if not path.is_file():
        return None
    try:
        result=json.loads(path.read_text(encoding="utf-8"))
        return result if isinstance(result,dict) else None
    except (ValueError,UnicodeError):
        return None

def flight_result(report, process, spec, script_sha, path):
    if not isinstance(report,dict):
        return {"valid":False,"passed":False,"reason":"missing receipt"}
    args={s[2:].split("=",1)[0]:s[2:].split("=",1)[1] if "=" in s else True for s in spec["args"]}
    args["receipt"]=str(path)
    events=report.get("events")
    measure=report.get("measurement")
    valid=(not process["timed_out"] and not process["runtime_errors"]
       and report.get("schema")=="rapier.flight_diagnostics.minimal.v1"
       and report.get("source_sha256")==script_sha and report.get("arguments")==args
       and isinstance(events,list) and isinstance(measure,dict)
       and type(report.get("passed")) is bool and process["returncode"]==(0 if report["passed"] else 1))
    if valid:
        try:
            kind=args["case"]
            steps=sum(e["operation"]=="space_step(1/60); space_flush_queries" for e in events)
            expected_steps=12 if kind=="ccd" else 1+int(kind=="mutation" or "warmup" in args)
            valid=steps==expected_steps
            if kind=="ccd":
                physical=(measure["full_traversal"] is False and measure["contacts"]>0
                      and measure["max_penetration"]<=0.25 and abs(measure["final_velocity_x"])<=1.0)
            else:
                observed=measure["observed"]
                vy=0.2 if kind=="mutation" else 1.0
                omega=0.002 if kind=="mutation" else 0.03
                physical=(abs(observed["velocity"][1]-vy)<=0.0001 and abs(observed["angular_velocity"]-omega)<=0.0001)
            valid=bool(valid and physical==report["passed"])
        except (KeyError,IndexError,TypeError,ValueError):
            valid=False
    return {"valid":bool(valid),"passed":bool(valid and report["passed"]),"measurement":measure}

def state_result(text, process):
    marker="MIGRATION_MECHANICAL_STATE "
    rows=[s[len(marker):] for s in text.splitlines() if s.startswith(marker)]
    if len(rows)!=1:
        return {"valid":False,"passed":False}
    try:
        r=json.loads(rows[0])
        checks=r["checks"]
        expected={"captured_mixed_sleep","restored_projection_0","restored_projection_1",
                  "restored_sleep_0","restored_sleep_1","contact_free_continuation",
                  "sleep_continuation","moving_progress","rebuilt_geometry_query",
                  "restored_wake","pin_anchor_hard_envelope","pin_trajectory_progress","released_joint_motion"}
        valid=(r["schema"]==1 and len(checks)==len(expected) and {x["id"] for x in checks}==expected
               and all(type(x["ok"]) is bool for x in checks) and [x["tick"] for x in r["traces"]]==[30,60,90,120]
               and not process["timed_out"] and not process["runtime_errors"]
               and type(r["ok"]) is bool and r["ok"]==all(x["ok"] for x in checks)
               and process["returncode"]==(0 if r["ok"] else 1))
        return {"valid":bool(valid),"passed":bool(valid and r["ok"]),"report":r}
    except (ValueError,KeyError,IndexError,TypeError):
        return {"valid":False,"passed":False}

def main():
    p=argparse.ArgumentParser()
    for name in ("ordinary","work","output"):
        p.add_argument("--"+name,type=Path,required=True)
    a=p.parse_args()
    out,work=a.output.resolve(),a.work.resolve()
    out.mkdir(parents=True,exist_ok=False)
    work.mkdir(parents=True,exist_ok=False)
    source=subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip()
    receipt={"schema":1,"status":"incomplete","source":source,"build_source":PLAN["build_source"],
             "platform":PLATFORM,"plan_sha256":digest(HERE/"plan.json"),"rows":[]}
    def persist(): save(out/"mechanical-comparison.json",receipt)
    persist()
    require(PINS["build_source"]==PLAN["build_source"] and PINS["run_id"]==PLAN["artifact_run"],"Input lineage drift")
    for name,expected in PLAN["files"].items():
        require(blob((HERE/name).read_text(encoding="utf-8"))==expected,"Donor blob mismatch "+name)
    candidate,_,_=bind(a.ordinary.resolve(),"ordinary")
    control=ROOT/LOCK["control"][PLATFORM]["path"]
    require(digest(control)==LOCK["control"][PLATFORM]["sha256"],"Control binary mismatch")
    engine=acquire_godot(work)
    binaries={"control":control,"candidate":candidate}
    receipt["runtime_sha256"]={k:digest(v) for k,v in binaries.items()}
    receipt["apparatus_sha256"]={p.name:digest(p) for p in HERE.iterdir() if p.is_file()}
    projects={}
    for arm,bin in binaries.items():
        project=stage(work/arm,bin,arm)
        for name in ("machinery_diagnostics.gd","flight_diagnostics_minimal.gd","semantic_reconstruction.gd"):
            shutil.copy2(HERE/name,project/name)
        projects[arm]=project
    catalog={r["id"]:r for r in machinery.catalog()}
    require(set(PLAN["machinery_cases"])<=catalog.keys(),"Unknown donor case")
    # Alternate arm order within repeat. Control addon has no candidate thread setting.
    arms=[("control",0,0),("candidate",1,0),("candidate",4,0),
          ("candidate",4,1),("candidate",1,1),("control",0,1)]
    def append(row):
        receipt["rows"].append(row)
        persist()
        print(row["id"],row["result"],flush=True)
    for case in PLAN["machinery_cases"]:
        request=catalog[case]
        for arm,workers,repeat in arms:
            name=f"{case}-{arm}-{workers}-{repeat}"
            directory=out/"cases"/name
            directory.mkdir(parents=True)
            req=directory/"request.json"; result=directory/"receipt.json"
            save(req,request)
            process,_=execute(engine,projects[arm],["--script","res://machinery_diagnostics.gd","--",
                     "--request="+str(req),"--receipt="+str(result)],workers,directory,name)
            report=read_receipt(result)
            oracle=machinery.evaluate(report,request,process)
            valid=not oracle.get("errors") and isinstance(report,dict)
            # A physical fail remains a fail, independent of baseline or prior reports.
            append({"id":name,"family":"machinery","case":case,"arm":arm,"workers":workers,
                 "repeat":repeat,"expected":request["expected"],"process":process,"oracle":oracle,
                 "receipt_sha256":digest(result) if result.is_file() else None,
                 "valid":valid,"result":oracle["disposition"],"expectation_met":bool(valid and oracle["expectation_met"])})
    for case in PLAN["flight_cases"]:
        for arm,workers,repeat in arms:
            name=f"flight-{case['id']}-{arm}-{workers}-{repeat}"
            directory=out/"cases"/name
            directory.mkdir(parents=True)
            result=directory/"receipt.json"
            process,_=execute(engine,projects[arm],["--script","res://flight_diagnostics_minimal.gd","--",
                    *case["args"],"--receipt="+str(result)],workers,directory,name)
            oracle=flight_result(read_receipt(result),process,case,digest(HERE/"flight_diagnostics_minimal.gd"),result)
            append({"id":name,"family":"flight","case":case["id"],"arm":arm,"workers":workers,"repeat":repeat,
                    "process":process,"oracle":oracle,"expected":case["expect"],
                    "receipt_sha256":digest(result) if result.is_file() else None,
                    "valid":oracle["valid"],"result":"PASS" if oracle["passed"] else "FAIL",
                    "expectation_met":oracle["valid"] and (case["expect"]=="observe" or oracle["passed"])})
    for arm,workers,repeat in arms:
        name=f"semantic-state-{arm}-{workers}-{repeat}"
        directory=out/"cases"/name
        directory.mkdir(parents=True)
        process,text=execute(engine,projects[arm],["--script","res://semantic_reconstruction.gd"],workers,directory,name)
        oracle=state_result(text,process)
        append({"id":name,"family":"semantic-state","case":"reconstruct-and-pin","arm":arm,"workers":workers,
                "repeat":repeat,"process":process,"oracle":oracle,"expected":"pass","valid":oracle["valid"],
                "result":"PASS" if oracle["passed"] else "FAIL","expectation_met":oracle["valid"] and oracle["passed"]})
    expected=(len(PLAN["machinery_cases"])+len(PLAN["flight_cases"])+1)*len(arms)
    rows=receipt["rows"]
    candidate_rows=[r for r in rows if r["arm"]=="candidate"]
    # Baseline physics failures are informative, but invalid baseline apparatus blocks comparison.
    valid=len(rows)==expected and len({r["id"] for r in rows})==expected and all(r["valid"] for r in rows)
    passed=valid and all(r["expectation_met"] for r in candidate_rows)
    summary={}
    for arm in binaries:
        summary[arm]={}
        for family in ("machinery","flight","semantic-state"):
            group=[r for r in rows if r["arm"]==arm and r["family"]==family]
            summary[arm][family]={"total":len(group),"valid":sum(r["valid"] for r in group),
                                  "expectation_met":sum(r["expectation_met"] for r in group),
                                  "physical_pass":sum(r["result"]=="PASS" for r in group)}
    receipt.update(status="pass" if passed else "hold",apparatus_valid=valid,expected_rows=expected,summary=summary,
                   unresolved_candidate=[{"id":r["id"],"result":r["result"]} for r in candidate_rows if not r["expectation_met"]])
    persist()
    print(json.dumps(summary),flush=True)
    return 0 if passed else 1

if __name__=="__main__":
    raise SystemExit(main())
