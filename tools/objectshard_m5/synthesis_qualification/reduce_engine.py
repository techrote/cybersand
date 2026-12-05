#!/usr/bin/env python3
"""Independent reduction of actual-owner value witnesses.

This module proves what the supplied numeric observations support. Source and
runtime attribution belongs to build_and_run.py, not a caller's verified bit.
It never upgrades compact-mechanics controls to material admission, nor a
transaction subtotal to a complete World inventory.
"""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import json
import math
from pathlib import Path
from canonical import (MASK64, checked_atoms, digest_value, integer, require,
                       verify_capture, verify_exact_rectangles)


def grid_integer(value, label):
    require(type(value) in (int, float) and math.isfinite(value) and
            value == int(value) and abs(value) <= (1 << 53), "Invalid " + label)
    return int(value)


def vector(value, length, label):
    require(isinstance(value, list) and len(value) == length and
            all(type(v) in (int, float) and math.isfinite(v) for v in value),
            "Invalid " + label)
    return value


def close(actual, expected, label):
    require(type(actual) in (int, float) and math.isfinite(actual) and
            math.isclose(actual, expected, rel_tol=1e-5, abs_tol=1e-5),
            "Physical readback mismatch: " + label)


def atoms(value):
    result = copy.deepcopy(value)
    require(isinstance(result, list), "Missing atom tuples")
    for atom in result:
        require(isinstance(atom, dict), "Invalid atom tuple")
        for key in ("birth_tick", "next_due_tick"):
            atom[key] = digest_value(atom[key])
    return checked_atoms(result)


def capture(value):
    result = copy.deepcopy(value)
    result["atoms"] = atoms(result["atoms"])
    for key in ("source_bounds", "bounds"):
        result[key] = [grid_integer(v, key) for v in result[key]]
    return result


def mass_properties(value, width):
    points = [(a["local_index"] % width + .5, a["local_index"] // width + .5)
              for a in value if a["role"] in (1, 3)]
    require(bool(points), "No retained mechanical mass")
    mass = len(points)
    x = sum(v[0] for v in points) / mass
    y = sum(v[1] for v in points) / mass
    inertia = sum((px-x)**2 + (py-y)**2 + 1/6 for px, py in points)
    return [mass, x, y, inertia]


def rectangle_rows(rows):
    require(isinstance(rows, list) and len(rows) <= 32768, "Invalid installed shape roster")
    rectangles = []
    for row in rows:
        require(isinstance(row, dict) and digest_value(row["shape_rid"]) > 0,
                "Missing installed shape resource")
        rectangle = vector(row["rectangle"], 4, "installed rectangle")
        rectangles.append([grid_integer(v, "installed rectangle") for v in rectangle])
    return rectangles


def body(record, inventory, width, expected_pose, resource, instance, space,
         revision, frozen, completed_motion=False):
    require(record.get("verified") is True and record.get("frozen") is frozen,
            "Incomplete actual body observation")
    for key, expected in (("resource_id", resource), ("instance_id", instance),
                          ("admitted_space_id", space), ("geometry_revision", revision),
                          ("space_id", 0 if frozen else space)):
        require(digest_value(record[key]) == expected, "Body identity mismatch: " + key)
    actual_expected = expected_pose[:3] + [0, 0, 0] if frozen and completed_motion else expected_pose
    for actual, expected in zip(vector(record["pose"], 6, "body pose"), actual_expected):
        close(actual, expected, "source pose")
    if completed_motion:
        for actual, expected in zip(vector(record["completed_source_pose"], 6, "retained completed source motion"), expected_pose):
            close(actual, expected, "authenticated completed source motion")
    mass, x, y, inertia = mass_properties(inventory, width)
    close(record["mass"], mass, "occupied mass")
    close(record["inertia"], inertia, "occupied inertia")
    for actual, expected in zip(vector(record["com"], 2, "body COM"), (x, y)):
        close(actual, expected, "occupied COM")
    rectangles = rectangle_rows(record["shapes"])
    require(len(rectangles) <= 512, "Full coherent shape limit exceeded")
    return verify_exact_rectangles(inventory, width, rectangles)


def reduce_source_partition(record, motion_domain="stationary", material_domain=(43,)):
    require(material_domain in ((43,), (7, 43, 62)), "Unregistered material transfer domain")
    require(record.get("schema") == "cybersand.m5.actual-owner.v1" and
            record.get("ok") is True and record.get("phase") == "Complete" and
            record.get("pending") is False, "Completed actual-owner receipt required")
    require(record.get("ordinary_full_body_limit") == 16, "Changed ordinary roster limit")
    c = capture(record["capture"])
    canonical = verify_capture(c)
    require(c.get("contract_version") == 1 and
            c.get("digest_scheme") == "registry-fragment-atom-fnv64-v1" and
            c.get("owns_material") is False, "Capture authority or digest scheme mismatch")
    require(all(a["material"] in material_domain and a["state_a"] == a["state_b"] == 0 and
                a["temperature"] == 200 and a["role"] == 1 for a in c["atoms"]),
            "Outside registered ambient structural destination domain")
    before, after = record["source_before"], record["source_after"]
    require(before.get("owns_inventory") is True and after.get("owns_inventory") is True,
            "Missing authoritative retained source")
    for key, capture_key in (("id", "source_id"), ("generation", "source_generation"),
                             ("session", "source_session")):
        require(digest_value(before[key]) == digest_value(after[key]) == digest_value(c[capture_key]),
                "Source generation or session mismatch")
    require(digest_value(before["payload_digest"]) == digest_value(c["parent_payload_digest"]),
            "Parent payload identity differs from capture")
    source_before, source_after = atoms(before["atoms"]), atoms(after["atoms"])
    before_map = {a["source_index"]: a for a in source_before}
    after_map = {a["source_index"]: a for a in source_after}
    selected = {a["source_index"]: a for a in c["atoms"]}
    for index, atom in selected.items():
        expected = {**atom, "local_index": index}
        require(before_map.get(index) == expected, "Captured atom differs from actual source")
    require(after_map == {i: a for i, a in before_map.items() if i not in selected},
            "Source debit or retained payload partition mismatch")
    require(all(a["source_index"] == a["local_index"] for a in source_before + source_after),
            "Parent storage coordinates changed during debit")
    for key in ("geometry_revision", "material_revision", "topology_revision"):
        require(digest_value(before[key]) == digest_value(c[key]) and
                digest_value(after[key]) > digest_value(before[key]), "Source revision fence: " + key)
    count = len(selected)
    # Completed terrain acknowledgement resets the retired native holder.
    # Actual tuples prove debit/credit; reset counters do not prove that history.
    require(all(integer(record[key], "retired custody count "+key, 0, 256) == 0
                for key in ("held_atoms", "committed_atoms", "world_credited_atoms")),
            "Retired holder was not cleared")
    tick = grid_integer(record["tick"], "completed native tick")
    require(tick == digest_value(c["captured_tick"]),
            "Immediate completed transfer receipt required; continuation is a separate observation")
    require(digest_value(record["world_identity"]) > 0 and
            digest_value(record["transaction"]) > 0 and
            digest_value(record["destination_generation"]) > 0 and
            digest_value(record["owner_generation"]) > 0, "Missing transaction identity")
    pose = vector(c["parent_pose"], 6, "captured parent pose")
    require(motion_domain in ("stationary", "translating_native", "coherent_micro"), "Unregistered motion domain")
    if motion_domain == "stationary":
        require(all(pose[i] == 0 for i in (2, 3, 4, 5)), "Outside stationary grid-aligned domain")
    if motion_domain == "translating_native":
        require(pose[2] == pose[5] == 0, "Native moving domain forbids rotated or spinning projection")
    if motion_domain != "coherent_micro":
        grid_integer(pose[0], "parent x"); grid_integer(pose[1], "parent y")
    width = c["source_bounds"][2]
    for got, expected in zip(vector(c["parent_mass"], 4, "parent mass"), mass_properties(source_before, width)):
        close(got, expected, "captured parent mass")
    resource, instance = digest_value(record["source_resource_id"]), digest_value(record["source_object_id"])
    space = digest_value(record["physical_before"]["admitted_space_id"])
    require(min(resource, instance, space) > 0, "Missing actual physical identity")
    original_revision = digest_value(before["geometry_revision"])
    moving = motion_domain != "stationary"
    retained_pose = list(pose)
    if moving:
        old_mass, old_x, old_y, old_inertia = mass_properties(source_before, width)
        new_mass, new_x, new_y, new_inertia = mass_properties(source_after, width)
        cosine, sine = math.cos(pose[2]), math.sin(pose[2])
        dx, dy = new_x-old_x, new_y-old_y
        rx, ry = cosine*dx-sine*dy, sine*dx+cosine*dy
        retained_pose[3] -= pose[5]*ry
        retained_pose[4] += pose[5]*rx
    original = body(record["physical_before"], source_before, width, pose, resource,
                    instance, space, original_revision, False, moving)
    body(record["physical_frozen"], source_before, width, pose, resource,
         instance, space, original_revision, True, moving)
    retained = body(record["physical_after"], source_after, width, retained_pose, resource,
                    instance, space, digest_value(after["geometry_revision"]), True, moving)
    return {"capture": c, "canonical": canonical, "before": before, "after": after,
            "source_before": source_before, "source_after": source_after, "selected": selected,
            "count": count, "tick": tick, "pose": pose, "width": width,
            "resource": resource, "instance": instance, "space": space,
            "original": original, "retained": retained, "retained_pose": retained_pose,
            "motion_domain": motion_domain}


def reduce_transfer(record, motion_domain="stationary", material_domain=(43,)):
    source = reduce_source_partition(record, motion_domain, material_domain)
    c, canonical, selected = source["capture"], source["canonical"], source["selected"]
    count, tick, pose, width = (source[key] for key in ("count", "tick", "pose", "width"))
    resource, space = source["resource"], source["space"]
    original, retained = source["original"], source["retained"]
    credits = record["native_credit"]
    require(isinstance(credits, list) and len(credits) == count, "Incomplete native credit readback")
    observed_indices, positions = set(), set()
    for credit in credits:
        index = integer(credit["source_index"], "credited source index", 0, 65535)
        require(index in selected and index not in observed_indices, "Duplicate or unknown native credit")
        observed_indices.add(index)
        expected = selected[index]
        for key in ("material", "state_a", "state_b", "temperature"):
            require(type(credit[key]) is int and credit[key] == expected[key], "Native payload mismatch: " + key)
        position = (grid_integer(credit["x"], "credit x"), grid_integer(credit["y"], "credit y"))
        require(position == (int(pose[0]) + index % width, int(pose[1]) + index // width),
                "Native placement projection differs from admitted coordinates")
        require(position not in positions and credit["native_occupancy"] is False,
                "Overlapping or protected native credit")
        positions.add(position)
    coverage = Counter()
    terrain = record["installed_terrain"]
    require(isinstance(terrain, list) and bool(terrain), "Missing actual terrain installation")
    terrain_resources = set()
    for chunk in terrain:
        rid = digest_value(chunk["resource_id"])
        require(chunk.get("verified") is True and rid > 0 and rid != resource and
                rid not in terrain_resources and digest_value(chunk["space_id"]) == space and
                digest_value(chunk["instance_id"]) > 0, "Invalid terrain resource identity")
        terrain_resources.add(rid)
        for x, y, w, h in rectangle_rows(chunk["shapes"]):
            require(w > 0 and h > 0, "Invalid actual terrain shape")
            for point in positions:
                if x <= point[0] < x+w and y <= point[1] < y+h:
                    coverage[point] += 1
    require(all(coverage[p] == 1 for p in positions), "Installed terrain does not exactly cover each credit")
    if record.get("dynamic") is True:
        require(record["motion_admitted"] == count, "Native motion admission incomplete")
    return {"transaction": str(record["transaction"]), "world_identity": str(record["world_identity"]),
            "source_id": str(c["source_id"]), "component_digest": canonical["canonical_component_digest"],
            "atoms": count, "material_tuple_partition": "PASS", "retained_schedule_lineage": "PASS",
            "native_credit_payload": "PASS", "physical_source_geometry": "PASS",
            "parent_shapes_before": original, "parent_shapes_after": retained,
            "native_terrain_covers_credit": "PASS", "source_resource": str(resource),
            "admitted_space": str(space), "native_tick": tick,
            "motion_admission": "PASS" if record.get("dynamic") is True else "NOT_REQUESTED",
            "continued_motion": "NOT_PROVEN_BY_TRANSFER_RECEIPT",
            "complete_world_inventory": "NOT_PROVEN_BY_TRANSACTION_SUBTOTAL",
            "destination_schedule_lineage": "AUDIT_CAPTURE_ONLY_NOT_NATIVE_RUNTIME_IDENTITY",
            "runtime_attribution": "REQUIRES_MATCHING_BUILD_AND_EXECUTION_CUSTODY"}


def quantiles(values):
    require(isinstance(values, list) and bool(values), "Missing measured intervals")
    ordered = sorted(integer(v, "interval microseconds", 0, (1 << 63)-1) for v in values)
    def percentile(p):
        return ordered[max(0, math.ceil(len(ordered)*p)-1)] / 1000
    return {"samples": len(ordered), "p50_ms": percentile(.50), "p95_ms": percentile(.95),
            "p99_ms": percentile(.99), "worst_ms": ordered[-1]/1000,
            "scope": "whole owner interval; not isolated Rapier work or sustained loaded throughput"}


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [],
            "Actual-engine terminal did not report success")
    require(isinstance(report.get("records"), list), "Missing actual-engine specimen records")
    transfers, interruptions = [], []
    seen = set()
    for row in report["records"]:
        if "transfer" not in row:
            if str(row.get("case_id", "")).startswith("interrupted-"):
                interrupted = row["status"]
                phase = interrupted.get("phase")
                require(phase in ("CommittedHeld", "WorldCommitted") and interrupted.get("pending") is True,
                        "Invalid postcommit interruption observation")
                count = len(atoms(interrupted["capture"]["atoms"]))
                if phase == "CommittedHeld":
                    require(interrupted["held_atoms"] == interrupted["committed_atoms"] == count and
                            interrupted["world_credited_atoms"] == 0, "Committed held prefix mismatch")
                else:
                    require(interrupted["held_atoms"] == 0 and interrupted["committed_atoms"] ==
                            interrupted["world_credited_atoms"] == count, "World-credited custody double count")
                interruptions.append({"case_id": row["case_id"], "phase": phase, "atoms": count,
                                      "custody_counters": "PASS", "partial_credit_failure": "NOT_EXERCISED"})
            continue
        reduced = reduce_transfer(row["transfer"])
        key = (reduced["world_identity"], reduced["transaction"])
        require(key not in seen, "Duplicate completed transaction evidence")
        seen.add(key)
        roster = row["physical_roster"]
        require(isinstance(roster, list) and 1 <= len(roster) <= 16, "Invalid actual full body roster")
        resources = [digest_value(body["rid"]) for body in roster]
        identities = [integer(body["id"], "coherent body ID", 1, MASK64) for body in roster]
        require(len(set(resources)) == len(resources) and min(resources) > 0 and
                len(set(identities)) == len(identities) and
                all(type(body["shapes"]) is int and 0 < body["shapes"] <= 512 for body in roster),
                "Missing, duplicate or empty full body resources")
        require(int(reduced["source_resource"]) in resources,
                "Debited source was not an observed actual full body")
        for name in ("full_body_count", "active_full_body_count"):
            require(row["transfer"][name] == len(roster), "Actual full roster changed: " + name)
        require(row["initial_census"] == row["final_census"] == len(roster)*19-1,
                "Complete authored RedBrick population census mismatch")
        if len(roster) == 16:
            refusal = row["ordinary_rigid_refusal"]
            # prepare_next can finish its overall discovery scan as Busy after
            # the exact parent was conservatively deferred for the full roster.
            # Qualify the actual parent/counter/debit readback, not a fabricated
            # top-level Capacity receipt.
            require(refusal.get("outcome") in ("Busy", "Capacity") and
                    refusal.get("parent_fragment_deferred") is True and
                    refusal.get("parent_split_pending") is True and
                    refusal.get("fragment_refusal_delta") == 1 and
                    refusal.get("full_body_count") == 16 and
                    digest_value(refusal["source_payload_before"]) ==
                    digest_value(refusal["source_payload_after"]) ==
                    digest_value(row["transfer"]["capture"]["parent_payload_digest"]),
                    "Sixteen-body specimen lacks actual conservative rigid deferral")
        completed = integer(row["completed_intervals"], "completed intervals", 1, 1000000)
        after = row["after"]
        require(after["tick"] == reduced["native_tick"] + completed,
                "Native and mechanical semantic frontier mismatch")
        require(len(row["interval_usec"]) == completed,
                "Attempted interval timing incorrectly presented as completed intervals")
        if row["transfer"].get("dynamic") is True:
            lane = after["debris"]
            require(digest_value(lane["intervals"]) == completed and
                    digest_value(lane["relocations"]) > 0, "No continued authoritative debris motion")
            reduced["continued_motion"] = "AUTHORITATIVE_RELOCATION_OBSERVED"
            reduced["debris"] = {key: lane[key] for key in
                ("active", "deposited", "revoked", "contacts", "queries", "relocations", "intervals")}
        reduced.update(case_id=row["case_id"], actual_full_body_count=len(roster),
                       ordinary_capacity_relief="PASS" if len(roster) == 16 else "NOT_REQUESTED",
                       complete_redbrick_census="PASS", complete_world_inventory="OTHER_MATERIALS_NOT_EXPORTED",
                       completed_intervals=completed, mechanical_segments=row["segments"],
                       interval_timing=quantiles(row["interval_usec"]))
        transfers.append(reduced)
    require(bool(transfers), "No independently reducible completed actual transfer")
    return {"schema": "cybersand.m5.synthesis-independent-reduction.v1", "ok": True,
            "transfer_count": len(transfers), "transfers": transfers, "interruptions": interruptions,
            "canonical_fixture_registry": "405_MATCHED_CASES_REMAIN_NOT_RUN",
            "microfragment_material_admission": "NOT_PROVEN_BY_COMPACT_MECHANICS_CONTROLS",
            "overall_physical_fidelity": "INCONCLUSIVE",
            "source_runtime_custody": "REQUIRES_EXTERNAL_BUILD_AND_EXECUTION_RECEIPTS",
            "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = reduce_report(json.loads(args.input.read_text(encoding="utf-8")))
    encoded = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(encoded, encoding="utf-8")
    else:
        print(encoded, end="")


if __name__ == "__main__":
    main()
