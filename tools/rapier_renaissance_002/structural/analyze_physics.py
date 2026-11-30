#!/usr/bin/env python3
"""Verify retained evidence and summarize paired structural research outcomes."""
import argparse
from collections import defaultdict
import gzip
import hashlib
import json
from pathlib import Path
import statistics

from run_physics import atomic_json, distribution


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs",type=Path,nargs="+")
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args()
    if args.output.exists():parser.error("analysis output exists")
    groups=defaultdict(list);sources=[];failures=[]
    for path in args.inputs:
        raw=path.read_bytes();data=json.loads(raw)
        if data.get("schema")!="cybersand.rr002.structural.physics.v2":parser.error("expected retained v2 raw experiment: "+str(path))
        capsule=data["source_capsule"]
        if hashlib.sha256((path.parent/capsule["file"]).read_bytes()).hexdigest()!=capsule["sha256"]:
            parser.error("source capsule checksum mismatch")
        sources.append({"path":str(path),"sha256":hashlib.sha256(raw).hexdigest(),"complete":data["complete"],"ok":data["ok"],
                        "runtime":data["runtime"],"method":data["method"]})
        if not data.get("complete") or not data.get("ok"):
            failures.append({"source":str(path),"kind":"experiment_or_staging_failure",
                             "complete":data.get("complete"),"import":data.get("import"),
                             "executed_trials":len(data.get("results",[]))})
        for row in data["results"]:
            archive=path.parent/row["trace_file"]
            if hashlib.sha256(archive.read_bytes()).hexdigest()!=row["trace_sha256"]:parser.error("trace checksum mismatch")
            trace=json.loads(gzip.decompress(archive.read_bytes()))["trace"]
            if not row["summary"].get("ok") or row["returncode"]!=0:
                failures.append({"source":str(path),"id":row["id"],"summary":row["summary"]});continue
            key=(path.name,data["method"]["family"],data["method"]["motion"],row["initial_shapes"],row["variant"],
                 data["runtime"]["rapier_sha256"],data["source_capsule"]["content_manifest_sha256"])
            groups[key].append((row["summary"],trace))
    output=[]
    for key,items in sorted(groups.items()):
        experiment,family,motion,count,variant,runtime_sha,capsule_sha=key
        result={"experiment":experiment,"family":family,"motion":motion,"initial_shapes":count,"variant":variant,"trials":len(items),
                "rapier_sha256":runtime_sha,"apparatus_manifest_sha256":capsule_sha,
                "transition_step_counts":sorted({s["transition_first8_steps"] for s,t in items})}
        for name,getter in {
            "install_usec":lambda s:s["mutation"]["install_usec"],
            "transition8_usec":lambda s:s["transition_install_plus_first8_outer_usec"],
            "first_rapier_step_usec":lambda s:s["first_post_mutation_rapier_step_usec"],
            "retained_rids":lambda s:s["mutation"]["retained_rids"],
            "velocity_continuity_error":lambda s:s["mutation"]["velocity_continuity_error"],
            "max_floor_penetration":lambda s:s["post_mutation"]["max_floor_penetration"],
            "post_rotation_range":lambda s:s["post_mutation"]["rotation_range"],
            "post_position_y_range":lambda s:s["post_mutation"]["position_range_y"],
            "pre_sleeping_fraction":lambda s:s.get("settled_control",{}).get("sleeping_fraction",0),
            "shutdown_usec":lambda s:s["shutdown_usec"],
        }.items():result[name]=distribution([getter(s) for s,t in items])
        stage_names=sorted({name for s,t in items for name in s["mutation"].get("stage_usec",{})})
        result["stage_usec"]={name:distribution([s["mutation"].get("stage_usec",{}).get(name,0) for s,t in items]) for name in stage_names}
        if "remove_all_shapes" in stage_names:
            result["remove_plus_add_install_fraction"]=distribution([
                (s["mutation"]["stage_usec"]["remove_all_shapes"]+s["mutation"]["stage_usec"]["add_all_shapes"])/s["mutation"]["install_usec"] for s,t in items])
        result["actual_original_mass_values"]=sorted({t["mutation"]["before"]["mass"] for s,t in items})
        result["actual_original_inertia_values"]=sorted({t["mutation"]["before"]["inertia"] for s,t in items})
        result["original_union_hashes"]=sorted({t["fixture"]["original_oracle"]["union_sha256"] for s,t in items})
        result["changed_union_hashes"]=sorted({t["fixture"]["changed_oracle"]["union_sha256"] for s,t in items})
        output.append(result)
    atomic_json(args.output,{"schema":"cybersand.rr002.structural.physics-analysis.v1","source_experiments":sources,
        "evidence_verified":True,"failures":failures,"groups":output,
        "limitations":["Medians and nearest-rank p95 describe these trials; they are not owner acceptance thresholds.",
            "The canonical-perforated family's size and mass differ across counts.",
            "Timer instrumentation and interface variants have different apparatus identities.",
            "No asymptotic law is fitted; raw source and trial ranges must accompany mechanism claims."]})
    print(json.dumps({"groups":len(output),"failures":len(failures),"output":str(args.output)}))


if __name__=="__main__":main()
