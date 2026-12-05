#!/usr/bin/env python3
"""Execute all 405 real native precommit preparations and independently reduce.
No engine acknowledgements or matched trajectory credit.
"""
import argparse, hashlib, importlib.util, json, math, subprocess, sys
from collections import Counter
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
