"""Independent readback of actual gravity refusal, custody, and forward recovery."""
from __future__ import annotations

import copy
from fractions import Fraction
import math

from canonical import require


REASONS = {
    "space_zero": "native_space_gravity_mismatch",
    "space_direction": "native_space_gravity_mismatch",
    "project_half": "native_space_gravity_mismatch",
    "compact_scale": "native_installed_gravity_mismatch",
    "compact_integrator": "native_gravity_resource_unqualified",
}
FRESH = "shared60-actual-fresh-half-default"


def payload(value):
    return tuple(value[key] for key in ("material", "state_a", "state_b", "temperature"))


def frontier(value, bricks):
    counts = value["material_counts"]
    require(counts[0] == 0 and counts[1] == 2048 and counts[43] == bricks and
            sum(counts) == 2048 + bricks, "Changed full/native/compact material census")
    for resource in value["resources"]:
        require(all(math.isfinite(x) for key in ("transform", "velocity", "com") for x in resource[key]),
                "Invalid actual rigid resource scalar")
        require(resource["mode"] == 2 and resource["shapes"], "Lost installed rigid resource")
    for claim in value["native_claim_payloads"]:
        require(payload(claim["payload"]) == (43, 0, 0, 200) and
                claim["payload"]["owner"] == "World" and claim["stored_material"] == 43 and
                claim["mask"] == 0, "Lost native claim payload or protected occupancy")
    for micro in value["custody"].get("microfragments", []):
        if micro["active"]:
            require(len(micro["inventory"]) == 9 and
                    all(payload(atom) == (43, 0, 0, 200) for atom in micro["inventory"]),
                    "Changed compact material inventory")


def refusal(row, reason, bricks):
    require(row["before"] == row["after"] == row["after_wake"],
            "Refusal changed material, motion, resource, identity, field, or consumed time")
    frontier(row["before"], bricks)
    for key in ("receipt", "wake_receipt"):
        receipt = row[key]
        require(receipt.get("accepted") is False and receipt["reason"] == reason and
                isinstance(receipt.get("custody"), dict), "Wrong refusal or missing live custody receipt")


def tamper(value, kind):
    if kind == "space_zero":
        require(value["space_gravity"] == 0 and value["project_gravity"] > 0,
                "Actual zero-space control was not executed")
    elif kind == "space_direction":
        require(value["space_direction"] == [1, 0], "Actual sideways field control was not executed")
    elif kind == "project_half":
        require(value["project_gravity"] == .5 and value["space_gravity"] != .5,
                "Project-only half-gravity control was not executed")
    else:
        compact = [x for x in value["resources"] if x["representation"] == "compact"]
        require(len(compact) == 1, "Missing actual compact adverse resource")
        if kind == "compact_scale":
            require(compact[0]["gravity_scale"] == 0, "Actual compact gravity was not changed")
        else:
            require(compact[0]["omits_force_integration"] is True,
                    "Actual compact force integration was not changed")


def forward(row, released, interval, bricks):
    before, after, contract = row["before"], row["after"], row["contract"]
    require(row["receipt"].get("accepted") is True and after["tick"] == before["tick"] + 1 and
            after["step"] == before["step"] + 4, "Forward continuation did not consume one exact interval")
    require(after["tick"] == released["tick"] + interval and after["step"] == released["step"] + 4 * interval,
            "Refusal or restoration consumed hidden time")
    for key in ("generation", "material_session", "material_incarnation"):
        require(after[key] == before[key] == released[key], "Recovery replaced the owner or World")
    frontier(after, bricks)
    require(after["material_counts"] == released["material_counts"], "Recovery changed material custody")
    require(contract.get("accepted") is True and contract["contract"] == "shared_uniform60" and
            contract["space_direction"] == [0, 1] and contract["physical"] and
            all(x["installed_acceleration"] == 60 and x["total_gravity"] == [0, 60]
                for x in contract["physical"]), "Recovery did not restore actual shared acceleration60")
    original = {str(x["serial"]): x for x in released["custody"]["motion"]}
    actual = {str(x["serial"]): x for x in after["custody"]["motion"]}
    require(len(original) == len(actual) == 9 and set(original) == set(actual),
            "Recovery lost or substituted an original live claim")
    for serial, atom in actual.items():
        prior = original[serial]
        require(atom["material"] == prior["material"] == 43 and atom["velocity_q"][0] == 0 and
                atom["subcell_position_q"][0] == prior["subcell_position_q"][0], "Changed native identity or horizontal state")
        require(Fraction(atom["velocity_q"][1]) + Fraction(atom["velocity_residual"], 15) == Fraction(64 * interval, 15),
                "Gravity recovery changed original ballistic velocity")
        require(Fraction(atom["subcell_position_q"][1]) + Fraction(atom["position_residual"], 1920) ==
                Fraction(prior["subcell_position_q"][1]) + Fraction(32 * interval * interval, 15),
                "Gravity recovery changed original analytical flight endpoint")
    return 9


def signature(row):
    result = []
    for key in ("first_forward", "second_forward"):
        value = row[key]["after"]
        resources = []
        for resource in value["resources"]:
            resources.append({k: resource[k] for k in ("representation", "transform", "velocity", "mass", "inertia", "com")})
        motion = [{k: atom[k] for k in ("position", "material", "subcell_position_q", "velocity_q", "velocity_residual", "position_residual")}
                  for atom in value["custody"]["motion"]]
        result.append((resources, motion, value["material_counts"]))
    return result


def reduce_report(report):
    require(report.get("schema") == "cybersand.objectshard004.shared-gravity-adverses.v1" and
            report.get("ok") is True and report.get("failures") == [] and
            report.get("original_405_inputs_changed") is False, "Actual gravity adverse engine failure")
    records = report["records"]
    indexed = {x["case_id"]: x for x in records}
    expected = {f"shared60-actual-{kind}-w{worker}" for kind in REASONS for worker in (1, 2)} | {FRESH}
    require(len(records) == len(indexed) == 11 and set(indexed) == expected, "Changed actual adverse population")
    checks = 0
    for kind, reason in REASONS.items():
        for worker in (1, 2):
            row = indexed[f"shared60-actual-{kind}-w{worker}"]
            require(row["workers_requested"] == worker and row["expected_reason"] == reason,
                    "Adverse identity changed")
            bricks = 36 if kind.startswith("compact_") else 18
            for key in ("admission_refusal", "live_refusal"):
                refusal(row[key], reason, bricks)
                tamper(row[key]["before"], kind)
            require(row["initial_contract"].get("accepted") is True and
                    row["transfer"].get("accepted") is True and row["transfer"]["motion_admitted"] == 9,
                    "Same retained source did not complete restored transfer")
            require(row["baseline"]["tick"] == row["released"]["tick"] and
                    row["baseline"]["step"] == row["released"]["step"], "Transfer consumed hidden time")
            checks += forward(row["first_forward"], row["released"], 1, bricks)
            checks += forward(row["second_forward"], row["released"], 2, bricks)
        require(signature(indexed[f"shared60-actual-{kind}-w1"]) ==
                signature(indexed[f"shared60-actual-{kind}-w2"]), "Requested-worker physical parity failure")
    fresh = indexed[FRESH]
    refusal(fresh["admission_refusal"], "native_effective_gravity_mismatch", 18)
    initial = fresh["admission_refusal"]["before"]
    require(initial["project_gravity"] == initial["space_gravity"] == .5 and
            all(x["gravity_scale"] == 60 for x in initial["resources"]),
            "Subunit-default adverse did not expose the retained installed30 field")
    require(fresh["restored"]["tick"] == fresh["baseline"]["tick"] and
            fresh["restored"]["step"] == fresh["baseline"]["step"] and
            fresh["restored"]["shards"] == fresh["baseline"]["shards"] and
            fresh["transfer"].get("accepted") is True and fresh["transfer"]["motion_admitted"] == 9,
            "Subunit-default recovery failed to preserve and advance the same source")
    checks += forward(fresh["forward"], fresh["forward"]["before"], 1, 18)
    return {"ok": True, "cases": 11, "refused_transfer_or_interval_operations": 21,
            "refused_wake_operations": 21, "completed_intervals": 21, "completed_segments": 84,
            "exact_rational_claim_checks": checks, "requested_worker_pairs": 5,
            "original_405_inputs_changed": False}


def adverse(report):
    mutations = {
        "lost_case": lambda x: x["records"].pop(),
        "accepted_invalid_field": lambda x: x["records"][0]["admission_refusal"]["receipt"].update(accepted=True),
        "invented_refusal_time": lambda x: x["records"][0]["admission_refusal"]["after"].update(step=1),
        "changed_full_payload": lambda x: x["records"][0]["admission_refusal"]["after"]["shards"][0]["temperature"].__setitem__(0, 999),
        "changed_rigid_velocity": lambda x: x["records"][0]["admission_refusal"]["after"]["resources"][0]["velocity"].__setitem__(0, 1),
        "wrong_actual_tamper": lambda x: x["records"][0]["admission_refusal"]["before"].update(space_gravity=980),
        "lost_live_claim": lambda x: x["records"][0]["second_forward"]["after"]["custody"]["motion"].pop(),
        "wrong_native_payload": lambda x: x["records"][0]["second_forward"]["after"]["native_claim_payloads"][0]["payload"].update(temperature=201),
        "changed_owner": lambda x: x["records"][0]["second_forward"]["after"].update(generation=999),
        "wrong_actual_acceleration": lambda x: x["records"][0]["second_forward"]["contract"]["physical"][0].update(total_gravity=[0, 30]),
        "wrong_rational_phase": lambda x: x["records"][0]["second_forward"]["after"]["custody"]["motion"][0].update(position_residual=0),
    }
    for name, mutate in mutations.items():
        sample = copy.deepcopy(report)
        mutate(sample)
        try:
            reduce_report(sample)
        except (ValueError, KeyError, TypeError):
            continue
        raise ValueError("Shared gravity reader accepted adverse: " + name)
    return {"passed": len(mutations), "cases": list(mutations)}
