"""All admitted original rest identities for an explicit full/native comparison.

No original fixture is edited. Native q256 gravity and independent per-cell
motion are recorded as representation differences, never tuned to the solver.
"""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import importlib.util
import json
from pathlib import Path
from common_register import FIXTURE, register
from common_subset import canonical


def inputs():
    registry = register()
    spec = importlib.util.spec_from_file_location("m5_original_native", FIXTURE)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    originals = list(module.cases())
    hashes = {row["case_id"]: row["fixture_sha256"] for row in registry["cases"]}
    cases, matrix = [], []
    for fixture in originals:
        digest = hashlib.sha256(canonical(fixture)).hexdigest()
        if digest != hashes[fixture["case_id"]]:
            raise ValueError("Original native fixture identity changed")
        reasons = []
        if fixture["motion"] != "rest":
            reasons.append("This cohort preserves the original zero-motion release; moving input requires an independently observed exact-grid source.")
        if fixture["terrain"] == "obstructed_destination":
            reasons.append("The fixed obstruction must be introduced after exact source debit by a separately admitted custody protocol.")
        deviations = [
            "Actual Registry fragmentation retains an additional 93-cell parent in the same space.",
            "Actual World authoring follows completed tick 1; original incarnation/birth/due are not manufactured.",
            "Native padded source storage differs from original component storage; exact occupied authored coordinates are retained.",
            "Native debris keeps its existing q256 gravity 9 per native interval (126.5625 cells/s^2), while the prescribed full-body gravity stays 60 cells/s^2.",
            "Native debris consists of independent material cells with per-cell contact/deposition; no rigid orientation or moment-of-inertia equivalence is asserted.",
        ]
        if fixture["terrain"] == "granular":
            deviations.append("The real initial native tick advances the original authored Sand bed before ownership admission; both actual preparations observe it.")
        matrix.append({"case_id": fixture["case_id"], "fixture_sha256": digest,
                       "matched_status": "NOT_RUN", "full_native_partial_selected": not reasons,
                       "not_selected_reasons": reasons,
                       "actual_preparation_deviations": deviations})
        if reasons:
            continue
        actual = {
            "case_id": fixture["case_id"], "occupied_cells": fixture["occupied_cells"],
            "shape": fixture["shape"], "cells": [[a["x"], a["y"]] for a in fixture["cells"]],
            "material": fixture["material_id"], "world_region": fixture["world_region"],
            "storage_origin": fixture["storage_origin"], "retained_rect": [40, 32, 10, 8],
            "bridge_rect": [50, 32, 14, 1], "cut_world_at_authoring": [63, 32],
            "terrain": fixture["terrain"], "terrain_regions": fixture["terrain_regions"],
            "gravity_cells_s2": fixture["gravity_cells_s2"][1],
            "native_q256_gravity_per_interval": 9, "native_q256_position_scale": 256,
            "native_workers": fixture["native_workers"],
            "segments_per_interval": fixture["segments_per_interval"],
            "native_intervals": fixture["native_intervals"],
            "launch_linear": fixture["parent_velocity_cells_s"], "launch_angular": 0,
            "launch_intervals": 0, "launch_segments": 0, "retained_source_cells": 93,
            "original_reference_ids": [fixture["case_id"]], "original_matched_execution": False,
            "mass_policy": fixture["mass_policy"], "original_fixture_sha256": digest,
            "original_fixture_json": canonical(fixture).decode("utf-8"),
            "original_input_deviations": deviations,
        }
        cases.append({"input_sha256": hashlib.sha256(canonical(actual)).hexdigest(), "input": actual})
    if len(cases) != 65 or sum(entry["input"]["terrain"] == "granular" for entry in cases) != 16:
        raise ValueError("Frozen original full/native selection changed")
    return {"schema": "cybersand.m5.original-native-partial-inputs.v1",
            "original_fixture_generator_blob": registry["fixture_generator_blob"],
            "common_registry_sha256": hashlib.sha256(canonical({"schema": "cybersand.m5.fixture.v1", "cases": originals})).hexdigest(),
            "original_case_count": 405, "original_matched_executions": 0,
            "selection": "All 65 original rest identities without obstructed destination; no material, geometry or granular-bed cherry-picking",
            "scope": "PARTIAL_COMPARISON; physically distinct gravity/contact laws; no equivalence tolerance",
            "cases": cases, "original405_admission_matrix": matrix,
            "selection_counts": {key: dict(Counter(entry["input"][key] for entry in cases))
                                 for key in ("material", "terrain", "occupied_cells", "native_workers", "segments_per_interval")}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(inputs(), indent=2, sort_keys=True) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
