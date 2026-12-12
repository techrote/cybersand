#!/usr/bin/env python3
"""Adverse controls for the original-source comparison's evidence boundary."""
import unittest

from run_cumulative_fidelity import fixture_checkout_kind, one_marker


class EvidenceBoundaryTests(unittest.TestCase):
    def test_checkout_conversion_does_not_change_geometry(self):
        original = b"1280 1024\n0 1 2 3 4\n"
        self.assertEqual(fixture_checkout_kind(original, original), "exact")
        self.assertEqual(fixture_checkout_kind(original.replace(b"\n", b"\r\n"), original),
                         "git-checkout-crlf-only")
        for changed in (original + b"\n", original.replace(b"1280", b"1281"),
                        original.replace(b"\n", b"\r"), b"\xef\xbb\xbf" + original):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                fixture_checkout_kind(changed, original)

    def test_terminal_must_be_present_once(self):
        marker = "RESULT "
        row = 'RESULT {"failures": []}\n'
        self.assertEqual(one_marker("startup\n" + row, marker), {"failures": []})
        for log in ("startup only", row + row):
            with self.subTest(log=log), self.assertRaises(ValueError):
                one_marker(log, marker)


if __name__ == "__main__":
    unittest.main()
