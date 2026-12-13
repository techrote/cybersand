"""Refuse a broader, implicit or differently observed evaluator palette policy."""
from __future__ import annotations

import copy
import unittest

import rendering_profile as policy


class RenderingProfileControls(unittest.TestCase):
    def test_original_profile_order_and_explicit_reversals_are_preserved(self):
        original = [{"name": name, "environment": {"CYBERSAND_PAINT_NATIVE_SLICES": "0"}, "arguments": []}
                    for name in policy.BASE_PROFILES]
        before = copy.deepcopy(original)
        rows = policy.profiles(original)
        self.assertEqual(original, before)
        self.assertEqual([row["name"] for row in rows[:7]], list(policy.BASE_PROFILES))
        self.assertEqual(rows[-2]["environment"][policy.VARIABLE], "")
        self.assertEqual(rows[-1]["environment"][policy.VARIABLE], "0")
        for value in ("1", "off", None):
            changed = copy.deepcopy(rows)
            changed[0]["environment"][policy.VARIABLE] = value
            with self.subTest(value=value), self.assertRaises(ValueError):
                policy.validate_profiles(changed)
        with self.assertRaises(ValueError):
            policy.validate_profiles(rows[:-1])

    def test_actual_readback_distinguishes_requested_policy_and_active_mask(self):
        actual = {"material_publication": {"palette_material_domain_policy": "baseline010",
                  "palette_material_domain": {"active": True, "absent_families": 30, "reason": "exact_current_previous_domain"}}}
        observed = policy.observations(actual)
        self.assertEqual(observed[0]["absent_families"], 30)
        self.assertEqual(policy.observations({"requested": "baseline010"}), [])
        for field, value in (("active", 1), ("absent_families", 1), ("absent_families", "30")):
            changed = copy.deepcopy(actual)
            changed["material_publication"]["palette_material_domain"][field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                policy.observations(changed)
        for value in ("measured", "all", "off"):
            changed = copy.deepcopy(actual)
            changed["material_publication"]["palette_material_domain_policy"] = value
            with self.subTest(policy=value), self.assertRaises(ValueError):
                policy.observations(changed)
        fallback = copy.deepcopy(actual)
        fallback["material_publication"]["palette_material_domain"].update(active=False, absent_families=0)
        self.assertFalse(policy.observations(fallback)[0]["active"])

    def test_each_actual_process_must_use_the_same_explicit_profile(self):
        report = {"rendering_profile": policy.contract(), "cases": [
            {"rendering_environment": {policy.VARIABLE: policy.POLICY}}]}
        policy.validate_application(report)
        for value in ("", "1", "0", None):
            changed = copy.deepcopy(report)
            changed["cases"][0]["rendering_environment"][policy.VARIABLE] = value
            with self.subTest(value=value), self.assertRaises(ValueError):
                policy.validate_application(changed)
        changed = copy.deepcopy(report)
        changed["rendering_profile"]["allowed_absent_family_masks"].append(29)
        with self.assertRaises(ValueError):
            policy.validate_application(changed)


if __name__ == "__main__":
    unittest.main()
