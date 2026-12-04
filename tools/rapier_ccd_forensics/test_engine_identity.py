"""Synthetic byte-identity controls; not actual Godot execution."""
import hashlib
import tempfile
from pathlib import Path
import unittest

from engine_identity import inspect_engine


class EngineIdentityTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        folder = Path(self.tmp.name)
        self.console = folder / "Godot_v4.7-stable_win64_console.exe"
        self.runtime = folder / "Godot_v4.7-stable_win64.exe"
        self.console.write_bytes(b"qualified console")
        self.runtime.write_bytes(b"companion runtime")
        self.expected = hashlib.sha256(self.console.read_bytes()).hexdigest()
        self.receipt = {
            "version": "4.7.stable.official.5b4e0cb0f",
            "archive_sha512": "synthetic-test-receipt",
            "console_sha256": self.expected,
            "runtime_sha256": hashlib.sha256(self.runtime.read_bytes()).hexdigest(),
        }

    def inspect(self, expected=None):
        return inspect_engine(self.console, self.receipt, "windows", expected or self.expected)

    def test_distinct_members(self):
        self.assertNotEqual(self.expected, self.receipt["runtime_sha256"])
        self.assertTrue(self.inspect()["accepted"])

    def test_wrong_expected(self):
        self.assertFalse(self.inspect(self.receipt["runtime_sha256"])["accepted"])

    def test_changed_console(self):
        self.console.write_bytes(b"changed")
        self.assertFalse(self.inspect()["accepted"])

    def test_changed_runtime(self):
        self.runtime.write_bytes(b"changed")
        self.assertFalse(self.inspect()["accepted"])

    def test_missing_runtime(self):
        self.runtime.unlink()
        self.assertFalse(self.inspect()["accepted"])

    def test_receipt_missing_archive(self):
        del self.receipt["archive_sha512"]
        self.assertFalse(self.inspect()["accepted"])

    def test_wrong_version(self):
        self.receipt["version"] = "wrong"
        self.assertFalse(self.inspect()["accepted"])

    def test_wrong_receipt(self):
        self.receipt["console_sha256"] = self.receipt["runtime_sha256"]
        self.assertFalse(self.inspect()["accepted"])

    def test_linux(self):
        binary = self.console.with_name("Godot_v4.7-stable_linux.x86_64")
        binary.write_bytes(b"linux")
        expected = hashlib.sha256(binary.read_bytes()).hexdigest()
        receipt = {"version": self.receipt["version"], "archive_sha256": "synthetic-test-receipt",
                   "binary_sha256": expected}
        self.assertTrue(inspect_engine(binary, receipt, "linux", expected)["accepted"])
        self.assertFalse(inspect_engine(binary, receipt, "linux", self.expected)["accepted"])


if __name__ == "__main__":
    unittest.main()
