import copy
import unittest

import authenticate_published as final
import rendering_profile as policy


class ConservativeProfileControls(unittest.TestCase):
    def test_closed_domain_to_program_mapping_and_typed_proof(self):
        for exact, selected in ((31, 30), (30, 30), (7, 7)):
            raw = {"palette_material_domain_policy": policy.EVALUATOR_POLICY,
                   "palette_material_domain": {"active": True, "absent_families": selected,
                                               "exact_absent_families": exact, "reason": "exact_current_previous_domain"}}
            observed = policy.observations(raw, policy.EVALUATOR_POLICY)
            self.assertEqual((observed[0]["exact_absent_families"], observed[0]["absent_families"]), (exact, selected))
            for field, value in (("exact_absent_families", True), ("exact_absent_families", "31"),
                                 ("exact_absent_families", 0), ("absent_families", 31),
                                 ("absent_families", 1)):
                changed = copy.deepcopy(raw)
                changed["palette_material_domain"][field] = value
                with self.subTest(exact=exact, field=field, value=value), self.assertRaises(ValueError):
                    policy.observations(changed, policy.EVALUATOR_POLICY)
        raw["palette_material_domain"].update(active=False, absent_families=0, exact_absent_families=0)
        self.assertFalse(policy.observations(raw, policy.EVALUATOR_POLICY)[0]["active"])

    def test_original_profile_api_and_reversals_are_independently_preserved(self):
        base = [{"name": name, "environment": {}, "arguments": []} for name in policy.BASE_PROFILES]
        old = policy.profiles(base)
        new = policy.profiles(base, policy.EVALUATOR_POLICY)
        self.assertEqual(old[7:], new[7:9])
        self.assertEqual(new[-1]["name"], "palette-baseline010")
        self.assertEqual(new[-1]["environment"][policy.VARIABLE], policy.POLICY)
        self.assertEqual(policy.contract()["allowed_absent_family_masks"], [31, 30, 7])
        self.assertEqual(policy.contract(policy.EVALUATOR_POLICY)["allowed_absent_family_masks"], [30, 7])
        for rows, expected in ((old, policy.EVALUATOR_POLICY), (new, policy.POLICY)):
            with self.assertRaises(ValueError):
                policy.validate_profiles(rows, expected)

    def test_final_consumer_cannot_accept_the_old_policy_for_the_new_evaluator(self):
        source, native, manifest = "a" * 40, {"sha256": "b" * 64}, "c" * 64
        report = {"schema": "cybersand-development-baseline010-application-controls-v1", "status": "PASS",
                  "platform": "windows", "native_sha256": native["sha256"], "runtime_manifest_sha256": manifest,
                  "source_commit": source, "actual_application_execution": True, "errors": [],
                  "rendering_profile": policy.contract(policy.EVALUATOR_POLICY),
                  "cases": [{"status": "PASS", "rendering_environment": {policy.VARIABLE: policy.EVALUATOR_POLICY}}]}
        final.validate_execution(report, source, "windows", native, manifest, "application", policy.EVALUATOR_POLICY)
        report["rendering_profile"] = policy.contract()
        report["cases"][0]["rendering_environment"][policy.VARIABLE] = policy.POLICY
        with self.assertRaises(ValueError):
            final.validate_execution(report, source, "windows", native, manifest, "application", policy.EVALUATOR_POLICY)


if __name__ == "__main__":
    unittest.main()
