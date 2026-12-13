"""Independent moving recut -> natural native retirement -> recut slot reuse.

Reuses unchanged exact partition, actual geometry and natural retirement
predicates. No trajectory-equivalence or broader retirement tolerance.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
import math
from pathlib import Path
from canonical import digest_value, require
from reduce_engine import atoms, capture, close
from reduce_compact_recut import geometry, plan, whole_retirement
from reduce_compact_envelope_reuse import direct_native
from reduce_dynamic_destruction import compact_transfer, full_resource_key, selected_transfer, snapshot
from reduce_matched_contacts import source_atoms
from reduce_micro_retirement import reduce_retirement
from reduce_micro_roster import roster_inventory

MARKER = "M5_RECUT_RETIREMENT_REUSE_RESULT "


def read_log(path):
    result = None
    for line in path.open(encoding="utf-8"):
        require(not line.lstrip().startswith(("SCRIPT ERROR:", "ERROR:", "FATAL:")), "Actual-engine error retained")
        if line.startswith(MARKER):
            require(result is None, "Duplicate terminal")
            result = json.loads(line[len(MARKER):])
    require(result is not None, "Missing terminal")
    return result


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and len(report["records"]) == 1,
            "Actual recut/retirement/reuse chain failed")
    case = report["records"][0]
    require(case["case_id"] == "M5-R2-recut-natural-retirement-recut-reuse-001" and
            report["checks"] == 541 + len(case["extra_rest_intervals"]), "Registered actual assertion population changed")
    prep = case["preparation"]; initial = prep["authored"]; active = {}
    inv, _ = snapshot(initial, active, actual_key="actual")
    native = [0] * 256; native[1] = 2048
    total = native.copy(); total[43] = 346
    require(inv["complete"] == total and inv["native"] == native and len(inv["full"]) == 346 and
            (initial["tick"], initial["physics_step"]) == (1, 0), "Exact authored source/terrain population changed")
    full = dict(inv["full"]); sinks = 0; intervals = 0; snapshots = 0
    generations, resources, freed = set(), set(), set()
    observed_contacts = {}; admitted_parents = set(); splits = []

    def observe(row):
        nonlocal snapshots
        got, _ = snapshot(row, active, actual_key="actual")
        require(got["full"] == full and got["native"] == native and got["complete"] == total and
                full_resource_key(row) == full_resource_key(initial), "Material census or full resource identity changed")
        require(len(row["native_shards"]) == len(row["full_physical"]) == 16, "Incomplete independent full roster")
        for current in row["full_physical"]:
            identity = digest_value(current["id"])
            shard = next(s for s in row["native_shards"] if digest_value(s["id"]) == identity)
            payload = source_atoms(shard)
            require(payload == {index: value for (owner, index), value in full.items() if owner == identity},
                    "Full native carrier arrays disagree with independent census")
            geometry(current["physical"], [(index % shard["width"], index // shard["width"]) for index in payload])
        accounting = row["accounting"]
        require(accounting["authored_created"][43] == 346 and accounting["authored_destroyed"][43] == sinks,
                "Exact authored sources or sinks changed")
        for material in range(1, 256):
            net = sum(accounting[key][material] for key in ("setup_created", "authored_created", "world_tick_delta", "created"))
            net -= sum(accounting[key][material] for key in ("authored_destroyed", "destroyed", "expired", "reset_disposed"))
            require(net == total[material], "Lifetime material accounting disagrees")
        refs = sum(len(p["shapes"]) for p in row["actual"])
        dimensions = {tuple(shape["half_extents"]) for p in row["actual"] for shape in p["shapes"]}
        require(row["helper"].get("pooled_shape_references", 0) == refs and
                row["helper"].get("pooled_shapes", 0) == len(dimensions) and
                row["helper"].get("authoritative_material_cells", 0) == 0, "Physical shape pool or material authority changed")
        require(not freed.intersection(digest_value(p["resource_id"]) for p in row["actual"]), "A freed actual RID remains live")
        for p in row["actual"]:
            item = next(a for a in active.values() if a["resource"] == digest_value(p["resource_id"]))
            require(digest_value(p["destination_generation"]) == item["generation"] and
                    digest_value(p["component_digest"]) == digest_value(item["capture"]["component_digest"]),
                    "Actual helper identity differs from material owner")
            if p["contacts"]:
                observed_contacts.setdefault(item["resource"], set()).add(row["physics_step"])
        snapshots += 1
        return got

    def same_time(a, b):
        require((a["tick"], a["physics_step"]) == (b["tick"], b["physics_step"]), "A transaction consumes simulation time")

    def advance(before, entry):
        nonlocal intervals
        require(entry["receipt"].get("accepted") is True, "Continuing owner interval refused")
        row = entry["after"]; observe(row)
        require(row["tick"] == before["tick"] + 1 and row["physics_step"] == before["physics_step"] + 4,
                "Skipped, duplicated or relabelled completed interval")
        intervals += 1
        return row

    def admit(before, original, after):
        observe(before)
        receipt = selected_transfer(original); tx = digest_value(receipt["transaction"])
        rid = digest_value(receipt["microfragment"]["observation"]["resource_id"])
        actual = next(p for p in after["actual"] if digest_value(p["resource_id"]) == rid)
        item = compact_transfer(receipt, actual); parent = digest_value(item["capture"]["source_id"])
        item["parent_id"] = parent
        require(item["slot"] == 0 and len(item["capture"]["atoms"]) == 15 and parent not in admitted_parents,
                "Independent fifteen-cell parent admission changed")
        require(tx not in active and rid not in resources and item["generation"] not in generations, "Resource or generation reused")
        for atom in item["capture"]["atoms"]:
            expected = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
            require(full.pop((parent, atom["source_index"]), None) == expected, "Source debit differs from exact compact credit")
        active[tx] = item; resources.add(rid); generations.add(item["generation"]); admitted_parents.add(parent)
        observe(after); same_time(before, after)
        return item

    def separate(before, rows, parent):
        require(len(rows) == 13, "Bounded parent separation population changed")
        mass = sum(key[0] == parent for key in full)
        for index, entry in enumerate(rows):
            commands = entry["commands"]
            if index in (0, 12):
                require(len(commands) == 1 and commands[0]["kind"] == "impulse" and
                        commands[0]["body_id"] == parent and commands[0]["torque"] == 0.0,
                        "Unregistered parent command")
                impulse = [float(x.strip()) for x in commands[0]["impulse"].strip("()").split(",")]
                require(impulse == [(-60 if index == 0 else 60) * mass, 0], "Parent separation impulse changed")
            else:
                require(commands == [], "Additional physical input during unforced continuation")
            before = advance(before, entry)
        return before

    def recut(record):
        nonlocal sinks
        before, receipt, after = record["before"], record["receipt"], record["after"]
        observe(before)
        split = receipt["compact_split"]
        require(receipt.get("accepted") is True and split["phase"] == "Complete" and split["pending"] is False,
                "Actual recut did not complete")
        prepared = copy.deepcopy(split); prepared.update(phase="Prepared", pending=True)
        reduced = plan(prepared, before)
        require(reduced["source_atoms"] == 15 and reduced["child_atoms"] == [7, 7] and
                abs(split["source"]["pose"][4]) > 1 and abs(split["source"]["pose"][5]) < 1e-5,
                "Recut is not the registered moving ambient RedBrick case")
        tx = digest_value(split["source"]["transaction"]); old = active.pop(tx)
        require(old["slot"] == split["source_slot"] and old["capture"]["atoms"] == atoms(split["source_atoms"]),
                "Wrong authoritative compact selected for recut")
        retired = split["source_retirement"]
        require(all(retired.get(key) is True for key in ("body_freed", "slot_released", "derived_shape_references_released",
                                                        "native_material_partition_committed")) and
                retired["natural_material_retirement"] is False and digest_value(retired["resource_id"]) == old["resource"] and
                digest_value(retired["destination_generation"]) == old["generation"] and digest_value(retired["transaction"]) == tx,
                "Recut source RID/shape acknowledgement missing")
        freed.add(old["resource"]); sinks += 1; total[43] -= 1
        children = []
        for child in split["children"]:
            captured = capture(child); slot = after["m5"]["microfragments"][child["slot"]]; observation = slot["observation"]
            resource = digest_value(observation["resource_id"]); generation = digest_value(captured["destination_generation"])
            child_tx = digest_value(captured["transaction"])
            require(resource not in resources and generation not in generations and child_tx not in active,
                    "Child resource or destination generation reused")
            for got, wanted in zip(observation["pose"], captured["proposed_pose"]): close(got, wanted, "actual child motion")
            item = {"capture": captured, "slot": child["slot"], "resource": resource, "space": old["space"],
                    "generation": generation, "observation": observation}
            active[child_tx] = item; resources.add(resource); generations.add(generation); children.append(item)
        require(not after["m5"]["microfragments"][old["slot"]]["active"] and
                not after["m5"]["microfragments"][old["slot"]]["retirement_pending"], "Recut source slot did not release")
        for other in active.values():
            if other not in children:
                require(before["m5"]["microfragments"][other["slot"]] == after["m5"]["microfragments"][other["slot"]],
                        "Recut altered another compact owner")
        observe(after); same_time(before, after)
        reduced.update(source_slot=old["slot"], source_resource=str(old["resource"]),
                       child_generations=[child["generation"] for child in children])
        splits.append(reduced)
        return children

    observe(initial)
    require(len(prep["cuts"]) == 2 and prep["launch"].get("accepted") is True, "Authored cuts or actual launch missing")
    for cut in prep["cuts"]:
        receipt = cut["receipt"]
        require(receipt.get("ok") is True and receipt["operation"] == "erase" and cut["installed"].get("accepted") is True,
                "Authored source sink refused")
        require(full.pop((digest_value(receipt["owner"]), receipt["cell"]), None) == (43, 0, 0, 200, 1, 2),
                "Bridge removal is not the exact original material")
        sinks += 1; total[43] -= 1
    require((prep["transfer_before"]["tick"], prep["transfer_before"]["physics_step"]) == (2, 4), "Actual launch time missing")
    intervals += 1
    first = admit(prep["transfer_before"], prep["transfer"], prep["transfer_after"])
    previous = separate(prep["transfer_after"], prep["separation"], first["parent_id"])
    same_time(previous, case["first_recut"]["before"])
    children = recut(case["first_recut"]); natural = children[0]; previous = case["first_recut"]["after"]
    require(case["falling_retirement_refusal"].get("accepted") is False and
            case["falling_retirement_refusal"].get("reason") == "Unsupported", "Moving retirement was silently admitted")
    require(len(case["fall_intervals"]) == 120 and len(case["fall_rows"]) == 21, "Unforced fall observation population changed")
    wanted_steps = []
    for index, entry in enumerate(case["fall_intervals"]):
        require(entry["accepted"] is True and entry["tick"] == previous["tick"] + index + 1 and
                entry["physics_step"] == previous["physics_step"] + 4 * (index + 1) and entry["owner_usec"] >= 0,
                "Incomplete or duplicated falling interval")
        if index % 6 == 0 or index == 119: wanted_steps.append((entry["tick"], entry["physics_step"]))
    for row, clock in zip(case["fall_rows"], wanted_steps):
        observe(row); require((row["tick"], row["physics_step"]) == clock, "Falling snapshot cadence changed")
    intervals += 120; previous = case["fall_rows"][-1]
    same_time(previous, case["second_transfer_before"])
    second = admit(case["second_transfer_before"], case["second_transfer"], case["second_transfer_after"])
    previous = separate(case["second_transfer_after"], case["second_separation"], second["parent_id"])
    capacity = case["capacity"]; same_time(previous, capacity["before"])
    require(len(active) == 3 and capacity["receipt"].get("accepted") is False and
            capacity["receipt"].get("reason") == "Capacity", "Insufficient two-child slot capacity was not refused")
    observe(capacity["before"]); observe(capacity["after"]); same_time(capacity["before"], capacity["after"])
    require(capacity["before"]["inventory"] == capacity["after"]["inventory"] and
            capacity["before"]["raw_resources"] == capacity["after"]["raw_resources"], "Capacity refusal changed custody")
    attempts = case["rest_attempts"]; require(1 <= len(attempts) <= 31, "Missing bounded retirement attempts")
    require(len(case["extra_rest_intervals"]) == 4 * (len(attempts) - 1), "Refused rest attempts lost their exact waiting population")
    for index, attempt in enumerate(attempts):
        same_time(previous, attempt["before"]); observe(attempt["before"]); observe(attempt["after"])
        same_time(attempt["before"], attempt["after"])
        require(attempt["receipt"].get("accepted") is (index == len(attempts) - 1), "Earlier retirement outcome relabelled")
        if index != len(attempts) - 1:
            for wait in case["extra_rest_intervals"][4*index:4*index+4]: previous = advance(previous, wait)
    retirement = case["retirement"]; require(retirement["prepared"] == attempts[-1]["receipt"], "Accepted preparation changed")
    complete = retirement["complete"]
    require(complete.get("accepted") is True and retirement["frozen"].get("accepted") is True, "Retirement interrupted")
    reduced = reduce_retirement(complete["retirement"], natural["capture"], natural["observation"])
    rest = complete["retirement"]["physical_before"]
    fall = math.dist(rest["pose"][:2], natural["capture"]["proposed_pose"][:2])
    require(fall > 50 and observed_contacts.get(natural["resource"]), "Naturally retired child lacks actual fall/support contacts")
    prefix = retirement["prefix"]
    require(prefix.get("accepted") is True and prefix["retirement"]["world_credited_atoms"] == 1, "One-atom native prefix missing")
    partial = roster_inventory(retirement["prefix_after"]["inventory"]); native_prefix = native.copy(); native_prefix[43] += 1
    tx = digest_value(natural["observation"]["transaction"])
    require(partial["full"] == full and partial["native"] == native_prefix and partial["complete"] == total and
            set(partial["compact"]) == set(active) and partial["compact"][tx][1] == natural["capture"]["atoms"][1:],
            "Partial native credit does not partition exact original custody")
    for other_tx, item in active.items():
        if other_tx != tx: require(partial["compact"][other_tx][1] == item["capture"]["atoms"], "Native prefix changed another compact")
    for key in ("early_helper_refusal", "stale_cursor_refusal", "pending_interval_refusal", "late_ack_refusal"):
        require(retirement[key].get("accepted") is False, "Required retirement refusal accepted: " + key)
    require(retirement["stale_cursor_refusal"]["retirement"]["world_credited_atoms"] == 1, "Stale cursor changed credited prefix")
    points = {(credit["x"], credit["y"]): credit for credit in complete["retirement"]["native_credit"]}
    require(len(points) == reduced["atoms"] == 7, "Exact seven-cell native deposition changed")
    direct_native(retirement["native_cells"], points)
    del active[tx]; freed.add(natural["resource"]); native[43] += 7
    observe(retirement["after"]); same_time(retirement["before"], retirement["after"])
    require(not retirement["after"]["m5"]["microfragments"][natural["slot"]]["active"] and
            not retirement["after"]["m5"]["microfragments"][natural["slot"]]["retirement_pending"], "Natural retirement did not free actual slot")
    same_time(retirement["after"], case["reused_recut"]["before"])
    new_children = recut(case["reused_recut"])
    reused = next(child for child in new_children if child["slot"] == natural["slot"])
    require(reused["generation"] > natural["generation"] and reused["resource"] != natural["resource"], "Natural slot incarnation did not advance")
    previous = case["reused_recut"]["after"]
    require(len(case["continuing"]) == 24, "Missing continuing native/compact interval population")
    for entry in case["continuing"]: previous = advance(previous, entry)
    observe(case["final"]); same_time(previous, case["final"]); direct_native(case["final_native_cells"], points)
    require(len(full) == 314 and sum(len(child["capture"]["atoms"]) for child in active.values()) == 21 and
            native[43] == 7 and total[43] == 342 and sinks == 4 and intervals == 171 + len(case["extra_rest_intervals"]),
            "Final complete representation partition or interval population changed")
    whole_retirement(case, case["final"])
    receipts = case["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"]
    current = {digest_value(row["resource_id"]) for row in receipts if row.get("scope") == "explicit_whole_owner_disposal"}
    require(current == {item["resource"] for item in active.values()} and len(current) == 3 and
            all(not row["natural_material_retirement"] for row in receipts), "Explicit final disposal relabelled as natural retirement")
    reduced.update(actual_translation_before_rest=fall, completed_contact_observations=len(observed_contacts[natural["resource"]]))
    return {"schema":"cybersand.m5.recut-natural-retirement-reuse.v1", "ok":True,
            "evidence_reduction":"PASS", "physical_disposition":"PASS_BOUNDED_DOMAIN", "checks":report["checks"],
            "actual_native_intervals":intervals, "independent_snapshots":snapshots, "recuts":splits,
            "natural_retirement":reduced, "slot_reuse":{"slot":natural["slot"], "old_generation":natural["generation"],
            "new_generation":reused["generation"], "old_resource":str(natural["resource"]), "new_resource":str(reused["resource"])},
            "rest_refusals":len(attempts)-1, "capacity_refusal_recovered":True, "native_prefix_atoms":1,
            "final_material_partition":{"authored":346,"authored_sinks":4,"coherent":314,"compact":21,"native":7},
            "remaining_actual_compacts_explicitly_disposed":3, "representation_equivalence":"INCONCLUSIVE",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD", "owner_physical_acceptance":False,
            "supported_domain":"Moving zero-angular ambient RedBrick; natural flat-floor rest; unchanged <=0.05-cell projection and <=0.005-radian angle"}


def adverse(report):
    def c(d): return d["records"][0]
    controls = [
        ("missing_fall_interval", lambda d:c(d)["fall_intervals"].pop()),
        ("duplicate_completed_clock", lambda d:c(d)["fall_intervals"][4].update(tick=c(d)["fall_intervals"][3]["tick"])),
        ("missing_actual_child", lambda d:c(d)["first_recut"]["after"]["actual"].pop()),
        ("changed_actual_mass", lambda d:c(d)["first_recut"]["after"]["actual"][0].update(mass=8)),
        ("lost_compact_material", lambda d:c(d)["first_recut"]["after"]["inventory"]["micro_atoms"].pop()),
        ("extra_authored_sink", lambda d:c(d)["final"]["accounting"]["authored_destroyed"].__setitem__(43,5)),
        ("accepted_capacity_refusal", lambda d:c(d)["capacity"]["receipt"].update(accepted=True)),
        ("accepted_falling_retirement", lambda d:c(d)["falling_retirement_refusal"].update(accepted=True)),
        ("changed_native_prefix", lambda d:c(d)["retirement"]["prefix"]["retirement"].update(world_credited_atoms=2)),
        ("accepted_stale_credit", lambda d:c(d)["retirement"]["stale_cursor_refusal"].update(accepted=True)),
        ("lost_native_credit", lambda d:c(d)["retirement"]["complete"]["retirement"]["native_credit"].pop()),
        ("nonresting_retirement", lambda d:c(d)["retirement"]["complete"]["retirement"]["physical_before"].update(sleeping=False)),
        ("widened_projection_limit", lambda d:c(d)["retirement"]["complete"]["retirement"].update(projection_residual_limit=.1)),
        ("missing_native_support", lambda d:c(d)["retirement"]["complete"]["retirement"]["native_support"].pop()),
        ("missing_actual_RID_free", lambda d:c(d)["retirement"]["complete"]["retirement"]["receipt"].update(body_freed=False)),
        ("old_destination_generation", lambda d:c(d)["reused_recut"]["receipt"]["compact_split"]["children"][0].update(destination_generation="2")),
        ("lost_shape_reference", lambda d:c(d)["final"]["helper"].update(pooled_shape_references=2)),
        ("changed_deposited_material", lambda d:c(d)["final_native_cells"][0].update(stored_material=7)),
        ("missing_continuing_interval", lambda d:c(d)["continuing"].pop()),
        ("missing_final_disposal", lambda d:c(d)["whole_owner_retirement"].update(accepted=False)),
        ("pooled_helper_not_closed", lambda d:c(d).update(helper_empty=False)),
    ]
    rejected = []
    for name, alter in controls:
        changed = copy.deepcopy(report); alter(changed)
        try: reduce_report(changed)
        except (ValueError, KeyError, StopIteration, AssertionError, TypeError, IndexError): rejected.append(name)
        else: raise ValueError("Altered evidence accepted: " + name)
    return rejected


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path); parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--adverse", action="store_true"); args = parser.parse_args()
    report = read_log(args.log); result = reduce_report(report)
    result["adverse_controls"] = adverse(report) if args.adverse else []
    result["log_sha256"] = hashlib.sha256(args.log.read_bytes()).hexdigest()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__": main()
