#!/usr/bin/env python3
"""Actual native original World and R5 debris-law population reduction."""
import argparse, json, subprocess, hashlib
from collections import Counter
from pathlib import Path
from original_initial_precommit import fixtures, encode, sha, require
from ballistic_science import OriginalBallisticError
def reduce(row,f,digest,rational=False):
    require(row["case_id"]==f["case_id"] and row["fixture_sha256"]==digest and row["initial_tick"]==0,"Fixture/frontier mismatch")
    ox,oy=f["storage_origin"];target={(ox+a["x"],oy+a["y"]):[a["material"],a["state_a"],a["state_b"],a["temperature"],0] for a in f["cells"]}
    require({(x,y):[m,a,b,t,mask] for x,y,m,a,b,t,mask in row["authored_cells"]}==target,"Authored native cells")
    expected={}
    for t in f["terrain_regions"]:
        x,y,w,h=t["rect"]
        for yy in range(y,y+h):
            for xx in range(x,x+w):expected[xx,yy]=t["material"]
    for pt,a in target.items():
        require(pt not in expected,"Original source overlaps original terrain");expected[pt]=a[0]
    actual=row["world_nonempty"]
    require(len(actual)==len(expected) and {(x,y):m for x,y,m in actual}==expected,"Original actual World plane")
    require(row["q_scale"]==256,"Native q scale")
    if rational:
        require(row["gravity_q"]==64/15 and row["gravity_ratio"]==[64,15] and row["motion_law"]=="original_60_ballistic","Candidate law identity")
    else:
        require(row["gravity_q"]==9,"Frozen native law")
    if f["angle_rad"]!=0 or f["omega_rad_s"]!=0:
        require(row["admission"]=="REFUSED_ANGULAR_RIGID_STATE" and row["rows"]==[] and row["final_tick"]==0,"Unsupported original rigid rotation")
        return {"case_id":f["case_id"],"fixture_sha256":digest,"admission":row["admission"],"intervals":0,"original_matched_execution":"NOT_RUN"}
    require(row["admission"]=="ADMITTED_DISTINCT_LAW","Native adoption")
    counts=Counter(expected.values());wanted=[counts[1],counts[2],counts[f["material_id"]]]
    initial=row["initial"];n=len(target)
    require(initial["tick"]==0 and initial["admitted"]==initial["active"]==n and initial["deposited"]==initial["revoked"]==0,"Initial motion lease roster")
    require({(a[1],a[2]) for a in initial["claims"]}==set(target),"Native initial motion coordinates")
    require(len({tuple(a[3:5]) for a in initial["claims"]})==1,"Original initial translation")
    q=initial["claims"][0][3:5];v=[x*60/256 for x in q]
    require(all(abs(a-b)<=30/256 for a,b in zip(v,f["velocity_cells_s"])),"Native quantization bound")
    original_error=OriginalBallisticError(f["velocity_cells_s"],q) if rational else None
    previous=set();protected=[];bad_counts=[];bad_claims=[];free_flight_checks=0
    initial_claims={a[0]:a for a in initial['claims']}
    for i,s in enumerate([initial]+row["rows"]):
        require(s["tick"]==i,"Exact native completed tick")
        ids={a[0] for a in s["claims"]}
        if not(len(ids)==len(s["claims"])==s["active"] and s["admitted"]==s["active"]+s["deposited"]+s["revoked"]==n and (i==0 or ids<=previous)):
            bad_claims.append(i)
        if s["counts"]!=wanted:bad_counts.append(i)
        for a in s["claims"]:
            require(a[5:9]==[f["material_id"],0,0,200],"Live claim actual native payload")
            if a[9]:protected.append([i,a[1],a[2],a[9]])
        if rational:
            g,clamp,cx,cy,rx,ry=s["momentum"]
            require(g==s["gravity_q"],"Gravity ledger identity")
            require(sum(a[3] for a in s["claims"])==s["launch_q"][0]+cx+rx and sum(a[4] for a in s["claims"])==s["launch_q"][1]+g+clamp+cy+ry,"Integer represented momentum closure")
            for a in s["claims"]:
                require(len(a)==14 and a[10]//256==a[1] and a[11]//256==a[2] and abs(a[12])<=7 and abs(a[13])<=960,"Subcell custody and residual bounds")
                if s["contacts"]==0 and initial_claims[a[0]][4]*15+64*i<=2048*15:
                    b=initial_claims[a[0]]
                    require(a[4]*15+a[12]==b[4]*15+64*i,"Analytical free flight velocity")
                    require(a[11]*1920+a[13]==b[11]*1920+1920*b[4]*i+4096*i*i and a[10]==b[10]+b[3]*i,"Analytical free flight displacement")
                    original_error.observe(i,b[10:12],a[10:12],a[13],a[1:3])
                    free_flight_checks+=int(i>0)
        previous=ids
    length=0 if f["blocked_deposition_cell"] is not None else f["native_intervals"]
    require(len(row["rows"])==row["final_tick"]==length,"Native interval denominator")
    return {"case_id":f["case_id"],"fixture_sha256":digest,"admission":row["admission"],"execution":row["execution"],"intervals":length,"represented_velocity":v,"original_velocity":f["velocity_cells_s"],"represented_gravity":60 if rational else 126.5625,"original_gravity":60,"free_flight_checks":free_flight_checks,"original_state_error":original_error.result() if original_error else None,"census_adverse":bad_counts,"claim_ledger_adverse":bad_claims,"protected_adverse":protected,"rigid_schedule":"NOT_REPRESENTED","original_matched_execution":"NOT_RUN"}
def main():
    p=argparse.ArgumentParser();p.add_argument("--binary",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--rational-gravity",action="store_true");a=p.parse_args()
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=True)
    cohort=fixtures();inputs=out/"original405-input.txt";inputs.write_text("\n".join(encode(f,d) for f,d in cohort)+"\n")
    log=out/"native-debris.log";binary=a.binary.resolve();bsha=sha(binary)
    with inputs.open("rb") as src,log.open("wb") as dst:
        proc=subprocess.run([str(binary)]+(["--rational-gravity"] if a.rational_gravity else []),stdin=src,stdout=dst,stderr=subprocess.STDOUT,timeout=1200)
    require(proc.returncode==0,"Native process failure: "+log.read_text()[-2000:])
    marker="ORIGINAL_DEBRIS_NATIVE ";rows=[json.loads(l[len(marker):]) for l in log.read_text().splitlines() if l.startswith(marker)]
    require(len(rows)==405 and len({r["case_id"] for r in rows})==405,"Actual native population")
    results=[reduce(r,f,d,a.rational_gravity) for r,(f,d) in zip(rows,cohort)]
    if a.rational_gravity:
        require("RATIONAL_MOTION_ARITHMETIC_PASS 4916400" in log.read_text(),"Arithmetic domain witness")
        require(sum(r.get("free_flight_checks",0) for r in results)>0,"No actual analytical flight observations")
    require(sha(binary)==bsha,"Native executable changed")
    summary={"source":subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip(),"tree":subprocess.check_output(["git","rev-parse","HEAD^{tree}"],text=True).strip(),"binary_sha256":bsha,"input_sha256":sha(inputs),"log_sha256":sha(log),"observed":len(results),"admission":dict(Counter(r["admission"] for r in results)),"completed":sum(r["intervals"]==120 for r in results),"intervals":sum(r["intervals"] for r in results),"census_failures":sum(bool(r.get("census_adverse")) for r in results),"claim_ledger_failures":sum(bool(r.get("claim_ledger_adverse")) for r in results),"protected_failures":sum(bool(r.get("protected_adverse")) for r in results),"exact_original_matched_executions":0,"motion_law":"original_60_ballistic" if a.rational_gravity else "historical_q9","free_flight_checks":sum(r.get("free_flight_checks",0) for r in results)}
    (out/"native-debris-reduction.json").write_text(json.dumps({**summary,"rows":results},indent=2,sort_keys=True)+"\n")
    print("ORIGINAL_DEBRIS_NATIVE_SUMMARY "+json.dumps(summary),flush=True)
if __name__=="__main__":main()
