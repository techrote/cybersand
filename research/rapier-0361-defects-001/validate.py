#!/usr/bin/env python3
"""Source-bound attribution and regression checks of corrective runtime variants."""
from __future__ import annotations
import argparse
import json
import math
import os
from pathlib import Path
import shutil
import sys

HERE=Path(__file__).resolve().parent
M0=HERE.parent/"rapier-0361-migration-lab-001"
QUAL=HERE.parent/"rapier-0361-qualification-001"
MECH=HERE.parent/"rapier-0361-mechanical-001"
sys.path[:0]=[str(MECH),str(QUAL),str(M0)]
from build import ROOT,LOCK,PLATFORM,blob,digest,require,save,output
from qualification import bind,raw,PINS
import donor_cases
from replay import execute,flight_result,state_result,read_receipt,machinery,stage

PLAN=json.loads((HERE/"corrections.json").read_text(encoding="utf-8"))
MECH_PLAN=json.loads((MECH/"plan.json").read_text(encoding="utf-8"))
KNOWN={"machinery_diagnostics_contact_x224":"contact","flight-initial":"mass",
       "flight-mutation":"mass","flight-ccd-dynamic":"ccd"}
MASS_EXPECTED={"attach_inverse_inertia":.005,"first_impulse_linear":1.0,
    "first_impulse_angular":.03,"mutated_inverse_inertia":.001,
    "mutated_impulse_linear":.2,"mutated_impulse_angular":.002,
    "central_impulse":2.0,"torque_impulse":.01,"two_mass_generations":2.0,
    "no_replayed_impulse":2.0,"detached_linear_once":2.0,
    "detached_angular_once":.02,"detached_linear_after_step":2.0,
    "detached_angular_after_step":.02,"automatic_detached_linear":2.0,
    "automatic_no_replay":2.0}

def numeric(x):
    return type(x) in (int,float) and math.isfinite(x)

def marker(text,prefix):
    records=[s[len(prefix):] for s in text.splitlines() if s.startswith(prefix)]
    if len(records)!=1:return None
    try:
        value=json.loads(records[0])
        return value if isinstance(value,dict) else None
    except ValueError:return None

def clean(process):
    return not process["timed_out"] and not process["runtime_errors"] and type(process["returncode"]) is int

def mass_result(text,process):
    r=marker(text,"MIGRATION_MASS_BOUNDARY ")
    try:
        checks=r["checks"]
        valid=(clean(process) and r["schema"]==1 and len(checks)==len(MASS_EXPECTED)
               and {x["id"] for x in checks}==MASS_EXPECTED.keys())
        failures=[]
        for x in checks:
            expected=MASS_EXPECTED[x["id"]]
            require(x["expected"]==expected and x["epsilon"]==.0001 and numeric(x["actual"]),"Invalid mass observation")
            passed=abs(x["actual"]-expected)<=.0001
            valid=valid and type(x["ok"]) is bool and x["ok"]==passed
            if not passed:failures.append(x["id"])
        valid=bool(valid and failures==r["failures"] and r["ok"]==(not failures)
                   and process["returncode"]==(1 if failures else 0))
        return {"valid":valid,"passed":valid and not failures,"failures":failures,"report":r}
    except (KeyError,ValueError,TypeError,RuntimeError,IndexError):
        return {"valid":False,"passed":False,"report":r}

def ccd_result(text,process):
    r=marker(text,"MIGRATION_CCD_MATRIX ")
    expected={(h,s,m,e,0.0) for h in (.125,1.,4.) for s in (6000.,12000.)
                            for m in (1.,100.,500000.) for e in (False,True)}
    expected|={(.125,12000.,100.,True,s) for s in (-6000.,3000.)}
    try:
        rows=r["rows"]
        valid=(clean(process) and process["returncode"]==0 and r["schema"]==1 and len(rows)==len(expected))
        seen=set(); failure=[]
        for x in rows:
            key=(x["half"],x["speed"],x["ratio"],x["target_ccd"],x["target_speed"])
            require(key in expected and key not in seen and type(x["target_ccd"]) is bool,"Wrong CCD case identity")
            seen.add(key)
            obs=x["observations"]
            require(len(obs)==12 and all(len(y)==5 and y[0]==i+1 and all(numeric(a) for a in y)
                    for i,y in enumerate(obs)),"Invalid CCD observations")
            require(x["finite"] is True and type(x["reported_contacts"]) is int and x["reported_contacts"]>=0,"CCD readback invalid")
            h,s,m,e,v=key
            rel=max(y[1]-y[2] for y in obs)
            delta=max(0.,max(y[4]-v for y in obs))
            p0=2*s+2*m*v
            err=max(abs(2*y[3]+2*m*y[4]-p0) for y in obs)
            for a,b in ((rel,x["max_relative_x"]),(delta,x["target_delta_v"]),(err,x["max_momentum_error"])):
                require(numeric(b) and abs(a-b)<=max(.001,abs(a)*.00001),"CCD derived observation disagrees")
            # GDScript uses the same strict surface crossing test. Tolerances
            # above accommodate JSON number formatting, not physical acceptance.
            crossed=rel>h+.125
            passed=not crossed and delta>0 and err<=max(.05,abs(p0)*.001)
            valid=valid and x["crossed"]==crossed and x["ok"]==passed
            if v==0 and not passed:failure.append(list(key))
        valid=bool(valid and seen==expected)
        stationary=[x for x in rows if x["target_speed"]==0]
        return {"valid":valid,"passed":valid and not failure,"stationary_passes":sum(x["ok"] for x in stationary),
                "stationary_total":len(stationary),"stationary_failures":failure,
                "moving_observations":[x for x in rows if x["target_speed"]!=0],"report":r}
    except (KeyError,ValueError,TypeError,RuntimeError,IndexError):
        return {"valid":False,"passed":False,"report":r}

def verify_new(build_dir,variant):
    b=json.loads((build_dir/"build-receipt.json").read_text(encoding="utf-8"))
    source=output(["git","rev-parse","HEAD"],ROOT)
    require(b["source"]==source and b["platform"]==PLATFORM and b["variant"]==variant
        and b["status"]=="built-not-qualified" and b["join_tests_exit"]==0,"Wrong build receipt")
    require(b["base_runtime_source"]==PINS["build_source"]==PLAN["base_runtime_source"],"Wrong original identity")
    require(digest(build_dir/"Cargo.lock")==b["resolved_lock_sha256"]==PINS["lock_sha256"],"Lock mismatch")
    require({r["name"] for r in b["corrections"]}==set(PLAN["variants"][variant]),"Wrong corrective treatments")
    for entry in b["corrections"]:
        require(digest(build_dir/(entry["name"]+".diff"))==entry["diff_sha256"],"Correction diff mismatch")
    for category,folder in (("m0",M0),("corrective",HERE)):
        for name,h in b["inputs"][category].items():
            require(digest(folder/name)==h,"Source changed after compilation: "+name)
    binary=build_dir/b["binary"]
    require(digest(binary)==b["binary_sha256"],"Candidate binary mismatch")
    godot=Path(b["godot_binary"])
    require(digest(godot)==LOCK["godot"][PLATFORM]["members"][godot.name],"Engine mismatch")
    return binary,godot,b

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--variant",choices=tuple(PLAN["variants"]),required=True)
    for name in ("ordinary","build","work","output"):
        p.add_argument("--"+name,type=Path,required=True)
    a=p.parse_args()
    out,work=a.output.resolve(),a.work.resolve()
    out.mkdir(parents=True,exist_ok=False);work.mkdir(parents=True,exist_ok=False)
    treatment=set(PLAN["variants"][a.variant])
    receipt={"schema":1,"source":output(["git","rev-parse","HEAD"],ROOT),
        "base_runtime_source":PINS["build_source"],"variant":a.variant,"platform":PLATFORM,
        "original_run":PLAN["original_mechanical_run"],"status":"incomplete","rows":[]}
    def persist():save(out/"corrective-comparison.json",receipt)
    persist()
    original,_,_=bind(a.ordinary.resolve(),"ordinary")
    patched,godot,build=verify_new(a.build.resolve(),a.variant)
    receipt["runtime_sha256"]={"m0":digest(original),"patched":digest(patched)}
    receipt["patches"]=build["corrections"]
    for name,expected in MECH_PLAN["files"].items():
        require(blob((MECH/name).read_text(encoding="utf-8"))==expected,"Mechanical donor drift: "+name)
    require(blob((QUAL/"donor_probe.gd").read_text(encoding="utf-8"))==PINS["donor"]["probe_blob"],"Topology donor drift")
    require(blob((QUAL/"donor_cases.py").read_text(encoding="utf-8"))==PINS["donor"]["runner_blob"],"Topology oracle drift")
    projects={}
    for arm,binary in (("m0",original),("patched",patched)):
        project=stage(work/arm,binary,arm)
        for folder,names in [(MECH,("machinery_diagnostics.gd","flight_diagnostics_minimal.gd","semantic_reconstruction.gd")),
                             (QUAL,("donor_probe.gd","lifetime.gd")),(HERE,("mass_boundaries.gd","ccd_matrix.gd"))]:
            for name in names:shutil.copy2(folder/name,project/name)
        projects[arm]=project
    # Every positive and negative original mechanical case is rerun against both
    # same-host arms. One fresh process per workers/arm/repeat. No reuse of a
    # previous receipt as a same-host comparator.
    arms=[("m0",1,0),("patched",1,0),("patched",4,0),("m0",4,0),
          ("patched",4,1),("m0",4,1),("m0",1,1),("patched",1,1)]
    def append(row):
        receipt["rows"].append(row);persist()
        print(row["id"],row["valid"],row["physical_pass"],flush=True)
    def case_dir(case,arm,workers,repeat):
        name=f"{case}-{arm}-{workers}-{repeat}"
        directory=out/"cases"/name;directory.mkdir(parents=True)
        return name,directory
    def required_for(row):
        known=KNOWN.get(row["case"])
        if row["family"]=="ccd-matrix":
            return row["arm"]=="patched" and "ccd" in treatment
        if row["family"]=="mass-boundary":
            return row["arm"]=="patched" and "mass" in treatment
        if row["expected"]=="observe":return False
        if known:return row["arm"]=="patched" and known in treatment
        return True
    def record(name,case,arm,workers,repeat,family,expected,process,oracle,valid,passed,hash_value=None):
        row={"id":name,"case":case,"arm":arm,"workers":workers,"repeat":repeat,"family":family,
             "expected":expected,"process":process,"oracle":oracle,"valid":bool(valid),
             "physical_pass":bool(passed),"receipt_sha256":hash_value}
        row["required"]=required_for(row)
        row["expectation_met"]=row["valid"] and (not row["required"] or row["physical_pass"])
        append(row)
    catalog={r["id"]:r for r in machinery.catalog()}
    for case in MECH_PLAN["machinery_cases"]:
        request=catalog[case]
        for arm,workers,repeat in arms:
            name,directory=case_dir(case,arm,workers,repeat)
            req=directory/"request.json"; result=directory/"receipt.json"
            save(req,request)
            process,_=execute(godot,projects[arm],["--script","res://machinery_diagnostics.gd","--",
                "--request="+str(req),"--receipt="+str(result)],workers,directory,name)
            report=read_receipt(result);oracle=machinery.evaluate(report,request,process)
            valid=clean(process) and not oracle.get("errors") and isinstance(report,dict)
            record(name,case,arm,workers,repeat,"machinery",request["expected"],process,oracle,valid,
                   oracle["expectation_met"],digest(result) if result.is_file() else None)
    flight_specs=MECH_PLAN["flight_cases"]+[{"id":"ccd-dynamic-no-target-ccd","args":["--case=ccd","--target=dynamic","--ccd"],"expect":"observe"}]
    for spec in flight_specs:
        case="flight-"+spec["id"]
        for arm,workers,repeat in arms:
            name,directory=case_dir(case,arm,workers,repeat)
            result=directory/"receipt.json"
            process,_=execute(godot,projects[arm],["--script","res://flight_diagnostics_minimal.gd","--",
                   *spec["args"],"--receipt="+str(result)],workers,directory,name)
            oracle=flight_result(read_receipt(result),process,spec,digest(MECH/"flight_diagnostics_minimal.gd"),result)
            record(name,case,arm,workers,repeat,"flight",spec["expect"],process,oracle,oracle["valid"],
                   oracle["passed"],digest(result) if result.is_file() else None)
    for case,script,parse,family in (("semantic-reconstruction","semantic_reconstruction.gd",state_result,"semantic"),
                                   ("mass-publication","mass_boundaries.gd",mass_result,"mass-boundary"),
                                   ("ccd-stationary-matrix","ccd_matrix.gd",ccd_result,"ccd-matrix")):
        for arm,workers,repeat in arms:
            name,directory=case_dir(case,arm,workers,repeat)
            process,text=execute(godot,projects[arm],["--script","res://"+script],workers,directory,name)
            oracle=parse(text,process)
            record(name,case,arm,workers,repeat,family,"pass",process,oracle,oracle["valid"],oracle["passed"])
    # Recheck the previous candidate's 15 topology and 1,024-leaf lifetime
    # gates on the combined variant. Include the retained candidate in each arm.
    if a.variant=="combined":
        for arm,workers in (("m0",1),("patched",1),("m0",4),("patched",4)):
            project=projects[arm]
            for case,config,scope in donor_cases.cases():
                name,directory=case_dir("topology-"+case,arm,workers,0)
                params=directory/"parameters.json";save(params,config)
                result=raw(godot,project,name,["--script","res://donor_probe.gd","--",str(params)],
                    workers,donor_cases.MARKER,directory)
                valid=result["execution_ok"]
                try:
                    passed=valid and result["report"]["parameters"]==config and not result["report"]["failures"] and donor_cases.product_oracle(config,result["report"])
                except (ValueError,KeyError,IndexError,TypeError):
                    valid=passed=False
                record(name,"topology-"+case,arm,workers,0,"topology","pass",result,
                       {"report":result["report"]},valid,passed)
            name,directory=case_dir("lifetime",arm,workers,0)
            result=raw(godot,project,name,["--script","res://lifetime.gd"],workers,"MIGRATION_LIFETIME_RESULT ",directory)
            report=result["report"] or {};rs=report.get("rows",[])
            passed=bool(result["execution_ok"] and report.get("ok") and report.get("version")=="0.36.1"
                and len(rs)==12 and all(r["leaves"]==1024 and r["zero_steps"]==8 and r["zero_query_checks"]==72 for r in rs))
            record(name,"lifetime",arm,workers,0,"lifetime","pass",result,{"report":report},result["execution_ok"],passed)
    expected=(len(MECH_PLAN["machinery_cases"])+len(flight_specs)+3)*len(arms)
    if a.variant=="combined":expected+=(len(donor_cases.cases())+1)*4
    rows=receipt["rows"]
    valid=len(rows)==expected and len({r["id"] for r in rows})==expected and all(r["valid"] for r in rows)
    baseline={k:[r for r in rows if r["arm"]=="m0" and r["case"]==k] for k in KNOWN}
    reproduced={k:len(v)==4 and all(r["valid"] and not r["physical_pass"] for r in v) for k,v in baseline.items()}
    required_failures=[r["id"] for r in rows if not r["expectation_met"]]
    corrected={}
    for k,patch in KNOWN.items():
        rs=[r for r in rows if r["arm"]=="patched" and r["case"]==k]
        corrected[k]={"treatment":patch,"requested":patch in treatment,"passes":sum(r["physical_pass"] for r in rs),
                       "total":len(rs),"valid":sum(r["valid"] for r in rs)}
    all_pass=valid and all(reproduced.values()) and not required_failures
    receipt.update(status="attribution-pass" if all_pass and a.variant!="combined" else "corrective-pass" if all_pass else "hold",
                   apparatus_valid=valid,expected_rows=expected,baseline_reproduced=reproduced,
                   corrections_summary=corrected,required_failures=required_failures,
                   unresolved_original=[k for k,v in corrected.items() if v["passes"]!=v["total"]])
    persist()
    print(json.dumps({k:receipt[k] for k in ("status","apparatus_valid","expected_rows","baseline_reproduced","corrections_summary","required_failures","unresolved_original")}),flush=True)
    return int(not all_pass)

if __name__=="__main__":
    raise SystemExit(main())
