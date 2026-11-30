#!/usr/bin/env python3
"""Independently reduce retained structural traces; does not execute physics."""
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


def sha(data):
    return hashlib.sha256(data).hexdigest()


def union(rectangles):
    occupied = set()
    for row in rectangles:
        assert all(float(x).is_integer() for x in row)
        x, y, w, h = map(int, row)
        assert w > 0 and h > 0
        cells = {(a, b) for a in range(x, x+w) for b in range(y, y+h)}
        assert not occupied.intersection(cells), "overlapping rectangle packet"
        occupied.update(cells)
    return occupied


def properties(cells):
    mass = len(cells)
    cx = math.fsum(x+.5 for x, y in cells)/mass
    cy = math.fsum(y+.5 for x, y in cells)/mass
    inertia = math.fsum((x+.5-cx)**2+(y+.5-cy)**2+1/6 for x, y in cells)
    return mass, cx, cy, inertia


def distribution(values):
    return dict(median=statistics.median(values), minimum=min(values), maximum=max(values))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    names = ("physics-rest-recovered.json", "physics-natural512-recovered.json",
             "physics-free-spin-recovered-02.json")
    groups = defaultdict(list)
    inputs, checks, failures = [], 0, []
    maximum_mass_property_relative_error = 0.0
    capsules = set()
    for name in names:
        path = args.evidence/name
        raw = path.read_bytes()
        data = json.loads(raw)
        assert data["complete"] and data["ok"]
        assert data["runtime"]["rapier_sha256"] == "566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a"
        capsule = data["source_capsule"]
        capsule_data = (args.evidence/capsule["file"]).read_bytes()
        assert sha(capsule_data) == capsule["sha256"]
        if capsule["sha256"] not in capsules:
            with zipfile.ZipFile(io.BytesIO(capsule_data)) as archive:
                for member, expected in capsule["files"].items():
                    assert sha(archive.read(member)) == expected, member
            capsules.add(capsule["sha256"])
        inputs.append(dict(file=name, sha256=sha(raw), runs=len(data["results"]),
                           source_capsule_sha256=capsule["sha256"], method=data["method"]))
        for row in data["results"]:
            try:
                assert row["returncode"] == 0 and not row["timeout"]
                archived = (args.evidence/row["trace_file"]).read_bytes()
                assert sha(archived) == row["trace_sha256"]
                trace = json.loads(gzip.decompress(archived))["trace"]
                assert trace["ok"] and not trace["errors"]
                fixture, mutation = trace["fixture"], trace["mutation"]
                before, after = union(fixture["before"]), union(fixture["after"])
                assert before-after == {tuple(map(int, fixture["erased_cell"]))}
                assert not after-before
                for cells, oracle in ((before, fixture["original_oracle"]),
                                      (after, fixture["changed_oracle"])):
                    actual = properties(cells)
                    expected = (oracle["mass"], *oracle["com"], oracle["inertia"])
                    assert all(math.isclose(a, b, rel_tol=1e-12, abs_tol=1e-10)
                               for a, b in zip(actual, expected)), "independent unit-cell properties"
                assert len(fixture["before"]) == row["initial_shapes"]
                assert mutation["geometry_receipt_ok"]
                target = before if row["variant"] == "unchanged_control" else after
                expected = properties(target)
                observed = mutation["after"]
                for key, reference in zip(("mass", "com_x", "com_y", "inertia"), expected):
                    maximum_mass_property_relative_error = max(maximum_mass_property_relative_error,
                        abs(observed[key]-reference)/max(abs(reference), 1.0))
                timing = [dict(zip(trace["timing_columns"], values)) for values in trace["timings"]]
                assert [x["tick"] for x in timing] == list(range(trace["finished_steps"]))
                start = int(fixture["settle_steps"])
                transition = [x for x in timing if start <= x["tick"] < start+8]
                assert len(transition) == 8
                total = mutation["install_usec"]+sum(x["bridge_step_outer_usec"] for x in transition)
                assert total == row["summary"]["transition_install_plus_first8_outer_usec"]
                post = [x for x in trace["samples"] if x["phase"] == "post_mutation"]
                assert len(post) == int(fixture["after_steps"])
                penetration = max(x["floor_penetration"] for x in post)
                assert penetration == row["summary"]["post_mutation"]["max_floor_penetration"]
                key = (name, row["initial_shapes"], row["variant"])
                groups[key].append(dict(install_usec=mutation["install_usec"], transition8_usec=total,
                    maximum_floor_penetration_pixels=penetration, retained_rids=mutation["retained_rids"],
                    stage_usec=mutation.get("stage_usec", {}),
                    velocity_continuity_error=mutation["velocity_continuity_error"],
                    before_mass=mutation["before"]["mass"], before_inertia=mutation["before"]["inertia"]))
                checks += 1
            except (AssertionError, KeyError, ValueError) as exc:
                failures.append(dict(file=name, run=row["id"], error=str(exc)))
    summaries = []
    for key, rows in sorted(groups.items()):
        item = dict(file=key[0], initial_shapes=key[1], variant=key[2], runs=len(rows))
        for field in rows[0]:
            if field != "stage_usec":
                item[field] = distribution([r[field] for r in rows])
        item["stages_usec"] = {stage: distribution([r["stage_usec"][stage] for r in rows])
                               for stage in sorted(rows[0]["stage_usec"])}
        summaries.append(item)
    result = dict(schema="rr002-independent-structural-review-v1", inputs=inputs,
        reducer_sha256=sha(Path(__file__).read_bytes()), source_capsules_verified=len(capsules),
        verified_runs=checks, failures=failures, passed=not failures,
        maximum_observed_vs_unit_cell_mass_property_relative_error=maximum_mass_property_relative_error,
        groups=summaries, limitations=["No new physics run; independently derives from retained raw traces",
            "Source capsule and compressed trace hashes verified before reduction",
            "Eight-step transition is a stated window, not a complete settling-time oracle",
            "Reported contacts are capped, retained RIDs do not prove retained manifolds",
            "Unit-cell moment includes intrinsic 1/6; numerical oracle tolerance is not a product threshold"])
    args.output.write_text(json.dumps(result, indent=2)+"\n")
    print(json.dumps(dict(verified_runs=checks, failures=failures, groups=len(groups),
                          output=str(args.output))))
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
