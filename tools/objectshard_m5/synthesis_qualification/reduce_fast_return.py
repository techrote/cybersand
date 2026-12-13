"""Independent full-custody oracle for bounded M5 orchestration responses.

Checks exported native payloads and actual physical resources at interrupted
frontiers. Uses the unchanged canonical source, material and known-prefix
readers; it does not infer custody from a successful workflow or fixture flag.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import digest_value, integer, require
from reduce_engine import atoms, reduce_source_partition, reduce_transfer
from reduce_micro_material import inventory
from reduce_partial_native_credit import (
    IDENTITIES, complete_partition, current_native_targets, no_write, phase,
    progress, projected, raw_source,
)

MARKER = "M5_FAST_RETURN_RESULT "
STAGES = ("CommittedHeld", "SourceGeometryInstalled", "DestinationReserved")
FULL_FIELDS = {
    "schema", "ok", "phase", "pending", "tick", *IDENTITIES,
    "capture", "source_before", "source_after", "physical_before",
    "physical_frozen", "physical_after", "physical_credit_source",
    "last_credit_progress", "native_credit", "installed_terrain",
    "held_inventory", "held_atoms", "committed_atoms", "world_credited_atoms",
    "microfragments", "microfragment", "retirement", "native_edit",
}


def additional_receipt_assertions(status):
    """Count explicit new full-evidence fields; retain every original check."""
    extra=0
    if "native_contact" in status:
        contact=status["native_contact"]
        require(contact.get("contract")=="cybersand.m5.native-coherent-contact.v1" and
            all(contact.get(key) is False for key in
                ("bound","prepared","applied","held","pending_reciprocal_receipt")) and
            contact.get("hold_reason")=="" and contact.get("receipts")==[] and
            all(digest_value(contact.get(key))==0 for key in
                ("native_tick","applied_tick","owners","contacts","lifetime_contacts",
                 "lifetime_holds","lifetime_mask_misses","receipt_capacity","receipt_memory_bytes")),
            "Zero-time preparation has an unexpected native contact boundary")
        extra+=1
        if "debris_stats" in status:
            require(status.get("motion_preparation_pending") is False and
                status.get("motion_owner_commit_pending") is False,
                "Zero-time preparation has pending native contact custody")
            extra+=2
        else:
            require("motion_preparation_pending" not in status and "motion_owner_commit_pending" not in status,
                "Compact-only preparation acquired a native motion lane")
    else:
        require("motion_preparation_pending" not in status and "motion_owner_commit_pending" not in status,
            "Native motion frontier fields have no matching contact contract")
    wake=("continuing_support_wake_full_count","continuing_support_wake_compact_count",
        "continuing_support_wake_conservative")
    if any(key in status for key in wake):
        require(all(key in status for key in wake) and
            digest_value(status[wake[0]])==digest_value(status[wake[1]])==0 and status[wake[2]] is False,
            "Preparation acquired an unrequested support-withdrawal transaction")
        extra+=3
    return extra


def full_response(result, actual):
    require(isinstance(result, dict) and isinstance(actual, dict) and
            FULL_FIELDS <= result.keys() and FULL_FIELDS <= actual.keys() and
            "observation_scope" not in result, "External receipt lacks full custody")
    require(actual.get("ok") is True, "Independent full owner observation failed")
    require("motion" in actual or (actual.get("motion_observation_available") is False and
            digest_value(actual["motion_active"]) == 0),
            "Missing full native motion observation or explicit unavailable frontier")
    for key, value in actual.items():
        if key != "ok":
            require(key in result and result[key] == value,
                    "Returned custody differs from independent full observation: " + key)


def same_identity(status, complete):
    for key in IDENTITIES:
        require(digest_value(status[key]) == digest_value(complete[key]),
                "Interrupted transfer identity changed: " + key)


def before_geometry_targets(actual, source):
    rows = actual["targets"]
    expected = source["capture"]["atoms"]
    require(isinstance(rows, list) and len(rows) == len(expected),
            "Missing original protected source positions")
    masks = set()
    for row, atom in zip(rows, expected):
        masks.add(integer(row["rigid_body_id"], "original source protection", 1, 65535))
        cell = row["inspection"]
        require(row["source_index"] == atom["source_index"] and row["position"] == projected(source, atom) and
                cell.get("ok") is True and cell.get("owner") == "World" and
                row["stored_material"] == cell["material"] == cell["state_a"] == cell["state_b"] == 0 and
                cell["temperature"] == 200,
                "Prepared/debited source point changed before geometry acknowledgement")
    require(len(masks) == 1, "Original source protection is not one coherent mask")


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [],
            "Bounded-response actual-engine assertions failed")
    rows = report["records"]
    require(isinstance(rows, list) and len(rows) == 4 and
            tuple(row.get("stage") for row in rows) == STAGES + ("partial-refusal-recovery",),
            "Missing, duplicate or reordered bounded-response frontiers")
    row = rows[-1]
    # The unchanged fixture compares every field of eight full receipts. The
    # recut protocol adds one independently observed field at each frontier;
    # all original 847 assertions remain. Retained pre-recut logs keep their
    # original exact count and are never relabelled as recut observations.
    frontiers = [row["prepared_observation"]["status"],
        *[item["actual"]["status"] for item in rows[:3]],
        row["partial_observation"]["status"],row["stale_after"]["status"],
        row["invalid_after"]["status"],row["completed_observation"]["status"]]
    additions = sum("compact_split" in item for item in frontiers)
    require(additions in (0,8), "Incomplete compact split full-receipt population")
    for item in frontiers:
        if "compact_split" in item:
            split=item["compact_split"]
            require(split.get("phase")=="Empty" and split.get("pending") is False and
                split.get("material_committed") is False and split.get("children")==[] and
                digest_value(split.get("transaction"))==0,
                "Unrequested compact split changed bounded-transfer custody")
    # Reconciled first-credit snapshots expose motion/frontier/generation
    # instead of one unavailable flag. The unchanged fixture checks each field:
    # exactly three pending observations therefore add two assertions apiece.
    # Old raw logs retain their original unavailable observation and count.
    motion_additions = 0
    for item in (row["partial_observation"]["status"], row["stale_after"]["status"], row["invalid_after"]["status"]):
        if "motion_reconciled" in item.get("last_credit_progress", {}):
            require(item["last_credit_progress"]["motion_reconciled"] is True and
                    item["phase"] == "WorldPartiallyCommitted" and item["pending"] is True and
                    item.get("motion") == [] and "motion_observation_available" not in item and
                    digest_value(item["motion_frontier"]) == digest_value(item["tick"]) and
                    digest_value(item["motion_lane_generation"]) > 0 and
                    digest_value(item["motion_active"]) == digest_value(item["motion_admitted"]) == 0,
                    "New pending-motion fields are not a fresh reconciled empty frontier")
            motion_additions += 2
    require(motion_additions in (0, 6), "Incomplete pending-motion full-receipt population")
    receipt_additions=sum(additional_receipt_assertions(item) for item in frontiers)
    expected_checks = 847+additions+motion_additions+receipt_additions
    require(integer(report.get("checks"), "fixture assertions",expected_checks,expected_checks)==expected_checks,
            "Original and independently counted additional full-receipt assertions changed")
    require(row.get("bounded_full_evidence_requested") is False and
            integer(row["initial_physics_step"], "initial physical frontier", 0, 0) == 0,
            "Specimen did not request the registered bounded-response path")
    complete = row["completed"]
    source = reduce_source_partition(complete)
    transfer = reduce_transfer(complete)
    require(complete.get("accepted") is True and complete.get("dynamic") is True and
            complete["full_body_count"] == complete["active_full_body_count"] == 16 and
            source["count"] == 9, "Wrong admitted source, roster or native destination")
    initial = inventory(row["inventory_before"])
    require(initial["complete"][43] == 303 and initial["native"][43] == 0 and
            initial["held"] == initial["micro"] == [], "Wrong original complete material inventory")
    roster = row["physical_roster"]
    resources = [digest_value(item["rid"]) for item in roster]
    require(len(roster) == len(set(resources)) == 16 and min(resources) > 0 and
            source["resource"] in resources and all(item["installed"] is True and item["shapes"] > 0 and
                digest_value(item["space"]) == source["space"] for item in roster),
            "Actual full-body resource cohort missing or duplicated")

    prepared = row["prepared_observation"]
    full_response(row["prepared"], prepared["status"])
    same_identity(prepared["status"], complete)
    require(row["prepared"].get("accepted") is True and prepared["status"]["phase"] == "Prepared" and
            prepared["status"]["pending"] is True and prepared["status"]["held_inventory"] == [] and
            prepared["status"]["native_credit"] == [] and prepared["status"]["capture"] == complete["capture"] and
            prepared["status"]["source_before"] == prepared["status"]["source_after"] == complete["source_before"] and
            inventory(prepared["inventory"]) == initial,
            "Precommit reservation owns or loses material")
    original_source = {**source, "source_after": source["source_before"], "retained_pose": source["pose"]}
    raw_source(prepared["source_resource"], original_source, frozen=False)
    before_geometry_targets(prepared, source)

    for observed, expected in zip(rows[:3], STAGES):
        result, actual = observed["result"], observed["actual"]
        status = actual["status"]
        require(integer(observed["operation_budget"], "owner operation budget", 1, 1) == 1 and
                observed["stop_after"] == "" and result.get("accepted") is False and
                result.get("reason") == "m5_forward_completion_deferred",
                "Bounded owner interruption missing")
        full_response(result["custody"], status)
        same_identity(status, complete)
        require(status["phase"] == expected and status["pending"] is True and
                status["capture"] == complete["capture"] and status["source_after"] == complete["source_after"] and
                (integer(status["held_atoms"], "held atoms", 0, 256),
                 integer(status["committed_atoms"], "committed atoms", 0, 256),
                 integer(status["world_credited_atoms"], "credited atoms", 0, 256)) == (9, 9, 0) and
                atoms(status["held_inventory"]) == source["capture"]["atoms"] and
                status["native_credit"] == status["installed_terrain"] == [] and status["motion_admitted"] == 0,
                "Interrupted frontier lost or prematurely credited held material")
        require(actual["tick"] == status["tick"] == source["tick"] and actual["physics_step"] == 0 and
                actual["full_body_count"] == 16 and actual["active_full_body_count"] == 15,
                "Interrupted response consumed time or changed ordinary capacity")
        complete_partition(actual["inventory"], initial, source, 0)
        if expected == "CommittedHeld":
            before_geometry_targets(actual, source)
            require(actual["targets"] == prepared["targets"],
                    "Source protection changed before actual replacement geometry")
        else:
            current_native_targets(actual, source, 0)
        raw_source(actual["source_resource"], original_source if expected == "CommittedHeld" else source)
        require(actual["terrain_resources"] == prepared["terrain_resources"],
                "Interrupted source work changed native terrain before credit")

    for name, credited, expected, changed in (
        ("partial_observation", 4, "WorldPartiallyCommitted", False),
        ("stale_before", 4, "WorldPartiallyCommitted", False),
        ("stale_after", 4, "WorldPartiallyCommitted", False),
        ("invalid_before", 4, "WorldPartiallyCommitted", True),
        ("invalid_after", 4, "WorldPartiallyCommitted", True),
        ("completed_observation", 9, "Complete", False),
    ):
        phase(row[name], source, initial, complete, credited, expected, changed)
    full_response(row["partial"], row["partial_observation"]["status"])
    require(row["partial"].get("ok") is True, "Bounded four-atom native prefix refused")
    progress(row["partial"]["last_credit_progress"], 0, 4, 0, 4, False, source)
    require(row["stale"].get("ok") is False and row["stale"].get("accepted") is False,
            "Stale bounded-response native cursor accepted")
    full_response(row["stale"], row["stale_after"]["status"])
    no_write(row["stale_before"], row["stale_after"])
    require(row["invalid_resource"].get("ok") is False and
            row["invalid_resource"].get("reason") == "actual_frozen_credit_source_readback",
            "Changed actual frozen mass failed to refuse")
    full_response(row["invalid_resource"]["custody"], row["invalid_after"]["status"])
    no_write(row["invalid_before"], row["invalid_after"])
    full_response(complete, row["completed_observation"]["status"])
    progress(complete["last_credit_progress"], 4, 9, 4, 256, True, source)
    final = complete_partition(row["inventory_after"], initial, source, 9, retired=True)
    require(final == inventory(row["completed_observation"]["inventory"]),
            "Final global material observation differs from actual completed custody")
    return {"schema": "cybersand.m5.fast-return-independent-reduction.v1", "ok": True,
            "fixture_checks": expected_checks, "historical_fixture_checks":847,
            "additional_receipt_checks":receipt_additions,
            "deferred_frontiers": list(STAGES), "known_native_prefix": 4,
            "remaining_native_suffix": 5, "complete_material_count": initial["complete"][43],
            "exact_source_partition": transfer, "full_external_evidence": "PASS",
            "actual_physical_refusal": "PASS", "stale_prefix_no_write": "PASS",
            "limits": "Source-matched hosted qualification and physical owner acceptance remain separate"}


def adverse_controls(report):
    def last(r):
        return r["records"][-1]
    controls = [
        ("missing_frontier", lambda r: r["records"].pop(1)),
        ("boolean_assertion_count", lambda r: r.__setitem__("checks", True)),
        ("missing_original_assertion", lambda r: r.__setitem__("checks",r["checks"]-1)),
        ("not_bounded_request", lambda r: last(r).__setitem__("bounded_full_evidence_requested", True)),
        ("lost_full_source_evidence", lambda r: r["records"][0]["result"]["custody"].pop("source_before")),
        ("early_source_mask_release", lambda r: last(r)["prepared_observation"]["targets"][0].__setitem__("rigid_body_id", 0)),
        ("lost_held_atom", lambda r: last(r)["partial"]["held_inventory"].pop()),
        ("changed_actual_native_payload", lambda r: last(r)["partial_observation"]["targets"][0]["inspection"].__setitem__("temperature", 201)),
        ("accepted_stale_cursor", lambda r: last(r)["stale"].__setitem__("ok", True)),
        ("refusal_mutated_native_world", lambda r: last(r)["stale_after"].__setitem__("world_hash", "changed")),
        ("physical_fault_not_observed", lambda r: last(r)["invalid_before"]["source_resource"].__setitem__("mass", 9.0)),
        ("lost_failure_full_custody", lambda r: last(r)["invalid_resource"].pop("custody")),
        ("replayed_committed_prefix", lambda r: last(r)["completed"]["last_credit_progress"].__setitem__("credited_before", 0)),
        ("lost_global_material", lambda r: last(r)["inventory_after"]["coherent_atoms"].pop()),
        ("extra_physical_time", lambda r: r["records"][1]["actual"].__setitem__("physics_step", 1)),
        ("duplicated_actual_resource", lambda r: last(r)["physical_roster"][1].__setitem__("rid", last(r)["physical_roster"][0]["rid"])),
    ]
    if "compact_split" in report["records"][0]["actual"]["status"]:
        controls.extend([
            ("missing_compact_frontier",lambda r:r["records"][0]["actual"]["status"].pop("compact_split")),
            ("unrequested_compact_custody",lambda r:r["records"][0]["actual"]["status"]["compact_split"].__setitem__("pending",True)),
        ])
    if "motion_reconciled" in last(report)["partial_observation"]["status"].get("last_credit_progress", {}):
        controls.extend([
            ("missing_reconciled_pending_motion",lambda r:last(r)["partial_observation"]["status"].pop("motion")),
            ("concealed_pending_reconciliation_failure",lambda r:last(r)["stale_after"]["status"]["last_credit_progress"].__setitem__("motion_reconciled",False)),
            ("stale_pending_motion_frontier",lambda r:last(r)["invalid_after"]["status"].__setitem__("motion_frontier","99999")),
        ])
    if "native_contact" in last(report)["prepared_observation"]["status"]:
        controls.extend([
            ("unexpected_preparation_contact",lambda r:last(r)["prepared_observation"]["status"]["native_contact"].update(prepared=True)),
            ("missing_native_contact_frontier",lambda r:last(r)["prepared_observation"]["status"].pop("motion_owner_commit_pending")),
            ("invented_reciprocal_receipt",lambda r:last(r)["prepared_observation"]["status"]["native_contact"]["receipts"].append({})),
        ])
    if "continuing_support_wake_full_count" in last(report)["prepared_observation"]["status"]:
        controls.append(("unrequested_support_wake",lambda r:last(r)["prepared_observation"]["status"].update(continuing_support_wake_full_count=1)))
    refused = []
    for name, mutate in controls:
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError, KeyError, TypeError):
            refused.append(name)
        else:
            raise ValueError("Independent reader accepted adverse control: " + name)
    return {"count": len(controls), "refused": refused}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    text = args.input.read_text(encoding="utf-8")
    if text.lstrip().startswith("{"):
        report = json.loads(text)
    else:
        terminals = [json.loads(line[len(MARKER):]) for line in text.splitlines() if line.startswith(MARKER)]
        require(len(terminals) == 1, "Expected exactly one actual-engine terminal")
        report = terminals[0]
    result = reduce_report(report)
    if args.self_test:
        result["adverse_controls"] = adverse_controls(report)
    rendered = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    print(rendered, end="")


if __name__ == "__main__":
    main()
