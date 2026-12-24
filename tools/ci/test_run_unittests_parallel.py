"""Controls for the side-by-side unittest runner, with small synthetic suites."""

from collections import Counter
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

import run_unittests_parallel as subject

ROOT = Path(__file__).resolve().parents[2]
SUITE = '''import unittest
class Whole(unittest.TestCase):
    @classmethod
    def setUpClass(cls): cls.ready = True
    def test_a(self): self.assertTrue(self.ready)
    def test_b(self): self.assertTrue(self.ready)
class Long(unittest.TestCase):
    def test_1(self): pass
    def test_2(self): pass
    def test_3(self): {third}
'''


class RunnerTests(unittest.TestCase):
    def run_suite(self, third="pass", *arguments, extra=""):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "suite").mkdir()
            (root / "suite/test_synthetic.py").write_text(SUITE.format(third=third))
            if extra:
                (root / "suite/test_extra.py").write_text(extra)
            (root / "seconds.json").write_text(json.dumps({"seconds": {"test_synthetic.Long": 270}}))
            process = subprocess.run([sys.executable, subject.__file__, str(root / "suite"), "--jobs", "3",
                "--seconds", str(root / "seconds.json"), *arguments], capture_output=True, text=True)
            return process.returncode, process.stdout

    def test_long_class_is_divided_and_fixture_class_stays_whole(self):
        code, text = self.run_suite()
        self.assertEqual(code, 0, text)
        self.assertIn("Ran 5 of 5 assigned tests in 4 processes", text)
        self.assertEqual(len(re.findall(r"^ok   test_synthetic.Long: 1 tests", text, re.M)), 3)

    def test_failure_import_error_and_early_exit_all_fail(self):
        for third in ("self.fail('real failure')", "__import__('os')._exit(0)"):
            code, text = self.run_suite(third)
            self.assertEqual(code, 1)
            self.assertIn("FAIL test_synthetic.Long", text)
        self.assertIn("Not run exactly once: test_synthetic.Long.test_3", text)
        code, text = self.run_suite(extra="import does_not_exist\n")
        self.assertEqual(code, 1)
        self.assertIn("does_not_exist", text)

    def test_shares_cover_every_real_catalogue_test_once(self):
        directory = ROOT / "tools/material_catalogue"
        groups = subject.discover(directory, "test_*.py")
        seconds = json.loads((directory / "test_class_seconds.json").read_text())["seconds"]
        self.assertLessEqual(set(seconds), set(groups), "Measured class no longer exists")
        shards = subject.plan(groups, seconds, 2)
        self.assertEqual(shards, subject.plan(groups, seconds, 2))
        self.assertEqual(Counter(test for shard in shards for _cost, _name, tests in shard for test in tests),
                         Counter(test for tests in groups.values() for test in tests))


if __name__ == "__main__":
    unittest.main()
