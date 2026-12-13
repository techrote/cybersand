"""Frozen supplementary physical inputs; original 405 identities remain unchanged."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
from common_register import FIXTURE, register
from common_subset import canonical


def inputs():
    original=register()
    module_spec=importlib.util.spec_from_file_location("m5_original_contacts",FIXTURE)
    module=importlib.util.module_from_spec(module_spec);module_spec.loader.exec_module(module)
    originals=list(module.cases())
    matrix=((17,"compact","floor",(0,0),0.0),(32,"compact","floor",(0,0),0.0),
            (17,"splinter","wall",(24,0),1.2),(32,"splinter","wall",(24,0),1.2),
            (17,"L","floor",(0,0),1.5),(32,"L","steps",(12,-3),1.5),
            (17,"irregular","floor",(0,0),2.0),(32,"hollow","steps",(6,0),1.0))
    cases=[]
    for count,shape,terrain,velocity,omega in matrix:
        if shape=="hollow":
            cells=[(x,y) for y in range(9) for x in range(9) if x in (0,8) or y in (0,8)]
        else:cells=dict(module.geometries(count))[shape]
        regions=[{"material":1,"rect":[0,96,192,1]}]
        if terrain=="wall":regions.append({"material":1,"rect":[90 if count==17 else 104,0,1,96]})
        if terrain=="steps":regions.extend({"material":1,"rect":[80+16*k,92-4*k,16,4+4*k]} for k in range(4))
        references=[case["case_id"] for case in originals if case["material_id"]==43 and
                    case["occupied_cells"]==count and case["shape"]==shape and
                    case["motion"]==("parent_rotation" if omega else "rest")]
        case={"case_id":f"M5-R9-paired-actual-{count}-{shape}-{terrain}-{'rotation' if omega else 'rest'}-001",
              "occupied_cells":count,"shape":shape,"cells":[list(p) for p in cells],"material":43,
              "world_region":[0,0,192,128],"storage_origin":[64,32],"retained_rect":[40,32,10,8],
              "bridge_rect":[50,32,14,1],"cut_world_at_authoring":[63,32],"terrain":terrain,
              "terrain_regions":regions,"gravity_cells_s2":60,"native_workers":2,
              "segments_per_interval":4,"native_intervals":180,"launch_linear":list(velocity),
              "launch_angular":omega,"launch_intervals":1 if omega or any(velocity) else 0,
              "retained_source_cells":93,"original_reference_ids":references,
              "original_matched_execution":False,"mass_policy":"unit-square-structural-v1"}
        cases.append({"input_sha256":hashlib.sha256(canonical(case)).hexdigest(),"input":case})
    return {"schema":"cybersand.m5.paired-actual-contact-inputs.v1",
            "original_fixture_generator_blob":original["fixture_generator_blob"],"cases":cases,
            "scope":"supplementary matched actual preparations; original 405 inputs and statuses unchanged"}


def main():
    parser=argparse.ArgumentParser();parser.add_argument("--output",type=Path,required=True);args=parser.parse_args()
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(inputs(),sort_keys=True,indent=2)+"\n",encoding="utf-8")


if __name__=="__main__":main()
