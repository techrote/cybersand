"""Exact mixed inventory and independent nested measured-scope accounting."""
import math
from canonical import digest_value,integer,require
from metrics import timing
from reduce_engine import atoms,reduce_source_partition,reduce_transfer
from reduce_micro_material import inventory

STAGES=("compact_validation_usec","population_before_usec","begin_usec","prepare_usec","advance_usec","complete_native_boundary_usec","population_after_usec")
NESTED=("rapier_space_step_usec","query_flush_usec","pose_publication_usec","native_owner_tick_usec","world_tick_usec","native_motion_usec","motion_publication_usec","command_latency_usec")

def mixed_custody(row):
    initial,final=inventory(row["initial"]),inventory(row["final_inventory"])
    micro,native=row["micro_transfer"],row["native_transfer"]
    source=reduce_source_partition(micro);native_result=reduce_transfer(native)
    require(micro["destination"]=="microfragment" and micro["native_credit"]==micro["held_inventory"]==[] and
            micro["world_identity"]==native["world_identity"] and micro["transaction"]!=native["transaction"],"Measured transfers mix ownership or duplicate custody")
    slot=micro["microfragment"];installed=slot["installation"]
    require(slot["active"] is True and atoms(slot["inventory"])==source["capture"]["atoms"] and
            slot["capacity_slots"] in (1,4) and (slot["capacity_atoms"],slot["capacity_shapes"])==(64,16) and
            installed.get("verified") is True and installed.get("installed") is True and
            digest_value(installed["space_id"])==source["space"] and digest_value(installed["resource_id"])!=source["resource"],"Actual measured compact destination absent")
    require(initial["complete"]==final["complete"] and not initial["micro"] and not initial["held"] and not final["held"] and
            final["micro"]==source["capture"]["atoms"],"Measured complete mixed inventory does not close")
    expected=dict(initial["coherent"]);world=list(initial["native"])
    for transfer in (micro,native):
        for atom in atoms(transfer["capture"]["atoms"]):
            key=(digest_value(transfer["capture"]["source_id"]),atom["source_index"])
            payload=tuple(atom[k]for k in ("material","state_a","state_b","temperature","role","incarnation"))
            require(expected.pop(key,None)==payload,"Measured source debit is duplicated or absent from complete inventory")
            if transfer is native:world[atom["material"]]+=1
    require(expected==final["coherent"] and world==final["native"] and len({key[0]for key in expected})==16,"Retained mixed material partition changed")
    return source,native_result

def reduce_cost_scopes(report):
    require(report.get("ok") is True and report.get("failures")==[],"Actual mixed cost campaign failed")
    cases=[r for r in report["records"]if"rows"in r]
    require(len(cases)==2 and {r["segments"]for r in cases}=={1,4},"Registered mixed segment populations missing")
    results=[]
    for case in cases:
        require(case["full_bodies"]==16 and case["microfragments"]==1 and case["initial_native_claims"]==9,"Measured admitted population changed")
        source,native=mixed_custody(case);segments=case["segments"]
        samples=case["rows"];require(len(samples)==180,"Incomplete measured native intervals")
        previous_native=9;native_loaded=[];micro_loaded=[];all_loaded=[];gaps=[]
        for i,row in enumerate(samples,1):
            require(row.get("accepted") is True and row["segments"]==segments and
                    row["native_tick"]==case["native_tick_before"]+i and row["physics_step"]==case["physics_step_before"]+i*segments,"Measured native/mechanical time differs")
            for key in STAGES+NESTED+("total_owner_sequence_usec","independent_observation_usec"):
                require(type(row[key])in(int,float) and math.isfinite(row[key]) and row[key]>=0,"Invalid measured duration: "+key)
            require(sum(row[k]for k in STAGES)<=row["total_owner_sequence_usec"]+2 and
                    row["rapier_space_step_usec"]+row["query_flush_usec"]+row["pose_publication_usec"]<=row["advance_usec"]+2 and
                    row["native_owner_tick_usec"]<=row["complete_native_boundary_usec"]+2 and row["world_tick_usec"]>0 and
                    row["world_tick_usec"]+row["native_motion_usec"]+row["motion_publication_usec"]<=row["native_owner_tick_usec"]+2,
                    "Nested or disjoint timing scopes are inconsistent")
            active=integer(row["native_motion_active"],"active native claims",0,9)
            backend=integer(row["backend_active_bodies"],"active backend bodies",0,17)
            require(active<=previous_native and type(row["micro_active"])is bool,"Measured active population changed without admission")
            if previous_native>0:native_loaded.append(row)
            if row["micro_active"]:micro_loaded.append(row)
            if previous_native>0 or backend>0:all_loaded.append(row)
            previous_native=active
            gaps.append(max(0,row["total_owner_sequence_usec"]-sum(row[k]for k in STAGES)))
        require(case["native_tick_before"]==source["tick"]==native["native_tick"] and case["final_inventory"]["tick"]==source["tick"]+180,"Measured transfer/continuation frontier differs")
        summaries={key:timing([r[key]for r in samples],"Disjoint owner stage: "+key)for key in STAGES}
        summaries.update({key:timing([r[key]for r in samples],"Nested diagnostic; never sum with containing stage: "+key)for key in NESTED})
        results.append({"case_id":case["case_id"],"segments":segments,"completed_native_intervals":180,"inventory":"PASS_EXACT_PARTITION",
            "full_bodies":16,"compact_owned_atoms":source["count"],"native_owned_atoms":native["atoms"],
            "owner_sequence":timing([r["total_owner_sequence_usec"]for r in samples],"Whole measured owner sequence; observer and rendering excluded"),
            "stages":summaries,"unattributed_owner_gap":timing(gaps,"Timer/loop gap outside measured disjoint stages"),
            "observer":timing([r["independent_observation_usec"]for r in samples],"Independent observation after owner sequence"),
            "native_loaded_intervals":len(native_loaded),"micro_active_at_end_intervals":len(micro_loaded),"any_loaded_intervals":len(all_loaded),
            "native_active_range":[min(r["native_motion_active"]for r in samples),max(r["native_motion_active"]for r in samples)],
            "backend_active_range":[min(r["backend_active_bodies"]for r in samples),max(r["backend_active_bodies"]for r in samples)],
            "native_loaded_owner":timing([r["total_owner_sequence_usec"]for r in native_loaded],"Whole owner with positive native motion population at entry")if native_loaded else None,
            "compact_admission_usec":case["micro_admission_usec"],"native_admission_usec":case["native_admission_usec"]})
    return {"schema":"cybersand.m5.cost-scope-reduction.v1","ok":True,"records":results,"nested_scope_validation_tolerance_usec":2,
            "queue_wait":"NOT_MEASURED_NO_CROSS_THREAD_QUEUE_IN_THIS_CONTROL","rendering":"NOT_MEASURED",
            "allocation_and_process_rss":"NOT_MEASURED","production_throughput":"NOT_ESTABLISHED",
            "source_runtime_custody":"Requires external exact-source manifests","disposition":"EXPERIMENTAL_DRAFT_HOLD"}
