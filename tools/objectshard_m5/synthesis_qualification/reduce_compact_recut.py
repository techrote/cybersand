"""Independent actual-RID, material, split-kinematics and recovery reduction.

Existing 1e-5 readback comparisons apply to mass/geometry/pose observations.
No continuing-trajectory equivalence tolerance is defined.
"""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import json
import math
from pathlib import Path
from canonical import digest_value, require, verify_capture
from reduce_engine import atoms, capture, close, mass_properties, vector
from reduce_matched_contacts import source_atoms

MARKER = "M5_COMPACT_RECUT_RESULT "
PHASES = ["Child0Reserved","Reserved","Frozen","Child0Installed","Installed","Credited","ResourceRetired","Complete"]
FAULTS = ["Child0Reserved","Reserved","Frozen","Child0Installed","Installed","Credited","ResourceRetired"]


def read_log(path):
    result=None
    for line in path.open(encoding="utf-8"):
        require(not line.startswith(("SCRIPT ERROR:","ERROR:")),"Actual-engine script/runtime error retained")
        if line.startswith(MARKER):
            require(result is None,"Duplicate recut terminal")
            result=json.loads(line[len(MARKER):])
    require(result is not None,"Missing recut terminal")
    return result


def grid(value):
    require(isinstance(value,(int,float)) and math.isfinite(value) and value==int(value),"Noninteger occupied geometry")
    return int(value)


def material_tuple(a):
    return (a["material"],a["state_a"],a["state_b"],a["temperature"],a["role"],a["incarnation"],
            digest_value(a["birth_tick"]),digest_value(a["next_due_tick"]))


def cells(items,width):
    return [(a["local_index"]%width,a["local_index"]//width) for a in items]


def geometry(p,occupied):
    require(occupied and len(occupied)==len(set(occupied)),"Missing distinct exact occupied cells")
    mass=len(occupied);cx=sum(x+.5 for x,y in occupied)/mass;cy=sum(y+.5 for x,y in occupied)/mass
    inertia=sum((x+.5-cx)**2+(y+.5-cy)**2+1/6 for x,y in occupied)
    for key,wanted in (("mass",mass),("inertia",inertia)):close(p[key],wanted,"recut occupied "+key)
    for got,wanted in zip(p["com"],(cx,cy)):close(got,wanted,"recut local COM")
    coverage=Counter();shape_ids=[]
    for shape in p["shapes"]:
        require(shape["type"]==4 and digest_value(shape["resource_id"])>0,"Missing actual rectangle shape")
        half=vector(shape["half_extents"],2,"half extents");transform=vector(shape["transform"],6,"shape transform")
        require(transform[:4]==[1,0,0,1],"Nonaxis local rectangle")
        x,y=grid(transform[4]-half[0]),grid(transform[5]-half[1]);w,h=grid(2*half[0]),grid(2*half[1])
        require(w>0 and h>0,"Empty actual rectangle")
        for yy in range(y,y+h):
            for xx in range(x,x+w):coverage[(xx,yy)]+=1
        shape_ids.append(digest_value(shape["resource_id"]))
    require(coverage==Counter(occupied),"Actual collision coverage differs from material")
    require(p["ccd"]==1 and p["mode"] in (0,2),"Selected mechanics policy missing")
    if p["mode"]==2:
        require(p["layer"]==p["mask"]==1 and digest_value(p["space_id"])>0 and p["direct_state_available"],"Missing actual installed resource")
        close(p["effective_inverse_mass"],1/mass,"actual inverse mass")
        close(p["effective_inverse_inertia"],1/inertia,"actual inverse inertia")
        for got,wanted in zip(p["effective_local_com"],(cx,cy)):close(got,wanted,"actual effective COM")
    else:
        require(p["layer"]==p["mask"]==0 and digest_value(p["space_id"])==0 and p["velocity"]==[0,0,0],"Frozen/prepared resource active")
    return [mass,cx,cy,inertia],shape_ids


def snapshot(row,check_geometry=True):
    inventory=row["inventory"];status=row["m5"];counts=list(inventory["world_material_counts"])
    require(len(counts)==256 and len(status["microfragments"])==4 and status["ordinary_full_body_limit"]==16 and
            status["microfragment_capacity_slots"]==4 and status["microfragment_capacity_atoms"]==256 and
            status["microfragment_capacity_shapes"]==64,"Changed fixed authoritative capacity")
    require(not inventory["held_atoms"],"Split invented additional material hold")
    full_atoms=[];full_rids=set()
    require(len(row["full_physical"])==len(row["full_resources"])==16,"Complete existing full roster missing")
    for full in row["full_physical"]:
        native=next(s for s in row["native_shards"] if digest_value(s["id"])==digest_value(full["id"]))
        require(native["owns_inventory"] and native["has_body"] and not native["geometry_pending"],"Full authority or geometry changed")
        data=source_atoms(native)
        items=[dict(zip(("material","state_a","state_b","temperature","role","incarnation"),value),local_index=index) for index,value in data.items()]
        payload=full["payload"]
        if payload.get("accepted"):
            exported=atoms(payload["source"]["atoms"])
            require(payload["source"]["owns_inventory"] and not payload["owns_material"] and
                    digest_value(payload["source"]["id"])==digest_value(full["id"]),"Full schedule identity changed")
            require({a["local_index"]:material_tuple(a)[:6] for a in exported}==data,"Full exact schedules differ from native material")
        else:
            require(status["compact_split"]["pending"] and payload.get("reason")=="full_payload_completed_frontier_required", "Unexpected full diagnostic refusal")
        rid=digest_value(full["physical"]["resource_id"]);require(rid>0 and rid not in full_rids,"Duplicate full RID")
        full_rids.add(rid)
        if check_geometry:geometry(full["physical"],cells(items,native["width"]))
        full_atoms.extend((digest_value(full["id"]),a["local_index"],a["material"],a["state_a"],a["state_b"],a["temperature"],a["role"],a["incarnation"]) for a in items)
    census_full=[(digest_value(a["source_id"]),a["local_index"],a["material"],a["state_a"],a["state_b"],a["temperature"],a["role"],a["incarnation"]) for a in inventory["coherent_atoms"]]
    require(Counter(full_atoms)==Counter(census_full) and len(full_atoms)==229,"Complete full payload census differs")
    for a in inventory["coherent_atoms"]:counts[a["material"]]+=1
    active=[];compact_atoms=[]
    for slot,micro in enumerate(status["microfragments"]):
        require(micro["slot"]==slot and micro["capacity_atoms"]==64 and micro["capacity_shapes"]==16,"Compact slot envelope changed")
        if micro["active"]:
            active.append(micro);items=atoms(micro["inventory"])
            require(0<len(items)<=64 and not micro["quarantined"] and not micro["world_credited_atoms"],"Invalid live material owner")
            require(digest_value(micro["completed_native_tick"])==row["tick"],"Compact native completion stale")
            require(row["tick"]-digest_value(micro["observation"]["completed_tick"]) in (0,1) and
                    digest_value(micro["observation"]["physics_step"])==row["physics_step"],"Completed solver frontier stale")
            compact_atoms.extend(micro["inventory"])
        else:require(micro["inventory"]==[],"Inactive slot duplicates material")
        for a in micro["inventory"]:counts[a["material"]]+=1
    require(compact_atoms==inventory["micro_atoms"] and counts==inventory["complete_material_counts"],"Exact complete material custody differs")
    require(len(active)==status["microfragment_count"] and len(compact_atoms)==status["microfragment_atoms"],"Authoritative compact count differs")
    for a in [*inventory["coherent_atoms"],*compact_atoms]:
        require(a["material"]==43 and a["state_a"]==a["state_b"]==0 and a["temperature"]==200 and a["role"]==1,"Silent material/state expansion")
    accounting=row["accounting"]
    for m in range(1,256):
        expected=sum(accounting[k][m] for k in ("setup_created","authored_created","world_tick_delta","created"))-sum(
            accounting[k][m] for k in ("authored_destroyed","destroyed","expired","reset_disposed"))
        require(expected==counts[m],"Lifetime authored/material accounting disagrees")
    raws=row["raw_resources"];require(len(raws)<=4,"Temporary resources exceed four slots")
    raw_ids=set();dimensions=set();references=0
    for raw in raws:
        rid=digest_value(raw["resource_id"]);require(rid>0 and rid not in raw_ids and rid not in full_rids,"Foreign/duplicate compact RID")
        raw_ids.add(rid);rect=raw["rectangles"];require(0<len(rect)<=64 and len(rect)%4==0,"Raw rectangle capacity")
        for index in range(0,len(rect),4):dimensions.add(tuple(rect[index+2:index+4]));references+=1
        if "physical" in raw and check_geometry:
            geometry(raw["physical"],list(zip(raw["occupied"][::2],raw["occupied"][1::2])))
            require(digest_value(raw["physical"]["resource_id"])==rid,"Actual compact RID differs")
        elif "actual_retirement" in raw:
            require(raw["actual_retirement"]["body_freed"] and digest_value(raw["actual_retirement"]["resource_id"])==rid,"Missing freed-resource receipt")
    helper=row["helper"]
    require(helper["pooled_shapes"]==len(dimensions) and helper["pooled_shape_references"]==references and
            helper["authoritative_material_cells"]==0,"Pooled references or material authority differ")
    for micro in active:
        observation=micro["observation"];rid=digest_value(observation["resource_id"])
        require(rid in raw_ids,"Live material lacks actual RID")
        raw=next(r for r in raws if digest_value(r["resource_id"])==rid)
        require(Counter(zip(raw["occupied"][::2],raw["occupied"][1::2]))==
                Counter(cells(micro["inventory"],grid(micro["bounds"][2]))),"Raw occupied material identity differs")
        if check_geometry:
            p=raw["physical"];wanted=observation["pose"]
            if p["mode"]==0:
                split=status["compact_split"]
                require(split["pending"] and split["source_slot"]==micro["slot"] and
                        split["phase"] in ("Frozen","Installed"),"Authoritative compact frozen outside split barrier")
                wanted=wanted[:3]+[0,0,0]
            for got,value in zip(p["pose"]+p["velocity"],wanted):close(got,value,"actual completed compact observation")
    return counts,active


def point_motion(pose,mass,point):
    x,y,angle,vx,vy,omega=pose;cs=math.cos(angle);sn=math.sin(angle)
    px=x+cs*point[0]-sn*point[1];py=y+sn*point[0]+cs*point[1]
    dx=point[0]-mass[1];dy=point[1]-mass[2]
    return [px,py,vx-omega*(sn*dx+cs*dy),vy+omega*(cs*dx-sn*dy)]


def plan(split,before):
    require(split["pending"] and split["phase"] in ("Prepared","Reserved","Frozen","Installed","Credited","ResourceRetired"),"Missing pending split")
    slot=split["source_slot"];source=before["m5"]["microfragments"][slot]
    require(source["active"] and source["observation"]==split["source"] and source["inventory"]==split["source_atoms"] and
            source["bounds"]==split["source_bounds"],"Split source does not name exact occupied generation")
    require(digest_value(split["completed_native_tick"])==before["tick"],"Prepared native frontier mismatch")
    original={a["source_index"]:a for a in atoms(split["source_atoms"])}
    removed=split["removed"];require(removed["source_index"] in original and material_tuple(removed)==material_tuple(original[removed["source_index"]]),"Authored sink is not an exact original atom")
    require(removed["local_index"]==original[removed["source_index"]]["local_index"],"Wrong erased occupied coordinate")
    parent_mass=mass_properties(list(original.values()),grid(split["source_bounds"][2]))
    for got,wanted in zip(split["source_mass"],parent_mass):close(got,wanted,"source compact mass")
    children=split["children"];require(len(children)==2 and len({c["slot"] for c in children})==2 and slot not in {c["slot"] for c in children},"Two distinct free child slots required")
    require(all(not before["m5"]["microfragments"][c["slot"]]["active"] and not before["m5"]["microfragments"][c["slot"]]["retirement_pending"] for c in children),"Occupied/unretired child slot reused")
    carried={};max_point_error=0.;momentum=[0.,0.];angular=0.
    for child in children:
        c=capture(child);verify_capture(c)
        require(not c["owns_material"] and c["atoms"] and len(c["atoms"])<=64,"Prepared child duplicates material authority")
        require(digest_value(c["captured_tick"])==before["tick"] and digest_value(c["destination_generation"])>digest_value(split["source"]["destination_generation"]),"Child generation/frontier did not advance")
        mass=mass_properties(c["atoms"],c["bounds"][2])
        for got,wanted in zip(c["mass"],mass):close(got,wanted,"child exact mass")
        occupied=set(cells(c["atoms"],c["bounds"][2]));visited={next(iter(occupied))};todo=list(visited)
        while todo:
            x,y=todo.pop()
            for at in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
                if at in occupied and at not in visited:visited.add(at);todo.append(at)
        require(visited==occupied,"A child is disconnected")
        for a in c["atoms"]:
            key=a["source_index"];require(key in original and key!=removed["source_index"] and key not in carried,"Material duplicated/lost across children")
            require(material_tuple(a)==material_tuple(original[key]),"Material state/schedule changed")
            carried[key]=a
            local=[a["local_index"]%c["bounds"][2]+.5,a["local_index"]//c["bounds"][2]+.5]
            prior=original[key];prior_local=[prior["local_index"]%grid(split["source_bounds"][2])+.5,prior["local_index"]//grid(split["source_bounds"][2])+.5]
            wanted=point_motion(split["source"]["pose"],parent_mass,prior_local);got=point_motion(c["proposed_pose"],mass,local)
            for x,y in zip(got,wanted):close(x,y,"surviving material point position/velocity")
            max_point_error=max(max_point_error,max(abs(x-y) for x,y in zip(got,wanted)))
        pose=c["proposed_pose"];com=point_motion(pose,mass,mass[1:3]);momentum[0]+=mass[0]*pose[3];momentum[1]+=mass[0]*pose[4]
        angular+=mass[3]*pose[5]+mass[0]*(com[0]*pose[4]-com[1]*pose[3])
    require(set(carried)|{removed["source_index"]}==set(original),"Exact material partition incomplete")
    source_pose=split["source"]["pose"];com=point_motion(source_pose,parent_mass,parent_mass[1:3])
    sink_local=[removed["local_index"]%grid(split["source_bounds"][2])+.5,removed["local_index"]//grid(split["source_bounds"][2])+.5]
    sink=point_motion(source_pose,parent_mass,sink_local)
    for got,wanted in zip([momentum[0]+sink[2],momentum[1]+sink[3]], [parent_mass[0]*source_pose[3],parent_mass[0]*source_pose[4]]):close(got,wanted,"linear momentum with authored sink")
    wanted=parent_mass[3]*source_pose[5]+parent_mass[0]*(com[0]*source_pose[4]-com[1]*source_pose[3])
    close(angular+sink[0]*sink[3]-sink[1]*sink[2]+source_pose[5]/6,wanted,"angular momentum with unit-square authored sink")
    return {"source_atoms":len(original),"child_atoms":[len(c["atoms"]) for c in children],"authored_sink":1,
            "maximum_prepared_point_error":max_point_error,"point_velocity":"PASS","linear_and_angular_momentum_with_sink":"PASS"}


def without_sleep(value):
    if isinstance(value,dict):return {k:without_sleep(v) for k,v in value.items() if k!="sleeping"}
    if isinstance(value,(list,tuple)):return [without_sleep(v) for v in value]
    return value


def actual_peer_wake(before,after,wake):
    previous={r["physical"]["resource_id"]:r["physical"] for r in before["full_physical"]}
    previous.update({r["resource_id"]:r["physical"] for r in before["raw_resources"] if "physical" in r})
    current={r["physical"]["resource_id"]:r["physical"] for r in after["full_physical"]}
    current.update({r["resource_id"]:r["physical"] for r in after["raw_resources"] if "physical" in r})
    resources=wake.get("actual_resources",[])
    require(wake.get("woken_count")==len(resources)==len(current)<=20 and
            {r["resource_id"] for r in resources}==set(current),"Actual bounded peer wake population missing")
    for resource in resources:
        rid=resource["resource_id"];require(current[rid]["sleeping"] is False,"An acknowledged peer remains asleep")
        if rid in previous:
            require(resource["sleeping_before"]==previous[rid]["sleeping"] and
                    without_sleep(previous[rid])==without_sleep(current[rid]),"Peer wake changed more than actual sleep state")
        else:require(resource["sleeping_before"] is False,"A newly installed child was not awake before acknowledgement")


def unchanged(before,after,allow_raw=False,wake=None):
    require(before["tick"]==after["tick"] and before["physics_step"]==after["physics_step"],"Simulation time crossed split boundary")
    if wake is not None:actual_peer_wake(before,after,wake)
    canonical=without_sleep if wake is not None else lambda value:value
    require(canonical([(r["id"],r["physical"]) for r in before["full_physical"]])==canonical([(r["id"],r["physical"]) for r in after["full_physical"]]) and
            canonical(before["native_shards"])==canonical(after["native_shards"]) and before["full_resources"]==after["full_resources"],"Unaffected full cohort changed")
    require(before["inventory"]["coherent_atoms"]==after["inventory"]["coherent_atoms"] and
            before["inventory"]["world_material_counts"]==after["inventory"]["world_material_counts"],"Unrelated matter changed")
    if not allow_raw:require(before["raw_resources"]==after["raw_resources"],"Unrelated raw resources changed")


def barrier(row,corrupt=False):
    before,after=row["before"],row["after"];snapshot(before,not corrupt);snapshot(after,not corrupt)
    require(row["receipts"]["direct_native_tick"] is False,"Direct native step accepted through barrier")
    require(len(row["receipts"])==10 and row["receipts"]["foreign_thread_retirement"]["reason"]=="native_owner_thread","Missing foreign-thread boundary")
    for name,value in row["receipts"].items():
        if name!="direct_native_tick":require(not value.get("accepted",value.get("ok",False)),"Forbidden operation accepted through barrier: "+name)
    unchanged(before,after)
    require(before["inventory"]==after["inventory"],"Barrier operation changed exact inventory")


def transition(before,receipt,after):
    snapshot(before);snapshot(after);unchanged(before,after,True,receipt["compact_split"].get("peer_wake",{}))
    require(receipt["accepted"] and receipt["compact_split"]["phase"]=="Complete" and not receipt["compact_split"]["pending"],"Split did not complete")
    split=receipt["compact_split"];prepared=copy.deepcopy(split);prepared["phase"]="Prepared";prepared["pending"]=True
    result=plan(prepared,before)
    expected=before["inventory"]["complete_material_counts"].copy();expected[43]-=1
    require(after["inventory"]["complete_material_counts"]==expected and
            after["accounting"]["authored_destroyed"][43]==before["accounting"]["authored_destroyed"][43]+1,"Split has other than one exact sink")
    source_slot=split["source_slot"];original=after["m5"]["microfragments"][source_slot]
    require(not original["active"] and not original["retirement_pending"],"Original slot released before actual retirement")
    source_rid=digest_value(split["source"]["resource_id"])
    require(all(digest_value(r["resource_id"])!=source_rid for r in after["raw_resources"]),"Original actual RID remains live")
    child_slots={c["slot"] for c in split["children"]};max_actual_error=0.
    for child in split["children"]:
        actual=after["m5"]["microfragments"][child["slot"]];observation=actual["observation"]
        require(actual["active"] and actual["inventory"]==child["atoms"] and actual["bounds"]==child["bounds"] and
                observation["component_digest"]==child["component_digest"] and observation["transaction"]==child["transaction"] and
                observation["destination_generation"]==child["destination_generation"],"Child material/resource identity differs")
        raw=next(r for r in after["raw_resources"] if r["resource_id"]==observation["resource_id"])
        p=raw["physical"];pose=p["pose"]+p["velocity"]
        for got,wanted in zip(pose,child["proposed_pose"]):close(got,wanted,"actual completed child pose/motion")
        for a in child["atoms"]:
            local=[a["local_index"]%grid(child["bounds"][2])+.5,a["local_index"]//grid(child["bounds"][2])+.5]
            got=point_motion(pose,child["mass"],local);wanted=point_motion(child["proposed_pose"],child["mass"],local)
            for x,y in zip(got,wanted):close(x,y,"actual surviving material point")
            max_actual_error=max(max_actual_error,max(abs(x-y) for x,y in zip(got,wanted)))
    for slot,micro in enumerate(before["m5"]["microfragments"]):
        if slot!=source_slot and micro["active"]:
            current=after["m5"]["microfragments"][slot]
            expected=copy.deepcopy(micro["observation"]);expected["sleeping"]=False
            require(current["observation"]==expected and current["inventory"]==micro["inventory"],"Existing compact owner changed beyond acknowledged wake")
    retired=split["source_retirement"]
    require(all(retired.get(key) is True for key in ("body_freed","slot_released","derived_shape_references_released","native_material_partition_committed")) and
            retired["natural_material_retirement"] is False and digest_value(retired["resource_id"])==source_rid and
            retired["destination_generation"]==split["source"]["destination_generation"] and
            retired["transaction"]==split["source"]["transaction"],"Exact resource acknowledgement missing")
    result["maximum_actual_child_point_error"]=max_actual_error
    result["original_resource_id"]=source_rid
    result["source_generation"]=digest_value(split["source"]["destination_generation"])
    result["child_generations"]=[digest_value(c["destination_generation"]) for c in split["children"]]
    return result


def whole_retirement(record,last):
    require(record["helper_empty"] is True,"Whole-owner pooled resources remain")
    receipt=record["whole_owner_retirement"];require(receipt["accepted"] and receipt["phase"]=="held","Actual owner retirement missing")
    resources=receipt["m5_micro_resource_retirement"]["resources"]
    retired={digest_value(r["resource_id"]):r for r in resources}
    require(len(retired)==len(resources),"Duplicate whole-owner free receipt")
    for raw in last["raw_resources"]:
        rid=digest_value(raw["resource_id"]);require(rid in retired and retired[rid]["body_freed"],"Actual surviving resource not retired")
        require(digest_value(retired[rid]["transaction"])==digest_value(raw["transaction"]) and
                digest_value(retired[rid]["destination_generation"])==digest_value(raw["destination_generation"]),"Wrong retired generation")


def moving(record):
    initial=record["initial"];snapshot(initial);require(initial["tick"]==15 and initial["physics_step"]==56,"Moving preparation changed")
    split=record["prepared"]["compact_split"];kinematics=plan(split,initial)
    require(abs(split["source"]["pose"][2])>.1 and abs(split["source"]["pose"][5])>.5,"Moving/rotated source not executed")
    require([s["phase"] for s in record["stages"]]==PHASES and len(record["barriers"])==8,"Stage/barrier population changed")
    for row in record["barriers"]:barrier(row)
    for index,stage in enumerate(record["stages"]):
        require(stage["receipt"]["accepted"],"Interrupted frontier refused")
        after=stage["after"];snapshot(after);unchanged(initial,after,True,
            stage["receipt"]["compact_split"].get("peer_wake",{}) if stage["phase"]=="Complete" else None)
        credited=index>=5;expected=initial["inventory"]["complete_material_counts"].copy();expected[43]-=int(credited)
        require(after["inventory"]["complete_material_counts"]==expected,"Prepared child copied material before credit")
        expected_raw=2 if index in (0,7) else 3
        require(len(after["raw_resources"])==expected_raw,"Actual temporary resource count mismatch")
        source=after["m5"]["microfragments"][0]
        require(source["active"] is not credited and source["retirement_pending"] is (credited and index<7),"Original slot availability not fenced")
        if stage["phase"] in ("Credited","ResourceRetired","Complete"):
            retry=stage["idempotent_retry"];snapshot(retry["before"]);snapshot(retry["after"]);unchanged(retry["before"],retry["after"])
            require(retry["receipt"]["accepted"] and retry["before"]["inventory"]==retry["after"]["inventory"],"Retry repeated material commitment")
    first=transition(initial,record["stages"][-1]["receipt"],record["first_final"])
    require(len(record["rows"])==120,"Continuing recut trajectory shortened")
    for index,row in enumerate(record["rows"],1):
        snapshot(row);require(row["tick"]==15+index and row["physics_step"]==56+4*index and
            row["inventory"]["complete_material_counts"]==record["first_final"]["inventory"]["complete_material_counts"],"Continuing child clock/material mismatch")
    second=record["second"];require(second["before"]["inventory"]==record["rows"][-1]["inventory"],"Second cut source frontier substituted")
    next_result=transition(second["before"],second["receipt"],second["after"])
    require(first["child_atoms"]==[7,7] and next_result["child_atoms"]==[3,3],"Repeated fragmentation population changed")
    capacity=record["capacity"];require(not capacity["receipt"]["accepted"] and capacity["receipt"]["reason"]=="Capacity","Missing two-free-slot refusal")
    snapshot(capacity["before"]);snapshot(capacity["after"]);unchanged(capacity["before"],capacity["after"])
    require(len([m for m in capacity["after"]["m5"]["microfragments"] if m["active"]])==3,"Capacity refusal did not retain three material owners")
    whole_retirement(record,record["final"])
    return {"case_id":record["case_id"],"splits":[first,next_result],"continued_native_intervals":120,
            "barrier_frontiers":8,"barrier_operation_attempts":80,"physical_disposition":"PASS_BOUNDED_RECORDED_DOMAIN"}


def cancellation(record):
    before,held,after=record["before"],record["held"],record["after"]
    for row in (before,held,after):snapshot(row)
    require(record["prepared"]["accepted"] and record["cancelled"]["accepted"] and
            record["cancelled"]["compact_split"]["phase"]=="Cancelled","Pre-freeze cancellation missing")
    unchanged(before,after)
    for key in ("world_material_counts","complete_material_counts","coherent_atoms","held_atoms","micro_atoms","tick"):
        require(before["inventory"][key]==after["inventory"][key],"Cancellation changed source ownership")
    for key in ("pooled_shapes","pooled_shape_references","slots_cells_shapes"):
        require(before["helper"][key]==after["helper"][key],"Cancelled references not released")
    original_ids={r["resource_id"] for r in before["raw_resources"]}
    added={r["resource_id"]:r for r in held["raw_resources"] if r["resource_id"] not in original_ids}
    released=record["cancelled"]["derived_shape_retirement"]["resources"]
    require({r["resource_id"] for r in released}==set(added),"Cancelled allocated RID missing/foreign")
    for resource in released:
        raw=added[resource["resource_id"]]
        require(resource["body_freed"] and digest_value(resource["transaction"])==digest_value(raw["transaction"]) and
                digest_value(resource["destination_generation"])==digest_value(raw["destination_generation"]),"Cancelled child receipt identity mismatch")
    if record["unregistered"]:
        require(len(added)==1 and record["unregistered_resource"] in added and
                not record["registration_refusal"]["accepted"],"Unregistered detached child refusal not executed")
    if record.get("release_retry",False):
        failed=record["release_failure"];snapshot(failed["after"]);unchanged(before,failed["after"],True)
        require(failed["native"]["accepted"] and failed["native"]["compact_split"]["phase"]=="Cancelled" and
                not failed["receipt"]["accepted"] and failed["owner_pending"] and failed["split_pending"] and
                not failed["interval_refusal"]["accepted"],"Refused cancellation release lost its explicit retry boundary")
        require(failed["native"]["compact_split"]["source_retirement"]==
                record["cancelled"]["compact_split"]["source_retirement"] and
                before["inventory"]["complete_material_counts"]==failed["after"]["inventory"]["complete_material_counts"],
                "Cancellation retry repeated native free or material debit")
        require(not failed["disposal_refusal"]["accepted"] and failed["disposal_refusal"]["reason"]==
                "micro_split_cancelled_helper_release_retry_required","Cancelled helper retry incorrectly entered whole-owner disposal")
    require(not record["stale_after_cancel"]["accepted"],"Cancelled generation reused")
    result=transition(after,record["reuse"]["receipt"],record["reuse"]["after"])
    require(digest_value(record["reuse"]["receipt"]["compact_split"]["transaction"])>
            digest_value(record["prepared"]["compact_split"]["transaction"]),"Cancellation did not advance generation")
    whole_retirement(record,record["reuse"]["after"])
    return {"case_id":record["case_id"],"phase":record["requested_phase"],"cancelled_actual_resources":len(added),
            "fresh_generation_reuse":result,"physical_disposition":"PASS_BOUNDED_RECORDED_DOMAIN"}


def refusal(record):
    snapshot(record["before"]);snapshot(record["after"]);unchanged(record["before"],record["after"])
    require(record["before"]["inventory"]==record["after"]["inventory"],"Precommit refusal changed custody")
    expected=["unverified_native_terrain"] if record["protected_neighbour"] else ["stale_generation","stale_atom","nonsevering_end_cell","missing_full_cohort","missing_actual_helper"]
    require([r["kind"] for r in record["refusals"]]==expected,"Precommit refusal population changed")
    for row in record["refusals"]:require(not row["receipt"]["accepted"],"Stale/unsupported precommit was admitted")
    if record["protected_neighbour"]:
        require(record["refusals"][0]["receipt"]["reason"]=="required_terrain_actual_shape_policy" and
                record["preparation"]["native_neighbour"]["accepted"] and
                record["before"]["inventory"]["world_material_counts"][1]==2049,"Missing actual native terrain witness was admitted")
    whole_retirement(record,record["after"])
    return {"case_id":record["case_id"],"refusals":expected,"physical_disposition":"PASS_BOUNDED_REFUSALS"}


def disposal(record,fault_required=True):
    snapshot(record["before"]);snapshot(record["before_fault"])
    before=record["before_disposal"];snapshot(before,not fault_required)
    if fault_required:
        fault=record["fault"];raw=next(r for r in record["before_fault"]["raw_resources"] if r["resource_id"]==fault["resource_id"])
        require(fault["kind"]=="actual_child_mass" and raw["physical"]["mass"]==fault["expected"] and
                fault["injected"]==fault["expected"]+1,"Actual resource fault changed")
        require(not record["refused"]["accepted"] and not record["cancel_refusal"]["accepted"],"Corrupt resource silently accepted/cancelled")
        barrier(record["barrier_after_failure"],True)
        unchanged(record["before_fault"],before,True)
        actual=next(r for r in before["raw_resources"] if r["resource_id"]==fault["resource_id"])
        require(actual["physical"]["mass"]==fault["injected"],"Fault was not applied to actual selected RID")
        for resource in before["raw_resources"]:
            if resource["resource_id"]!=fault["resource_id"] and "physical" in resource:
                geometry(resource["physical"],list(zip(resource["occupied"][::2],resource["occupied"][1::2])))
    require(before["m5"]["compact_split"]["pending"] and before["m5"]["pending"],"Failure lost explicit pending custody")
    disposed=record["disposal"];require(disposed["accepted"] and disposed["requires_world_replacement"] and
            disposed["world_replacement_allowed"] and not disposed["disposal_pending"] and
            not disposed["natural_material_retirement"] and record["helper_empty"],"Explicit disposal incomplete")
    retirement=disposed["resource_retirement"];require(retirement["accepted"] and retirement["phase"]=="held","Native owner did not remain Held")
    rows=retirement["m5_micro_resource_retirement"]["resources"];mapping={r["resource_id"]:r for r in rows}
    require(len(mapping)==len(rows) and retirement["m5_micro_resource_retirement"]["all_bodies_freed"],"Freed RID cohort incomplete/duplicate")
    known={r["resource_id"]:r for r in record["before_fault"]["raw_resources"]}
    known.update({r["resource_id"]:r for r in before["raw_resources"]})
    require(set(mapping)==set(known),"Disposal freed foreign or omitted held resource")
    for rid,row in mapping.items():
        require(row["body_freed"] and digest_value(row["transaction"])==digest_value(known[rid]["transaction"]) and
                digest_value(row["destination_generation"])==digest_value(known[rid]["destination_generation"]),"Disposed resource generation mismatch")
    held=record["held_native_snapshot"];status=record["held_after_disposal"]
    require(held["paused"] and status["compact_split"]["phase"]=="Disposed" and
            record["native_tick_after_disposal_refusal"] is False,"Physical disposal unpaused native material")
    acknowledgement=disposed["disposal_acknowledgement"]
    require(acknowledgement["accepted"] and acknowledgement["compact_split"]["phase"]=="Disposed" and
            not acknowledgement["compact_split"]["pending"],"Native disposal closure was not actually acknowledged")
    ack=status["compact_split"]["disposal_acknowledgement"]
    require(ack==acknowledgement["compact_split"]["disposal_acknowledgement"] and
            ack["raw_resources_absent"] and ack["helper_slots_empty"] and ack["pooled_shapes_empty"] and
            ack["full_instances_absent"]==16 and not ack["native_material_disposed"] and
            digest_value(ack["transaction"])==digest_value(before["m5"]["compact_split"]["transaction"]) and
            digest_value(ack["world_incarnation"])==digest_value(held["world_incarnation"]) and
            digest_value(ack["completed_native_tick"])==before["tick"],"Native disposal acknowledgement omitted actual closure/identity")
    counts=list(held["world_material_counts"])
    for shard in held["shards"]:
        if shard["owns_inventory"]:
            for value in source_atoms(shard).values():counts[value[0]]+=1
    for micro in status["microfragments"]:
        for a in micro["inventory"]:counts[a["material"]]+=1
    require(counts==before["inventory"]["complete_material_counts"],"Resource retirement was falsely treated as material deposition/disposal")
    require(record["world_replacement"]["accepted"] and record["world_replacement"]["tick"]==0,"Explicit World replacement missing")
    fresh=record["fresh_owner"];require(fresh["initialization"]["accepted"] and fresh["initialization"]["body_count"]==0 and
        not fresh["snapshot"]["paused"] and not any(fresh["snapshot"]["world_material_counts"]) and
        all(not s["owns_inventory"] for s in fresh["snapshot"]["shards"]),"Fresh World retains old material")
    require(digest_value(fresh["snapshot"]["world_incarnation"])>digest_value(held["world_incarnation"]) and
        not record["stale_old_split_new_world"]["accepted"],"Old split admitted in fresh World")
    return {"case_id":record["case_id"],"phase":record.get("requested_phase","Reserved"),"actual_resources_disposed":len(mapping),
            "held_material_cells":sum(counts[1:]),"explicit_fresh_world":"PASS","physical_disposition":"PASS_BOUNDED_EXCEPTIONAL_RECOVERY"}


def disposal_retry(record):
    failed=record["disposal_refusal"];owner=record["refused_owner"];post=record["post_native"]
    require(not failed["accepted"] and failed["disposal_pending"] and not failed["world_replacement_allowed"] and
            owner["disposal_pending"] and owner["owner_pending"] and owner["split_pending"] and owner["disposal_world_held"] and
            not record["interval_refusal"]["accepted"],"Disposal refusal lost explicit retained recovery")
    require(owner["initialized"] is not post and owner["native_reference_held"] is not post,
            "Native/derived failure frontier was not exercised")
    require(owner["native"]["pending"] and owner["native"]["compact_split"]["pending"] and
            owner["native"]["compact_split"]["phase"]==("ResourcesDisposed" if post else "Reserved"),
            "Native reset fence ended before actual derived closure")
    require(failed["resource_retirement"]["accepted"] is post and
            failed["reason"]==("micro_split_derived_disposal_held" if post else "micro_split_native_disposal_refused"),
            "Wrong disposal failure boundary")
    if post:
        require(failed["resource_retirement"]["m5_micro_resource_retirement"]["all_bodies_freed"] and
                owner["helper"]["pooled_shape_references"]==3 and owner["helper"]["pooled_shapes"]==2,
                "Post-native helper cleanup refusal was not retained")
        require(failed["resource_retirement"]==record["disposal"]["resource_retirement"],
                "Derived cleanup retry repeated native resource retirement")
    else:
        require(failed["resource_retirement"]["reason"]=="m5_micro_retirement_unattributed_held_resource",
                "Native pre-free roster fault was not checked")
    reset=record["direct_reset_refusal"]
    semantic_before=copy.deepcopy(reset["before"]);semantic_after=copy.deepcopy(reset["after"])
    for scope in ("metrics","lifetime_metrics"):
        semantic_before[scope].pop("snapshot_ns");semantic_after[scope].pop("snapshot_ns")
    require(reset["accepted"] is False and semantic_before==semantic_after and
            reset["before"]["world_incarnation"]==owner["world"]["world_incarnation"],
            "Direct reset altered pending disposal incarnation/time/material")
    premature=record["premature_disposal_acknowledgement"]
    require(not premature["accepted"] and
            premature["reason"]==("micro_split_derived_disposal_not_complete" if post else "micro_split_actual_resource_disposal_required"),
            "Incomplete actual disposal was acknowledged")
    result=disposal(record,False);result["retry_frontier"]="derived_after_native_free" if post else "native_before_free"
    result["direct_reset_refused_until_actual_closure"]=True
    return result


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures")==[] and report["checks"]>=5051,"Actual recut test failed/incomplete")
    records=report["records"];require(len(records)==17,"Fixed recut witness population changed")
    result=[moving(records[0]),refusal(records[1]),refusal(records[2])]
    require([(r["requested_phase"],r["unregistered"]) for r in records[3:7]]==[
        ("Prepared",False),("Child0Reserved",False),("Reserved",False),("Prepared",True)],"Cancellation population changed")
    result.extend(cancellation(r) for r in records[3:7])
    require([r["requested_phase"] for r in records[7:14]]==FAULTS,"Failure frontier population changed")
    result.extend(disposal(r) for r in records[7:14])
    require(records[14]["release_retry"] and [r["post_native"] for r in records[15:17]]==[False,True],
            "Explicit recovery retry population changed")
    result.append(cancellation(records[14]));result.extend(disposal_retry(r) for r in records[15:17])
    return {"schema":"cybersand.m5.compact-recut-reduction.v1","ok":True,"evidence_reduction":"PASS",
            "cases":result,"case_count":17,"actual_engine_assertions":report["checks"],
            "physical_disposition":"PASS_BOUNDED_RECORDED_DOMAINS","continued_intervals":120,
            "original405_equivalence":"NOT_RUN","general_representation_equivalence":"INCONCLUSIVE_NO_TOLERANCE",
            "source_runtime_custody":"EXTERNAL_EXACT_SOURCE_MANIFEST_REQUIRED","disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    records=report["records"];rejected=[]
    def control(name,index,reader,mutate):
        value=copy.deepcopy(records[index]);mutate(value)
        try:reader(value)
        except (ValueError,KeyError,TypeError,IndexError,AssertionError,StopIteration):rejected.append(name)
        else:raise ValueError("Adverse compact recut accepted: "+name)
    controls=[
        ("missing_child_atom",lambda r:r["prepared"]["compact_split"]["children"][0]["atoms"].pop()),
        ("prepared_copy_owns_material",lambda r:r["prepared"]["compact_split"]["children"][0].update(owns_material=True)),
        ("stale_source_generation",lambda r:r["prepared"]["compact_split"]["source"].update(destination_generation="999")),
        ("stale_native_frontier",lambda r:r["prepared"]["compact_split"].update(completed_native_tick="0")),
        ("changed_child_velocity",lambda r:r["prepared"]["compact_split"]["children"][0]["proposed_pose"].__setitem__(3,99)),
        ("missing_unaffected_full_owner",lambda r:r["initial"]["full_physical"].pop()),
        ("foreign_temporary_rid",lambda r:r["stages"][1]["after"]["raw_resources"][1].update(resource_id=r["stages"][1]["after"]["raw_resources"][0]["resource_id"])),
        ("lost_pooled_shape_reference",lambda r:r["stages"][1]["after"]["helper"].update(pooled_shape_references=0)),
        ("early_source_slot_release",lambda r:r["stages"][5]["after"]["m5"]["microfragments"][0].update(retirement_pending=False)),
        ("native_time_across_barrier",lambda r:r["barriers"][0]["after"].update(tick=99)),
        ("accepted_foreign_thread_retirement",lambda r:r["barriers"][0]["receipts"]["foreign_thread_retirement"].update(accepted=True)),
        ("accepted_direct_native_step",lambda r:r["barriers"][0]["receipts"].update(direct_native_tick=True)),
        ("unfreed_original_rid",lambda r:r["stages"][-1]["receipt"]["compact_split"]["source_retirement"].update(body_freed=False)),
        ("unreleased_original_shapes",lambda r:r["stages"][-1]["receipt"]["compact_split"]["source_retirement"].update(derived_shape_references_released=False)),
        ("missing_actual_peer_wake",lambda r:r["stages"][-1]["receipt"]["compact_split"]["peer_wake"].update(woken_count=0)),
        ("wrong_actual_child_mass",lambda r:r["first_final"]["raw_resources"][0]["physical"].update(mass=99)),
        ("wrong_actual_child_velocity",lambda r:r["first_final"]["raw_resources"][0]["physical"]["velocity"].__setitem__(0,99)),
        ("second_authored_sink",lambda r:r["first_final"]["accounting"]["authored_destroyed"].__setitem__(43,3)),
        ("shortened_continuation",lambda r:r["rows"].pop()),
        ("capacity_refusal_hidden",lambda r:r["capacity"]["receipt"].update(accepted=True)),
    ]
    for name,mutate in controls:control(name,0,moving,mutate)
    control("cancelled_actual_resource_missing",4,cancellation,lambda r:r["cancelled"]["derived_shape_retirement"]["resources"].clear())
    control("cancelled_generation_reaccepted",3,cancellation,lambda r:r["stale_after_cancel"].update(accepted=True))
    control("unverified_native_terrain_accepted",2,refusal,lambda r:r["refusals"][0]["receipt"].update(accepted=True))
    control("actual_fault_not_applied",7,disposal,lambda r:r["fault"].update(injected=99))
    control("corrupted_child_accepted",7,disposal,lambda r:r["refused"].update(accepted=True))
    control("held_child_resource_leaked",7,disposal,lambda r:r["disposal"]["resource_retirement"]["m5_micro_resource_retirement"]["resources"].pop())
    control("resource_retirement_called_deposition",7,disposal,lambda r:r["disposal"].update(natural_material_retirement=True))
    control("held_material_erased_before_world_replacement",7,disposal,lambda r:r["held_after_disposal"]["microfragments"][0]["inventory"].pop())
    control("implicit_world_replacement",7,disposal,lambda r:r["world_replacement"].update(accepted=False))
    control("old_material_in_fresh_world",7,disposal,lambda r:r["fresh_owner"]["snapshot"]["world_material_counts"].__setitem__(43,1))
    control("old_split_admitted_in_fresh_world",7,disposal,lambda r:r["stale_old_split_new_world"].update(accepted=True))
    control("cancel_helper_failure_lost_pending",14,cancellation,lambda r:r["release_failure"].update(owner_pending=False))
    control("cancel_helper_retry_changed_free_receipt",14,cancellation,lambda r:r["release_failure"]["native"]["compact_split"]["source_retirement"].update(body_freed=False))
    control("disposal_failure_lost_world_reference",15,disposal_retry,lambda r:r["refused_owner"].update(disposal_world_held=False))
    control("disposal_failure_permits_world_replacement",15,disposal_retry,lambda r:r["disposal_refusal"].update(world_replacement_allowed=True))
    control("derived_failure_cleared_native_reset_fence",16,disposal_retry,lambda r:r["refused_owner"]["native"]["compact_split"].update(pending=False))
    control("derived_failure_direct_reset_accepted",16,disposal_retry,lambda r:r["direct_reset_refusal"].update(accepted=True))
    control("premature_disposal_acknowledgement_accepted",16,disposal_retry,lambda r:r["premature_disposal_acknowledgement"].update(accepted=True))
    control("missing_actual_disposal_acknowledgement",7,disposal,lambda r:r["disposal"]["disposal_acknowledgement"].update(accepted=False))
    control("full_node_not_actually_retired",7,disposal,lambda r:r["held_after_disposal"]["compact_split"]["disposal_acknowledgement"].update(full_instances_absent=15))
    control("unaffected_full_pose_changed_after_fault",7,disposal,lambda r:r["before_disposal"]["full_physical"][1]["physical"]["pose"].__setitem__(0,999))
    control("unaffected_compact_geometry_changed_after_fault",8,disposal,lambda r:r["before_disposal"]["raw_resources"][0]["physical"].update(mass=999))
    return rejected


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log",type=Path);parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--adverse",action="store_true")
    args=parser.parse_args();report=read_log(args.log);result=reduce_report(report)
    result["adverse_rejections"]=adverse(report) if args.adverse else []
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print(json.dumps({"ok":True,"cases":result["case_count"],"assertions":report["checks"],"adverse_rejections":len(result["adverse_rejections"]),"continued_intervals":120}))


if __name__=="__main__":main()
