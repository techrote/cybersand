import copy
import unittest

import rendering_profile as policy


class CompactV2ObservedProgram(unittest.TestCase):
    def test_explicit_v2_retains_the_literal_v1_reversal(self):
        base = [{"name": name, "environment": {}, "arguments": ["--workbench"]}
                for name in policy.BASE_PROFILES]
        rows = policy.profiles(base, policy.COMPACT_V2_POLICY)
        self.assertEqual(len(rows), 12)
        self.assertEqual([(row["name"], row["environment"][policy.VARIABLE]) for row in rows[-5:]],
                         [("palette-measured", ""), ("palette-full", "0"),
                          ("palette-baseline010", "baseline010"),
                          ("palette-conservative", "baseline010-conservative"),
                          ("palette-compact", "baseline010-compact")])
        self.assertEqual(policy.contract(policy.COMPACT_V2_POLICY)["compact_program30_sha256"],
                         policy.COMPACT_V2_PROGRAM30)
        changed = copy.deepcopy(rows)
        changed[-1]["environment"][policy.VARIABLE] = policy.COMPACT_V2_POLICY
        with self.assertRaises(ValueError):
            policy.validate_profiles(changed, policy.COMPACT_V2_POLICY)

    def test_old_or_unproved_program_cannot_be_relabelled_v2(self):
        actual = {"palette_material_domain_policy": policy.COMPACT_V2_POLICY,
                  "palette_material_domain": {"active": True, "exact_absent_families": 31,
                    "absent_families": 30, "program_construction": "compact-v2",
                    "program_sha256": policy.COMPACT_V2_PROGRAM30}}
        self.assertEqual(policy.observations(actual, policy.COMPACT_V2_POLICY)[0]["program_sha256"],
                         policy.COMPACT_V2_PROGRAM30)
        for field, value in (("program_construction", "compact-v1"),
                             ("program_sha256", policy.COMPACT_PROGRAM30),
                             ("exact_absent_families", 7), ("exact_absent_families", True),
                             ("absent_families", 31), ("active", 1)):
            changed = copy.deepcopy(actual)
            changed["palette_material_domain"][field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                policy.observations(changed, policy.COMPACT_V2_POLICY)

    def test_botanical_program_retains_original_construction(self):
        actual = {"palette_material_domain_policy": policy.COMPACT_V2_POLICY,
                  "palette_material_domain": {"active": True, "exact_absent_families": 7,
                                               "absent_families": 7}}
        self.assertEqual(policy.observations(actual, policy.COMPACT_V2_POLICY)[0]["absent_families"], 7)
        for field, value in (("program_construction", "compact-v2"),
                             ("program_sha256", policy.COMPACT_V2_PROGRAM30)):
            changed = copy.deepcopy(actual)
            changed["palette_material_domain"][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                policy.observations(changed, policy.COMPACT_V2_POLICY)


if __name__ == "__main__":
    unittest.main()
