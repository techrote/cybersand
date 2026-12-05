"""Three original identities executed through explicitly partial actual inputs."""
import math
from canonical import digest_value, integer, require, verify_capture, verify_exact_rectangles
from common_subset import subset
from metrics import timing
from reduce_engine import atoms, capture, close, grid_integer, mass_properties, quantiles, reduce_source_partition, vector
from reduce_micro_material import inventory, reduce_compact_disposal


def same_fixture(actual, expected):
    if isinstance(expected, dict):
        require(isinstance(actual, dict) and set(actual) == set(expected), "Original fixture keys changed")
        for key in expected: same_fixture(actual[key], expected[key])
    elif isinstance(expected, list):
        require(isinstance(actual, list) and len(actual) == len(expected), "Original fixture array changed")
        for got, want in zip(actual, expected): same_fixture(got, want)
    elif type(expected) in (int, float):
        require(type(actual) in (int, float) and math.isfinite(actual) and actual == expected, "Original fixture numeric value changed")
    else:
        require(type(actual) is type(expected) and actual == expected, "Original fixture value changed")


def physical(value, payload, resource=None, space=None):
    rid, sid = digest_value(value["resource_id"]), digest_value(value["space_id"])
    require(rid > 0 and sid > 0 and (resource is None or rid == resource) and (space is None or sid == space) and
            value["mode"] == 2, "Actual comparison resource identity or mechanical mode changed")
    width = payload["bounds"][2]
    mass, x, y, inertia = mass_properties(payload["atoms"], width)
    for got, want in zip([value["mass"],*vector(value["com"],2,"actual COM"),value["inertia"],
                          value["effective_inverse_mass"],value["effective_inverse_inertia"]], (mass,x,y,inertia,1/mass,1/inertia)):
        close(got,want,"actual comparison mass properties")
    pose = vector(value["pose"],3,"actual comparison pose")
    velocity = vector(value["velocity"],3,"actual comparison velocity")
    world_com = [pose[0]+math.cos(pose[2])*x-math.sin(pose[2])*y,pose[1]+math.sin(pose[2])*x+math.cos(pose[2])*y]
    for got,want in zip(vector(value["world_com"],2,"actual world COM"),world_com): close(got,want,"actual World COM transform")
    rectangles=[]
    for shape in value["shapes"]:
        require(digest_value(shape["resource_id"]) > 0 and shape["type"] == 4,"Missing actual rectangle shape")
        hx,hy=vector(shape["half_extents"],2,"actual half extents")
        a,b,c,d,tx,ty=vector(shape["transform"],6,"actual shape transform")
        for got,want in zip((a,b,c,d),(1,0,0,1)):close(got,want,"actual rectangle basis")
        rectangles.append([grid_integer(v,"actual occupied rectangle")for v in (tx-hx,ty-hy,2*hx,2*hy)])
    verify_exact_rectangles(payload["atoms"],width,rectangles)
    require(type(value["sleeping"]) is bool and isinstance(value["contacts"],list) and
            all(digest_value(r)>0 for r in value["contacts"]),"Invalid actual resting/contact observations")
    return {"resource":rid,"space":sid,"mass":mass,"inertia":inertia,"world_com":world_com,"pose":pose,"velocity":velocity}


def payload_partition(row, payload, retained_cells=21):
    initial,admitted,final=(inventory(row[key])for key in ("initial_inventory","post_transfer_inventory","final_inventory"))
    require(initial["complete"]==admitted["complete"]==final["complete"] and initial["native"]==admitted["native"]==final["native"] and
            not initial["micro"] and not initial["held"] and not admitted["held"] and not final["held"],"Common comparison global inventory does not close")
    retained=dict(initial["coherent"])
    for atom in payload["atoms"]:
        key=(digest_value(payload["source_id"]),atom["source_index"])
        expected=tuple(atom[k]for k in ("material","state_a","state_b","temperature","role","incarnation"))
        require(retained.pop(key,None)==expected,"Actual initial source did not own the captured comparison atom")
    require(len(retained)==retained_cells,"Additional retained source differs from declared partial-input deviation")
    if row["representation"]=="micro":
        require(admitted["micro"]==final["micro"]==payload["atoms"],"Actual compact material credit or continuation changed payload")
    else:
        require(not admitted["micro"] and not final["micro"],"Ordinary rigid control unexpectedly owns compact material")
        child=digest_value(row["reference_child_id"])
        require(child>0 and child!=digest_value(payload["source_id"]),"Ordinary rigid route did not create a distinct Registry child")
        for atom in payload["atoms"]:
            retained[(child,atom["local_index"])]=tuple(atom[k]for k in ("material","state_a","state_b","temperature","role","incarnation"))
    require(retained==admitted["coherent"]==final["coherent"],"Actual coherent source/child tuple partition differs")
    return initial,admitted,final


def reduce_execution(row, entry, disposal=None, retained_cells=21):
    fixture=entry["fixture"]
    same_fixture(row["original_fixture"],fixture)
    require(row["fixture_sha256"]==entry["fixture_sha256"] and row["case_id"]==fixture["case_id"] and
            row["disposition"]=="PARTIAL_COMPARISON" and row["physical_disposition"]=="INCONCLUSIVE" and
            row["execution"]=="COMPLETED" and row["physical_failure"]=={},"Common execution changed its registered partial disposition")
    require(isinstance(row["deviations"],list) and len(row["deviations"])>=5,"Partial comparison omitted input deviations")
    payload=capture(row["capture"]);canonical=verify_capture(payload)
    require(len(payload["atoms"])==fixture["occupied_cells"],"Original occupied population changed")
    child_pose=vector(payload["proposed_pose"],6,"captured comparison child pose")
    width=payload["bounds"][2]
    captured={(grid_integer(child_pose[0],"child origin")+a["local_index"]%width,
               grid_integer(child_pose[1],"child origin")+a["local_index"]//width):a for a in payload["atoms"]}
    expected={(fixture["storage_origin"][0]+a["x"],fixture["storage_origin"][1]+a["y"]):a for a in fixture["cells"]}
    require(set(captured)==set(expected),"Actual captured occupied World coordinates differ from original fixture")
    lineage=[]
    for point,atom in captured.items():
        original=expected[point]
        require(all(atom[k]==original[k] for k in ("material","state_a","state_b","temperature")) and atom["role"]==1,
                "Actual captured material or state differs from common fixture")
        lineage.append({"original":[original["incarnation"],original["birth"],original["due"]],
                        "actual":[atom["incarnation"],atom["birth_tick"],atom["next_due_tick"]]})
    require(all(x["original"]!=x["actual"] for x in lineage),"Registered partial lineage deviation unexpectedly disappeared")
    initial,admitted,final=payload_partition(row,payload,retained_cells)
    terrain={}
    for region in fixture["terrain_regions"]:
        x,y,w,h=region["rect"]
        for dy in range(h):
            for dx in range(w):terrain[(x+dx,y+dy)]=region["material"]
    terrain_counts=[0]*256
    for material in terrain.values():terrain_counts[material]+=1
    require(initial["native"]==terrain_counts,"Actual initial native terrain census differs from original authored regions")
    actual=physical(row["initial_physical"],payload)
    for got,want in zip(actual["world_com"],fixture["initial_com_world"]):close(got,want,"common initial World COM")
    for got,want in zip(actual["velocity"],fixture["velocity_cells_s"]+[fixture["omega_rad_s"]]):close(got,want,"common initial motion")
    close(actual["pose"][2],fixture["angle_rad"],"common initial orientation")
    if row["representation"]=="micro":
        transfer=row["transfer"];source=reduce_source_partition(transfer)
        require(source["capture"]==payload and transfer["destination"]=="microfragment" and transfer["held_inventory"]==[] and
                transfer["native_credit"]==[] and transfer["full_body_count"]==transfer["active_full_body_count"]==1,
                "Actual partial comparison compact source/capacity receipt differs")
        slot=transfer["microfragment"]
        require(slot["active"] is True and atoms(slot["inventory"])==payload["atoms"] and
                digest_value(slot["installation"]["resource_id"])==actual["resource"] and
                digest_value(slot["installation"]["space_id"])==actual["space"]==source["space"] and
                slot["installation"].get("verified") is True and slot["installation"].get("installed") is True,
                "Actual partial comparison compact credit is absent or in another space")
    else:
        ordinary=row["ordinary_fragmentation"]
        require(ordinary.get("accepted") is True and ordinary["body_count"]==ordinary["admission"]["active_bodies"]==2 and
                ordinary["admission"]["slot_limit"]==16 and digest_value(row["reference_child_id"]) in ordinary["roster"]["body_ids"],
                "Ordinary reference did not perform actual full-rigid Registry fragmentation")
    completed=fixture["native_intervals"];segments=fixture["segments_per_interval"]
    require(row["completed_intervals"]==len(row["rows"])==len(row["interval_usec"])==len(row["observation_usec"])==completed and
            row["start_tick"]==digest_value(payload["captured_tick"])==row["initial_inventory"]["tick"] and
            row["final_tick"]==row["final_inventory"]["tick"]==row["start_tick"]+completed and
            row["final_physics_step"]==row["start_physics_step"]+completed*segments,"Common execution clock mismatch")
    observations=[];contact_samples=0
    for i,frame in enumerate(row["rows"],1):
        require(frame["interval"]==i and frame["native_tick"]==row["start_tick"]+i and
                frame["physics_step"]==row["start_physics_step"]+i*segments,"Common trajectory skipped or doubled time")
        observations.append(physical(frame["physical"],payload,actual["resource"],actual["space"]))
        contact_samples+=len(frame["physical"]["contacts"])
    retirement=None
    if row["representation"]=="micro":
        retirement=reduce_compact_disposal(disposal,payload,actual["resource"],actual["space"],row["transfer"]["owner_generation"],
                                           row["final_tick"],len(row["initial_physical"]["shapes"]))
    return {"case_id":fixture["case_id"],"fixture_sha256":entry["fixture_sha256"],"representation":row["representation"],
            "disposition":"PARTIAL_COMPARISON","physical_disposition":"INCONCLUSIVE","actual_custody":"PASS_SCOPED",
            "canonical_component_digest":canonical["canonical_component_digest"],"occupied_cells":len(payload["atoms"]),
            "additional_retained_source_cells":retained_cells,"actual_lineage_deviation":lineage,"deviations":row["deviations"],
            "initial_physical":actual,"completed_intervals":completed,"mechanical_segments":segments,
            "requested_native_workers":fixture["native_workers"],"actual_worker_participation":"NOT_INDEPENDENTLY_ESTABLISHED",
            "reported_contact_samples":contact_samples,"contact_scope":"Backend reported contact IDs; no impulse oracle",
            "whole_owner_timing":timing(row["interval_usec"],"Whole admitted owner interval; observer and rendering excluded"),
            "independent_observation_timing":timing(row["observation_usec"],"Independent detached physical observation after each completed owner interval"),
            "physical_resource_retirement":retirement},observations


def errors(values,units):
    require(values and all(math.isfinite(x) and x>=0 for x in values),"Invalid paired physical errors")
    return {"samples":len(values),"maximum":max(values),"rms":math.sqrt(sum(x*x for x in values)/len(values)),"units":units}


def reduce_common_subset(report, selected=None, retained_cells=21):
    selected=subset() if selected is None else selected
    expected_count=len(selected["cases"])
    require(report.get("ok") is True and report.get("failures")==[] and report["matched_execution_count"]==0 and
            report["original_case_count"]==405 and report["executed_original_ids"]==expected_count,"Common subset claims unsupported complete execution")
    require(report["common_registry_sha256"]==selected["common_registry_sha256"],"Original common registry identity changed")
    rows=[x for x in report["records"] if "representation" in x]
    disposal={x["case_id"]:x for x in report["records"] if "representation" not in x}
    require(len(report["records"])==3*expected_count and len(rows)==2*expected_count and len(disposal)==expected_count,"Incomplete or duplicate common paired execution")
    executions=[];pairs=[]
    for entry in selected["cases"]:
        case=entry["fixture"]["case_id"]
        pair={x["representation"]:x for x in rows if x["case_id"]==case}
        require(set(pair)=={"micro","rigid"} and sum(x["case_id"]==case for x in rows)==2,"Common case lacks distinct actual paired routes")
        reduced_micro,micro=reduce_execution(pair["micro"],entry,disposal[case+"-disposal"],retained_cells)
        reduced_rigid,rigid=reduce_execution(pair["rigid"],entry,retained_cells=retained_cells)
        executions.extend((reduced_micro,reduced_rigid))
        require(len(micro)==len(rigid)==120,"Common paired interval count differs")
        position=[math.dist(a["world_com"],b["world_com"])for a,b in zip(micro,rigid)]
        angle=[abs(math.remainder(a["pose"][2]-b["pose"][2],2*math.pi))for a,b in zip(micro,rigid)]
        velocity=[math.dist(a["velocity"][:2],b["velocity"][:2])for a,b in zip(micro,rigid)]
        angular=[abs(a["velocity"][2]-b["velocity"][2])for a,b in zip(micro,rigid)]
        pairs.append({"case_id":case,"fixture_sha256":entry["fixture_sha256"],"execution_disposition":"PARTIAL_COMPARISON",
            "matched_status":"NOT_RUN","physical_disposition":"INCONCLUSIVE","intervals":120,
            "position_error":errors(position,"cells"),"orientation_error":errors(angle,"radians"),
            "linear_velocity_error":errors(velocity,"cells/second"),"angular_velocity_error":errors(angular,"radians/second"),
            "equal_exported_motion_samples":sum(all(v==0 for v in values) for values in zip(position,angle,velocity,angular)),
            "input_deviations":[f"Additional actual retained {retained_cells}-cell source in each mechanical space", "Actual authored incarnation/birth/due differ from original fixture",
                "Padded native storage differs while occupied World coordinates and COM match", "Final ordinary rigid schedule clocks not exported", "Actual worker participation not established"],
            "interpretation":"Equal observations within these partial inputs do not qualify original matched inputs or general physical equivalence"})
    return {"schema":"cybersand.m5.common-partial-reduction.v1","ok":True,"case_count":405,"partial_original_ids":expected_count,
            "matched_executions":0,"common_registry_sha256":selected["common_registry_sha256"],"executions":executions,"pairs":pairs,
            "complete_inventory_scope":"Per-material census plus exact captured/retained coherent and micro tuple partition",
            "runtime_fixture_serialization":"Godot JSON numeric normalization compared semantically to exact authenticated original fixture objects",
            "mass_policy":"Original unit-square-structural-v1; no calibrated SI claim","physical_disposition":"INCONCLUSIVE",
            "source_runtime_custody":"Requires external exact-source manifests","disposition":"EXPERIMENTAL_DRAFT_HOLD"}
