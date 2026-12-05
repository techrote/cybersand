#!/usr/bin/env python3
"""Numeric reduction of derived compact-mechanics controls, never G5 admission."""
import argparse
import json
import math
from pathlib import Path
from canonical import require, digest_value, integer
from reduce_engine import close, grid_integer, vector, quantiles


def measured(values, scope):
    result = quantiles(values)
    result["scope"] = scope
    return result


def reduce_control(report, allow_legacy_marker=False):
    require(report.get("status") == "PASS" and report.get("failures") == [],
            "Control did not pass its actual execution assertions")
    legacy = "ok" not in report
    require(report.get("ok") is True or (legacy and allow_legacy_marker),
            "Missing successful Boolean marker")
    require(report.get("G5") == "NOT_RUN" and report.get("authoritative_microfragment_cells") == 0,
            "Derived controls cannot establish material admission")
    expected, actual = report["installation_expected"], report["installation_actual"]
    flat = expected["occupied"]
    require(isinstance(flat, list) and len(flat) > 0 and len(flat) % 2 == 0,
            "Missing exact occupied geometry")
    points = {(grid_integer(flat[i], "occupied x"), grid_integer(flat[i+1], "occupied y"))
              for i in range(0, len(flat), 2)}
    require(len(points)*2 == len(flat), "Duplicate occupied cell")
    mass = len(points)
    x = sum(px+.5 for px, _ in points)/mass
    y = sum(py+.5 for _, py in points)/mass
    inertia = sum((px+.5-x)**2 + (py+.5-y)**2 + 1/6 for px, py in points)
    for record in (expected, actual):
        close(record["mass"], mass, "compact occupied mass")
        close(record["inertia"], inertia, "compact occupied inertia")
        for got, want in zip(vector(record["com"], 2, "compact COM"), (x, y)):
            close(got, want, "compact occupied COM")
    require(actual.get("direct_state_available") is True and
            digest_value(actual["resource_id"]) > 0 and digest_value(actual["space_id"]) > 0,
            "Actual compact physical resource missing")
    close(actual["effective_inverse_mass"], 1/mass, "effective inverse mass")
    close(actual["effective_inverse_inertia"], 1/inertia, "effective inverse inertia")
    for got, want in zip(vector(actual["effective_local_com"], 2, "effective COM"), (x, y)):
        close(got, want, "effective COM")
    for key in ("pose", "velocity"):
        for got, want in zip(vector(actual[key], 3, key), vector(expected[key], 3, key)):
            close(got, want, key)
    covered = set()
    for shape in actual["shapes"]:
        require(digest_value(shape["resource_id"]) > 0, "Missing installed shape RID")
        half_x, half_y = vector(shape["half_extents"], 2, "shape half extents")
        a, b, c, d, tx, ty = vector(shape["transform"], 6, "shape transform")
        for got, want in zip((a, b, c, d), (1, 0, 0, 1)):
            close(got, want, "axis-aligned exact occupied rectangle basis")
        rx, ry = grid_integer(tx-half_x, "shape x"), grid_integer(ty-half_y, "shape y")
        width, height = grid_integer(2*half_x, "shape width"), grid_integer(2*half_y, "shape height")
        require(width > 0 and height > 0 and width*height <= 16384, "Invalid compact rectangle")
        cells = {(rx+dx, ry+dy) for dy in range(height) for dx in range(width)}
        require(not cells.intersection(covered), "Overlapping compact collision geometry")
        covered.update(cells)
    require(covered == points, "Missing or phantom compact collision cells")
    result = {"case_id": report["case_id"], "geometry_mass_pose_readback": "PASS",
              "occupied_cells": mass, "installed_shapes": len(actual["shapes"]),
              "mass": mass, "com": [x, y], "expected_inertia": inertia,
              "actual_inertia": actual["inertia"], "inertia_residual": actual["inertia"]-inertia,
              "resource_id": str(actual["resource_id"]), "space_id": str(actual["space_id"]),
              "actual_assertion_checks": report["checks"], "legacy_marker_missing_ok": legacy,
              "authoritative_microfragment_cells": 0, "G5": "NOT_RUN",
              "contact_scope": "Actual control assertions; contact trajectory not independently replayed",
              "scope": "Derived mechanical resources only; no native debit or credit"}
    if "native_semantic_intervals" in report:
        require(report["native_semantic_intervals"] == 0, "Raw control invented native time")
        require(report["actual_body_contact"] is True and report["actual_terrain_contact"] is True and
                report["actual_translation"] is True, "Raw physical behavior missing")
        completed = integer(report["completed_steps"], "completed mechanical steps", 1, 1000000)
        population = integer(report["raw_population"], "raw fragment population", 1, 256)
        active = report["active_counts"]
        require(isinstance(active, list) and len(active) == completed and
                all(type(v) is int and 0 <= v <= population for v in active), "Invalid sampled active population")
        require(all(len(report[k]) == completed for k in ("step_usec", "preflight_usec", "observation_usec")),
                "Mechanical timing samples differ from completed steps")
        loaded = [value for value, count in zip(report["step_usec"], active) if count > 0]
        result.update(native_intervals=0, completed_mechanical_steps=completed,
                      cumulative_contact_samples=report["cumulative_contact_samples"],
                      raw_population=population, observed_active_min=min(active), observed_active_max=max(active),
                      loaded_intervals_at_end_observation=len(loaded),
                      mechanical_step_timing=measured(report["step_usec"], "selected-owner mechanical step; no native World or presentation"),
                      loaded_mechanical_step_timing=measured(loaded, "mechanical step where completed observation still had active resources") if loaded else None,
                      preflight_timing=measured(report["preflight_usec"], "mechanical preflight only; distinct from step and observation"),
                      observation_timing=measured(report["observation_usec"], "detached mechanical observation only; no presentation"))
    else:
        require(report["actual_full_body_contact"] is True and report["actual_native_terrain_contact"] is True and
                report["translation_observed"] is True, "Same-space physical behavior missing")
        result.update(completed_native_intervals=report["completed_intervals"],
                      completed_mechanical_segments=report["diagnostics"]["physics_step"],
                      whole_owner_timing=measured(report["interval_usec"], "whole native/mechanical owner interval; presentation excluded"),
                      loaded_interval_population="NOT_EXPORTED")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--marker", required=True)
    parser.add_argument("--legacy-marker-without-ok", action="store_true")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    rows = [line[len(args.marker)+1:] for line in args.input.read_text().splitlines()
            if line.startswith(args.marker+" ")]
    require(len(rows) == 1, "Expected one exact control marker")
    value = reduce_control(json.loads(rows[0]), args.legacy_marker_without_ok)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(value, indent=2, sort_keys=True)+"\n")
    print(json.dumps(value, sort_keys=True))


if __name__ == "__main__":
    main()
