#!/usr/bin/env python3
"""Independently compare retained application observations and clock intervals."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import statistics

SEMANTIC_FIELDS = ["step", "manual_steps", "native_tick", "completed_sample", "consumed_body_sample",
    "active_bodies", "body_states", "native_contacts", "native_displaced", "native_unresolved",
    "scanned_cells", "active_blocks", "eligible_blocks", "scheduler_jobs"]
WAVE_WORK_FIELDS = ["enabled","ticks","rounds","last_tasks","last_solved_chunks","capacity_refusals",
    "active_chunks","chunks","water_quantity","water_cells","completed_tick"]

def sha(data): return hashlib.sha256(data).hexdigest()

def dist(values):
    return {"n":len(values), "median":statistics.median(values), "min":min(values),
            "max":max(values), "sum":sum(values)} if values else {"n":0}

def read(path):
    raw=path.read_bytes()
    return raw,json.loads(gzip.decompress(raw) if path.suffix==".gz" else raw)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("campaign",type=Path);p.add_argument("--output",type=Path,required=True)
    args=p.parse_args()
    result={"schema":"rr002-application-independent-review-v1",
        "apparatus_sha256":sha(Path(__file__).read_bytes()), "semantic_fields":SEMANTIC_FIELDS,
        "optional_wave_work_fields":WAVE_WORK_FIELDS,
        "semantic_scope":"Recorded completed-step clocks, body subset, work counters and full retained response actions; no full cell digest or unobserved body states",
        "clock_scope":"Endpoint differences on the common monotonic clock. Native-completion-to-physical-completion includes feedback capture/publication, owner waits, Main work and physics; it is not pure idle or synchronization time.",
        "runs":[],"detailed_trace_groups":{}}
    for folder in sorted(x for x in args.campaign.glob("case-*") if x.is_dir()):
        file=folder/"result.json.gz"
        if not file.exists():file=folder/"result.json"
        if not file.exists():continue
        raw,data=read(file);rows=data.get("steps",[]);config=data.get("config",{})
        _,meta=read(folder/"metadata.json");_,summary=read(folder/"summary.json")
        detailed=bool(config.get("detailed",True))
        selected=[];missing={};associated=0;ages=[]
        for row in rows:
            sample={}
            for key in SEMANTIC_FIELDS:
                if key in row:sample[key]=row[key]
                elif detailed:missing[key]=missing.get(key,0)+1
            response=row.get("native_response",{})
            if "material_phase_jobs" in row:sample["material_phase_jobs"]=row["material_phase_jobs"]
            if "wave_flow" in row:sample["wave_work"]={k:row["wave_flow"][k] for k in WAVE_WORK_FIELDS if k in row["wave_flow"]}
            if response.get("associated_with_observed_snapshot") is True:associated+=1
            if "bodies" in response:sample["response_bodies"]=response["bodies"]
            ages.extend(a["age"] for a in response.get("bodies",[]) if "age" in a)
            selected.append(sample)
        digest=sha(json.dumps(selected,sort_keys=True,separators=(",",":")).encode())
        intervals={key:[] for key in ["physical_interval_usec","previous_physical_to_next_native_start_usec",
            "native_call_interval_usec","native_completion_to_physical_completion_usec"]}
        publication_intervals={key:[] for key in ["physical_completion_to_publication_start_usec",
            "body_publication_interval_usec","publication_completion_to_next_native_start_usec"]}
        for a,b in zip(rows,rows[1:]):
            if all(key in b for key in ["native_started_usec","native_completed_usec"]):
                intervals["physical_interval_usec"].append(b["wall_usec"]-a["wall_usec"])
                intervals["previous_physical_to_next_native_start_usec"].append(b["native_started_usec"]-a["wall_usec"])
                intervals["native_call_interval_usec"].append(b["native_completed_usec"]-b["native_started_usec"])
                intervals["native_completion_to_physical_completion_usec"].append(b["wall_usec"]-b["native_completed_usec"])
                if all(key in a for key in ["publish_body_started_usec","publish_body_completed_usec"]):
                    publication_intervals["physical_completion_to_publication_start_usec"].append(a["publish_body_started_usec"]-a["wall_usec"])
                    publication_intervals["body_publication_interval_usec"].append(a["publish_body_completed_usec"]-a["publish_body_started_usec"])
                    publication_intervals["publication_completion_to_next_native_start_usec"].append(b["native_started_usec"]-a["publish_body_completed_usec"])
        elapsed=sum(intervals["physical_interval_usec"])
        fractions={k:sum(v)/elapsed for k,v in intervals.items() if elapsed and k!="physical_interval_usec"}
        row={"case":folder.name,"result_path":str(file.relative_to(args.campaign)),"result_sha256":sha(raw),
            "metadata_sha256":sha((folder/"metadata.json").read_bytes()),"config":config,
            "process_and_assertions_passed":meta.get("process_and_assertions_passed"),
            "recorded_steps":len(rows),"detailed":detailed,"missing_semantic_fields":missing,
            "explicitly_associated_responses":associated,"sample_ages":dist(ages),
            "observed_body_counts":sorted(set(len(r.get("body_states",[])) for r in rows)),
            "wave_observation_rows":sum("wave_flow" in r for r in rows),
            "selected_semantic_trace_sha256":digest,
            "physical_steps_per_second":summary.get("physical_steps_per_second"),
            "native_tick_ms":summary.get("native_tick_ms"),"space_step_ms":summary.get("space_step_ms"),
            "whole_process_cpu":meta.get("child_process_cpu"),
            "clock_intervals":{k:dist(v) for k,v in intervals.items()},"clock_interval_total_fractions":fractions,
            "publication_clock_intervals":{k:dist(v) for k,v in publication_intervals.items()}}
        result["runs"].append(row)
        if detailed and not missing and associated==len(rows):
            result["detailed_trace_groups"].setdefault(digest,[]).append(folder.name)
    result["detailed_runs"]=sum(r["detailed"] for r in result["runs"])
    result["all_detailed_traces_equal"]=len(result["detailed_trace_groups"])==1 and sum(map(len,result["detailed_trace_groups"].values()))==result["detailed_runs"] and result["detailed_runs"]>1
    result["limitations"]=["Only retained observed state is compared, not full simulation equivalence or cross-platform determinism",
        "Low-detail runs cannot establish missing response/body equivalence",
        "Clock partition is algebraic and inclusive; no attribution of all gaps to waiting",
        "CPU scope includes startup, warm-up, measurement and teardown; no GPU measurement"]
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,allow_nan=False)+"\n")
    print(json.dumps({"runs":len(result["runs"]),"detailed_runs":result["detailed_runs"],
        "all_detailed_traces_equal":result["all_detailed_traces_equal"],"groups":result["detailed_trace_groups"]}))
    return 0

if __name__=="__main__":raise SystemExit(main())
