"""Bind the explicit 010A evaluator rendering policy to launch and evidence.

The ordinary source default remains measured (31/7).  This package deliberately
selects only 31/30/7, with the original certificate and fallback predicates.
"""
from __future__ import annotations

import copy
import json

import common as c

VARIABLE = "CYBERSAND_PALETTE_MATERIAL_DOMAIN"
POLICY = "baseline010"
MASKS = (31, 30, 7)
BASE_PROFILES = ("candidate", "claude-fast-lip", "native-slices", "native-burst-experimental",
                 "capacity-c1024", "pixeltanks", "pixelboats")


def same(left: object, right: object) -> bool:
    return json.dumps(left, sort_keys=True) == json.dumps(right, sort_keys=True)


def contract() -> dict:
    return {"schema": "cybersand-development-baseline010-rendering-profile-v1",
            "environment": {VARIABLE: POLICY}, "allowed_absent_family_masks": list(MASKS),
            "historical_source_default": "measured", "historical_default_masks": [31, 7],
            "scope": "Main-owned material-domain certificate; independent tank renderer is not covered",
            "reversal_profiles": {"palette-measured": "", "palette-full": "0"},
            "all_masks_enabled": False, "performance_acceptance": False}


def profiles(base: list[dict]) -> list[dict]:
    c.require([row.get("name") for row in base] == list(BASE_PROFILES), "Original launcher profile order changed")
    result = copy.deepcopy(base)
    for row in result:
        row["environment"][VARIABLE] = POLICY
    for name, value, description in (
            ("palette-measured", "", "Scalar Workbench with historical measured palette masks 31/7"),
            ("palette-full", "0", "Scalar Workbench with material-domain variants disabled; full canonical shader")):
        row = copy.deepcopy(result[0])
        row.update(name=name, description=description)
        row["environment"][VARIABLE] = value
        result.append(row)
    validate_profiles(result)
    return result


def validate_profiles(rows: list[dict]) -> None:
    expected = {**{name: POLICY for name in BASE_PROFILES}, **contract()["reversal_profiles"]}
    c.require([row.get("name") for row in rows] == list(expected), "Evaluator or reversal profile missing or reordered")
    for row in rows:
        c.require(row.get("environment", {}).get(VARIABLE) == expected[row["name"]],
                  "Launcher rendering policy differs: " + row["name"])


def observations(value: object) -> list[dict]:
    """Retain actual Main status fields, never infer an active mask from a request."""
    result = []

    def visit(item: object, path: str):
        if isinstance(item, dict):
            if "palette_material_domain_policy" in item:
                state = item.get("palette_material_domain", {})
                policy, active, mask = item["palette_material_domain_policy"], state.get("active"), state.get("absent_families")
                c.require(policy == POLICY and type(active) is bool and type(mask) is int,
                          "Actual Main rendering policy or mask representation differs")
                c.require(not active or mask in MASKS, "Actual active palette mask exceeds the evaluator policy")
                result.append({"path": path, "policy": policy, "active": active,
                               "absent_families": mask, "reason": state.get("reason")})
            for key, child in item.items():
                visit(child, path + "/" + str(key).replace("~", "~0").replace("/", "~1"))
        elif isinstance(item, list):
            for index, child in enumerate(item):
                visit(child, path + "/" + str(index))

    visit(value, "")
    return result


def validate_application(report: dict) -> None:
    c.require(same(report.get("rendering_profile"), contract()),
              "Application evidence does not name the exact evaluator rendering profile")
    c.require(all(row.get("rendering_environment") == {VARIABLE: POLICY} for row in report["cases"]),
              "An application process used a different rendering environment")

