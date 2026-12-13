"""Readback contracts for the primary launch and supported authored Water policy.

These inspect observations copied from the authoritative native World. They do
not encode policies, select runtime defaults, or claim session tuning is saved.
"""
from __future__ import annotations

import re

HEX64 = re.compile(r"[0-9a-f]{64}")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def observed_water(observation, *, expected_variant):
    require(expected_variant in ("cached", "cached_dormant"), "Unexpected PressureFlow witness variant")
    require(isinstance(observation, dict)
            and observation.get("schema") == "mainline-feature-native-water-observation-v1",
            "Missing native Water observation")
    for field in ("world_generation", "snapshot_serial"):
        require(type(observation.get(field)) is int and observation[field] > 0,
                "Missing native Water snapshot identity: " + field)
    policy, status = observation.get("policy"), observation.get("status")
    require(isinstance(policy, dict) and isinstance(status, dict), "Missing actual native policy/configuration")
    generation = policy.get("session_generation")
    require(type(generation) is int and generation > 0 and status.get("session_generation") == generation
            and status.get("healthy") is True, "Native policy and configuration do not identify one healthy owner")
    envelope = policy.get("envelope")
    require(isinstance(envelope, list) and bool(envelope)
            and all(type(word) is int and -(1 << 31) <= word < (1 << 31) for word in envelope)
            and isinstance(policy.get("policy_hash"), str) and HEX64.fullmatch(policy["policy_hash"])
            and type(policy.get("maximum_rule_radius")) is int and policy["maximum_rule_radius"] > 0,
            "Incomplete native policy envelope/hash/radius")
    assignments = policy.get("assignments")
    require(isinstance(assignments, list) and all(isinstance(row, dict) for row in assignments),
            "Missing actual native liquid assignments")
    water = [row for row in assignments if type(row.get("material")) is int and row["material"] == 3]
    require(len(water) == 1 and water[0].get("applied_family") == "pressure_flow_v1"
            and water[0].get("applied_variant") == expected_variant
            and status.get("enabled") is False and policy.get("wave_flow_enabled", False) is False,
            "Actual Water must be PressureFlow " + expected_variant + " with Wave disabled")
    construction = status.get("construction_options")
    require(isinstance(construction, dict), "Missing actual native construction options")
    return policy, status, construction


def primary_defaults(observation):
    policy, _status, construction = observed_water(observation, expected_variant="cached_dormant")
    require(policy["maximum_rule_radius"] == 2
            and construction.get("pressure_bulk_transport") is True
            and type(construction.get("pressure_bulk_ballistic_pour")) is int
            and construction["pressure_bulk_ballistic_pour"] == 8
            and construction.get("pressure_bulk_inertia") is True
            and construction.get("workbench_ballistic") is True,
            "Actual --workbench native defaults differ from the accepted foundation")


def standard_profile(observation, *, expected_variant="cached_dormant"):
    _policy, _status, construction = observed_water(observation, expected_variant=expected_variant)
    require(construction.get("pressure_bulk_transport") is False
            and type(construction.get("pressure_bulk_ballistic_pour")) is int
            and construction["pressure_bulk_ballistic_pour"] == 0
            and construction.get("pressure_bulk_inertia") is False
            and construction.get("workbench_ballistic") is False,
            "PF standard profile was not actually applied to the native World")


def saved_policy(saved, observation, *, expected_variant):
    policy, _status, _construction = observed_water(observation, expected_variant=expected_variant)
    require(isinstance(saved, dict) and saved.get("envelope") == policy["envelope"]
            and saved.get("policy_hash") == policy["policy_hash"]
            and type(saved.get("rule_radius")) is int and saved["rule_radius"] == policy["maximum_rule_radius"]
            and type(saved.get("normalize")) is bool,
            "Saved authored policy differs from actual native envelope/hash/radius")
