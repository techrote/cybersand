#!/usr/bin/env python3
"""Independent lifecycle inventory and motion reduction, with scoped chemistry.

Only immediate completed transfer receipts pass through reduce_transfer. Later
source scheduling observations are never substituted for those receipts.
Chemical changes remain observations outside the closed-inventory oracle.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
from canonical import digest_value, integer, require, verify_capture
from reduce_engine import capture, grid_integer, quantiles, reduce_transfer, vector


def counts(value):
    require(isinstance(value, list) and len(value) == 256,
            "Complete 256-material census required")
    result = [integer(x, "material population", 0, (1 << 53)-1) for x in value]
    require(result[0] == 0, "Empty cells are not authoritative material")
    return result


def closed_inventory(row):
    before, after = counts(row["initial_material_counts"]), counts(row["final_material_counts"])
    require(before == after, "Complete per-material lifecycle census changed")
    return {"complete_per_material_counts": "PASS",
            "materials": {str(i): v for i, v in enumerate(before) if v},
            "population": sum(before),
            "state_and_lineage_scope": "Exact immediate transfer tuples; census is per material"}


def motion_ledger(status):
    lane, motion = status["debris"], status["motion"]
    require(isinstance(motion, list), "Missing detached motion observations")
    active = digest_value(lane["active"])
    require(active == digest_value(status["motion_active"]) == len(motion),
            "Active claim population differs from detached observations")
    represented = [0, 0]
    serials, positions = set(), set()
    for cell in motion:
        serial = digest_value(cell["serial"])
        require(serial > 0 and serial not in serials and cell["material"] == 43,
                "Duplicate motion claim or unsupported payload")
        serials.add(serial)
        position = tuple(grid_integer(x, "native claim coordinate") for x in vector(cell["position"], 2, "claim position"))
        require(position not in positions, "Two motion claims own the same native position")
        positions.add(position)
        velocity = [grid_integer(x, "q256 velocity") for x in vector(cell["velocity_q"], 2, "claim velocity")]
        for axis in range(2):
            represented[axis] += velocity[axis]
    signed = {key: grid_integer(lane[key], "momentum contribution "+key) for key in
              ("launch_x", "launch_y", "gravity_y", "clamp_y", "contact_x", "contact_y", "revoked_x", "revoked_y")}
    require(represented[0] == signed["launch_x"] + signed["contact_x"] + signed["revoked_x"] and
            represented[1] == signed["launch_y"] + signed["gravity_y"] + signed["clamp_y"] +
            signed["contact_y"] + signed["revoked_y"], "Represented q256 momentum ledger does not close")
    admitted, deposited, revoked = (digest_value(lane[key]) for key in ("admitted", "deposited", "revoked"))
    require(admitted == active + deposited + revoked, "Motion admission/retirement population does not close")
    return {"represented_momentum_q": represented, "contributions_q": signed,
            "active": active, "admitted": admitted, "deposited": deposited, "revoked": revoked,
            "motion_custody": "PASS", "represented_momentum": "PASS",
            "units": "unit gameplay mass times 1/256 cell per native interval",
            "angular_energy_fidelity": "NOT_ESTABLISHED_BY_LINEAR_LEDGER"}


def retired(rest, admitted):
    require(rest.get("ok") is True, "Natural retirement did not complete")
    status = rest["status"]
    result = motion_ledger(status)
    require(result["active"] == result["revoked"] == 0 and
            result["admitted"] == result["deposited"] == admitted and
            status.get("motion_held") is False, "Claims did not retire naturally and become reusable")
    completed = integer(rest["completed_intervals"], "retirement intervals", 1, 1000000)
    require(len(rest["interval_usec"]) == completed, "Retirement interval count mismatch")
    return {**result, "completed_intervals": completed, "timing": quantiles(rest["interval_usec"])}


def reduce_lifecycle(report, allow_failed=False):
    passed = report.get("ok") is True and report.get("failures") == []
    require(passed or allow_failed, "Actual lifecycle terminal did not report success")
    require(report.get("chemical_transformations_are_separate_observations") is True and
            report.get("canonical_405_matched_cases") == "NOT_RUN",
            "Lifecycle scope changed without a versioned oracle")
    transfers, by_case, identities = [], {}, set()
    require(isinstance(report.get("completed_transfers"), list), "Missing completed transfer receipts")
    for row in report["completed_transfers"]:
        case_id = row["case_id"]
        require(isinstance(case_id, str) and case_id not in by_case, "Duplicate transfer case identity")
        reduced = reduce_transfer(row["transfer"])
        identity = (reduced["world_identity"], reduced["transaction"])
        require(identity not in identities, "Duplicate completed transaction evidence")
        identities.add(identity)
        reduced["case_id"] = case_id
        transfers.append(reduced)
        by_case[case_id] = reduced
    require(transfers, "No exact completed lifecycle transfer")
    result, unmatched = [], []
    seen = set()
    for row in report["records"]:
        case_id = row["case_id"]
        require(case_id not in seen, "Duplicate lifecycle observation identity")
        seen.add(case_id)
        reduced = {"case_id": case_id}
        if case_id == "synthesis-lifecycle-precommit-cancellation":
            reduced.update(closed_inventory(row))
            preparation, cancellation = row["preparation"], row["cancellation"]
            require(preparation.get("phase") == "Prepared" and preparation.get("pending") is True and
                    cancellation.get("phase") == "Cancelled" and cancellation.get("pending") is False and
                    preparation.get("ok") is True and cancellation.get("ok") is True,
                    "Missing real precommit cancellation")
            require(preparation["tick"] == cancellation["tick"] and
                    preparation["transaction"] == cancellation["transaction"], "Cancellation changed time or identity")
            require(all(r[key] == 0 for r in (preparation, cancellation) for key in
                        ("held_atoms", "committed_atoms", "world_credited_atoms")), "Prepared custody owns material")
            require(preparation["capture"]["owns_material"] is False and row["stale_source"].get("ok") is False,
                    "Preparation authority or stale-source refusal invalid")
            successor = by_case["synthesis-lifecycle-after-cancellation"]
            require(successor["transaction"] != str(preparation["transaction"]) and
                    successor["native_tick"] == preparation["tick"], "Cancelled reservation reused or native time advanced")
            reduced["precommit_cancellation"] = "PASS"
        elif case_id == "synthesis-lifecycle-postcredit-forward-completion":
            reduced.update(closed_inventory(row))
            interrupted = row["interruption"]
            n = len(interrupted["capture"]["atoms"])
            require(interrupted.get("phase") == "WorldCommitted" and interrupted.get("pending") is True and
                    interrupted["held_atoms"] == 0 and interrupted["committed_atoms"] ==
                    interrupted["world_credited_atoms"] == len(interrupted["native_credit"]) == n,
                    "Credited interruption material is lost or double-counted")
            require(row["failed_physical_acknowledgement"].get("ok") is False and
                    row.get("replacement_refused") is True, "Physical refusal or replacement retention missing")
            successor = by_case["synthesis-lifecycle-terrain-forward-completion"]
            require(successor["transaction"] == str(interrupted["transaction"]) and
                    successor["world_identity"] == str(interrupted["world_identity"]) and
                    successor["native_tick"] == interrupted["tick"], "Forward completion replaced committed identity")
            reduced.update(postcredit_forward_completion="PASS", partial_native_credit="NOT_EXERCISED")
        elif case_id == "synthesis-lifecycle-repeated-release":
            reduced.update(closed_inventory(row))
            first, second = by_case["synthesis-lifecycle-repeat-first"], by_case["synthesis-lifecycle-repeat-second"]
            require(first["world_identity"] == second["world_identity"] and
                    first["transaction"] == str(row["first_transaction"]) and
                    second["transaction"] == str(row["second_transaction"]) and
                    first["transaction"] != second["transaction"], "Repeated transfer custody identity mismatch")
            if row.get("active_release_policy") == "witnessed-simultaneous-v1":
                require(row["refusal"].get("accepted") is False and
                        row["refusal"].get("reason") == "Stale" and
                        row.get("refusal_scope") == "stale_source_with_earlier_active_motion",
                        "Successor stale-source refusal during active native motion absent")
            else:
                require("active_release_policy" not in row and row["refusal"].get("accepted") is False and
                        row["refusal"].get("reason") == "active_motion_requires_explicit_edit_barrier",
                        "Historical active destination capacity refusal absent")
            require(row.get("automatic_native_wake") is False, "Unqualified native wake claimed")
            first_rest = retired(row["first_rest"], first["atoms"])
            second_rest = retired(row["second_rest"], first["atoms"] + second["atoms"])
            require(row["first_rest"]["status"]["tick"] == first["native_tick"] + first_rest["completed_intervals"] and
                    second["native_tick"] == row["first_rest"]["status"]["tick"] + 3 and
                    row["second_rest"]["status"]["tick"] == second["native_tick"] + second_rest["completed_intervals"],
                    "Repeated destruction semantic frontier mismatch")
            reduced.update(first_rest=first_rest, second_rest=second_rest, repeated_release="PASS")
        elif case_id == "synthesis-lifecycle-repeat-second-frontier":
            observation, status, native = row["inspection"], row["motion"], row["native"]
            require(observation.get("ok") is True and status.get("pending") is False and
                    status.get("motion_held") is False, "Later release lacked a completed reusable frontier")
            selected = capture(observation["capture"])
            canonical = verify_capture(selected)
            later = by_case["synthesis-lifecycle-repeat-second"]
            require(digest_value(status["motion_frontier"]) == status["tick"] == native["tick"] ==
                    digest_value(selected["captured_tick"]) == later["native_tick"],
                    "Idle lane/native/source capture frontier differs")
            require(canonical["canonical_component_digest"] == later["component_digest"] and
                    str(row["source"]["id"]) == later["source_id"] and
                    digest_value(selected["parent_payload_digest"]) == digest_value(row["source"]["payload_digest"]),
                    "Later capture lost its retained source identity")
            ledger = motion_ledger(status)
            require(ledger["active"] == ledger["revoked"] == 0 and ledger["admitted"] == ledger["deposited"],
                    "Later preparation preceded actual motion retirement")
            reduced.update(completed_tick=later["native_tick"], completed_idle_frontier="PASS", motion=ledger)
        elif case_id == "synthesis-lifecycle-controlled-motion-revocation":
            reduced.update(closed_inventory(row))
            before, barrier, after = (row[key] for key in ("before", "barrier", "after"))
            before_motion, barrier_motion, after_motion = (motion_ledger(x) for x in (before, barrier, after))
            n = by_case["synthesis-lifecycle-controlled-revocation"]["atoms"]
            require(before_motion["active"] == n and before_motion["revoked"] == 0 and
                    barrier_motion["active"] == after_motion["active"] == 0 and
                    barrier_motion["revoked"] == after_motion["revoked"] == n and
                    before_motion["admitted"] == after_motion["admitted"] == n,
                    "Controlled edit failed to revoke claims exactly once")
            require(before["tick"] == barrier["tick"] and after["tick"] == barrier["tick"] + 4,
                    "Explicit claim revocation advanced native semantic time")
            reduced.update(before=before_motion, barrier=barrier_motion, after=after_motion,
                           controlled_motion_revocation="PASS", automatic_re_admission=False)
        elif case_id == "synthesis-lifecycle-native-rest-support-acid":
            transfer_counts, unsupported = counts(row["transfer_material_counts"]), counts(row["unsupported_material_counts"])
            require(transfer_counts[1] == unsupported[1] + 3 and all(transfer_counts[i] == unsupported[i] for i in range(256) if i != 1),
                    "Authored three-cell support removal changed unrelated material")
            require(row.get("automatic_native_wake") is False and len(row["rest_positions"]) == 9 and
                    len(set(row["rest_positions"])) == 9, "Rest/wake observation invalid")
            chemical_before, chemical_after = counts(row["chemical_initial_material_counts"]), counts(row["chemical_final_material_counts"])
            require(row.get("closed_inventory_transformation_extension") == "NOT_IMPLEMENTED" and
                    row.get("fidelity") == "INCONCLUSIVE", "Chemical observation was promoted to closed transformation")
            require(row["chemical_intervals"] == 90 and 9 <= chemical_after[43] < chemical_before[43],
                    "Actual continued Acid observation absent")
            acids = row["authored_acid"]
            require(len(acids) == 3 and all(a["material"] == 12 and a["state_a"] == 255 and a["state_b"] == 0 and
                    a["temperature"] == 200 for a in acids) and len({tuple(a["position"]) for a in acids}) == 3,
                    "Unexpected authored Acid payload")
            reduced.update(authored_support_removal_cells=3, rested_redbrick_cells=9,
                           chemical_intervals=90, observed_material_deltas={str(i): chemical_after[i]-chemical_before[i]
                              for i in range(256) if chemical_after[i] != chemical_before[i]},
                           chemical_scope="EXISTING_WORLD_LAW_OBSERVATION_ONLY",
                           closed_inventory_transformations="NOT_REGISTERED", automatic_native_wake=False)
        else:
            require(allow_failed and not passed and "failure" in case_id,
                    "Unregistered lifecycle observation: "+case_id)
            unmatched.append(row)
            continue
        result.append(reduced)
    required = {"synthesis-lifecycle-precommit-cancellation", "synthesis-lifecycle-postcredit-forward-completion",
                "synthesis-lifecycle-repeated-release", "synthesis-lifecycle-controlled-motion-revocation",
                "synthesis-lifecycle-native-rest-support-acid"}
    if passed:
        optional = {"synthesis-lifecycle-repeat-second-frontier"}
        require(required.issubset(seen) and seen.issubset(required | optional),
                "Incomplete lifecycle execution population")
    return {"schema": "cybersand.m5.lifecycle-independent-reduction.v1", "ok": passed,
            "execution_disposition": "PASS_SCOPED" if passed else "PARTIAL_FAILED_CAMPAIGN",
            "original_failures": report["failures"], "failed_observations": unmatched,
            "transfers": transfers, "records": result, "complete_material_state_census": "NOT_EXPORTED",
            "canonical_405_matched_cases": "NOT_RUN", "chemical_closed_inventory": "NOT_REGISTERED",
            "physical_fidelity": "INCONCLUSIVE", "source_runtime_custody": "REQUIRES_EXTERNAL_RECEIPTS",
            "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("--marker", default="M5_SYNTHESIS_LIFECYCLE")
    parser.add_argument("--inspect-failed", action="store_true")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    text = args.input.read_text(encoding="utf-8")
    if args.input.suffix == ".log":
        rows = [x[len(args.marker)+1:] for x in text.splitlines() if x.startswith(args.marker+" ")]
        require(len(rows) == 1, "Expected exactly one lifecycle terminal")
        report = json.loads(rows[0])
    else:
        report = json.loads(text)
    result = reduce_lifecycle(report, args.inspect_failed)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n", encoding="utf-8")
    print(json.dumps({"ok": result["ok"], "transfers": len(result["transfers"]),
                      "records": len(result["records"]), "original_failures": result["original_failures"]}))


if __name__ == "__main__":
    main()
