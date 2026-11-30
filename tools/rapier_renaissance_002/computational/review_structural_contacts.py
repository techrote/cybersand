#!/usr/bin/env python3
"""Independently check retained joint/COM/contact countercontrols; no physics run."""
from __future__ import annotations
import argparse
from collections import defaultdict
import gzip
import hashlib
import io
import json
import math
from pathlib import Path
import statistics
import zipfile
from review_structural import union, properties


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def read(path):
    raw = path.read_bytes()
    return json.loads(gzip.decompress(raw) if path.suffix == ".gz" else raw)


def moment_check(rectangles, oracle):
    structural = union(rectangles)
    extra = set(map(tuple, oracle.get("mass_extra_cells", [])))
    assert len(extra) == len(oracle.get("mass_extra_cells", []))
    assert not extra.intersection(structural)
    calculated = properties(structural | extra)
    expected = (oracle["mass"], *oracle["com"], oracle["inertia"])
    assert all(math.isclose(a, b, rel_tol=1e-12, abs_tol=1e-9)
               for a, b in zip(calculated, expected))
    return calculated


def transform(sample, point):
    c, s = math.cos(sample["rotation"]), math.sin(sample["rotation"])
    return (sample["x"]+c*point[0]-s*point[1], sample["y"]+s*point[0]+c*point[1])


def geometric_gap(sample, rectangles):
    corners = {(x+dx, y+dy) for x, y, w, h in rectangles
               for dx, dy in ((0, 0), (w, 0), (0, h), (w, h))}
    return 128-max(transform(sample, p)[1] for p in corners)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("evidence", type=Path)
    ap.add_argument("--output", type=Path, required=True)
    args = ap.parse_args()
    names = ("pinned-mutation-01.json", "pinned-reconstruction-01.json",
             "cargo-mass-only-01.json", "cargo-mass-reverse-01.json",
             "erosion-boundary-refresh-01.json.gz", "erosion-recycling-hook-01.json.gz")
    capsules, inputs, rows, failures = set(), [], [], []
    # Binary64 reconstruction of binary32 Transform2D observations. This is
    # an observation tolerance, not a product penetration or constraint target.
    reconstruction_tolerance = 3e-5
    def verify_capsule(data):
        cap = data["source_capsule"]
        raw = (args.evidence/cap["file"]).read_bytes()
        assert sha(raw) == cap["sha256"]
        if cap["sha256"] not in capsules:
            with zipfile.ZipFile(io.BytesIO(raw)) as archive:
                for path, expected in cap["files"].items():
                    assert sha(archive.read(path)) == expected, path
            capsules.add(cap["sha256"])
        return cap["sha256"]

    for name in names:
        path = args.evidence/name
        data = read(path)
        assert data["complete"] and data["ok"]
        assert data["runtime"]["rapier_sha256"] == "566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a"
        assert data["bridge_source"] == "eac25f8f8994ec4d2f52a35862a5ca18b6f1f275"
        inputs.append(dict(file=name, sha256=sha(path.read_bytes()), runs=len(data["results"]),
                           capsule_sha256=verify_capsule(data)))
        for row in data["results"]:
            try:
                assert row["returncode"] == 0 and not row["timeout"]
                raw = (args.evidence/row["trace_file"]).read_bytes()
                assert sha(raw) == row["trace_sha256"]
                raw_trace = json.loads(gzip.decompress(raw))
                spec, trace = raw_trace["spec"], raw_trace["trace"]
                assert trace["ok"] and not trace["errors"]
                original = moment_check(spec["before"], spec["original_oracle"])
                changes = spec.get("mutations", [dict(tick=spec["settle_steps"],
                    rectangles=spec["after"], oracle=spec["changed_oracle"])])
                mutations = trace.get("mutation_records", [trace["mutation"]])
                assert len(mutations) == len(changes)
                target_rectangles, target_moments = spec["before"], original
                relative_property_error, transition_totals = 0.0, []
                timing = [dict(zip(trace["timing_columns"], x)) for x in trace["timings"]]
                assert [x["tick"] for x in timing] == list(range(trace["finished_steps"]))
                for change, mutation in zip(changes, mutations):
                    target_moments = moment_check(change["rectangles"], change["oracle"])
                    target_rectangles = change["rectangles"]
                    if row["variant"] == "unchanged_control":
                        target_moments, target_rectangles = original, spec["before"]
                    assert mutation["geometry_receipt_ok"]
                    observed, before = mutation["after"], mutation["before"]
                    for field, expected in zip(("mass", "com_x", "com_y", "inertia"), target_moments):
                        relative_property_error = max(relative_property_error,
                            abs(observed[field]-expected)/max(abs(expected), 1))
                    assert relative_property_error < 1e-6
                    assert all(abs(observed[k]-before[k]) < reconstruction_tolerance
                               for k in ("x", "y", "rotation")), "install changes pose"
                    start = int(change["tick"])
                    following = timing[start:start+8]
                    assert len(following) == 8
                    transition_totals.append(mutation["install_usec"]+
                        sum(x["bridge_step_outer_usec"] for x in following))
                final = trace["samples"][-1]
                gap = geometric_gap(final, target_rectangles)
                assert abs(gap-final["floor_gap"]) < reconstruction_tolerance
                post = [x for x in trace["samples"] if x["phase"] == "post_mutation"]
                assert post
                item = dict(file=name, run=row["id"], variant=row["variant"],
                    initial_shapes=row["initial_shapes"], repeat=row["repeat"],
                    trace_sha256=row["trace_sha256"], mutations=len(mutations),
                    final_reported_gap=final["floor_gap"], final_reconstructed_gap=gap,
                    final_com_y=final["com_y"], initial_com_y=mutations[0]["before"]["com_y"],
                    final_mass=final["mass"], final_inertia=final["inertia"],
                    maximum_property_relative_error=relative_property_error,
                    transition8_median_usec=statistics.median(transition_totals),
                    final_sleeping=final["sleeping"], retained_rids=mutations[-1]["retained_rids"])
                if spec["family"] == "cargo_shift":
                    assert spec["before"] == spec["after"]
                    assert original[0] == target_moments[0] == 1600
                    assert len(spec["original_oracle"]["mass_extra_cells"]) == 32
                    assert all(x["retained_rids"] == 512 for x in mutations)
                    item["same_collision_packet"] = True
                if spec["motion"] == "pinned":
                    local = (spec["physical_dimensions"][0]/2, 0)
                    anchor = (64+local[0], 64)
                    independent_errors = []
                    for sample in post:
                        point = transform(sample, local)
                        error = math.dist(point, anchor)
                        assert abs(error-sample["world_anchor_error"]) < reconstruction_tolerance
                        assert sample["joint_type"] == 0  # accepted Godot PIN enumeration
                        independent_errors.append(error)
                    item["maximum_anchor_error_reconstructed"] = max(independent_errors)
                    item["maximum_anchor_error_reported"] = max(x["world_anchor_error"] for x in post)
                    item["nominal_pin_type_preserved"] = True
                    item["explicit_rebind"] = mutations[-1].get("joint_explicitly_reconstructed", False)
                if "filter_hook_control" in trace:
                    hook = trace["filter_hook_control"]
                    assert hook["sentinel_in_all_arms"] and hook["sentinel_shapeless"]
                    assert hook["sentinel_position"] == [-4096, -4096]
                    assert hook["no_tested_contact_pair_excluded"]
                    assert hook["exception_added"] == (row["variant"] == "exact_diff_filter_hook")
                    item["hook_added"] = hook["exception_added"]
                queries = trace.get("boundary_queries_after_final_step", [])
                if queries:
                    for query in queries:
                        assert query["hit"] and query["own_body_hit"]
                        expected = transform(final, query["expected_local_boundary"])
                        assert math.dist(expected, query["actual_world_boundary"]) < reconstruction_tolerance
                        assert math.isclose(math.dist(query["actual_world_boundary"],
                            query["expected_world_boundary"]), query["world_boundary_error"], abs_tol=1e-9)
                    item["maximum_boundary_query_error"] = max(x["world_boundary_error"] for x in queries)
                rows.append(item)
            except (AssertionError, KeyError, ValueError) as exc:
                failures.append(dict(file=name, run=row["id"], error=str(exc)))
    native_path = args.evidence/"native-cargo-moments-02.json"
    native = read(native_path)
    assert native["complete"] and native["ok"] and native["result"]["ok"]
    verify_capsule(native)
    actual = native["result"]
    assert actual["before"]["rectangles"] == actual["after"]["rectangles"]
    assert actual["before"]["mask_digest"] == actual["after"]["mask_digest"]
    assert actual["before"]["shape_digest"] != actual["after"]["shape_digest"]
    native_properties = {}
    for phase in ("before", "after"):
        calculated = moment_check(actual[phase]["rectangles"], native["expected"][phase])
        expected = (actual[phase]["mass"], *actual[phase]["com"], actual[phase]["inertia"])
        assert all(math.isclose(a, b, rel_tol=1e-12, abs_tol=1e-9) for a, b in zip(calculated, expected))
        native_properties[phase] = dict(mass=calculated[0], com=list(calculated[1:3]), inertia=calculated[3])
    groups = defaultdict(list)
    for row in rows:
        groups[(row["file"], row["initial_shapes"], row["variant"])].append(row)
    summaries = []
    for key, items in sorted(groups.items()):
        entry = dict(file=key[0], initial_shapes=key[1], variant=key[2], runs=len(items))
        for field in ("final_reported_gap", "final_reconstructed_gap", "transition8_median_usec",
                      "maximum_anchor_error_reported", "maximum_anchor_error_reconstructed",
                      "maximum_boundary_query_error", "retained_rids"):
            if field in items[0]:
                values = [x[field] for x in items]
                entry[field] = dict(minimum=min(values), median=statistics.median(values), maximum=max(values))
        summaries.append(entry)
    output = dict(schema="rr002-independent-structural-contacts-v1", passed=not failures,
        reducer_sha256=sha(Path(__file__).read_bytes()), inputs=inputs,
        verified_runs=len(rows), failures=failures, source_capsules_verified=len(capsules),
        reconstruction_tolerance=reconstruction_tolerance, groups=summaries, runs=rows,
        native_cargo=dict(file=native_path.name, sha256=sha(native_path.read_bytes()),
            properties=native_properties, collision_packet_equal=True, mask_digest_equal=True,
            shape_digest_changes=True, counts=actual["counts"], authority=actual["authority"]),
        limitations=["Independent reduction of retained observations, no new runtime execution",
            "Binary64 reconstruction reconciles binary32 transforms; tolerance is not a product quality target",
            "Native Cargo states are directly constructed admitted states, not a live World transport history",
            "Contact-recycling attribution combines source and hook intervention; no backend profiler or repair",
            "Public bridge is frozen unmerged ObjectShard donor, not accepted-main ObjectShard integration"])
    args.output.write_text(json.dumps(output, indent=2)+"\n")
    print(json.dumps(dict(verified_runs=len(rows), failures=failures, groups=len(groups),
                         native_cargo=output["native_cargo"], output=str(args.output))))
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
