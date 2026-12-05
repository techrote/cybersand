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
    return {"schema":"cybersand.m5.original-compact-rest-inputs.v1","original_case_count":405,
            "original_matched_executions":0,"original_fixture_generator_blob":original["original_fixture_generator_blob"],
            "common_registry_sha256":original["common_registry_sha256"],"original405_admission_matrix":original["original405_admission_matrix"],
            "selection":"All65 original rest IDs without obstructed destination; actual compact attempt for every ID, fixed15 already admitted pairs refreshed",
            "scope":"ADMISSION_CENSUS_AND_PARTIAL_COMPARISON; original405 remain NOT_RUN; no general motion tolerance",
            "cases":cases,"expected_preparations":15,"expected_refusals":50,
            "selection_counts":{key:dict(Counter(e["input"][key] for e in cases)) for key in
                                ("material","terrain","occupied_cells","native_workers","segments_per_interval")}}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--output",type=Path,required=True)
    args=p.parse_args();args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(inputs(),indent=2,sort_keys=True)+"\n")


if __name__=="__main__":main()
