"""Independent paired actual geometry, material, schedules, time and contact observations.

No physical equivalence threshold is inferred. Original405 fixtures and their
matched statuses remain unchanged; these actual preparations are supplementary.
"""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import json
import math
from pathlib import Path
import sys
from canonical import digest_value,integer,require,verify_capture
from matched_contacts_inputs import inputs
from metrics import timing
from reduce_common_subset import physical,same_fixture
from reduce_engine import atoms,body,capture,close,grid_integer,reduce_source_partition,vector
from reduce_micro_roster import roster_inventory
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"native_debris"))
from reduce_renaissance_native import snapshot_payload

MARKER="M5_RENAISSANCE_MATCHED_CONTACTS_RESULT "
FIELDS=("material","state_a","state_b","temperature","role","incarnation")
PARAMETERS=("mode","layer","mask","ccd","gravity_scale","friction","bounce",
            "linear_damp","angular_damp","linear_damp_mode","angular_damp_mode")


def tuple_payload(atom):return tuple(atom[k] for k in FIELDS)


def source_atoms(snapshot):
    return {index:value for index,value in snapshot_payload(snapshot).items()}


def actual_full(actual,snapshot,resource=None,space=None):
    require(snapshot.get("owns_inventory") is True and snapshot.get("has_body") is True and
            snapshot.get("geometry_pending") is False and
            digest_value(snapshot["geometry_revision"])==digest_value(snapshot["applied_physics_revision"]),
            "Full material is absent or its installed geometry is pending")
    rid,sid=digest_value(actual["resource_id"]),digest_value(actual["space_id"])
    require(rid>0 and sid>0 and actual["mode"]==2 and actual["direct_state_available"] is True and
            (resource is None or rid==resource) and (space is None or sid==space),"Actual full resource changed")
    width=snapshot["width"];payload=source_atoms(snapshot)
    occupied={(index%width,index//width) for index,value in payload.items() if value[4]==1}
    mass=len(occupied);require(mass>0,"Full source lost mechanical material")
    com=[sum(point[axis]+.5 for point in occupied)/mass for axis in (0,1)]
    inertia=sum((x+.5-com[0])**2+(y+.5-com[1])**2+1/6 for x,y in occupied)
    for key,wanted in (("mass",mass),("inertia",inertia),("effective_inverse_mass",1/mass),("effective_inverse_inertia",1/inertia)):
        close(actual[key],wanted,"actual full occupied mass properties")
    for key in ("com","effective_local_com"):
        for got,wanted in zip(vector(actual[key],2,key),com):close(got,wanted,"actual full occupied COM")
    covered=Counter()
    for shape in actual["shapes"]:
        require(shape["type"]==4 and digest_value(shape["resource_id"])>0,"Full geometry lacks a real rectangle")
        hx,hy=vector(shape["half_extents"],2,"full half extents")
        a,b,c,d,x,y=vector(shape["transform"],6,"full shape transform")
        require([a,b,c,d]==[1,0,0,1],"Full occupied rectangle rotated or scaled")
        x,y,w,h=[grid_integer(v,"full occupied rectangle") for v in (x-hx,y-hy,hx*2,hy*2)]
        require(w>0 and h>0,"Full occupied rectangle empty")
        covered.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    require(set(covered)==occupied and all(n==1 for n in covered.values()),"Full actual shape differs from complete occupied geometry")
    pose=vector(actual["pose"],3,"full pose");velocity=vector(actual["velocity"],3,"full velocity")
    for index,(got,wanted) in enumerate(zip(pose+velocity,
                          [snapshot[k] for k in ("position_x","position_y","rotation","vx","vy","angular_velocity")])):
        if index==2:
            close(math.atan2(math.sin(got-wanted),math.cos(got-wanted)),0,"actual full orientation")
        else:close(got,wanted,"actual full completed pose")
    transformed=[pose[0]+math.cos(pose[2])*com[0]-math.sin(pose[2])*com[1],
                 pose[1]+math.sin(pose[2])*com[0]+math.cos(pose[2])*com[1]]
    for got,wanted in zip(actual["world_com"],transformed):close(got,wanted,"actual full World COM")
    return {"resource":rid,"space":sid,"mass":mass,"inertia":inertia,"world_com":transformed,"pose":pose,"velocity":velocity}


def schedules(value,snapshot,actual,tick,step,world):
    require(value.get("schema")=="cybersand.m5.full-payload-observation.v1" and value.get("accepted") is True and
            value.get("owns_material") is False and digest_value(value["completed_tick"])==tick and
            digest_value(value["physics_step"])==step and digest_value(value["world_identity"])==world,
            "Actual full schedule observation is stale or falsely authoritative")
    source=value["source"];observed=atoms(source["atoms"])
    require(source.get("owns_inventory") is True and all(a["source_index"]==a["local_index"] for a in observed),
            "Full schedule inventory is not actual source-local material")
    for key in ("id","generation","session","material_revision","geometry_revision","topology_revision","payload_digest"):
        require(digest_value(source[key])==digest_value(snapshot[key]),"Full schedule source identity differs: "+key)
    require([grid_integer(v,"actual schedule bounds") for v in value["bounds"]]==
            [snapshot[k] for k in ("origin_x","origin_y","width","height")] and
            {a["source_index"]:tuple_payload(a) for a in observed}==source_atoms(snapshot),
            "Full schedule readback differs from complete material snapshot")
    pose=actual["pose"]+actual["velocity"]
    body(value["physical"],observed,snapshot["width"],pose,digest_value(actual["resource_id"]),
         digest_value(value["physical"]["instance_id"]),digest_value(actual["space_id"]),
         digest_value(snapshot["geometry_revision"]),False)
    return observed


def terrain_geometry(rows,specification,space,expected_resources=None):
    expected=set()
    for region in specification["terrain_regions"]:
        x,y,w,h=region["rect"]
        expected.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    actual=Counter();resources={}
    for tile in rows:
        rid=digest_value(tile["resource_id"]);identifier=integer(tile["id"],"terrain tile",0,255)
        require(identifier not in resources and rid>0 and rid not in resources.values() and
                digest_value(tile["space_id"])==space and tile["mode"]==0 and tile["layer"]==tile["mask"]==1,
                "Actual native terrain resource identity or collision state differs")
        resources[identifier]=rid
        for got,wanted in zip(tile["pose"],[0,0,0]):close(got,wanted,"native terrain identity pose")
        for shape in tile["shapes"]:
            require(digest_value(shape["resource_id"])>0 and shape["type"]==4,"Actual native terrain shape is not a rectangle")
            hx,hy=vector(shape["half_extents"],2,"terrain half extents")
            a,b,c,d,x,y=vector(shape["transform"],6,"terrain shape transform")
            require([a,b,c,d]==[1,0,0,1],"Actual terrain rectangle is rotated or scaled")
            x,y,w,h=[grid_integer(v,"native terrain rectangle") for v in (x-hx,y-hy,2*hx,2*hy)]
            require(w>0 and h>0,"Empty terrain rectangle")
            actual.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    require(set(actual)==expected and all(n==1 for n in actual.values()),"Actual native terrain geometry differs from authored material")
    if expected_resources is not None:require(resources==expected_resources,"Unchanged native terrain resource cohort was replaced")
    return resources,expected


def pose_equal(actual,expected,label):
    for index,(got,wanted) in enumerate(zip(vector(actual,6,label),vector(expected,6,label))):
        close(math.remainder(got-wanted,2*math.pi) if index==2 else got,
              0 if index==2 else wanted,label)


def expected_native(specification):
    cells={}
    for region in specification["terrain_regions"]:
        x,y,w,h=region["rect"]
        for yy in range(y,y+h):
            for xx in range(x,x+w):
                require((xx,yy) not in cells,"Paired input native terrain overlaps")
                cells[xx,yy]=region["material"]
    counts=[0]*256
    for material in cells.values():counts[material]+=1
    return cells,counts


def exact_inventory(value,full,compact,native,total):
    observed=roster_inventory(value)
    require(observed["full"]==full and observed["native"]==native and observed["complete"]==total and
            not observed["held"] and len(observed["compact"])==(1 if compact else 0),
            "Complete paired material partition changed")
    if compact:
        require(next(iter(observed["compact"].values()))[1]==compact,"Compact actual atom schedule or payload changed")
    return observed


def prepared(row,specification):
    preparation=row["preparation"];initial=preparation["initial_source"]
    source=digest_value(initial["id"]);width=integer(initial["width"],"source storage width",1,16384)
    origin=(initial["origin_x"],initial["origin_y"])
    expected=set()
    for x,y,w,h in (specification["retained_rect"],specification["bridge_rect"]):
        expected.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    expected.update((specification["storage_origin"][0]+x,specification["storage_origin"][1]+y)
                    for x,y in specification["cells"])
    payload=source_atoms(initial)
    actual={(origin[0]+index%width,origin[1]+index//width):value for index,value in payload.items()}
    require(set(actual)==expected and len(actual)==specification["occupied_cells"]+94 and
            all(value[:5]==(43,0,0,200,1) for value in actual.values()),
            "Actual connected preparation differs from the declared complete source")
    require(preparation["initial_tick"]==1 and preparation["initial_physics_step"]==0,
            "Paired initial completed frontier changed")
    physical_initial=actual_full(preparation["initial_physical"],initial)
    require(preparation["initial_physical"]["pose"]==[initial["origin_x"],initial["origin_y"],0] and
            preparation["initial_physical"]["velocity"]==[0,0,0],"Initial connected source moved before actual launch")
    native_cells,native=expected_native(specification)
    total=list(native);total[43]+=len(payload)
    full={(source,index):value for index,value in payload.items()}
    exact_inventory(preparation["initial_inventory"],full,[],native,total)
    tick=1+specification["launch_intervals"];step=4*specification["launch_intervals"]
    before=preparation["before_cut"];before_physical=preparation["before_cut_physical"]
    require(source_atoms(before)==payload and digest_value(before["id"])==source,
            "Material changed during paired actual launch")
    actual_full(before_physical,before,physical_initial["resource"],physical_initial["space"])
    if specification["launch_intervals"]:
        launch=preparation["launch"];command=launch["command"]
        require(launch["receipt"].get("accepted") is True and command["body_id"]==source and
                launch["before"]["gravity_scale"]==0 and launch["before"]["linear_damp"]==
                launch["before"]["angular_damp"]==0 and launch["before"]["linear_damp_mode"]==
                launch["before"]["angular_damp_mode"]==1,"Actual one-shot source launch or no-drag domain missing")
        for got,wanted in zip(command["impulse"],[v*physical_initial["mass"] for v in specification["launch_linear"]]):
            close(got,wanted,"actual paired one-shot linear impulse")
        close(command["torque"],physical_initial["inertia"]*specification["launch_angular"],"actual paired one-shot angular impulse")
        pose_equal(launch["before"]["pose"]+launch["before"]["velocity"],
                   preparation["initial_physical"]["pose"]+[0,0,0],"prelaunch completed source")
        pose_equal(launch["after"]["pose"]+launch["after"]["velocity"],
                   before_physical["pose"]+before_physical["velocity"],"actual launch completion")
        for got,wanted in zip(before_physical["velocity"],specification["launch_linear"]+[specification["launch_angular"]]):
            close(got,wanted,"actual inherited source launch velocity")
        close(before_physical["pose"][2],specification["launch_angular"]/60,"actual completed launch orientation")
        for got,start,velocity in zip(before_physical["world_com"],physical_initial["world_com"],specification["launch_linear"]):
            close(got,start+velocity/60,"actual source COM translation")
    else:
        require(preparation["launch"]=={},"Rest comparison has an undeclared launch")
        pose_equal(before_physical["pose"]+before_physical["velocity"],
                   preparation["initial_physical"]["pose"]+[0,0,0],"rest preparation")
    cut=integer(preparation["cut_index"],"actual authored cut coordinate",0,65535)
    require((origin[0]+cut%width,origin[1]+cut//width)==tuple(specification["cut_world_at_authoring"]) and
            preparation["cut"].get("ok") is True and payload.get(cut,(0,))[0]==43,
            "Actual bridge cut was not the exact one-cell authored sink")
    retained=dict(payload);retained.pop(cut)
    after=preparation["after_cut"]
    require(source_atoms(after)==retained and digest_value(after["id"])==source and
            all(digest_value(after[k])>digest_value(before[k]) for k in ("material_revision","geometry_revision","topology_revision")),
            "Actual one-cell bridge destruction changed unrelated source payload")
    actual_full(preparation["after_cut_physical"],after,physical_initial["resource"],physical_initial["space"])
    total[43]-=1;full.pop((source,cut))
    exact_inventory(preparation["after_cut_inventory"],full,[],native,total)
    inspection=row["inspection"]
    require(inspection.get("ok") is True,"Actual Registry component capture missing")
    selected=capture(inspection["capture"]);canonical=verify_capture(selected)
    require(selected.get("contract_version")==1 and selected.get("digest_scheme")=="registry-fragment-atom-fnv64-v1" and
            selected.get("owns_material") is False and digest_value(selected["source_id"])==source and
            digest_value(selected["captured_tick"])==tick and len(selected["atoms"])==specification["occupied_cells"],
            "Paired component capture lost its exact zero-authority contract")
    expected_target={(specification["storage_origin"][0]+x,specification["storage_origin"][1]+y) for x,y in specification["cells"]}
    require({(selected["source_bounds"][0]+a["source_index"]%width,
              selected["source_bounds"][1]+a["source_index"]//width) for a in selected["atoms"]}==expected_target,
            "Actual selected component differs from the requested occupied geometry")
    for atom in selected["atoms"]:
        require(retained.get(atom["source_index"])==tuple_payload(atom),"Capture differs from actual post-cut source material")
    pose_equal(selected["parent_pose"],preparation["after_cut_physical"]["pose"]+
               preparation["after_cut_physical"]["velocity"],"actual captured completed parent pose")
    for got,wanted in zip(selected["parent_mass"],[preparation["after_cut_physical"]["mass"],
            *preparation["after_cut_physical"]["com"],preparation["after_cut_physical"]["inertia"]]):
        close(got,wanted,"captured actual parent mass properties")
    world=digest_value(row["initial"]["world_identity"])
    full_atoms=schedules(preparation["after_cut_payload"],after,preparation["after_cut_physical"],tick,step,world)
    by_index={a["source_index"]:a for a in full_atoms}
    for atom in selected["atoms"]:
        require(by_index[atom["source_index"]]=={**atom,"local_index":atom["source_index"]},
                "Canonical selected schedule differs from actual full-owned schedule")
    return {"source":source,"resource":physical_initial["resource"],"space":physical_initial["space"],
            "tick":tick,"step":step,"world":world,"full":full,"native":native,"total":total,
            "capture":selected,"canonical":canonical,"full_atoms":full_atoms,"native_cells":native_cells}


def full_cohort(observation,expected):
    snapshots={digest_value(s["id"]):s for s in observation["full_shards"]}
    require(len(snapshots)==len(observation["full_shards"])==observation["full_count"] and
            {(identifier,index):value for identifier,snapshot in snapshots.items()
             for index,value in source_atoms(snapshot).items()}==expected,
            "Full completed observation cohort differs from authoritative material")
    return snapshots


def reduce_execution(row,entry,*,trajectory_contract=None):
    specification=entry["input"]
    # Historical eight-case execution retains its exact 180x4 contract. A new
    # reader may supply its independently authenticated original-fixture clocks.
    intervals,segments,require_native_contact=(180,4,True) if trajectory_contract is None else trajectory_contract
    require(type(intervals) is int and intervals>0 and segments in (1,2,4,8,16) and
            type(require_native_contact) is bool and specification["native_intervals"]==intervals and
            specification["segments_per_interval"]==segments,"Registered paired trajectory contract differs")
    same_fixture(row["input"],specification)
    require(row["input_sha256"]==entry["input_sha256"] and row["case_id"]==specification["case_id"] and
            "failure" not in row and row["representation"] in ("full","compact"),"Paired actual execution missing or failed")
    domain=prepared(row,specification);selected=domain["capture"]
    initial=row["initial"];compact=row["representation"]=="compact"
    source=domain["source"];resource=domain["resource"];space=domain["space"]
    expected_full=dict(domain["full"]);selected_indices={a["source_index"] for a in selected["atoms"]}
    for atom in selected["atoms"]:
        require(expected_full.pop((source,atom["source_index"]),None)==tuple_payload(atom),"Actual destination debit differs")
    require(len(expected_full)==93,"Paired retained source count changed")
    retained_atoms=[a for a in domain["full_atoms"] if a["source_index"] not in selected_indices]
    child=digest_value(initial["target_full_id"])
    if not compact:
        require(child>0 and child!=source and row["admission"].get("accepted") is True and
                row["admission"]["body_count"]==row["admission"]["admission"]["active_bodies"]==2 and
                row["admission"]["admission"]["slot_limit"]==16,"Actual ordinary full fragmentation missing")
        expected_full.update({(child,a["local_index"]):tuple_payload(a) for a in selected["atoms"]})
    else:require(child==0,"Compact material masquerades as an ordinary full body")
    initial_inventory=exact_inventory(initial["inventory"],expected_full,selected["atoms"] if compact else [],
                                      domain["native"],domain["total"])
    snapshots=full_cohort(initial,expected_full)
    parent_initial=actual_full(initial["retained_physical"],snapshots[source],resource,space)
    target_initial=physical(initial["physical"],selected,space=space)
    require(target_initial["resource"]!=resource and initial["physical"]["direct_state_available"] is True,
            "Actual child resource is missing or identical to its parent")
    pose_equal(target_initial["pose"]+target_initial["velocity"],selected["proposed_pose"],"actual inherited child motion")
    child_origin=selected["bounds"][:2];parent_origin=selected["source_bounds"][:2]
    px,py,angle,vx,vy,omega=selected["parent_pose"]
    dx,dy=(child_origin[i]-parent_origin[i] for i in (0,1));cosine,sine=math.cos(angle),math.sin(angle)
    desired_origin=[px+cosine*dx-sine*dy,py+sine*dx+cosine*dy]
    mass,cx,cy,inertia=selected["mass"];pm,pcx,pcy,pi=selected["parent_mass"]
    rx=cosine*(dx+cx-pcx)-sine*(dy+cy-pcy);ry=sine*(dx+cx-pcx)+cosine*(dy+cy-pcy)
    pose_equal(selected["proposed_pose"],desired_origin+[angle,vx-omega*ry,vy+omega*rx,omega],
               "point velocity inherited from actual completed parent COM")
    terrain_resources,_=terrain_geometry(row["initial_terrain"],specification,space)
    require(resource not in terrain_resources.values() and target_initial["resource"] not in terrain_resources.values(),
            "Dynamic material shares a terrain resource")
    for actual in (initial["physical"],initial["retained_physical"]):
        # The selected Rapier API reports enabled CCD as mode1, including
        # resources requested with CAST_SHAPE2. Preserve that observed backend
        # limitation rather than inventing a stronger shape-CCD guarantee.
        require(actual["layer"]==actual["mask"]==1 and actual["ccd"]==1,"Paired actual collision policy differs")
        close(actual["gravity_scale"]*row["project_default_gravity"],specification["gravity_cells_s2"],"paired actual gravity")
    actual_retained=schedules(row["initial_retained_payload"],snapshots[source],initial["retained_physical"],
                             domain["tick"],domain["step"],domain["world"])
    require(actual_retained==retained_atoms,"Retained full material schedules changed during fragmentation")
    transaction=0;slot_identity={};initial_target_atoms=[]
    if compact:
        transfer=reduce_source_partition(row["admission"],"coherent_micro")
        require(transfer["capture"]==selected and transfer["resource"]==resource and transfer["space"]==space and
                row["admission"]["destination"]=="microfragment" and row["admission"]["native_credit"]==[] and
                row["admission"]["held_inventory"]==[] and
                row["admission"]["full_body_count"]==row["admission"]["active_full_body_count"]==1,
                "Actual paired compact transfer differs from its source or installed authority")
        transaction=digest_value(row["admission"]["transaction"])
        require(transaction in initial_inventory["compact"] and row["admission"]["micro_slot"]==0,
                "Actual paired compact transaction or reserved slot missing")
        slot=initial_inventory["compact"][transaction][0];observation=slot["observation"]
        require(slot["slot"]==0 and slot["capacity_slots"]==4 and slot["capacity_atoms"]==64 and
                slot["capacity_shapes"]==16 and slot["installation"]["installed"] is True and
                slot["installation"]["verified"] is True and row["initial_target_payload"]=={},
                "Actual compact installation or declared experimental budget differs")
        slot_identity={k:digest_value(observation[k]) for k in
                       ("transaction","destination_generation","owner_generation","resource_id","space_id","component_digest")}
        require(slot_identity["transaction"]==transaction and slot_identity["destination_generation"]==
                digest_value(row["admission"]["destination_generation"]) and slot_identity["resource_id"]==target_initial["resource"] and
                slot_identity["space_id"]==space and slot_identity["component_digest"]==digest_value(selected["component_digest"]),
                "Actual compact completed identity differs from admitted resource")
        pose_equal(slot["installation"]["pose"],selected["proposed_pose"],"actual installed compact pose")
    else:
        actual_full(initial["physical"],snapshots[child],target_initial["resource"],space)
        initial_target_atoms=schedules(row["initial_target_payload"],snapshots[child],initial["physical"],
                                       domain["tick"],domain["step"],domain["world"])
        require(initial_target_atoms==[{**a,"source_index":a["local_index"]} for a in selected["atoms"]],
                "Actual ordinary child schedule or payload differs from captured component")
    observations=[];contact_counts=Counter();worker_counts=Counter();loaded=[]
    rows=row["rows"]
    require(len(rows)==specification["native_intervals"]==intervals,"Incomplete actual paired trajectory")
    for offset,observation in enumerate([initial]+rows):
        tick,step=domain["tick"]+offset,domain["step"]+segments*offset
        require(observation["tick"]==tick and observation["physics_step"]==step and
                digest_value(observation["world_identity"])==domain["world"] and digest_value(observation["space_id"])==space and
                digest_value(observation["target_full_id"])==child,"Paired completed cohort skipped time or changed owner")
        inventory=exact_inventory(observation["inventory"],expected_full,selected["atoms"] if compact else [],
                                  domain["native"],domain["total"])
        current=full_cohort(observation,expected_full)
        actual_full(observation["retained_physical"],current[source],resource,space)
        target=physical(observation["physical"],selected,target_initial["resource"],space)
        for got,wanted in zip(vector(observation["physical"]["effective_local_com"],2,"actual direct-state COM"),selected["mass"][1:3]):
            close(got,wanted,"actual occupied direct-state child COM")
        if compact:
            require(transaction in inventory["compact"],"Compact transaction was replaced during motion")
            slot=inventory["compact"][transaction][0];completed=slot["observation"]
            require(slot["slot"]==0 and digest_value(slot["completed_native_tick"])==tick and
                    digest_value(completed["completed_tick"])==tick-(1 if offset else 0) and
                    digest_value(completed["physics_step"])==step and
                    {k:digest_value(completed[k]) for k in slot_identity}==slot_identity,
                    "Compact material and selected-backend observations mix different frontiers")
            pose_equal(completed["pose"],target["pose"]+target["velocity"],"actual completed compact cohort")
            require(completed["sleeping"]==observation["physical"]["sleeping"],"Compact resting observation differs from actual resource")
        else:actual_full(observation["physical"],current[child],target_initial["resource"],space)
        for key in PARAMETERS:
            require(observation["physical"][key]==initial["physical"][key] and
                    observation["retained_physical"][key]==initial["retained_physical"][key],
                    "Paired actual mechanics parameter changed during continuation: "+key)
        contacts=Counter()
        for other in observation["physical"]["contacts"]:
            other=digest_value(other)
            require(other==resource or other in terrain_resources.values(),"Unattributed actual contact resource")
            contacts["retained_full" if other==resource else "native_terrain"]+=1
        if offset:
            measured=integer(observation["interval_usec"],"owner interval microseconds",0,(1<<63)-1)
            if not observation["physical"]["sleeping"]:loaded.append(measured)
            workers=integer(observation["workers_observed"],"actual native participating workers",0,6)
            worker_counts[workers]+=1;contact_counts.update(contacts)
            observations.append({**target,"sleeping":observation["physical"]["sleeping"],"contacts":dict(contacts)})
    if require_native_contact:
        require(contact_counts["native_terrain"]>0,"Paired contact workload never contacted actual native terrain")
    last=row["final"];expected_final={k:v for k,v in rows[-1].items() if k!="interval_usec"}
    same_fixture(last,expected_final)
    final_shards=full_cohort(last,expected_full)
    final_retained=schedules(row["final_retained_payload"],final_shards[source],last["retained_physical"],
                             domain["tick"]+intervals,domain["step"]+segments*intervals,domain["world"])
    final_target=[] if compact else schedules(row["final_target_payload"],final_shards[child],last["physical"],
                                              domain["tick"]+intervals,domain["step"]+segments*intervals,domain["world"])
    for initial_atoms,final_atoms in ((actual_retained,final_retained),(initial_target_atoms,final_target)):
        require(len(initial_atoms)==len(final_atoms),"Actual final schedule population changed")
        for before,after in zip(initial_atoms,final_atoms):
            require({k:v for k,v in before.items() if k!="next_due_tick"}==
                    {k:v for k,v in after.items() if k!="next_due_tick"} and after["next_due_tick"]>=before["next_due_tick"],
                    "Actual full material lineage changed or its schedule reversed")
    terrain_geometry(row["final_terrain"],specification,space,terrain_resources)
    retirement=row["whole_owner_retirement"]
    require(retirement.get("ok") is True and row["raw_resources_retired"] is True,
            "Actual whole-owner shutdown was not acknowledged")
    if compact:
        disposed=retirement["m5_micro_resource_retirement"]
        require(disposed["all_bodies_freed"] is True and len(disposed["resources"])==1,"Actual compact resource retirement incomplete")
        receipt=disposed["resources"][0]
        require(digest_value(receipt["resource_id"])==target_initial["resource"] and receipt["body_freed"] is True and
                receipt["natural_material_retirement"] is False and receipt["scope"]=="explicit_whole_owner_disposal" and
                digest_value(receipt["completed_tick"])==domain["tick"]+intervals,"Wrong or relabelled actual compact shutdown receipt")
    return {"case_id":row["case_id"],"representation":row["representation"],"input_sha256":row["input_sha256"],
            "actual_canonical_digest":domain["canonical"]["canonical_component_digest"],"occupied_cells":len(selected["atoms"]),
            "retained_source_cells":93,"material_partition":"PASS","actual_geometry_and_mass":"PASS",
            "actual_birth_incarnation_and_schedules":"OBSERVED_AND_BOUND","shared_completed_cohort":"PASS",
            "requested_ccd_mode":2,"actual_selected_backend_ccd_mode":initial["physical"]["ccd"],
            "general_rigid_body_ccd":"NOT_QUALIFIED_BY_ENABLED_MODE_READBACK",
            "native_intervals":intervals,"mechanical_segments_per_interval":segments,"reported_contact_samples":dict(contact_counts),
            "actual_worker_population":dict(worker_counts),"loaded_intervals":len(loaded),
            "owner_interval_timing":timing([r["interval_usec"] for r in rows],"complete owner interval; diagnostic observers excluded"),
            "loaded_owner_interval_timing":timing(loaded,"target still mechanically awake at completed observation") if loaded else None,
            "actual_resource_shutdown":"PASS","exact_future_solver_continuation":"NOT_CLAIMED"},observations,domain


def error_metrics(values,units):
    require(len(values)==180 and all(math.isfinite(v) and v>=0 for v in values),"Invalid paired physical difference")
    ordered=sorted(values)
    return {"samples":len(values),"p50":ordered[89],"p95":ordered[170],"p99":ordered[178],
            "worst":ordered[-1],"rms":math.sqrt(sum(v*v for v in values)/len(values)),"units":units}


def reduce_report(report):
    expected=inputs()
    require(report.get("ok") is True and report.get("failures")==[] and report.get("original405_matched_execution_count")==0 and
            len(report["records"])==2*len(expected["cases"]),"Paired actual campaign failed or relabelled original405 status")
    results=[];pairs=[]
    for entry in expected["cases"]:
        identifier=entry["input"]["case_id"]
        selected=[r for r in report["records"] if r["case_id"]==identifier]
        pair={r["representation"]:r for r in selected}
        require(len(selected)==2 and set(pair)=={"full","compact"},"Missing or duplicate paired actual representation")
        full_result,full,full_domain=reduce_execution(pair["full"],entry)
        compact_result,compact,compact_domain=reduce_execution(pair["compact"],entry)
        for key in ("atoms","source_bounds","bounds","component_root","mass","parent_mass","parent_pose","proposed_pose"):
            same_fixture(full_domain["capture"][key],compact_domain["capture"][key])
        same_fixture(full_domain["full_atoms"],compact_domain["full_atoms"])
        require(full_domain["full"]==compact_domain["full"] and full_domain["native"]==compact_domain["native"] and
                full_domain["total"]==compact_domain["total"] and full_domain["tick"]==compact_domain["tick"] and
                full_domain["step"]==compact_domain["step"],"Actual paired initial custody or time differs")
        for label in ("physical","retained_physical"):
            a,b=(pair[representation]["initial"][label] for representation in ("full","compact"))
            for key in PARAMETERS:
                close(a[key],b[key],"paired initial mechanics parameter "+label+" "+key)
            pose_equal(a["pose"]+a["velocity"],b["pose"]+b["velocity"],"paired actual initial mechanical input")
        position=[math.dist(a["world_com"],b["world_com"]) for a,b in zip(full,compact)]
        rotation=[abs(math.remainder(a["pose"][2]-b["pose"][2],2*math.pi)) for a,b in zip(full,compact)]
        velocity=[math.dist(a["velocity"][:2],b["velocity"][:2]) for a,b in zip(full,compact)]
        spin=[abs(a["velocity"][2]-b["velocity"][2]) for a,b in zip(full,compact)]
        results.extend((full_result,compact_result))
        atom_clocks=sorted({(a["incarnation"],a["birth_tick"],a["next_due_tick"]) for a in full_domain["capture"]["atoms"]})
        pairs.append({"case_id":identifier,"input_sha256":entry["input_sha256"],
            "supplementary_actual_preparation":"MATCHED","original_reference_ids":entry["input"]["original_reference_ids"],
            "original405_matched_status":"NOT_RUN","actual_initial_atom_clocks":[list(v) for v in atom_clocks],
            "parent_actual_rotation":full_domain["capture"]["parent_pose"][2],
            "parent_actual_linear_velocity":full_domain["capture"]["parent_pose"][3:5],
            "parent_actual_angular_velocity":full_domain["capture"]["parent_pose"][5],
            "position_difference":error_metrics(position,"cells"),"orientation_difference":error_metrics(rotation,"radians"),
            "linear_velocity_difference":error_metrics(velocity,"cells/second"),
            "angular_velocity_difference":error_metrics(spin,"radians/second"),
            "sleep_disagreement_intervals":sum(a["sleeping"]!=b["sleeping"] for a,b in zip(full,compact)),
            "contact_category_disagreement_intervals":sum(a["contacts"]!=b["contacts"] for a,b in zip(full,compact)),
            "equal_exported_motion_intervals":sum(all(v==0 for v in error) for error in zip(position,rotation,velocity,spin)),
            "physical_equivalence":"INCONCLUSIVE_NO_ADMITTED_TOLERANCE", "deviations_from_original405":[
                "Actual authored material lineage and schedules; observed rather than reset to original fixture clocks",
                "Ninety-three retained source atoms remain in each admitted mechanical space",
                "Actual connected-source impulse, one native interval for moving cases, and managed one-cell bridge cut",
                "Padded actual Registry storage and supplementary floor/wall/steps geometry",
                "All original405 matched statuses remain unchanged"],
            "interpretation":"Observed differences retain adverse contact behavior; no general physical equivalence or SI calibration inferred"})
    return {"schema":"cybersand.m5.paired-actual-contact-reduction.v1","ok":True,"executions":results,"pairs":pairs,
            "paired_inputs":len(pairs),"actual_executions":len(results),"actual_native_intervals":180*len(results),
            "original_fixture_generator_blob":expected["original_fixture_generator_blob"],"original405_matched_executions":0,
            "complete_material_custody":"PASS","exact_installed_geometry_and_mass":"PASS",
            "actual_schedule_observation":"PASS","physical_equivalence":"INCONCLUSIVE_NO_ADMITTED_TOLERANCE",
            "historical_17_32_adverse_comparisons":"PRESERVED","source_runtime_custody":"EXTERNAL_EXACT_SOURCE_MANIFEST_REQUIRED",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    def record(value,representation="full"):
        return next(r for r in value["records"] if r["representation"]==representation)
    mutations={
        "changed_registered_input":lambda r:record(r)["input"].update(gravity_cells_s2=61),
        "lost_actual_source_cell":lambda r:record(r)["preparation"]["initial_inventory"]["coherent_atoms"].pop(),
        "changed_actual_source_mass":lambda r:record(r)["preparation"]["initial_physical"].update(mass=1),
        "wrong_actual_cut":lambda r:record(r)["preparation"].update(cut_index=0),
        "changed_canonical_schedule":lambda r:record(r)["inspection"]["capture"]["atoms"][0].update(birth_tick="999"),
        "changed_observed_full_schedule":lambda r:record(r)["initial_target_payload"]["source"]["atoms"][0].update(birth_tick="999"),
        "stale_schedule_frontier":lambda r:record(r)["final_retained_payload"].update(completed_tick="1"),
        "invented_future_schedule":lambda r:record(r)["final_target_payload"]["source"]["atoms"][0].update(birth_tick="999"),
        "missing_actual_child":lambda r:record(r)["initial"].update(target_full_id="0"),
        "wrong_actual_child_space":lambda r:record(r)["rows"][12]["physical"].update(space_id="1"),
        "changed_actual_shape_basis":lambda r:record(r)["rows"][12]["physical"]["shapes"][0]["transform"].__setitem__(0,2),
        "phantom_actual_shape":lambda r:record(r)["rows"][12]["physical"]["shapes"][0]["half_extents"].__setitem__(0,20),
        "changed_actual_mass":lambda r:record(r)["rows"][12]["physical"].update(mass=1),
        "changed_actual_inertia":lambda r:record(r)["rows"][12]["physical"].update(inertia=1),
        "changed_actual_compact_direct_com":lambda r:record(r,"compact")["rows"][12]["physical"]["effective_local_com"].__setitem__(0,999),
        "changed_actual_collision_policy":lambda r:record(r)["rows"][12]["physical"].update(mask=0),
        "unattributed_actual_contact":lambda r:record(r)["rows"][12]["physical"]["contacts"].append("99999999"),
        "lost_retained_full_resource":lambda r:record(r)["rows"][12]["retained_physical"].update(resource_id="99999999"),
        "lost_native_inventory":lambda r:record(r)["rows"][12]["inventory"]["world_material_counts"].__setitem__(1,0),
        "changed_actual_terrain_basis":lambda r:next(t for t in record(r)["final_terrain"] if t["shapes"])["shapes"][0]["transform"].__setitem__(1,1),
        "lost_completed_cohort":lambda r:record(r)["rows"][12]["full_shards"].pop(),
        "duplicated_native_interval":lambda r:record(r)["rows"][12].update(tick=1),
        "duplicated_mechanical_interval":lambda r:record(r)["rows"][12].update(physics_step=1),
        "lost_compact_atom":lambda r:record(r,"compact")["rows"][12]["inventory"]["micro_slots"][0]["inventory"].pop(),
        "stale_compact_generation":lambda r:record(r,"compact")["rows"][12]["inventory"]["micro_slots"][0]["observation"].update(destination_generation="999999"),
        "stale_compact_cohort":lambda r:record(r,"compact")["rows"][12]["inventory"]["micro_slots"][0]["observation"].update(physics_step="1"),
        "wrong_completed_compact_pose":lambda r:record(r,"compact")["rows"][12]["inventory"]["micro_slots"][0]["observation"]["pose"].__setitem__(0,1000),
        "missing_actual_shutdown":lambda r:record(r,"compact")["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
        "invented_natural_retirement":lambda r:record(r,"compact")["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"][0].update(natural_material_retirement=True),
        "relabelled_original405":lambda r:r.update(original405_matched_execution_count=8),
    }
    refused=[]
    for label,mutate in mutations.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:reduce_report(changed)
        except (AssertionError,ValueError,KeyError,TypeError,IndexError):refused.append(label)
        else:raise ValueError("Adverse paired actual evidence was accepted: "+label)
    return refused


def main():
    parser=argparse.ArgumentParser();parser.add_argument("log",type=Path)
    parser.add_argument("--output",type=Path);parser.add_argument("--adverse",action="store_true");args=parser.parse_args()
    content=args.log.read_text(encoding="utf-8")
    reports=[json.loads(line.split(MARKER,1)[1]) for line in content.splitlines() if MARKER in line]
    if not reports and content.lstrip().startswith("{"):reports=[json.loads(content)]
    require(len(reports)==1,"Exactly one actual paired engine report is required")
    result=reduce_report(reports[0])
    if args.adverse:result["adverse_controls"]=adverse(reports[0])
    rendered=json.dumps(result,indent=2)+"\n"
    if args.output:args.output.write_text(rendered,encoding="utf-8")
    else:print(rendered,end="")


if __name__=="__main__":main()
