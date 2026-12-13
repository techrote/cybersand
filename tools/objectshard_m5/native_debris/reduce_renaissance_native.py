#!/usr/bin/env python3
"""Independent native Renaissance custody, live-motion and source-write oracle.

Consumes detached observations only. The historical default RedBrick transfer
oracle is unchanged; this version explicitly registers ambient Wood/RedBrick/
SteelPlate and no chemical transformations. Source/runtime authenticity remains
an external exact-input build/launch gate.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "synthesis_qualification"))
from canonical import digest_value, integer, require
from metrics import timing
from reduce_engine import atoms, grid_integer, reduce_transfer, vector
from reduce_lifecycle import counts
from reduce_native_population import full_roster

MATERIALS = (7, 43, 62)
MARKER = "M5_RENAISSANCE_NATIVE "
MAX_EXACT = (1 << 53)-1


def amount(value, label, minimum=0, maximum=MAX_EXACT):
    return integer(value, label, minimum, maximum)


def owner_identity(status):
    result = tuple(digest_value(status[key]) for key in
                   ("world_identity", "world_incarnation", "owner_generation",
                    "native_instance_id", "motion_lane_generation"))
    require(min(result) > 0, "Missing actual native World/owner/lane identity")
    return result


def snapshot_payload(snapshot):
    width = amount(snapshot["width"], "source width", 1, 16384)
    height = amount(snapshot["height"], "source height", 1, 16384)
    require(width*height <= 16384 and snapshot["owns_inventory"] is True, "Invalid authoritative source storage")
    arrays = {}
    for key in ("materials", "states_a", "states_b", "temperature", "roles", "incarnations"):
        value = snapshot[key]
        value = json.loads(value) if isinstance(value, str) else value
        require(isinstance(value, list) and len(value) == width*height, "Incomplete source payload array: "+key)
        arrays[key] = value
    result = {}
    for index, value in enumerate(arrays["materials"]):
        material = amount(value, "source material", 0, 255)
        if not material:
            continue
        result[index] = (material,
            amount(arrays["states_a"][index], "source state A", 0, 65535),
            amount(arrays["states_b"][index], "source state B", 0, 255),
            grid_integer(arrays["temperature"][index], "source temperature"),
            amount(arrays["roles"][index], "source role", 1, 3),
            amount(arrays["incarnations"][index], "source incarnation", 1, (1 << 32)-1))
    require(sum(v[4] == 1 for v in result.values()) == amount(snapshot["structural"], "source structural population"),
            "Source structural count differs from actual payload")
    return result


def coherent_identities(observation):
    result = {}
    for body in observation["coherent"]:
        identifier, generation = digest_value(body["id"]), digest_value(body["generation"])
        require(identifier > 0 and generation > 0 and identifier not in result,
                "Missing or repeated coherent material identity")
        result[identifier] = generation
    require(len(result) == 16, "Complete sixteen-body coherent identity cohort required")
    return result


def inventory(observation, expected_identities=None):
    result = counts(observation["native_material_counts"])
    identities = coherent_identities(observation)
    if expected_identities is not None:
        require(identities == expected_identities, "Coherent identity/generation cohort changed")
    coherent = observation["coherent"]
    require(isinstance(coherent, list) and len(coherent) == 16,
            "Complete sixteen-body authoritative inventory required")
    for body in coherent:
        require(body["owns_inventory"] is True and digest_value(body["material_revision"]) > 0,
                "Stale, repeated or non-owning coherent inventory")
        cells = body["materials"]
        if isinstance(cells, str):
            cells = json.loads(cells)  # Godot PackedByteArray representation.
        require(isinstance(cells, list) and 0 < len(cells) <= 16384,
                "Missing complete coherent material storage")
        for cell in cells:
            material = amount(cell, "coherent material", 0, 255)
            if material:
                result[material] += 1
    held = observation["held_inventory"]
    require(isinstance(held, list) and not held, "Completed interval retained unexpected committed custody")
    return result


def motion(status):
    lane = status["debris"]
    cells = status["motion"]
    require(isinstance(cells, list), "Missing actual motion cohort")
    active = digest_value(lane["active"])
    require(active == len(cells) == digest_value(status["motion_active"]) <= 4096,
            "Detached native claim count differs from actual roster")
    require(status.get("motion_held") is False and status.get("pending") is False,
            "Completed World is held or has pending transfer custody")
    result, positions = {}, set()
    momentum = [0, 0]
    for cell in cells:
        serial = digest_value(cell["serial"])
        material = amount(cell["material"], "native moving material", 1, 255)
        require(serial > 0 and serial not in result and material in MATERIALS,
                "Duplicate motion serial or unregistered material")
        point = tuple(grid_integer(x, "native claim coordinate") for x in
                      vector(cell["position"], 2, "native claim position"))
        velocity = tuple(grid_integer(x, "native q256 velocity") for x in
                         vector(cell["velocity_q"], 2, "native claim velocity"))
        require(point not in positions and 0 <= point[0] < 512 and 0 <= point[1] < 256,
                "Duplicate or out-of-bounds native position")
        require(all(-2048 <= v <= 2048 for v in velocity), "Native velocity exceeds declared bound")
        positions.add(point)
        result[serial] = (point, velocity, material)
        momentum[0] += velocity[0]
        momentum[1] += velocity[1]
    signed = {key: grid_integer(lane[key], "momentum "+key) for key in
              ("launch_x", "launch_y", "gravity_y", "clamp_y",
               "contact_x", "contact_y", "revoked_x", "revoked_y")}
    require(momentum == [signed["launch_x"]+signed["contact_x"]+signed["revoked_x"],
                         signed["launch_y"]+signed["gravity_y"]+signed["clamp_y"]+
                         signed["contact_y"]+signed["revoked_y"]],
            "Native q256 represented momentum does not close")
    admitted, deposited, revoked = (digest_value(lane[k]) for k in ("admitted", "deposited", "revoked"))
    require(admitted == active+deposited+revoked and revoked == 0,
            "Native admissions/retirements do not close or unaffected motion was revoked")
    require(digest_value(status["motion_frontier"]) == amount(status["tick"], "native frontier"),
            "Native lane and World have different completed frontiers")
    return result


def preserve(before, after):
    earlier = motion(before) if "debris" in before else {}
    later = motion(after)
    require(all(later.get(key) == value for key, value in earlier.items()),
            "Further edit or credit altered earlier motion")
    if earlier:
        require(owner_identity(before) == owner_identity(after), "Further release changed owner/lane identity")
        require(before["tick"] == after["tick"], "Representation transfer advanced native time")
    return set(later)-set(earlier)


def direct_claims(sample):
    claims = motion(sample["status"])
    readbacks = sample["native_readback"]
    require(isinstance(readbacks, list) and len(readbacks) == len(claims),
            "Incomplete independent actual native material readbacks")
    seen = set()
    for cell in readbacks:
        serial = digest_value(cell["serial"])
        require(serial in claims and serial not in seen, "Unknown or duplicate independent native readback")
        seen.add(serial)
        point = (amount(cell["x"], "actual native x", 0, 511),
                 amount(cell["y"], "actual native y", 0, 255))
        require(point == claims[serial][0] and amount(cell["material"], "actual native material", 1, 255) == claims[serial][2],
                "Claim differs from actual World material/coordinate")
        require((amount(cell["state_a"], "actual native state A", 0, 65535),
                 amount(cell["state_b"], "actual native state B", 0, 255),
                 grid_integer(cell["temperature"], "actual temperature"),
                 amount(cell["mask"], "actual protected occupancy", 0, 65535)) == (0, 0, 200, 0),
                "Native payload state or protected occupancy changed")
    return claims


def check_transfer(receipt, previous, material=None, expected_atoms=9):
    reduced = reduce_transfer(receipt, material_domain=MATERIALS)
    require(expected_atoms in (9, 256) and receipt["dynamic"] is True and reduced["atoms"] == expected_atoms,
            "Registered bounded moving transfer required")
    captured = atoms(receipt["capture"]["atoms"])
    if material is not None:
        require(all(a["material"] == material for a in captured), "Source transferred wrong registered material")
    added = preserve(previous, receipt)
    require(len(added) == expected_atoms, "Exact new native claim cohort not installed")
    observed = motion(receipt)
    credits = {(grid_integer(c["x"], "credit x"), grid_integer(c["y"], "credit y")):
               amount(c["material"], "credited material", 1, 255) for c in receipt["native_credit"]}
    require({observed[k][0]: observed[k][2] for k in added} == credits,
            "New motion identities differ from actual native credit")
    return reduced, added


def cut_inventory(cut, expected):
    before, after = counts(cut["counts_before"]), counts(cut["counts_after"])
    require(before == expected == inventory(cut["inventory_before"]), "Pre-cut complete inventory differs")
    material = amount(cut["material"], "explicit erase material", 1, 255)
    require(material in MATERIALS and cut["ok"] is True, "Unregistered explicit structural erase")
    expected = list(expected)
    expected[material] -= 1
    require(after == expected == inventory(cut["inventory_after"]), "Structural erase changed more than its one actual cell")
    before_source, after_source = cut["source_before"], cut["source_after"]
    left, right = snapshot_payload(before_source), snapshot_payload(after_source)
    index = amount(cut["index"], "explicit body-local cut index", 0, 16383)
    require(index in left and left[index][:5] == (material, 0, 0, 200, 1) and
            right == {i: value for i, value in left.items() if i != index},
            "Cut did not remove exactly the selected structural payload")
    if "debris" in cut["motion_before"]:
        preserve(cut["motion_before"], cut["motion_after"])
    return expected


def samples(row, transfers, inventory_at_tick):
    values = row["samples"]
    require(isinstance(values, list) and 1 <= len(values) <= 400, "Missing bounded loaded interval population")
    first_tick = amount(transfers[0]["tick"], "first admission frontier")
    first_identity = owner_identity(transfers[0])
    coherent = coherent_identities(row["initial_material_readback"])
    permitted, retired, previous = {}, set(), {}
    transfer_by_tick = {}
    for transfer in transfers:
        transfer_by_tick.setdefault(amount(transfer["tick"], "admission tick"), []).append(transfer)
    elapsed, native_ns, motion_ns, publication_ns = [], [], [], []
    direct, observed_workers = 0, []
    for offset, sample in enumerate(values, 1):
        tick = amount(sample["tick"], "completed sample tick")
        require(tick == first_tick+offset and sample.get("ok") is True and
                amount(sample["segments"], "mechanical segments", 1, 16) == 4 and
                amount(sample["full_body_count"], "full coherent population", 1, 16) == 16,
                "Missing/duplicated interval or changed mechanical cohort")
        for admission in transfer_by_tick.get(tick-1, []):
            admitted_motion = motion(admission)
            for serial, value in admitted_motion.items():
                require(serial not in retired, "Retired motion identity reused")
                permitted[serial] = value[2]
            previous = admitted_motion
        observed = direct_claims(sample)
        require(owner_identity(sample["status"]) == first_identity, "Loaded interval changed actual owner/World/lane")
        require(sample["status"]["tick"] == tick and digest_value(sample["status"]["debris"]["intervals"]) == offset,
                "Lane interval count differs from native semantic frontier")
        observed_workers.append(amount(sample["workers_observed"], "actual participating workers", 0, 6))
        require(all(serial in permitted and permitted[serial] == data[2] and serial not in retired
                    for serial, data in observed.items()), "Unknown, changed or resurrected live material claim")
        retired.update(set(previous)-set(observed))
        previous = observed
        require(counts(sample["material_counts"]) == inventory(sample["material_readback"], coherent) == inventory_at_tick(tick),
                "Independent complete native/coherent inventory does not close")
        direct += len(observed)
        elapsed.append(amount(sample["interval_usec"], "actual owner interval microseconds"))
        for target, key in ((native_ns, "native_ns"), (motion_ns, "motion_ns"), (publication_ns, "publication_ns")):
            target.append(digest_value(sample["status"]["debris"][key])/1000)
    final = row["final_status"]
    require(final == values[-1]["status"] and not motion(final) and
            digest_value(final["debris"]["deposited"]) == len(permitted),
            "Actual final natural deposition is incomplete")
    return {"completed_intervals": len(values), "independent_native_payload_readbacks": direct,
            "admitted_native_cells": len(permitted), "completed_ticks_per_measured_second":
                len(values)*1_000_000/sum(elapsed) if sum(elapsed) else None,
            "actual_participating_workers_min": min(observed_workers),
            "actual_participating_workers_max": max(observed_workers),
            "owner_interval": timing(elapsed, "direct owner call; diagnostics excluded"),
            "native_world_tick": timing(native_ns, "nested inside owner call; never add to owner duration"),
            "native_motion": timing(motion_ns, "nested inside owner call"),
            "native_publication": timing(publication_ns, "nested inside owner call")}


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual-engine native Renaissance did not pass")
    require(report.get("canonical_405_matched_cases") == "NOT_RUN", "Supplementary witness mislabelled as common-corpus coverage")
    completed = report["completed_transfers"]
    require(isinstance(completed, list) and len(completed) == 12, "Incomplete expected actual transfer population")
    published = {}
    for row in completed:
        receipt = row["transfer"]
        key = (digest_value(receipt["world_identity"]), digest_value(receipt["transaction"]))
        require(key not in published, "Duplicate completed transfer receipt")
        published[key] = receipt
    records = report["records"]
    expected_ids = {"renaissance-native-continuing-materials-w1", "renaissance-native-continuing-materials-w4",
                    "renaissance-native-continuing-same-parent", "renaissance-native-simultaneous-population-1024"}
    require(isinstance(records, list) and len(records) == 4 and {r["case_id"] for r in records} == expected_ids,
            "Missing or unexpected native actual-engine specimen")
    result, consumed = [], set()
    for row in records:
        initial, final = counts(row["initial_material_counts"]), counts(row["final_material_counts"])
        coherent = coherent_identities(row["initial_material_readback"])
        require(initial == inventory(row["initial_material_readback"], coherent) and
                final == inventory(row["final_material_readback"], coherent),
                "Initial/final complete independent inventory differs")
        require(set(coherent) == {amount(body["id"], "physical coherent ID", 1) for body in row["physical_full_roster"]},
                "Material-owning identities differ from actual physical full-body roster")
        transfers = []
        checkpoints = []
        if row["case_id"].startswith("renaissance-native-continuing-materials-"):
            transitions = row["transitions"]
            require(len(transitions) == 3 and [t["cut"]["material"] for t in transitions] == [43, 7, 62],
                    "Missing independently admitted structural materials")
            expected = list(initial)
            for index, transition in enumerate(transitions):
                cut = transition["cut"]
                expected = cut_inventory(cut, expected)
                receipt = transition["transfer"]
                require(transition["prior_motion"] == cut["motion_after"], "Unobserved mutation between cut and transfer")
                reduced, added = check_transfer(receipt, transition["prior_motion"], cut["material"])
                require(digest_value(receipt["capture"]["source_id"]) == amount(cut["id"], "cut parent ID", 1),
                        "Transfer source differs from actually cut parent")
                actual_source = atoms(receipt["source_before"]["atoms"])
                require(snapshot_payload(cut["source_after"]) == {a["source_index"]: tuple(a[k] for k in
                    ("material", "state_a", "state_b", "temperature", "role", "incarnation")) for a in actual_source},
                    "Recaptured transfer does not use the exact post-cut source payload")
                require(all(digest_value(cut["source_after"][key]) == digest_value(receipt["source_before"][key])
                    for key in ("id", "generation", "session", "material_revision", "geometry_revision", "topology_revision", "payload_digest")),
                    "Post-cut source identity/revisions differ from actual transfer source")
                require(receipt["tick"] == cut["native_tick"] and len(motion(receipt)) == 9*(index+1),
                        "Transfer changed time or failed simultaneous native population")
                full_roster(row, receipt, 16)
                transfers.append(receipt)
                checkpoints.append((amount(receipt["tick"], "cut/admission tick"), list(expected)))
            require(final == expected, "Continuing explicit cuts did not close complete final inventory")
            def at_tick(tick):
                return [values for frontier, values in checkpoints if frontier < tick][-1]
        elif row["case_id"] == "renaissance-native-continuing-same-parent":
            first, second = row["first_transfer"], row["second_transfer"]
            check_transfer(first, {}, 43)
            check_transfer(second, first, 43)
            require(first["tick"] == second["tick"] and
                    digest_value(first["capture"]["source_id"]) == digest_value(second["capture"]["source_id"]) and
                    digest_value(second["capture"]["material_revision"]) > digest_value(first["capture"]["material_revision"]) and
                    first["source_after"] == second["source_before"],
                    "Same parent not recaptured from actual preceding retained inventory")
            full_roster(row, first, 16)
            full_roster(row, second, 16)
            require(initial == final, "Same-parent releases changed complete per-material inventory")
            transfers = [first, second]
            def at_tick(tick):
                return initial
        else:
            require(row["experimental_claim_limit"] == 4096 and row["atoms_per_transfer"] == 256 and
                    row["peak_native_claims"] == 1024 and initial == final,
                    "Unqualified capacity change or incomplete large-population custody")
            transitions = row["transitions"]
            require(isinstance(transitions, list) and len(transitions) == 4, "Missing four actual large native releases")
            for index, transition in enumerate(transitions):
                receipt = transition["transfer"]
                check_transfer(receipt, transition["prior_motion"], 43, 256)
                require(len(motion(receipt)) == (index+1)*256, "Large release failed simultaneous active cohort")
                if index:
                    prior, previous = transition["prior_motion"], transfers[-1]
                    require(owner_identity(prior) == owner_identity(previous) and
                            prior["tick"] == previous["tick"] and motion(prior) == motion(previous) and
                            digest_value(prior["transaction"]) == digest_value(previous["transaction"]),
                            "Unobserved activity between same-frontier large releases")
                full_roster(row, receipt, 16)
                transfers.append(receipt)
            require(len({digest_value(t["capture"]["source_id"]) for t in transfers}) == 4 and
                    len({t["tick"] for t in transfers}) == 1, "Large release did not use distinct parents at one frontier")
            def at_tick(tick):
                return initial
        for receipt in transfers:
            key = (digest_value(receipt["world_identity"]), digest_value(receipt["transaction"]))
            require(key in published and key not in consumed and published[key] == receipt,
                    "Actual transfer not uniquely bound to its observation")
            consumed.add(key)
        durations = [amount(value["admission_usec"], "complete synchronous admission duration")
                     for value in row.get("transitions", [])]
        result.append({"case_id": row["case_id"], "actual_full_bodies": 16, "transfers": len(transfers),
                       "complete_material_custody": "PASS", "continuing_native_claims": "PASS",
                       "complete_admission": timing(durations, "complete synchronous request_m5_transfer; includes native stages")
                           if durations else "NOT_INSTRUMENTED",
                       **samples(row, transfers, at_tick)})
    require(consumed == set(published), "Orphan completed transfer evidence")
    return {"schema": "cybersand.m5.renaissance-native-reduction.v1", "ok": True, "records": result,
            "material_domain": list(MATERIALS), "transfer_count": len(consumed),
            "common_405_matched_cases": "NOT_RUN", "chemical_continuity": "NOT_PROVEN_BY_THIS_SPECIMEN",
            "rigid_body_physical_equivalence": "NOT_PROVEN_BY_EXACT_MATERIAL_CUSTODY",
            "source_runtime_custody": "REQUIRES_MATCHING_BUILD_AND_LAUNCH_RECEIPTS", "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def adverse_controls(report):
    reduce_report(report)
    def mutate_payload(d):
        d["records"][0]["samples"][0]["native_readback"][0]["material"] = 3
    def mutate_motion_material(d):
        d["records"][0]["samples"][0]["status"]["motion"][0]["material"] = 7
    def lose_prior(d):
        d["records"][0]["transitions"][1]["transfer"]["motion"].pop(0)
    controls = {
        "unknown-native-material": mutate_payload,
        "changed-native-motion-material": mutate_motion_material,
        "lost-earlier-motion": lose_prior,
        "false-census": lambda d: d["records"][0]["samples"][0]["material_counts"].__setitem__(43, 0),
        "missing-source-inventory": lambda d: d["records"][0]["samples"][0]["material_readback"]["coherent"].pop(),
        "protected-native-claim": lambda d: d["records"][0]["samples"][0]["native_readback"][0].__setitem__("mask", 1),
        "native-temperature-aba-hidden": lambda d: d["records"][0]["samples"][0]["native_readback"][0].__setitem__("temperature", 201),
        "duplicated-completed-interval": lambda d: d["records"][0]["samples"].insert(1, copy.deepcopy(d["records"][0]["samples"][0])),
        "stale-recaptured-source": lambda d: d["records"][2]["second_transfer"]["capture"].__setitem__("material_revision", d["records"][2]["first_transfer"]["capture"]["material_revision"]),
        "missing-physical-source": lambda d: d["records"][0]["physical_full_roster"][0].__setitem__("rid", "0"),
    }
    results = []
    for name, mutate in controls.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError, KeyError, TypeError, IndexError):
            results.append({"case": name, "refused": True})
        else:
            raise ValueError("Adverse evidence incorrectly accepted: "+name)
    return results


def load_report(path):
    raw = path.read_text(encoding="utf-8", errors="strict")
    if raw.lstrip().startswith("{"):
        return json.loads(raw)
    values = [json.loads(line.split(MARKER, 1)[1]) for line in raw.splitlines() if MARKER in line]
    require(len(values) == 1, "Exactly one native Renaissance terminal record required")
    return values[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--adverse-controls", action="store_true")
    args = parser.parse_args()
    report = load_report(args.input)
    reduced = reduce_report(report)
    if args.adverse_controls:
        reduced["adverse_controls"] = adverse_controls(report)
    result = json.dumps(reduced, indent=2, sort_keys=True)+"\n"
    if args.output:
        args.output.write_text(result, encoding="utf-8")
    else:
        print(result, end="")


if __name__ == "__main__":
    main()
