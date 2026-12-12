import copy
import unittest

import rendering_profile as policy


class CompactObservedProgram(unittest.TestCase):
    def test_compact_launcher_preserves_each_literal_reversal(self):
        base = [{"name": name, "environment": {"EXISTING_CONTROL": "retained"},
                 "arguments": ["--workbench"]} for name in policy.BASE_PROFILES]
        result = policy.profiles(base, policy.COMPACT_POLICY)
        self.assertEqual(len(result), 11)
        self.assertEqual([(row["name"], row["environment"][policy.VARIABLE]) for row in result[-4:]],
                         [("palette-measured", ""), ("palette-full", "0"),
                          ("palette-baseline010", "baseline010"),
                          ("palette-conservative", "baseline010-conservative")])
        self.assertTrue(all(row["environment"]["EXISTING_CONTROL"] == "retained" for row in result))
        self.assertTrue(all(policy.VARIABLE not in row["environment"] for row in base))
        changed = copy.deepcopy(result)
        changed[-1]["environment"][policy.VARIABLE] = policy.COMPACT_POLICY
        with self.assertRaises(ValueError):
            policy.validate_profiles(changed, policy.COMPACT_POLICY)

    def test_readback_requires_actual_compact_construction_and_shader(self):
        actual = {"palette_material_domain_policy": policy.COMPACT_POLICY,
                  "palette_material_domain": {"active": True, "exact_absent_families": 31,
                      "absent_families": 30, "program_construction": "compact-v1",
                      "program_sha256": policy.COMPACT_PROGRAM30}}
        self.assertEqual(policy.observations(actual, policy.COMPACT_POLICY)[0]["program_sha256"],
                         policy.COMPACT_PROGRAM30)
        for key, value in (("program_construction", ""), ("program_construction", 1),
                           ("program_sha256", "c8b81a591200b708bd6ee8c1a2f4cdf5fe7df64185de8c190fab8c4ac799ef16"),
                           ("program_sha256", None), ("exact_absent_families", 7),
                           ("absent_families", 31), ("active", 1)):
            changed = copy.deepcopy(actual)
            changed["palette_material_domain"][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                policy.observations(changed, policy.COMPACT_POLICY)
        for key in ("program_construction", "program_sha256"):
            changed = copy.deepcopy(actual)
            del changed["palette_material_domain"][key]
            with self.assertRaises(ValueError):
                policy.observations(changed, policy.COMPACT_POLICY)

    def test_original_botanical_program_cannot_claim_compact_construction(self):
        actual = {"palette_material_domain_policy": policy.COMPACT_POLICY,
                  "palette_material_domain": {"active": True, "exact_absent_families": 7, "absent_families": 7}}
        self.assertEqual(policy.observations(actual, policy.COMPACT_POLICY)[0]["absent_families"], 7)
        for key, value in (("program_construction", "compact-v1"), ("program_construction", ""),
                           ("program_sha256", policy.COMPACT_PROGRAM30)):
            changed = copy.deepcopy(actual)
            changed["palette_material_domain"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                policy.observations(changed, policy.COMPACT_POLICY)


if __name__ == "__main__":
    unittest.main()
