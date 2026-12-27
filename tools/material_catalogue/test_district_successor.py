"""Identity, byte drift and adverse controls for the district additions."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import compatibility as guard
import district_successor as district
import expansion_successor
import rest_successor
import workshop_successor

CATALOGUE = "materials/catalogue/catalogue.json"
MATERIAL = "native/include/cybersand/material.hpp"


class DistrictBoundary(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="district-guard-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for name in (*expansion_successor.inputs(guard), str(guard.LOCK)):
            target = self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes((workshop_successor.predecessor_root(guard.ROOT) / name).read_bytes())

    def check(self):
        return guard.check(self.root, baseline_repository=guard.ROOT)["identity_successor"]

    def test_admission_preserves_previous_gates(self):
        result = self.check()
        self.assertEqual(result["mission"], district.MISSION)
        self.assertEqual(result["prior_identity_successor"]["mission"], rest_successor.MISSION)
        self.assertEqual(result["retained_material_rows"], 235)
        self.assertEqual(result["appended_ids"], [235, 236, 237])
        self.assertEqual(result["explicit_new_hard_surface_ids"], [236, 237])
        self.assertEqual(result["additional_cell_bytes"], 0)
        self.assertFalse(result["runtime_execution"])

    def test_refuse_drift_in_carryover_and_new_source(self):
        for name in ("native/src/world_wave.inc", CATALOGUE, MATERIAL, "godot/shaders/material_palette.gdshader"):
            path = self.root / name
            original = path.read_bytes()
            path.write_bytes(original + b"\n")
            with self.subTest(name=name), self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source"):
                self.check()
            path.write_bytes(original)
        with patch.object(district, "CHANGED", {**district.CHANGED, MATERIAL: "0" * 64}):
            with self.assertRaisesRegex(guard.CompatibilityError, "source pin mismatch"):
                self.check()
        with patch.object(district, "RECORD", rest_successor.RECORD):
            with self.assertRaisesRegex(guard.CompatibilityError, "committed record omits"):
                self.check()

    def test_cannot_reassign_old_slots_or_change_unrelated_conditions(self):
        root = district.predecessor_root(guard.ROOT)
        old = guard._catalogue_json((root / CATALOGUE).read_bytes())
        for section, index, key, value in (("materials", 5, "name", "some-other-name"),
                                           ("materials", 237, "name", "unknown-relay"),
                                           ("capabilities", 235, "pair_participant", True),
                                           ("appearance", 99, "visual_state_source", 7)):
            new = guard._catalogue_json((self.root / CATALOGUE).read_bytes())
            new["native"][section][index][key] = value
            with self.subTest(section=section, index=index), self.assertRaises(guard.CompatibilityError):
                district.facts(old, new, (root / MATERIAL).read_bytes(), (self.root / MATERIAL).read_bytes(), guard)


if __name__ == "__main__":
    unittest.main()
