#!/usr/bin/env python3
"""Independent hydro-lane reductions of selected computational-lane evidence."""
from __future__ import annotations
import argparse, gzip, hashlib, json, pathlib, statistics


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence",type=pathlib.Path,required=True)
    parser.add_argument("--output",type=pathlib.Path,required=True)
    args=parser.parse_args();result={"schema":"rr002.hydro-review-computational.v1","inputs":{},"readback":[],"sleeping":[],"constraints":[]}
    for name in ["server-readback.json.gz","server-sleeping-admission.json.gz","server-constraints.json.gz"]:
        raw=(args.evidence/name).read_bytes();data=json.loads(gzip.decompress(raw))
        result["inputs"][name]={"sha256":hashlib.sha256(raw).hexdigest(),"runs":len(data["runs"]),"failures":len(data["failures"])}
        groups={}
        for run in data["runs"]:
            m=run["measurement"];c=m["config"]
            key=(c["scenario"],int(c["bodies"])) if "readback" in name else run["case"]
            groups.setdefault(key,[]).append(m)
        for key,values in sorted(groups.items()):
            if "readback" in name:
                fields=["positions_and_velocities","sleeping_bodies","actual_body_count","actual_dynamic_shape_count"]
                equality={field:all(v["final"][field]==values[0]["final"][field] for v in values) for field in fields}
                times={}
                for v in values:
                    column=v["columns"].index("dynamic_state_readback_usec")
                    times.setdefault(v["config"]["readback"],[]).append(statistics.median(row[column] for row in v["samples"]))
                result["readback"].append({"group":key,"runs":len(values),"recorded_final_equality":equality,
                    "run_readback_medians_usec":times,"limitation":"v2 final state omits per-body angular velocity"})
            elif "sleeping" in name:
                column=values[0]["columns"].index("active_bodies")
                result["sleeping"].append({"case":key,"runs":len(values),"final_reported_sleeping":sorted({v["final"]["sleeping_bodies"] for v in values}),
                    "observed_wrapper_active_counts":sorted({row[column] for v in values for row in v["samples"]}),
                    "drift_max":max(v["final"]["kinematic_expected_position_max_error_pixels"] for v in values)})
            else:
                column=values[0]["columns"].index("joint_anchor_max_error_pixels")
                result["constraints"].append({"case":key,"runs":len(values),"installed_joint_counts":sorted({v["final"]["constraint_error"]["joints"] for v in values}),
                    "maximum_anchor_errors_by_run": [max(row[column] for row in v["samples"]) for v in values]})
    result["review_source_sha256"]=hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"output":str(args.output),"readback_groups":len(result["readback"]),"sleeping_groups":len(result["sleeping"]),"constraint_groups":len(result["constraints"])}))


if __name__=="__main__": main()
