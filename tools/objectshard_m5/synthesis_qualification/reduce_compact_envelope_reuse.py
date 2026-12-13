"""Exact maximum compact population, natural retirement and generation reuse."""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from canonical import digest_value, require
from reduce_dynamic_destruction import compact_transfer, full_resource_key, selected_transfer, snapshot
from reduce_micro_roster import roster_inventory
from reduce_micro_retirement import reduce_retirement
from reduce_destruction_tools import disposal

MARKER="M5_COMPACT_ENVELOPE_REUSE_RESULT "


def direct_native(rows, expected):
    require(len(rows)==len(expected),"Incomplete independent native credit readback")
    seen=set()
    for row in rows:
        point=(row["x"],row["y"])
        require(point in expected and point not in seen,"Repeated or foreign native credit coordinate")
        actual=row["actual"]
        require(row["mask"]==0 and row["stored_material"]==43 and actual.get("ok") is True and
                actual.get("owner")=="World" and
                [actual[key] for key in ("material","state_a","state_b","temperature")]==[43,0,0,200],
                "Retired native material was erased, changed or protected by another representation")
        seen.add(point)


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures")==[] and len(report["records"])==1,
            "Maximum-population actual retirement/reuse failed")
    case=report["records"][0]
    require(case["case_id"]=="M5-R2-compact256-rect64-two-generation-retirement-001",
            "Registered maximum-population lifecycle changed")
    require(len(case["transfers"])==len(case["retirements"])==len(case["reuses"])==len(case["second_retirements"])==4 and
            len(case["between_rows"])==4,"Incomplete two-generation four-slot lifecycle")
    active={};initial=case["initial"]
    initial_inv,_=snapshot(initial,active,actual_key="actual")
    total=[0]*256;total[1]=4096;total[43]=1168
    native=[0]*256;native[1]=4096
    require(initial_inv["complete"]==total and initial_inv["native"]==native and len(initial_inv["full"])==1168,
            "Initial complete authored source/terrain census changed")
    full=dict(initial_inv["full"]);previous=initial
    all_resources=set();all_generations=set();retired_resources=set();deposited={}
    admitted_parents=set();retirements=[];reuses=[];maximum_snapshots=0;total_intervals=0
    observed_contacts={}
    supplemental={(item["generation"],item["slot"]):item for item in case["additional_settling"]}
    require(len(supplemental)==len(case["additional_settling"]),"Duplicate additional actual resting attempt")
    seen_supplemental=set()

    def observe(row):
        nonlocal maximum_snapshots
        inv,_=snapshot(row,active,actual_key="actual")
        require(inv["full"]==full and inv["native"]==native and inv["complete"]==total and
                full_resource_key(row)==full_resource_key(initial),"Lifecycle loses material or an ordinary full resource")
        require(row["helper"].get("pooled_shape_references",0)==len(active)*16 and
                row["helper"].get("pooled_shapes",0)==(3 if active else 0),
                "Compact immutable-shape capacity is leaked or miscounted")
        require(not retired_resources.intersection(digest_value(actual["resource_id"]) for actual in row["actual"]),
                "A naturally retired actual body remains in the owned resource roster")
        for actual in row["actual"]:
            if actual["contacts"]:
                observed_contacts.setdefault(digest_value(actual["resource_id"]),set()).add(row["physics_step"])
        if len(active)==4:
            require(sum(actual["mass"] for actual in row["actual"])==256 and
                    sum(len(actual["shapes"]) for actual in row["actual"])==64,
                    "Full declared aggregate compact population was reduced")
            maximum_snapshots+=1
        return inv

    def admit(entry, expected_slot):
        nonlocal full,previous
        receipt=selected_transfer(entry["receipt"])
        tx=digest_value(receipt["transaction"])
        rid=digest_value(receipt["microfragment"]["observation"]["resource_id"])
        actual=next(row for row in entry["after"]["actual"] if digest_value(row["resource_id"])==rid)
        item=compact_transfer(receipt,actual)
        require(tx not in active and rid not in all_resources and item["generation"] not in all_generations and
                item["slot"]==expected_slot and len(item["capture"]["atoms"])==64 and item["dimensions"]["rectangles"]==16,
                "Maximum component admission reused authority or reduced its declared geometry")
        captured=item["capture"];width=captured["bounds"][2]
        points={(atom["local_index"]%width,atom["local_index"]//width) for atom in captured["atoms"]}
        minx,miny=min(x for x,y in points),min(y for x,y in points)
        expected={(x,3) for x in range(29)}
        for tooth in range(15):
            height=3 if tooth in (0,3,7,11,14) else 2
            expected.update((tooth*2,y) for y in range(3-height,3))
        require({(x-minx,y-miny) for x,y in points}==expected,"Declared flat-bottom64-cell inverted comb changed")
        source=digest_value(captured["source_id"])
        require(source not in admitted_parents,"Maximum-reuse fixture replayed a previously debited source")
        admitted_parents.add(source)
        for atom in captured["atoms"]:
            require(full.pop((source,atom["source_index"]),None)==tuple(atom[key] for key in
                    ("material","state_a","state_b","temperature","role","incarnation")),
                    "Exact whole-population source debit changed")
        active[tx]=item;all_resources.add(rid);all_generations.add(item["generation"])
        observe(entry["after"])
        require(entry["after"]["tick"]==previous["tick"] and entry["after"]["physics_step"]==previous["physics_step"],
                "Maximum component transfer advanced semantic time")
        previous=entry["after"]
        return item

    def settling(record):
        nonlocal previous,total_intervals
        observe(record["before"])
        require(record["before"]["tick"]==previous["tick"] and record["before"]["physics_step"]==previous["physics_step"] and
                1<=record["completed"]<=480 and len(record["interval_usec"])==record["completed"] and
                all(type(t) is int and t>=0 for t in record["interval_usec"]),"Natural settling clock/measurement population changed")
        start=previous;last_offset=0
        for row in record["rows"]:
            observe(row)
            offset=row["tick"]-start["tick"]
            require(offset==last_offset+12 if last_offset else offset==1,"Natural settling sample cadence changed")
            require(row["physics_step"]==start["physics_step"]+offset*4,"Settling mixed native/physical frontier")
            last_offset=offset
        require(record["prepared"].get("accepted") is True and
                record["prepared"]["retirement"]["phase"]=="Prepared" and
                record["prepared"]["retirement"]["slot"]==record["slot"] and
                record["after"]["tick"]==start["tick"]+record["completed"] and
                record["after"]["physics_step"]==start["physics_step"]+record["completed"]*4,
                "Natural rest was not actually admitted at the completed frontier")
        require(last_offset==record["completed"],"Final actual rest observation omitted")
        for refusal in record["refusals"]:
            require(refusal["receipt"].get("accepted") is False and 0<refusal["interval"]<record["completed"],
                    "Unsuccessful physical resting attempt was erased or relabelled")
        observe(record["after"]);previous=record["after"];total_intervals+=record["completed"]

    def additional(generation,slot):
        key=(generation,slot)
        if key not in supplemental:return
        record=supplemental[key];seen_supplemental.add(key)
        require(record["initial_refusal"].get("accepted") is False and record["settling"]["slot"]==slot,
                "Additional honest rest wait lacks its actual initial refusal")
        settling(record["settling"])

    def retire(record,expected_slot,prefix=False):
        nonlocal previous
        observe(record["before"])
        require(record["slot"]==expected_slot and record["before"]["tick"]==previous["tick"] and
                record["before"]["physics_step"]==previous["physics_step"],"Retirement does not follow completed natural state")
        prepared=record["prepared"]["retirement"]
        tx=digest_value(prepared["original_transaction"])
        require(tx in active and active[tx]["slot"]==expected_slot and record["prepared"].get("accepted") is True,
                "Prepared retirement names the wrong authoritative compact")
        item=active[tx]
        require(record["retired"].get("accepted") is True and
                digest_value(record["retired"]["retirement"]["transaction"])==digest_value(prepared["transaction"]),
                "Actual native retirement was refused or changed identity")
        reduced=reduce_retirement(record["retired"]["retirement"],item["capture"],item["observation"])
        require(reduced["atoms"]==64 and record["retired"]["retirement"]["receipt"]["shape_count"]==16,
                "Maximum retirement reduced atom or physical shape population")
        rest=record["retired"]["retirement"]["physical_before"]
        fall=math.dist(rest["pose"][:2],item["capture"]["proposed_pose"][:2])
        # Sleeping backend bodies need not retain a nonempty direct-state
        # contact list. Demand actual reported contacts on earlier completed
        # samples, alongside the independently checked native support receipt.
        require(fall>100 and observed_contacts.get(item["resource"]),"Retired maximum fragment did not actually fall onto support")
        if prefix:
            require(record["frozen"].get("accepted") is True and record["prefix"].get("accepted") is True and
                    record["prefix"]["retirement"]["world_credited_atoms"]==17,
                    "Maximum retirement lacks the exact registered native prefix")
            inv=roster_inventory(record["prefix_inventory"])
            expected_native=list(native);expected_native[43]+=17
            require(inv["native"]==expected_native and inv["full"]==full and inv["complete"]==total and
                    inv["compact"][tx][1]==item["capture"]["atoms"][17:] and set(inv["compact"])==set(active),
                    "17 native plus47 compact atoms do not partition exact original custody")
            for other_tx,other in active.items():
                if other_tx!=tx:require(inv["compact"][other_tx][1]==other["capture"]["atoms"],"Prefix changed another compact owner")
            require(record["stale_cursor_refusal"].get("accepted") is False and
                    record["stale_cursor_refusal"]["retirement"]["world_credited_atoms"]==17 and
                    record["pending_interval_refusal"].get("accepted") is False,
                    "Stale prefix or pending time boundary was not refused")
        require(record["early_helper_refusal"].get("accepted") is False and record["late_ack_refusal"].get("accepted") is False and
                record["retired_resource_present"] is False,"Actual resource retired early, survived or accepted duplicate retirement")
        credits=record["retired"]["retirement"]["native_credit"]
        points={(credit["x"],credit["y"]):credit for credit in credits}
        require(len(points)==64 and not set(points).intersection(deposited),"Native retirement duplicated/overwrote another source credit")
        direct_native(record["native_cells"],points);deposited.update(points)
        del active[tx];retired_resources.add(item["resource"]);native[43]+=64
        observe(record["after"])
        require(record["after"]["tick"]==previous["tick"] and record["after"]["physics_step"]==previous["physics_step"],
                "Retirement invents native or mechanical time")
        previous=record["after"]
        reduced.update(slot=expected_slot,actual_translation_before_rest=fall,old_resource_absent=True,
                       completed_steps_with_reported_contacts=len(observed_contacts[item["resource"]]))
        retirements.append(reduced)
        return item

    for slot,entry in enumerate(case["transfers"]):admit(entry,slot)
    observe(case["installed"])
    require(case["capacity_refusal"].get("accepted") is False,"Full current compact population admitted a fifth owner")
    settling(case["first_settling"])
    for slot in range(4):
        additional(1,slot)
        old=retire(case["retirements"][slot],slot,prefix=slot==0)
        new=admit(case["reuses"][slot],slot)
        require(new["generation"]>old["generation"],"Reused physical slot did not advance destination generation")
        reuses.append({"slot":slot,"old_resource":str(old["resource"]),"new_resource":str(new["resource"]),
                       "old_generation":str(old["generation"]),"new_generation":str(new["generation"]),
                       "maximum_aggregate_restored":True})
        require(len(case["between_rows"][slot])==12,"Fresh generation lacks its twelve continuing maximum-population intervals")
        for row in case["between_rows"][slot]:
            observe(row)
            require(row["tick"]==previous["tick"]+1 and row["physics_step"]==previous["physics_step"]+4,
                    "Mixed generation interval skipped or duplicated")
            previous=row;total_intervals+=1
    settling(case["second_settling"])
    for index,slot in enumerate((3,0,1,2)):
        additional(2,slot);retire(case["second_retirements"][index],slot)
    require(seen_supplemental==set(supplemental),"An unaccounted extra resting interval is hidden in the lifecycle")
    final=observe(case["final"])
    require(not active and final["native"][43]==512 and len(full)==656 and len(deposited)==512 and
            len(all_resources)==len(retired_resources)==len(all_generations)==8 and case["empty_before_shutdown"] is True and
            case["final"]["tick"]==previous["tick"] and case["final"]["physics_step"]==previous["physics_step"],
            "Complete two-generation resource/material lifecycle did not close before owner shutdown")
    direct_native(case["final_native_cells"],deposited)
    space=digest_value(initial["full_resources"][0]["space_id"])
    disposal(case["whole_owner_retirement"],active,case["final"]["tick"],space)
    return {"schema":"cybersand.m5.compact-envelope-reuse.v1","ok":True,
            "case_id":case["case_id"],"configured_workers":2,"participating_workers":"NOT_MEASURED_BY_THIS_WITNESS",
            "full_bodies":16,"simultaneous_compact_atoms":256,"simultaneous_compact_rectangles":64,
            "observed_maximum_population_snapshots":maximum_snapshots,"native_intervals":total_intervals,
            "natural_retirements":retirements,"acknowledged_slot_reuses":reuses,
            "partial_native_credit":{"native_prefix":17,"remaining_compact_atoms":47},
            "final_native_redbrick_cells":512,"final_full_redbrick_cells":656,
            "all_eight_actual_compact_resources_retired_before_shutdown":True,
            "final_compact_shape_pool_references":0,"native_projection_limit_cells":.05,
            "complete_material_custody":"PASS","source_runtime_custody":"EXTERNAL_MANIFEST_REQUIRED",
            "scope":"Two actual four-by64-cell/16-rectangle cohorts; authored flat-bottom inverted comb and disjoint receiving columns; unchanged rest and capacity policies"}


def adverse(report):
    def case(value):return value["records"][0]
    changes={
        "dropped_maximum_owner":lambda r:case(r)["transfers"].pop(),
        "early_capacity_acceptance":lambda r:case(r)["capacity_refusal"].update(accepted=True),
        "lost_native_prefix":lambda r:case(r)["retirements"][0]["prefix_inventory"]["world_material_counts"].__setitem__(43,16),
        "lost_compact_suffix":lambda r:case(r)["retirements"][0]["prefix_inventory"]["micro_slots"][0]["inventory"].pop(),
        "stale_credit_cursor_accepted":lambda r:case(r)["retirements"][0]["stale_cursor_refusal"].update(accepted=True),
        "moving_retirement":lambda r:case(r)["retirements"][0]["retired"]["retirement"]["physical_before"]["pose"].__setitem__(3,1),
        "sleep_forced_by_report":lambda r:case(r)["retirements"][0]["retired"]["retirement"]["physical_before"].update(sleeping=False),
        "unbounded_projection":lambda r:case(r)["retirements"][0]["retired"]["retirement"].update(maximum_projection_residual=.5),
        "unfreed_actual_resource":lambda r:case(r)["retirements"][0]["retired"]["retirement"]["receipt"].update(body_freed=False),
        "surviving_retired_resource":lambda r:case(r)["retirements"][0].update(retired_resource_present=True),
        "stale_reused_generation":lambda r:case(r)["reuses"][0]["receipt"].update(destination_generation="1"),
        "wrong_reused_slot":lambda r:case(r)["reuses"][0]["receipt"].update(micro_slot=2),
        "missing_actual_shape":lambda r:case(r)["reuses"][0]["after"]["actual"][0]["shapes"].pop(),
        "lost_ordinary_full_body":lambda r:case(r)["final"]["full_resources"].pop(),
        "missing_second_natural_retirement":lambda r:case(r)["second_retirements"].pop(),
        "leaked_immutable_shape_references":lambda r:case(r)["final"]["helper"].update(pooled_shape_references=1),
        "erased_final_native_cell":lambda r:case(r)["final_native_cells"][0].update(stored_material=0),
        "protected_final_native_cell":lambda r:case(r)["final_native_cells"][0].update(mask=4080),
        "missing_final_native_cell":lambda r:case(r)["final_native_cells"].pop(),
    }
    refused=[]
    for label,mutate in changes.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:reduce_report(changed)
        except (AssertionError,ValueError,KeyError,TypeError,IndexError):refused.append(label)
        else:raise ValueError("Adverse maximum-envelope lifecycle evidence accepted: "+label)
    return refused


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("log",type=Path)
    parser.add_argument("--output",type=Path);parser.add_argument("--adverse",action="store_true");args=parser.parse_args()
    text=args.log.read_text(encoding="utf-8")
    require("SCRIPT ERROR" not in text and "Parse Error" not in text,"Actual lifecycle script error")
    reports=[json.loads(line[len(MARKER):]) for line in text.splitlines() if line.startswith(MARKER)]
    require(len(reports)==1,"Exactly one maximum lifecycle terminal required")
    result=reduce_report(reports[0])
    if args.adverse:result["adverse_controls"]=adverse(reports[0])
    rendered=json.dumps(result,indent=2)+"\n"
    if args.output:args.output.write_text(rendered,encoding="utf-8")
    else:print(rendered,end="")


if __name__=="__main__":main()
