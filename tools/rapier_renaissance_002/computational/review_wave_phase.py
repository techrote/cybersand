#!/usr/bin/env python3
"""Independent recorded-state review of the hydro common-suffix intervention."""
from __future__ import annotations
import argparse
from collections import defaultdict
import gzip
import hashlib
import json
from pathlib import Path


def sha(data):
    return hashlib.sha256(data).hexdigest()


CELL_FIELDS = ("content_hash", "content_hash_per_tick", "cell_changes_from_initial",
    "nonzero_final_flux", "water_per_tick", "contacts_per_tick", "contact_x_per_tick",
    "contact_y_per_tick", "steam_per_tick", "final_water_visible", "final_water_ballistic",
    "peak_ballistic_quantity")


def selected(row, physical=False):
    keys = CELL_FIELDS+("physical_hash", "quiescent_hash") if physical else CELL_FIELDS
    return {k: row[k] for k in keys}


def difference(a, b):
    ca = {tuple(x[:2]): (x[2:6], x[6:10]) for x in a["cell_changes_from_initial"]}
    cb = {tuple(x[:2]): (x[2:6], x[6:10]) for x in b["cell_changes_from_initial"]}
    total = differing = material = l1 = signed = maximum = 0
    moment_x = moment_y = 0.0
    for xy in ca.keys() | cb.keys():
        initial = (ca.get(xy) or cb[xy])[0]
        if xy in ca and xy in cb:
            assert ca[xy][0] == cb[xy][0], "common initial cell"
        va, vb = ca.get(xy, (initial, initial))[1], cb.get(xy, (initial, initial))[1]
        total += 1
        differing += va != vb
        material += va[0] != vb[0]
        qa, qb = (va[1] if va[0] == 3 else 0), (vb[1] if vb[0] == 3 else 0)
        delta = qa-qb
        l1 += abs(delta)
        signed += delta
        maximum = max(maximum, abs(delta))
        moment_x += (xy[0]+.5)*delta
        moment_y += (xy[1]+.5)*delta
    fa = {(x, y): q for x, y, q in a["nonzero_final_flux"]}
    fb = {(x, y): q for x, y, q in b["nonzero_final_flux"]}
    fd = [fa.get(xy, 0)-fb.get(xy, 0) for xy in fa.keys() | fb.keys()]
    assert a["final_water_visible"] == b["final_water_visible"]
    return dict(compared_changed_positions=total, differing_cells=differing,
        differing_material_ids=material, water_quantity_l1=l1, signed_water_quantity_delta=signed,
        maximum_cell_water_quantity_delta=maximum,
        water_COM_delta=[moment_x/a["final_water_visible"], moment_y/a["final_water_visible"]],
        differing_flux_faces=sum(x != 0 for x in fd), flux_l1=sum(abs(x) for x in fd))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    names = ("native-common-suffix-01", "native-phase-control-02",
             "native-phase-zero-01", "native-phase-480-01")
    data, inputs, assertions = {}, [], []
    def require(value, label):
        assertions.append(dict(check=label, passed=bool(value)))
        assert value, label
    for name in names:
        raw = (args.evidence/name/"native-results.jsonl.gz").read_bytes()
        rows = [json.loads(line) for line in gzip.decompress(raw).splitlines()]
        group = {}
        for row in rows:
            r = row["result"]
            require(row["return_code"] == 0 and r["ledger_closed"] and r["independent_census_passed"], name+" executed/census")
            require(r["contacts"] == 0 and r["peak_ballistic_quantity"] == 0, name+" contact/ballistic absence")
            key = (r["mask"], r["workers"], row["repeat"])
            require(key not in group, name+" unique case")
            group[key] = r
        data[name] = group
        inputs.append(dict(directory=name, compressed_sha256=sha(raw),
            raw_sha256=sha(gzip.decompress(raw)), runs=len(rows),
            metadata_sha256=sha((args.evidence/name/"native-metadata.json").read_bytes())))
        by_mask = defaultdict(list)
        for (mask, workers, repeat), result in group.items():
            by_mask[mask].append(selected(result, physical=True))
        for mask, values in by_mask.items():
            require(all(v == values[0] for v in values), name+" repeat/worker parity "+mask)
    baseline = data[names[0]]
    for key, row in data[names[1]].items():
        require(selected(row, True) == selected(baseline[key], True), "accessor-only parity "+str(key))
    baseline_pairs = []
    for workers in (1, 4):
        for repeat in (0, 1):
            get = lambda mask: baseline[(mask, workers, repeat)]
            for a, b in (("static", "retained_to_static"), ("static_to_retained", "static_retained")):
                x, y = get(a), get(b)
                require(x["prefix_content_hash"] == y["prefix_content_hash"], "common cells before event")
                require((x["prefix_rounds"], y["prefix_rounds"]) == (480, 180), "different executed prefixes")
                delta = difference(x, y)
                require((delta["differing_cells"], delta["differing_material_ids"], delta["water_quantity_l1"],
                         delta["signed_water_quantity_delta"], delta["differing_flux_faces"], delta["flux_l1"])
                        == (535, 61, 698, 0, 1323, 264729), "independent common-suffix delta")
                baseline_pairs.append(dict(a=a, b=b, workers=workers, repeat=repeat, **delta))
    for name, phase in ((names[2], 0), (names[3], 480)):
        group = data[name]
        reference = next(iter(group.values()))
        for key, row in group.items():
            mask, workers, repeat = key
            require(row["actual_phase_after"] == phase and row["actual_phase_final"] == phase+240,
                    name+" applied/final phase "+str(key))
            require(selected(row) == selected(reference), name+" equal material/flux trajectory "+str(key))
            suffix = "static" if mask in ("static", "retained_to_static") else "static_to_retained"
            require(selected(row, True) == selected(group[(suffix, workers, repeat)], True),
                    name+" common-suffix recorded full hash "+str(key))
            if phase == 480:
                require(selected(row, True) == selected(baseline[(suffix, workers, repeat)], True),
                        "phase480 reconstructs original repeated-prefix/common-suffix state "+str(key))
    result = dict(schema="rr002-independent-wave-phase-review-v1", inputs=inputs,
        reducer_sha256=sha(Path(__file__).read_bytes()), passed=True,
        raw_runs=sum(x["runs"] for x in inputs), assertions=assertions,
        compared_fields=list(CELL_FIELDS), baseline_common_suffix_differences=baseline_pairs,
        limitations=["Recorded full-state hashes are hash observations, not serialized bitwise full-state comparison",
          "Complete changed-cell lists and sparse final face flux are compared separately from hashes",
          "Diagnostic round counters reflect executed work and are intentionally not required to match after phase reset",
          "No new native run, performance inference or general retention-policy qualification"])
    args.output.write_text(json.dumps(result, indent=2)+"\n")
    print(json.dumps(dict(raw_runs=result["raw_runs"], assertions=len(assertions), passed=True,
                          output=str(args.output))))


if __name__ == "__main__":
    main()
