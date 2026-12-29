"""Check accepted backend poses, row custody and the optional landing and unloading trials."""
from pathlib import Path
import json
import math
import sys

def need(ok, reason):
    if not ok:
        raise ValueError(reason)

def read(path):
    return json.loads(path.read_bytes())

def native_rows(d):
    need(d["classification"]=="RECORDED_NOT_ADJUDICATED","route incomplete")
    start=d["fork"]["solver"]
    post=d["post"]
    rows=[x for x in d["witness"] if x["phase"]=="native"]
    w=[x for x in rows if x["solver"]>start]
    n=int(d["config"]["post_intervals"])
    need(len(post)==n and [x["solver"] for x in w]==list(range(start+1,start+n*8+1)),"step sequence")
    for i,p in enumerate(post):
        a=p["interval"]
        need(not p["stop"] and a["accepted"] and a["physics_step_after"]==p["solver"]==start+8*(i+1)
             and a["physics_step_before"]==p["solver"]-8 and a["native_tick_after"]==a["native_tick_before"]+1
             and a["consumed_delta"]==a["native_consumed_delta"]==1/60,"interval")
        x=w[8*i+7]
        for key,coord in [("receiver","r_pose"),("cargo","c_pose")]:
            need(all(p[key][k]==d["fork"][key][k] for k in ("id","rid","generation","body_generation"))
                 and x[coord]==[p[key][k] for k in ("x","y","rotation")],"accepted pose")
    total=49+int(d["config"]["brick_w"])+(9 if "chip_source" in d["config"] else 0)
    for x in w:
        need(x["receipt_reason"] in ("native_segment_committed","native_segment_response_committed"),"receipt")
        cells=x["custody"]
        need(sorted(c[0] for c in cells)==list(range(1,total+1)) and
             all(c[3:]==[43,"World",43] for c in cells) and len({tuple(c[1:3]) for c in cells})==total,"custody")
    return rows,w

def lift(d):
    rows,w=native_rows(d)
    # drive_from=2, after 16 accepted solver steps. Retain the initial accepted pose.
    w=w[15:]
    peak=lambda a:math.degrees(max(abs(x[a][2]) for x in w))
    tip=peak("c_pose")
    weight=None
    if "ballast" in d["config"] or "chip_source" in d["config"]:
        need(all(x["weight"][:2]==w[0]["weight"][:2] for x in w),"rigid identity")
        weight=math.degrees(max(abs(x["weight"][4]) for x in w))
    r,c=[w[0][k][1]-w[-1][k][1] for k in ("r_pose","c_pose")]
    bypass=sum(x["gap"]<.5 or not x["rubble_cells"] or x["direct_contacts"] or x["direct_impulse"]!=[0,0] for x in w)
    rewinds=sum(q["rewind"] and q["id"] in d["ids"].values() for x in w[1:] for q in x["responses"])
    passed=not bypass and min(r,c)>=1 and abs(r-c)<=1.5 and tip<=2 and (weight is None or weight<=2)
    weight_dx=None
    if weight is not None:
        weight_dx=.5*(sum(w[-1]["weight"][5:7])-sum(w[-1]["c_x"]))
    return dict(level=passed,receiver_rise=r,cargo_rise=c,tip_deg=tip,weight_tip_deg=weight,
                weight_x_offset=weight_dx,receiver_tip_deg=peak("r_pose"),end_deg=math.degrees(w[-1]["c_pose"][2]),
                rewinds=rewinds,bypass_rows=bypass,intervals=len(d["post"]),roster=len(w[-1]["custody"]))

def straight(d):
    _,w=native_rows(d)
    need(d["withdraw"]["committed"] and d["withdraw_gap"]["wall_count"]==0,"withdrawal")
    rows=w[31:]
    need(rows[0]["solver"]==184,"fork")
    splits=[]
    pre={x["solver"]:x for x in d["witness"] if x["phase"]=="solver"}
    for x in rows[1:]:
        need(abs(x["r_top"]-x["c_bottom"]-x["gap"])<1.e-6,"down-positive geometry")
        moves=[m for m in x["relocations"] if m[5:7]==[0,0]]
        if not moves:
            continue
        byid=lambda a:{int(g[3]):g for g in a["rubble_motion"]}
        previous=pre[x["solver"]]
        need(previous["tick"]==x["tick"] and previous["segment"]+1==x["segment"],"split stamp")
        prev_grains={int(g[3]):g for g in previous["before_motion"]}
        grains=byid(x)
        need(len(moves)==8 and sorted(m[0] for m in moves)==list(range(50,58))
             and sum(m[3]-m[1] for m in moves)==0,"one-sided split")
        for m in moves:
            old,new=prev_grains[m[0]],grains[m[0]]
            step=m[3]-m[1]
            need(old[:2]==m[1:3] and new[:2]==m[3:5] and m[2]==m[4] and abs(step) in (1,2)
                 and m[8:10]==[0,0] and old[2]==new[2] and old[5][0]+256*step==new[5][0]
                 and old[5][1]==new[5][1],"velocity, position or impulse")
        splits.append(x["solver"])
    gap=next((i for i,x in enumerate(rows) if x["gap"]>=1 and x["rubble_cells"]==0),None)
    clear=False
    if gap is not None:
        g=rows[gap:]
        clear=(len(g)>8 and all(x["gap"]>=1 and x["rubble_cells"]==0 and x["pairs"]==g[0]["pairs"]
               and x["direct_contacts"]==0 and x["direct_impulse"]==[0,0] for x in g)
               and g[-1]["c_v"][1]-g[0]["c_v"][1]>=.5*d["gravity"][1]*(len(g)-1)/480)
    arrests=[(x["solver"],q["arrest_source"]) for x in rows[1:] for q in x["responses"]
             if q["rewind"] and q["id"]==d["ids"]["cargo"]]
    return dict(clear=clear,opening=rows[gap]["solver"] if gap is not None else None,
                receiver=rows[-1]["r_pose"][1]-rows[0]["r_pose"][1],cargo=rows[-1]["c_pose"][1]-rows[0]["c_pose"][1],
                rewinds=len(arrests),first=arrests[:1],splits=splits,remaining=rows[-1]["rubble_cells"],
                pairs=[rows[gap]["pairs"] if gap is not None else None,rows[-1]["pairs"]])

def landing(d):
    x=next(x for x in d["witness"] if x["solver"]==109 and x["phase"]=="native")
    r,=x["responses"]
    a=x["relocations"]
    j=sum(m[9] for m in a)
    torque=sum((m[1]+.5-256)*m[9] for m in a)
    need(len(a)==8 and len({m[7] for m in a})==1 and abs((r["before"][1]-r["after"][1])*32-j)<1.e-4
         and abs((r["before"][2]-r["after"][2])*d["fork"]["cargo"]["inertia"]-torque)<1.e-4,"landing balance")
    return dict(impulses=[m[9] for m in a],omega=r["after"][2],torque=torque,step=x["solver"])

def assess(trial,reference,opened,old):
    tests={"level":{},"reference":{},"impact":{},"withdrawal":{}}
    for name,d in trial.items():
        if "withdraw_at" in d["config"]:
            tests["withdrawal"][name]=straight(d)
        elif name in ("left","right","bound","offset","offsetM"):
            tests["impact"][name]=lift(d)
        else:
            tests["level"][name]=lift(d)
    tests["reference"]={k:lift(d) for k,d in reference.items()}
    tests["landing"]=[landing(d["settled"]) for d in (reference,trial)]
    tests["withdrawal"].update(open=straight(opened),original=straight(old))
    w=tests["withdrawal"]
    bad=[k for k,v in tests["level"].items() if not v["level"]]
    bad.extend(k for k in ("open","slow","fast","shallow") if not w[k]["clear"])
    bad.extend(k for k in ("stopper","opposite","loose","original") if w[k]["opening"] is not None)
    if not (len(tests["level"])==11 and len(tests["impact"])==5 and len(tests["reference"])==7
            and tests["landing"][0]["torque"]!=0 and tests["landing"][1]["torque"]==0
            and len(set(tests["landing"][1]["impulses"]))==1 and w["open"]["splits"] and
            all(0<len(w[k]["splits"])<len(w["open"]["splits"]) for k in ("stopper","opposite"))
            and tests["impact"]["offset"]["end_deg"]*tests["impact"]["offsetM"]["end_deg"]<0):
        bad.append("controls")
    tests["failed"]=bad
    return tests
