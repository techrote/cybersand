"""Independent actual native-authoring custody, geometry and refusal oracle."""
from __future__ import annotations

import argparse
from collections import Counter
import copy
import json
from pathlib import Path
import sys

from canonical import digest_value, integer, require
from metrics import timing
from reduce_engine import close, grid_integer, reduce_source_partition, vector
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_reuse import selected_transfer
from reduce_micro_roster import roster_inventory
from reduce_cut_geometry_boundaries import actual_full
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "native_debris"))
from reduce_renaissance_native import check_transfer, motion, owner_identity, snapshot_payload

MARKER = "M5_RENAISSANCE_NATIVE_AUTHORING_RESULT "
CASE = "M5-R13-native-authoring-active-mixed-001"
POINTS = ((200,150),(201,150),(202,150),(200,152),(201,152),(440,222))
PAYLOAD = ("material","state_a","state_b","temperature")
REFUSALS = ("active_native_claim","protected_compact_occupancy","protected_full_occupancy",
            "near_protected_occupancy","hot_payload","unsupported_wood","duplicate_target",
            "pending_interval","wrong_transfer_continuation","pending_world_reset","pending_fresh_edit",
            "stale_terrain_reservation","actual_missing_terrain_node","stale_actual_capture")


def as_array(value):
    return json.loads(value) if isinstance(value,str) else value


def payload(value):
    return tuple(value[key] for key in PAYLOAD)


def rectangle_cells(shapes):
    covered = Counter()
    for shape in shapes:
        require(digest_value(shape["shape_rid"]) > 0 and shape["type"] == 4,
                "Actual native terrain shape is not a real rectangle")
        for observed,wanted in zip(vector(shape["basis"],4,"local rectangle basis"),(1,0,0,1)):
            close(observed,wanted,"Actual rectangle has no unobserved rotation or scaling")
        x,y,w,h = [grid_integer(v,"actual rectangle") for v in vector(shape["rectangle"],4,"actual rectangle")]
        require(w>0 and h>0 and 0<=x<x+w<=512 and 0<=y<y+h<=256,"Terrain rectangle leaves admitted domain")
        covered.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    require(all(count==1 for count in covered.values()),"Actual terrain rectangles overlap")
    return set(covered)


def native_motion(row, identity, known):
    state = row["status"]; normalized = dict(state)
    if state.get("pending",False):
        require(row["owner_pending"] is True and state["native_edit"]["pending"] is True and
                state["native_edit"]["stage"] == "Committed", "Unregistered pending native edit")
        normalized["pending"] = False
    require(owner_identity(state) == identity,"Native edit changed actual World/owner/lane identity")
    current = motion(normalized)
    require(set(current)==set(known) and all(value[2]==known[serial] for serial,value in current.items()) and
            digest_value(state["debris"]["admitted"])==9 and digest_value(state["debris"]["deposited"])==0,
            "Native authoring lost, replaced or retired an earlier motion claim")
    direct=row["live_native"];seen=set()
    require(len(direct)==9,"Missing direct actual native material observations")
    for cell in direct:
        serial=digest_value(cell["serial"])
        require(serial in current and serial not in seen,"Duplicated actual native claim witness")
        seen.add(serial);position,_,material=current[serial]
        require((cell["x"],cell["y"])==position and cell["mask"]==0 and cell["stored_material"]==material and
                cell["actual"].get("ok") is True and cell["actual"].get("owner")=="World" and
                payload(cell["actual"])==(material,0,0,200),"Native claim no longer identifies actual unchanged World payload")
    return current


def terrain_readback(row, expected_cells=None, missing_id=None):
    native={int(tile["id"]):tile for tile in row["full_snapshot"]["terrain_chunks"]}
    require(len(native)==len(row["full_snapshot"]["terrain_chunks"]),"Duplicate native terrain identities")
    actual={};resources=set();covered=set()
    for tile in row["terrain"]:
        identity=integer(tile["id"],"terrain tile",0,255);rid=digest_value(tile["resource_id"])
        require(identity in native and identity not in actual and rid>0 and rid not in resources,
                "Actual terrain tile/resource cohort missing or duplicated")
        resources.add(rid);actual[identity]=tile
        if identity==missing_id:
            require(tile["inside_tree"] is False and digest_value(tile["space_id"])==0,
                    "Missing-node refusal lacks a real selected-space removal")
        else:
            require(tile["inside_tree"] is True and digest_value(tile["space_id"])==digest_value(row["space_id"]),
                    "Actual terrain node is absent or belongs to another space")
        require(tile["mode"]==0 and tile["layer"]==tile["mask"]==1,
                "Terrain body mode or collision relationship changed")
        for observed,wanted in zip(vector(tile["transform"],6,"terrain transform"),(1,0,0,1,0,0)):
            close(observed,wanted,"Actual native terrain transform")
        cells=rectangle_cells(tile["shapes"])
        require(not covered.intersection(cells),"Actual terrain tiles overlap")
        covered.update(cells)
        if expected_cells is not None:
            wanted=native[identity]
            require(digest_value(tile["revision"])==digest_value(wanted["revision"]) and
                    digest_value(tile["digest"])==digest_value(wanted["digest"]),
                    "Actual installed terrain revision differs from completed native terrain")
            raw=as_array(wanted["rectangles"]);expected=Counter()
            require(len(raw)%4==0,"Native rectangle value schema changed")
            for offset in range(0,len(raw),4):
                x,y,w,h=(grid_integer(v,"native rectangle") for v in raw[offset:offset+4])
                expected.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
            require(set(expected)==cells and all(n==1 for n in expected.values()),
                    "Actual installed rectangles differ from native expected geometry")
    require(set(actual)==set(native),"Complete terrain node envelope omitted a native tile")
    if expected_cells is not None:
        require(covered==expected_cells,"Actual native terrain does not equal independently observed hard material")
    return actual


def observe(row, compact, full_resources, full_payload, identity, known, expected_counts, site_materials,
            terrain_current=True, missing_id=None):
    inv=roster_inventory(row["inventory"]);state=row["status"];frame=row["full_snapshot"]
    tick=integer(row["tick"],"completed native tick",1,(1<<53)-1)
    require(row["full_count"]==16 and frame.get("ok") is True and frame["tick"]==tick==row["inventory"]["tick"] and
            inv["complete"]==expected_counts and inv["full"]==full_payload and not inv["held"],
            "Native edit changed full custody, complete material count or completed frontier")
    require(as_array(frame["world_material_counts"])==inv["native"],"Native snapshot and complete census disagree")
    bodies={digest_value(body["id"]):body for body in frame["shards"] if body.get("owns_inventory")}
    require(len(bodies)==16 and len(row["full_physical"])==16,"Full material/physical roster incomplete")
    copied={}
    for body_id,body in bodies.items():
        require(body.get("has_body") is True and body.get("geometry_pending") is False,
                "Native edit invalidated existing full-body geometry")
        for index,value in snapshot_payload(body).items():copied[(body_id,index)]=value
    require(copied==full_payload,"Independent complete full payload changed")
    actual_ids=set()
    for actual in row["full_physical"]:
        body_id=digest_value(actual["id"]);require(body_id in bodies and body_id not in actual_ids,"Unknown/duplicate full RID")
        actual_ids.add(body_id);body=bodies[body_id];original=full_resources[body_id]
        expected={**original,"pose":[body[k] for k in ("position_x","position_y","rotation","vx","vy","angular_velocity")]}
        actual_full(actual,body,expected)
        for shape in actual["shapes"]:
            require(shape["type"]==4,"Full source lost rectangle geometry")
            for observed,wanted in zip(vector(shape["basis"],4,"full shape basis"),(1,0,0,1)):
                close(observed,wanted,"Full shape was rotated or scaled")
    actual_compact={digest_value(r["resource_id"]):r for r in row["actual_compact"]}
    require(set(inv["compact"])==set(compact) and len(actual_compact)==len(row["actual_compact"])==2,
            "Native authoring lost or duplicated authoritative compact resources")
    for tx,entry in compact.items():
        slot,atoms=inv["compact"][tx];observed=slot["observation"];source=entry["source"]
        require(atoms==source["capture"]["atoms"] and slot["slot"]==entry["slot"] and
                slot.get("retirement_pending") is False and digest_value(slot["completed_native_tick"])==tick and
                digest_value(observed["completed_tick"])==tick-1 and digest_value(observed["physics_step"])==row["physics_step"],
                "Native authoring changed exact compact material or its physical/native cohort")
        for key in ("resource_id","space_id","owner_generation","destination_generation","transaction",
                    "reservation_generation","component_digest","geometry_revision"):
            require(observed[key]==entry["observation"][key],"Native authoring replaced compact identity: "+key)
        rid=digest_value(observed["resource_id"]);require(rid in actual_compact,"Compact actual RID absent")
        raw_physical(actual_compact[rid],source["capture"],rid,source["space"],vector(observed["pose"],6,"compact pose"))
    claims=native_motion(row,identity,known)
    require(len(row["sites"])==6,"Missing independently observed native edit targets")
    for at,material,cell in zip(POINTS,site_materials,row["sites"]):
        require(tuple(cell["position"])==at and cell["stored_material"]==material and cell["mask"]==0 and
                cell["actual"].get("ok") is True and cell["actual"].get("owner")=="World" and
                payload(cell["actual"])==(material,0,0,200),"Actual authored World target payload differs")
    hard={(x,y) for x in range(512) for y in range(220,224)}
    if site_materials[5]==0:hard.remove(POINTS[5])
    hard.update(POINTS[i] for i in range(5) if site_materials[i])
    contact=row["status"].get("native_contact")
    if contact is None:
        require("motion_preparation_pending" not in row["status"] and
                "motion_owner_commit_pending" not in row["status"],
                "Mixed historical/current native contact contract")
        # Preserve the historical static-hard readback as historical evidence.
        hard.update(value[0] for value in claims.values())
    else:
        require(contact.get("contract")=="cybersand.m5.native-coherent-contact.v1",
                "Unknown native/coherent material ownership contract")
        require(not hard.intersection(value[0] for value in claims.values()),
                "Live native motion occupies independently authored static terrain")
        # Each claim has already been independently matched to its live serial,
        # exact World payload and mutation witness above. Installing it again
        # as static Rapier terrain would give moving matter infinite mass.
    terrain=terrain_readback(row,hard if terrain_current else None,missing_id)
    return inv,claims,terrain


def paused_equal(before, after, terrain=True):
    for key in ("tick","physics_step","space_id","inventory","full_physical","actual_compact",
                "live_native","sites","owner_pending"):
        require(before[key]==after[key],"Refused/native-only operation changed completed custody or mechanics: "+key)
    for key in ("motion","motion_frontier","motion_lane_generation","world_identity","world_incarnation",
                "owner_generation","native_instance_id","microfragments"):
        require(before["status"][key]==after["status"][key],"Native-only operation changed active owner cohort: "+key)
    if terrain:
        require(before["terrain"]==after["terrain"],"Refusal changed actual native terrain resources")


def edit_oracle(entry, compact, expected_before, expected_after):
    before,after=entry["before"],entry["after"]
    committed,completed=entry["committed"],entry["completed"]
    require(committed.get("accepted") is True and completed.get("accepted") is True and
            committed.get("motion_witnesses_reconciled") is True,"Native authoring did not commit/reconcile/acknowledge")
    pending=committed["native_edit"];finished=completed["native_edit"]
    require(pending["stage"]=="Committed" and pending["pending"] is True and
            finished["stage"]=="TerrainInstalled" and finished["pending"] is False and
            entry["pending"]["owner_pending"] is True and after["owner_pending"] is False,
            "Material write and actual terrain acknowledgement are not separate boundaries")
    require(entry["pending"]["status"]["native_edit"]==pending and after["status"]["native_edit"]==finished,
            "Owner receipt differs from independently repeated native-edit observation")
    reservation=pending["reservation"];frontier=reservation["frontier"]
    require(reservation==finished["reservation"] and digest_value(reservation["transaction"])>0 and
            frontier==pending["capture"]["frontier"]==finished["capture"]["frontier"] and
            pending["capture"]["owns_material"] is False,"Prepared native edit acquired material or changed identity")
    for key in ("session","watch_generation","watch_incarnation","revision"):
        require(digest_value(frontier[key])>0,"Missing generation/revision frontier: "+key)
    for key in ("world_identity","world_incarnation"):
        require(digest_value(frontier[key])==digest_value(before["status"][key]),"Native edit used another World")
    require(digest_value(frontier["completed_tick"])==before["tick"]==after["tick"] and
            before["physics_step"]==after["physics_step"] and
            digest_value(pending["completed_revision"])>digest_value(frontier["revision"]) and
            pending["completed_revision"]==finished["completed_revision"],"Native authoring advanced time or lost actual write revision")
    expected={point:(old,new) for point,old,new in zip(POINTS,expected_before,expected_after) if old!=new}
    require(reservation["target_count"]==pending["changed_cells"]==finished["changed_cells"]==len(expected),
            "Native target and actual changed-cell counts differ")
    created=sum(new!=0 for old,new in expected.values());destroyed=sum(old!=0 for old,new in expected.values())
    require(pending["created_cells"]==finished["created_cells"]==created and
            pending["destroyed_cells"]==finished["destroyed_cells"]==destroyed,"Authored source/sink counters differ from exact payloads")
    targets=pending["targets"]
    require(targets==finished["targets"] and len(targets)==len(expected) and
            [tuple(t["position"]) for t in targets]==sorted(expected,key=lambda p:(p[1],p[0])),
            "Canonical target order is incomplete, duplicated or unstable")
    captured={tuple(t["position"]):t for t in pending["capture"]["targets"]}
    require(len(captured)==len(targets) and all(captured.get(tuple(t["position"]))==t for t in targets),
            "Committed target differs from exact precommit capture")
    for key,wanted in (("native_before",0),("native_after",1)):
        rows=pending[key];require(rows==finished[key] and len(rows)==len(expected),"Missing stable actual target readback")
        seen=set()
        for row in rows:
            at=tuple(row["position"]);require(at in expected and at not in seen,"Unknown/duplicate actual target")
            seen.add(at);old,new=expected[at];target=captured[at]
            require(payload(target["expected"])==(old,0,0,200) and payload(target["replacement"])==(new,0,0,200) and
                    {k:row[k] for k in target}==target and payload(row["actual"])==((old,new)[wanted],0,0,200),
                    "Actual native source/sink payload is not the captured exact target")
            witness=digest_value(row["actual_witness"]);original=digest_value(target["witness"])
            require(witness>0 and original>0 and (witness==original if wanted==0 else witness!=original),
                    "Actual write witness does not distinguish captured and committed target state")
    for key in ("physical_before","physical_after","compact_before","compact_after"):
        require(finished[key]==pending[key] if key.endswith("before") else bool(finished[key]),
                "Missing actual completed resource cohort around native authoring")
    for suffix,sample in (("before",before),("after",after)):
        full={digest_value(b["id"]):b for b in sample["full_snapshot"]["shards"] if b.get("owns_inventory")}
        actual={digest_value(b["id"]):b for b in sample["full_physical"]};seen=set()
        require(len(finished["physical_"+suffix])==16,"Incomplete actual full cohort at edit boundary")
        for body in finished["physical_"+suffix]:
            identifier=digest_value(body["id"])
            require(identifier in full and identifier not in seen and body.get("verified") is True and
                    body.get("frozen") is False and digest_value(body["geometry_revision"])==
                    digest_value(full[identifier]["geometry_revision"]),"Native edit full readback is stale or duplicated")
            seen.add(identifier);actual_full(body,full[identifier],actual[identifier])
        compact_rows=finished["compact_"+suffix];seen=set()
        live={slot["slot"]:slot for slot in sample["inventory"]["micro_slots"] if slot["active"]}
        require(len(compact_rows)==2,"Incomplete actual compact cohort at native edit boundary")
        for body in compact_rows:
            slot=body["slot"];require(slot in live and slot not in seen,"Unknown/duplicate compact readback slot")
            seen.add(slot);observation=live[slot]["observation"];tx=digest_value(observation["transaction"])
            item=compact[tx];source=item["source"];capture=source["capture"]
            require(body.get("verified") is True and body.get("installed") is True and
                    digest_value(body["resource_id"])==digest_value(observation["resource_id"]) and
                    digest_value(body["space_id"])==source["space"] and body["sleeping"]==observation["sleeping"],
                    "Native edit observed another, uninstalled or noncompleted compact resource")
            for got,wanted in zip(vector(body["pose"],6,"compact adapter pose"),vector(observation["pose"],6,"compact completed pose")):
                close(got,wanted,"native edit preserves completed compact motion")
            direct=next(p for p in sample["actual_compact"] if digest_value(p["resource_id"])==digest_value(body["resource_id"]))
            for key in ("mass","inertia","effective_inverse_mass","effective_inverse_inertia"):
                close(body[key],direct[key],"independent compact adapter mass readback")
            for got,wanted in zip(body["com"],direct["com"]):close(got,wanted,"independent compact COM readback")
            geometry={digest_value(s["resource_id"]):s["rectangle"] for s in body["shapes"]}
            require(len(geometry)==len(body["shapes"])==len(direct["shapes"]),"Compact adapter geometry duplicated or omitted")
            for shape in direct["shapes"]:
                hx,hy=shape["half_extents"];_,_,_,_,x,y=shape["transform"]
                require(geometry.get(digest_value(shape["resource_id"]))==[x-hx,y-hy,2*hx,2*hy],
                        "Actual compact shape differs across independent readbacks")
    resources=pending["capture"]["resources"];seen=set()
    native_bodies={digest_value(b["id"]):b for b in before["full_snapshot"]["shards"] if b.get("owns_inventory")}
    physical_bodies={digest_value(b["id"]):b for b in before["full_physical"]}
    require(len(resources)==16,"Prepared edit omitted a full-body resource identity")
    for resource in resources:
        identifier=digest_value(resource["id"]);require(identifier in native_bodies and identifier not in seen,"Duplicate captured full identity")
        seen.add(identifier);body=native_bodies[identifier];actual=physical_bodies[identifier]
        for key in ("generation","body_generation","material_revision","geometry_revision","topology_revision"):
            require(digest_value(resource[key])==digest_value(body[key]),"Stale captured full generation/revision: "+key)
        for key in ("resource_id","instance_id"):
            require(digest_value(resource[key])==digest_value(actual[key]),"Prepared native edit names another full resource")
    physical={int(tile["id"]):tile for tile in after["terrain"]}
    required={y//64*8+x//64 for x,y in expected};installed=finished["installed_terrain"];seen=set()
    require(len(installed)==len(required),"Actual required terrain acknowledgement population differs")
    for receipt in installed:
        tile=receipt["id"];require(tile in required and tile not in seen,"Unknown/duplicate installed terrain receipt")
        seen.add(tile);actual=physical[tile]
        require(receipt.get("verified") is True and receipt["body_mode"]==0 and
                receipt["collision_layer"]==receipt["collision_mask"]==1,"Terrain acknowledgement lacks actual static collision properties")
        for key in ("revision","digest","resource_id","instance_id","space_id"):
            require(digest_value(receipt[key])==digest_value(actual[key]),"Acknowledged terrain differs from actual installed resource: "+key)
        require(receipt["transform"]==actual["transform"] and rectangle_cells(receipt["shapes"])==rectangle_cells(actual["shapes"]),
                "Acknowledged terrain geometry differs from independently observed actual shapes")
        require({digest_value(s["shape_rid"]) for s in receipt["shapes"]}==
                {digest_value(s["shape_rid"]) for s in actual["shapes"]},"Terrain acknowledgement names different shape resources")
    return reservation


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures")==[] and len(report["records"])==1,
            "Actual native-authoring specimen failed or is incomplete")
    case=report["records"][0];require(case["case_id"]==CASE and "failure" not in case,"Wrong or failed native-authoring case")
    original=roster_inventory(case["before_transfers"]);expected_full=dict(original["full"])
    counts=[0]*256;counts[1]=2048;counts[43]=301
    require(original["complete"]==counts and original["native"][1]==2048 and
            sum(original["native"])==2048 and len(original["full"])==301 and
            len({key[0] for key in original["full"]})==16 and not original["compact"] and not original["held"],
            "Initial sixteen-body source, three actual bridge cuts and native floor inventory differ")
    require(len(case["transfers"])==3 and [t["destination"] for t in case["transfers"]]==["compact","compact","native"],
            "Required two compact and one native source transfers missing")
    compact={};transactions=set();sources=set();generations=set();native=None;source_resources={}
    for entry in case["transfers"]:
        receipt=entry["receipt"];tx=digest_value(receipt["transaction"])
        require(tx>0 and tx not in transactions,"Duplicate initial material transaction");transactions.add(tx)
        if entry["destination"]=="compact":
            selected=selected_transfer(receipt);observation=selected["microfragment"]["observation"]
            rid=digest_value(observation["resource_id"])
            actual={digest_value(p["resource_id"]):p for p in entry["actual_compact"]}
            require(len(actual)==len(entry["actual_compact"])==len(compact)+1 and rid in actual,"Missing actual installed compact cohort")
            source,_=reduce_micro_transfer(selected,actual[rid])
            generation=digest_value(observation["destination_generation"])
            require(generation not in generations,"Compact destination generation reused");generations.add(generation)
            compact[tx]={"source":source,"slot":selected["micro_slot"],"observation":observation}
        else:
            check_transfer(receipt,{},43);native=receipt;source=reduce_source_partition(receipt)
        require(source["count"]==9 and source["tick"]==1 and source["capture"]["source_id"] not in sources,
                "Initial transfers do not name distinct nine-atom parents at one actual frontier")
        sources.add(source["capture"]["source_id"])
        source_resources[digest_value(source["capture"]["source_id"])]=(source["resource"],source["space"])
        for atom in source["capture"]["atoms"]:
            key=(digest_value(source["capture"]["source_id"]),atom["source_index"])
            require(expected_full.pop(key,None)==tuple(atom[k] for k in
                    ("material","state_a","state_b","temperature","role","incarnation")),
                    "Canonical transfer debit differs from complete retained source inventory")
    require({v["slot"] for v in compact.values()}=={0,1} and len(expected_full)==274,"Wrong authoritative compact/full partition")
    identity=owner_identity(native);known={serial:value[2] for serial,value in motion(native).items()}
    initial=case["initial"];full_resources={digest_value(b["id"]):b for b in initial["full_physical"]}
    require(initial["tick"]==3 and initial["physics_step"]==8 and len(full_resources)==16,
            "Initial earlier native/compact motion was not executed on shared time")
    for parent,(resource,space) in source_resources.items():
        require(parent in full_resources and digest_value(full_resources[parent]["resource_id"])==resource and
                digest_value(full_resources[parent]["space_id"])==space,"Original transferred parent actual resource was silently replaced")
    full_grid={}
    for body in initial["full_snapshot"]["shards"]:
        if not body.get("owns_inventory"):continue
        require(body["rotation"]==0,"Protected-gap source fixture must be grid aligned")
        origin=(grid_integer(body["position_x"],"full x"),grid_integer(body["position_y"],"full y"))
        for index in snapshot_payload(body):
            point=(origin[0]+index%body["width"],origin[1]+index//body["width"])
            require(point not in full_grid,"Protected full source footprints overlap")
            full_grid[point]=digest_value(body["id"])
    slots={digest_value(v["observation"]["resource_id"]) for v in compact.values()}
    require(len(slots)==2 and not slots.intersection(digest_value(b["resource_id"]) for b in full_resources.values()),
            "Compact resources masquerade as full coherent bodies")
    first_sites=(0,0,0,0,0,1);painted_sites=(43,43,43,1,1,0);final_sites=(0,0,0,0,0,0)
    painted_counts=list(counts);painted_counts[43]+=3;painted_counts[1]+=1
    final_counts=list(counts);final_counts[1]-=1
    def seen(sample,expected,sites,current=True,missing=None):
        return observe(sample,compact,full_resources,expected_full,identity,known,expected,sites,current,missing)
    seen(initial,counts,first_sites)
    require(initial["owner_pending"] is False and not initial["status"]["pending"],"Initial material owner is pending")
    require(len(case["edits"])==2 and [e["kind"] for e in case["edits"]]==
            ["paint_and_support_erase","erase_painted_cells"],"Missing continuing native edit lifecycle")
    first,second=case["edits"]
    seen(first["before"],counts,first_sites);paused_equal(initial,first["before"])
    seen(first["pending"],painted_counts,painted_sites,False)
    require(first["terrain_install"].get("accepted") is True,"Actual initial edited terrain installation failed")
    seen(first["installed_before_ack"],painted_counts,painted_sites)
    removed=first["controlled_removed_terrain"]
    require(removed["id"]==19 and digest_value(removed["resource_id"])>0,"Controlled resource removal names wrong actual painted tile")
    seen(first["restored_before_ack"],painted_counts,painted_sites)
    paused_equal(first["installed_before_ack"],first["restored_before_ack"])
    seen(first["after"],painted_counts,painted_sites)
    first_reservation=edit_oracle(first,compact,first_sites,painted_sites)
    require(len(first["completed"]["native_edit"]["installed_terrain"])==2,"Both independently changed terrain tiles must be acknowledged")
    require(len(case["refusals"])==len(REFUSALS) and tuple(r["name"] for r in case["refusals"])==REFUSALS,
            "Required immediate consequential refusal boundaries missing or reordered")
    for index,probe in enumerate(case["refusals"]):
        response=probe["receipt"]
        require(response.get("accepted",response.get("ok",False)) is False,"Consequential refusal reported success")
        before,after=probe["before"],probe["after"]
        expected,sites=(counts,first_sites) if index<7 else (painted_counts,painted_sites)
        installed=probe["name"] not in ("pending_interval","wrong_transfer_continuation","pending_world_reset","pending_fresh_edit")
        missing=19 if probe["name"]=="actual_missing_terrain_node" else None
        seen(before,expected,sites,installed,missing);seen(after,expected,sites,installed,missing)
        paused_equal(before,after)
        if "request" in probe:
            requested=probe["request"];left=probe["targets_before"];right=probe["targets_after"]
            require(len(left)==len(right)==len(requested),"Refusal omitted direct actual requested target observations")
            for previous,current in zip(left,right):
                require(previous["position"]==current["position"] and previous["stored_material"]==current["stored_material"],
                        "Refused target changed actual stored native payload")
                x,y=current["position"];neighbours=current["mask_neighbours"]
                require(len(neighbours)==25 and [n["position"] for n in neighbours]==
                        [[x+dx,y+dy] for dy in range(-2,3) for dx in range(-2,3)],
                        "Actual two-cell protected-neighbourhood observation incomplete")
                require(all(n["mask"]==0 or 4081<=n["mask"]<=4096 or n["mask"] in (4080,4079) for n in neighbours),
                        "Refusal observes an unknown protected occupancy owner")
                require(all((tuple(n["position"]) in full_grid)==(4081<=n["mask"]<=4096) for n in neighbours),
                        "Actual full protected neighbourhood differs from independently installed occupied geometry")
            if index<7:
                reasons=("native_edit_active_motion_claim","native_edit_protected_gap","native_edit_protected_gap",
                         "native_edit_protected_gap","native_edit_ambient_dry_payload_required",
                         "native_edit_ambient_dry_payload_required","native_edit_duplicate_target")
                require(response.get("reason")==reasons[index],"Named refusal was caused by an unrelated boundary")
            if probe["name"]=="active_native_claim":
                require(tuple(right[0]["position"]) in {tuple(c["position"]) for c in before["status"]["motion"]} and
                        right[0]["stored_material"]==43 and right[0]["mask"]==0,
                        "Active-claim refusal did not target actual earlier native matter")
            elif probe["name"]=="protected_compact_occupancy":
                require(right[0]["position"]==[25,41] and right[0]["stored_material"]==0 and right[0]["mask"]==4080,
                        "Compact refusal did not target actual slot-zero protected occupancy")
            elif probe["name"]=="protected_full_occupancy":
                require(right[0]["position"]==[105,41] and right[0]["stored_material"]==0 and 4081<=right[0]["mask"]<=4096 and
                        (105,41) in full_grid and full_grid[(105,41)] in full_resources,
                        "Full-body refusal did not target an existing actual full resource")
            elif probe["name"]=="near_protected_occupancy":
                require(right[0]["position"]==[103,41] and right[0]["stored_material"]==0 and right[0]["mask"]==0 and
                        (103,41) not in full_grid and any(4081<=n["mask"]<=4096 for n in right[0]["mask_neighbours"]),
                        "Protected-gap refusal lacks actual empty target and nearby full protected cells")
        require(before["tick"]==after["tick"]==3 and before["physics_step"]==after["physics_step"]==8,
                "Refusal advanced shared physical/native time")
        if index>=7 and probe["name"]!="stale_actual_capture":
            require(before["owner_pending"] is True and before["status"]["native_edit"]["reservation"]==first_reservation and
                    after["status"]["native_edit"]["stage"]=="Committed","Refusal released known committed terrain custody")
        if missing is not None:
            actual=next(t for t in before["terrain"] if t["id"]==missing)
            require(digest_value(actual["resource_id"])==digest_value(removed["resource_id"]) and
                    response.get("reason")=="required_terrain_actual_node","Missing terrain probe did not exercise the actual removed node")
        if probe["name"]=="stale_terrain_reservation":
            require(response.get("reason")=="native_edit_stale_reservation","Stale terrain probe refused for an unrelated reason")
        if probe["name"]=="stale_actual_capture":
            require(response.get("reason")=="native_edit_stale_frontier","Actual changed-World capture was not fenced by its frontier")
        if probe["name"]=="wrong_transfer_continuation":
            require(response.get("reason")=="m5_distinct_pending_operation","Wrong operation did not retain the separate native edit barrier")
    noop=case["noop"];require(noop["receipt"].get("accepted") is True and noop["receipt"].get("noop") is True and
                            noop["receipt"]["capture"]["targets"]==[],"Exact native no-op acquired a transaction")
    seen(noop["before"],counts,first_sites);seen(noop["after"],counts,first_sites);paused_equal(noop["before"],noop["after"])
    stale=case["stale_capture_prepared"]
    require(stale.get("accepted") is True and stale["capture"]["owns_material"] is False and
            len(stale["capture"]["targets"])==1 and stale["capture"]["targets"][0]["position"]==[250,150] and
            payload(stale["capture"]["targets"][0]["expected"])==(0,0,0,200) and
            payload(stale["capture"]["targets"][0]["replacement"])==(43,0,0,200) and
            stale["capture"]["frontier"]==first_reservation["frontier"],"Stale-capture control did not preserve a real earlier exact World capture")
    for entry in (first,second):
        for key in ("full_physical","actual_compact","live_native"):
            require(entry["before"][key]==entry["pending"][key]==entry["after"][key],
                    "Authored native changes moved or replaced an unrelated live physical/native resource")
        require(entry["before"]["status"]["motion"]==entry["pending"]["status"]["motion"]==entry["after"]["status"]["motion"],
                "Authored native source/sink changed earlier sparse claim motion")
    rows=case["intervals"];require(len(rows)==8,"Missing continuing shared intervals after actual native authoring")
    for index,row in enumerate(rows,1):
        seen(row,painted_counts,painted_sites)
        require(row["tick"]==3+index and row["physics_step"]==8+4*index and row["owner_pending"] is False and
                row["status"]["native_edit"]["stage"]=="TerrainInstalled","Shared time did not resume after exact terrain acknowledgement")
    seen(second["before"],painted_counts,painted_sites);paused_equal(rows[-1],second["before"])
    seen(second["pending"],final_counts,final_sites,False);seen(second["after"],final_counts,final_sites)
    second_reservation=edit_oracle(second,compact,painted_sites,final_sites)
    require(digest_value(second_reservation["transaction"])>digest_value(first_reservation["transaction"]) and
            digest_value(second_reservation["frontier"]["completed_tick"])==11,"Later native edit reused a stale transaction/frontier")
    installed=second["completed"]["native_edit"]["installed_terrain"]
    require(len(installed)==1 and installed[0]["id"]==19 and installed[0]["shapes"]==[] and
            digest_value(installed[0]["resource_id"])>0,"Erased terrain lacks an actual acknowledged zero-shape static resource")
    seen(case["final"],final_counts,final_sites);paused_equal(second["after"],case["final"])
    disposal=case["whole_owner_retirement"]["m5_micro_resource_retirement"]
    require(disposal.get("all_bodies_freed") is True and case["helper_resources_retired"] is True and
            len(disposal["resources"])==2,"Actual normal owner disposal left compact resources live")
    retired=set()
    for resource in disposal["resources"]:
        rid=digest_value(resource["resource_id"])
        require(rid in slots and rid not in retired and resource["body_freed"] is True and
                resource["natural_material_retirement"] is False and resource["scope"]=="explicit_whole_owner_disposal" and
                digest_value(resource["completed_tick"])==11,"Whole-owner disposal lost identity or invented natural material retirement")
        retired.add(rid)
    return {"schema":"cybersand.m5.renaissance.native-authoring-reduction.v1","ok":True,"case_id":CASE,
            "full_bodies":16,"authoritative_compacts":2,"earlier_native_claims":9,"actual_native_edits":2,
            "actual_changed_cells":11,"authored_sources":{"43":3,"1":2},"authored_sinks":{"43":3,"1":3},
            "complete_material_before":{"43":301,"1":2048},"complete_material_after":{"43":301,"1":2047},
            "independent_canonical_initial_transfers":3,"immediate_refusal_boundaries":list(REFUSALS),
            "actual_missing_terrain_refusal":"PASS","actual_empty_terrain_resource":"PASS",
            "complete_custody_and_unchanged_active_resources":"PASS","native_intervals_after_edit":8,
            "mechanical_segments_per_interval":4,"whole_owner_resource_disposal":"PASS",
            "interval_timing":timing([r["owner_usec"] for r in rows],"complete owner interval; independent observations excluded"),
            "native_support_wake":"NOT_EVALUATED","exceptional_crash_recovery":"UNSUPPORTED",
            "source_runtime_custody":"EXTERNAL_MANIFEST_REQUIRED"}


def adverse(report):
    def case(value):return value["records"][0]
    def edit(value,index=0):return case(value)["edits"][index]
    def missing(value):return next(p for p in case(value)["refusals"] if p["name"]=="actual_missing_terrain_node")
    def moving_static_duplicate(value):
        row=case(value)["intervals"][0];claim=row["live_native"][0]
        x,y=claim["x"],claim["y"];tile_id=y//64*8+x//64
        actual=next(t for t in row["terrain"] if t["id"]==tile_id)
        native=next(t for t in row["full_snapshot"]["terrain_chunks"] if t["id"]==tile_id)
        actual["shapes"].append({"type":4,"basis":[1,0,0,1],"rectangle":[x,y,1,1],"shape_rid":"999999"})
        native["rectangles"].extend([x,y,1,1])
    controls={
        "lost_full_payload":lambda d:case(d)["final"]["inventory"]["coherent_atoms"].pop(),
        "changed_compact_material":lambda d:case(d)["intervals"][0]["inventory"]["micro_slots"][0]["inventory"][0].update(material=7),
        "changed_compact_generation":lambda d:case(d)["intervals"][0]["inventory"]["micro_slots"][0]["observation"].update(destination_generation="999999"),
        "missing_actual_compact":lambda d:edit(d)["pending"]["actual_compact"].pop(),
        "changed_full_shape_basis":lambda d:case(d)["intervals"][0]["full_physical"][0]["shapes"][0].update(basis=[0,1,-1,0]),
        "changed_full_resource":lambda d:case(d)["intervals"][0]["full_physical"][0].update(resource_id="999999"),
        "changed_native_owner":lambda d:case(d)["intervals"][0]["status"].update(owner_generation="999999"),
        "replaced_native_serial":lambda d:case(d)["intervals"][0]["status"]["motion"][0].update(serial="999999"),
        "changed_actual_native_payload":lambda d:case(d)["intervals"][0]["live_native"][0]["actual"].update(temperature=201),
        "lost_actual_native_claim":lambda d:case(d)["intervals"][0]["live_native"].pop(),
        "pending_interval_advanced":lambda d:case(d)["refusals"][7]["after"].update(physics_step=12),
        "refused_edit_accepted":lambda d:case(d)["refusals"][0]["receipt"].update(accepted=True),
        "unrelated_claim_refusal":lambda d:case(d)["refusals"][0]["receipt"].update(reason="native_edit_active_compact_required"),
        "wrong_protected_compact":lambda d:case(d)["refusals"][1]["targets_after"][0].update(mask=4079),
        "missing_protected_neighbourhood":lambda d:case(d)["refusals"][3]["targets_after"][0]["mask_neighbours"].pop(),
        "pending_custody_released":lambda d:edit(d)["pending"].update(owner_pending=False),
        "changed_target_payload":lambda d:edit(d)["committed"]["native_edit"]["targets"][0]["replacement"].update(material=7),
        "changed_actual_written_payload":lambda d:edit(d)["committed"]["native_edit"]["native_after"][0]["actual"].update(temperature=201),
        "missing_actual_write_witness":lambda d:edit(d)["committed"]["native_edit"]["native_after"][0].pop("actual_witness"),
        "wrong_authored_source_count":lambda d:edit(d)["committed"]["native_edit"].update(created_cells=6),
        "wrong_reservation_generation":lambda d:edit(d)["completed"]["native_edit"]["reservation"]["frontier"].update(watch_generation="999999"),
        "prepared_capture_owns_matter":lambda d:edit(d)["committed"]["native_edit"]["capture"].update(owns_material=True),
        "missing_full_completed_readback":lambda d:edit(d)["completed"]["native_edit"]["physical_after"].pop(),
        "missing_required_terrain_ack":lambda d:edit(d)["completed"]["native_edit"]["installed_terrain"].pop(),
        "changed_actual_terrain_basis":lambda d:next(t for t in edit(d)["after"]["terrain"] if t["id"]==19)["shapes"][0].update(basis=[2,0,0,1]),
        "missing_node_never_removed":lambda d:next(t for t in missing(d)["before"]["terrain"] if t["id"]==19).update(inside_tree=True),
        "wrong_removed_terrain_identity":lambda d:edit(d)["controlled_removed_terrain"].update(resource_id="999999"),
        "empty_tile_has_no_actual_resource":lambda d:edit(d,1)["completed"]["native_edit"]["installed_terrain"][0].update(resource_id="0"),
        "noop_acquires_target":lambda d:case(d)["noop"]["receipt"]["capture"]["targets"].append({}),
        "stale_capture_was_new":lambda d:case(d)["stale_capture_prepared"]["capture"]["frontier"].update(revision="999999"),
        "missing_shared_interval":lambda d:case(d)["intervals"].pop(),
        "lost_final_native_material":lambda d:case(d)["final"]["inventory"]["complete_material_counts"].__setitem__(1,2046),
        "incomplete_resource_shutdown":lambda d:case(d)["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
        "invented_natural_retirement":lambda d:case(d)["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"][0].update(natural_material_retirement=True),
    }
    if "native_contact" in case(report)["intervals"][0]["status"]:
        controls.update({
            "moving_claim_duplicated_as_static_terrain":moving_static_duplicate,
            "unknown_native_ownership_contract":lambda d:case(d)["intervals"][0]["status"]["native_contact"].update(contract="unqualified"),
        })
    refused=[]
    for name,mutate in controls.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:reduce_report(changed)
        except (AssertionError,ValueError,KeyError,TypeError,IndexError):refused.append(name)
        else:raise AssertionError("Adverse native authoring evidence accepted: "+name)
    return refused


def main():
    parser=argparse.ArgumentParser();parser.add_argument("log",type=Path)
    parser.add_argument("--output",type=Path);parser.add_argument("--adverse",action="store_true");args=parser.parse_args()
    reports=[json.loads(line.split(MARKER,1)[1]) for line in args.log.read_text(encoding="utf-8").splitlines() if MARKER in line]
    require(len(reports)==1,"Exactly one actual native authoring report required")
    result=reduce_report(reports[0])
    if args.adverse:result["adverse_evidence_refused"]=adverse(reports[0])
    rendered=json.dumps(result,indent=2)+"\n"
    if args.output:args.output.write_text(rendered,encoding="utf-8")
    else:print(rendered,end="")


if __name__=="__main__":main()
