#!/usr/bin/env python3
"""Independent structural review of the hydro boundary/order control receipts."""
import argparse
import hashlib
import json
from pathlib import Path


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--evidence",required=True,type=Path)
    p.add_argument("--output",required=True,type=Path)
    args=p.parse_args()
    if args.output.exists():p.error("output exists")
    identities={}
    def load(name):
        raw=(args.evidence/name/"adapter-results.jsonl").read_bytes()
        identities[name]=hashlib.sha256(raw).hexdigest()
        return {r["fixture"]:r for r in map(json.loads,raw.decode().splitlines())}
    properties=load("dynamics-readback-01")
    for row in properties.values():
        actual=row["actual_properties_after_first_step"]
        assert actual["mass"]==3.5 and actual["inertia"]==210
        assert actual["local_com"]==actual["direct_local_com"]==[0,0]
        assert actual["gravity_scale"]==actual["linear_damp"]==actual["angular_damp"]==0
        assert actual["direct_total_gravity"]==[0,0] and not actual["can_sleep"] and not actual["is_sleeping"]
    surfaces=load("surface-controls-01")
    covers=[row for name,row in surfaces.items() if name.startswith("moving_cover_")]
    assert len(covers)==4 and len({r["union_mask"]["boolean_sha256"] for r in covers})==1
    assert len({tuple(r["position"])+tuple(r["velocity"])+(r["angle"],r["omega"],r["mass"],r["inertia"],r["dt"]) for r in covers})==1
    assert all(r["hydromechanics"]["capacity_scale"]==1 and r["wake"]["changed_faces"]==0 for r in covers)
    wake=load("wake-order-03")
    pairs=[]
    for prefix in ["current_columns","wave_columns","current_small_columns","wave_small_columns","wave_reverse_columns"]:
        a,b=[wake[prefix+"_"+order] for order in ["ascending","descending"]]
        assert sorted(a["rectangles"])==sorted(b["rectangles"])
        assert a["union_mask"]==b["union_mask"]
        for key in ["position","angle","velocity","omega","mass","inertia","dt","water_quantity"]:assert a[key]==b[key]
        for row in [a,b]:
            assert row["hydromechanics"]["capacity_scale"]==1
            assert row["total_response"]["displaced"]==row["total_response"]["unresolved"]==0
            assert row["total_response"]["correction"]==[0,0]
        faces_a={tuple(face) for face in a["flux_after"]["nonzero_faces"]}
        faces_b={tuple(face) for face in b["flux_after"]["nonzero_faces"]}
        ax,bx=a["hydromechanics"]["resistance_impulse"][0],b["hydromechanics"]["resistance_impulse"][0]
        pairs.append({"pair":prefix,"same_rectangle_multiset":True,"same_native_mask":True,
            "resistance_x":[ax,bx],"relative_change":(bx-ax)/abs(ax),
            "same_retained_flux":faces_a==faces_b,"flux_triple_symmetric_difference":len(faces_a^faces_b),
            "equal_flux_sum":a["flux_after"]["sum_flux"]==b["flux_after"]["sum_flux"],
            "capacity_hits":[a["wake"]["capacity_hits"],b["wake"]["capacity_hits"]]})
    output={"schema":"cybersand.rr002.structural.hydro-boundary-review.v1","raw_sha256":identities,
        "reviewer_source_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "actual_property_controls":len(properties),"actual_property_controls_pass":True,
        "surface_cover_torques":{r["fixture"]:r["hydromechanics"]["resistance_torque"] for r in covers},"order_pairs":pairs,
        "interpretation":"Volume quadrature, surface quadrature and bounded feedback traversal require separate invariance checks.",
        "limits":["New property readbacks are a separate control, not observations retroactively inserted into the old trajectories.",
                  "A fixed native preparation transaction does not demonstrate live World/Rapier momentum conservation.",
                  "Current authored Pixelboats hull has a fixed different geometry/order; no live edit defect is inferred."]}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(output,indent=2)+"\n")
    print(json.dumps({"output":str(args.output),"property_cases":len(properties),"pairs":len(pairs),"ok":True}))


if __name__=="__main__":main()
