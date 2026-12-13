#!/usr/bin/env python3
"""Copy selected original fixture objects verbatim for explicit partial execution."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
from common_register import FIXTURE, register

SELECTED = ("M5-v1-0006-1-single-43-rest", "M5-v1-0051-4-compact-43-rest", "M5-v1-0126-8-splinter-43-rest")

def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()

def subset():
    original = register()
    spec = importlib.util.spec_from_file_location("m5_original_subset", FIXTURE)
    module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
    cases = list(module.cases())
    fixtures = {x["case_id"]: x for x in cases}
    identities = {x["case_id"]: x["fixture_sha256"] for x in original["cases"]}
    result = []
    for case_id in SELECTED:
        fixture = fixtures[case_id]
        digest = hashlib.sha256(canonical(fixture)).hexdigest()
        if digest != identities[case_id]: raise ValueError("Original fixture identity changed")
        result.append({"fixture_sha256": digest, "fixture": fixture})
    return {"schema": "cybersand.m5.common-subset.v1", "fixture_generator_blob": original["fixture_generator_blob"],
            "common_registry_sha256": hashlib.sha256(canonical({"schema": "cybersand.m5.fixture.v1", "cases": cases})).hexdigest(),
            "common_registry_digest_scheme": "sha256 of original fixture.v1 canonical sorted compact UTF-8 JSON",
            "selection_scope": "PARTIAL_COMPARISON", "matched_execution_authorized": False, "cases": result}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(); args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(subset(), indent=2, sort_keys=True)+"\n", encoding="utf-8")

if __name__ == "__main__": main()
