"""Additional original-ID cover evidence; original405 matched status is unchanged."""
import argparse
import copy
import json
from pathlib import Path
from canonical import digest_value, require
from original_cover_followup_inputs import inputs
from reduce_common_subset import same_fixture
from reduce_matched_contacts import prepared, exact_inventory, actual_full, reduce_execution
from reduce_original_motion import reduce_pair
MARKER = "M5_ORIGINAL_COVER_FOLLOWUP_RESULT "


def reduce_capacity(row, entry):
    spec=entry["input"];same_fixture(row["input"],spec)
    require(row["valid"] is True and row["input_sha256"]==entry["input_sha256"] and row["case_id"]==spec["case_id"],"Capacity control identity changed")
    domain=prepared(row,spec)
    for label in ("before","after"):
        exact_inventory(row[label],domain["full"],[],domain["native"],domain["total"])
        require(row[label]["tick"]==domain["tick"],"Capacity refusal advanced native time")
    require(row["before_physical"]==row["after_physical"],"Refused compact changed actual source mechanics")
    actual_full(row["after_physical"],row["preparation"]["after_cut"],domain["resource"],domain["space"])
    refusal=row["refusal"]
    require(refusal.get("accepted") is False and refusal.get("ok") is False and refusal.get("outcome")=="Capacity" and refusal.get("reason")=="Capacity","Original canonical-cover capacity refusal changed")
    require(row["before"]["m5_enabled"] is False and row["before"]["micro_slots"]==[] and row["after"]["m5_enabled"] is True,"Fresh observation activation differs")
    slots=row["after"]["micro_slots"]
    require(len(slots)==4 and [r["slot"] for r in slots]==list(range(4)),"Refusal altered compact capacity")
    for slot in slots:
        require(slot["capacity_slots"]==4 and slot["capacity_atoms"]==64 and slot["capacity_shapes"]==16 and
                slot["active"] is False and slot["quarantined"] is False and slot["retirement_pending"] is False and
                slot["inventory"]==[] and slot["installation"]==slot["resource_retirement"]=={} and
                slot["world_credited_atoms"]==0 and slot["bounds"]==[0,0,0,0] and digest_value(slot["completed_native_tick"])==0,
                "Capacity refusal allocated a slot or moved matter")
        observed=slot["observation"]
        require(observed["pose"]==[0]*6 and observed["sleeping"] is False and
                all(digest_value(v)==0 for k,v in observed.items() if k not in ("pose","sleeping")),"Capacity refusal fabricated a physical resource")
    retirement=row["whole_owner_retirement"]
    require(retirement.get("accepted") is True and retirement.get("reason")=="native_owner_retired" and
            retirement["native_tick"]==domain["tick"] and retirement["physics_step"]==domain["step"],"Refused fixture owner was not retired at its completed frontier")
    return {"case_id":row["case_id"],"fixture_sha256":spec["original_fixture_sha256"],"outcome":"Capacity",
            "original_rectangles":len(entry["original_row_run_rectangles"]),"alternate_rectangles":len(entry["transposed_rectangles"]),"unchanged_material_and_actual_motion":True,
            "fresh_empty_slots":4,"material_transferred":0,"matched_status":"NOT_RUN"}


def reduce_historical_report(report):
    expected=inputs()
    require(report.get("schema")=="cybersand.m5.original-cover-followup.actual-engine.v1" and report.get("ok") is True and
            report.get("failures")==[] and report.get("original_case_count")==405 and report.get("original405_matched_execution_count")==0 and
            report.get("common_registry_sha256")==expected["common_registry_sha256"] and report.get("compatibility_masks")==65535,
            "Failed or relabelled supplementary original geometry execution")
    require([(r["case_id"],r["representation"]) for r in report["records"]]==[(e["input"]["case_id"],v) for e in expected["cases"] for v in ("full","compact")],"Original two-case/four-trajectory population differs")
    pairs=[];executions=[]
    for entry in expected["cases"]:
        pair,rows=reduce_pair(report["records"],entry);pairs.append(pair);executions.extend(rows)
        compact=next(r for r in report["records"] if r["case_id"]==entry["input"]["case_id"] and r["representation"]=="compact")
        require(all(len(r["physical"]["shapes"])==16 for r in [compact["initial"]]+compact["rows"]+[compact["final"]]),"Admitted compact exceeded its unchanged shape limit")
    all_entries=expected["cases"]+expected["capacity_refusals"]
    require([r["case_id"] for r in report["covers"]]==[e["input"]["case_id"] for e in all_entries],"Missing or extra geometry control")
    for row,entry in zip(report["covers"],all_entries):
        require(row["occupied"]==[v for point in entry["input"]["cells"] for v in point],"Geometry control changed original occupied cells")
        original=[v for rect in entry["original_row_run_rectangles"] for v in rect]
        expected_cover=entry["transposed_rectangles"] if len(entry["transposed_rectangles"])<=16 else entry["original_row_run_rectangles"]
        require(row["original_rectangles"]==original and row["native_compact_rectangles"]==[v for rect in expected_cover for v in rect],"Historical raw cover or exact alternate ordering changed")
    require([r["case_id"] for r in report["capacity_refusals"]]==[e["input"]["case_id"] for e in expected["capacity_refusals"]],"Original three capacity controls changed")
    refusals=[reduce_capacity(r,e) for r,e in zip(report["capacity_refusals"],expected["capacity_refusals"])]
    # Counts follow the unchanged paired fixture/case/close assertion sites.
    population={"registration":1,"compatibility_masks":65535,"geometry_controls":2*len(all_entries),
        "paired_preparation":sum(2*(6+len(e["input"]["terrain_regions"])+94+e["input"]["occupied_cells"]) for e in expected["cases"]),
        "paired_admission_and_payload":3*len(executions),"paired_intervals":sum(r["native_intervals"] for r in executions),
        "paired_disposal":len(executions),
        "capacity_preparation":sum(6+len(e["input"]["terrain_regions"])+94+e["input"]["occupied_cells"] for e in expected["capacity_refusals"]),
        "capacity_controls":3*len(refusals),"capacity_disposal":len(refusals),"final_cleanup":1}
    require(report["checks"]==sum(population.values()),"Declared fixture and control assertion population differs")
    return {"schema":"cybersand.m5.original-cover-followup-reduction.v1","ok":True,"evidence_reduction":"PASS",
            "actual_assertions":report["checks"],"assertion_population":population,"compatibility_masks":65535,"supplementary_original_ids":2,
            "original_case_count":405,"original_matched_executions":0,"unchanged_existing_moving_partial_ids":60,
            "actual_native_intervals":sum(r["native_intervals"] for r in executions),"pairs":pairs,"executions":executions,
            "capacity_refusals":refusals,"physical_equivalence":"INCONCLUSIVE_NO_ADMITTED_TOLERANCE",
            "scope":"New geometry engineering; existing explicit partial preparations; no exact original matched execution"}


def reduce_canonical_report(report):
    expected=inputs();all_entries=expected["cases"]+expected["capacity_refusals"]
    require(report.get("schema")=="cybersand.m5.original-cover-followup.actual-engine.v2" and report.get("ok") is True and
            report.get("failures")==[] and report.get("original_case_count")==405 and report.get("original405_matched_execution_count")==0 and
            report.get("common_registry_sha256")==expected["common_registry_sha256"] and report.get("compatibility_masks")==65535 and
            report.get("admission_contract")=="canonical_row_run_contact_geometry" and
            report.get("historical_alternate_cover")=="GEOMETRY_ONLY_NO_PHYSICAL_ADMISSION",
            "Failed or relabelled canonical geometry admission execution")
    require([(r["case_id"],r["representation"]) for r in report["records"]]==[(e["input"]["case_id"],"full") for e in expected["cases"]],
            "Canonical overflow full fallback trajectories changed")
    executions=[]
    for row,entry in zip(report["records"],expected["cases"]):
        result,_,_=reduce_execution(row,entry,trajectory_contract=(120,entry["input"]["segments_per_interval"],False))
        executions.append(result)
    require([r["case_id"] for r in report["covers"]]==[e["input"]["case_id"] for e in all_entries],"Missing or extra historical geometry control")
    for row,entry in zip(report["covers"],all_entries):
        require(row["occupied"]==[v for point in entry["input"]["cells"] for v in point],"Geometry control changed original occupied cells")
        original=[v for rect in entry["original_row_run_rectangles"] for v in rect]
        historical=entry["transposed_rectangles"] if len(entry["transposed_rectangles"])<=16 else entry["original_row_run_rectangles"]
        require(row["original_rectangles"]==original and row["native_compact_rectangles"]==[v for rect in historical for v in rect],
                "Historical exact-union geometry control was rewritten")
    require([r["case_id"] for r in report["capacity_refusals"]]==[e["input"]["case_id"] for e in all_entries],"Canonical capacity population changed")
    refusals=[reduce_capacity(r,e) for r,e in zip(report["capacity_refusals"],all_entries)]
    population={"registration":1,"compatibility_masks":65535,"geometry_controls":2*len(all_entries),
        "paired_preparation":sum(6+len(e["input"]["terrain_regions"])+94+e["input"]["occupied_cells"] for e in expected["cases"]),
        "paired_admission_and_payload":3*len(executions),"paired_intervals":sum(r["native_intervals"] for r in executions),
        "paired_disposal":len(executions),
        "capacity_preparation":sum(6+len(e["input"]["terrain_regions"])+94+e["input"]["occupied_cells"] for e in all_entries),
        "capacity_controls":3*len(refusals),"capacity_disposal":len(refusals),"final_cleanup":1}
    require(report["checks"]==sum(population.values()),"Canonical fixture/control assertion population differs")
    return {"schema":"cybersand.m5.original-cover-followup-reduction.v2","ok":True,"evidence_reduction":"PASS",
            "actual_assertions":report["checks"],"assertion_population":population,"compatibility_masks":65535,
            "original_case_count":405,"original_matched_executions":0,"actual_native_intervals":sum(r["native_intervals"] for r in executions),
            "admission_contract":"canonical_row_run_contact_geometry","historical_alternate_cover":"GEOMETRY_ONLY_NO_PHYSICAL_ADMISSION",
            "executions":executions,"capacity_refusals":refusals,"pairs":[],
            "scope":"Versioned canonical production eligibility and complete custody; historical v1 comparator remains separately readable"}


def reduce_report(report):
    if report.get("schema")=="cybersand.m5.original-cover-followup.actual-engine.v2":
        return reduce_canonical_report(report)
    return reduce_historical_report(report)


def canonical_adverse(report):
    def full(r):return r["records"][0]
    def refused(r):return r["capacity_refusals"][0]
    mutations={
        "missing_full_fallback":lambda r:r["records"].pop(),
        "missing_canonical_capacity":lambda r:r["capacity_refusals"].pop(),
        "unqualified_compact_trajectory":lambda r:full(r).update(representation="compact"),
        "changed_actual_full_mass":lambda r:full(r)["initial"]["physical"].update(mass=31),
        "changed_original_fixture":lambda r:refused(r)["input"].update(original_fixture_sha256="0"*64),
        "capacity_refusal_hidden":lambda r:refused(r)["refusal"].update(accepted=True),
        "capacity_shape_limit_increased":lambda r:refused(r)["after"]["micro_slots"][0].update(capacity_shapes=32),
        "capacity_native_mass_lost":lambda r:refused(r)["after"]["complete_material_counts"].__setitem__(43,1),
        "capacity_source_moved":lambda r:refused(r)["after_physical"]["pose"].__setitem__(0,0),
        "capacity_resource_allocated":lambda r:refused(r)["after"]["micro_slots"][0]["observation"].update(resource_id="1"),
        "capacity_disposal_missing":lambda r:refused(r)["whole_owner_retirement"].update(accepted=False),
        "alternate_control_rewritten":lambda r:r["covers"][0]["native_compact_rectangles"].__setitem__(0,999),
        "unqualified_alternate_promotion":lambda r:r.update(historical_alternate_cover="PHYSICALLY_ADMITTED"),
        "original_population_reduced":lambda r:r.update(original_case_count=5),
        "matched_execution_invented":lambda r:r.update(original405_matched_execution_count=5),
        "assertions_omitted":lambda r:r.update(checks=r["checks"]-1),
    }
    rejected=[]
    for name,mutate in mutations.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:reduce_canonical_report(changed)
        except (ValueError,KeyError,TypeError,AssertionError,StopIteration) as error:
            rejected.append({"case":name,"refused":True,"reason":str(error)})
        else:raise ValueError("Invalid canonical evidence accepted: "+name)
    return rejected


def adverse(report):
    if report.get("schema")=="cybersand.m5.original-cover-followup.actual-engine.v2":
        return canonical_adverse(report)
    def compact(r): return r["records"][1]
    def refused(r): return r["capacity_refusals"][0]
    mutations={
        "missing_original_trajectory":lambda r:r["records"].pop(),
        "omitted_original_capacity_case":lambda r:r["capacity_refusals"].pop(),
        "changed_original_fixture":lambda r:compact(r)["input"].update(original_fixture_sha256="0"*64),
        "missing_actual_shape":lambda r:compact(r)["initial"]["physical"]["shapes"].pop(),
        "duplicate_actual_shape":lambda r:compact(r)["initial"]["physical"]["shapes"].append(copy.deepcopy(compact(r)["initial"]["physical"]["shapes"][0])),
        "changed_actual_mass":lambda r:compact(r)["initial"]["physical"].update(mass=31),
        "lost_compact_material":lambda r:compact(r)["initial"]["inventory"]["micro_atoms"].pop(),
        "changed_inherited_rotation":lambda r:compact(r)["initial"]["physical"]["pose"].__setitem__(2,1),
        "capacity_refusal_hidden":lambda r:refused(r)["refusal"].update(accepted=True),
        "capacity_shape_limit_increased":lambda r:refused(r)["after"]["micro_slots"][0].update(capacity_shapes=32),
        "capacity_native_mass_lost":lambda r:refused(r)["after"]["complete_material_counts"].__setitem__(43,1),
        "capacity_source_moved":lambda r:refused(r)["after_physical"]["pose"].__setitem__(0,0),
        "capacity_resource_allocated":lambda r:refused(r)["after"]["micro_slots"][0]["observation"].update(resource_id="1"),
        "capacity_disposal_missing":lambda r:refused(r)["whole_owner_retirement"].update(accepted=False),
        "raw_helper_cover_changed":lambda r:r["covers"][0]["original_rectangles"].__setitem__(0,999),
        "alternate_cover_changed":lambda r:r["covers"][0]["native_compact_rectangles"].__setitem__(0,999),
        "original_population_reduced":lambda r:r.update(original_case_count=2),
        "matched_execution_invented":lambda r:r.update(original405_matched_execution_count=2),
        "assertions_omitted":lambda r:r.update(checks=r["checks"]-1),
    }
    rejected=[]
    for name,mutate in mutations.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:reduce_report(changed)
        except (ValueError,KeyError,TypeError,AssertionError,StopIteration) as error:
            rejected.append({"case":name,"refused":True,"reason":str(error)})
        else:raise ValueError("Invalid cover evidence accepted: "+name)
    return rejected


def read_log(path):
    reports=[]
    for line in Path(path).open(encoding="utf-8"):
        require(not line.lstrip().startswith(("ERROR:","SCRIPT ERROR:","WARNING:","FATAL:","Parse Error:")),"Unregistered actual-engine diagnostic")
        if line.startswith(MARKER):reports.append(json.loads(line[len(MARKER):]))
    require(len(reports)==1,"Exactly one actual cover terminal required")
    return reports[0]


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("log",type=Path);parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args();report=read_log(args.log);result=reduce_report(report);result["adverse_controls"]=adverse(report)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
