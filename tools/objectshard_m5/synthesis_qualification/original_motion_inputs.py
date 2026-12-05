"""Bounded actual moving comparisons selected from all frozen 405 identities.

Original fixture objects and hashes remain intact. These inputs describe actual
additional-source preparation, not an exact original execution.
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


def row_run_rectangles(cells):
    """Independent exact row-run cover, merging identical consecutive runs."""
    rows = {}
    for atom in cells:
        rows.setdefault(atom["y"], []).append(atom["x"])
    rectangles, previous, previous_y = [], {}, None
    for y, values in sorted(rows.items()):
        xs = sorted(values)
        runs = []
        begin = end = xs[0]
        for x in xs[1:]:
            if x == end + 1:
                end = x
            else:
                runs.append((begin, end - begin + 1))
                begin = end = x
        runs.append((begin, end - begin + 1))
        current = {}
        for x, width in runs:
            key = x, width
            if previous_y is not None and y == previous_y + 1 and key in previous:
                index = previous[key]
                rectangles[index][3] += 1
            else:
                index = len(rectangles)
                rectangles.append([x, y, width, 1])
            current[key] = index
        previous, previous_y = current, y
    return rectangles


def inputs():
    registry = register()
    spec = importlib.util.spec_from_file_location("m5_original_motion", FIXTURE)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    originals = list(module.cases())
    hashes = {row["case_id"]: row["fixture_sha256"] for row in registry["cases"]}
    cases, matrix = [], []
    for fixture in originals:
        fixture_hash = hashlib.sha256(canonical(fixture)).hexdigest()
        if fixture_hash != hashes[fixture["case_id"]]:
            raise ValueError("Original fixture identity changed")
        rectangles = row_run_rectangles(fixture["cells"])
        unsupported = []
        if fixture["material_id"] != 43:
            unsupported.append("current compact destination admits ambient RedBrick only")
        if fixture["terrain"] not in ("floor", "wall", "steps"):
            unsupported.append("current compact continuation is restricted to admitted dry hard terrain")
        if len(rectangles) > 16:
            unsupported.append("exact row-run cover exceeds the existing 16-rectangle compact slot")
        deviations = [
            "Actual Registry fragmentation leaves an additional retained 93-cell parent in the same space.",
            "Actual World authoring follows completed tick 1; original incarnation/birth/due are not manufactured.",
            "Native padded source storage differs from original component storage; exact occupied authored coordinates are retained.",
        ]
        if fixture["motion"] != "rest":
            deviations.append("An actual no-gravity four-segment launch consumes one native interval before the cut; original initial position/orientation are not reset.")
        if fixture["motion"] == "parent_rotation":
            deviations.append("Original parent COM and angle 0.35 are not the actual additional-source COM and completed launch angle; inherited point velocity is independently observed.")
        matrix.append({"case_id": fixture["case_id"], "fixture_sha256": fixture_hash,
                       "matched_status": "NOT_RUN", "exact_original_input_admitted": False,
                       "geometry_rectangles": len(rectangles), "compact_domain_unsupported": unsupported,
                       "actual_preparation_deviations": deviations,
                       "moving_partial_selected": not unsupported and fixture["motion"] != "rest",
                       "prior_rest_partial_selection": not unsupported and fixture["motion"] == "rest"})
        if unsupported or fixture["motion"] == "rest":
            continue
        actual = {
            "case_id": fixture["case_id"], "occupied_cells": fixture["occupied_cells"],
            "shape": fixture["shape"], "cells": [[a["x"], a["y"]] for a in fixture["cells"]],
            "material": 43, "world_region": fixture["world_region"],
            "storage_origin": fixture["storage_origin"], "retained_rect": [40, 32, 10, 8],
            "bridge_rect": [50, 32, 14, 1], "cut_world_at_authoring": [63, 32],
            "terrain": fixture["terrain"], "terrain_regions": fixture["terrain_regions"],
            "gravity_cells_s2": fixture["gravity_cells_s2"][1], "native_workers": fixture["native_workers"],
            "segments_per_interval": fixture["segments_per_interval"], "native_intervals": fixture["native_intervals"],
            "launch_linear": fixture["parent_velocity_cells_s"], "launch_angular": fixture["parent_omega_rad_s"],
            "launch_intervals": 1, "launch_segments": 4, "retained_source_cells": 93,
            "original_reference_ids": [fixture["case_id"]], "original_matched_execution": False,
            "mass_policy": fixture["mass_policy"], "original_fixture_sha256": fixture_hash,
            # Preserve the exact original decimal serialization as opaque text.
            # Godot JSON numeric round trips can change a computed double by
            # one ULP; a fixture hash must never authenticate altered metadata.
            "original_fixture_json": canonical(fixture).decode("utf-8"), "original_input_deviations": deviations,
            "required_native_contact_samples": 0,
        }
        cases.append({"input_sha256": hashlib.sha256(canonical(actual)).hexdigest(), "input": actual})
    if len(cases) != 60 or sum(row["prior_rest_partial_selection"] for row in matrix) != 15:
        raise ValueError("Frozen original moving/rest selection changed")
    return {"schema": "cybersand.m5.original-motion-partial-inputs.v1",
            "original_fixture_generator_blob": registry["fixture_generator_blob"],
            "common_registry_sha256": hashlib.sha256(canonical({"schema": "cybersand.m5.fixture.v1", "cases": originals})).hexdigest(),
            "original_case_count": 405, "original_matched_executions": 0,
            "selection": "all 60 nonrest RedBrick original identities with dry hard terrain and current exact compact geometry capacity",
            "scope": "PARTIAL_COMPARISON; no general representation-equivalence tolerance",
            "cases": cases, "original405_admission_matrix": matrix,
            "selection_counts": {key: dict(Counter(json.loads(entry["input"]["original_fixture_json"])[key] for entry in cases))
                                 for key in ("motion", "occupied_cells", "native_workers", "segments_per_interval")}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(inputs(), indent=2, sort_keys=True) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
