#!/usr/bin/env python3
"""Bounded registration refusals for the supplementary original region group."""
import argparse
import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_published_shader_controls as observer


class RegionalRegistrationTests(unittest.TestCase):
    def cases(self, names):
        return [argparse.Namespace(name=name) for name in names]

    def test_original_order_is_accepted(self):
        observer.validate_region_plan("region-render-controls", self.cases(observer.REGION_CASES))

    def test_missing_case_is_refused(self):
        with self.assertRaisesRegex(ValueError, "four-case"):
            observer.validate_region_plan("region-render-controls", self.cases(observer.REGION_CASES[:-1]))

    def test_duplicate_case_is_refused(self):
        with self.assertRaisesRegex(ValueError, "four-case"):
            observer.validate_region_plan("region-render-controls", self.cases(observer.REGION_CASES[:3] + observer.REGION_CASES[:1]))

    def test_reordered_population_is_refused(self):
        with self.assertRaisesRegex(ValueError, "four-case"):
            observer.validate_region_plan("region-render-controls", self.cases(tuple(reversed(observer.REGION_CASES))))

    def test_region_group_cannot_borrow_source_partition(self):
        with self.assertRaisesRegex(ValueError, "another original group"):
            observer.source_partition("region-render-controls", self.cases(observer.REGION_CASES), 1)

    def test_region_group_cannot_borrow_render_partition(self):
        with self.assertRaisesRegex(ValueError, "another original group"):
            observer.render_partition("region-render-controls", self.cases(observer.REGION_CASES), 1)

    def test_exact_observer_workflow_is_bounded(self):
        self.assertTrue(observer.admitted_shader_delta([observer.REGION_WORKFLOW]))
        self.assertFalse(observer.admitted_shader_delta([".github/workflows/unrelated.yml"]))
        self.assertFalse(observer.admitted_shader_delta(["native/src/world.cpp"]))


if __name__ == "__main__":
    unittest.main()
