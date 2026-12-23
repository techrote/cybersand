"""Synthetic receipts for the committed estimate generator, not game measurements."""

import json
from pathlib import Path
import tempfile
import unittest

import refresh_godot_case_seconds as subject


class RefreshTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)

    def receipt(self, shard, platform, run, seconds, status="passed"):
        rows = [{"name": "import", "role": "preflight", "seconds": 99}, {"name": "case", "role": "case", "seconds": seconds}]
        report = {"status": status, "completed": True, "results": rows, "identity": {"run_id": run}, "run_id": run}
        path = self.root / shard / ("timings.json" if platform == "linux" else "windows-execution.json")
        path.parent.mkdir(parents=True)
        path.write_text(json.dumps(report))

    def test_median_of_original_cases_per_platform(self):
        for index, seconds in enumerate((2, 4, 90)):
            self.receipt(f"l{index}", "linux", str(index), seconds)
        self.receipt("w", "windows", "2", 0.01)
        self.assertEqual(subject.collect([self.root]), ({"linux": {"case": 4}, "windows": {"case": 0.1}}, ["0", "1", "2"]))

    def test_failed_shard_or_missing_platform_is_refused(self):
        self.receipt("l", "linux", "1", 2)
        with self.assertRaisesRegex(ValueError, "Both platforms"):
            subject.collect([self.root])
        self.receipt("w", "windows", "1", 2, status="failed")
        with self.assertRaisesRegex(ValueError, "complete passing"):
            subject.collect([self.root])


if __name__ == "__main__":
    unittest.main()
