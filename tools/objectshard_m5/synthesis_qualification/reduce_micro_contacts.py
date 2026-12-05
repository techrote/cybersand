"""Independent actual same-space compact/full/native-terrain contact readback."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import digest_value, require
from reduce_engine import quantiles, vector
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_roster import roster_inventory

MARKER = "M5_RENAISSANCE_CONTACT_RESULT "


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and len(report["records"]) == 1,
            "Actual contact-rich compact campaign failed")
    case = report["records"][0]
    require(case["case_id"] == "M5-R9-four-compact-contact-rich-shared-space-001",
            "Unknown actual multiscale-contact fixture")
    initial, installed, final = (roster_inventory(case[k]) for k in ("initial", "installed", "final"))
    require(initial["complete"] == installed["complete"] == final["complete"] and
            not initial["compact"] and all(not x["held"] for x in (initial, installed, final)),
            "Material custody changed during contacts")
    actual = {digest_value(p["resource_id"]): p for p in case["actual_installed"]}
    full = {digest_value(p["rid"]) for p in case["physical_full_roster"]}
    require(len(actual) == len(case["actual_installed"]) == len(case["transfers"]) == 4 and
            len(full) == len(case["physical_full_roster"]) == 16 and not full.intersection(actual),
            "Missing or disguised compact/full resource roster")
    transfers = {}
    expected_full = dict(initial["full"])
    for original in case["transfers"]:
        record = copy.deepcopy(original)
        slot = next(p for p in record["microfragments"] if p["slot"] == record["micro_slot"])
        record["microfragment"] = slot
        rid = digest_value(slot["observation"]["resource_id"])
        require(rid in actual and rid not in transfers, "Duplicate actual compact installation")
        source, reduced = reduce_micro_transfer(record, actual[rid])
        tx = digest_value(record["transaction"])
        require(installed["compact"][tx][1] == final["compact"][tx][1] == source["capture"]["atoms"],
                "Retained compact payload changed")
        for atom in source["capture"]["atoms"]:
            key = (digest_value(source["capture"]["source_id"]), atom["source_index"])
            expected = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
            require(expected_full.pop(key, None) == expected, "Missing or duplicate initial source debit")
        transfers[rid] = (source, slot["observation"])
    require(expected_full == installed["full"] == final["full"] and
            initial["native"] == installed["native"] == final["native"],
            "Native/retained coherent material partition changed")
    rows = case["rows"]
    require(len(rows) == len(case["interval_usec"]) == 360, "Incomplete contact-rich actual interval population")
    tick = next(iter(transfers.values()))[0]["tick"]
    first_step = digest_value(next(iter(transfers.values()))[1]["physics_step"])
    totals = {"compact": 0, "full": 0, "terrain": 0}
    pairs = set()
    loaded = []
    for index, row in enumerate(rows, 1):
        require(row["native_tick"] == tick+index and row["physics_step"] == first_step+index*4,
                "Contact-rich semantic or mechanical progression changed")
        physical = {digest_value(p["resource_id"]): p for p in row["actual_physical"]}
        observations = {digest_value(p["observation"]["resource_id"]): p for p in row["compact_observations"] if p["active"]}
        terrain = {digest_value(p) for p in row["terrain_resources"]}
        require(len(physical) == len(row["actual_physical"]) == len(observations) == 4 and
                set(physical) == set(observations) == set(transfers) and
                {digest_value(p) for p in row["full_resources"]} == full and not terrain.intersection(full|set(transfers)),
                "Mixed, missing or duplicated actual resource cohorts")
        active = False
        for rid, value in physical.items():
            source, original = transfers[rid]
            observation = observations[rid]["observation"]
            require(digest_value(observation["transaction"]) == digest_value(original["transaction"]) and
                    digest_value(observation["destination_generation"]) == digest_value(original["destination_generation"]) and
                    digest_value(observation["physics_step"]) == row["physics_step"] and
                    digest_value(observation["completed_tick"]) == row["native_tick"]-1,
                    "Contact cohort lost material/resource generation or frontier")
            raw_physical(value, source["capture"], rid, source["space"],
                         vector(observation["pose"], 6, "contact-rich completed pose"))
            active = active or observation["sleeping"] is False
            for contact in value["contacts"]:
                other = digest_value(contact)
                require(other != rid, "Body reports itself as a contact")
                if other in transfers:
                    totals["compact"] += 1
                    pairs.add(tuple(sorted((rid, other))))
                elif other in full:
                    totals["full"] += 1
                elif other in terrain:
                    totals["terrain"] += 1
                else:
                    raise ValueError("Actual contact belongs to an unaccounted mechanical resource")
        if active:
            loaded.append(case["interval_usec"][index-1])
    require(totals == case["contact_samples"] and all(value > 0 for value in totals.values()) and pairs,
            "Independent compact/compact, compact/full or native terrain contacts absent")
    return {"schema": "cybersand.m5.renaissance.multiscale-contact-reduction.v1", "ok": True,
            "case_id": case["case_id"], "full_bodies": 16, "material_owning_compacts": 4,
            "completed_native_intervals": 360, "segments": 4, "actual_contact_samples": totals,
            "distinct_compact_contact_pairs": len(pairs), "complete_material_custody": "PASS",
            "loaded_intervals": len(loaded), "all_interval_usec": quantiles(case["interval_usec"]),
            "loaded_interval_usec": quantiles(loaded) if loaded else None,
            "matched_full_body_physical_equivalence": "NOT_EVALUATED",
            "source_runtime_custody": "EXTERNAL_MANIFEST_REQUIRED"}


def adverse(report):
    mutations = {
        "missing_resource": lambda r: r["records"][0]["rows"][100]["actual_physical"].pop(),
        "invented_contact": lambda r: r["records"][0]["rows"][100]["actual_physical"][0]["contacts"].append("999999999"),
        "missing_compact_contact": lambda r: r["records"][0]["contact_samples"].update(compact=0),
        "changed_mass": lambda r: r["records"][0]["rows"][100]["actual_physical"][0].update(mass=8),
        "stale_step": lambda r: r["records"][0]["rows"][100].update(physics_step=0),
        "disguised_full": lambda r: r["records"][0]["physical_full_roster"][0].update(
            rid=r["records"][0]["actual_installed"][0]["resource_id"]),
    }
    refused = []
    for name, mutate in mutations.items():
        copy_report = copy.deepcopy(report)
        mutate(copy_report)
        try:
            reduce_report(copy_report)
        except (ValueError, KeyError, TypeError, AssertionError):
            refused.append(name)
        else:
            raise AssertionError("Adverse evidence accepted: " + name)
    return refused


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args()
    reports = [json.loads(line.split(MARKER, 1)[1]) for line in args.log.read_text(encoding="utf-8").splitlines() if MARKER in line]
    require(len(reports) == 1, "Exactly one actual contact report required")
    result = reduce_report(reports[0])
    if args.adverse:
        result["adverse_evidence_refused"] = adverse(reports[0])
    rendered = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    else:
        print(rendered, end="")


if __name__ == "__main__":
    main()
