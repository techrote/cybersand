#!/usr/bin/env python3
"""Execute all 405 real native precommit preparations and independently reduce.
No engine acknowledgements or matched trajectory credit.
"""
import argparse, hashlib, importlib.util, json, math, struct, subprocess, sys
from collections import Counter
from fractions import Fraction
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools/objectshard_m5/synthesis_qualification"))
from common_register import register, FIXTURE
def require(ok,msg):
    if not ok: raise ValueError(msg)
def canonical(x):
    return json.dumps(x,sort_keys=True,separators=(",",":")).encode()
def sha(p):
    with Path(p).open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()

def f32(value):
    rounded=struct.unpack("<f",struct.pack("<f",float(value)))[0]
    if isinstance(value,Fraction) and math.isfinite(rounded):
        # Avoid rational -> binary64 -> binary32 double rounding at a half-ULP
        # boundary. Compare exact rational distances to adjacent binary32s;
        # the low significand bit implements round-to-nearest, ties-to-even.
        bits=struct.unpack("<I",struct.pack("<f",rounded))[0]
        candidates=[]
        for b in (bits-1,bits,bits+1):
            if not 0<=b<=0xffffffff:continue
            v=struct.unpack("<f",struct.pack("<I",b))[0]
            if math.isfinite(v):candidates.append((abs(Fraction(v)-value),b&1,v))
        return min(candidates)[2]
    return rounded

def finite_scalar(value):
    return type(value) in (int,float) and math.isfinite(value)

def installed_unit_square_geometry(physical,points):
    """Exact actual collider cover, allowing a common local-origin offset."""
    expected=Counter(points);cover=Counter()
    try:
        shapes=physical["shapes"]
        require(isinstance(shapes,list) and bool(shapes),"Actual collision shapes missing")
        for shape in shapes:
            require(shape["type"]==4,"Nonrectangle actual shape")
            half=shape["half_extents"];transform=shape["transform"]
            require(len(half)==2 and len(transform)==6 and
                    all(finite_scalar(v) for v in half+transform),"Invalid rectangle scalar")
            hx,hy=half;a,b,c,d,x,y=transform
            require([a,b,c,d]==[1,0,0,1] and hx>0 and hy>0,"Noncanonical rectangle transform")
            bounds=[x-hx,y-hy,2*hx,2*hy]
            require(all(float(v).is_integer() for v in bounds),"Nonlattice rectangle")
            xx,yy,w,h=map(int,bounds)
            require(w*h<=len(points),"Rectangle exceeds immutable population")
            for y in range(yy,yy+h):
                for x in range(xx,xx+w):cover[x,y]+=1
        require(cover and sum(cover.values())==len(points),"Actual cover population")
        dx=min(x for x,y in cover)-min(x for x,y in expected)
        dy=min(y for x,y in cover)-min(y for x,y in expected)
        require(cover==Counter({(x+dx,y+dy):v for (x,y),v in expected.items()}),"Actual geometry differs")
        return {"pass":True,"local_offset":[dx,dy],"covered_unit_squares":len(cover)}
    except (KeyError,ValueError,TypeError,IndexError,OverflowError):
        return {"pass":False,"local_offset":None,"covered_unit_squares":len(cover)}

def ulp32(value):
    value=abs(float(value))
    if value==0.0:return 2.0**-149
    _,exponent=math.frexp(value)
    return 2.0**max(exponent-24,-149)

def scientific_mass_properties(physical,points,expected_world_com=None):
    """Independent scalar contract: exact lattice mechanics -> binary32 backend."""
    pts=list(points)
    require(bool(pts) and len(set(pts))==len(pts) and
            all(len(p)==2 and all(type(v) is int for v in p) for p in pts),"Mass-property population")
    n=len(pts)
    cx=sum((Fraction(2*x+1,2) for x,y in pts),Fraction())/n
    cy=sum((Fraction(2*y+1,2) for x,y in pts),Fraction())/n
    inertia=sum(((Fraction(2*x+1,2)-cx)**2+(Fraction(2*y+1,2)-cy)**2+Fraction(1,6)
                 for x,y in pts),Fraction())
    expected_i=f32(inertia)
    expected_inv_mass=f32(Fraction(1,n))
    expected_inv_i=f32(1/Fraction(expected_i))
    observed_i=physical.get("inertia")
    observed_inv_mass=physical.get("effective_inverse_mass")
    observed_inv_i=physical.get("effective_inverse_inertia")
    inertia_exact=finite_scalar(observed_i) and float(observed_i)==expected_i
    inv_mass_ok=finite_scalar(observed_inv_mass) and abs(float(observed_inv_mass)-expected_inv_mass)<=2*ulp32(expected_inv_mass)
    inv_i_ok=finite_scalar(observed_inv_i) and abs(float(observed_inv_i)-expected_inv_i)<=2*ulp32(expected_inv_i)
    # Selected addon 172c66f5 uses one binary32 reciprocal for these direct
    # state properties. Retain the previous 2-ULP observation, but qualify the
    # actual correctly rounded scalar rather than an unnecessary tolerance.
    inv_mass_exact=finite_scalar(observed_inv_mass) and float(observed_inv_mass)==expected_inv_mass
    inv_i_exact=finite_scalar(observed_inv_i) and float(observed_inv_i)==expected_inv_i
    mass_ok=finite_scalar(physical.get("mass")) and physical["mass"]==n
    geometry=installed_unit_square_geometry(physical,pts)
    local_expected=[f32(cx+geometry["local_offset"][0]),f32(cy+geometry["local_offset"][1])] if geometry["pass"] else None
    def exact_com(value):
        return (isinstance(value,list) and len(value)==2 and all(finite_scalar(v) for v in value)
                and local_expected is not None and value==local_expected)
    local_com_ok=exact_com(physical.get("com"))
    effective_com_ok=exact_com(physical.get("effective_local_com"))
    com_report=None;com_ok=True
    if expected_world_com is not None:
        observed=physical.get("world_com",[])
        scale=max([1.0]+[abs(float(v)) for v in expected_world_com])
        # A transformed COM uses a handful of binary32 scalar operations plus
        # trigonometric readback. Bound accumulated first-order roundoff; this
        # is independent of the observed error and is not fitted to the corpus.
        bound=16.0*(2.0**-23)*scale
        valid=(isinstance(observed,list) and len(observed)==2 and
               all(finite_scalar(v) for v in observed) and len(expected_world_com)==2 and
               all(finite_scalar(v) for v in expected_world_com))
        errors=[abs(float(a)-float(b)) for a,b in zip(observed,expected_world_com)] if valid else [math.inf,math.inf]
        com_ok=valid and all(error<=bound for error in errors)
        com_report={"observed":observed,"expected":expected_world_com,"absolute_error":errors,"forward_error_bound":bound,"pass":com_ok}
    return {
        "scalar":"IEEE-754 binary32 backend contract",
        "exact_rational_inertia":[inertia.numerator,inertia.denominator],
        "correctly_rounded_inertia":expected_i,
        "observed_inertia":observed_i,
        "inertia_exact_binary32":inertia_exact,
        "mass_exact":mass_ok,
        "installed_unit_square_geometry":geometry,
        "correctly_rounded_local_com":local_expected,
        "local_com_exact_binary32":local_com_ok,
        "effective_local_com_exact_binary32":effective_com_ok,
        "expected_inverse_mass":expected_inv_mass,
        "observed_inverse_mass":observed_inv_mass,
        "inverse_mass_within_2ulp":inv_mass_ok,
        "inverse_mass_exact_binary32":inv_mass_exact,
        "expected_inverse_inertia":expected_inv_i,
        "observed_inverse_inertia":observed_inv_i,
        "inverse_inertia_within_2ulp":inv_i_ok,
        "inverse_inertia_exact_binary32":inv_i_exact,
        "world_com":com_report,
        "pass":mass_ok and inertia_exact and inv_mass_exact and inv_i_exact and
               geometry["pass"] and local_com_ok and effective_com_ok and com_ok,
    }

def scientific_motion(physical,expected_velocity,expected_angle):
    observed=list(physical.get("velocity",[]))
    expected=[f32(v) for v in expected_velocity]
    rows=[]
    for index,want in enumerate(expected):
        got=float(observed[index]) if index<len(observed) and finite_scalar(observed[index]) else math.nan
        bound=4.0*ulp32(want)
        rows.append({"observed":got,"correctly_rounded":want,
                     "absolute_error":abs(got-want) if math.isfinite(got) else math.inf,
                     "forward_error_bound":bound,
                     "pass":math.isfinite(got) and abs(got-want)<=bound})
    pose=physical.get("pose",[])
    angle_got=pose[2] if len(pose)>=3 else None
    angle_want=f32(expected_angle);angle_bound=4.0*ulp32(angle_want)
    angle_ok=finite_scalar(angle_got) and abs(float(angle_got)-angle_want)<=angle_bound
    return {"scalar":"IEEE-754 binary32 backend contract","velocity":rows,
            "angle":{"observed":angle_got,"correctly_rounded":angle_want,
                     "forward_error_bound":angle_bound,"pass":angle_ok},
            "pass":len(observed)==len(expected) and all(r["pass"] for r in rows) and angle_ok}

def scientific_mass_property_negative_controls():
    points=[(0,0),(1,0)]
    exact_i=f32(Fraction(5,6))
    base={"mass":2,"inertia":exact_i,"effective_inverse_mass":f32(.5),
          "effective_inverse_inertia":f32(1.0/exact_i),"world_com":[1.0,.5],
          "com":[1.0,.5],"effective_local_com":[1.0,.5],
          "shapes":[{"type":4,"half_extents":[1.0,.5],"transform":[1,0,0,1,1,.5]}]}
    require(scientific_mass_properties(base,points,[1.0,.5])["pass"],"Scientific mass-property positive control")
    controls={}
    for key,value in (("mass",3),("inertia",f32(exact_i+1.0)),("effective_inverse_inertia",0.0),
                      ("effective_inverse_mass",f32(.5+ulp32(.5))),
                      ("world_com",[1.0,math.nan]),("effective_local_com",[1.0,.6]),
                      ("shapes",[{"type":4,"half_extents":[.5,1.0],"transform":[1,0,0,1,.5,1.0]}])):
        bad=dict(base);bad[key]=value
        require(not scientific_mass_properties(bad,points,[1.0,.5])["pass"],"Scientific mass-property negative control "+key)
        controls["incorrect_"+key]="REJECTED"
    return controls
def fixtures():
    rows=register()["cases"]
    spec=importlib.util.spec_from_file_location("frozen_original",FIXTURE)
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
    f=list(m.cases())
    require(len(f)==len(rows)==405,"Original denominator")
    for case,row in zip(f,rows):
        require(case["case_id"]==row["case_id"] and hashlib.sha256(canonical(case)).hexdigest()==row["fixture_sha256"],"Original identity")
    return [(case,row["fixture_sha256"]) for case,row in zip(f,rows)]
def encode(f,digest):
    values=[f["case_id"],digest,f["material_id"],f["native_workers"],f["occupied_cells"],*f["storage_origin"],
            f["angle_rad"],*f["velocity_cells_s"],f["omega_rad_s"],f["segments_per_interval"],f["native_intervals"],
            len(f["terrain_regions"]),int(f["blocked_deposition_cell"] is not None)]
    for t in f["terrain_regions"]:values.extend([t["material"],*t["rect"]])
    for p in f["cells"]:values.extend([p["x"],p["y"]])
    return " ".join(map(str,values))
def near(a,b):
    return math.isfinite(a) and math.isclose(a,b,rel_tol=1e-12,abs_tol=1e-10)
def reduce(row,f,digest):
    require(row["case_id"]==f["case_id"] and row["fixture_sha256"]==digest,"Native receipt identity")
    require(row["tick"]==row["captured_tick"]==row["world_tick_after_cancel"]==0 and row["owns_inventory"] is False and row["body_count"]==0 and row["cancelled"] and row["source_unchanged"],"Precommit/cancel frontier")
    require(all(type(x) is int and x>0 for x in row["handle"]),"Fresh handle")
    ox,oy=f["storage_origin"];bx,by,w,h=row["bounds"]
    expected={(p["x"],p["y"]):[p["material"],p["state_a"],p["state_b"],p["temperature"],1,p["incarnation"],p["birth"],p["due"]] for p in f["cells"]}
    actual={}
    for idx,*atom in row["atoms"]:
        require(0<=idx<w*h,"Native carrier index")
        pt=(bx+idx%w-ox,by+idx//w-oy)
        require(pt not in actual,"Duplicate atom")
        actual[pt]=atom
    require(actual==expected,"Exact native schedule/material/coordinate mismatch")
    require({(x,y):[m,a,b,t] for x,y,m,a,b,t in row["stored_source_before_cancel"]}=={p:v[:4] for p,v in expected.items()},"Actual World source mismatch")
    cover=Counter()
    for x,y,rw,rh in row["rectangles"]:
        require(0<=x<x+rw<=w and 0<=y<y+rh<=h,"Geometry bounds")
        for yy in range(y,y+rh):
            for xx in range(x,x+rw):cover[(bx+xx-ox,by+yy-oy)]+=1
    require(cover==Counter({p:1 for p in expected}),"Exact native rectangle cover")
    n=len(expected);cx=sum(x+.5 for x,y in expected)/n;cy=sum(y+.5 for x,y in expected)/n
    inertia=sum((x+.5-cx)**2+(y+.5-cy)**2+1/6 for x,y in expected)
    mass,lx,ly,observed_i=row["mass"]
    require(mass==n and near(lx,cx+ox-bx) and near(ly,cy+oy-by) and near(observed_i,inertia),"Native mass policy")
    x,y,angle,vx,vy,omega=row["pose"];ca,sa=math.cos(angle),math.sin(angle)
    require(all(near(a,b) for a,b in zip([x+ca*lx-sa*ly,y+sa*lx+ca*ly],f["initial_com_world"])),"World COM")
    require(near(angle,f["angle_rad"]) and all(near(a,b) for a,b in zip([vx,vy,omega],f["velocity_cells_s"]+[f["omega_rad_s"]])),"Native original pose")
    return {"case_id":f["case_id"],"fixture_sha256":digest,"native_precommit":"PASS","native_frontier":0,"original_schedule":"PASS","world_source_custody":"PASS","exact_structural_cover":"PASS","initial_motion_proposal":"PASS","obstructed_destination_defined":f["blocked_deposition_cell"] is not None,"selected_engine_execution":"NOT_RUN","exact_original_matched_execution":"NOT_RUN"}
def main():
    p=argparse.ArgumentParser();p.add_argument("--binary",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args()
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=True)
    cohort=fixtures();input_file=out/"original405-input.txt";input_file.write_text("\n".join(encode(f,d) for f,d in cohort)+"\n")
    log=out/"native-precommit.log"
    identity={"source":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),"tree":subprocess.check_output(["git","rev-parse","HEAD^{tree}"],cwd=ROOT,text=True).strip(),"binary_sha256":sha(a.binary),"input_sha256":sha(input_file)}
    with input_file.open("rb") as source,log.open("wb") as sink:
        proc=subprocess.run([str(a.binary.resolve())],cwd=ROOT,stdin=source,stdout=sink,stderr=subprocess.STDOUT,timeout=1200)
    require(proc.returncode==0,"Native actual process failed: "+str(proc.returncode)+"; "+log.read_text()[-2000:])
    raw=log.read_text().splitlines();prefix="ORIGINAL_PREPARED "
    records=[json.loads(x[len(prefix):]) for x in raw if x.startswith(prefix)]
    require(len(records)==405,"Native output denominator")
    reductions=[reduce(r,f,d) for r,(f,d) in zip(records,cohort)]
    neg=[json.loads(x.split(" ",1)[1]) for x in raw if x.startswith("ORIGINAL_NEGATIVE_CONTROL ")]
    require(len(neg)==1 and neg[0]==dict(ordinary_zero_tick=True,duplicate_cell=True,standalone=True,wrong_material=True),"Native adverse controls")
    import copy
    for mut in (lambda r:r["atoms"][0].__setitem__(6,2),lambda r:r["pose"].__setitem__(3,100.0),lambda r:r["rectangles"].clear(),lambda r:r.update(case_id="substitute")):
        candidate=copy.deepcopy(records[0]);mut(candidate)
        try:reduce(candidate,*cohort[0])
        except ValueError:continue
        raise ValueError("Independent adverse control accepted")
    require(sha(a.binary)==identity["binary_sha256"],"Native binary changed")
    result={**identity,"raw_log_sha256":sha(log),"native_precommit_pass":len(reductions),"actual_engine_matched_executions":0,"native_negative_controls":4,"reducer_negative_controls":4,"rows":reductions}
    (out/"native-precommit-reduction.json").write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print("ORIGINAL_NATIVE_PRECOMMIT "+json.dumps({k:v for k,v in result.items() if k!="rows"}),flush=True)
if __name__=="__main__":main()
