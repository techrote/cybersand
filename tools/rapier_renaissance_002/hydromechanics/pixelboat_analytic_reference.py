#!/usr/bin/env python3
"""Source-pinned ideal flat-reservoir references for the authored Pixelboat hull.

This executes geometry and mechanics analysis, not the controller or fluid solver.
No inference of actual game handling or owner acceptance follows from the roots.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, math, pathlib, re, subprocess
import integration_model as integration

SOURCE=integration.DONOR
HERE=pathlib.Path(__file__).resolve().parent


def properties(rectangles,mass):
    area=sum(w*h for _,_,w,h in rectangles)
    cx=sum(x*w*h for x,_,w,h in rectangles)/area
    cy=sum(y*w*h for _,y,w,h in rectangles)/area
    centred=[(x-cx,y-cy,w,h) for x,y,w,h in rectangles]
    inertia=sum(mass*w*h/area*((w*w+h*h)/12+x*x+y*y) for x,y,w,h in centred)
    return area,(cx,cy),centred,inertia


def balanced_height(rectangles,angle,target):
    if not 0<target<sum(w*h for _,_,w,h in rectangles):
        raise ValueError("The bounded hydrostatic root requires partial immersion")
    points=[p for r in rectangles for p in integration.polygon(r,angle)]
    lo=-max(y for _,y in points)-1;hi=-min(y for _,y in points)+1
    for _ in range(70):
        mid=(lo+hi)/2
        if integration.exact(rectangles,angle,mid,"step")["area"]<target: lo=mid
        else: hi=mid
    phase=(lo+hi)/2
    return phase,integration.exact(rectangles,angle,phase,"step")


def equilibrium(rectangles,mass,density,centre_angle):
    target=mass/density
    lo,hi=centre_angle-.5,centre_angle+.5
    _,a=balanced_height(rectangles,lo,target);_,b=balanced_height(rectangles,hi,target)
    if a["first_moment_x"]*b["first_moment_x"]>0:
        return {"bracket":[lo,hi],"found":False,"reason":"No sign change in chosen bounded angular bracket"}
    for _ in range(70):
        mid=(lo+hi)/2;_,c=balanced_height(rectangles,mid,target)
        if a["first_moment_x"]*c["first_moment_x"]<=0: hi=mid
        else: lo=mid;a=c
    angle=(lo+hi)/2;phase,wrench=balanced_height(rectangles,angle,target)
    eps=1e-5
    _,left=balanced_height(rectangles,angle-eps,target);_,right=balanced_height(rectangles,angle+eps,target)
    # Derivative after vertical force re-equilibrates; not a full coupled mode.
    stiffness=density*156*(right["first_moment_x"]-left["first_moment_x"])/(2*eps)
    return {"found":True,"angle_radians":angle,"angle_degrees":math.degrees(angle),
            "com_y_relative_to_waterline":phase,"displaced_area":wrench["area"],
            "buoyancy_first_moment_x":wrench["first_moment_x"],
            "quasi_static_pitch_stiffness":stiffness,"restoring_under_quasi_static_heave":stiffness>0,
            "note":"Ideal sharp-plane hydrostatics only; pitch stiffness allows height to re-equilibrate"}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo",type=pathlib.Path,default=HERE.parents[2])
    parser.add_argument("--output",type=pathlib.Path,required=True)
    args=parser.parse_args();args.output.mkdir(parents=True,exist_ok=False)
    profile=subprocess.check_output(["git","show",SOURCE+":godot/scripts/pixelboat_profile.gd"],cwd=args.repo)
    text=profile.decode()
    found=re.findall(r'\{"center":Vector2\(([-\d.]+),([-\d.]+)\),"size":Vector2\(([-\d.]+),([-\d.]+)\)\}',text)
    if len(found)!=6: raise ValueError("Exact donor hull layout did not match the source parser")
    rectangles=[tuple(map(float,row)) for row in found]
    mass=float(re.search(r'const MASS: float = ([\d.]+)',text)[1])
    force=float(re.search(r'const FORCE: float = ([\d.]+)',text)[1])
    area,centroid,centred,inertia=properties(rectangles,mass)
    mount=(-26-centroid[0],4-centroid[1])
    reference={"area":area,"centroid_before_recenter":centroid,"rectangles_after_double_precision_recenter":centred,
        "mass":mass,"inertia_double_reference":inertia,"stern_mount_after_recenter":mount,
        "full_thrust_no_drag_acceleration":force/mass,"zero_trim_thrust_torque":-mount[1]*force,
        "full_thrust_no_drag_angular_acceleration":-mount[1]*force/inertia,
        "forward_to_full_throttle_seconds":1/2.4,"forward_to_full_reverse_seconds":2/2.4,
        "gentle_forward_force":force*.35,"reverse_force":-force*.55,
        "fully_submerged_buoyancy_force":.02*area*156,"weight_force":mass*156}
    roots=[]
    for multiplier in [.7,1.,1.6]:
        for centre in [0.,math.pi]:
            roots.append({"mass_multiplier":multiplier,"mass":mass*multiplier,"density":.02,
                "angular_bracket_centre":centre,**equilibrium(centred,mass*multiplier,.02,centre)})
    result={"schema":"rr002.pixelboat-analytic-reference.v1","classification":"executed theoretical geometry/hydrostatics analysis, not native simulation",
        "source_commit":SOURCE,"profile_sha256":hashlib.sha256(profile).hexdigest(),
        "apparatus_sha256":hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
        "integration_model_sha256":hashlib.sha256(pathlib.Path(integration.__file__).read_bytes()).hexdigest(),
        "recorded_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"reference":reference,"equilibria":roots,
        "limitations":["Double geometry differs slightly from Godot Vector2 construction","Ideal connected flat reservoir with sharp waterline",
            "No source midpoint bias, drag, Wave feedback, contacts or actuator transients","No handling or owner-hardware measurement",
            "Curated feel profiles change inertia/drag as well as mass; these roots vary mass alone"]}
    (args.output/"pixelboat-reference.json").write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    (args.output/"pixelboat-analytic-reference.py").write_bytes(pathlib.Path(__file__).read_bytes())
    (args.output/"integration-model.py").write_bytes(pathlib.Path(integration.__file__).read_bytes())
    (args.output/"pixelboat-profile.gd").write_bytes(profile)
    print(json.dumps({"area":area,"inertia":inertia,"roots":roots}));return 0


if __name__=="__main__": raise SystemExit(main())
