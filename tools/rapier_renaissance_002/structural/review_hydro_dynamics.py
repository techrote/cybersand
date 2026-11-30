#!/usr/bin/env python3
"""Independent structural review of retained hydro trajectories and exact covers.

No runtime execution or new performance measurement. This verifies geometry,
impulse response, component replacement and descriptive trajectory reductions.
Actual parameter readbacks remain preferable to intended parameter metadata.
"""
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path
import statistics


def cover_properties(rectangles):
    area=math.fsum(w*h for x,y,w,h in rectangles)
    cx=math.fsum(x*w*h for x,y,w,h in rectangles)/area
    cy=math.fsum(y*w*h for x,y,w,h in rectangles)/area
    second=math.fsum(w*h*((w*w+h*h)/12+(x-cx)**2+(y-cy)**2) for x,y,w,h in rectangles)
    occupied=set()
    for x,y,w,h in rectangles:
        left,bottom=x-w/2,y-h/2
        assert left==int(left) and bottom==int(bottom)
        for iy in range(int(bottom),int(bottom+h)):
            for ix in range(int(left),int(left+w)):
                assert (ix,iy) not in occupied
                occupied.add((ix,iy))
    canonical=json.dumps(sorted(occupied),separators=(",",":")).encode()
    return {"area":area,"centre":[cx,cy],"inertia_at_mass_3_5":second*3.5/area,
            "occupied_cells":len(occupied),"normalised_union_sha256":hashlib.sha256(canonical).hexdigest()}


def polygon_wet_integrals(rectangles,position,angle):
    """Independent world-plane clipping; moments are relative to body origin."""
    c,s=math.cos(angle),math.sin(angle)
    area=moment=0.0
    for x,y,w,h in rectangles:
        poly=[]
        for sx,sy in [(-1,-1),(1,-1),(1,1),(-1,1)]:
            px,py=x+sx*w/2,y+sy*h/2
            poly.append((c*px-s*py,s*px+c*py))
        threshold=96-position[1]
        clipped=[]
        for i,a in enumerate(poly):
            b=poly[(i+1)%len(poly)]
            if a[1]>=threshold:clipped.append(a)
            if (a[1]>=threshold)!=(b[1]>=threshold):
                t=(threshold-a[1])/(b[1]-a[1]);clipped.append((a[0]+t*(b[0]-a[0]),threshold))
        for i,a in enumerate(clipped):
            b=clipped[(i+1)%len(clipped)]
            cross=a[0]*b[1]-b[0]*a[1]
            area+=cross/2
            moment+=(a[0]+b[0])*cross/6
    return area,moment


def source_flat_midpoint_area(rectangles,centre_y):
    area=0.0
    for x,y,w,h in rectangles:
        nx,ny=math.ceil(w/2),math.ceil(h/2)
        # x nodes have the same wetness in this unoccluded horizontal field.
        for j in range(ny):
            sample_y=centre_y+y-h/2+(j+.5)*h/ny
            wet=min(1.0,max(0.0,sample_y-96+.5))
            area+=w*h/ny*wet
    return area


def model_root(rectangles):
    low,high=90.0,104.0
    for _ in range(80):
        middle=(low+high)/2
        if source_flat_midpoint_area(rectangles,middle)<175:low=middle
        else:high=middle
    centre=(low+high)/2
    slope=(source_flat_midpoint_area(rectangles,centre+1e-5)-source_flat_midpoint_area(rectangles,centre-1e-5))/2e-5
    return {"root_y":centre,"local_wet_area_slope":slope,
            "undamped_local_period":2*math.pi*math.sqrt(3.5/(.02*156*slope))}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input",required=True,type=Path)
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args()
    if args.output.exists():parser.error("output exists")
    raw=args.input.read_bytes()
    text=gzip.decompress(raw) if args.input.suffix==".gz" else raw
    records=[json.loads(line) for line in text.decode().splitlines() if line]
    reduced=[]
    for record in records:
        result={"fixture":record["fixture"],"cover":cover_properties(record["rectangles"]),
                "intended_mass":record["mass"],"intended_inertia":record["inertia"],
                "water_quantity_equal":record["water_start"]==record["water_end"],
                "mode":record["mode"],"wake_changed_faces":record.get("wake",{}).get("changed_faces",0),
                "capacity_limited_steps":record["capacity_limited_steps"],"correction_steps":record["correction_steps"]}
        rows=record["trajectory"];tail=rows[-min(120,len(rows)):]
        result["tail_mean_y"]=statistics.mean(r["position"][1] for r in tail)
        result["tail_rms_y"]=math.sqrt(statistics.mean((r["position"][1]-result["tail_mean_y"])**2 for r in tail))
        if record["mode"]=="frozen_reservoir_hydro_only":
            velocity=[0.,0.];omega=0.;position=record["initial_position"];angle=record["initial_angle"]
            max_linear=max_angular=max_force_component=max_torque_component=0.
            inferred_masses=[];inferred_inertias=[]
            for row in rows:
                expected=[velocity[k]+(row["applied_impulse"][k]+record["manual_gravity_impulse"][k])/record["mass"] for k in [0,1]]
                max_linear=max(max_linear,math.dist(expected,row["velocity"]))
                max_angular=max(max_angular,abs(omega+row["applied_torque"]/record["inertia"]-row["omega"]))
                dv=row["velocity"][1]-velocity[1]
                dw=row["omega"]-omega
                if abs(dv)>.01:inferred_masses.append((row["applied_impulse"][1]+9.1)/dv)
                if abs(row["applied_torque"])>.01 and abs(dw)>1e-8:inferred_inertias.append(row["applied_torque"]/dw)
                if record["buoyancy_oracle"]:
                    area,moment=polygon_wet_integrals(record["rectangles"],position,angle)
                    factor=.02*156*record["dt"]
                    expected_impulse=[row["resistance"][0],row["resistance"][1]-factor*area]
                    expected_torque=row["resistance_torque"]-factor*moment
                    max_force_component=max(max_force_component,math.dist(expected_impulse,row["applied_impulse"]))
                    max_torque_component=max(max_torque_component,abs(expected_torque-row["applied_torque"]))
                velocity=row["velocity"];omega=row["omega"];position=row["position"];angle=row["angle"]
            result.update(max_impulse_velocity_residual=max_linear,max_torque_omega_residual=max_angular,
                          independently_inferred_mass_median=statistics.median(inferred_masses) if inferred_masses else None,
                          independently_inferred_inertia_median=statistics.median(inferred_inertias) if inferred_inertias else None,
                          oracle_replacement_force_residual=max_force_component,
                          oracle_replacement_torque_residual=max_torque_component)
            if record["fixture"].startswith("frozen_float_"):result["independent_midpoint_root"]=model_root(record["rectangles"])
        reduced.append(result)
    spreads={}
    for prefix in ["frozen_float_","oracle_float_"]:
        selected=[r["tail_mean_y"] for r in reduced if r["fixture"].startswith(prefix)]
        spreads[prefix]=max(selected)-min(selected)
    output={"schema":"cybersand.rr002.structural.hydro-independent-review.v1",
            "evidence_class":"independent_reduction_of_retained_dynamic_evidence",
            "input_sha256":hashlib.sha256(raw).hexdigest(),"source_file":args.input.name,
            "reviewer_source_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "results":reduced,"cover_spreads":spreads,
            "analytic_flat_plane_equilibrium_y":96+3.5/.02/24-6,
            "limitations":["This reduction does not execute the runtime or independently reproduce its timing.",
              "Mass/inertia metadata are intended values; actual backend parameter readback remains a strengthening control.",
              "Impulse residuals include float32 rounding and any actual collision in the wall trajectories.",
              "Within-trajectory sample counts are not independent trial replication.",
              "Midpoint formula is restricted to the unoccluded horizontal Current field."]}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(output,indent=2)+"\n")
    print(json.dumps({"records":len(reduced),"cover_spreads":spreads,"output":str(args.output)}))


if __name__=="__main__":main()
