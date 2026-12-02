#!/usr/bin/env python3
"""Summarize space residency and matched-total-body layout observations."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import statistics

def dist(values):
    return {"n":len(values),"median":statistics.median(values),"min":min(values),"max":max(values),"values":values}

def kb(resource,key):
    value=resource.get(key,"").split()
    return int(value[0]) if len(value)==2 and value[1]=="kB" else None

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("inputs",nargs="+",type=Path);p.add_argument("--output",type=Path,required=True)
    args=p.parse_args()
    out={"schema":"rr002-space-analysis-v1","apparatus_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "inputs":[],"runs":[],"cases":{},"limitations":["Resident threads are not simultaneous runnable demand",
        "Virtual address size is not physical RAM; allocator retention after teardown is not proof of live-world leakage",
        "Calls are sequential and bodies in different worlds do not interact",
        "Only space-layouts keeps total bodies and their initial positions identical across world counts"]}
    for file in args.inputs:
        raw=file.read_bytes();data=json.loads(gzip.decompress(raw) if file.suffix==".gz" else raw)
        out["inputs"].append({"file":file.name,"sha256":hashlib.sha256(raw).hexdigest(),"pass":data.get("pass")})
        for run in data["runs"]:
            m=run.get("measurement",{});valid=bool(m.get("pass")) and run.get("returncode")==0 and "ERROR:" not in run.get("stderr","")
            r={"input":file.name,"case":run["case"],"repeat":run["repeat"],"valid_apparatus":valid}
            if valid:
                samples=m["samples"];before=m["resources_before_admission"]
                r.update(spaces=m["final"]["actual_spaces"],bodies=m["final"]["actual_body_count"],shapes=m["final"]["actual_dynamic_shape_count"],
                    threads_before=m["threads_before_space"],threads_resident=m["threads_after_warmup"],
                    threads_after_teardown_10ms=m["threads_after_teardown_settled"],
                    step_median_usec=statistics.median(row[0] for row in samples),step_mean_usec=statistics.fmean(row[0] for row in samples),
                    step_plus_flush_median_usec=statistics.median(sum(row) for row in samples),
                    admission_sum_usec=sum(row["space_body_admission_usec"] for row in m["admission"]),teardown_usec=m["teardown_usec"],
                    maximum_position_error_pixels=m["final"]["kinematic_expected_position_max_error_pixels"],
                    recorded_final_state_sha256=hashlib.sha256(json.dumps(m["final"]["positions_and_velocities"],separators=(",",":")).encode()).hexdigest())
                for label,key in [("rss","VmRSS"),("virtual","VmSize"),("data","VmData")]:
                    initial=kb(before,key)
                    for stage,source in [("after_measurement",m["resources_after_measurement"]),("after_teardown_10ms",m["resources_after_teardown_10ms"])]:
                        value=kb(source,key)
                        r[f"{label}_{stage}_kb"]=value
                        r[f"{label}_{stage}_delta_kb"]=value-initial if value is not None and initial is not None else None
            out["runs"].append(r)
            group=out["cases"].setdefault(run["case"],{"runs":0,"valid_runs":0,"metrics":{},"state_hashes":[]})
            group["runs"]+=1
            if valid:
                group["valid_runs"]+=1;group["state_hashes"].append(r["recorded_final_state_sha256"])
                for key,value in r.items():
                    if key not in ["repeat"] and isinstance(value,(int,float)) and not isinstance(value,bool):group["metrics"].setdefault(key,[]).append(value)
    for group in out["cases"].values():group["metrics"]={key:dist(values) for key,values in group["metrics"].items()}
    layout_states={r["recorded_final_state_sha256"] for r in out["runs"] if r["valid_apparatus"] and r["case"].startswith("eight-bodies-")}
    out["matched_layout_recorded_final_states_equal"]=len(layout_states)==1 if layout_states else None
    allocator_states={r["recorded_final_state_sha256"] for r in out["runs"] if r["valid_apparatus"] and r["case"].startswith("eight-spaces-")}
    out["allocator_variant_recorded_final_states_equal"]=len(allocator_states)==1 if allocator_states else None
    args.output.parent.mkdir(parents=True,exist_ok=True);args.output.write_text(json.dumps(out,indent=2,allow_nan=False)+"\n")
    for case,group in out["cases"].items():
        m=group["metrics"];print(case,"threads",m.get("threads_resident",{}).get("median"),"step_us",m.get("step_median_usec",{}).get("median"),
            "RSS_delta_KiB",m.get("rss_after_measurement_delta_kb",{}).get("median"),"virtual_delta_KiB",m.get("virtual_after_measurement_delta_kb",{}).get("median"))
    return 0 if all(r["valid_apparatus"] for r in out["runs"]) else 1

if __name__=="__main__":raise SystemExit(main())
