"""Independent checks for the rectangular J3 and mirror fixtures only."""
from math import sin,cos,isfinite
from pathlib import Path
import json,struct,sys

def require(ok, why):
    if not ok:
        raise ValueError(why)

def single(n):
    return struct.unpack("f",struct.pack("f",n))[0]

# Local rectangles from the original full-body fixture, in cells.
RECT={"receiver":(9,2.5,8,1.5), "cargo":(5,3,4,2)}

def audit(d, grains, angular):
    require(d["classification"]=="RECORDED_NOT_ADJUDICATED","incomplete")
    expected=320 if grains==17 else 64
    rows=[x for x in d["witness"] if x["phase"]=="native"]
    require([x["solver"] for x in rows]==list(range(153,153+expected)),"native sequence")
    bodies={d["fork"][k]["id"]: k for k in RECT}
    require(len(bodies)==2 and len(d["post"])==expected//8,"owners")
    trace={}
    for m in d["motion_trace"]:
        if m["solver_step"]<153: continue
        key=(m["solver_step"],m["id"],m["phase"])
        require(key not in trace and m["rid"]==d["fork"][bodies[m["id"]]]["rid"],"motion join")
        trace[key]=m
    for x in rows:
        require(x["receipt_reason"] in ("native_segment_committed","native_segment_response_committed"),"unaccepted")
        require(x["gap"]>=.5 and x["direct_contacts"]==0 and x["direct_impulse"]==[0,0] and x["rubble_cells"]>=1,"bypass")
        cells=x["custody"]
        require(sorted(g[0] for g in cells)==list(range(1,50+grains)) and
                all(g[3:]==[43,"World",43] for g in cells) and
                len(set(tuple(g[1:3]) for g in cells))==len(cells),"lost, substituted or duplicate grain")
    ledger={}
    for p in d["post"]:
        require(p["interval"]["accepted"] and not p["stop"] and p["solver"]==p["interval"]["physics_step_after"],"outer")
        for k in RECT:
            m=trace[p["solver"],d["ids"][k],"native"]
            require(all(m[t]==p[k][t] for t in ("x","y","rotation","rid")),"outer pose")
        for q in p["coupling"]["records"]:
            require(ledger.setdefault(q["serial"],q)==q,"ledger mutation")
    events=[]
    for q in ledger.values():
        if not (q["a_dv"][2] or q["b_dv"][2]): continue
        t=q["call"]
        require(q["kind"]=="pair" and q["normal"] in ([0,1],[0,-1]) and q["impulse"]>0 and
                q["energy_after"]<=q["energy_before"] and q["a"]!=q["b"],"bad impulse")
        x,y=q["chain"]
        g,=[g for g in rows[t-153]["custody"] if g[1:3]==[x,y]]
        require(g[0]>=50 and q["tick"]==rows[t-153]["tick"],"not a load grain or wrong stamp")
        arms=[]
        residual=budget=0.
        for key,sign in (("a",-1),("b",1)):
            k=bodies[q[key]]
            owner=d["fork"][k]
            require(owner["generation"]==q[key+"_generation"] and owner["body_generation"]==q[key+"_body_generation"]
                    and q[key+"_geometry_revision"]==1,"identity")
            pre,post=[trace[t,q[key],phase] for phase in ("solver","native")]
            require(pre["interval"]==post["interval"] and pre["segment"]+1==post["segment"]==rows[t-153]["segment"],"step")
            m,I=owner["mass"],owner["inertia"]
            j=sign*q["normal"][1]*q["impulse"]
            dw=q[key+"_dv"][2]
            require(post["omega"]==single(pre["omega"]+dw) and post["vy"]==single(pre["vy"]+j/m)
                    and post["vx"]==pre["vx"],"backend impulse")
            u,v,w,h=RECT[k]
            cx=post["x"]+u*cos(post["rotation"])-v*sin(post["rotation"])
            pivot=cx+I*dw/j
            arms.append(pivot)
            dx=pivot-pre["x"]
            dy=y+(k=="receiver")-pre["y"]
            c,s=cos(pre["rotation"]),sin(pre["rotation"])
            require(x<=pivot<=x+1 and abs(dx*c+dy*s-u)<=w+1e-7 and abs(-dx*s+dy*c-v)<=h+1e-7,"contact patch")
            # Impulse balance at the installed pose, about the same grain centre.
            # The backend stores float velocities. Bound each final rounding.
            lever=cx-(x+.5)
            residual+=I*(post["omega"]-pre["omega"])+lever*m*(post["vy"]-pre["vy"])
            budget+=(I*abs(post["omega"])+abs(lever)*m*abs(post["vy"]))*2**-23
        require(abs(arms[0]-arms[1])<1e-7 and abs(residual)<=budget+1e-9,"unbalanced")
        events.append(dict(step=t,grain=g[0],pivot=arms[0],impulse=q["impulse"],residual=residual,bound=budget))
    require(bool(events)==angular and len(set(e["step"] for e in events))==len(events),"missing or unexpected exchange")
    return dict(grains=grains,accepted=len(rows),min_gap=min(x["gap"] for x in rows),events=events)

if __name__=="__main__":
    for path in map(Path,sys.argv[1:]):
        print(path,audit(json.loads(path.read_bytes()),17 if "lift" in path.name else 10,not path.stem.endswith("_0")))
