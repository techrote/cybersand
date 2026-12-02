#!/usr/bin/env python3
"""Summarize fresh-process run medians and retain exact state-equivalence checks."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import statistics

def distribution(values):
    return {"count":len(values),"median":statistics.median(values),"minimum":min(values),
            "maximum":max(values),"values":values} if values else None

def analyse(path):
    raw = path.read_bytes()
    data = json.loads(gzip.decompress(raw) if path.suffix == ".gz" else raw)
    result = {"input":path.name,"input_sha256":hashlib.sha256(raw).hexdigest(),"schema":data["schema"],
              "pass":data.get("pass"),"scope":data.get("scope"),"cases":{},"failures":data.get("failures",[])}
    for run in data.get("runs",[]):
        case = result["cases"].setdefault(run["case"],{"runs":0,"metric_run_medians":{},"final_states":[]})
        case["runs"] += 1
        measured = run.get("measurement",{})
        if data["schema"].startswith("rr002-worker-pool-experiment"):
            metrics = {"dispatch_usec":run.get("dispatch_usec_summary",{})}
            if measured:
                case.setdefault("process_cpu_over_wall",[]).append(measured["process_cpu_seconds"] / measured["measured_loop_wall_seconds"])
                participants = measured["participating_workers"]
                case.setdefault("participating_worker_run_means",[]).append(statistics.fmean(participants) if participants else None)
                case.setdefault("checksums",[]).append(measured["checksum_hex"])
        else:
            metrics = run.get("summary",{})
            if measured:
                timed = [i for i,column in enumerate(measured["columns"]) if column.endswith("_usec")]
                totals = [sum(row[i] for i in timed) for row in measured["samples"]]
                if totals: metrics = {**metrics,"timed_transaction_sum_usec":{"median":statistics.median(totals)}}
                bridge_timed = [i for i in timed if measured["columns"][i] != "energy_observer_usec"]
                bridge_totals = [sum(row[i] for i in bridge_timed) for row in measured["samples"]]
                if bridge_totals: metrics = {**metrics,"timed_bridge_phase_sum_usec":{"median":statistics.median(bridge_totals)}}
                case.setdefault("thread_count_snapshots",[]).append({key:value for key,value in measured.items() if key.startswith("threads_")})
                case["final_states"].append({key:value for key,value in measured["final"].items() if key != "positions_and_velocities"})
        for metric, values in metrics.items():
            if values and "median" in values: case["metric_run_medians"].setdefault(metric,[]).append(values["median"])
    for case in result["cases"].values():
        case["metric_run_medians"] = {key:distribution(values) for key,values in case["metric_run_medians"].items()}
    if data.get("profile") == "readback":
        groups = {}
        for run in data["runs"]:
            if "measurement" not in run: continue
            measured = run["measurement"]
            config = measured["config"]
            groups.setdefault((config["scenario"],config["bodies"]),[]).append(measured["final"])
        result["readback_state_equivalence"] = []
        for (scenario,bodies), group in sorted(groups.items()):
            fields = ["positions_and_velocities","sleeping_bodies","actual_body_count","actual_dynamic_shape_count"]
            equal = all(all(item.get(field)==group[0].get(field) for field in fields) for item in group)
            result["readback_state_equivalence"].append({"scenario":scenario,"bodies":bodies,"runs_compared":len(group),
                                                         "fields":fields,"exactly_equal":equal})
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs",type=Path,nargs="+")
    parser.add_argument("--output",type=Path,required=True)
    args = parser.parse_args()
    results = [analyse(path) for path in args.inputs]
    output = {"schema":"rr002-computational-analysis-v2","method":
              "Distribution across fresh-process run medians. Steps within one run are not independent repetitions.",
              "apparatus_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),"results":results}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(output,indent=2)+"\n",encoding="utf-8")
    for result in results: print(result["input"],"pass=",result["pass"],"cases=",len(result["cases"]))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
