#!/usr/bin/env python3
"""Reduce paired packet packing timings, retaining order and equivalence scope."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import statistics

def dist(values):
    return {"n":len(values),"median":statistics.median(values),"min":min(values),"max":max(values),"values":values}

def timing(rows):
    a=[r[1] for r in rows];b=[r[2] for r in rows]
    return {"source_median_usec":statistics.median(a),"cached_median_usec":statistics.median(b),
        "paired_delta_median_usec":statistics.median(x-y for x,y in zip(a,b)),
        "source_mean_usec":statistics.fmean(a),"cached_mean_usec":statistics.fmean(b),
        "sum_source_over_cached":sum(a)/sum(b) if sum(b) else None}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("input",type=Path);p.add_argument("--output",type=Path,required=True)
    args=p.parse_args();raw=args.input.read_bytes()
    data=json.loads(gzip.decompress(raw) if args.input.suffix==".gz" else raw)
    result={"schema":"rr002-workbench-pack-analysis-v1","input":args.input.name,
        "input_sha256":hashlib.sha256(raw).hexdigest(),
        "apparatus_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "method":"Paired calls read identical actual RID state; alternate first caller; aggregate fresh-process summaries without pooling step samples as independent trials",
        "scope":"Copied accepted method and local-property-cache experiment; not whole Workbench/application throughput",
        "source_pass":data.get("pass"),"failures":data.get("failures",[]),"runs":[],"cases":{}}
    for run in data["runs"]:
        m=run.get("measurement",{});valid=bool(m.get("pass")) and run.get("returncode")==0 and "ERROR:" not in run.get("stderr","")
        row={"case":run["case"],"repeat":run["repeat"],"valid_apparatus":valid}
        if valid:
            samples=m["samples"]
            row.update(timing(samples))
            row["source_first"]=timing([r for r in samples if r[3]==0])
            row["cached_first"]=timing([r for r in samples if r[3]==1])
            row.update(actual_bodies=m["actual_bodies"],actual_shapes=m["actual_shapes"],actual_proxies=m["actual_proxies"],
                byte_comparisons=m["packet_byte_comparisons"],final_packet_sha256=m["final_control_packet_sha256"],
                final_packet_hashes_match=m["final_control_packet_sha256"]==m["final_cached_packet_sha256"],
                oracle_median_usec=statistics.median(r[4] for r in samples))
        result["runs"].append(row)
        group=result["cases"].setdefault(run["case"],{"runs":0,"valid_runs":0,"metrics":{},"packet_hashes":[]})
        group["runs"]+=1
        if valid:
            group["valid_runs"]+=1;group["packet_hashes"].append(row["final_packet_sha256"])
            for key,value in row.items():
                if key not in ["repeat","actual_bodies","actual_shapes","actual_proxies","byte_comparisons"] and isinstance(value,(int,float)) and not isinstance(value,bool):
                    group["metrics"].setdefault(key,[]).append(value)
    for group in result["cases"].values():
        group["metrics"]={key:dist(values) for key,values in group["metrics"].items()}
        group["identical_final_packets_across_valid_repetitions"]=len(set(group["packet_hashes"]))==1 and group["valid_runs"]>1
    result["limitations"]=["Timer quantization matters for very small methods","Only local synchronous reads are cached; no invalidation across calls",
        "128 bodies with eight proxies each exceeds default 8-actor/64-body/64-proxy budgets, remains within the authored/native 4096 ceilings, and does not execute full Workbench admission",
        "Equivalence is checked outside packing timers but its cache/allocation effects remain in the surrounding process",
        "No owner-machine, rendered or full native-coupling performance claim"]
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,allow_nan=False)+"\n")
    for name,group in result["cases"].items():
        print(name,"valid",group["valid_runs"],"source",group["metrics"].get("source_median_usec",{}).get("median"),
            "cached",group["metrics"].get("cached_median_usec",{}).get("median"),
            "paired delta",group["metrics"].get("paired_delta_median_usec",{}).get("median"))
    return 0 if all(row["valid_apparatus"] for row in result["runs"]) else 1

if __name__=="__main__":raise SystemExit(main())
