"""Synthetic receipts for the committed estimate generator, not game measurements."""

import json
from pathlib import Path
import tempfile
import unittest
import zipfile

import artifact_log_chunks
import refresh_godot_case_seconds as subject


class RefreshTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)

    def shard(self, name, platform, run, seconds, status="passed", files=(), logs=()):
        rows = [{"name": "import", "role": "preflight", "seconds": 99}, {"name": "case", "role": "case", "seconds": seconds}]
        report = {"status": status, "completed": True, "results": rows, "identity": {"run_id": run}, "run_id": run}
        receipt = "timings.json" if platform == "linux" else "windows-execution.json"
        with zipfile.ZipFile(self.root / (name + ".zip"), "w", zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("shard/" + receipt, json.dumps(report))
            for path, size in files:
                archive.writestr("shard/" + path, bytes(size))
            if logs:
                archive.writestr(artifact_log_chunks.MANIFEST, json.dumps({"logs": [{"path": p, "bytes": b} for p, b in logs]}))

    def test_median_seconds_and_largest_evidence_per_platform(self):
        mib = 2**20
        self.shard("l0", "linux", "0", 2, files=[("case.log", 2 * mib), ("case-artifacts/deep/a.bin", mib), ("case_other.log", 5 * mib)])
        self.shard("l1", "linux", "1", 4, logs=[("shard/case.log", 600 * mib)])
        self.shard("l2", "linux", "2", 90)
        self.shard("w", "windows", "2", 0.01, files=[("case.log", 10)])
        result = subject.collect([self.root])
        self.assertEqual(result["seconds"], {"linux": {"case": 4}, "windows": {"case": 0.1}})
        self.assertEqual(result["evidence_mb"], {"linux": {"case": 600}, "windows": {}})
        self.assertEqual(result["source_runs"], ["0", "1", "2"])

    def test_failed_shard_or_missing_platform_is_refused(self):
        self.shard("l", "linux", "1", 2)
        with self.assertRaisesRegex(ValueError, "Both platforms"):
            subject.collect([self.root])
        self.shard("w", "windows", "1", 2, status="failed")
        with self.assertRaisesRegex(ValueError, "complete passing"):
            subject.collect([self.root])


if __name__ == "__main__":
    unittest.main()
