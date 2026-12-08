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
        self.assertEqual(selected[0].timeout, 3940.0)
        self.assertEqual(selected[0].name, "test_liquid_default_resource_lifetime")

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


if __name__ == "__main__":
    unittest.main()
