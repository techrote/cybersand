#!/usr/bin/env python3
"""Independent material, resource, lifecycle and authoring oracle for actual scene controls."""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import hashlib
import json
from pathlib import Path
import sys
from canonical import digest_value, integer, require
from reduce_engine import atoms, close, grid_integer, reduce_source_partition, reduce_transfer, vector
from reduce_lifecycle import counts
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_roster import roster_inventory
from reduce_micro_reuse import selected_transfer
from reduce_micro_retirement import reduce_retirement
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "native_debris"))
from reduce_renaissance_native import motion, owner_identity, preserve, snapshot_payload

MARKER = "M5_RENAISSANCE_TOOLS_RESULT "
PAYLOAD = ("material", "state_a", "state_b", "temperature", "role", "incarnation")
LABELS = ["first-compact-cut", "first-compact", "first-native-cut", "first-native",
          "continuing-compact-cut", "second-compact", "simultaneous-native-cut", "second-native",
          "reuse-cut", "reused-compact"]


def as_array(value):
    return json.loads(value) if isinstance(value, str) else value


def world_key(row):
    frame = row["full_snapshot"]
    return tuple(digest_value(v) for v in (row["space_id"], frame["session"],
                 frame["world_incarnation"], row["m5"]["world_identity"], row["m5"]["native_instance_id"]))


def claim_cohort(status):
    if "debris" not in status:
        require(not status.get("motion", []), "Claims lack a native lane")
        return {}
    return motion(status)


def observed_snapshot(row, admitted, full_count):
    inv = roster_inventory(row["inventory"])
    require(not inv["held"] and integer(row["full_count"], "full population", 0, 16) == full_count,
            "Unexpected hidden custody or ordinary body capacity")
    frame = row["full_snapshot"]; tick = integer(row["tick"], "native tick", 1, (1<<53)-1)
    require(frame.get("ok") is True and frame["tick"] == row["inventory"]["tick"] == tick and
            counts(as_array(frame["world_material_counts"])) == inv["native"], "Native completed inventory/frontier mismatch")
    full = {}; bodies = {}
    for body in frame["shards"]:
        if not body.get("owns_inventory"):
            continue
        identity = digest_value(body["id"])
        require(identity > 0 and identity not in bodies and body.get("has_body") is True and
                body.get("geometry_pending") is False and digest_value(body["generation"]) > 0 and
                digest_value(body["geometry_revision"]) == digest_value(body["applied_physics_revision"]),
                "Full source has missing identity or unacknowledged geometry")
        bodies[identity] = body
        for index, payload in snapshot_payload(body).items():
            require((identity, index) not in full, "Repeated full material identity")
            full[(identity, index)] = payload
    require(len(bodies) == full_count and full == inv["full"], "Complete full payload observations disagree")
    space = digest_value(row["space_id"])
    physical = {}
    for item in row["full_physical"]:
        identity, rid = digest_value(item["id"]), digest_value(item["rid"])
        require(identity in bodies and identity not in physical and rid > 0 and item.get("installed") is True and
                digest_value(item["space"]) == space, "Missing/wrong actual full mechanical resource")
        body = bodies[identity]; width = integer(body["width"], "source width", 1, 16384)
        expected = {(index % width, index // width) for index, payload in snapshot_payload(body).items() if payload[4] == 1}
        covered = Counter()
        require(item["shapes"] == len(item["geometry"]) and 0 < item["shapes"] <= 512, "Full actual shape budget")
        for shape in item["geometry"]:
            require(digest_value(shape["resource"]) > 0 and shape["type"] == 4, "Actual full shape is not a rectangle")
            for actual_axis, expected_axis in zip(vector(shape["basis"], 4, "actual local shape basis"), (1.0,0.0,0.0,1.0)):
                close(actual_axis, expected_axis, "actual exact rectangle has no local rotation or scaling")
            x, y, w, h = [grid_integer(v, "actual full rectangle") for v in vector(shape["rectangle"], 4, "full rectangle")]
            require(w > 0 and h > 0 and w*h <= 16384, "Invalid full rectangle")
            covered.update((xx, yy) for yy in range(y, y+h) for xx in range(x, x+w))
        require(set(covered) == expected and all(n == 1 for n in covered.values()), "Actual full geometry differs from material")
        physical[identity] = rid
    require(set(physical) == set(bodies) and len(set(physical.values())) == full_count, "Full physical roster differs")
    actual = {digest_value(item["resource_id"]): item for item in row["actual_physical"]}
    require(len(actual) == len(row["actual_physical"]) == len(admitted) == len(inv["compact"]) and
            not set(actual).intersection(physical.values()), "Missing/duplicate/disguised compact resource")
    for tx, retained in admitted.items():
        require(tx in inv["compact"], "Authoritative compact transaction disappeared")
        slot, payload = inv["compact"][tx]; observed = slot["observation"]
        require(payload == retained["source"]["capture"]["atoms"] and slot["slot"] == retained["slot"] and
                digest_value(observed["resource_id"]) == retained["resource"] and
                digest_value(observed["destination_generation"]) == retained["generation"] and
                digest_value(observed["space_id"]) == space and retained["resource"] in actual and
                digest_value(slot["completed_native_tick"]) == tick and
                digest_value(observed["physics_step"]) == row["physics_step"],
                "Compact identity, custody or completed cohort changed")
        for key in ("transaction", "reservation_generation", "owner_generation", "component_digest", "geometry_revision"):
            require(digest_value(observed[key]) == digest_value(retained["observation"][key]), "Stale compact observation: "+key)
        raw_physical(actual[retained["resource"]], retained["source"]["capture"], retained["resource"],
                     space, vector(observed["pose"], 6, "completed compact pose"))
    require(row["m5"].get("microfragment_count", 0) == len(admitted), "Displayed compact population differs from authority")
    require(row["m5"].get("pending", False) is False, "Tool checkpoint conceals a pending transfer")
    claim_cohort(row["m5"])
    return inv, bodies, physical


def same_partition(left, right):
    require(left["complete"] == right["complete"] and left["native"] == right["native"] and
            left["full"] == right["full"] and left["held"] == right["held"] and
            {tx: atoms(slot["inventory"]) for tx, (slot, _) in left["compact"].items()} ==
            {tx: atoms(slot["inventory"]) for tx, (slot, _) in right["compact"].items()},
            "An unobserved event changed complete material partition")


def paused(left, right):
    require(world_key(left) == world_key(right) and left["tick"] == right["tick"] and
            left["physics_step"] == right["physics_step"], "Owner operation changes World or consumes time")


def promotion_authority(row):
    result=copy.deepcopy(row)
    for scope in ("metrics","lifetime_metrics"):
        integer(result["full_snapshot"][scope]["snapshot_ns"],"actual snapshot observation cost",0,(1<<63)-1)
        result["full_snapshot"][scope]["snapshot_ns"]=0
    return result


def one_cut(before_row, after_row, before, after, parent=None):
    paused(before_row, after_row)
    removed = set(before["full"])-set(after["full"])
    require(len(removed) == 1 and not set(after["full"])-set(before["full"]), "Cut removes more than one exact coherent cell")
    key = next(iter(removed)); payload = before["full"][key]
    require((parent is None or key[0] == parent) and payload[:5] == (43, 0, 0, 200, 1) and
            after["full"] == {k:v for k,v in before["full"].items() if k != key}, "Cut alters unrelated complete payload")
    expected = list(before["complete"]); expected[43] -= 1
    require(after["complete"] == expected and before["native"] == after["native"] and
            {tx:p for tx, (_,p) in before["compact"].items()} == {tx:p for tx, (_,p) in after["compact"].items()},
            "Cut sink fails complete per-material accounting")
    if "debris" in after_row["m5"]:
        require(not preserve(before_row["m5"], after_row["m5"]), "Cut invents fresh native motion")
    return key, payload


def disposal(receipt, active, tick, space):
    require(receipt.get("accepted") is True and receipt.get("reason") == "native_owner_retired",
            "Actual owner disposal receipt absent")
    if not active:
        require(not receipt.get("m5_micro_resource_retirement"), "Empty owner invents compact disposal")
        return
    retired = receipt["m5_micro_resource_retirement"]
    require(retired.get("all_bodies_freed") is True and len(retired["resources"]) == len(active),
            "Incomplete actual raw compact disposal")
    expected = {value["resource"]:value for value in active.values()}; seen = set()
    for row in retired["resources"]:
        rid = digest_value(row["resource_id"])
        require(rid in expected and rid not in seen and row.get("body_freed") is True and
                row.get("natural_material_retirement") is False and row["scope"] == "explicit_whole_owner_disposal" and
                digest_value(row["completed_tick"]) == tick and digest_value(row["space_id"]) == space,
                "Wrong actual whole-owner retirement resource/frontier")
        item = expected[rid]
        require(row["slot"] == item["slot"] and digest_value(row["destination_generation"]) == item["generation"] and
                digest_value(row["transaction"]) == digest_value(item["observation"]["transaction"]),
                "Whole-owner disposal lost compact incarnation")
        seen.add(rid)


def authoring(row, previous, active):
    snapshots = {name:observed_snapshot(row[name], {}, 0 if name in ("before", "native") else 3)
                 for name in ("before", "native", "promoted", "cut", "support", "after")}
    base = snapshots["before"][0]; blank_key = world_key(row["before"])
    require(blank_key != world_key(previous) and
            digest_value(row["before"]["m5"]["world_identity"]) != digest_value(previous["m5"]["world_identity"]) and
            digest_value(row["previous_world_identity"]) == digest_value(previous["m5"]["world_identity"]),
            "Explicit blank reset reused an old material World")
    disposal(row["previous_owner_retirement"], active, previous["tick"], digest_value(previous["space_id"]))
    require(base["complete"][1] == 2048 and sum(base["complete"]) == 2048 and not base["full"] and
            all(world_key(row[name]) == blank_key and row[name]["tick"] == row["before"]["tick"] and
                row[name]["physics_step"] == row["before"]["physics_step"] for name in snapshots),
            "Authoring reset/cells unexpectedly advance simulation")
    expected_cells = {(x,y):43 for x in range(40,45) for y in range(60,63)}
    expected_cells.update({(x,y):7 for x in range(60,63) for y in range(60,63)})
    expected_cells.update({(x,y):62 for x in range(80,83) for y in range(60,63)})
    observed = {}
    for item in row["native_readback"]:
        point = (grid_integer(item["x"], "painted x"), grid_integer(item["y"], "painted y"))
        actual = item["actual"]
        require(point in expected_cells and point not in observed and actual.get("ok") is True and
                actual.get("owner") == "World" and item["mask"] == 0 and
                item["stored_material"] == actual["material"] == expected_cells[point] and
                actual["state_a"] == actual["state_b"] == 0 and actual["temperature"] == 200,
                "Painted native destination payload/position/occupancy differs")
        observed[point] = actual["material"]
    require(observed == expected_cells, "Incomplete actual rectangle/freehand destination readback")
    painted = list(base["complete"])
    for material in expected_cells.values(): painted[material] += 1
    native, promoted, cut, support, final = [snapshots[k][0] for k in ("native","promoted","cut","support","after")]
    require(native["complete"] == painted == native["native"] and promoted["complete"] == painted and
            promoted["native"] == base["native"], "Ordinary promotion loses painted material")
    promoted_world = {}
    for body in snapshots["promoted"][1].values():
        require(body["rotation"] == 0, "Painted source pose rotated before admission")
        width = integer(body["width"], "promoted width", 1, 16384)
        x, y = grid_integer(body["position_x"], "promoted x"), grid_integer(body["position_y"], "promoted y")
        for index, payload in snapshot_payload(body).items():
            point = (x+index%width,y+index//width)
            require(point not in promoted_world and point in expected_cells and
                    payload[:5] == (expected_cells[point],0,0,200,1), "Promoted geometry/payload differs from authored coordinates")
            promoted_world[point] = payload[0]
    require(promoted_world == expected_cells, "Painted source coordinates lost through promotion")
    key, _ = one_cut(row["promoted"], row["cut"], promoted, cut)
    body = snapshots["promoted"][1][key[0]]; width = body["width"]
    require((body["position_x"]+key[1]%width,body["position_y"]+key[1]//width) == (42,61),
            "Pixel input erased a different coherent coordinate")
    expected_support = list(cut["complete"]); expected_support[1] -= 1
    require(support["complete"] == expected_support and support["full"] == cut["full"] and
            support["native"][1] == cut["native"][1]-1, "Support erase changes wrong custody")
    require(row["removed_support"].get("ok") is True and row["removed_support"].get("owner") == "World" and
            row["removed_support"]["material"] == 0, "Erased support still owns native material")
    acid = row["acid"]
    require(acid.get("ok") is True and acid.get("owner") == "World" and
            tuple(acid[k] for k in ("material","state_a","state_b","temperature")) == (12,24,0,200),
            "Actual Acid identity/strength/temperature differs")
    expected_final = list(expected_support); expected_final[12] += 1
    require(final["complete"] == expected_final and final["full"] == support["full"] and
            final["native"][12] == support["native"][12]+1, "Acid placement invents additional sources/sinks")
    text = row["diagnostic_text"]; exported = row["diagnostic_export"]
    require(isinstance(text,str) and hashlib.sha256(text.encode("utf-8")).hexdigest() == row["diagnostic_sha256"] and
            len(text.encode("utf-8")) == exported["bytes"] and exported["path"].startswith("user://m5-renaissance-"),
            "Reopened diagnostic bytes/hash/path differ")
    diagnostic = json.loads(text)
    require(diagnostic["schema"] == exported["schema"] == "cybersand.m5.renaissance.owner-diagnostic.v1" and
            counts(diagnostic["complete_material_counts"]) == final["complete"] and
            diagnostic["native_tick"] == row["after"]["tick"] and
            diagnostic["m5"]["world_identity"] == row["after"]["m5"]["world_identity"] and
            diagnostic["scene"] == "res://object_shard_m5_destruction.tscn",
            "Diagnostic content does not describe this actual scene/World")
    authored = [e for e in row["events"] if e["kind"] == "native-authoring"]
    require(len(authored) == 35, "Unexpected number of native paint/support/Acid operations")
    writes = {}
    for event in authored:
        item = event["receipt"]; point = tuple(item["position"])
        require(point not in writes and item["receipt"].get("ok") is True, "Duplicate/refused native authored operation")
        writes[point] = item
    intended = {**expected_cells,(120,224):0,(200,210):12}
    require({point:item["material"] for point,item in writes.items()} == intended,
            "Native authoring event coordinates differ")
    require(writes[(120,224)]["before"]["material"] == 1 and
            all(item["before"]["material"] == 0 for point,item in writes.items() if point != (120,224)),
            "Authoring overwrote unregistered material")
    return {"authored_native_cells":33,"promoted_full_bodies":3,"pixel_erase_coordinate":[42,61],
            "native_support_erase_coordinate":[120,224],"acid_source_coordinate":[200,210],
            "exact_paint_payload":"PASS","actual_full_geometry":"PASS","diagnostic_file_sha256":row["diagnostic_sha256"],
            "diagnostic_bytes":exported["bytes"],"final_material_counts":final["complete"]}


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and len(report["records"]) == 1,
            "Actual scene-control execution failed")
    row = report["records"][0]
    require(row["case_id"] == "M5-R13-actual-destruction-controls-001" and row.get("owner_retired") is True,
            "Unregistered or unretired actual scene")
    admitted = {}; initial, initial_bodies, full_resources = observed_snapshot(row["initial"], admitted, 16)
    key = world_key(row["initial"])
    require(min(key) > 0 and initial["complete"][43] == 816 and initial["complete"][1] == 2048 and
            sum(initial["complete"]) == 2864 and initial["native"][43] == 0,
            "Initial capacity-relief source/terrain population differs")
    expected_points = {(20+28*i+x,40+(i%4)*28+y) for i in range(16) for y in range(5)
                       for x in range(11) if x != 5 or y == 2}
    points = set()
    for body in initial_bodies.values():
        require(body["rotation"] == 0 and body["structural"] == 51, "Initial source geometry or pose differs")
        width = body["width"]; px,py = (grid_integer(body[k], k) for k in ("position_x","position_y"))
        for index,payload in snapshot_payload(body).items():
            point = (px+index%width,py+index//width)
            require(point not in points and payload[:5] == (43,0,0,200,1), "Initial exact source material differs")
            points.add(point)
    require(points == expected_points, "Initial authored structure coordinates differ")
    events = row["events"]
    require(isinstance(events,list) and [e["label"] for e in events] == LABELS and
            [e["kind"] for e in events] == ["cut","transfer"]*5, "Missing or reordered actual control events")
    full, native, complete = dict(initial["full"]),list(initial["native"]),list(initial["complete"])
    previous = row["initial"]; transactions=set(); generations=set(); resources=set(full_resources.values())
    first_compact = None; transfers=[]; cut_sources=set(); retirement=None
    native_identity = None; admitted_claims = {}; previous_claims = {}; retired_claims = set()

    def observe_claims(status):
        nonlocal native_identity, previous_claims
        if "debris" not in status:
            require(not admitted_claims and not status.get("motion", []),
                    "Native owner/lane disappeared after an actual admission")
            return {}
        identity = owner_identity(status)
        if native_identity is None:
            native_identity = identity
        require(identity == native_identity, "Native World/owner/lane generation changed within one workshop")
        current = motion(status)
        require(all(serial in admitted_claims and value[2] == admitted_claims[serial] and
                    serial not in retired_claims for serial, value in current.items()),
                "Unknown, changed or resurrected native motion identity")
        retired_claims.update(set(previous_claims)-set(current))
        require(digest_value(status["debris"]["admitted"]) == len(admitted_claims) and
                digest_value(status["debris"]["deposited"]) == len(retired_claims),
                "Observed native admission and deposition lifetime counters do not close")
        previous_claims = current
        return current

    observe_claims(row["initial"]["m5"])
    for index,event in enumerate(events):
        if index == 8:
            mixed,_,mixed_resources = observed_snapshot(row["mixed"], admitted, 16)
            require(mixed_resources == full_resources and world_key(row["mixed"]) == key and
                    mixed["full"] == full and mixed["native"] == native and mixed["complete"] == complete and
                    len(admitted) == 2 and len(claim_cohort(row["mixed"]["m5"])) == 50,
                    "Actual mixed workshop does not retain two compacts and fifty native claims")
            observe_claims(row["mixed"]["m5"])
            same_partition(mixed, roster_inventory(events[7]["after"]["inventory"]))
            paused(row["mixed"], events[7]["after"])
            refusal = row["promotion_refusal"]
            require(refusal["kind"] == "authored-promotion" and refusal["receipt"].get("accepted") is False and
                    refusal["receipt"]["reason"] == "promotion_after_m5_not_admitted",
                    "Unsupported live promotion was presented as admitted")
            promotion=row["promotion_observations"];before,after=promotion["before"],promotion["after"]
            before_inv,_,_=observed_snapshot(before,admitted,16)
            after_inv,_,_=observed_snapshot(after,admitted,16)
            same_partition(mixed,before_inv);same_partition(before_inv,after_inv)
            paused(row["mixed"],before);paused(before,after)
            require(promotion_authority(before)==promotion_authority(after),
                    "Refused live promotion changed authority beyond its two snapshot observation cost counters")
            for scope in ("metrics","lifetime_metrics"):
                require(after["full_snapshot"][scope]["snapshot_ns"]>=before["full_snapshot"][scope]["snapshot_ns"],
                        "Snapshot observation cost counter moved backwards during refused promotion")
            changed=[key for key in before if before[key]!=after[key]]
            require(set(promotion["changed_snapshot_keys"])==set(changed) and len(promotion["changed_snapshot_keys"])==len(changed) and
                    set(changed)<= {"full_snapshot"},"Reported changed promotion observations hide another field")
            prepared = row["retirement_prepared"]; pr = prepared["retirement"]
            old = admitted[first_compact]
            require(prepared.get("pending") is True and pr["phase"] == "Prepared" and pr["pending"] is True and
                    pr["world_credited_atoms"] == 0 and pr["slot"] == old["slot"] == 0 and
                    digest_value(pr["source_observation"]["resource_id"]) == old["resource"],
                    "Actual retirement control lacks the exact zero-credit old slot reservation")
            require(owner_identity(prepared) == native_identity, "Retirement preparation replaced native owner/lane")
            status = row["retired"]["m5"]; done = status["retirement"]
            observe_claims(status)
            retirement = reduce_retirement(done,old["source"]["capture"],old["observation"])
            require(digest_value(done["transaction"]) == digest_value(pr["transaction"]) and
                    done["completed_tick"] == pr["completed_tick"] and done["source_observation"] == pr["source_observation"] and
                    done["native_support_prepared"] == pr["native_support_prepared"],
                    "Retirement evidence changes its actual prepared source/support")
            native[43] += len(old["source"]["capture"]["atoms"])
            del admitted[first_compact]
            retired,_,retired_resources = observed_snapshot(row["retired"],admitted,16)
            require(world_key(row["retired"]) == key and retired_resources == full_resources and
                    retired["full"] == full and retired["native"] == native and retired["complete"] == complete and
                    old["resource"] not in {digest_value(p["resource_id"]) for p in row["retired"]["actual_physical"]},
                    "Retirement loses material, full resources or exact physical capacity")
            require(row["retired"]["tick"] == digest_value(done["completed_tick"]),
                    "Native retirement advances time")
            previous = row["retired"]
        before, bodies_before, physical_before = observed_snapshot(event["before"],admitted,16)
        require(world_key(event["before"]) == key and physical_before == full_resources and
                before["full"] == full and before["native"] == native and before["complete"] == complete,
                "Tool action begins from unobserved material/resource changes")
        delta = event["before"]["tick"]-previous["tick"]
        require(delta == (6 if index == 4 else 0) and
                event["before"]["physics_step"]-previous["physics_step"] == delta*4,
                "Tool sequence contains unobserved mechanical/native advancement")
        if delta == 0:
            require(claim_cohort(event["before"]["m5"]) == claim_cohort(previous["m5"]),
                    "Paused control changed an earlier motion cohort")
        else:
            active,_,_ = observed_snapshot(row["active_before_later_cut"],admitted,16)
            same_partition(active,before); paused(row["active_before_later_cut"],event["before"])
            require(claim_cohort(row["active_before_later_cut"]["m5"]) == claim_cohort(event["before"]["m5"]) and
                    len(claim_cohort(event["before"]["m5"])) == 25 and len(admitted) == 1,
                    "Continuing cut lacks earlier live native/compact activity")
        observe_claims(event["before"]["m5"])
        if event["kind"] == "cut":
            after, bodies_after, physical_after = observed_snapshot(event["after"],admitted,16)
            parent = digest_value(event["source"])
            removed,payload = one_cut(event["before"],event["after"],before,after,parent)
            require(parent not in cut_sources, "Control fixture reused an unregistered cut parent")
            cut_sources.add(parent); full.pop(removed); complete[43]-=1
            for field in ("geometry_revision","material_revision","topology_revision"):
                require(digest_value(bodies_after[parent][field]) > digest_value(bodies_before[parent][field]),
                        "Actual cut source revision did not advance")
            logs = [e for e in event["owner_events"] if e["kind"] == "coherent-column-cut" and
                    digest_value(e["receipt"]["id"]) == parent]
            require(len(logs) == 1 and logs[0]["receipt"]["cell"] == removed[1] and
                    logs[0]["receipt"]["receipt"].get("ok") is True, "Actual cut handler receipt differs")
            receipt = logs[0]["receipt"]["receipt"]
            if "authored_sinks" in receipt:
                sink = receipt["authored_sinks"]
                require(len(sink) == 1 and digest_value(sink[0]["source_id"]) == parent and
                        sink[0]["source_index"] == removed[1] and tuple(sink[0][k] for k in PAYLOAD) == payload and
                        receipt.get("motion_witnesses_reconciled") is True, "Continuing source sink is not exact")
        else:
            receipt = event["receipt"]; tx = digest_value(receipt["transaction"])
            require(tx not in transactions and receipt.get("accepted") is True and
                    digest_value(receipt["world_identity"]) == key[3] and receipt["ordinary_full_body_limit"] == 16,
                    "Repeated/foreign/unacknowledged actual transfer")
            transactions.add(tx)
            if event["destination"] == "compact":
                transfer = selected_transfer(receipt); observed = transfer["microfragment"]["observation"]
                resource = digest_value(observed["resource_id"]); generation = digest_value(observed["destination_generation"])
                actual = [p for p in event["after"]["actual_physical"] if digest_value(p["resource_id"]) == resource]
                require(len(actual) == 1 and resource not in resources and generation not in generations,
                        "Compact admission reuses an old live/freed incarnation")
                source,reduced = reduce_micro_transfer(transfer,actual[0])
                item = {"source":source,"resource":resource,"generation":generation,
                        "slot":transfer["micro_slot"],"observation":copy.deepcopy(observed)}
                if first_compact is None:
                    first_compact=tx; require(item["slot"] == 0,"First compact did not occupy slot zero")
                elif index == 9:
                    require(item["slot"] == 0 and retirement is not None,"Acknowledged old slot was not reused")
                else:
                    require(item["slot"] == 1,"Second authoritative compact slot differs")
                admitted[tx]=item; resources.add(resource); generations.add(generation)
            else:
                require(event["destination"] == "native" and receipt["dynamic"] is True,"Unregistered scene routing")
                source = reduce_source_partition(receipt); reduced = reduce_transfer(receipt)
                added = preserve(event["before"]["m5"],receipt)
                require(len(added) == source["count"] == 25,"Fresh native release altered earlier claims")
                cohort = motion(receipt)
                credited = {(grid_integer(cell["x"], "credit x"), grid_integer(cell["y"], "credit y"),
                             integer(cell["material"], "credited material", 1, 255))
                            for cell in receipt["native_credit"]}
                launched = {(cohort[serial][0][0], cohort[serial][0][1], cohort[serial][2]) for serial in added}
                require(len(credited) == len(launched) == 25 and launched == credited and
                        not added.intersection(admitted_claims),
                        "Fresh motion serials do not identify exactly the actual native credit")
                admitted_claims.update({serial: cohort[serial][2] for serial in added})
                observe_claims(receipt)
                native[43] += source["count"]
            require(source["count"] == 25 and source["resource"] == physical_before[digest_value(source["capture"]["source_id"])],
                    "Actual transfer does not originate in this complete full roster")
            for atom in source["capture"]["atoms"]:
                coordinate=(digest_value(source["capture"]["source_id"]),atom["source_index"])
                require(full.pop(coordinate,None) == tuple(atom[k] for k in PAYLOAD),"Transfer debit lacks exact source material")
            after,bodies_after,physical_after = observed_snapshot(event["after"],admitted,16)
            paused(event["before"],event["after"])
            if "debris" in event["after"]["m5"]:
                if event["destination"] == "native":
                    require(claim_cohort(event["after"]["m5"]) == motion(receipt),"Actual native publication differs from transfer")
                else:
                    require(not preserve(event["before"]["m5"],event["after"]["m5"]),"Compact admission changes native claims")
            require(event["queued"].get("accepted") is True and 0 < len(event["pumps"]) <= 32,
                    "Actual bounded scene queue did not execute")
            transfers.append(reduced)
        require(after["full"] == full and after["native"] == native and after["complete"] == complete and
                physical_after == full_resources,"Completed tool action changes unrelated material/full resources")
        for tx, (slot,_) in before["compact"].items():
            require(tx in after["compact"] and slot["observation"] == after["compact"][tx][0]["observation"],
                    "Paused tool action changed an earlier compact completed observation")
        observe_claims(event["after"]["m5"])
        previous = event["after"]
    reused,_,final_full_resources = observed_snapshot(row["reused"],admitted,16)
    require(world_key(row["reused"]) == key and final_full_resources == full_resources and
            reused["full"] == full and reused["native"] == native and reused["complete"] == complete and
            complete[43] == 811 and complete[1] == 2048 and len(admitted) == 2 and len(transactions) == 5,
            "Actual repeated destruction/reuse fails final complete custody")
    require(row["reused"]["tick"] == previous["tick"]+12 and
            row["reused"]["physics_step"] == previous["physics_step"]+48,"Reused compact cohort did not actually continue")
    observe_claims(row["reused"]["m5"])
    blocks = row["interval_blocks"]
    require(isinstance(blocks,list) and len(blocks) >= 12 and blocks[0]["count"] == 6 and
            all(b["count"] == 12 and b["segments"] == 4 for b in blocks[1:]) and blocks[0]["segments"] == 4,
            "Actual scene interval blocks differ")
    tick, step = row["initial"]["tick"],row["initial"]["physics_step"]
    for block in blocks:
        tick += block["count"]; step += block["count"]*4
        require((block["tick"],block["physics_step"]) == (tick,step),"Scene controls split native/mechanical time")
    require((tick,step) == (row["reused"]["tick"],row["reused"]["physics_step"]) and
            blocks[-2]["tick"] == row["retired"]["tick"] and
            blocks[0]["tick"] == row["active_before_later_cut"]["tick"],"Lifecycle chronology disagrees with actual interval controls")
    authored = authoring(row["authoring"],row["reused"],admitted)
    disposal(row["final_owner_retirement"],{},row["authoring"]["after"]["tick"],
             digest_value(row["authoring"]["after"]["space_id"]))
    return {"schema":"cybersand.m5.renaissance.destruction-tools-reduction.v1","ok":True,
            "case_id":row["case_id"],"actual_scene_controls":"PASS","actual_input_handlers":"PASS",
            "os_gesture_automation":"NOT_CLAIMED","ordinary_full_body_limit":16,
            "coherent_cuts":5,"individual_actual_transfers":5,"compact_admissions":3,"native_admissions":2,
            "simultaneously_active_compacts":2,"simultaneous_native_claims":50,
            "initial_redbrick":816,"before_world_replacement_redbrick":811,
            "complete_material_custody":"PASS","actual_full_and_compact_geometry":"PASS",
            "retirement":retirement,"acknowledged_slot_zero_reuse":"PASS",
            "completed_intervals":sum(b["count"] for b in blocks),"mechanical_segments":4,
            "explicit_world_replacement":"PASS","owner_disposal":"PASS","authoring":authored,
            "source_runtime_custody":"MATCHING_EXTERNAL_BUILD_MANIFEST_REQUIRED",
            "owner_hardware_acceptance":"NOT_CLAIMED","disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    reduce_report(report)
    mutations = {
        "hidden_coherent_payload_change": lambda r:r["records"][0]["initial"]["inventory"]["coherent_atoms"][0].update(temperature=201),
        "shadow_full_space": lambda r:r["records"][0]["initial"]["full_physical"][0].update(space="0"),
        "missing_exact_full_geometry": lambda r:r["records"][0]["initial"]["full_physical"][0]["geometry"].pop(),
        "rotated_full_rectangle": lambda r:r["records"][0]["initial"]["full_physical"][0]["geometry"][0].update(basis=[0.0,1.0,-1.0,0.0]),
        "scaled_full_rectangle": lambda r:r["records"][0]["initial"]["full_physical"][0]["geometry"][0].update(basis=[2.0,0.0,0.0,1.0]),
        "changed_compact_mass": lambda r:r["records"][0]["events"][1]["after"]["actual_physical"][0].update(mass=26.0),
        "duplicate_compact_resource": lambda r:r["records"][0]["mixed"]["actual_physical"][1].update(
            resource_id=r["records"][0]["mixed"]["actual_physical"][0]["resource_id"]),
        "lost_native_credit": lambda r:r["records"][0]["events"][3]["receipt"]["native_credit"].pop(),
        "changed_native_owner_generation": lambda r:r["records"][0]["events"][4]["before"]["m5"].update(owner_generation="99999"),
        "changed_native_lane_generation": lambda r:r["records"][0]["reused"]["m5"].update(motion_lane_generation="99999"),
        "unknown_continuing_native_serial": lambda r:r["records"][0]["active_before_later_cut"]["m5"]["motion"][0].update(serial="99999"),
        "fresh_native_claim_not_credited": lambda r:r["records"][0]["events"][3]["receipt"]["motion"][0].update(position=[480,10]),
        "lost_retirement_credit": lambda r:r["records"][0]["retired"]["m5"]["retirement"]["native_credit"].pop(),
        "unfreed_retired_resource": lambda r:r["records"][0]["retired"]["m5"]["retirement"]["receipt"].update(body_freed=False),
        "wrong_reused_slot": lambda r:r["records"][0]["events"][9]["receipt"].update(micro_slot=1),
        "stale_reused_generation": lambda r:r["records"][0]["reused"]["inventory"]["micro_slots"][0]["observation"].update(destination_generation="1"),
        "promotion_wrongly_admitted": lambda r:r["records"][0]["promotion_refusal"]["receipt"].update(accepted=True),
        "promotion_negative_observer_cost": lambda r:r["records"][0]["promotion_observations"]["after"]["full_snapshot"]["metrics"].update(snapshot_ns=-1),
        "promotion_changed_other_metric": lambda r:r["records"][0]["promotion_observations"]["after"]["full_snapshot"]["metrics"].update(native_ns=999999),
        "promotion_changed_authority": lambda r:r["records"][0]["promotion_observations"]["after"]["full_snapshot"]["shards"][0].update(geometry_revision=999999),
        "duplicated_clock": lambda r:r["records"][0]["interval_blocks"][1].update(tick=r["records"][0]["interval_blocks"][0]["tick"]),
        "changed_mechanical_duration": lambda r:r["records"][0]["interval_blocks"][0].update(physics_step=0),
        "missing_painted_native_cell": lambda r:r["records"][0]["authoring"]["native_readback"].pop(),
        "substituted_native_wood": lambda r:r["records"][0]["authoring"]["native_readback"][15]["actual"].update(material=43),
        "painted_cell_protected": lambda r:r["records"][0]["authoring"]["native_readback"][0].update(mask=4081),
        "support_not_erased": lambda r:r["records"][0]["authoring"]["removed_support"].update(material=1),
        "changed_acid_strength": lambda r:r["records"][0]["authoring"]["acid"].update(state_a=23),
        "changed_diagnostic_hash": lambda r:r["records"][0]["authoring"].update(diagnostic_sha256="0"*64),
        "changed_diagnostic_bytes": lambda r:r["records"][0]["authoring"]["diagnostic_export"].update(bytes=1),
        "missing_old_compact_disposal": lambda r:r["records"][0]["authoring"]["previous_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
        "reused_native_world_identity": lambda r:r["records"][0]["authoring"]["before"]["m5"].update(
            world_identity=r["records"][0]["reused"]["m5"]["world_identity"]),
        "missing_final_owner_disposal": lambda r:r["records"][0]["final_owner_retirement"].update(accepted=False),
        "unregistered_native_sink": lambda r:next(e for e in r["records"][0]["authoring"]["events"]
            if e["kind"] == "native-authoring")["receipt"]["before"].update(material=1),
    }
    results=[]
    for name,mutate in mutations.items():
        changed=copy.deepcopy(report); mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError,KeyError,TypeError,IndexError):
            results.append({"case":name,"refused":True})
        else:
            raise ValueError("Adverse actual control evidence was accepted: "+name)
    return results


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input",type=Path)
    parser.add_argument("--output",type=Path)
    args=parser.parse_args()
    text=args.input.read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        report=json.loads(text)
    else:
        rows=[json.loads(line.split(MARKER,1)[1]) for line in text.splitlines() if MARKER in line]
        require(len(rows)==1,"Exactly one actual scene-control report required")
        report=rows[0]
    result=reduce_report(report); result["adverse_controls"]=adverse(report)
    encoded=json.dumps(result,indent=2,sort_keys=True)+"\n"
    if args.output:
        args.output.write_text(encoded,encoding="utf-8")
    else:
        print(encoded,end="")


if __name__ == "__main__":
    main()
