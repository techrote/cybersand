#!/usr/bin/env python3
"""Reduce the complete balanced copy-only population; original observations stay raw."""
import argparse,json,math,statistics
from pathlib import Path
from run_usable_copy_controls import SOURCES,NAMES,OWNERS
ORDER=[*SOURCES,*reversed(SOURCES)]
def require(value,message):
    if not value:raise ValueError(message)
def population(values):
    ordered=sorted(values)
    return {"count":len(values),"mean_usec_per_call":statistics.mean(values),
            "median_usec_per_call":statistics.median(values),
            "p95_usec_per_call":ordered[math.ceil(len(values)*.95)-1],
            "worst_usec_per_call":ordered[-1]}
def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("--root",type=Path,required=True)
    args=parser.parse_args();root=args.root
    report={"schema":"cybersand007.usable-copy-balanced.v1","status":"running","errors":[],
            "sources":list(SOURCES),"process_order":ORDER,"source_controls":[],"rows":[],
            "scope":"Same-host serial ABC/CBA; each pair projects to ABBA. CPU copy/advance only; no native solver tick or gameplay/GPU performance acceptance.",
            "native_build":False,"physical_gpu_acceptance":False,
            "state_identity_scope":"Complete detached physical-usable owner snapshot plus native revision; not a native-cell physical hash"}
    try:
        for index,source in enumerate(SOURCES):
            control=json.loads((root/("controls-"+str(index))/"control.json").read_text())
            require(control["source"]==source and control["status"]=="passed"
                    and control["source_runtime_unchanged"] is True
                    and [r["case"]["name"] for r in control["cases"]]==["import",*NAMES],
                    "An original source control failed or was omitted")
            report["source_controls"].append({"source":source,"cases":len(control["cases"])})
        fixtures=None;observations=[]
        for index,source in enumerate(ORDER):
            directory=root/("probe-"+str(index))
            control=json.loads((directory/"control.json").read_text())
            require(control["source"]==source and control["status"]=="passed"
                    and control["source_runtime_unchanged"] is True,"Supplemental probe failed")
            raw=json.loads((directory/"00-usable007_copy/observed.json").read_text())
            require(raw["source"]==source and raw["failures"]==0 and len(raw["raw_blocks"])==72,
                    "Incomplete raw probe")
            identities={r["fixture"]:(r["state_sha256"],r["initial_snapshot"],r["native_revision"])
                        for r in raw["fixtures"]}
            if fixtures is None:fixtures=identities
            require(identities==fixtures,"Cross-source physical-owner state or native revision differs")
            observations.append(raw)
        report["owner_snapshot_sha256"]={name:values[0] for name,values in fixtures.items()}
        report["raw_blocks"]=sum(len(raw["raw_blocks"]) for raw in observations)
        for name in OWNERS:
            for operation in ("snapshot","worker_advance"):
                baseline=None
                for source in SOURCES:
                    values=[row["elapsed_usec"]/row["iterations"] for raw in observations if raw["source"]==source
                            for row in raw["raw_blocks"] if row["fixture"]==name and row["operation"]==operation]
                    require(len(values)==24 and all(math.isfinite(v) and v>=0 for v in values),"Raw work population differs")
                    result=population(values)
                    if baseline is None:baseline=result["mean_usec_per_call"]
                    report["rows"].append({"fixture":name,"operation":operation,"source":source,
                        **result,"mean_change_percent_vs_base":None if baseline==0 else
                            100*(result["mean_usec_per_call"]/baseline-1)})
        report["status"]="passed"
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error))
    (root/"COPY-COMPARISON.json").write_text(json.dumps(report,sort_keys=True,indent=2)+"\n",encoding="utf-8")
    print("USABLE007_COMPARISON "+json.dumps(report))
    return int(report["status"]!="passed")
if __name__=="__main__":raise SystemExit(main())
