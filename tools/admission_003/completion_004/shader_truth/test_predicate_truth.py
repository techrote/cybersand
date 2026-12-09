"""Adverse raw-readback controls; synthetic data is never GPU evidence."""
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("truth", Path(__file__).with_name("predicate_truth.py"))
truth = importlib.util.module_from_spec(spec)
spec.loader.exec_module(truth)


def synthetic_readback():
    population = truth.values()
    width = len(population)
    data = bytearray(width * 15 * 4)
    def store(x, row, rgb):
        start = (row * width + x) * 4
        data[start:start+4] = bytes([255 * int(value) for value in rgb] + [255])
    for x, value in enumerate(population):
        solid = value in (1, 7, 9, 13, 28, 29, 31, 35) or 38 <= value <= 131
        failed = value in (31, 35) or 38 <= value <= 131
        liquid = value in (3, 8, 12, 16, 20, 21, 24, 30, 32, 33, 36)
        store(x, 0, (solid, failed, solid))
        store(x, 1, (liquid, liquid, liquid))
        for row in range(2, 13):
            store(x, row, [bool((value & 0xffffffff) & (1 << ((row-2)*3+c))) if (row-2)*3+c < 32 else False for c in range(3)])
        for row, word in ((13, 2147483648), (14, 2952798850)):
            store(x, row, [bool(word & (1 << ((x % 11)*3+c))) if (x % 11)*3+c < 32 else False for c in range(3)])
    return data


class ReadbackControls(unittest.TestCase):
    def setUp(self):
        self.raw = synthetic_readback()
        self.width = len(truth.values())

    def flip(self, value, row, channel):
        x = truth.values().index(value)
        offset = (row * self.width + x) * 4 + channel
        self.raw[offset] = 255 - self.raw[offset]

    def test_complete_registered_synthetic_population(self):
        result = truth.compare(bytes(self.raw))
        self.assertEqual(result["input_values"], 992)
        self.assertEqual(result["predicates_per_source"], 1984)
        self.assertEqual(len(result["failed_source_expected_mismatches"]), 6)
        self.assertFalse(result["original_application_qualified"])
        self.assertFalse(result["performance_qualified"])

    def test_changed_corrected_wall_refused(self):
        self.flip(1, 0, 2)
        with self.assertRaisesRegex(ValueError, "corrected truth differs"):
            truth.compare(bytes(self.raw))

    def test_changed_baseline_liquid_refused(self):
        self.flip(3, 1, 0)
        with self.assertRaisesRegex(ValueError, "baseline truth differs"):
            truth.compare(bytes(self.raw))

    def test_missing_failed_source_witness_refused(self):
        self.flip(1, 0, 1)
        with self.assertRaisesRegex(ValueError, "another unexplained difference"):
            truth.compare(bytes(self.raw))

    def test_signed_input_transport_refused(self):
        self.flip(-2147483648, 12, 1)
        with self.assertRaisesRegex(ValueError, "input transport differs"):
            truth.compare(bytes(self.raw))

    def test_changed_translated_word_refused(self):
        self.flip(truth.values()[0], 13, 0)
        with self.assertRaisesRegex(ValueError, "Mask varies across pixels"):
            truth.compare(bytes(self.raw))

    def test_nonboolean_byte_refused(self):
        self.raw[0] = 1
        with self.assertRaisesRegex(ValueError, "nonboolean bytes"):
            truth.compare(bytes(self.raw))

    def test_alpha_or_extent_change_refused(self):
        with self.assertRaisesRegex(ValueError, "extent differs"):
            truth.compare(bytes(self.raw[:-4]))
        self.raw[3] = 0
        with self.assertRaisesRegex(ValueError, "alpha changed"):
            truth.compare(bytes(self.raw))


if __name__ == "__main__":
    unittest.main(verbosity=2)
