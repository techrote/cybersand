"""Independent foreign-thread replacement, custody and retirement oracle.

This reads exported native/material/backend values. It never imports or runs
candidate code and does not infer exact source/runtime custody from a PASS.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import digest_value, integer, require, verify_exact_rectangles
from reduce_engine import atoms, close, grid_integer, mass_properties, reduce_source_partition, vector
from reduce_micro_material import inventory


MARKER = "M5_MICRO_FOREIGN_RESET_RESULT "
CASES = {
    "M5-supp-micro-foreign-diagnostic-reset-001": "diagnostic_reset",
    "M5-supp-micro-foreign-demo-reset-001": "reset_demo_world",
}


def installed_slot(slot, source, resource, owner_generation, destination_generation, transaction):
    require(slot.get("active") is True and slot.get("quarantined") is False and
            slot["capacity_slots"] in (1, 4) and (slot["capacity_atoms"], slot["capacity_shapes"]) == (64, 16),
            "Foreign-reset control changed the admitted compact budget or authority")
    capture = source["capture"]
    require(atoms(slot["inventory"]) == capture["atoms"] and slot["resource_retirement"] == {},
            "Active compact material is missing, changed or already retired")
    observation = slot["observation"]
    for key, expected in (("resource_id", resource), ("space_id", source["space"]),
                          ("owner_generation", owner_generation),
                          ("destination_generation", destination_generation),
                          ("reservation_generation", destination_generation),
                          ("transaction", transaction), ("geometry_revision", 1),
                          ("component_digest", capture["component_digest"])):
        require(digest_value(observation[key]) == digest_value(expected),
                "Foreign-reset compact identity changed: " + key)
    require(digest_value(observation["completed_tick"]) ==
            digest_value(slot["completed_native_tick"]) == source["tick"],
            "Foreign-reset control invented native time")
    mass, x, y, inertia = mass_properties(capture["atoms"], capture["bounds"][2])
    for got, expected in zip(vector(observation["pose"], 6, "native compact observation"),
                             vector(capture["proposed_pose"], 6, "captured compact pose")):
        close(got, expected, "Native/physical compact observation disagreement")
    for name in ("installation", "physical"):
        actual = slot[name]
        require(actual.get("verified") is True and actual.get("installed") is True and
                digest_value(actual["resource_id"]) == resource and
                digest_value(actual["space_id"]) == digest_value(actual["admitted_space_id"]) == source["space"],
                "Actual compact resource is absent or changed space")
        for got, expected in zip([actual["mass"], *vector(actual["com"], 2, "COM"), actual["inertia"]],
                                 (mass, x, y, inertia)):
            close(got, expected, "Actual compact mass properties")
        close(actual["effective_inverse_mass"], 1 / mass, "Actual effective inverse mass")
        close(actual["effective_inverse_inertia"], 1 / inertia, "Actual effective inverse inertia")
        for got, expected in zip(vector(actual["pose"], 6, "actual compact pose"),
                                 vector(capture["proposed_pose"], 6, "captured compact pose")):
            close(got, expected, "Actual compact initial pose")
        shape_ids = [digest_value(shape["resource_id"]) for shape in actual["shapes"]]
        require(shape_ids and min(shape_ids) > 0 and len(set(shape_ids)) == len(shape_ids),
                "Missing or duplicate actual compact shape resource")
        verify_exact_rectangles(capture["atoms"], capture["bounds"][2],
                                [[grid_integer(v, "compact rectangle") for v in shape["rectangle"]]
                                 for shape in actual["shapes"]])
    return mass


def reduce_micro_foreign_reset(report):
    require(report.get("ok") is True and report.get("failures") == [],
            "Actual foreign-thread replacement control failed")
    rows = report["records"]
    require(isinstance(rows, list), "Missing foreign-reset records")
    indexed = {row["case_id"]: row for row in rows}
    expected = set(CASES) | {case + "-disposal" for case in CASES}
    require(len(rows) == len(indexed) == 4 and set(indexed) == expected,
            "Missing, duplicate or unexpected foreign-reset specimen")
    results = []
    for case, entry_point in CASES.items():
        row, disposal = indexed[case], indexed[case + "-disposal"]
        require(row["entry_point"] == entry_point and row["reset_accepted"] is False and
                row["raw_body_still_in_space"] is True,
                "Foreign replacement was accepted or its actual body disappeared")
        transfer = row["transfer"]
        source = reduce_source_partition(transfer)
        require(transfer["destination"] == "microfragment" and
                transfer["full_body_count"] == transfer["active_full_body_count"] == 1 and
                source["count"] == 9 and transfer["native_credit"] == [] and transfer["held_inventory"] == [],
                "Foreign-reset fixture lacks the declared actual compact transfer")
        resource = digest_value(row["resource_id"])
        require(resource > 0 and resource != source["resource"],
                "Compact destination aliases the retained source body")
        before, after = row["before"], row["after"]
        identities = ("transaction", "world_identity", "world_incarnation", "native_instance_id",
                      "owner_generation", "destination_generation", "source_resource_id", "source_object_id")
        for status in (before, after):
            require(status.get("ok") is True and status["phase"] == "Complete" and
                    status["pending"] is False and status["held_inventory"] == [] and
                    status["held_atoms"] == status["committed_atoms"] == status["world_credited_atoms"] == 0 and
                    status["native_credit"] == [],
                    "Foreign request changed committed transfer phase or duplicated custody")
            for key in identities:
                require(digest_value(status[key]) == digest_value(transfer[key]),
                        "Foreign request replaced material/World identity: " + key)
            for key in ("capture", "source_before", "source_after"):
                require(status[key] == transfer[key], "Foreign request changed source capture or inventory: " + key)
            require(status["tick"] == source["tick"], "Foreign request advanced native time")
            installed_slot(status["microfragment"], source, resource,
                           transfer["owner_generation"], transfer["destination_generation"], transfer["transaction"])
        require(before["microfragment"]["observation"] == after["microfragment"]["observation"],
                "Foreign refusal consumed or fabricated a physical observation")
        initial, retained = inventory(row["initial_inventory"]), inventory(row["after_refusal_inventory"])
        require(initial == retained and initial["micro"] == source["capture"]["atoms"] and not initial["held"],
                "Foreign replacement changed complete World/full/compact material inventory")
        coherent_expected = {
            (digest_value(source["capture"]["source_id"]), atom["source_index"]):
            tuple(atom[key] for key in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
            for atom in source["source_after"]
        }
        require(initial["coherent"] == coherent_expected, "Retained full coherent inventory differs from actual source debit")
        tick = integer(row["initial_tick"], "initial tick", 1, (1 << 63) - 1)
        step = integer(row["initial_physics_step"], "initial physics step", 0, (1 << 63) - 1)
        require(tick == source["tick"] == row["initial_inventory"]["tick"] == row["after_refusal_inventory"]["tick"] and
                digest_value(before["microfragment"]["observation"]["physics_step"]) == step,
                "Foreign reset control is not at one completed native/mechanical frontier")
        require(integer(row["final_tick"], "final native tick", 1, (1 << 63) - 1) == tick + 1 and
                integer(row["final_physics_step"], "final physics step", 0, (1 << 63) - 1) == step + 4,
                "Actual post-refusal progression lost or duplicated time")
        retired = disposal["resource_retirement"]
        require(retired.get("body_freed") is True and retired.get("natural_material_retirement") is False and
                retired.get("scope") == "explicit_whole_owner_disposal",
                "Missing actual whole-owner body retirement or false natural-retirement claim")
        for key, expected_value in (("resource_id", resource), ("space_id", source["space"]),
                                    ("owner_generation", transfer["owner_generation"]),
                                    ("completed_tick", row["final_tick"])):
            require(digest_value(retired[key]) == digest_value(expected_value),
                    "Actual retirement receipt changed identity or time: " + key)
        require(retired["shape_count"] == len(before["microfragment"]["installation"]["shapes"]) and
                disposal["raw_resources_empty"] is True and disposal["retained_micro_atoms_before"] == source["count"] and
                disposal["natural_material_retirement"] is False and
                atoms(disposal["inventory_after_physical_retirement"]) == source["capture"]["atoms"],
                "Physical retirement erased, duplicated or relabelled native material custody")
        results.append({
            "case_id": case, "entry_point": entry_point, "foreign_replacement_refusal": "PASS",
            "exact_complete_material_inventory": "PASS", "source_tuple_partition": "PASS",
            "world_identity_retained": str(before["world_identity"]), "compact_resource_id": str(resource),
            "compact_atoms": source["count"], "refusal_native_intervals": 0, "refusal_mechanical_segments": 0,
            "continued_native_intervals": 1, "continued_mechanical_segments": 4,
            "actual_resource_retirement": retired,
            "registry_retained_after_physical_retirement": "PASS",
            "world_disposal_scope": "Fixture asserts subsequent explicit World replacement; no live-state continuation claim",
        })
    return {
        "schema": "cybersand.m5.micro-foreign-reset-reduction.v1", "ok": True, "records": results,
        "natural_material_retirement": False, "common_405_matched_cases": "NOT_RUN",
        "source_runtime_custody": "Requires external exact-source manifests",
        "scope": "Two actual foreign-thread reset refusals; unchanged custody and time; subsequent owner progression and physical disposal",
    }


def read_report(path):
    text = Path(path).read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        return json.loads(text)
    lines = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
    require(len(lines) == 1, "Expected exactly one actual foreign-reset terminal")
    require(not any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in text.splitlines()),
            "Actual engine log contains diagnostics")
    return json.loads(lines[0])


def adverse_controls(report):
    primary = next(i for i, row in enumerate(report["records"]) if row["case_id"] == next(iter(CASES)))
    disposal = next(i for i, row in enumerate(report["records"])
                    if row["case_id"] == next(iter(CASES)) + "-disposal")
    controls = [
        ("accepted_foreign_reset", lambda r: r["records"][primary].__setitem__("reset_accepted", True)),
        ("lost_body", lambda r: r["records"][primary].__setitem__("raw_body_still_in_space", False)),
        ("changed_world", lambda r: r["records"][primary]["after"].__setitem__("world_identity", "999999")),
        ("changed_atom", lambda r: r["records"][primary]["after"]["microfragment"]["inventory"][0].__setitem__("temperature", 201)),
        ("changed_resource", lambda r: r["records"][primary].__setitem__("resource_id", "999999")),
        ("changed_native_tick", lambda r: r["records"][primary]["after"].__setitem__("tick", 2)),
        ("changed_observation_step", lambda r: r["records"][primary]["after"]["microfragment"]["observation"].__setitem__("physics_step", "1")),
        ("unbound_observation_transaction", lambda r: [r["records"][primary][state]["microfragment"]["observation"].__setitem__("transaction", "999999") for state in ("before", "after")]),
        ("unbound_observation_pose", lambda r: [r["records"][primary][state]["microfragment"]["observation"]["pose"].__setitem__(0, 999) for state in ("before", "after")]),
        ("extra_native_time", lambda r: r["records"][primary].__setitem__("final_tick", 3)),
        ("extra_mechanical_time", lambda r: r["records"][primary].__setitem__("final_physics_step", 5)),
        ("no_actual_retirement", lambda r: r["records"][disposal]["resource_retirement"].__setitem__("body_freed", False)),
        ("wrong_retirement_owner", lambda r: r["records"][disposal]["resource_retirement"].__setitem__("owner_generation", "999999")),
        ("wrong_retirement_time", lambda r: r["records"][disposal]["resource_retirement"].__setitem__("completed_tick", "999999")),
        ("lost_retired_material", lambda r: r["records"][disposal]["inventory_after_physical_retirement"].pop()),
        ("false_natural_retirement", lambda r: r["records"][disposal].__setitem__("natural_material_retirement", True)),
        ("changed_complete_census", lambda r: r["records"][primary]["after_refusal_inventory"]["complete_material_counts"].__setitem__(43, 999)),
        ("changed_canonical_capture", lambda r: r["records"][primary]["transfer"]["capture"].__setitem__("component_digest", "1")),
        ("missing_case", lambda r: r["records"].pop()),
        ("duplicate_case", lambda r: r["records"].append(copy.deepcopy(r["records"][0]))),
    ]
    refused = []
    for name, mutate in controls:
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_micro_foreign_reset(changed)
        except (ValueError, KeyError, TypeError):
            refused.append(name)
        else:
            raise ValueError("Independent reducer accepted adverse control: " + name)
    return {"adverse_controls": len(controls), "refused": refused}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    report = read_report(args.input)
    result = reduce_micro_foreign_reset(report)
    if args.self_test:
        result["adverse_controls"] = adverse_controls(report)
    rendered = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")


if __name__ == "__main__":
    main()
