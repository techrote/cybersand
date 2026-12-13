#!/usr/bin/env python3
"""Authenticated successor selection; original 405 inputs remain unchanged."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

from common_register import FIXTURE, register
from common_subset import canonical


def subset():
    original = register()
    specification = importlib.util.spec_from_file_location("m5_original_renaissance", FIXTURE)
    module = importlib.util.module_from_spec(specification)
    specification.loader.exec_module(module)
    cases = list(module.cases())
    identities = {case["case_id"]: case["fixture_sha256"] for case in original["cases"]}
    selected = [case for case in cases if case["material_id"] == 43 and case["motion"] == "rest"
                and case["terrain"] in ("floor", "wall", "steps")
                and not (case["shape"] == "irregular" and case["occupied_cells"] > 17)]
    if len(selected) != 15:
        raise ValueError("Original Renaissance selection identity changed")
    result = []
    for fixture in selected:
        digest = hashlib.sha256(canonical(fixture)).hexdigest()
        if digest != identities[fixture["case_id"]]:
            raise ValueError("Original fixture identity changed")
        result.append({"fixture_sha256": digest, "fixture": fixture})
    return {"schema": "cybersand.m5.common-renaissance-subset.v1",
            "fixture_generator_blob": original["fixture_generator_blob"],
            "common_registry_sha256": hashlib.sha256(canonical({"schema": "cybersand.m5.fixture.v1", "cases": cases})).hexdigest(),
            "common_registry_digest_scheme": "sha256 of original fixture.v1 canonical sorted compact UTF-8 JSON",
            "selection_scope": "PARTIAL_COMPARISON", "matched_execution_authorized": False,
            "additional_retained_source_cells": 93, "cases": result}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(subset(), indent=2, sort_keys=True) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
