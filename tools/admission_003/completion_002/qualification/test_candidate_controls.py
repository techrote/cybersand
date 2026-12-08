#!/usr/bin/env python3
"""Reject plausible but incomplete qualification and preserve original bounds."""
import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_candidate_controls as candidate


class ScopeControls(unittest.TestCase):
    def test_mature_retains_literal_original_population_and_watchdog(self):
        cases = candidate.runner.discover_cases()
        selected = candidate.select_cases("mature", "windows", cases)
        self.assertEqual(selected, candidate.foundation.select_cases(cases, "megaflora"))
        self.assertEqual(selected[0].timeout, 1200.0)

    def test_main_graphical_uses_unchanged_fixture_and_evaluator_bound(self):
        selected = candidate.select_cases("main", "windows", candidate.runner.discover_cases())
        self.assertEqual(selected[0].timeout, 600.0)
        self.assertTrue(selected[0].requires_display)
        self.assertEqual(selected[0].flags, ("--rendering-driver", "opengl3_angle", "--script",
                                            "res://tests/test_cumulative_mechanical_workbench.gd"))

    def test_liquid_keeps_original_extended_natural_exit_bound(self):
        selected = candidate.select_cases("liquid", "windows", candidate.runner.discover_cases())
        self.assertEqual([case.timeout for case in selected], [3940.0, 3940.0])
        self.assertEqual([case.name for case in selected],
                         ["test_liquid_default_resource_lifetime", "test_liquid_desktop_default_host"])
        repeated = candidate.select_cases("liquid-repeat", "windows", candidate.runner.discover_cases())
        self.assertEqual(repeated, [selected[1], selected[1]])

    def test_liquid_assertions_do_not_hide_crash_or_nonzero_exit(self):
        footer = "LIQUID_DESKTOP_DEFAULT_HOST: 86 assertions; 0 failures"
        record = {"returncode":0, "natural_completion":True, "status":"passed"}
        self.assertTrue(candidate.validate_liquid_host(footer, record)["natural_zero_exit"])
        for changed in ({"returncode":0xC0000005}, {"natural_completion":False}, {"status":"timeout"}, {"returncode":17}):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                candidate.validate_liquid_host(footer, record | changed)
        for raw in (footer.replace("86", "85"), footer.replace("0 failures", "1 failures"), footer + "\n" + footer):
            with self.assertRaises(ValueError): candidate.validate_liquid_host(raw, record)

    def test_59_exact_hdr_rows_need_actual_angle(self):
        row = {"rows":59, "exact_rows":59, "adverse_rows":59, "failures":0,
               "smoke_only":False, "driver":"opengl3_angle"}
        details = [{"name":str(i), "exact":True, "adverse_control_differs":True,
                    "domain":{"active":True, "absent_families":1}} for i in range(59)]
        control = {"ok":True, "pixels":10, "differences":[], "format":11, "error":""}
        def raw(): return ("PALETTE_MATERIAL_DOMAIN_RENDER_RESULT " + json.dumps(row) + "\n"
            + "FOUNDATION_HDR_READBACK_CONTROL " + json.dumps(control) + "\n"
            + "\n".join("PALETTE_MATERIAL_DOMAIN_RENDER_ROW " + json.dumps(item) for item in details))
        self.assertEqual(candidate.validate_domain_render(raw())["summary"], row)
        for field, value in (("rows", 2), ("exact_rows", 58), ("adverse_rows", 0),
                             ("failures", 1), ("smoke_only", True), ("driver", "opengl3")):
            with self.subTest(field=field):
                old = row[field]
                row[field] = value
                with self.assertRaises(ValueError): candidate.validate_domain_render(raw())
                row[field] = old
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw() + "\n" + raw())
        details.pop()
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw())

    def test_missing_or_duplicate_registration_is_a_failure(self):
        cases = candidate.runner.discover_cases()
        name = "test_liquid_default_resource_lifetime"
        with self.assertRaises(ValueError):
            candidate.select_cases("liquid", "windows", [case for case in cases if case.name != name])
        with self.assertRaises(ValueError):
            candidate.select_cases("liquid", "windows", cases + [case for case in cases if case.name == name])

    def test_additional_masks_require_complete_distinct_population_and_real_fallback(self):
        masks = sorted(set(range(32)) - {31, 30, 29, 27, 23, 15})
        details = [{"name":"mask_"+str(mask), "exact":True, "adverse_control_differs":True,
                    "domain":{"active":mask != 0, "absent_families":mask},
                    "variant":{"variant":"angle_material_domain" if mask else "angle_bounded_crossfade"}}
                   for mask in masks]
        footer = {"rows":26, "exact_rows":26, "adverse_rows":26, "failures":0,
                  "smoke_only":False, "additional_mask_coverage":True, "driver":"opengl3_angle"}
        def raw():
            return ("PALETTE_MATERIAL_DOMAIN_RENDER_RESULT " + json.dumps(footer) + "\n"
                + "FOUNDATION_HDR_READBACK_CONTROL " + json.dumps({"ok":True,"pixels":10,
                    "differences":[],"format":11,"error":""}) + "\n"
                + "\n".join("PALETTE_MATERIAL_DOMAIN_RENDER_ROW " + json.dumps(row) for row in details))
        self.assertEqual(len(candidate.validate_domain_render(raw(), True)["rows"]), 26)
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw(), False)
        details[0]["domain"]["active"] = True
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw(), True)
        details[0]["domain"]["active"] = False
        details[1]["domain"]["absent_families"] = 0
        with self.assertRaises(ValueError): candidate.validate_domain_render(raw(), True)


if __name__ == "__main__":
    unittest.main()
