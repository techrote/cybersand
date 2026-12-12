import copy
import json
import unittest

import qualify_compact_v2 as proof


SHADER = "919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396"


def population():
    result = []
    for channels in (1, 2):
        for kind in ("legacy", "current_building", "previous_building", "custom47_empty_unknown", "custom47_building", "custom47_suppressed", "custom_swirl", "custom_swirl_suppressed"):
            for blend in (0.0, 0.375, 1.0):
                result.append({"name": f"r{channels}_{kind}_{blend}", "channels": channels,
                    "kind": kind, "blend": blend, "valid": True, "exact": True,
                    "adverse_control_differs": True, "format": 11,
                    "first_difference": {}, "changed_bounds": [0, 0, 0, 0],
                    "changed_pixels": 0, "max_linear_rgb": 0, "max_relative_rgb": 0,
                    "max_alpha": 0, "max_rgba8_code_delta": 0, "changed_rgba8_channels": 0,
                    "direct_sha256": "a" * 64, "cached_sha256": "a" * 64,
                    "domain": {"active": True, "exact_absent_families": 30 if kind in ("current_building", "previous_building", "custom47_building", "custom_swirl") else 31,
                               "absent_families": 30, "program_construction": "compact-v2", "program_sha256": proof.PROGRAM30},
                    "variant": {"variant": "angle_bounded_crossfade", "program_specialization": "material_domain", "program_construction": "compact-v2",
                                "absent_material_families": 30, "source_bound": True, "source_file_bound": True,
                                "source_sha256": SHADER, "source_file_sha256": SHADER,
                                "variant_sha256": proof.PROGRAM30}})
    return result


def raw(population_rows=None, **summary_changes):
    summary = {"rows": 48, "exact_rows": 48, "adverse_rows": 48, "failures": 0,
               "policy": proof.profile.COMPACT_V2_POLICY, "forced_angle_source": True,
               "driver": "opengl3_angle", "source_sha256": SHADER}
    summary.update(summary_changes)
    control = {"ok": True, "pixels": 10, "differences": [], "format": 11, "error": ""}
    return "\n".join(["FOUNDATION_HDR_READBACK_CONTROL " + json.dumps(control),
                      *[proof.ROW_MARKER + json.dumps(row) for row in (population() if population_rows is None else population_rows)],
                      proof.RENDER_MARKER + json.dumps(summary)])


class CompactRenderedProof(unittest.TestCase):
    def test_complete_independent_population_and_actual_driver(self):
        self.assertEqual(len(proof.validate_render(raw(), "windows", SHADER)["rows"]), 48)
        self.assertEqual(len(proof.validate_render(raw(driver="opengl3"), "linux", SHADER)["rows"]), 48)
        for changed in ({"driver": "headless"}, {"driver": "opengl3"}, {"rows": 17},
                        {"exact_rows": 17}, {"adverse_rows": 17}, {"failures": False},
                        {"forced_angle_source": 1}, {"source_sha256": "b" * 64}):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                proof.validate_render(raw(**changed), "windows", SHADER)

    def test_missing_duplicate_and_current_previous_population_cannot_pass(self):
        for rows in (population()[:-1], population() + [population()[0]],
                     [population()[0]] * 48):
            with self.assertRaises(ValueError):
                proof.validate_render(raw(rows), "windows", SHADER)
        for field, value in (("kind", "current_building"), ("channels", True),
                             ("blend", True), ("blend", 0.5)):
            rows = population()
            rows[0][field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                proof.validate_render(raw(rows), "windows", SHADER)

    def test_exact_planes_program_identity_and_source_are_required(self):
        changes = (("domain", "active", 1), ("domain", "exact_absent_families", 30),
                   ("domain", "absent_families", 31), ("domain", "absent_families", "30"),
                   ("variant", "source_bound", 1), ("variant", "source_file_bound", False),
                   ("variant", "source_sha256", "b" * 64), ("variant", "variant_sha256", "b" * 64),
                   ("variant", "program_specialization", "none"),
                   ("domain", "program_construction", ""), ("domain", "program_sha256", "b" * 64),
                   ("variant", "program_construction", "compact-v1"))
        for section, key, value in changes:
            rows = population()
            rows[0][section][key] = value
            with self.subTest(section=section, key=key), self.assertRaises(ValueError):
                proof.validate_render(raw(rows), "windows", SHADER)

    def test_hdr_and_changed_player_adverse_remain_exact(self):
        for key, value in (("exact", 1), ("valid", False), ("adverse_control_differs", False),
                           ("changed_pixels", 1), ("max_alpha", 0.00001), ("max_linear_rgb", False),
                           ("cached_sha256", "b" * 64), ("direct_sha256", "short"),
                           ("changed_bounds", [False, 0, 0, 0]), ("first_difference", {"x": 0})):
            rows = population()
            rows[0][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                proof.validate_render(raw(rows), "windows", SHADER)
        without_original_control = "\n".join(raw().splitlines()[1:])
        with self.assertRaises(ValueError):
            proof.validate_render(without_original_control, "windows", SHADER)

    def test_source_control_keeps_exact419_scope(self):
        result = {"checks": 419, "failures": [], "policy": proof.profile.COMPACT_V2_POLICY,
                  "exact_domains": [31, 30, 7], "selected_programs": [30, 7], "source_sha256": SHADER}
        self.assertEqual(proof.validate_control(proof.CONTROL_MARKER + json.dumps(result), SHADER), result)
        for key, value in (("checks", 337), ("checks", 339), ("failures", ["failure"]),
                           ("exact_domains", [31, 30]), ("selected_programs", [31, 30, 7])):
            changed = copy.deepcopy(result)
            changed[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                proof.validate_control(proof.CONTROL_MARKER + json.dumps(changed), SHADER)


if __name__ == "__main__":
    unittest.main()
