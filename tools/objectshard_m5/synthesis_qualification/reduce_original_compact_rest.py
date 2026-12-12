"""Independent all65 compact admission census and fixed15 original rest pairs.

Every original matched disposition remains NOT_RUN. Conservative unsupported
refusals, completed partial trajectories and physical acceptance are separate.
"""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import hashlib
import json
import math
from pathlib import Path
from canonical import digest_value, require
from original_compact_rest_inputs import (inputs, CONTRACT_SCHEMA, HISTORICAL_CONTRACT_SCHEMA,
                                         ADDITIONAL_CASE, historical_admission_contract)
from reduce_common_subset import same_fixture
from reduce_compact_recut import cells, geometry
from reduce_engine import atoms
from reduce_matched_contacts import reduce_execution
from reduce_original_motion import metrics, reduce_refusal
from reduce_original_native import actual_body, preparation

ADMISSION="M5_ORIGINAL_COMPACT_REST_ADMISSION "
PAIR="M5_ORIGINAL_COMPACT_REST_PAIR "
MARKER="M5_ORIGINAL_COMPACT_REST_RESULT "


def admission_snapshot(row,spec,total,source):
    inventory=row["inventory"];world=row["world"]
    require(row["tick"]==1 and row["physics_step"]==0 and world["tick"]==1,"Precommit admission advanced time")
    payload=actual_body(row["physical"],row["source"])
    require(digest_value(row["source"]["id"])==source and len(payload)==spec["occupied_cells"]+93,"Admission source identity changed")
    observed={(digest_value(a["source_id"]),a["local_index"]):tuple(a[k] for k in
        ("material","state_a","state_b","temperature","role","incarnation")) for a in inventory["coherent_atoms"]}
    require(observed=={(source,i):value for i,value in payload.items()} and
            not inventory["held_atoms"] and not inventory["micro_atoms"],"Admission duplicates or loses authority")
    counts=list(world["world_material_counts"])
    require(counts==inventory["world_material_counts"] and len(counts)==256,"World custody ledger differs")
    for value in payload.values():counts[value[0]]+=1
    require(counts==total==inventory["complete_material_counts"],"Precommit material census changed")
    require(row["payload"]["accepted"] and not row["payload"]["owns_material"] and
            len(row["payload"]["source"]["atoms"])==len(payload),"Missing exact source schedule readback")
    status=row["status"]
    require(status["ordinary_full_body_limit"]==16,"Existing ordinary capacity changed")
    if status["enabled"]:
        require(status["microfragment_capacity_slots"]==4 and status["microfragment_capacity_atoms"]==256 and
                status["microfragment_capacity_shapes"]==64 and status["microfragment_count"]==0,
                "Existing authoritative compact capacity changed")
    else:
        require(status["enabled"] is False and status["phase"]=="Idle" and status["ok"] and row["helper"]=={} and
                set(status)=={"enabled","experimental","native_instance_id","ok","ordinary_full_body_limit",
                              "phase","schema","tick","world_identity"},
                "Uncreated Coordinator misreported active compact authority")


def admission(record,entry):
    spec=entry["input"];same_fixture(record["input"],spec)
    require(record["case_id"]==spec["case_id"] and record["input_sha256"]==entry["input_sha256"] and
            "failure" not in record and record["expected_admitted"] is spec["compact_expected_admitted"],"Original admission identity/domain changed")
    source,captured,schedules,total,world=preparation(record,spec)
    before,after=record["initial"],record["after"]
    admission_snapshot(before,spec,total,source);admission_snapshot(after,spec,total,source)
    for field in ("tick","physics_step","source","payload","physical"):
        require(before[field]==after[field],"Admission changed completed source "+field)
    for field in ("world_materials","world_material_counts","world_incarnation","width","height","accounting"):
        require(before["world"][field]==after["world"][field],"Admission changed native material "+field)
    for field in ("world_material_counts","complete_material_counts","coherent_atoms","held_atoms","micro_atoms"):
        require(before["inventory"][field]==after["inventory"][field],"Admission custody changed "+field)
    attempt=record["attempt"];supported=spec["compact_expected_admitted"]
    profile=record.get("admission_contract");additional=False
    if profile is None:
        require("candidate_expected_admitted" not in record,"Unversioned census expectation")
    else:
        require(profile in (CONTRACT_SCHEMA,HISTORICAL_CONTRACT_SCHEMA),"Unknown census admission contract")
        additional=profile==HISTORICAL_CONTRACT_SCHEMA and spec["case_id"]==ADDITIONAL_CASE
        supported=supported or additional
        require(record.get("candidate_expected_admitted") is supported,"Candidate admission expectation changed")
    require(attempt.get("accepted",False) is supported,"Compact domain silently widened/narrowed")
    if supported:
        require(attempt["phase"]=="Prepared" and attempt["pending"] and attempt["capture"]==record["inspection"]["capture"] and
                not attempt["capture"]["owns_material"],"Prepared physical resource claims material")
        require(record["prepared_inventory"]["coherent_atoms"]==before["inventory"]["coherent_atoms"] and
                record["prepared_inventory"]["held_atoms"]==record["prepared_inventory"]["micro_atoms"]==[] and
                record["prepared_inventory"]["complete_material_counts"]==total,"Pre-debit reservation changed authority")
        physical=record["prepared_actual"]
        geometry(physical,cells(atoms(captured["atoms"]),captured["bounds"][2]))
        require(physical["mode"]==0 and digest_value(physical["space_id"])==0 and
                record["prepared_helper"]["pooled_shape_references"]==len(physical["shapes"]) and
                record["prepared_helper"]["authoritative_material_cells"]==0,"Raw reservation not detached/derived")
        require(record["cancelled"]["accepted"] and record["cancelled"]["phase"]=="Cancelled" and
                record["prepared_resource_absent"] and after["helper"]["pooled_shapes"]==
                after["helper"]["pooled_shape_references"]==0,"Cancellation did not retire actual reservation")
        if additional:
            declared=historical_admission_contract(inputs()["cases"])["additional_prepare_cancel_cases"][0]
            require(not spec["compact_expected_admitted"] and spec["material"]==43 and spec["terrain"]=="steps" and
                    entry["input_sha256"]==declared["input_sha256"] and
                    spec["original_fixture_sha256"]==declared["original_fixture_sha256"] and
                    spec["exact_row_run_rectangles"]==declared["original_row_run_rectangles"] and
                    len(physical["shapes"])==len(declared["alternate_rectangles"])==16,
                    "Single original0336 exact cover extension changed")
            require(digest_value(physical["resource_id"])>0 and
                    physical["resource_id"]!=before["physical"]["resource_id"] and
                    record["prepared_helper"]["pooled_shapes"]==1 and
                    record["prepared_helper"]["owner_generation"]==digest_value(attempt["owner_generation"]) and
                    record["prepared_helper"]["last_transaction"]==digest_value(attempt["transaction"]),
                    "Additional reservation resource/owner identity changed")
            for key in ("transaction","owner_generation","destination_generation","micro_slot"):
                require(record["cancelled"][key]==attempt[key],"Additional cancellation identity changed")
            require(record["cancelled"]["pending"] is False and record["cancelled"]["capture"]==attempt["capture"] and
                    record["cancelled"]["held_atoms"]==record["cancelled"]["committed_atoms"]==
                    record["cancelled"]["world_credited_atoms"]==0 and
                    record["whole_owner_retirement"].get("reason")=="native_owner_retired" and
                    record["whole_owner_retirement"]["native_tick"]==1 and
                    record["whole_owner_retirement"]["physics_step"]==0,
                    "Additional preflight moved material, time or retained resources")
        disposition="PREPARED_AND_CANCELLED_BEFORE_DEBIT"
    else:
        expected="m5_ambient_structural_redbrick_required" if spec["material"]!=43 else (
            "Unsupported" if spec["terrain"]=="granular" else "Capacity")
        require(attempt["reason"]==expected and after["helper"]=={} and "prepared_actual" not in record,
                "Unsupported admission created raw resource or changed refusal")
        disposition="UNSUPPORTED_BY_ADMITTED_DOMAIN"
    require(not before["owner_pending"] and not after["owner_pending"] and record["helper_empty"] and
            record["whole_owner_retirement"]["accepted"],"Admission resource cleanup incomplete")
    result={"case_id":spec["case_id"],"fixture_sha256":spec["original_fixture_sha256"],"input_sha256":entry["input_sha256"],
            "admission_disposition":disposition,"reason":attempt.get("reason",""),"material":spec["material"],
            "terrain":spec["terrain"],"occupied_cells":spec["occupied_cells"],"exact_rectangles":len(spec["exact_row_run_rectangles"]),
            "material_and_completed_source_unchanged":"PASS","temporary_resources_closed":"PASS",
            "matched_status":"NOT_RUN","original_input_deviations":spec["original_input_deviations"]}
    if profile is not None:
        result.update(admission_contract=profile,historical_expected_admitted=spec["compact_expected_admitted"],
                      candidate_expected_admitted=supported,additional_prepare_cancel_only=additional,
                      candidate_exact_rectangles=16 if additional else len(spec["exact_row_run_rectangles"]))
    return result


def pair(records,entry):
    spec=entry["input"];original=json.loads(spec["original_fixture_json"])
    require(spec["compact_expected_admitted"] and original["motion"]=="rest" and len(records)==2,"Unregistered rest pair")
    values={r["representation"]:r for r in records};require(set(values)=={"full","compact"},"Missing representation")
    results={};observations={};domains={}
    for rep in ("full","compact"):
        row=values[rep]
        if "failure" in row:
            require(rep=="compact","Full trajectory failed outside admitted refusal reader")
            results[rep],observations[rep],domains[rep]=reduce_refusal(row,entry)
        else:
            results[rep],observations[rep],domains[rep]=reduce_execution(row,entry,trajectory_contract=(120,original["segments_per_interval"],False))
            results[rep]["execution_disposition"]="COMPLETED"
    a,b=domains["full"],domains["compact"]
    for field in ("atoms","source_bounds","bounds","component_root","mass","parent_mass","parent_pose","proposed_pose"):
        same_fixture(a["capture"][field],b["capture"][field])
    same_fixture(a["full_atoms"],b["full_atoms"])
    require(all(a[k]==b[k] for k in ("full","native","total","tick","step")) and a["tick"]==1 and a["step"]==0,
            "Rest pair initial custody/clock mismatch")
    full,compact=observations["full"],observations["compact"]
    position=[math.dist(x["world_com"],y["world_com"]) for x,y in zip(full,compact)]
    rotation=[abs(math.remainder(x["pose"][2]-y["pose"][2],2*math.pi)) for x,y in zip(full,compact)]
    velocity=[math.dist(x["velocity"][:2],y["velocity"][:2]) for x,y in zip(full,compact)]
    spin=[abs(x["velocity"][2]-y["velocity"][2]) for x,y in zip(full,compact)]
    clocks=sorted({(x["incarnation"],digest_value(x["birth_tick"]),digest_value(x["next_due_tick"])) for x in a["capture"]["atoms"]})
    require(all(x!=(1,0,1) for x in clocks),"Actual preparation relabelled original clocks")
    return {"case_id":spec["case_id"],"fixture_sha256":spec["original_fixture_sha256"],"matched_status":"NOT_RUN",
            "execution_disposition":"PARTIAL_COMPARISON","physical_disposition":"INCONCLUSIVE_NO_EQUIVALENCE_TOLERANCE",
            "physical_execution_disposition":"FAIL" if "failure" in values["compact"] else "COMPLETED",
            "requested_intervals":120,"paired_intervals":len(position),"configured_workers":spec["native_workers"],
            "segments_per_interval":spec["segments_per_interval"],"input_deviations":spec["original_input_deviations"],
            "actual_initial_atom_clocks":[list(x) for x in clocks],"original_initial_atom_clocks":[[1,0,1]],
            "additional_retained_parent_cells":93,"position_error":metrics(position,"cells"),
            "orientation_error":metrics(rotation,"radians"),"linear_velocity_error":metrics(velocity,"cells/second"),
            "angular_velocity_error":metrics(spin,"radians/second"),
            "equal_exported_motion_samples":sum(all(v==0 for v in x) for x in zip(position,rotation,velocity,spin)),
            "contact_category_disagreement_intervals":sum(x["contacts"]!=y["contacts"] for x,y in zip(full,compact)),
            "sleep_disagreement_intervals":sum(x["sleeping"]!=y["sleeping"] for x,y in zip(full,compact))},list(results.values())


def terminal(report,expected,admissions,pairs):
    require(report["attempts"]==len(admissions)==65 and report["pairs"]==len(pairs)==15 and report["requested_cases"]==65 and
            report["original405_matched_execution_count"]==0 and report["common_registry_sha256"]==expected["common_registry_sha256"],
            "Original65/15 population incomplete or relabelled")
    same_fixture(report["original405_admission_matrix"],expected["original405_admission_matrix"])
    contract=report.get("admission_contract")
    if contract is None:
        require(all("admission_contract" not in row for row in admissions),"Versioned admissions hidden in legacy terminal")
    else:
        historical=contract.get("schema")==HISTORICAL_CONTRACT_SCHEMA
        selected=historical_admission_contract(expected["cases"]) if historical else expected["admission_contract"]
        same_fixture(contract,selected)
        require(all(row.get("admission_contract")==contract["schema"] for row in admissions) and
                [row["case_id"] for row in admissions if row.get("additional_prepare_cancel_only")]==([ADDITIONAL_CASE] if historical else []) and
                [row["case_id"] for row in pairs]==contract["fixed_paired_case_ids"] and
                sum(row["admission_disposition"]=="PREPARED_AND_CANCELLED_BEFORE_DEBIT" for row in admissions)==contract["candidate_preparations"],
                "Versioned census population or fixed paired identities changed")
    failed=sum(p["physical_execution_disposition"]=="FAIL" for p in pairs)
    require(report["ok"] is (failed==0) and report["failures"]==[message for _ in range(failed) for message in (
        "paired shared native and mechanical continuation","complete original-rest partial trajectory and actual disposal")],
        "Hidden or unattributed engine failure")


def reduce_log(path,run_adverse=False):
    expected=inputs();entries={e["input"]["case_id"]:e for e in expected["cases"]}
    admitted_entries=[e for e in expected["cases"] if e["input"]["compact_expected_admitted"]]
    admissions=[];pairs=[];executions=[];reports=[];first_refused=None;first_prepared=None;first_pair=None;additional_record=None
    for line in Path(path).open(encoding="utf-8"):
        require(not line.lstrip().startswith(("SCRIPT ERROR:","ERROR:","FATAL:")),"Engine error cannot qualify")
        if line.startswith(ADMISSION):
            require(len(admissions)<65,"Extra admission")
            record=json.loads(line[len(ADMISSION):]);entry=expected["cases"][len(admissions)]
            admissions.append(admission(record,entry))
            if record.get("admission_contract")==HISTORICAL_CONTRACT_SCHEMA and record["case_id"]==ADDITIONAL_CASE:additional_record=record
            if record["expected_admitted"] and first_prepared is None:first_prepared=record
            if not record["expected_admitted"] and first_refused is None:first_refused=record
        elif line.startswith(PAIR):
            require(len(pairs)<15,"Extra paired trajectory")
            record=json.loads(line[len(PAIR):]);entry=admitted_entries[len(pairs)]
            require(record["case_id"]==entry["input"]["case_id"],"Paired identity order changed")
            summary,results=pair(record["records"],entry);pairs.append(summary);executions.extend(results)
            if first_pair is None:first_pair=record["records"]
        elif line.startswith(MARKER):reports.append(json.loads(line[len(MARKER):]))
    require(len(reports)==1,"Missing/duplicate complete terminal")
    terminal(reports[0],expected,admissions,pairs)
    result={"schema":"cybersand.m5.original-compact-rest-reduction.v1","ok":True,"evidence_reduction":"PASS",
            "campaign_execution_completed":True,"original405_matched_executions":0,"original405_matched_status":"NOT_RUN",
            "actual_engine_assertions":reports[0]["checks"],"admissions":admissions,"pairs":pairs,"executions":executions,
            "admission_count":65,"admission_dispositions":dict(Counter(a["admission_disposition"] for a in admissions)),
            "refusal_reasons":dict(Counter(a["reason"] for a in admissions if a["reason"])),"paired_case_count":15,
            "physical_execution_disposition":"FAIL" if any(p["physical_execution_disposition"]=="FAIL" for p in pairs) else "COMPLETED",
            "physical_equivalence":"INCONCLUSIVE_NO_TOLERANCE","incremental_original_matched_cases":0,
            "prior15_partial_refresh":True,"disposition":"EXPERIMENTAL_DRAFT_HOLD"}
    if "admission_contract" in reports[0]:
        result.update(schema="cybersand.m5.original-compact-rest-reduction.v3" if reports[0]["admission_contract"]["schema"]==CONTRACT_SCHEMA else "cybersand.m5.original-compact-rest-reduction.v2",admission_contract=reports[0]["admission_contract"])
    result["adverse_rejections"]=adverse(first_refused,first_prepared,first_pair,entries,reports[0],admissions,pairs,additional_record) if run_adverse else []
    result["raw_log_sha256"]=hashlib.sha256(Path(path).read_bytes()).hexdigest()
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("log",type=Path)
    parser.add_argument("--output",type=Path,required=True);parser.add_argument("--adverse",action="store_true")
    args=parser.parse_args();result=reduce_log(args.log,args.adverse)
    args.output.parent.mkdir(parents=True,exist_ok=True);args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:result[k] for k in ("ok","admission_count","paired_case_count","admission_dispositions","physical_execution_disposition","original405_matched_executions")}))


def adverse(refused,prepared,first_pair,entries,report,summaries,pairs,additional=None):
    rejected=[]
    def control(name,value,reader,change):
        changed=copy.deepcopy(value);change(changed)
        try:reader(changed)
        except (ValueError,KeyError,TypeError,IndexError,AssertionError,StopIteration):rejected.append(name)
        else:raise ValueError("Adverse rest census accepted: "+name)
    rr=lambda v:admission(v,entries[refused["case_id"]]);pr=lambda v:admission(v,entries[prepared["case_id"]])
    for name,change in [
        ("unsupported_admitted",lambda v:v["attempt"].update(accepted=True)),
        ("wrong_original_hash",lambda v:v["input"].update(original_fixture_sha256="0"*64)),
        ("changed_refusal_reason",lambda v:v["attempt"].update(reason="Accepted")),
        ("refusal_lost_source_atom",lambda v:v["after"]["inventory"]["coherent_atoms"].pop()),
        ("refusal_moved_actual_source",lambda v:v["after"]["physical"]["pose"].__setitem__(0,999)),
        ("refusal_changed_world_matter",lambda v:v["after"]["inventory"]["world_material_counts"].__setitem__(1,0)),
        ("refusal_advanced_native_tick",lambda v:v["after"].update(tick=2)),
        ("owner_cleanup_failed",lambda v:v["whole_owner_retirement"].update(accepted=False)),
        ("ordinary_capacity_increased",lambda v:v["after"]["status"].update(ordinary_full_body_limit=17)),
        ("uncreated_coordinator_claims_compact",lambda v:v["after"]["status"].update(microfragment_count=1)),
        ("uncreated_coordinator_reports_active",lambda v:v["after"]["status"].update(enabled=True)),
    ]:control(name,refused,rr,change)
    for name,change in [
        ("prepared_copy_claims_material",lambda v:v["attempt"]["capture"].update(owns_material=True)),
        ("prepared_material_debit",lambda v:v["prepared_inventory"]["coherent_atoms"].pop()),
        ("prepared_actual_wrong_mass",lambda v:v["prepared_actual"].update(mass=999)),
        ("cancelled_raw_resource_leaked",lambda v:v.update(prepared_resource_absent=False)),
        ("cancelled_shape_reference_leaked",lambda v:v["after"]["helper"].update(pooled_shape_references=1)),
        ("created_coordinator_capacity_increased",lambda v:v["after"]["status"].update(microfragment_capacity_slots=5)),
        ("created_coordinator_hides_capacity",lambda v:v["after"]["status"].pop("microfragment_capacity_atoms")),
    ]:control(name,prepared,pr,change)
    pair_reader=lambda v:pair(v,entries[first_pair[0]["case_id"]])
    control("missing_representation",first_pair,pair_reader,lambda v:v.pop())
    control("shortened_original_trajectory",first_pair,pair_reader,lambda v:v[0]["rows"].pop())
    control("changed_actual_child_mass",first_pair,pair_reader,lambda v:v[0]["initial"]["physical"].update(mass=999))
    for name,change in [
        ("dropped_original65",lambda v:v.update(attempts=64)),
        ("dropped_prior15",lambda v:v.update(pairs=14)),
        ("invented_original_match",lambda v:v.update(original405_matched_execution_count=1)),
        ("hidden_original_unsupported_id",lambda v:v["original405_admission_matrix"].pop()),
    ]:control(name,report,lambda v:terminal(v,inputs(),summaries,pairs),change)
    if additional is not None:
        ar=lambda v:admission(v,entries[ADDITIONAL_CASE])
        for name,change in [
            ("additional_preflight_omits_contract",lambda v:v.pop("admission_contract")),
            ("additional_preflight_wrong_expectation",lambda v:v.update(candidate_expected_admitted=False)),
            ("additional_preflight_unrelated_identity",lambda v:v.update(case_id=prepared["case_id"])),
            ("additional_preflight_exceeds_shape_limit",lambda v:v["prepared_actual"]["shapes"].append(copy.deepcopy(v["prepared_actual"]["shapes"][0]))),
            ("additional_preflight_cancel_generation",lambda v:v["cancelled"].update(destination_generation="999")),
            ("additional_preflight_cancel_debit",lambda v:v["cancelled"].update(committed_atoms=1)),
            ("additional_preflight_resource_leak",lambda v:v.update(prepared_resource_absent=False)),
        ]:control(name,additional,ar,change)
        for name,change in [
            ("census_contract_omitted",lambda v:v.pop("admission_contract")),
            ("unrelated_census_admission_declared",lambda v:v["admission_contract"]["additional_prepare_cancel_cases"].append(copy.deepcopy(v["admission_contract"]["additional_prepare_cancel_cases"][0]))),
            ("additional_preflight_promoted_to_pair",lambda v:v["admission_contract"]["fixed_paired_case_ids"].append(ADDITIONAL_CASE)),
        ]:control(name,report,lambda v:terminal(v,inputs(),summaries,pairs),change)
    if report.get("admission_contract",{}).get("schema")==CONTRACT_SCHEMA:
        for name,change in [
            ("canonical_cover_policy_changed",lambda v:v["admission_contract"].update(geometry_policy="alternate")),
            ("alternate_geometry_silently_admitted",lambda v:v["admission_contract"].update(candidate_preparations=16,candidate_refusals=49)),
            ("alternate_adverse_case_omitted",lambda v:v["admission_contract"]["unsupported_alternate_cases"].clear()),
            ("historical_extension_evidence_omitted",lambda v:v["admission_contract"].pop("superseded_contract")),
        ]:control(name,report,lambda v:terminal(v,inputs(),summaries,pairs),change)
    return rejected


if __name__=="__main__":main()
