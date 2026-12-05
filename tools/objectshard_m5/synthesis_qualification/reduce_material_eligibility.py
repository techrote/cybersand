"""Independent actual-owner ambient material eligibility and predebit refusal."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import digest_value, integer, require, verify_capture
from reduce_engine import (capture, close, mass_properties, rectangle_rows,
                           reduce_source_partition, reduce_transfer, vector)
from reduce_micro_material import inventory, raw_physical
from reduce_micro_foreign_reset import installed_slot


MARKER = "M5_MATERIAL_ELIGIBILITY_RESULT "
PAYLOADS = {
    "state-a": {"state_a": 1, "state_b": 0, "temperature": 200},
    "state-b": {"state_a": 0, "state_b": 1, "temperature": 200},
    "temperature": {"state_a": 0, "state_b": 0, "temperature": 201},
    "ambient": {"state_a": 0, "state_b": 0, "temperature": 200},
}
ROUTES = ("static", "dynamic", "micro")


def case_id(route, payload):
    return "M5-supp-material-eligibility-"+route+"-"+payload+"-001"


def installed_source(row, full, candidate):
    actual = row["before"]["source_resource"]
    physical = row["inspection"]["physical"]
    snapshot = row["before"]["source_snapshot"]
    source_id = digest_value(candidate["source_id"])
    for key, expected in (("id", source_id), ("generation", digest_value(candidate["source_generation"])),
                          ("session", digest_value(candidate["source_session"])),
                          ("payload_digest", digest_value(candidate["parent_payload_digest"])),
                          ("geometry_revision", digest_value(candidate["geometry_revision"])),
                          ("material_revision", digest_value(candidate["material_revision"])),
                          ("topology_revision", digest_value(candidate["topology_revision"]))):
        require(digest_value(snapshot[key]) == expected, "Captured source does not match its actual current inventory: "+key)
    require(snapshot["owns_inventory"] is True and snapshot["has_body"] is True and
            snapshot["geometry_pending"] is False and physical["verified"] is True and
            physical["frozen"] is False, "Candidate source was not an actually installed full body")
    resource, instance, space = (digest_value(actual[k]) for k in ("resource_id", "instance_id", "space_id"))
    require(min(resource, instance, space) > 0 and
            (actual["mode"], actual["layer"], actual["mask"]) == (2, 1, 1),
            "Candidate source lacks actual rigid same-space geometry")
    for key in ("resource_id", "instance_id", "space_id"):
        require(digest_value(physical[key]) == digest_value(actual[key]), "Two actual source readbacks disagree")
    require(digest_value(physical["admitted_space_id"]) == space, "Source space was not admitted")
    width = integer(snapshot["width"], "source storage width", 1, 65535)
    require(width == candidate["source_bounds"][2], "Capture source storage changed")
    points = []
    expected = set()
    for (body_id, index), payload in full.items():
        require(body_id == source_id and payload[4] == 1, "Unexpected source owner or role")
        points.append({"local_index": index, "role": payload[4]})
        expected.add((index % width, index // width))
    mass, x, y, inertia = mass_properties(points, width)
    require(mass == 18, "Source did not retain the eighteen post-cut atoms")
    for record in (actual, physical):
        close(record["mass"], mass, "actual source occupied mass")
        close(record["inertia"], inertia, "actual source occupied inertia")
        for got, wanted in zip(vector(record["com"], 2, "actual source COM"), (x, y)):
            close(got, wanted, "actual source COM")
        for got, wanted in zip(vector(record["pose"], 6, "actual source pose"), candidate["parent_pose"]):
            close(got, wanted, "captured actual source pose")
        occupied = set()
        for rx, ry, rw, rh in rectangle_rows(record["shapes"]):
            require(rw > 0 and rh > 0, "Empty installed source rectangle")
            cells = {(rx+dx, ry+dy) for dx in range(rw) for dy in range(rh)}
            require(not occupied.intersection(cells), "Overlapping installed source geometry")
            occupied.update(cells)
        require(occupied == expected, "Source has missing or phantom occupied geometry")
    return {"resource": resource, "instance": instance, "space": space}


def reduce_material_eligibility(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual material eligibility fixture failed")
    rows = report["records"]
    expected = {case_id(route, payload) for route in ROUTES for payload in PAYLOADS}
    indexed = {row["case_id"]: row for row in rows}
    require(len(rows) == len(indexed) == 12 and set(indexed) == expected, "Missing or duplicate material eligibility case")
    results = []
    for route in ROUTES:
        for name, payload in PAYLOADS.items():
            row = indexed[case_id(route, name)]
            permitted = name == "ambient"
            require(row["route"] == route and row["payload_case"] == name and row["payload"] == payload and
                    row["expected_admission"] is permitted, "Material eligibility case inputs were relabelled")
            require(row["inspection"]["ok"] is True, "No actual detached component inspection")
            candidate = capture(row["inspection"]["capture"])
            canonical = verify_capture(candidate)
            require(candidate["owns_material"] is False and len(candidate["atoms"]) == 9 and
                    candidate["digest_scheme"] == "registry-fragment-atom-fnv64-v1",
                    "Candidate lacks canonical zero-authority exact capture")
            before, after = row["before"], row["after"]
            initial, final = inventory(before["inventory"]), inventory(after["inventory"])
            require(initial["complete"][43] == 18 and initial["native"][43] == 0 and
                    initial["held"] == initial["micro"] == [] and len(initial["coherent"]) == 18 and
                    initial["complete"] == final["complete"], "Complete pre/post material census differs")
            for atom in candidate["atoms"]:
                require(atom["material"] == 43 and atom["role"] == 1 and
                        all(atom[k] == payload[k] for k in payload), "Authored state did not reach actual Registry capture")
                key = (digest_value(candidate["source_id"]), atom["source_index"])
                values = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
                require(initial["coherent"].get(key) == values, "Captured state differs from authoritative source inventory")
            for value in initial["coherent"].values():
                require(value[:5] == (43, payload["state_a"], payload["state_b"], payload["temperature"], 1),
                        "The declared pre-promotion payload was not applied to all source matter")
            actual = installed_source(row, initial["coherent"], candidate)
            for observation in (before, after):
                require(integer(observation["tick"], "native time", 0, (1 << 53)-1) ==
                        digest_value(candidate["captured_tick"]) == 1 and
                        integer(observation["physics_step"], "physical time", 0, (1 << 53)-1) == 0 and
                        integer(observation["full_body_count"], "ordinary full roster", 0, 16) == 1 and
                        integer(observation["active_full_body_count"], "active full roster", 0, 16) == 1,
                        "Material domain request consumed time or changed full-body roster")
            require(before["status"]["world_identity"] == after["status"]["world_identity"] and
                    before["status"]["native_instance_id"] == after["status"]["native_instance_id"],
                    "Material domain request changed actual World identity")
            result = row["result"]
            if not permitted:
                require(result.get("ok") is False and result.get("accepted") is False and
                        result.get("reason") == "m5_ambient_structural_redbrick_required",
                        "Unsupported payload was not explicitly refused by the common actual-owner guard")
                require(before == after and initial == final and after["status"]["phase"] == "Idle" and
                        after["status"]["enabled"] is False and row["actual_micro"] == {},
                        "Predebit refusal changed material, source/resource state, World, terrain or time")
                reduced = {"disposition": "PREDEBIT_REFUSAL", "unchanged_complete_inventory": "PASS",
                           "actual_source_resource": str(actual["resource"])}
            else:
                require(result.get("accepted") is True and result["full_body_count"] ==
                        result["active_full_body_count"] == 1, "Ambient control was not actually admitted")
                source = reduce_source_partition(result)
                require(source["capture"] == candidate, "Admitted capture differs from actual prior inspection")
                retained = dict(initial["coherent"])
                for atom in candidate["atoms"]:
                    retained.pop((digest_value(candidate["source_id"]), atom["source_index"]))
                require(final["coherent"] == retained and final["held"] == [], "Ambient debit did not partition source exactly")
                native = list(initial["native"])
                if route == "micro":
                    require(result["destination"] == "microfragment" and result["native_credit"] == [] and
                            final["micro"] == candidate["atoms"], "Ambient compact material was not credited exactly once")
                    slot = result["microfragment"]
                    resource = digest_value(slot["installation"]["resource_id"])
                    installed_slot(slot, source, resource, result["owner_generation"],
                                   result["destination_generation"], result["transaction"])
                    physical = raw_physical(row["actual_micro"], candidate, resource, source["space"], candidate["proposed_pose"])
                    reduced = {"disposition": "ACTUAL_COMPACT_ADMISSION", "physical": physical}
                else:
                    require(result["destination"] == "native_lattice" and result["dynamic"] is (route == "dynamic") and
                            final["micro"] == [], "Ambient native destination was substituted")
                    native[43] += 9
                    reduced = {"disposition": "ACTUAL_NATIVE_ADMISSION", "transfer": reduce_transfer(result)}
                require(final["native"] == native, "Ambient control changed unexpected native material")
            results.append({"case_id": row["case_id"], "canonical_capture": canonical,
                            "route": route, "payload": payload, **reduced})
    return {"schema": "cybersand.m5.material-eligibility-reduction.v1", "ok": True,
            "predebit_refusals": 9, "actual_ambient_controls": 3, "records": results,
            "scope": "Actual three-route ambient domain enforcement; preserved legacy native reference API is separate",
            "source_runtime_custody": "Requires external exact-source build and execution manifests"}


def read_report(path):
    text = Path(path).read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        return json.loads(text)
    lines = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
    require(len(lines) == 1, "Expected one actual material eligibility terminal")
    require(not any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in text.splitlines()),
            "Actual material eligibility log contains engine diagnostics")
    return json.loads(lines[0])


def adverse_controls(report):
    def selected(r, route="static", payload="state-a"):
        return next(x for x in r["records"] if x["case_id"] == case_id(route, payload))

    controls = [
        ("unsupported_payload_accepted", lambda r: selected(r)["result"].__setitem__("accepted", True)),
        ("unrelated_refusal_reason", lambda r: selected(r)["result"].__setitem__("reason", "Capacity")),
        ("relabelled_authored_state", lambda r: selected(r)["payload"].__setitem__("state_a", 0)),
        ("changed_capture_digest", lambda r: selected(r)["inspection"]["capture"].__setitem__("component_digest", "1")),
        ("changed_actual_source_resource", lambda r: selected(r)["before"]["source_resource"].__setitem__("resource_id", "0")),
        ("phantom_source_geometry", lambda r: selected(r)["before"]["source_resource"]["shapes"][0]["rectangle"].__setitem__(2, 7)),
        ("changed_actual_source_mass", lambda r: selected(r)["before"]["source_resource"].__setitem__("mass", 19)),
        ("actual_inspection_not_verified", lambda r: selected(r)["inspection"]["physical"].__setitem__("verified", False)),
        ("wrong_source_generation", lambda r: selected(r)["before"]["source_snapshot"].__setitem__("generation", 999)),
        ("native_time_consumed", lambda r: selected(r)["after"].__setitem__("tick", 2)),
        ("mechanical_time_consumed", lambda r: selected(r)["after"].__setitem__("physics_step", 1)),
        ("boolean_time_counter", lambda r: selected(r)["after"].__setitem__("physics_step", False)),
        ("refusal_lost_source_atom", lambda r: selected(r)["after"]["inventory"]["coherent_atoms"].pop()),
        ("refusal_changed_world", lambda r: selected(r)["after"]["status"].__setitem__("world_identity", "999")),
        ("refusal_started_reservation", lambda r: selected(r)["after"]["status"].__setitem__("enabled", True)),
        ("refusal_mutated_native_material", lambda r: selected(r)["after"]["inventory"]["world_material_counts"].__setitem__(43, 9)),
        ("ambient_control_refused", lambda r: selected(r, "static", "ambient")["result"].__setitem__("accepted", False)),
        ("ambient_native_geometry_missing", lambda r: selected(r, "static", "ambient")["result"].__setitem__("installed_terrain", [])),
        ("ambient_dynamic_motion_missing", lambda r: selected(r, "dynamic", "ambient")["result"].__setitem__("motion_admitted", 0)),
        ("ambient_micro_atom_missing", lambda r: selected(r, "micro", "ambient")["after"]["inventory"]["micro_atoms"].pop()),
        ("ambient_micro_shadow_space", lambda r: selected(r, "micro", "ambient")["actual_micro"].__setitem__("space_id", "999")),
        ("missing_route_case", lambda r: r["records"].pop()),
        ("duplicate_route_case", lambda r: r["records"].append(copy.deepcopy(r["records"][0]))),
    ]
    refused = []
    for name, mutate in controls:
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_material_eligibility(changed)
        except (ValueError, KeyError, TypeError):
            refused.append(name)
        else:
            raise ValueError("Independent reducer accepted adverse control: " + name)
    return {"count": len(controls), "refused": refused}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    report = read_report(args.input)
    result = reduce_material_eligibility(report)
    if args.self_test:
        result["adverse_controls"] = adverse_controls(report)
    rendered = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")


if __name__ == "__main__":
    main()
