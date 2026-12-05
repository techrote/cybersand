"""Capture equality must include invisible full state, not just pictures."""
from pathlib import Path
import tempfile
import unittest

import compare
import preservation


class MorphologyCustody(unittest.TestCase):
    def test_observer_addition_requires_the_single_reviewed_capture_seam(self):
        original = ("before\n" + preservation.ANCHOR + "\nafter\n").encode()
        observed = preservation.observer_apparatus(original)
        self.assertEqual(observed.replace(preservation.OBSERVE.encode(), b""), original)
        with self.assertRaisesRegex(ValueError, "seam changed"):
            preservation.observer_apparatus(b"different fixture")
        with self.assertRaisesRegex(ValueError, "seam changed"):
            preservation.observer_apparatus(original + original)

    def test_identical_pixels_do_not_hide_changed_physical_state(self):
        with tempfile.TemporaryDirectory(prefix="morphology-state-custody-") as temporary:
            root = Path(temporary); directories = []
            for role in ("control", "candidate"):
                directory = root / role; directory.mkdir(); directories.append(directory)
                (directory / "specimen.ppm").write_bytes(b"same synthetic pixels")
                (directory / "specimen.cells").write_bytes(b"same canonical tuple fixture")
                (directory / "specimen.cyps").write_bytes(b"physical fixture " + role.encode())
                compare.seal(directory)
            result = preservation.compare_captures(*directories)
            self.assertFalse(result["passed"])
            self.assertEqual(result["mismatches"], ["specimen.cyps"])

    def test_missing_full_cell_projection_refuses_visual_only_claim(self):
        with tempfile.TemporaryDirectory(prefix="morphology-missing-state-") as temporary:
            root = Path(temporary)
            (root / "specimen.ppm").write_bytes(b"synthetic pixels")
            (root / "specimen.cyps").write_bytes(b"synthetic physical state")
            compare.seal(root)
            with self.assertRaisesRegex(ValueError, "Every original capture requires"):
                preservation.snapshots(root)


if __name__ == "__main__":
    unittest.main()
