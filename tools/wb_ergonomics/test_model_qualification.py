"""Reject incomplete control receipts; synthetic records are not engine evidence."""
from __future__ import annotations

import json
from pathlib import Path
import tempfile
import unittest

import model_qualification as qualification


class IsolatedControlReceipts(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.folder = Path(self.temporary.name)
        self.case = qualification.CASES[1]
        self.process = {"exit_code": 0, "timed_out": False}
        self.result = {"checks": 467, "failures": 0, "engine": qualification.ENGINE_REPORT_STRING,
                       "display_server": "headless", "captures": []}

    def write(self, count=467, extra=""):
        (self.folder / "process.log").write_text(
            f"WB netgraph modes: {count} checks / 0 failures\n" + extra)
        (self.folder / "netgraph-modes.json").write_text(json.dumps(self.result))

    def check(self, target="linux"):
        return qualification.check_case(self.folder, self.case, target, self.process)

    def test_complete_linux_control_receipt(self):
        self.write()
        self.assertEqual(self.check(), self.result)

    def test_windows_keeps_its_original_platform_exception(self):
        self.result["checks"] = 466
        self.write(count=466)
        self.assertEqual(self.check("windows"), self.result)
        with self.assertRaisesRegex(ValueError, "population"):
            self.check("linux")

    def test_fewer_checks_cannot_report_success(self):
        self.result["checks"] -= 1
        self.write(count=466)
        with self.assertRaisesRegex(ValueError, "population"):
            self.check()

    def test_error_after_success_marker_is_retained(self):
        self.write(extra="SCRIPT ERROR: retained failure\n")
        with self.assertRaisesRegex(ValueError, "contains an error"):
            self.check()

    def test_failed_or_timed_out_process_is_refused(self):
        self.write()
        for process in ({"exit_code": 1, "timed_out": False}, {"exit_code": 0, "timed_out": True}):
            self.process = process
            with self.assertRaisesRegex(ValueError, "Unsuccessful"):
                self.check()

    def test_inconsistent_receipt_or_graphical_scope_is_refused(self):
        for key, value in (("checks", 466), ("failures", 1), ("engine", "4.7.2-stable (official)"),
                           ("display_server", "Windows"), ("captures", ["not-a-headless-capture.png"])):
            with self.subTest(field=key):
                previous = self.result[key]
                self.result[key] = value
                self.write()
                with self.assertRaises(ValueError):
                    self.check()
                self.result[key] = previous


if __name__ == "__main__":
    unittest.main()
