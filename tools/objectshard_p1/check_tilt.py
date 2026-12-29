"""Fail closed on actual native clearance, eight surviving grains and continued load."""
import json,sys,math
from pathlib import Path
def check(ok,why):
    if not ok: raise ValueError(why)
def evaluate(d):
    check(d["classification"]=="RECORDED_NOT_ADJUDICATED","unaccepted")
    check([x["accepted_at_solver"] for x in d["operator_actions"]]==[152,184,680,1096],"stages")
    check(len(d["post"])==166 and all(r["interval"]["accepted"] and r["solver"]==160+8*i for i,r in enumerate(d["post"])),"outer sequence")
    check(len(d["support_events"])==1 and all(x["withdraw"]["committed"] and x["before_roster"]==x["after_roster"] and x["step_before"]==x["step_after"] and x["tick_before"]==x["tick_after"] for x in d["support_events"]),"support")
    rows=[x for x in d["witness"] if x["phase"]=="native" and x["solver"]>=184]
    lanes=d["egress_roster"]
    for seq in rows,lanes:
        check([x["solver"] for x in seq]==list(range(184,1481)),"gap or duplicate")
    x0,x1=rows[0]["c_x"]
    grains=set(range(50,58))
    cleared=[]
    for x,r in zip(rows,lanes):
        lane={int(g["serial"]):g for g in r["lane"]}
        check(len(lane)==len(r["lane"]) and grains<=lane.keys(),"custody")
        check(x["receipt_reason"] in ("native_segment_committed","native_segment_response_committed"),"refusal")
        if x["solver"]==184:check({lane[k]["position"][0] for k in grains}==set(range(252,260)),"setup")
        fixed=True
        for k in grains:
            g=lane[k]
            check(g["material"]==43,"changed material")
            q=g["subcell_position_q"][0]/256
            fixed &= q+.5<=x0 or q-.5>=x1
        if fixed:cleared.append(x["solver"])
        if x["solver"]>=813:
            check(fixed and min(x["c_x"][1],x["r_x"][1])-max(x["c_x"][0],x["r_x"][0])>=6 and x["gap"]>=1 and x["rubble_cells"]==0 and x["direct_contacts"]==0 and x["pairs"]==rows[813-184]["pairs"],"path or late load")
    check(cleared and all(x["pairs"]==rows[0]["pairs"] and x["direct_contacts"]==0 and
                           x["direct_impulse"]==[0,0] for x in rows if x["solver"]>=cleared[0]),"load after egress")
    seen=[]
    for x in d["certificate_capture"]:
        if x["phase"]!="native":continue
        cells={(i,j):v for i,j,v in x["observations"]}
        for g in x["lane"]:
            if int(g["serial"]) in grains:
                v=cells[tuple(g["position"])]
                check(v["owner"]=="World" and v["material"]==43 and v["ok"],"sampled World mismatch")
        seen.append(x["solver"])
    check({184,813,1096,1480}<=set(seen),"missing cell sample")
    drop=rows[-1]["c_pose"][1]-rows[1096-184]["c_pose"][1]
    check(math.isfinite(drop) and drop>=1,"no descent")
    return dict(tilt="PASS",first_out=cleared[0],clear_rows=668,release=1096,dy=drop,late_pairs=0,world_samples=seen)
if __name__=="__main__":print(json.dumps(evaluate(json.loads(Path(sys.argv[1]).read_bytes()))))
