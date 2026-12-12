"""All 65 original rest identities: actual compact-domain census, fixed 15 pairs.

The original generator and every original input/hash remain untouched. This is
additional-source partial preparation, never a newly admitted original match.
"""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
from common_subset import canonical
from original_native_inputs import inputs as native_inputs
from original_motion_inputs import row_run_rectangles

HISTORICAL_CONTRACT_SCHEMA="cybersand.m5.original-compact-rest-admission-contract.v2"
CONTRACT_SCHEMA="cybersand.m5.original-compact-rest-admission-contract.v3"
ADDITIONAL_CASE="M5-v1-0336-32-irregular-43-rest"


def historical_admission_contract(cases):
    """Version only the new cover's preflight result; keep all old input bytes."""
    selected=next(e for e in cases if e["input"]["case_id"]==ADDITIONAL_CASE)
    spec=selected["input"];fixture=json.loads(spec["original_fixture_json"])
    old=row_run_rectangles(fixture["cells"])
    transpose=row_run_rectangles([{**a,"x":a["y"],"y":a["x"]} for a in fixture["cells"]])
    alternate=[[y,x,h,w] for x,y,w,h in transpose]
    covered=[(x+dx,y+dy) for x,y,w,h in alternate for dx in range(w) for dy in range(h)]
    original=[(a["x"],a["y"]) for a in fixture["cells"]]
    if (spec["compact_expected_admitted"] or spec["material"]!=43 or spec["terrain"]!="steps" or
        fixture["motion"]!="rest" or len(old)!=17 or len(alternate)!=16 or len(original)!=32 or
        sorted(covered)!=sorted(original) or len(set(covered))!=32):
        raise ValueError("Single declared rest-cover extension changed")
    paired=[e["input"]["case_id"] for e in cases if e["input"]["compact_expected_admitted"]]
    return {"schema":HISTORICAL_CONTRACT_SCHEMA,"native_cover_source":"6b1da6b4509fdf771a71c4c4fa49af4393daa315",
        "scope":"One additional prepare/cancel preflight; no additional paired trajectory or exact original match",
        "fixed_paired_case_ids":paired,"legacy_preparations":15,"legacy_refusals":50,
        "candidate_preparations":16,"candidate_refusals":49,
        "additional_prepare_cancel_cases":[{"case_id":ADDITIONAL_CASE,"input_sha256":selected["input_sha256"],
            "original_fixture_sha256":spec["original_fixture_sha256"],"historical_expected_admitted":False,
            "candidate_expected_admitted":True,"original_row_run_rectangles":old,"alternate_rectangles":alternate}]}


def admission_contract(cases):
    """Canonical contact geometry retained since beb6a3639; no widened slot."""
    historical=historical_admission_contract(cases)
    alternate=dict(historical["additional_prepare_cancel_cases"][0])
    alternate.update(candidate_expected_admitted=False,expected_reason="Capacity")
    return {"schema":CONTRACT_SCHEMA,
        "native_cover_source":"beb6a3639f52d62a3e0818c5b0500c659410a763",
        "scope":"All65 original preflights and fixed15 pairs; alternate geometry is diagnostic only",
        "geometry_policy":"canonical_row_runs_only",
        "fixed_paired_case_ids":historical["fixed_paired_case_ids"],
        "legacy_preparations":15,"legacy_refusals":50,
        "candidate_preparations":15,"candidate_refusals":50,
        "additional_prepare_cancel_cases":[],"unsupported_alternate_cases":[alternate],
        "superseded_contract":historical}


def inputs():
    original=native_inputs();cases=[]
    for entry in original["cases"]:
        spec=dict(entry["input"]);fixture=json.loads(spec["original_fixture_json"])
        rectangles=row_run_rectangles(fixture["cells"]);reasons=[]
        if spec["material"]!=43:reasons.append("ambient RedBrick compact material domain")
        if spec["terrain"]=="granular":reasons.append("global dry compact domain excludes native Sand")
        if len(rectangles)>16:reasons.append("existing sixteen-rectangle compact slot")
        spec.pop("native_q256_gravity_per_interval");spec.pop("native_q256_position_scale")
        spec["original_input_deviations"]=spec["original_input_deviations"][:3]+([
            "Actual initial native tick advances the authored Sand bed before compact admission is attempted."
        ] if spec["terrain"]=="granular" else [])
        spec["required_native_contact_samples"]=0
        spec["compact_expected_admitted"]=not reasons
        spec["compact_domain_reasons"]=reasons
        spec["exact_row_run_rectangles"]=rectangles
        cases.append({"input":spec,"input_sha256":hashlib.sha256(canonical(spec)).hexdigest()})
    admitted=[entry for entry in cases if entry["input"]["compact_expected_admitted"]]
    previous=json.loads((Path(__file__).resolve().parents[3]/"godot/tests/fixtures/object_shard_m5_common_renaissance.json").read_text())
    if len(cases)!=65 or len(admitted)!=15 or {e["input"]["case_id"] for e in admitted}!={e["fixture"]["case_id"] for e in previous["cases"]}:
        raise ValueError("Original65/retained15 compact population changed")
    return {"schema":"cybersand.m5.original-compact-rest-inputs.v2","original_case_count":405,
            "original_matched_executions":0,"original_fixture_generator_blob":original["original_fixture_generator_blob"],
            "common_registry_sha256":original["common_registry_sha256"],"original405_admission_matrix":original["original405_admission_matrix"],
            "selection":"All65 original rest IDs without obstructed destination; actual compact attempt for every ID, fixed15 already admitted pairs refreshed",
            "scope":"ADMISSION_CENSUS_AND_PARTIAL_COMPARISON; original405 remain NOT_RUN; no general motion tolerance",
            "cases":cases,"expected_preparations":15,"expected_refusals":50,
            "admission_contract":admission_contract(cases),
            "selection_counts":{key:dict(Counter(e["input"][key] for e in cases)) for key in
                                ("material","terrain","occupied_cells","native_workers","segments_per_interval")}}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--output",type=Path,required=True)
    args=p.parse_args();args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(inputs(),indent=2,sort_keys=True)+"\n")


if __name__=="__main__":main()
