"""Actual original-input admission refusals, without changing matched statuses."""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import json
from pathlib import Path
from canonical import digest_value, integer, require
from common_subset import subset
from reduce_common_subset import same_fixture
from reduce_engine import close
from reduce_matched_contacts import actual_full, schedules, source_atoms, terrain_geometry
from reduce_micro_roster import roster_inventory

MARKER = "M5_RENAISSANCE_ORIGINAL_INPUT_REFUSAL "


def expected_cells(fixture, include_source=True):
    x0,y0,w,h=fixture["world_region"]
    cells=[0]*(w*h)
    for region in fixture["terrain_regions"]:
        x,y,rw,rh=region["rect"]
        for yy in range(y,y+rh):
            for xx in range(x,x+rw):cells[(yy-y0)*w+xx-x0]=region["material"]
    if include_source:
        for atom in fixture["cells"]:
            x,y=fixture["storage_origin"][0]+atom["x"],fixture["storage_origin"][1]+atom["y"]
            index=(y-y0)*w+x-x0
            require(cells[index]==0,"Original target overlaps its own declared terrain")
            cells[index]=atom["material"]
    return cells


def world_snapshot(value, fixture, tick, include_source=True, native_instance=None):
    require(value["failed"] is False and value["completed_tick"]==value["attempted_tick"]==tick,
            "Actual native admission frontier changed")
    # Godot ObjectID includes the RefCounted flag in its high bit and the
    # GDScript integer observation is signed. This is an object observation,
    # not the unsigned canonical material digest or native World authority ID.
    observed_identity=value["native_instance"]
    require(isinstance(observed_identity,str) and observed_identity.isascii() and
            observed_identity.lstrip("-").isdigit() and str(int(observed_identity))==observed_identity,
            "Missing exact signed Godot native-object observation")
    identity=int(observed_identity)
    require(-(1<<63)<=identity<(1<<63) and identity!=0 and
            (native_instance is None or identity==native_instance),"Actual native World was replaced")
    expected=expected_cells(fixture,include_source)
    require(value["cells"]==expected,"Actual complete native grid differs from the original occupied input")
    require(isinstance(value["counts"],list) and 63<=len(value["counts"])<=256,"Missing raw native census")
    counts=Counter(expected)
    require(value["counts"]==[counts.get(i,0) for i in range(len(value["counts"]))],"Actual native census differs from its complete raw grid")
    require(isinstance(value["hash"],str) and value["hash"],"Missing actual native physical hash")
    return identity


def full_inventory(value, source, expected_native, count):
    result=roster_inventory(value)
    require(not result["held"] and not result["compact"] and len(result["full"])==count and
            {identity for identity,index in result["full"]}=={source},"Refusal created another material authority or retained parent")
    require(result["native"]==expected_native,"Native source debit or retained terrain differs")
    expected=list(expected_native);expected[43]+=count
    require(result["complete"]==expected,"Complete original-input material does not close")
    return result


def reduce_report(report):
    expected=subset();entries={e["fixture"]["case_id"]:e for e in expected["cases"]}
    require(report.get("ok") is True and report.get("failures")==[] and report.get("matched_executions")==0 and
            len(report["records"])==len(entries)==3,"Input refusal witness failed or relabelled matched execution")
    seen=set();results=[]
    for row in report["records"]:
        identifier=row["case_id"]
        require(identifier in entries and identifier not in seen,"Missing or duplicate original fixture identity")
        seen.add(identifier);entry=entries[identifier];fixture=entry["fixture"]
        same_fixture(row["original_fixture"],fixture)
        require(row["fixture_sha256"]==entry["fixture_sha256"] and row["matched_status"]=="NOT_RUN" and
                row["execution_status"]=="SUPPLEMENTARY_ACTUAL_INPUT_ADMISSION_REFUSAL","Original input identity or disposition changed")
        zero=row["at_zero"];native=world_snapshot(zero["before"],fixture,0)
        for label in ("after_attachment","after_owner"):
            world_snapshot(zero[label],fixture,0,native_instance=native)
            same_fixture(zero[label],zero["before"])
        require(zero["attachment_refusal"].get("ok") is False and
                zero["attachment_refusal"].get("outcome")=="SameWorldAttachmentRefused" and
                zero["owner_refusal"].get("accepted") is False and
                zero["owner_refusal"].get("reason")=="native_attachment" and
                zero["owner_refusal"]["native_receipt"].get("outcome")=="SameWorldAttachmentRefused",
                "Actual tick-zero application attachment refusal is absent")
        require(zero["owner_initialized"] is False and zero["full_resources"]==zero["physics_step"]==0,
                "Refused tick-zero owner acquired a physical resource or time")
        world_snapshot(row["after_first_native_tick"],fixture,1,native_instance=native)
        require(row["owner_admission"].get("accepted") is True and row["promotion"].get("accepted") is True and
                row["promotion"]["body_count"]==row["promotion"]["admission"]["active_bodies"]==1 and
                row["promotion"]["admission"]["slot_limit"]==16,"Ordinary positive-control promotion missing")
        source=digest_value(row["source_id"]);snapshot=row["source"];require(digest_value(snapshot["id"])==source,"Wrong actual promoted source")
        actual=actual_full(row["physical"],snapshot);world=digest_value(row["actual_payload"]["world_identity"])
        observed=schedules(row["actual_payload"],snapshot,row["physical"],1,0,world)
        require(len(observed)==fixture["occupied_cells"],"Promoted payload population differs from original geometry")
        width=snapshot["width"];mapped={}
        for atom in observed:
            point=(snapshot["origin_x"]+atom["source_index"]%width,snapshot["origin_y"]+atom["source_index"]//width)
            require(point not in mapped,"Duplicate actual promoted atom coordinate")
            mapped[point]=atom
        clocks=[]
        for atom in fixture["cells"]:
            point=(fixture["storage_origin"][0]+atom["x"],fixture["storage_origin"][1]+atom["y"])
            require(point in mapped,"Actual promoted occupied cell is missing")
            got=mapped[point]
            require(all(got[k]==atom[k] for k in ("material","state_a","state_b","temperature")) and got["role"]==1,
                    "Material payload changed while diagnosing original input identity")
            require((atom["incarnation"],atom["birth"],atom["due"])==(1,0,1) and
                    (got["incarnation"],got["birth_tick"],got["next_due_tick"])==(2,1,2),
                    "Actual first-admission lineage was rewritten or original schedule changed")
            clocks.append({"original_atom_id":atom["id"],"world_coordinate":list(point),
                           "original":[1,0,1],"actual":[got["incarnation"],got["birth_tick"],got["next_due_tick"]]})
        for got,want in zip(actual["world_com"],fixture["initial_com_world"]):close(got,want,"actual original geometry COM")
        for got in actual["velocity"]:close(got,0,"actual original rest input")
        close(actual["pose"][2],fixture["angle_rad"],"actual original orientation")
        terrain_geometry(row["actual_terrain"],fixture,actual["space"])
        native_counts=[0]*256
        for material in expected_cells(fixture,False):
            if material:native_counts[material]+=1
        inventory=full_inventory(row["inventory"],source,native_counts,len(observed))
        require(inventory["full"]=={(source,index):value for index,value in source_atoms(snapshot).items()},
                "Complete census differs from actual promoted source")
        world_snapshot(row["native_after_promotion"],fixture,1,False,native)
        refusals=row["whole_parent_refusals"]
        require([r["operation"] for r in refusals]==["inspect","prepare_micro","prepare"],"Missing actual whole-parent refusal")
        for refused in refusals:
            require(refused["receipt"].get("ok") is False and refused["receipt"].get("accepted") is False and
                    refused["receipt"].get("outcome")=="Unsupported" and refused["pending"] is False and
                    refused["physics_step"]==0,"Whole-parent capture granted authority or advanced time")
            require(full_inventory(refused["inventory"],source,native_counts,len(observed))==inventory,"Refused extraction changed custody")
            same_fixture(refused["source"],snapshot)
            same_fixture(refused["physical"],row["physical"])
            same_fixture(refused["native"],row["native_after_promotion"])
        final=schedules(row["final_payload"],snapshot,row["physical"],1,0,world)
        require(final==observed and row["final_tick"]==1 and row["final_physics_step"]==0,
                "Refusal changed actual source schedules or semantic time")
        require(row["whole_owner_retirement"].get("ok") is True and row["full_resources_remaining"]==0,
                "Actual diagnostic owner/resource disposal incomplete")
        results.append({"case_id":identifier,"fixture_sha256":entry["fixture_sha256"],
            "matched_status":"NOT_RUN","actual_tick_zero_attachment":"REFUSED_WITHOUT_MUTATION_OR_TIME",
            "ordinary_tick_one_source":"ACTUAL_GEOMETRY_MATERIAL_AND_SCHEDULE_READBACK",
            "additional_retained_parent_cells":0,"atom_lineage":clocks,
            "whole_parent_inspection_native_and_compact_preparation":"UNSUPPORTED_WITHOUT_MATERIAL_TRANSFER",
            "complete_material_custody":"PASS","native_ticks":1,"mechanical_steps":0,
            "original_matched_physical_trajectory":"NOT_RUN"})
    return {"schema":"cybersand.m5.original-input-admission-refusal.v1","ok":True,"records":results,
            "original_fixture_generator_blob":expected["fixture_generator_blob"],"matched_executions":0,
            "actual_input_refusal_cases":3,"ordinary_identity_semantics":"UNCHANGED",
            "source_runtime_custody":"REQUIRES_EXACT_BUILD_AND_LAUNCH_RECEIPTS",
            "scope":"Supplementary actual admission boundary; no schedule fabrication or matched comparison claim",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    def row(value):return value["records"][0]
    mutations={
        "changed_original_fixture":lambda r:row(r)["original_fixture"]["cells"][0].update(incarnation=2),
        "changed_original_digest":lambda r:row(r).update(fixture_sha256="0"*64),
        "missing_zero_native_material":lambda r:row(r)["at_zero"]["before"]["cells"].__setitem__(32*192+64,0),
        "zero_refusal_advanced_time":lambda r:row(r)["at_zero"]["after_attachment"].update(completed_tick=1),
        "zero_refusal_changed_world":lambda r:row(r)["at_zero"]["after_owner"].update(native_instance="1"),
        "zero_attachment_accepted":lambda r:row(r)["at_zero"]["attachment_refusal"].update(ok=True),
        "zero_owner_initialized":lambda r:row(r)["at_zero"].update(owner_initialized=True),
        "zero_physical_resource":lambda r:row(r)["at_zero"].update(full_resources=1),
        "skipped_native_frontier":lambda r:row(r)["after_first_native_tick"].update(completed_tick=2),
        "extra_retained_full_parent":lambda r:row(r)["promotion"].update(body_count=2),
        "forged_actual_birth":lambda r:row(r)["actual_payload"]["source"]["atoms"][0].update(birth_tick="0"),
        "forged_actual_incarnation":lambda r:row(r)["actual_payload"]["source"]["atoms"][0].update(incarnation=1),
        "stale_full_payload_frontier":lambda r:row(r)["actual_payload"].update(completed_tick="0"),
        "changed_actual_mass":lambda r:row(r)["physical"].update(mass=100),
        "whole_parent_capture_accepted":lambda r:row(r)["whole_parent_refusals"][0]["receipt"].update(ok=True),
        "wrong_capture_refusal":lambda r:row(r)["whole_parent_refusals"][1]["receipt"].update(outcome="Stale"),
        "missing_actual_refusal":lambda r:row(r)["whole_parent_refusals"].pop(),
        "refusal_acquired_custody":lambda r:row(r)["whole_parent_refusals"][1].update(pending=True),
        "refusal_advanced_physics":lambda r:row(r)["whole_parent_refusals"][2].update(physics_step=1),
        "changed_final_schedule":lambda r:row(r)["final_payload"]["source"]["atoms"][0].update(next_due_tick="3"),
        "missing_actual_retirement":lambda r:row(r)["whole_owner_retirement"].update(ok=False),
        "false_original_matched_pass":lambda r:r.update(matched_executions=3),
    }
    refused=[]
    for name,mutate in mutations.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:reduce_report(changed)
        except (ValueError,AssertionError,KeyError,TypeError,IndexError):refused.append(name)
        else:raise ValueError("Adverse original input evidence accepted: "+name)
    return refused


def main():
    parser=argparse.ArgumentParser();parser.add_argument("log",type=Path);parser.add_argument("--output",type=Path)
    parser.add_argument("--adverse",action="store_true");args=parser.parse_args();text=args.log.read_text(encoding="utf-8")
    reports=[json.loads(line.split(MARKER,1)[1]) for line in text.splitlines() if MARKER in line]
    if not reports and text.lstrip().startswith("{"):reports=[json.loads(text)]
    require(len(reports)==1,"Exactly one actual input-admission report required")
    result=reduce_report(reports[0])
    if args.adverse:result["adverse_controls"]=adverse(reports[0])
    encoded=json.dumps(result,indent=2,sort_keys=True)+"\n"
    if args.output:args.output.write_text(encoded,encoding="utf-8")
    else:print(encoded,end="")


if __name__=="__main__":main()
