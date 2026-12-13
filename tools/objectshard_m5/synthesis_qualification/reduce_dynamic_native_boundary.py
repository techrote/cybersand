"""Independent moving-parent erase near previously credited native material."""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from canonical import digest_value, require
from reduce_cut_geometry_boundaries import independent_native
from reduce_destruction_tools import disposal
from reduce_dynamic_destruction import (compact_transfer, full_resource_key, full_source,
                                       moving_cut, selected_transfer, snapshot, world_point)
from reduce_engine import reduce_transfer

MARKER = "M5_DYNAMIC_NATIVE_BOUNDARY_RESULT "


def direct_native(row):
    return independent_native({"status":row["m5"],"motion":row["m5"]["motion"],
                               "native_readback":row["native_readback"]})


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures")==[] and len(report["records"])==1,
            "Actual nearby-native moving-cut witness failed")
    case=report["records"][0]
    require(case["case_id"]=="M5-R2-moving-native-padding-boundary-001","Registered nearby-native specimen changed")
    identity=digest_value(case["source_id"])
    initial=case["initial"]
    native=reduce_transfer(case["initial_native_transfer"])
    receipt=selected_transfer(case["initial_compact_transfer"])
    rid=digest_value(receipt["microfragment"]["observation"]["resource_id"])
    actual=next(row for row in initial["compact_physical"] if digest_value(row["resource_id"])==rid)
    compact=compact_transfer(receipt,actual)
    active={digest_value(receipt["transaction"]):compact}
    expected,_=snapshot(initial,active)
    original_claims,native_identity=direct_native(initial)
    require(len(original_claims)==9 and native["atoms"]==9 and expected["complete"][43]==302,
            "Initial native credit and complete material inventory differ")
    require(digest_value(case["initial_native_transfer"]["capture"]["source_id"])==identity,
            "Edited parent is not the actual prior native debris source")
    previous=initial
    def observe(row):
        nonlocal previous
        inv,_=snapshot(row,active);full_source(row,identity)
        claims,owner=direct_native(row)
        require(owner==native_identity and set(claims)==set(original_claims) and
                full_resource_key(row)==full_resource_key(initial),"Existing native claim or full resource identity disappeared")
        require(inv["full"]==expected["full"] and inv["native"]==expected["native"] and inv["complete"]==expected["complete"],
                "Unattributed material change during nearby-native continuation")
        return inv,claims
    require(len(case["launch_rows"])==4 and len(case["events"])==2 and len(case["continuation_rows"])==2,
            "Nearby-native declared operation population changed")
    for row in case["launch_rows"]:
        observe(row)
        require(row["tick"]==previous["tick"]+1 and row["physics_step"]==previous["physics_step"]+4,"Launch time changed")
        previous=row
    cuts=[]
    for event in case["events"]:
        require(event["kind"]=="cut" and event["before"]["tick"]==previous["tick"] and
                event["before"]["physics_step"]==previous["physics_step"],"Unexpected nearby-native event frontier")
        before,claims=observe(event["before"])
        payload,width,pose=full_source(event["before"],identity)
        points=[world_point(pose,atom["local_index"]%width+.5,atom["local_index"]//width+.5) for atom in payload]
        distance=min(math.dist(point,(value[0][0]+.5,value[0][1]+.5)) for point in points for value in claims.values())
        require(distance<3.0,"Native claims are not genuinely near the moving retained parent")
        height=event["before"]["source"]["bounds"][3]
        corners=[world_point(pose,x,y) for x,y in ((0,0),(width,0),(0,height),(width,height))]
        bounds=[min(p[0] for p in corners),max(p[0] for p in corners),min(p[1] for p in corners),max(p[1] for p in corners)]
        contained=sum(bounds[0]<=value[0][0]+.5<=bounds[1] and bounds[2]<=value[0][1]+.5<=bounds[3] for value in claims.values())
        require(contained>0,"No native material exercises the parent's transformed empty padded extent")
        after,_=snapshot(event["after"],active)
        cut=moving_cut(event,identity,before,after)
        after_claims,after_owner=direct_native(event["after"])
        require(after_claims==claims and after_owner==native_identity,"Local erase altered native claim motion or attribution")
        cut.update(nearest_native_claim_distance_cells=distance,native_claims_inside_padded_extent=contained)
        cuts.append(cut);expected=after;previous=event["after"]
    for row in case["continuation_rows"]:
        observe(row)
        require(row["tick"]==previous["tick"]+1 and row["physics_step"]==previous["physics_step"]+4,"Continuation time changed")
        previous=row
    observe(case["final"])
    require(case["final"]["tick"]==previous["tick"] and expected["complete"][43]==300 and
            case["helper_resources_retired"] is True,"Final nearby-native custody/disposal incomplete")
    disposal(case["whole_owner_retirement"],active,case["final"]["tick"],compact["space"])
    return {"schema":"cybersand.m5.dynamic-native-boundary.v1","ok":True,"case_id":case["case_id"],
            "full_bodies":16,"compacts":1,"native_claims":9,"native_intervals":6,"cuts":cuts,
            "actual_native_cell_and_mask_readback":"PASS","exact_material_custody":"PASS",
            "physical_resource_disposal":"PASS","source_runtime_custody":"EXTERNAL_MANIFEST_REQUIRED",
            "scope":"local full-owned cell erasure; no native material projection or wet-domain expansion"}


def adverse(report):
    changes={
        "masked_native_claim":lambda r:r["records"][0]["events"][0]["after"]["native_readback"][0].update(mask=1),
        "erased_native_material":lambda r:r["records"][0]["events"][0]["after"]["native_readback"][0].update(stored_material=0),
        "foreign_native_owner":lambda r:r["records"][0]["events"][0]["after"]["native_readback"][0]["actual"].update(owner="ObjectShard"),
        "missing_native_claim":lambda r:r["records"][0]["events"][0]["after"]["native_readback"].pop(),
        "changed_native_payload":lambda r:r["records"][0]["events"][0]["after"]["native_readback"][0]["actual"].update(temperature=201),
        "missing_moving_cut":lambda r:r["records"][0]["events"].pop(),
    }
    refused=[]
    for label,mutate in changes.items():
        altered=copy.deepcopy(report);mutate(altered)
        try:reduce_report(altered)
        except (AssertionError,ValueError,KeyError,TypeError,IndexError):refused.append(label)
        else:raise ValueError("Adverse nearby-native evidence accepted: "+label)
    return refused


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("log",type=Path)
    parser.add_argument("--output",type=Path);parser.add_argument("--adverse",action="store_true");args=parser.parse_args()
    text=args.log.read_text(encoding="utf-8")
    require("SCRIPT ERROR" not in text and "Parse Error" not in text,"Actual engine script error")
    reports=[json.loads(line[len(MARKER):]) for line in text.splitlines() if line.startswith(MARKER)]
    require(len(reports)==1,"Exactly one nearby-native terminal required")
    result=reduce_report(reports[0])
    if args.adverse:result["adverse_controls"]=adverse(reports[0])
    rendered=json.dumps(result,indent=2)+"\n"
    if args.output:args.output.write_text(rendered,encoding="utf-8")
    else:print(rendered,end="")


if __name__=="__main__":main()
