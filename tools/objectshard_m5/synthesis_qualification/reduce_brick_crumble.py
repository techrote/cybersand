#!/usr/bin/env python3
"""Independent exact custody and actual loaded-masonry mechanics oracle."""
from __future__ import annotations
import argparse, copy, json, math
from pathlib import Path
from canonical import digest_value, require
from reduce_engine import close, grid_integer, mass_properties, vector
from reduce_micro_material import reduce_micro_transfer
from reduce_micro_reuse import selected_transfer
from reduce_destruction_tools import PAYLOAD, as_array, claim_cohort, disposal, observed_snapshot, one_cut, paused, snapshot_payload, world_key

MARKER="M5_RENAISSANCE_CRUMBLE_RESULT "
CASE="M5-R13-gravity-brick-crumble-001"


def terrain_footprint(value):
    cells=set()
    for tile in value["full_snapshot"]["terrain_chunks"]:
        flat=as_array(tile["rectangles"])
        require(len(flat)%4==0,"Malformed terrain rectangle list")
        for i in range(0,len(flat),4):
            x,y,w,h=[grid_integer(v,"terrain rectangle") for v in flat[i:i+4]]
            require(w>0 and h>0 and w*h<=4096,"Unbounded terrain rectangle")
            added={(xx,yy) for yy in range(y,y+h) for xx in range(x,x+w)}
            require(not cells.intersection(added),"Duplicate terrain coverage");cells.update(added)
    require(cells=={(x,y) for y in range(224,228) for x in range(512)},"Exact native hard-floor footprint changed")


def physical(value,bodies,resources,gravity,terrain,compact=None):
    require(len(value["full_motion"])==16,"Missing actual full-motion cohort")
    observed={};contacts={"terrain":0,"full":0,"compact":0};bottom=-math.inf
    for row in value["full_motion"]:
        identity=digest_value(row["id"])
        require(identity in bodies and identity not in observed and row["direct_state_available"] is True and
                digest_value(row["resource_id"])==resources[identity] and digest_value(row["space_id"])==digest_value(value["space_id"]),
                "Wrong actual full resource/direct state")
        observed[identity]=row;body=bodies[identity];payload=snapshot_payload(body)
        mass,cx,cy,inertia=mass_properties([{"local_index":i,"role":p[4]} for i,p in payload.items()],body["width"])
        for name,expected in (("mass",mass),("inertia",inertia),("effective_inverse_mass",1/mass),("effective_inverse_inertia",1/inertia)):
            close(row[name],expected,"actual full "+name)
        close(body["mass"],mass,"Registry mass");close(body["inertia"],inertia,"Registry inertia")
        close(body["com_x"],cx,"Registry COM x");close(body["com_y"],cy,"Registry COM y")
        for name in ("com","effective_local_com"):
            for got,expected in zip(vector(row[name],2,name),(cx,cy)):close(got,expected,"actual full "+name)
        pose=vector(row["pose"],3,"full pose")+vector(row["velocity"],3,"full velocity")
        for got,name in zip(pose,("position_x","position_y","rotation","vx","vy","angular_velocity")):close(got,body[name],"completed full "+name)
        require(0<float(row["gravity_scale"])<=2,"Gravity-driven source was held stationary")
        if gravity is not None:close(row["gravity_scale"],gravity[identity],"preserved gravity")
        for rid in row["contacts"]:
            collider=digest_value(rid);require(collider>0,"Missing actual contact identity")
            if collider in terrain:contacts["terrain"]+=1
            elif collider in resources.values():contacts["full"]+=1
            elif collider==compact:contacts["compact"]+=1
            else:raise ValueError("Unknown actual contact resource")
        c,s=math.cos(pose[2]),math.sin(pose[2])
        for index in payload:
            y=pose[1]+s*(index%body["width"]+.5)+c*(index//body["width"]+.5)
            bottom=max(bottom,y);require(y<228,"Actual material crossed the four-cell floor's lower face")
    return observed,contacts,bottom


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures")==[] and len(report["records"])==1,"Actual loaded masonry execution failed")
    row=report["records"][0]
    require(row["case_id"]==CASE and len(row["falling"])==len(row["continuing"])==90,"Exactly90+90 completed gravity intervals required")
    require([e["label"] for e in row["events"]]==["actual-loaded-bottom-cut","actual-loaded-compact-release"],"Registered loaded destruction sequence changed")
    active={};initial,bodies,resources=observed_snapshot(row["initial"],active,16)
    key=world_key(row["initial"]);space=key[0];terrain_footprint(row["initial"])
    terrain={digest_value(x) for x in row["initial"]["terrain_resources"]}
    require(len(terrain)==32 and min(terrain)>0 and not terrain.intersection(resources.values()),"Actual terrain resource roster differs")
    require(initial["complete"][43]==816 and initial["native"][1]==2048 and sum(initial["native"])==2048 and sum(initial["complete"])==2864,
            "Registered initial exact material census changed")
    points=set()
    for body in bodies.values():
        require(body["structural"]==51 and body["rotation"]==0 and body["vx"]==body["vy"]==body["angular_velocity"]==0,"Initial source geometry/launch changed")
        x,y=grid_integer(body["position_x"],"source x"),grid_integer(body["position_y"],"source y")
        for index,payload in snapshot_payload(body).items():
            at=(x+index%body["width"],y+index//body["width"])
            require(at not in points and payload[:5]==(43,0,0,200,1),"Initial structural payload changed");points.add(at)
    expected={(72+c*100+x,218-r*6+y) for c in range(4) for r in range(4) for y in range(5) for x in range(11) if x!=5 or y==2}
    require(points==expected,"Actual four-column masonry authoring differs")
    parent=digest_value(row["parent_id"])
    require(parent==max(bodies,key=lambda i:(bodies[i]["position_y"],-bodies[i]["position_x"])),"Cut did not select the actual left bottom source")
    initial_motion,_,_=physical(row["initial"],bodies,resources,None,terrain)
    gravity={i:b["gravity_scale"] for i,b in initial_motion.items()}
    expected_full=dict(initial["full"]);expected_native=list(initial["native"]);expected_complete=list(initial["complete"])
    contacts={"terrain":0,"full":0,"compact":0};parent_floor=0;maximum_bottom=-math.inf;maximum_translation=0.;compact_contacts=0

    def snapshot(value,loaded=False):
        nonlocal maximum_bottom,maximum_translation,parent_floor,compact_contacts
        inv,bs,actual=observed_snapshot(value,active,16)
        require(world_key(value)==key and actual==resources and inv["full"]==expected_full and inv["native"]==expected_native and
                inv["complete"]==expected_complete and not claim_cohort(value["m5"]),"Unobserved material, resource or native-claim change")
        terrain_footprint(value)
        if loaded:
            require({digest_value(x) for x in value["terrain_resources"]}==terrain,"Actual terrain resources changed")
            compact=next(iter(active.values()))["resource"] if active else None
            observed,counts,bottom=physical(value,bs,resources,gravity,terrain,compact);maximum_bottom=max(maximum_bottom,bottom)
            for name,count in counts.items():contacts[name]+=count
            for i,b in observed.items():maximum_translation=max(maximum_translation,math.dist(b["pose"][:2],initial_motion[i]["pose"][:2]))
            if active:
                parent_floor+=sum(digest_value(rid) in terrain for rid in observed[parent]["contacts"])
                for actual in value["actual_physical"]:
                    for rid in actual["contacts"]:
                        collider=digest_value(rid)
                        require(collider in terrain or collider in resources.values(),"Unknown actual compact contact")
                        compact_contacts+=1
        return inv,bs

    previous=row["initial"]
    for value in row["falling"]:
        require(value["tick"]==previous["tick"]+1 and value["physics_step"]==previous["physics_step"]+4,"Precut shared clock skipped/duplicated")
        snapshot(value,True);previous=value
    snapshot(row["before_cut"],True);paused(previous,row["before_cut"])
    cut,transfer=row["events"];before,_=snapshot(cut["before"]);paused(row["before_cut"],cut["before"])
    after,_,actual=observed_snapshot(cut["after"],{},16)
    removed,payload=one_cut(cut["before"],cut["after"],before,after,parent)
    require(actual==resources and expected_full.pop(removed)==payload,"Loaded cut changed actual source resource/payload")
    expected_complete[43]-=1;snapshot(cut["after"]);snapshot(transfer["before"]);paused(cut["after"],transfer["before"])
    receipt=selected_transfer(transfer["receipt"])
    require(transfer["destination"]=="compact" and transfer["queued"].get("accepted") is True and 0<len(transfer["pumps"])<=32 and
            receipt.get("accepted") is True and len(transfer["after"]["actual_physical"])==1,"Bounded actual compact transition did not complete")
    source,reduced=reduce_micro_transfer(receipt,transfer["after"]["actual_physical"][0],"coherent_micro")
    observation=receipt["microfragment"]["observation"];tx=digest_value(receipt["transaction"])
    require(source["count"]==25 and digest_value(source["capture"]["source_id"])==parent and source["resource"]==resources[parent] and
            source["space"]==space and receipt["micro_slot"]==0,"Actual loaded source does not debit the exact25-cell component")
    wake=receipt["source_geometry_wake"]
    prior=next(b for b in transfer["before"]["full_snapshot"]["shards"] if digest_value(b["id"])==parent)
    require(digest_value(wake["resource_id"])==resources[parent] and wake["completed_tick"]==transfer["before"]["tick"] and
            wake["physics_step"]==transfer["before"]["physics_step"] and wake["sleeping_before"] is prior["sleeping"] and
            wake["sleeping_after"] is False and wake["unchanged_pose_and_velocity"] is True and
            wake["reason"]=="changed_geometry_contact_support","Exact retained-source geometry wake acknowledgement is missing or changes identity/time")
    active[tx]={"source":source,"resource":digest_value(observation["resource_id"]),"generation":digest_value(observation["destination_generation"]),
                "slot":0,"observation":observation}
    for atom in source["capture"]["atoms"]:
        require(expected_full.pop((parent,atom["source_index"]),None)==tuple(atom[k] for k in PAYLOAD),"Compact credit lacks exact source debit")
    snapshot(transfer["after"]);paused(transfer["before"],transfer["after"]);previous=transfer["after"]
    for value in row["continuing"]:
        require(value["tick"]==previous["tick"]+1 and value["physics_step"]==previous["physics_step"]+4,"Postcut shared frontier skipped/duplicated")
        snapshot(value,True);previous=value
    snapshot(row["final"],True);paused(previous,row["final"])
    require(maximum_translation>0.5 and contacts["terrain"]>0 and contacts["full"]>0 and parent_floor>0 and compact_contacts>0 and
            expected_complete[43]==815 and len(expected_full)==790,"Actual gravity, retained-parent floor support or multiscale contacts are missing")
    require(row["owner_retired"] is True and row["helper_resources_retired"] is True,"Actual whole-owner resources did not retire")
    disposal(row["whole_owner_retirement"],active,row["final"]["tick"],space)
    return {"schema":"cybersand.m5.renaissance.brick-crumble-reduction.v1","ok":True,"case_id":CASE,
            "shared_intervals_before_cut":90,"shared_intervals_after_cut":90,"mechanical_segments":4,"full_bodies":16,
            "exact_cut_sinks":1,"final_full_atoms":790,"compact_atoms":25,"native_wall_cells":2048,
            "complete_material_custody":"PASS","actual_full_mass_com_inertia_pose":"PASS","actual_compact_transfer":reduced,
            "verified_retained_source_wake":wake,"actual_full_contact_observations":contacts,
            "postcut_parent_terrain_contact_observations":parent_floor,"actual_compact_contact_observations":compact_contacts,
            "maximum_full_translation_cells":maximum_translation,"maximum_occupied_full_cell_center_y":maximum_bottom,"floor_lower_face_y":228,
            "actual_whole_owner_disposal":"PASS","scope":"Actual loaded cut and continuing selected mechanics; no general CCD, calibrated mechanics or owner hardware acceptance",
            "source_runtime_custody":"REQUIRES_EXACT_EXTERNAL_MANIFEST"}


def adverse(report):
    def remove_parent_support(row):
        terrain={digest_value(x) for x in row["initial"]["terrain_resources"]};parent=digest_value(row["parent_id"])
        for sample in row["continuing"]+[row["final"]]:
            for body in sample["full_motion"]:
                if digest_value(body["id"])==parent:body["contacts"]=[x for x in body["contacts"] if digest_value(x) not in terrain]
    controls={
        "shortened-precut":lambda r:r["falling"].pop(),
        "shortened-postcut":lambda r:r["continuing"].pop(),
        "native-clock":lambda r:r["continuing"][0].__setitem__("tick",99999),
        "mechanical-clock":lambda r:r["falling"][0].__setitem__("physics_step",99999),
        "native-floor-census":lambda r:r["continuing"][0]["inventory"]["world_material_counts"].__setitem__(1,0),
        "full-mass":lambda r:r["continuing"][0]["full_motion"][0].__setitem__("mass",1),
        "full-inertia":lambda r:r["continuing"][0]["full_motion"][0].__setitem__("inertia",1),
        "full-com":lambda r:r["continuing"][0]["full_motion"][0].__setitem__("com",[0,0]),
        "full-pose":lambda r:r["continuing"][0]["full_motion"][0]["pose"].__setitem__(1,250),
        "full-gravity":lambda r:r["falling"][0]["full_motion"][0].__setitem__("gravity_scale",0),
        "full-resource":lambda r:r["falling"][0]["full_motion"][0].__setitem__("resource_id","99999"),
        "full-shape-basis":lambda r:r["continuing"][0]["full_physical"][0]["geometry"][0].__setitem__("basis",[0,1,-1,0]),
        "declared-floor-hole":lambda r:r["continuing"][0]["full_snapshot"]["terrain_chunks"][24].__setitem__("rectangles",[]),
        "compact-mass":lambda r:r["continuing"][0]["actual_physical"][0].__setitem__("mass",1),
        "retained-parent-floor-contact-missing":remove_parent_support,
        "unregistered-compact-contact":lambda r:r["continuing"][0]["actual_physical"][0]["contacts"].append("99999"),
        "missing-source-wake":lambda r:r["events"][1]["receipt"].pop("source_geometry_wake"),
        "wake-wrong-resource":lambda r:r["events"][1]["receipt"]["source_geometry_wake"].__setitem__("resource_id","99999"),
        "wake-invented-step":lambda r:r["events"][1]["receipt"]["source_geometry_wake"].__setitem__("physics_step",99999),
        "wake-still-sleeping":lambda r:r["events"][1]["receipt"]["source_geometry_wake"].__setitem__("sleeping_after",True),
        "wake-changed-pose":lambda r:r["events"][1]["receipt"]["source_geometry_wake"].__setitem__("unchanged_pose_and_velocity",False),
        "missing-owner-disposal":lambda r:r.__setitem__("owner_retired",False),
        "leaked-helper-resource":lambda r:r.__setitem__("helper_resources_retired",False),
    }
    names=[]
    for name,mutate in controls.items():
        altered=copy.deepcopy(report);mutate(altered["records"][0])
        try:reduce_report(altered)
        except (ValueError,KeyError,TypeError,IndexError,StopIteration):names.append(name)
        else:raise ValueError("Loaded masonry adverse evidence accepted: "+name)
    return names


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("input",type=Path)
    parser.add_argument("--output",type=Path);parser.add_argument("--adverse",action="store_true");args=parser.parse_args()
    raw=args.input.read_text()
    if raw.lstrip().startswith("{"):report=json.loads(raw)
    else:
        rows=[line[len(MARKER):] for line in raw.splitlines() if line.startswith(MARKER)]
        require(len(rows)==1,"Missing/duplicate actual loaded-masonry terminal");report=json.loads(rows[0])
    result=reduce_report(report)
    if args.adverse:result["adverse_controls"]=adverse(report)
    text=json.dumps(result,indent=2,sort_keys=True)+"\n"
    if args.output:args.output.write_text(text)
    else:print(text,end="")


if __name__=="__main__":main()
