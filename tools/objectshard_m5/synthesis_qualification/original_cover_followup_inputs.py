"""Predeclared supplementary original-ID executions for the alternate compact cover.

The original 405 identities and existing 60-moving/65-rest programmes are intact.
These retain the existing partial preparation; none is an exact original execution.
"""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
from common_register import FIXTURE, register
from common_subset import canonical
from original_motion_inputs import inputs as original_motion_inputs, row_run_rectangles

CASES = ("M5-v1-0339-32-irregular-43-parent_translation", "M5-v1-0340-32-irregular-43-parent_rotation")
REFUSALS = ("M5-v1-0397-64-irregular-43-falling", "M5-v1-0398-64-irregular-43-horizontal", "M5-v1-0399-64-irregular-43-parent_translation")


def entry(fixture, matrix):
    identifier = fixture["case_id"]
    original = matrix[identifier]
    actual = {
        "case_id": identifier, "occupied_cells": fixture["occupied_cells"], "shape": fixture["shape"],
        "cells": [[a["x"], a["y"]] for a in fixture["cells"]], "material": 43,
        "world_region": fixture["world_region"], "storage_origin": fixture["storage_origin"],
        "retained_rect": [40,32,10,8], "bridge_rect": [50,32,14,1], "cut_world_at_authoring": [63,32],
        "terrain": fixture["terrain"], "terrain_regions": fixture["terrain_regions"],
        "gravity_cells_s2": fixture["gravity_cells_s2"][1], "native_workers": fixture["native_workers"],
        "segments_per_interval": fixture["segments_per_interval"], "native_intervals": fixture["native_intervals"],
        "launch_linear": fixture["parent_velocity_cells_s"], "launch_angular": fixture["parent_omega_rad_s"],
        "launch_intervals": 1, "launch_segments": 4, "retained_source_cells": 93,
        "original_reference_ids": [identifier], "original_matched_execution": False,
        "mass_policy": fixture["mass_policy"], "original_fixture_sha256": original["fixture_sha256"],
        "original_fixture_json": canonical(fixture).decode(),
        "original_input_deviations": original["actual_preparation_deviations"], "required_native_contact_samples": 0,
    }
    old = row_run_rectangles(fixture["cells"])
    transposed = row_run_rectangles([{**a,"x":a["y"],"y":a["x"]} for a in fixture["cells"]])
    alternate = [[y,x,h,w] for x,y,w,h in transposed]
    exact = sorted((x+dx,y+dy) for x,y,w,h in alternate for dx in range(w) for dy in range(h))
    if exact != sorted((a["x"],a["y"]) for a in fixture["cells"]) or len(set(exact)) != len(exact):
        raise ValueError("Alternate rectangles changed the exact original cells")
    if hashlib.sha256(canonical(fixture)).hexdigest() != original["fixture_sha256"]:
        raise ValueError("Original fixture changed")
    return {"input_sha256":hashlib.sha256(canonical(actual)).hexdigest(), "input":actual,
            "original_row_run_rectangles":old, "transposed_rectangles":alternate}


def inputs():
    original = original_motion_inputs()
    matrix = {r["case_id"]:r for r in original["original405_admission_matrix"]}
    spec = importlib.util.spec_from_file_location("original_cover_fixture",FIXTURE)
    module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
    fixtures = {r["case_id"]:r for r in module.cases()}
    selected = [entry(fixtures[k],matrix) for k in CASES]
    refused = [entry(fixtures[k],matrix) for k in REFUSALS]
    if (len(fixtures)!=405 or len(original["cases"])!=60 or
        any(len(r["original_row_run_rectangles"])!=17 or len(r["transposed_rectangles"])!=16 for r in selected) or
        any(len(r["original_row_run_rectangles"])!=33 or len(r["transposed_rectangles"])!=32 for r in refused)):
        raise ValueError("Predeclared original geometry population changed")
    return {"schema":"cybersand.m5.original-cover-followup-inputs.v1", "original_case_count":405,
            "original_matched_executions":0, "existing_original_moving_partial_ids":60,
            "original_fixture_generator_blob":register()["fixture_generator_blob"],
            "common_registry_sha256":original["common_registry_sha256"],
            "scope":"NEW_ENGINEERING_PARTIAL_COMPARISON; no general physical equivalence tolerance",
            "cases":selected, "capacity_refusals":refused}


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args();args.output.write_text(json.dumps(inputs(),sort_keys=True,indent=2)+"\n")
