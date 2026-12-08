#!/usr/bin/env python3
"""Admission coverage controls for the additional material-domain population."""
import ast
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_godot_regressions as runner
import _architecture_campaign_context as context


class MaskBatchCoverage(unittest.TestCase):
    def test_batches_partition_original_population_without_weakening_deadlines(self):
        fixture = (ROOT / "godot/tests/test_palette_material_domain_render.gd").read_text()
        text = re.search(r"const MASK_BATCHES: Array = (\[.*?\n\])", fixture, re.S)
        self.assertIsNotNone(text)
        batches = ast.literal_eval(text.group(1))
        population = [mask for mask in range(32) if mask not in (31, 30, 29, 27, 23, 15)]
        self.assertEqual([mask for batch in batches for mask in batch], population)
        self.assertEqual([len(batch) for batch in batches], [6, 5, 5, 5, 5])
        cases = {case.name: case for case in runner.discover_cases()}
        self.assertNotIn("test_palette_material_domain_masks_render", cases)
        self.assertIn("test_palette_material_domain_render", cases)
        for index in range(1, 6):
            name = f"test_palette_material_domain_masks_batch{index}_render"
            case = cases[name]
            self.assertTrue(case.requires_display)
            self.assertTrue(context.windows_applicable(case))
            self.assertEqual(case.timeout, 1200)
            self.assertEqual(case.flags, ("--script", "res://tests/test_palette_material_domain_render.gd",
                "--", "--material-domain-mask-coverage", f"--material-domain-mask-batch={index}"))


if __name__ == "__main__":
    unittest.main()
