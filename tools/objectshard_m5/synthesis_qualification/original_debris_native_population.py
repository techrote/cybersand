#!/usr/bin/env python3
"""Actual native original World and R5 debris-law population reduction."""
import argparse, json, subprocess, hashlib
from collections import Counter
from pathlib import Path
from original_initial_precommit import fixtures, encode, sha, require
def reduce(row,f,digest):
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
    require(row["q_scale"]==256 and row["gravity_q"]==9,"Frozen native law")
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
    previous=set();protected=[];bad_counts=[];bad_claims=[]
    for i,s in enumerate([initial]+row["rows"]):
        require(s["tick"]==i,"Exact native completed tick")
        ids={a[0] for a in s["claims"]}
        if not(len(ids)==len(s["claims"])==s["active"] and s["admitted"]==s["active"]+s["deposited"]+s["revoked"]==n and (i==0 or ids<=previous)):
            bad_claims.append(i)
        if s["counts"]!=wanted:bad_counts.append(i)
        for a in s["claims"]:
            require(a[5:9]==[f["material_id"],0,0,200],"Live claim actual native payload")
            if a[9]:protected.append([i,a[1],a[2],a[9]])
        previous=ids
    length=0 if f["blocked_deposition_cell"] is not None else f["native_intervals"]
    require(len(row["rows"])==row["final_tick"]==length,"Native interval denominator")
    return {"case_id":f["case_id"],"fixture_sha256":digest,"admission":row["admission"],"execution":row["execution"],"intervals":length,"represented_velocity":v,"original_velocity":f["velocity_cells_s"],"represented_gravity":126.5625,"original_gravity":60,"census_adverse":bad_counts,"claim_ledger_adverse":bad_claims,"protected_adverse":protected,"rigid_schedule":"NOT_REPRESENTED","original_matched_execution":"NOT_RUN"}
def main():
    p=argparse.ArgumentParser();p.add_argument("--binary",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args()
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=True)
    cohort=fixtures();inputs=out/"original405-input.txt";inputs.write_text("\n".join(encode(f,d) for f,d in cohort)+"\n")
    log=out/"native-debris.log";binary=a.binary.resolve();bsha=sha(binary)
    with inputs.open("rb") as src,log.open("wb") as dst:
        proc=subprocess.run([str(binary)],stdin=src,stdout=dst,stderr=subprocess.STDOUT,timeout=1200)
    require(proc.returncode==0,"Native process failure: "+log.read_text()[-2000:])
    marker="ORIGINAL_DEBRIS_NATIVE ";rows=[json.loads(l[len(marker):]) for l in log.read_text().splitlines() if l.startswith(marker)]
    require(len(rows)==405 and len({r["case_id"] for r in rows})==405,"Actual native population")
    results=[reduce(r,f,d) for r,(f,d) in zip(rows,cohort)]
    require(sha(binary)==bsha,"Native executable changed")
    summary={"source":subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip(),"tree":subprocess.check_output(["git","rev-parse","HEAD^{tree}"],text=True).strip(),"binary_sha256":bsha,"input_sha256":sha(inputs),"log_sha256":sha(log),"observed":len(results),"admission":dict(Counter(r["admission"] for r in results)),"completed":sum(r["intervals"]==120 for r in results),"intervals":sum(r["intervals"] for r in results),"census_failures":sum(bool(r.get("census_adverse")) for r in results),"claim_ledger_failures":sum(bool(r.get("claim_ledger_adverse")) for r in results),"protected_failures":sum(bool(r.get("protected_adverse")) for r in results),"exact_original_matched_executions":0}
    (out/"native-debris-reduction.json").write_text(json.dumps({**summary,"rows":results},indent=2,sort_keys=True)+"\n")
    print("ORIGINAL_DEBRIS_NATIVE_SUMMARY "+json.dumps(summary),flush=True)
if __name__=="__main__":main()
