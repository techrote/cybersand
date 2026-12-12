"""Independent positive/adverse original-state conversion witnesses."""
import math
import unittest
from ballistic_science import OriginalBallisticError


class OriginalStateBallisticScience(unittest.TestCase):
    def sample(self, interval, velocity=(43, -21), initial=(2688, 2688)):
        numerator = initial[1] * 1920 + velocity[1] * 1920 * interval + 4096 * interval * interval
        qy = (numerator + 960) // 1920
        q = [initial[0] + velocity[0] * interval, qy]
        return initial, q, numerator - qy * 1920, [a // 256 for a in q]

    def test_error_measured_from_original_velocity(self):
        result = OriginalBallisticError([10, -5], [43, -21])
        for interval in range(121):
            result.observe(interval, *self.sample(interval))
        actual = result.result()
        self.assertEqual(actual["samples"], 121)
        self.assertEqual(actual["initial_velocity_error_cells_s"], [0.078125, 0.078125])
        self.assertEqual(actual["maximum_continuous_position_error_cells"], [0.15625, 0.15625])
        self.assertTrue(all(v <= 0.15625 + 0.5 + 1 / 512
                            for v in actual["maximum_stored_cell_centre_error_cells"]))

    def test_exactly_representable_launch_has_no_continuous_error(self):
        result = OriginalBallisticError([43 * 60 / 256, -21 * 60 / 256], [43, -21])
        for interval in range(1, 121):
            result.observe(interval, *self.sample(interval))
        self.assertEqual(result.result()["maximum_continuous_position_error_cells"], [0, 0])
        self.assertGreater(max(result.result()["maximum_stored_cell_centre_error_cells"]), 0)

    def test_one_q_of_integration_error_rejected(self):
        for coordinate in (0, 1):
            values = self.sample(7)
            values[1][coordinate] += 1
            with self.assertRaisesRegex(ValueError, "quantization alone"):
                OriginalBallisticError([10, -5], [43, -21]).observe(7, *values)

    def test_fractional_position_error_rejected(self):
        initial, q, residual, stored = self.sample(7)
        with self.assertRaisesRegex(ValueError, "quantization alone"):
            OriginalBallisticError([10, -5], [43, -21]).observe(7, initial, q, residual + 1, stored)

    def test_wrong_stored_cell_rejected(self):
        initial, q, residual, stored = self.sample(7)
        stored[0] += 1
        with self.assertRaisesRegex(ValueError, "stored cell"):
            OriginalBallisticError([10, -5], [43, -21]).observe(7, initial, q, residual, stored)

    def test_invalid_launch_and_readback_rejected(self):
        for original, q in (([10, -5], [44, -21]), ([math.nan, 0], [0, 0]),
                            ([True, 0], [0, 0]), ([0, 0], [0.5, 0]), ([0], [0])):
            with self.assertRaises(ValueError):
                OriginalBallisticError(original, q)
        for interval in (-1, 1.0, True):
            with self.assertRaises(ValueError):
                OriginalBallisticError([10, -5], [43, -21]).observe(interval, *self.sample(7))


if __name__ == "__main__":
    unittest.main()
