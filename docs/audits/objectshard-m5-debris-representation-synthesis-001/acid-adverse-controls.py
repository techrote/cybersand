#!/usr/bin/env python3
"""Reproduce the 22 original and 13 independent Acid evidence-control classes.

Input is an actual M5_ACID_SEVERANCE_RESULT log, never a synthetic positive
fixture. This changes detached evidence copies only. It does not inject runtime
faults, execute a World or broaden the registered chemistry domain.
"""
from pathlib import Path
import argparse
import copy
import hashlib
import json
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/objectshard_m5/synthesis_qualification"))
from reduce_acid_severance import reduce_acid_severance


def replace(value, path, replacement):
    target = value
    for key in path[:-1]:
        target = target[key]
    target[path[-1]] = replacement


def increment(value, path, change=1):
    target = value
    for key in path[:-1]:
        target = target[key]
    old = target[path[-1]]
    new = int(old)+change
    target[path[-1]] = str(new) if isinstance(old,str) else new


def controls():
    result = []
    def set_to(name,path,value):
        result.append((name,lambda report,p=path,v=value:replace(report,p,v)))
    def add(name,path,value=1):
        result.append((name,lambda report,p=path,v=value:increment(report,p,v)))
    r = ["records",0]
    sample = r+["retirement","samples",0]
    set_to("unregistered_chemistry_schema",["chemistry_schema"],"unregistered")
    set_to("authored_structural_cut",r+["authored_accounting","authored_destroyed",43],1)
    set_to("unregistered_second_brick_sink",r+["after_accounting","destroyed",43],2)
    set_to("acid_strength_outside_registered_domain",r+["acid_before","inspection","state_a"],23)
    set_to("source_not_protected_before_acid",r+["bridge_before","rigid_body_id"],0)
    set_to("source_still_connected",r+["after_source","islands"],1)
    set_to("source_physical_shadow_space",r+["physical_after_chemistry","space_id"],"99999")
    set_to("source_phantom_collision",r+["physical_after_chemistry","shapes",0,"rectangle",2],7)
    set_to("held_material_state_loss",r+["held_inventory","held_atoms",0,"temperature"],201)
    set_to("native_placement_payload_loss",r+["transfer","native_credit",0,"material"],7)
    result.append(("duplicate_native_claim_readback",lambda d:replace(d,sample+["actual_motion",1,"serial"],
                   d["records"][0]["retirement"]["samples"][0]["actual_motion"][0]["serial"])))
    set_to("live_claim_has_no_native_material",sample+["actual_motion",0,"stored_material"],0)
    set_to("loaded_complete_census_loss",sample+["material_counts",43],302)
    set_to("independent_second_native_tick",sample+["interval","native_tick"],10)
    set_to("incomplete_physical_duration",sample+["interval","consumed_delta"],0.0)
    set_to("unaccounted_momentum",sample+["status","debris","launch_y"],1)
    set_to("second_release_before_prior_deposition",["records",1,"entry_tick"],117)
    set_to("second_case_reuses_parent",["records",1,"source_id"],"1")
    result.append(("second_case_loses_prior_deposit",lambda d:d["records"][1]["preserved_previous_deposits"].pop()))
    set_to("settled_native_state_changed",["records",1,"deposited_cells",0,"inspection","state_b"],1)
    set_to("final_unaccounted_material",["final_inventory","complete_material_counts",7],1)
    result.append(("missing_actual_sixteenth_body",lambda d:d["physical_full_roster"].pop()))
    # The independently reviewed classes use explicit deterministic values here.
    # Initial 22 and review 13 result logs remain separately preserved in audit.
    set_to("accounting_bool",r+["before_accounting","created",0],False)
    set_to("accounting_negative",r+["before_accounting","created",0],-1)
    set_to("accounting_fractional",r+["before_accounting","created",0],0.5)
    set_to("accounting_outside_exact_json_range",r+["before_accounting","created",0],1 << 53)
    set_to("accounting_scalar_bool",r+["before_accounting","accepted_exposures"],False)
    add("different_source_instance",r+["physical_after_chemistry","instance_id"])
    add("source_snapshot_lineage",r+["before_source","incarnations",10])
    add("post_source_snapshot_lineage",r+["after_source","incarnations",10])
    add("source_session",r+["after_source","session"])
    add("source_material_revision",r+["after_source","material_revision"])
    add("lost_source_frontier",r+["after_source","pose_serial"],-4)
    add("repeated_motion_interval",sample+["status","debris","intervals"],-1)
    add("wrong_kernel_opportunity",r+["opportunity_tick"])
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("actual_log",type=Path)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    raw=args.actual_log.read_bytes()
    prefix="M5_ACID_SEVERANCE_RESULT "
    terminals=[json.loads(line[len(prefix):]) for line in raw.decode("utf-8").splitlines() if line.startswith(prefix)]
    assert len(terminals)==1,"Expected one actual terminal"
    baseline=terminals[0]
    assert reduce_acid_severance(baseline)["ok"],"Unmodified actual evidence must first pass"
    rows=[]
    for name,mutation in controls():
        candidate=copy.deepcopy(baseline)
        mutation(candidate)
        try:
            reduce_acid_severance(candidate)
        except (ValueError,AssertionError,KeyError,TypeError) as error:
            rows.append({"id":name,"refused":True,"reason":str(error)})
        else:
            rows.append({"id":name,"refused":False})
    result={"schema":"cybersand.m5.acid-adverse-reproduction.v1","ok":all(x["refused"] for x in rows),
            "actual_log_sha256":hashlib.sha256(raw).hexdigest(),"baseline_pass":True,
            "reducer_sha256":hashlib.sha256((ROOT/"tools/objectshard_m5/synthesis_qualification/reduce_acid_severance.py").read_bytes()).hexdigest(),
            "control_source_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "controls":rows,"original_control_classes":22,"independent_review_classes":13,
            "scope":"Detached evidence mutations only; not actual runtime fault injection"}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print(json.dumps({"ok":result["ok"],"controls":len(rows)}))
    raise SystemExit(0 if result["ok"] else 1)


if __name__=="__main__":
    main()
