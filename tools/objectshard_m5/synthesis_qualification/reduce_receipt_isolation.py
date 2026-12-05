"""Read actual-engine observations for detached public mechanical receipts.

This is an observation-isolation gate, not a new physical equivalence oracle.
The original material, lifecycle, cancellation and partial-credit gates remain
independent obligations.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import require

MARKER = "M5_RECEIPT_ISOLATION_RESULT "
FIELDS = ("native", "status", "inventory", "carriers", "census", "tick", "step",
          "world_hash", "observation")
CARRIERS = ("materials", "rgba", "render_cells", "states_a", "states_b",
            "temperature", "roles", "incarnations")


def labels(prefix):
    result = [prefix + ":material-snapshot"]
    for count in (1, 4, 16):
        result.append(f"{prefix}:begin-{count}")
        for segment in range(count):
            for operation in ("prepared", "native-prepared", "advance", "public-status"):
                result.append(f"{prefix}:{operation}-{count}-{segment}")
        result.append(f"{prefix}:complete-{count}")
    result.append(prefix + ":cancel")
    return result


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("checks") == 1971, "Actual receipt-isolation checks failed or changed")
    rows = report["records"]
    require(isinstance(rows, list) and
            [r["label"] for r in rows] == labels("coherent") + labels("mixed"),
            "Missing, duplicate or reordered public observation frontier")
    for row in rows:
        prefix = row["label"].split(":")[0]
        count, atoms = (2, 38) if prefix == "coherent" else (16, 302)
        for field in FIELDS:
            require(row[field] == row[field + "_after"],
                    f"Caller mutation changed {field} at {row['label']}")
        require(row["census"] == atoms, "Actual authored material census changed")
        require(row["native"]["readback"]["active_bodies"] == count and
                len(row["native"]["readback"]["cohort"]) == count and
                len(row["inventory"]) == len(row["carriers"]) == count,
                "Missing actual native coherent cohort")
        require(row["native"]["readback"]["world_healthy"] is True and
                row["native"]["native_tick"] == row["tick"] and
                row["native"]["physics_step"] == row["step"],
                "Actual native world or completed clock readback differs")
        ids = {r[0] for r in row["inventory"]}
        require(len(ids) == count and ids == {r["id"] for r in row["carriers"]} ==
                {r["id"] for r in row["native"]["readback"]["cohort"]},
                "Material and mechanical identities differ")
        for shard in row["carriers"]:
            area = len(shard["materials"])
            require(area > 0 and all(isinstance(shard[f], list) and
                    len(shard[f]) == area * (4 if f == "rgba" else 2 if f == "render_cells" else 1)
                    for f in CARRIERS), "Incomplete eight-array carrier observation")
    for offset in (0, 92):
        first, last = rows[offset], rows[offset + 91]
        require(first["native"]["phase"] == "idle" and first["step"] == 0 and
                last["native"]["phase"] == "cancelled" and last["step"] == 21 and
                last["tick"] == first["tick"] + 3 and
                last["status"]["consumed_delta"] == 0.0,
                "Missing actual completed intervals and unconsumed cancellation")
    return {"result": "PASS", "checks": report["checks"], "observations": len(rows),
            "coherent_populations": [2, 16], "segments_per_interval": [1, 4, 16],
            "public_nested_mutation": "ISOLATED", "eight_material_carriers": "ISOLATED",
            "physical_equivalence": "NOT_CLAIMED",
            "runtime_attribution": "REQUIRES_SOURCE_MATCHED_BUILD_AND_EXECUTION"}


def adverse_controls(report):
    mutations = [
        lambda r: r.update(checks=1970),
        lambda r: r["records"].pop(),
        lambda r: r["records"][1].update(label=r["records"][0]["label"]),
        lambda r: r["records"][0].update(census_after=0),
        lambda r: r["records"][0]["native_after"]["readback"]["cohort"][0].update(x=-999),
        lambda r: r["records"][1]["status_after"]["last_native_receipt"]["identity"].update(native_lease=999),
        lambda r: r["records"][-1]["status_after"]["last_native_receipt"].update(material_effects_committed=True),
        lambda r: r["records"][3].update(world_hash_after="corrupted"),
        lambda r: r["records"][4].update(step_after=999),
        lambda r: r["records"][5]["inventory_after"][0].__setitem__(2, "1"),
        lambda r: r["records"][6]["carriers_after"][0]["materials"].__setitem__(0, 43),
        lambda r: r["records"][7]["carriers_after"][0]["roles"].clear(),
    ]
    for mutation in mutations:
        changed = copy.deepcopy(report)
        mutation(changed)
        try:
            reduce_report(changed)
        except (AssertionError, KeyError, TypeError, ValueError):
            continue
        raise AssertionError("A deliberately corrupted observation was accepted")
    return len(mutations)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    matches = [line[len(MARKER):] for line in args.log.read_text(encoding="utf-8-sig").splitlines()
               if line.startswith(MARKER)]
    require(len(matches) == 1, "Missing or duplicate actual-engine terminal")
    report = json.loads(matches[0])
    result = reduce_report(report)
    result["adverse_controls_refused"] = adverse_controls(report)
    encoded = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.write_text(encoded)
    print(encoded, end="")


if __name__ == "__main__":
    main()
