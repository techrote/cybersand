#!/usr/bin/env python3
"""Exact geometry alternatives and edit-history operation counts, not timings."""
from __future__ import annotations
import argparse
from collections import Counter
import json
from pathlib import Path

from fixture_geometry import row_cover, oracle, subtract_cell
from native_fixtures import SEED, fixtures
from run_physics import atomic_json, sha


def column_cover(mask):
    return [[y,x,h,w] for x,y,w,h in row_cover([list(row) for row in zip(*mask)])]


def greedy_cover(mask):
    remaining=[row[:] for row in mask]
    result=[]
    for y,row in enumerate(remaining):
        for x,value in enumerate(row):
            if not value:continue
            best=(0,0,0)
            width=len(row)-x
            for last in range(y,len(remaining)):
                if not remaining[last][x]:break
                run=0
                while run<width and remaining[last][x+run]:run+=1
                width=min(width,run)
                candidate=(width*(last-y+1),width,last-y+1)
                if candidate>best:best=candidate
            _,w,h=best
            result.append([x,y,w,h])
            for cy in range(y,y+h):
                for cx in range(x,x+w):remaining[cy][cx]=False
    return result


def chunk_cover(mask,size=16):
    result=[]
    for top in range(0,len(mask),size):
        for left in range(0,len(mask[0]),size):
            for x,y,w,h in row_cover([row[left:left+size] for row in mask[top:top+size]]):
                result.append([x+left,y+top,w,h])
    return result


def metrics(mask,cover):
    width,height=len(mask[0]),len(mask)
    verified=oracle(cover,width,height)
    expected=bytes(int(v) for row in mask for v in row)
    import hashlib
    assert verified["union_sha256"]==hashlib.sha256(expected).hexdigest()
    perimeter=0
    for y,row in enumerate(mask):
        for x,value in enumerate(row):
            if value:
                perimeter+=sum(not(0<=nx<width and 0<=ny<height and mask[ny][nx]) for nx,ny in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)])
    return {**verified,"union_perimeter":perimeter,
            "internal_partition_edge_length":(sum(2*(w+h) for x,y,w,h in cover)-perimeter)//2}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--output",required=True,type=Path);args=p.parse_args()
    if args.output.exists():p.error("output exists")
    algorithms={"rows":row_cover,"columns":column_cover,"greedy_anchored_area":greedy_cover,"chunk16_rows":chunk_cover}
    rows=[]
    for f in fixtures():
        if f["width"]==256:continue # Paired bbox workload adds no distinct packing hypothesis.
        for name,algorithm in algorithms.items():
            mask=[row[:] for row in f["mask"]]
            before=algorithm(mask);initial=metrics(mask,before);previous=before
            full_events=delta_events=0;peak=len(before)
            for at in f["erases"]:
                mask[at//f["width"]][at%f["width"]]=False
                after=algorithm(mask)
                a,b=Counter(map(tuple,previous)),Counter(map(tuple,after))
                full_events+=len(previous)+len(after)
                delta_events+=sum((a-b).values())+sum((b-a).values())
                previous=after;peak=max(peak,len(after))
            final=metrics(mask,previous)
            retained=sum((Counter(map(tuple,before))&Counter(map(tuple,previous))).values())
            rows.append({"fixture":f["id"],"scope":f["scope"],"algorithm":name,"initial":initial,"final":final,
                "retained_initial_rectangles":retained,"edit_count":len(f["erases"]),"peak_shapes":peak,
                "sequential_full_replacement_shape_events":full_events,"sequential_exact_delta_shape_events":delta_events,
                "initial_admitted":len(before)<=f["shape_cap"],"final_admitted":len(previous)<=f["shape_cap"],
                "all_intermediates_admitted":peak<=f["shape_cap"]})
        stable=row_cover(f["mask"]);initial_stable=[r[:] for r in stable];peak=len(stable);full_events=delta_events=0
        for at in f["erases"]:
            previous=stable
            stable=subtract_cell(stable,at%f["width"],at//f["width"]);peak=max(peak,len(stable))
            a,b=Counter(map(tuple,previous)),Counter(map(tuple,stable))
            full_events+=len(previous)+len(stable)
            delta_events+=sum((a-b).values())+sum((b-a).values())
        mask=[row[:] for row in f["mask"]]
        for at in f["erases"]:mask[at//f["width"]][at%f["width"]]=False
        rows.append({"fixture":f["id"],"algorithm":"stable_local_subtraction","scope":f["scope"],
                     "initial":metrics(f["mask"],row_cover(f["mask"])),"final":metrics(mask,stable),"peak_shapes":peak,
                     "retained_initial_rectangles":sum((Counter(map(tuple,initial_stable))&Counter(map(tuple,stable))).values()),
                     "edit_count":len(f["erases"]),"sequential_full_replacement_shape_events":full_events,
                     "sequential_exact_delta_shape_events":delta_events,
                     "initial_admitted":len(initial_stable)<=f["shape_cap"],"final_admitted":len(stable)<=f["shape_cap"],
                     "all_intermediates_admitted":peak<=f["shape_cap"]})
    atomic_json(args.output,{"schema":"cybersand.rr002.structural.geometry-alternatives.v3","seed":SEED,
        "evidence_class":"executed_independent_exact_geometry_reference_models",
        "apparatus_sha256":{name:sha(Path(__file__).parent/name) for name in ["geometry_representations.py","fixture_geometry.py","native_fixtures.py"]},
        "interpretation":"Counts are exact for these masks. No candidate CPU-time, BVH, solver, contact-quality or owner-hardware speedup is measured.",
        "limits":["Greedy packing is heuristic, not an optimum rectangle cover.","Internal edge length is geometric, not a measured contact count.",
                  "Shape-event counts do not include body-level invalidation, mass, allocation or deferred engine work.",
                  "Sequence counts include all mathematical intermediates; when all_intermediates_admitted is false, the admitted native sequence performs less work.",
                  "Version2 used one admission label for endpoint admission in repacking arms and peak admission in the local arm. Version3 separates these meanings explicitly.",
                  "Fewer shapes can increase edit-history churn; all alternatives retain exact nonoverlapping occupancy."],"results":rows,"ok":True})
    print(json.dumps({"output":str(args.output),"records":len(rows),"ok":True}))


if __name__=="__main__":raise SystemExit(main())
