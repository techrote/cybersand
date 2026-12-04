from decimal import Decimal
import unittest

import extended_window


class ExtendedDurationPrecisionTests(unittest.TestCase):
    def test_retained_writer_precision_above_one_thousand_seconds(self):
        self.assertEqual(extended_window.validate_extended_total(1869857000003, Decimal("1869.85700000")), 5)

    def test_excess_disagreement_is_refused(self):
        with self.assertRaisesRegex(ValueError, "beyond original output precision"):
            extended_window.validate_extended_total(1869857000006, Decimal("1869.85700000"))

    def test_sub_thousand_window_does_not_get_wider_allowance(self):
        self.assertEqual(extended_window.validate_extended_total(526612124130, Decimal("526.612124130")), .5)
        with self.assertRaisesRegex(ValueError, "beyond original output precision"):
            extended_window.validate_extended_total(526612124131, Decimal("526.612124130"))

    def test_invalid_duration_is_not_a_rounding_difference(self):
        for duration in (Decimal("NaN"), Decimal("Infinity"), Decimal("-1"), Decimal("0")):
            with self.subTest(duration=duration), self.assertRaises(ValueError):
                extended_window.validate_extended_total(100, duration)


if __name__ == "__main__":
    unittest.main()
