"""Integrity/refusal tests for the new evaluator and graphical result reader."""
from __future__ import annotations
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
import common as c
import evaluator
import qualification


class Boundaries(unittest.TestCase):
    def test_portable_paths(self):
        for name in ("../x", "/x", "a/../b", "a//b", "a\\b", "C:/x", "AUX.txt", "a/COM1", "a. ", "a\x00b"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                evaluator.safe(name)
        self.assertEqual(str(evaluator.safe("source/tools/test.py")), "source/tools/test.py")

    def test_extract_requires_real_archive_identity_and_fresh_destination(self):
        with tempfile.TemporaryDirectory() as value:
            base = Path(value)
            archive = base / "input.zip"
            with zipfile.ZipFile(archive, "x") as bundle:
                bundle.writestr("../escape", b"refuse")
            with self.assertRaisesRegex(ValueError, "SHA-256"):
                evaluator.extract(archive, base / "out", "0" * 64)
            with self.assertRaises(ValueError):
                evaluator.extract(archive, base / "out", c.digest(archive))
            self.assertFalse((base / "escape").exists())

    def test_console_controls_keep_space_safe_paths_and_failure_status(self):
        for scene in evaluator.COMMANDS.values():
            body = evaluator.command(scene).decode("ascii")
            self.assertIn('"%~dp0dependencies\\python\\python.exe"', body)
            self.assertIn('--package "%~dp0."', body)
            self.assertIn("exit /b %result%", body)
            self.assertIn('%~dp0dependencies\\git\\cmd;', body)
            self.assertIn('set "CYBERSAND_LAB_CXX=%~dp0dependencies\\cxx\\bin\\g++.exe"', body)
            self.assertNotIn("%PATH%", body)
            self.assertNotIn("--headless", body)

    def test_graphical_reader_rejects_false_success(self):
        case = ("fixture", "test_fixture.gd", "RESULT", None)
        with tempfile.TemporaryDirectory() as value:
            location = Path(value)
            for bad in ({"checks": 0, "failures": 0}, {"checks": 4, "failures": 1},
                        {"checks": 4, "failures": [], "headless": True},
                        {"checks": 4, "failures": 0, "completed": False}):
                (location / "process.log").write_text("RESULT " + json.dumps(bad) + "\n")
                with self.subTest(bad=bad), self.assertRaises(ValueError):
                    qualification.summary(location, case)
            (location / "process.log").write_text('SCRIPT ERROR: failure\nRESULT {"checks":4,"failures":0}\n')
            with self.assertRaises(ValueError):
                qualification.summary(location, case)

    def test_graphical_population_does_not_omit_core_workflows(self):
        names = [row[0] for row in qualification.CASES]
        self.assertEqual(len(names), len(set(names)))
        self.assertTrue({"input-camera", "numeric-focus", "canvas-save-load", "workspace-layout", "netgraph",
                         "native-pixel-camera", "actor-manipulation", "art-architecture", "persistent-launcher",
                         "persistent-reflow"}.issubset(names))


if __name__ == "__main__":
    unittest.main()
