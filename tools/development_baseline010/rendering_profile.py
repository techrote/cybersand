"""Bind the explicit 010A evaluator rendering policy to launch and evidence.

The ordinary source default remains measured (31/7).  The retained baseline010
API remains available. The separate conservative evaluator selects program30
for exact domains31/30 and program7 for domain7, retaining the complete proof.
"""
from __future__ import annotations

import copy
import json

import common as c

VARIABLE = "CYBERSAND_PALETTE_MATERIAL_DOMAIN"
POLICY = "baseline010"
MASKS = (31, 30, 7)
EVALUATOR_POLICY = "baseline010-conservative"
COMPACT_POLICY = "baseline010-compact"
COMPACT_PROGRAM30 = "ecddc4614c6ab54c3690a437611e759c19788a4c218adfbfbc97e73768d34df3"
COMPACT_V2_POLICY = "baseline010-compact-v2"
COMPACT_V2_PROGRAM30 = "7e38d19bea4180e7915ede19850813c7c83aa87b4ac05a0cc66382b251b86068"
CONSERVATIVE_MASKS = (30, 7)
PROGRAM_FOR_DOMAIN = {31: 30, 30: 30, 7: 7}
BASE_PROFILES = ("candidate", "claude-fast-lip", "native-slices", "native-burst-experimental",
                 "capacity-c1024", "pixeltanks", "pixelboats")


def same(left: object, right: object) -> bool:
    return json.dumps(left, sort_keys=True) == json.dumps(right, sort_keys=True)


def contract(policy: str = POLICY) -> dict:
    c.require(policy in (POLICY, EVALUATOR_POLICY, COMPACT_POLICY, COMPACT_V2_POLICY), "Unknown explicit evaluator rendering policy")
    record = {"schema": "cybersand-development-baseline010-rendering-profile-v1",
            "environment": {VARIABLE: policy}, "allowed_absent_family_masks": list(MASKS),
            "historical_source_default": "measured", "historical_default_masks": [31, 7],
            "scope": "Main-owned material-domain certificate; independent tank renderer is not covered",
            "reversal_profiles": {"palette-measured": "", "palette-full": "0"},
            "all_masks_enabled": False, "performance_acceptance": False}
    if policy in (EVALUATOR_POLICY, COMPACT_POLICY, COMPACT_V2_POLICY):
        record.update(schema="cybersand-development-baseline010-rendering-profile-v2",
                      allowed_absent_family_masks=list(CONSERVATIVE_MASKS),
                      admitted_exact_absent_family_masks=list(MASKS),
                      selected_program_for_exact_domain={str(k): v for k, v in PROGRAM_FOR_DOMAIN.items()},
                      cold_startup_and_operation_deadlines_unchanged=True)
        record["reversal_profiles"]["palette-baseline010"] = POLICY
    if policy in (COMPACT_POLICY, COMPACT_V2_POLICY):
        record.update(schema="cybersand-development-baseline010-rendering-profile-v3",
                      program_construction="compact-v1", compact_program30_sha256=COMPACT_PROGRAM30,
                      canonical_shader_unchanged=True)
        record["reversal_profiles"]["palette-conservative"] = EVALUATOR_POLICY
    if policy == COMPACT_V2_POLICY:
        record.update(schema="cybersand-development-baseline010-rendering-profile-v4",
                      program_construction="compact-v2", compact_program30_sha256=COMPACT_V2_PROGRAM30)
        record["reversal_profiles"]["palette-compact"] = COMPACT_POLICY
    return record


def profiles(base: list[dict], policy: str = POLICY) -> list[dict]:
    c.require([row.get("name") for row in base] == list(BASE_PROFILES), "Original launcher profile order changed")
    result = copy.deepcopy(base)
    for row in result:
        row["environment"][VARIABLE] = policy
    reversals = [
            ("palette-measured", "", "Scalar Workbench with historical measured palette masks 31/7"),
            ("palette-full", "0", "Scalar Workbench with material-domain variants disabled; full canonical shader")]
    if policy in (EVALUATOR_POLICY, COMPACT_POLICY, COMPACT_V2_POLICY):
        reversals.append(("palette-baseline010", POLICY, "Scalar Workbench with the retained baseline010 exact masks31/30/7"))
    if policy in (COMPACT_POLICY, COMPACT_V2_POLICY):
        reversals.append(("palette-conservative", EVALUATOR_POLICY, "Scalar Workbench with the retained conservative program30/7"))
    if policy == COMPACT_V2_POLICY:
        reversals.append(("palette-compact", COMPACT_POLICY, "Scalar Workbench with the retained compact-v1 program30/7"))
    for name, value, description in reversals:
        row = copy.deepcopy(result[0])
        row.update(name=name, description=description)
        row["environment"][VARIABLE] = value
        result.append(row)
    validate_profiles(result, policy)
    return result


def validate_profiles(rows: list[dict], policy: str = POLICY) -> None:
    expected = {**{name: policy for name in BASE_PROFILES}, **contract(policy)["reversal_profiles"]}
    c.require([row.get("name") for row in rows] == list(expected), "Evaluator or reversal profile missing or reordered")
    for row in rows:
        c.require(row.get("environment", {}).get(VARIABLE) == expected[row["name"]],
                  "Launcher rendering policy differs: " + row["name"])


def observations(value: object, policy: str = POLICY) -> list[dict]:
    """Retain actual Main status fields, never infer an active mask from a request."""
    result = []

    def visit(item: object, path: str):
        if isinstance(item, dict):
            if "palette_material_domain_policy" in item:
                state = item.get("palette_material_domain", {})
                actual_policy, active, mask = item["palette_material_domain_policy"], state.get("active"), state.get("absent_families")
                c.require(actual_policy == policy and type(active) is bool and type(mask) is int,
                          "Actual Main rendering policy or mask representation differs")
                c.require(not active or mask in contract(policy)["allowed_absent_family_masks"],
                          "Actual active palette mask exceeds the evaluator policy")
                observation = {"path": path, "policy": actual_policy, "active": active,
                               "absent_families": mask, "reason": state.get("reason")}
                if policy in (EVALUATOR_POLICY, COMPACT_POLICY, COMPACT_V2_POLICY):
                    exact = state.get("exact_absent_families")
                    c.require(type(exact) is int and (not active or
                              (exact in PROGRAM_FOR_DOMAIN and mask == PROGRAM_FOR_DOMAIN[exact] and mask & exact == mask)),
                              "Conservative program lacks its exact complete-domain proof")
                    observation["exact_absent_families"] = exact
                if policy in (COMPACT_POLICY, COMPACT_V2_POLICY) and active and mask == 30:
                    construction, digest = (("compact-v2", COMPACT_V2_PROGRAM30) if policy == COMPACT_V2_POLICY
                                            else ("compact-v1", COMPACT_PROGRAM30))
                    c.require(state.get("program_construction") == construction and
                              state.get("program_sha256") == digest,
                              "Actual compact program construction or bound shader hash differs")
                    observation.update(program_construction=state["program_construction"],
                                       program_sha256=state["program_sha256"])
                elif policy in (COMPACT_POLICY, COMPACT_V2_POLICY) and active:
                    c.require(mask == 7 and "program_construction" not in state and "program_sha256" not in state,
                              "Compact policy must retain the original botanical program7")
                result.append(observation)
            for key, child in item.items():
                visit(child, path + "/" + str(key).replace("~", "~0").replace("/", "~1"))
        elif isinstance(item, list):
            for index, child in enumerate(item):
                visit(child, path + "/" + str(index))

    visit(value, "")
    return result


def validate_application(report: dict, policy: str = POLICY) -> None:
    c.require(same(report.get("rendering_profile"), contract(policy)),
              "Application evidence does not name the exact evaluator rendering profile")
    c.require(all(row.get("rendering_environment") == {VARIABLE: policy} for row in report["cases"]),
              "An application process used a different rendering environment")
