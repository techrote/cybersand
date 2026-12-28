"""Current 238-row fallback identity; the retained #823 fixture stays intact."""
from __future__ import annotations

import copy
import json
from pathlib import Path
import tempfile
import unittest

import check_native_parity as parity


class MegafloraFallbackFacts(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="megaflora-fallback-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for name in ("cell_world.gd", "interaction_policy.gd", "material_appearance_lut.gd"):
            relative = Path("godot/scripts") / name
            path = self.root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes((parity.ROOT / relative).read_bytes())
        self.native = json.loads((parity.ROOT / "materials/catalogue/catalogue.json").read_text())["native"]
        self.lock = parity.compatibility.read_lock(parity.ROOT / parity.compatibility.LOCK)

    def replace(self, name, before, after):
        path = self.root / "godot/scripts" / name
        source = path.read_text()
        self.assertIn(before, source)
        path.write_text(source.replace(before, after, 1))

    def check(self):
        return parity._fallback(self.native, self.lock, self.root)

    def test_current_rows_preserve_old_prefix_and_explicit_new_hard_surfaces(self):
        result = self.check()
        self.assertEqual(result["retained_fallback_prefix_rows_equal"], 132)
        self.assertEqual(result["palette_rgba8_rows_equal"], 329)
        self.assertEqual(result["valid_identity_id_set_equal"], 328)
        self.assertEqual(result["hard_surface_ids_equal"], 250)
        self.assertEqual(result["granular_support_ids_equal"], 19)
        self.assertEqual(result["retained_slush_density"], {"native": 1080, "fallback": 1100})
        self.assertFalse(result["godot_executed"])
        facts = parity._current_fallback_facts(self.root, 329)
        self.assertEqual([value for value in facts["hard_surface_ids"] if 167 <= value < 198],
                         sorted(parity.compatibility.MEGAFLORA_HARD_IDS | {186,187,188,189,191,194,196,197}))

    def test_new_tree_hard_surface_omission_is_detected(self):
        self.replace("cell_world.gd", ", BROAD_OAK, SPIRE_TREE", ", SPIRE_TREE")
        with self.assertRaisesRegex(parity.ParityError, "fallback/hard-surface"):
            self.check()

    def test_new_grass_does_not_inherit_hard_surface(self):
        self.replace("cell_world.gd", ", SENTRY_TRIPPED:", ", SENTRY_TRIPPED, MEADOW_GRASS:")
        with self.assertRaisesRegex(parity.ParityError, "fallback/hard-surface"):
            self.check()

    def test_new_hard_tissue_does_not_inherit_granular_support(self):
        self.replace("interaction_policy.gd", ", 140, 203, 207, 211, 213, 233, 235:", ", 140, 181, 203, 207, 211, 213, 233, 235:")
        with self.assertRaisesRegex(parity.ParityError, "fallback/granular-support"):
            self.check()

    def test_retained_prefix_cannot_be_refreshed_to_match_coherent_drift(self):
        self.replace("interaction_policy.gd", "2, 13, 14,", "13, 14,")
        self.native = copy.deepcopy(self.native)
        self.native["capabilities"][2]["granular_support"] = False
        with self.assertRaisesRegex(parity.ParityError, "fallback/retained-granular_support_ids"):
            self.check()

    def test_new_sentinel_and_unallocated_bounds_are_exact(self):
        for before, after in (("const FIRST_MEGAFLORA_MATERIAL: int = 167", "const FIRST_MEGAFLORA_MATERIAL: int = 166"),
                              ("const LAST_MATERIAL: int = 328", "const LAST_MATERIAL: int = 329")):
            with self.subTest(change=after):
                self.replace("cell_world.gd", before, after)
                with self.assertRaisesRegex(parity.ParityError, "identities"):
                    self.check()
                self.replace("cell_world.gd", after, before)

    def test_broad_capability_range_and_nonliteral_palette_are_refused(self):
        for name, before, after, message in (
                ("cell_world.gd", "material_id <= LAST_BUILDING_MATERIAL:", "material_id <= LAST_MATERIAL:", "capability expression"),
                ("material_appearance_lut.gd", "0x70CBE1EE,", "Color.RED,", "palette expression")):
            with self.subTest(change=after):
                self.replace(name, before, after)
                with self.assertRaisesRegex(parity.ParityError, message):
                    self.check()
                self.replace(name, after, before)


if __name__ == "__main__":
    unittest.main()
