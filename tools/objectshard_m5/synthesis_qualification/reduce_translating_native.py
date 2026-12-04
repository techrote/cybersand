"""Explicit translating, grid-aligned native destination qualification domain."""
import math
from canonical import digest_value, integer, require
from reduce_engine import close, grid_integer, mass_properties, quantiles, reduce_source_partition, reduce_transfer, vector
from reduce_inherited_motion import cross, world_com
from reduce_lifecycle import closed_inventory, motion_ledger, retired


def source_motion(value):
    require(value["completed_tick"] == value["initial_tick"]+1 and
            value["gravity_scale"] == value["linear_damping"] == value["angular_damping"] == 0 and
            digest_value(value["resource_id"]) > 0 and digest_value(value["space_id"]) > 0,
            "Source motion lacks a completed actual constant-velocity interval")
    velocity = vector(value["completed_velocity"], 2, "completed source velocity")
    initial = vector(value["initial_position"], 2, "initial source position")
    completed = vector(value["completed_position"], 2, "completed source position")
    for got, before, v in zip(completed, initial, velocity):
        close(got, before+v/60, "actual source displacement per native interval")
    return completed, velocity


def reduce_translating_native(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("canonical_405_matched_cases") == "NOT_RUN", "Actual translating-native campaign failed or changed scope")
    transfers = report["completed_transfers"]
    require(len(transfers) == 1 and transfers[0]["case_id"] == "synthesis-translating-native-release",
            "Missing unique translating-native completed receipt")
    receipt = transfers[0]["transfer"]
    reduced = reduce_transfer(receipt, "translating_native")
    source = reduce_source_partition(receipt, "translating_native")
    require(receipt["destination"] == "native_lattice" and receipt["dynamic"] is True and
            receipt["motion_admitted"] == source["count"] == 9 and receipt["motion_capacity"] == 4096,
            "Wrong translating destination or experimental budget")
    expected = {"synthesis-translating-native-lifecycle", "synthesis-translating-fractional-refusal", "synthesis-translating-speed-refusal"}
    rows = {r["case_id"]: r for r in report["records"]}
    require(len(rows) == len(report["records"]) == 3 and set(rows) == expected, "Missing or duplicate translating specimen")
    row = rows["synthesis-translating-native-lifecycle"]
    inventory = closed_inventory(row)
    position, velocity = source_motion(row["source_motion"])
    require(position == source["pose"][:2] and velocity == source["pose"][3:5] and
            row["source_motion"]["completed_tick"] == source["tick"] and
            digest_value(row["source_motion"]["resource_id"]) == source["resource"] and
            digest_value(row["source_motion"]["space_id"]) == source["space"],
            "Transferred source is not the completed actual moving resource")
    require(row["reference_refusal"].get("accepted") is False and row["reference_refusal"].get("outcome") == "Unsupported",
            "Original stationary holder silently broadened its eligibility")
    admitted = motion_ledger(receipt)
    require(admitted["active"] == admitted["admitted"] == source["count"] and
            admitted["deposited"] == admitted["revoked"] == 0 and
            digest_value(receipt["motion_frontier"]) == source["tick"] and
            digest_value(receipt["debris"]["intervals"]) == 0,
            "Native motion claims are missing immediately at admission or invent native time")
    claims = {tuple(m["position"]): m for m in receipt["motion"]}
    px, py = [v*256/60 for v in velocity]
    max_error = 0
    launch_linear, launch_angular, launch_energy = [0.0, 0.0], 0.0, 0.0
    pm, pcx, pcy, pi = mass_properties(source["source_before"], source["width"])
    rm, rcx, rcy, ri = mass_properties(source["source_after"], source["width"])
    parent_com = world_com(source["pose"], [pcx, pcy])
    for credit in receipt["native_credit"]:
        key = (credit["x"], credit["y"])
        require(key in claims and credit["motion_admission"] == 0, "Native credit has no successful motion claim")
        q = [grid_integer(v, "admitted q256 velocity") for v in vector(claims[key]["velocity_q"], 2, "admitted motion")]
        require(q == credit["initial_velocity_q"] and max(abs(v) for v in q) <= 2048,
                "Native motion differs from admitted bounded launch")
        require(abs(q[0]-px) <= .5 and abs(q[1]-py) <= .5, "Inherited native velocity quantization exceeds half a quantum")
        represented = [v*60/256 for v in q]
        max_error = max(max_error, math.dist(represented, velocity))
        for i in (0, 1): launch_linear[i] += represented[i]
        offset = [key[0]+.5-parent_com[0], key[1]+.5-parent_com[1]]
        launch_angular += cross(offset, represented)
        launch_energy += .5*sum(v*v for v in represented)
    retained_velocity = source["retained_pose"][3:5]
    before_linear = [pm*v for v in velocity]
    after_linear = [launch_linear[i]+rm*retained_velocity[i] for i in (0, 1)]
    linear_residual = [after_linear[i]-before_linear[i] for i in (0, 1)]
    retained_com = world_com(source["retained_pose"], [rcx, rcy])
    retained_angular = cross([retained_com[i]-parent_com[i] for i in (0, 1)], [rm*v for v in retained_velocity])
    before_angular = pi*source["pose"][5]
    angular_residual = launch_angular+retained_angular-before_angular
    before_energy = .5*pm*sum(v*v for v in velocity)
    retained_energy = .5*rm*sum(v*v for v in retained_velocity)
    energy_residual = launch_energy+retained_energy-before_energy
    for got, expected_value in zip(vector(row["launch_momentum_residual"], 2, "reported launch momentum"), linear_residual):
        close(got, expected_value, "independent launch linear momentum")
    for key, value in (("source", before_energy), ("retained", retained_energy), ("destination", launch_energy), ("residual", energy_residual)):
        close(row["launch_energy"][key], value, "independent launch energy "+key)
    for key, value in (("source", before_angular), ("retained", retained_angular), ("destination", launch_angular), ("residual", angular_residual)):
        close(row["launch_orbital_angular_momentum"][key], value, "independent launch angular momentum "+key)
    close(row["maximum_launch_velocity_quantization_error"], max_error, "launch quantization")
    require(row["unrepresented_intrinsic_spin"] == 0 and row["automatic_native_wake"] is False,
            "Native domain silently claims rotation or automatic wake")
    samples = row["segment_samples"]
    require([x["segments"] for x in samples] == [1, 2, 4, 8, 16], "Bounded requested segment coverage missing")
    times, ledgers = [], []
    for i, sample in enumerate(samples, 1):
        status = sample["status"]
        require(sample["tick"] == status["tick"] == digest_value(status["motion_frontier"]) == source["tick"]+i and
                digest_value(status["debris"]["intervals"]) == i and status["world_identity"] == receipt["world_identity"] and
                status["transaction"] == receipt["transaction"], "Native destination stepped independently or changed ownership identity")
        ledgers.append(motion_ledger(status))
        times.append(integer(sample["owner_interval_usec"], "whole-owner timing", 0, (1 << 53)-1))
    rest = retired(row["rest"], source["count"])
    total = len(samples)+rest["completed_intervals"]
    final = row["rest"]["status"]
    require(final["tick"] == digest_value(final["motion_frontier"]) == source["tick"]+total and
            digest_value(final["debris"]["intervals"]) == total and
            digest_value(final["debris"]["relocations"]) > 0 and final["transaction"] == receipt["transaction"],
            "Natural native deposition lacks completed common time or retained transaction identity")
    times.extend(row["rest"]["interval_usec"])
    refusals = []
    for case_id in ("synthesis-translating-fractional-refusal", "synthesis-translating-speed-refusal"):
        candidate = rows[case_id]
        census = closed_inventory(candidate)
        refused_position, refused_velocity = source_motion(candidate["source_motion"])
        require(candidate["refusal"].get("accepted") is False and candidate["refusal"].get("ok") is False,
                "Ineligible moving source was not explicitly refused")
        if case_id.endswith("fractional-refusal"):
            require(any(v != int(v) for v in refused_position) and candidate["refusal"].get("outcome") == "Unsupported",
                    "Fractional projection refusal does not observe a fractional actual source")
        else:
            require(max(abs(v*256/60) for v in refused_velocity) > 2048 and
                    candidate["refusal"].get("reason") == "native_inherited_velocity_outside_q256_domain",
                    "Speed refusal does not observe an actual out-of-domain source")
        refusals.append({"case_id": case_id, **census, "refusal": candidate["refusal"],
                         "completed_position": refused_position, "completed_velocity": refused_velocity})
    return {"schema": "cybersand.m5.translating-native-reduction.v1", "ok": True, "transfer": reduced,
            "inventory": inventory, "admission_motion": admitted, "launch_point_velocity": velocity,
            "maximum_quantization_error": max_error, "linear_momentum_residual": linear_residual,
            "orbital_angular_momentum_residual": angular_residual, "kinetic_energy_residual": energy_residual,
            "initial_kinetic_energy": before_energy, "retained_motion_scope": "Authenticated completed retained COM motion; no separate reactivated-parent readback in this marker",
            "segment_samples": ledgers, "requested_mechanical_segments": [1, 2, 4, 8, 16],
            "completed_native_intervals": total, "natural_deposition": rest, "whole_owner_timing": quantiles(times),
            "refusals": refusals, "automatic_native_wake": False,
            "mass_policy": "Unit occupied cell gameplay mass; q256 native movement; no calibrated SI equivalence",
            "postlaunch_physical_fidelity": "INCONCLUSIVE; gravity, quantization and inelastic contact are experimental",
            "common_405_matched_cases": "NOT_RUN", "source_runtime_custody": "Requires external exact-source manifests"}
