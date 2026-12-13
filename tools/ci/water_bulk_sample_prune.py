#!/usr/bin/env python3
"""Source-bound exact-state ABBA experiment; never treat a dispatch as a speedup."""
import argparse
import csv
import hashlib
import json
import math
from pathlib import Path
import statistics
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/water_dynamics"))
import run_comparison as reference

def require(ok, msg):
    if not ok:
        raise RuntimeError(msg)

def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()

def q(values,p):
    return sorted(values)[math.ceil(p*len(values))-1]/1e6

def run(a):
    base, trial = a.baseline.resolve(strict=True), a.trial.resolve(strict=True)
    require(sha(base)!=sha(trial),"experimental and reference binaries identical")
    out=a.out.resolve()
    out.mkdir(parents=True,exist_ok=False)
    source=subprocess.check_output(["git","rev-parse","HEAD","HEAD^{tree}"],cwd=ROOT,text=True).splitlines()
    report={"source":source,"binaries":{"baseline":sha(base),"trial":sha(trial)},"scene":a.scene,
            "workers":a.workers,"scale":a.scale,"ticks":a.ticks,"gas":a.gas,"bodies":a.bodies,
            "status":"INCOMPLETE","rows":[],"comparisons":[]}
    def persist():
        (out/"receipt.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    persist()
    for profile in a.profile:
        rows=[]
        for lane, order in (("performance",("baseline","trial","trial","baseline")),
                            ("behavior",("baseline","trial"))):
            for index,variant in enumerate(order):
                key=f"{profile}-{lane}-{index}-{variant}"
                csv_path=out/(key+".csv")
                verify=30 if lane=="behavior" else 0
                cmd=[str(base if variant=="baseline" else trial),a.scene,
                     f"data={reference.DATA}",f"scale={a.scale}",f"workers={a.workers}",f"ticks={a.ticks}",
                     "warmup=0",f"gas={a.gas}",f"bodies={a.bodies}","fine=0",f"verify={verify}",
                     "campaign=1","ledger=1",f"csv={csv_path}",*reference.PROFILES[profile]]
                row={"key":key,"profile":profile,"lane":lane,"variant":variant,"command":cmd,"status":"FAIL"}
                report["rows"].append(row);persist()
                try:
                    p=subprocess.run(cmd,cwd=ROOT,capture_output=True,text=True,timeout=1200)
                    (out/(key+".stdout")).write_text(p.stdout,encoding="utf-8")
                    (out/(key+".stderr")).write_text(p.stderr,encoding="utf-8")
                    require(p.returncode==0,"native process failed "+key)
                    rr=reference.records(p.stdout,"RESULT")
                    cc=reference.records(p.stdout,"CONFIG")
                    checks=[l for l in p.stderr.splitlines() if l.startswith("CHECK tick=")]
                    ledger=reference.records(p.stdout,"LEDGER")
                    require(len(rr)==len(cc)==len(ledger)==1 and reference.profile_matches(cc,profile),"wrong config/ledger "+key)
                    require(int(rr[0]["gas"])==a.gas and int(rr[0]["workers"])==a.workers and int(rr[0]["ticks"])==a.ticks,"wrong run identity")
                    with csv_path.open(newline="",encoding="utf-8") as stream:
                        ticks=list(csv.DictReader(stream))
                    require([int(t["tick"]) for t in ticks]==list(range(1,a.ticks+1)),"incomplete tick trace")
                    expected=list(range(30,a.ticks+1,30)) if verify else []
                    if verify and (not expected or expected[-1]!=a.ticks):expected.append(a.ticks)
                    require([int(l.split()[1].split("=")[1]) for l in checks]==expected,"incomplete hash/ledger trace")
                    ns=[int(t["ns"]) for t in ticks]
                    metrics={f"p{int(x*100)}_ms":q(ns,x) for x in (.5,.95,.99)}
                    require(all(abs(metrics[k]-float(rr[0][k]))<=.00051 for k in metrics),"raw quantile mismatch")
                    row.update(status="EXECUTED",result=rr[0],config=cc[0],checks=checks,ledger=ledger[0],metrics=metrics)
                    rows.append(row)
                except Exception as err:
                    row["error"]=str(err);persist();raise
                persist()
        require(len({r["result"]["final_hash"] for r in rows})==1,"final physical state mismatch "+profile)
        require(len({json.dumps(r["config"],sort_keys=True) for r in rows})==1,"config mismatch")
        require(len({json.dumps(r["ledger"],sort_keys=True) for r in rows})==1,"parcel ledger mismatch")
        behavior=[r for r in rows if r["lane"]=="behavior"]
        require(behavior[0]["checks"]==behavior[1]["checks"] and behavior[0]["result"]["stream"]==behavior[1]["result"]["stream"],"checkpoint state or quantity mismatch "+profile)
        med=lambda v,k:statistics.median(r["metrics"][k] for r in rows if r["lane"]=="performance" and r["variant"]==v)
        result={k:{"baseline":med("baseline",k),"trial":med("trial",k),"ratio":med("trial",k)/med("baseline",k)} for k in ("p50_ms","p95_ms","p99_ms")}
        report["comparisons"].append({"profile":profile,"state":"PASS","timing":result,
                                      "performance_admission":"INCONCLUSIVE: retain raw pairs, no threshold relaxation"})
        persist()
    report["status"]="EXACT_STATE_PASS";persist()

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("baseline",type=Path);p.add_argument("trial",type=Path);p.add_argument("out",type=Path)
    p.add_argument("--scene",required=True);p.add_argument("--workers",type=int,choices=[1,4,6],required=True)
    p.add_argument("--ticks",type=int,default=300);p.add_argument("--scale",type=int,choices=[1,2],default=1)
    p.add_argument("--gas",type=int,choices=[0,1],default=0);p.add_argument("--bodies",type=int,choices=[0,1],default=0)
    p.add_argument("--profile",nargs="+",choices=["pf_bulk","pf_inertia","pf_inertia12","pf_high"],required=True)
    args=p.parse_args();require(args.ticks>0 and len(set(args.profile))==len(args.profile),"invalid campaign")
    run(args)
