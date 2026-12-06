"""Independent full/native observations for all 65 prescribed original rest IDs.

Exact matter, occupied geometry and actual resource observations are checked.
Distinct accelerations/contact laws, Sand cargo and revoked motion claims stay
visible; no general mechanical-equivalence tolerance is introduced.
"""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import hashlib
import json
import math
from pathlib import Path
from canonical import digest_value, require, verify_capture
from common_subset import canonical
from original_native_inputs import inputs
from reduce_common_subset import same_fixture
from reduce_engine import atoms, capture, close, grid_integer, mass_properties, reduce_transfer, vector
from reduce_matched_contacts import expected_native, source_atoms, tuple_payload, schedules

MARKER = "M5_ORIGINAL_NATIVE_RESULT "
PAIR_MARKER = "M5_ORIGINAL_NATIVE_PAIR_RESULT "


def actual_body(row, snapshot):
    payload = source_atoms(snapshot)
    require(snapshot["owns_inventory"] and snapshot["has_body"] and not snapshot["geometry_pending"] and
            digest_value(snapshot["geometry_revision"]) == digest_value(snapshot["applied_physics_revision"]),
            "Unacknowledged full geometry")
    require(digest_value(row["resource_id"]) > 0 and digest_value(row["space_id"]) > 0 and
            row["mode"] == 2 and row["direct_state_available"] and row["layer"] == row["mask"] == 1 and row["ccd"] == 1,
            "Missing selected full resource")
    width = snapshot["width"]
    structural = {(i % width, i // width) for i,v in payload.items() if v[4] == 1}
    mass_points = [(i % width+.5, i // width+.5) for i,v in payload.items() if v[4] in (1,3)]
    require(mass_points and all(v[4] in (1,3) for v in payload.values()), "Unsupported mechanical material role")
    mass = len(mass_points)
    com = [sum(p[k] for p in mass_points)/mass for k in (0,1)]
    inertia = sum((x-com[0])**2+(y-com[1])**2+1/6 for x,y in mass_points)
    for key,wanted in (("mass",mass),("inertia",inertia),("effective_inverse_mass",1/mass),("effective_inverse_inertia",1/inertia)):
        close(row[key],wanted,"actual full/native comparison mass "+key)
    for key in ("com","effective_local_com"):
        for got,wanted in zip(row[key],com): close(got,wanted,"actual cargo-inclusive COM")
    cover = Counter()
    require(0 < len(row["shapes"]) <= 512, "Full geometry capacity")
    for shape in row["shapes"]:
        require(shape["type"] == 4 and digest_value(shape["resource_id"]) > 0, "Actual rectangle resource missing")
        hx,hy = vector(shape["half_extents"],2,"shape half extents")
        a,b,c,d,x,y = vector(shape["transform"],6,"shape transform")
        require([a,b,c,d] == [1,0,0,1], "Full local collision geometry changed")
        x,y,w,h = [grid_integer(v,"exact occupied rectangle") for v in (x-hx,y-hy,hx*2,hy*2)]
        require(w>0 and h>0,"Empty rectangle")
        cover.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    require(set(cover)==structural and all(n==1 for n in cover.values()),"Full collision cover differs from structural matter")
    pose = vector(row["pose"],3,"actual full pose")
    velocity = vector(row["velocity"],3,"actual full velocity")
    for i,(got,wanted) in enumerate(zip(pose+velocity,[snapshot[k] for k in
            ("position_x","position_y","rotation","vx","vy","angular_velocity")])):
        close(math.remainder(got-wanted,2*math.pi) if i==2 else got,0 if i==2 else wanted,"completed full transform")
    ca,sa = math.cos(pose[2]),math.sin(pose[2])
    world_com = [pose[0]+ca*com[0]-sa*com[1],pose[1]+sa*com[0]+ca*com[1]]
    for got,wanted in zip(row["world_com"],world_com):close(got,wanted,"completed full world COM")
    return payload


def inventory(observation, specification, expected_total):
    source = observation["inventory"]
    native = observation["native_world_material_counts"]
    pixels = observation["native_pixel_counts"]
    # The native quantity ledger covers every World chunk. The registered
    # 192x128 observation rectangle does not include Sand that flows beyond its
    # open lateral edges. Target structural matter stays inside its admitted
    # bounds and is observed cell-for-cell; out-of-view Sand stays explicit.
    require(len(native)==len(pixels)==256 and native==source["world_material_counts"] and
            all(pixels[m]==native[m] for m in range(1,256) if m!=2) and
            0<=pixels[2]<=native[2] and sum(pixels)==observation["native_pixel_count"]==192*128,
            "Native rectangular observation disagrees with its declared ledger coverage")
    require(source["held_atoms"]==source["micro_atoms"]==[] and
            not any(slot["active"] for slot in source["micro_slots"]),"Unexpected compact or held material")
    snapshots = {digest_value(s["id"]):s for s in observation["full_shards"]}
    physical = {digest_value(s["id"]):s for s in observation["full_physical"]}
    require(len(snapshots)==len(physical)==len(observation["full_shards"])==observation["full_count"] and
            set(snapshots)==set(physical),"Incomplete actual full roster")
    observed = {}
    total = list(native)
    resources = set()
    for identifier,snapshot in snapshots.items():
        payload = actual_body(physical[identifier],snapshot)
        rid = digest_value(physical[identifier]["resource_id"])
        require(rid not in resources and digest_value(physical[identifier]["space_id"])==digest_value(observation["space_id"]),
                "Duplicate or foreign full RID")
        resources.add(rid)
        for index,value in payload.items():
            observed[identifier,index] = value
            total[value[0]] += 1
    reported = {(digest_value(a["source_id"]),a["local_index"]): tuple(a[k] for k in
                ("material","state_a","state_b","temperature","role","incarnation")) for a in source["coherent_atoms"]}
    require(len(reported)==len(source["coherent_atoms"]) and reported==observed and
            total==source["complete_material_counts"]==expected_total,"Complete material authority is not conservative")
    native_target = {}
    for cell in observation["native_target_cells"]:
        point = (grid_integer(cell["x"],"actual target x"),grid_integer(cell["y"],"actual target y"))
        require(point not in native_target and 0<=point[0]<192 and 0<=point[1]<128 and cell["ok"] and
                cell["owner"]=="World" and cell["material"]==specification["material"] and
                (cell["state_a"],cell["state_b"],cell["temperature"])==(0,0,200) and
                type(cell["mask"]) is int and 0<=cell["mask"]<=65535,
                "Native constituent has lost exact material or occupancy attribution")
        native_target[point] = cell
    require(len(native_target)==native[specification["material"]],"Incomplete direct native target census")
    return snapshots,physical,observed,native_target


def native_motion(observation, specification, previous=None):
    status = observation["status"];lane = status["debris"]
    law=lane.get("gravity_law","historical_q9")
    ratios={"historical_q9":(9,1),"original_60_residual":(64,15),"original_60_ballistic":(64,15)}
    require(law in ratios,"Unknown observed native motion law")
    numerator,denominator=ratios[law]
    if "gravity_law" in lane:
        require(type(lane.get("gravity_numerator")) is int and type(lane.get("gravity_denominator")) is int and
            (lane["gravity_numerator"],lane["gravity_denominator"])==(numerator,denominator),
            "Native acceleration metadata contradicts the observed motion law")
    else:
        require("gravity_numerator" not in lane and "gravity_denominator" not in lane,
            "Incomplete historical native motion-law metadata")
    require(status["tick"]==observation["tick"]==digest_value(status["motion_frontier"]) and
            not status["pending"] and not status["motion_held"],"Incomplete native motion frontier")
    admitted,active,deposited,revoked = (digest_value(lane[k]) for k in ("admitted","active","deposited","revoked"))
    require(admitted==specification["occupied_cells"]==active+deposited+revoked and
            active==len(status["motion"])==digest_value(status["motion_active"]),"Native claim disposition does not close")
    actual = {(c["x"],c["y"]):c for c in observation["native_target_cells"]}
    claims,positions = {},set()
    momentum = [0,0]
    for claim in status["motion"]:
        serial = digest_value(claim["serial"])
        point = tuple(grid_integer(v,"claim lattice coordinate") for v in vector(claim["position"],2,"claim position"))
        velocity = tuple(grid_integer(v,"q256 velocity") for v in vector(claim["velocity_q"],2,"claim velocity"))
        require(serial>0 and serial not in claims and point not in positions and point in actual and
                claim["material"]==specification["material"] and actual[point]["mask"]==0 and all(abs(v)<=2048 for v in velocity),
                "Unknown/duplicate native claim or wrong material")
        claims[serial]=(point,velocity);positions.add(point)
        momentum[0]+=velocity[0];momentum[1]+=velocity[1]
    require(momentum==[lane["launch_x"]+lane["contact_x"]+lane["revoked_x"],
                      lane["launch_y"]+lane["gravity_y"]+lane["clamp_y"]+lane["contact_y"]+lane["revoked_y"]],
            "Native motion exchange ledger does not close")
    if previous:
        require(law==previous["motion_law"],"Native motion law changed during one trajectory")
        require(set(claims)<=set(previous["claims"]) and deposited>=previous["deposited"] and revoked>=previous["revoked"] and
                len(previous["claims"])-len(claims)==deposited-previous["deposited"]+revoked-previous["revoked"],
                "Native missing claims lack actual retirement/revocation attribution")
    return {"claims":claims,"active":active,"deposited":deposited,"revoked":revoked,
        "motion_law":law,"gravity_cells_s2":numerator*3600/(denominator*256),
        "law_observation":"actual_native_metadata" if "gravity_law" in lane else "historical_q9_declaration"}


def preparation(row, specification):
    p = row["preparation"];initial = p["initial_source"]
    source = digest_value(initial["id"]);width = initial["width"]
    require(p["initial_tick"]==1 and p["initial_physics_step"]==0 and p["launch"]=={},
            "Original rest preparation manufactured a tick or launch")
    expected = set()
    for x,y,w,h in (specification["retained_rect"],specification["bridge_rect"]):
        expected.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    expected.update((specification["storage_origin"][0]+x,specification["storage_origin"][1]+y)
                    for x,y in specification["cells"])
    initial_payload = actual_body(p["initial_physical"],initial)
    require({(initial["origin_x"]+i%width,initial["origin_y"]+i//width) for i in initial_payload}==expected and
            len(initial_payload)==specification["occupied_cells"]+94 and
            all(v[:5]==(specification["material"],0,0,200,1) for v in initial_payload.values()),
            "Actual connected material differs from registered source")
    require(source_atoms(p["before_cut"])==initial_payload and p["initial_physical"]["velocity"]==[0,0,0] and
            p["initial_physical"]["pose"]==p["before_cut_physical"]["pose"],"Rest source moved before cut")
    index = p["cut_index"]
    require((initial["origin_x"]+index%width,initial["origin_y"]+index//width)==tuple(specification["cut_world_at_authoring"]) and
            p["cut"]["ok"] and index in initial_payload,"Wrong authored cut")
    after = {i:v for i,v in initial_payload.items() if i!=index}
    require(source_atoms(p["after_cut"])==after,"Cut changed unrelated source material")
    actual_body(p["after_cut_physical"],p["after_cut"])
    selected = capture(row["inspection"]["capture"])
    require(row["inspection"]["ok"] and not selected["owns_material"] and digest_value(selected["source_id"])==source and
            digest_value(selected["captured_tick"])==1 and len(selected["atoms"])==specification["occupied_cells"],
            "Missing exact component inspection")
    verify_capture(selected)
    target = {(specification["storage_origin"][0]+x,specification["storage_origin"][1]+y) for x,y in specification["cells"]}
    require({(selected["source_bounds"][0]+a["source_index"]%width,
              selected["source_bounds"][1]+a["source_index"]//width) for a in selected["atoms"]}==target and
            all(after[a["source_index"]]==tuple_payload(a) for a in selected["atoms"]),
            "Inspected component differs from original occupied geometry/payload")
    world = digest_value(row["initial"]["status"]["world_identity"])
    source_schedule = schedules(p["after_cut_payload"],p["after_cut"],p["after_cut_physical"],1,0,world)
    by_index = {a["source_index"]:a for a in source_schedule}
    require(all(by_index[a["source_index"]]=={**a,"local_index":a["source_index"]} for a in selected["atoms"]),
            "Source clocks or incarnation changed during capture")
    require(all((a["incarnation"],a["birth_tick"],a["next_due_tick"])!=(1,0,1) for a in selected["atoms"]),
            "Actual source lineage was relabelled as original authored tick zero")
    _,native = expected_native(specification)
    total = list(native);total[specification["material"]]+=specification["occupied_cells"]+93
    require(p["after_cut_inventory"]["complete_material_counts"]==total,"Actual source census differs")
    return source,selected,source_schedule,total,world


def constituent_com(payload, actual, material):
    points = [(i % payload["width"]+.5,i // payload["width"]+.5) for i,v in source_atoms(payload).items() if v[0]==material]
    require(points,"No target constituent matter")
    x,y,a = actual["pose"];ca,sa=math.cos(a),math.sin(a)
    return [sum(x+ca*px-sa*py for px,py in points)/len(points),sum(y+sa*px+ca*py for px,py in points)/len(points)]


def execution(row, entry):
    spec = entry["input"]
    same_fixture(row["input"],spec)
    require(row["case_id"]==spec["case_id"] and row["input_sha256"]==entry["input_sha256"] and
            "failure" not in row and row["representation"] in ("full","native") and len(row["rows"])==120,
            "Prescribed full/native execution missing or physically refused")
    source,selected,source_schedule,total,world = preparation(row,spec)
    native = row["representation"]=="native"
    child = digest_value(row["initial"]["target_full_id"])
    require((native and child==0) or (not native and child>0 and child!=source),"Wrong representation owner identity")
    if native:
        transfer = reduce_transfer(row["admission"],"translating_native",(7,43,62))
        require(transfer["atoms"]==spec["occupied_cells"] and row["admission"]["dynamic"] and
                capture(row["admission"]["capture"])==selected,"Native transfer changed exact capture")
    else:
        require(row["admission"]["accepted"] and row["admission"]["body_count"]==2 and
                row["admission"]["admission"]["slot_limit"]==16,"Ordinary full fragmentation missing")
    retained = {a["source_index"]:tuple_payload(a) for a in source_schedule
                if a["source_index"] not in {v["source_index"] for v in selected["atoms"]}}
    require(len(retained)==93,"Wrong retained source population")
    expected_target = {a["local_index"]:tuple_payload(a) for a in selected["atoms"]}
    observations = [row["initial"],*row["rows"]]
    resources = {};centres=[];motion=None;cargo=[];worker_observations=set();revocation_events=[];outside_sand=[];protected_overlap=[]
    for interval,observed in enumerate(observations):
        require(observed["tick"]==1+interval and observed["physics_step"]==interval*spec["segments_per_interval"],
                "Skipped or repeated semantic time")
        snapshots,physical,full_payload,native_targets = inventory(observed,spec,total)
        require(set(snapshots)==({source} if native else {source,child}),"Unrequested coherent promotion or loss")
        source_payload = source_atoms(snapshots[source])
        require({i:v for i,v in source_payload.items() if v[0]==spec["material"]}==retained,
                "Retained source lost original constituent identity")
        for identifier,snapshot in snapshots.items():
            rid=digest_value(physical[identifier]["resource_id"])
            if identifier in resources:require(resources[identifier]==rid,"Existing full RID was replaced")
            resources[identifier]=rid
            close(physical[identifier]["gravity_scale"]*row["project_default_gravity"],60,"Unchanged original full gravity")
            require(all(v[0]==spec["material"] and v[:5]==(spec["material"],0,0,200,1) or
                        v[0]==2 and v[4]==3 for v in source_atoms(snapshot).values()),
                    "Unexpected full material transformation or cargo role")
        cargo.append(sum(v[0]==2 and v[4]==3 for v in full_payload.values()))
        outside_sand.append(observed["native_world_material_counts"][2]-observed["native_pixel_counts"][2])
        worker_observations.add(observed["workers_observed"])
        if native:
            require(len(native_targets)==spec["occupied_cells"],"Native constituent material disappeared")
            prior=motion;motion=native_motion(observed,spec,motion)
            for point,cell in native_targets.items():
                if not cell["mask"]:continue
                require(motion["revoked"]>0,"Protected native matter lacks an explicit revoked motion disposition")
                covered=False
                for identifier,snapshot in snapshots.items():
                    x,y,a=physical[identifier]["pose"];ca,sa=math.cos(a),math.sin(a);half=(abs(ca)+abs(sa))*.5
                    for index,payload in source_atoms(snapshot).items():
                        if payload[4]!=1:continue
                        lx,ly=index%snapshot["width"]+.5,index//snapshot["width"]+.5
                        dx,dy=point[0]+.5-(x+ca*lx-sa*ly),point[1]+.5-(y+sa*lx+ca*ly)
                        if abs(dx)<half+.5-1e-9 and abs(dy)<half+.5-1e-9 and abs(dx*ca+dy*sa)<half+.5-1e-9 and abs(-dx*sa+dy*ca)<half+.5-1e-9:
                            covered=True
                require(covered,"Recorded native mask has no actual full occupied projection")
                protected_overlap.append({"interval":interval,"position":list(point),"native_mask_id":cell["mask"],
                    "motion_claim":"REVOKED","native_material_retained":True})
            if prior and motion["revoked"]>prior["revoked"]:
                revocation_events.append({"interval":interval,"new_revoked":motion["revoked"]-prior["revoked"],
                    "native_target_cells":len(native_targets),"complete_material_census":"PASS"})
            centres.append([sum(point[k]+.5 for point in native_targets)/len(native_targets) for k in (0,1)])
        else:
            target_payload=source_atoms(snapshots[child])
            require({i:v for i,v in target_payload.items() if v[0]==spec["material"]}==expected_target and not native_targets,
                    "Full target constituent topology changed")
            centres.append(constituent_com(snapshots[child],physical[child],spec["material"]))
        if interval:
            completed=observed["mechanical"]
            require(completed["phase"]=="complete" and completed["native_tick_completed"] and
                    completed["native_tick"]==observed["tick"] and completed["physics_step"]==observed["physics_step"] and
                    completed["completed_segments"]==completed["segment_count"]==spec["segments_per_interval"],
                    "Actual selected owner did not complete the prescribed interval")
            close(completed["consumed_delta"],1/60,"Actual interval duration")
    final = row["final"]
    for key in ("tick","physics_step","inventory","native_target_cells","full_physical"):
        same_fixture(final[key],row["rows"][-1][key])
    last_snapshots={digest_value(s["id"]):s for s in final["full_shards"]}
    schedules(row["final_retained_payload"],last_snapshots[source],final["retained_physical"],121,120*spec["segments_per_interval"],world)
    if not native:
        schedules(row["final_target_payload"],last_snapshots[child],final["physical"],121,120*spec["segments_per_interval"],world)
    else:require(row["initial_target_payload"]==row["final_target_payload"]=={},"Native material masquerades as full body")
    retired = row["whole_owner_retirement"]
    require(retired["accepted"] and retired["phase"]=="held" and retired["native_tick"]==121 and
            retired["physics_step"]==120*spec["segments_per_interval"],"Actual whole-owner retirement frontier missing")
    return {"case_id":spec["case_id"],"representation":row["representation"],"execution":"COMPLETED",
            "native_intervals":120,"mechanical_segments":120*spec["segments_per_interval"],
            "material_custody":"PASS","actual_geometry_and_mass":"PASS","native_workers_requested":spec["native_workers"],
            "worker_observations":sorted(worker_observations),"maximum_actual_sand_cargo":max(cargo),
            "maximum_ledger_sand_outside_observation_rectangle":max(outside_sand),
            "native_spatial_observation_scope":"Every admitted structural constituent cell; fixed192x128 native pixels; global Sand accounting uses the authoritative World ledger",
            "final_native_claims":({k:motion[k] for k in ("active","deposited","revoked")} if motion else None),
            "native_motion_law":motion["motion_law"] if motion else None,
            "native_gravity_cells_s2":motion["gravity_cells_s2"] if motion else None,
            "native_law_observation":motion["law_observation"] if motion else None,
            "motion_revocation_events":revocation_events,"protected_native_constituent_observations":protected_overlap,
            "all_native_constituents_outside_full_occupancy":"FAIL" if protected_overlap else "PASS"},centres,selected


def reduce_pair(records, entry):
    require(len(records)==2 and [r["representation"] for r in records]==["full","native"],"Prescribed representation pair missing")
    spec=entry["input"];original=json.loads(spec["original_fixture_json"])
    require(hashlib.sha256(canonical(original)).hexdigest()==spec["original_fixture_sha256"] and
            original["case_id"]==spec["case_id"] and original["motion"]=="rest" and
            original["material_id"]==spec["material"] and original["native_intervals"]==spec["native_intervals"]==120 and
            original["native_workers"]==spec["native_workers"] and
            original["segments_per_interval"]==spec["segments_per_interval"],"Original fixture or prescribed scheduling changed")
    left,a,ca=execution(records[0],entry);right,b,cb=execution(records[1],entry)
    for key in ("atoms","bounds","source_bounds","mass","parent_mass","parent_pose","proposed_pose","component_root"):
        same_fixture(ca[key],cb[key])
    require(records[0]["initial"]["inventory"]["complete_material_counts"]==
            records[1]["initial"]["inventory"]["complete_material_counts"],"Actual pair starts with different total matter")
    errors=[math.dist(x,y) for x,y in zip(a,b)]
    require(len(errors)==121 and errors[0]<1e-5,"Actual paired constituent COM does not share its initial location")
    ordered=sorted(errors[1:])
    return {"case_id":spec["case_id"],"fixture_sha256":spec["original_fixture_sha256"],"derived_input_sha256":entry["input_sha256"],
            "matched_status":"NOT_RUN","execution":"PARTIAL_COMPARISON","physical_disposition":"INCONCLUSIVE",
            "input_deviations":spec["original_input_deviations"],"material":spec["material"],"terrain":spec["terrain"],
            "samples":120,"constituent_com_difference_cells":{"p50":ordered[59],"p95":ordered[113],"p99":ordered[118],
                "maximum":ordered[-1],"rms":math.sqrt(sum(v*v for v in errors[1:])/120)},
            "full_gravity_cells_s2":60,"native_q256_gravity_cells_s2":right["native_gravity_cells_s2"],
            "native_motion_law":right["native_motion_law"],"native_law_observation":right["native_law_observation"],
            "historical_input_native_q256_gravity_cells_s2":126.5625,
            "additional_observed_input_deviations":([] if right["native_motion_law"]=="historical_q9" else
                ["Current source selects "+right["native_motion_law"]+"; the retained v1 input's q9 declaration is historical, not the observed acceleration."]),
            "interpretation":"Coherent bodies and independent lattice carriers retain distinct contact/deposition laws; observed differences receive no trajectory-equivalence credit."},[left,right]


def adverse_pair(records, entry):
    def row(value,kind="full"):return next(r for r in value if r["representation"]==kind)
    def change_motion_law(value):
        native=row(value,"native")
        original=native["initial"]["status"]["debris"].get("gravity_law","historical_q9")
        law,numerator,denominator=("original_60_ballistic",64,15) if original=="historical_q9" else ("historical_q9",9,1)
        native["rows"][10]["status"]["debris"].update(
            gravity_law=law,gravity_numerator=numerator,gravity_denominator=denominator)
    changes={
        "changed_fixture_hash":lambda v:row(v)["input"].update(original_fixture_sha256="0"*64),
        "changed_workers":lambda v:row(v)["input"].update(native_workers=99),
        "changed_segments":lambda v:row(v)["input"].update(segments_per_interval=99),
        "shortened_full_trajectory":lambda v:row(v)["rows"].pop(),
        "hidden_native_trajectory":lambda v:row(v,"native")["rows"].clear(),
        "invented_tick_zero":lambda v:row(v)["preparation"].update(initial_tick=0),
        "lost_captured_atom":lambda v:row(v)["inspection"]["capture"]["atoms"].pop(),
        "lost_full_material":lambda v:row(v)["rows"][10]["inventory"]["coherent_atoms"].pop(),
        "wrong_actual_mass":lambda v:row(v)["rows"][10]["full_physical"][0].update(mass=999),
        "lost_actual_shape":lambda v:row(v)["rows"][10]["full_physical"][0]["shapes"].pop(),
        "manufactured_matching_gravity":lambda v:row(v)["rows"][10]["full_physical"][0].update(gravity_scale=1),
        "missing_native_material":lambda v:row(v,"native")["rows"][10]["native_target_cells"].pop(),
        "native_payload_loss":lambda v:row(v,"native")["rows"][10]["native_target_cells"][0].update(temperature=300),
        "native_protected_occupancy":lambda v:row(v,"native")["rows"][10]["native_target_cells"][0].update(mask=1),
        "invented_native_motion":lambda v:row(v,"native")["initial"]["status"]["motion"][0].update(velocity_q=[1,1]),
        "invented_deposition":lambda v:row(v,"native")["rows"][10]["status"]["debris"].update(deposited="99"),
        "unknown_native_motion_law":lambda v:row(v,"native")["rows"][10]["status"]["debris"].update(gravity_law="invented"),
        "wrong_native_acceleration_ratio":lambda v:row(v,"native")["rows"][10]["status"]["debris"].update(gravity_numerator=65),
        "invalid_native_acceleration_denominator":lambda v:row(v,"native")["rows"][10]["status"]["debris"].update(gravity_denominator=True),
        "changed_native_law_mid_trajectory":change_motion_law,
        "changed_native_quantity":lambda v:row(v,"native")["rows"][10]["native_pixel_counts"].__setitem__(entry["input"]["material"],999),
        "repeated_time":lambda v:row(v)["rows"][10].update(tick=1),
        "missing_owner_retirement":lambda v:row(v,"native")["whole_owner_retirement"].update(accepted=False),
    }
    rejected=[]
    for name,change in changes.items():
        modified=copy.deepcopy(records);change(modified)
        try:reduce_pair(modified,entry)
        except (ValueError,AssertionError,KeyError,TypeError,IndexError):rejected.append(name)
        else:raise ValueError("Adverse original-native evidence accepted: "+name)
    return rejected


def reduce_log(path, run_adverse=False):
    expected=inputs();pairs=[];executions=[];terminal=None;first=None;special={}
    for line in path.open(encoding="utf-8",errors="strict"):
        if line.startswith(PAIR_MARKER):
            value=json.loads(line[len(PAIR_MARKER):]);index=len(pairs)
            require(index<len(expected["cases"]),"Unexpected extra original-native pair")
            entry=expected["cases"][index]
            require(value["case_id"]==entry["input"]["case_id"],"Original-native population reordered or replaced")
            result,rows=reduce_pair(value["records"],entry);pairs.append(result);executions.extend(rows)
            if first is None:first=(value["records"],entry)
            if any(r["motion_revocation_events"] for r in rows):special["revocation"]=(value["records"],entry)
            if any(r["maximum_actual_sand_cargo"] for r in rows):special["cargo"]=(value["records"],entry)
        elif line.startswith(MARKER):
            require(terminal is None,"Duplicate final native comparison receipt")
            terminal=json.loads(line[len(MARKER):])
    require(terminal and terminal.get("ok") is True and terminal.get("failures")==[] and
            terminal.get("streamed_pairs")==terminal.get("declared_pairs")==len(pairs)==65 and
            not terminal.get("probe_only") and terminal.get("original405_matched_execution_count")==0 and
            terminal.get("common_registry_sha256")==expected["common_registry_sha256"],
            "Full 65-pair campaign did not complete or original matching was claimed")
    same_fixture(terminal["original405_admission_matrix"],expected["original405_admission_matrix"])
    rejected=adverse_pair(*first) if run_adverse else []
    if run_adverse and "revocation" in special:
        records,entry=special["revocation"];modified=copy.deepcopy(records)
        for observed in [modified[1]["initial"],*modified[1]["rows"],modified[1]["final"]]:
            if int(observed["status"]["debris"]["revoked"]):observed["status"]["debris"]["revoked"]="0"
        try:reduce_pair(modified,entry)
        except (ValueError,AssertionError,KeyError,TypeError,IndexError):rejected.append("concealed_granular_motion_revocation")
        else:raise ValueError("Concealed native revocation accepted")
    if run_adverse and "cargo" in special:
        records,entry=special["cargo"];modified=copy.deepcopy(records);changed=False
        for observed in modified[0]["rows"]:
            for shard in observed["full_shards"]:
                if 3 in shard["roles"]:
                    shard["roles"][shard["roles"].index(3)]=1;changed=True;break
            if changed:break
        require(changed,"Expected actual Sand cargo disappeared")
        try:reduce_pair(modified,entry)
        except (ValueError,AssertionError,KeyError,TypeError,IndexError):rejected.append("concealed_sand_cargo_role")
        else:raise ValueError("Concealed actual Sand cargo accepted")
    occupancy_failures=[{"case_id":row["case_id"],"representation":row["representation"],
                         "predicate":"all_native_constituents_outside_full_occupancy",
                         "disposition":"FAIL","observations":row["protected_native_constituent_observations"]}
                        for row in executions if row["all_native_constituents_outside_full_occupancy"]=="FAIL"]
    return {"schema":"cybersand.m5.original-native-partial-reduction.v1","ok":True,"evidence_reduction":"PASS",
            "campaign_execution_completed":True,"physical_execution_disposition":"COMPLETED",
            "case_count":405,"partial_original_ids":65,"matched_executions":0,"physical_disposition":"INCONCLUSIVE",
            "common_registry_sha256":expected["common_registry_sha256"],"selection_counts":expected["selection_counts"],
            "actual_native_intervals":15600,"actual_trajectories":130,"executions":executions,"pairs":pairs,
            "occupancy_qualification":"FAIL" if occupancy_failures else "PASS",
            "physical_predicate_failures":occupancy_failures,
            "original405_admission_matrix":expected["original405_admission_matrix"],
            "adverse_rejections":rejected,"source_runtime_custody":"EXTERNAL_EXACT_SOURCE_MANIFEST_REQUIRED",
            "historical_failed_trajectories_and_divergences":"PRESERVED; no equivalence tolerance",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log",type=Path);parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--adverse",action="store_true")
    args=parser.parse_args();result=reduce_log(args.log,args.adverse)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print(json.dumps({"ok":True,"pairs":65,"trajectories":130,"native_intervals":15600,
                      "physical_disposition":"INCONCLUSIVE","adverse_rejections":len(result["adverse_rejections"])}))


if __name__=="__main__":main()
