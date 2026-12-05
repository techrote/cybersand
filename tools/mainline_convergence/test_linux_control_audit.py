#!/usr/bin/env python3
"""Artifact-origin and extraction refusal controls for the Linux audit."""
import copy
from pathlib import Path
import tempfile
import unittest
import zipfile
import audit_linux_controls as audit

class Custody(unittest.TestCase):
    def setUp(self):
        self.spec = audit.ORIGINS["performance"]
        self.run = {"id": self.spec["run"], "head_sha": audit.SOURCE}
        self.job = {"id": self.spec["job"], "run_id": self.spec["run"], "run_attempt": 1,
            "head_sha": audit.SOURCE, "name": self.spec["job_name"], "status": "completed",
            "conclusion": "success", "started_at": "2026-12-03T00:30:00Z",
            "completed_at": "2026-12-03T01:07:00Z"}
        self.artifact = {"id": self.spec["artifact"], "name": self.spec["name"], "expired": False,
            "size_in_bytes": self.spec["size"], "digest": "sha256:" + self.spec["sha256"],
            "workflow_run": {"id": self.spec["run"], "head_sha": audit.SOURCE},
            "created_at": "2026-12-03T01:06:23Z"}
    def check(self):
        audit.validate_origin(self.spec, self.run, self.job, self.artifact)
    def test_exact_origin(self):
        self.check()
    def test_foreign_source(self):
        self.run["head_sha"] = "0"*40
        with self.assertRaises(ValueError): self.check()
    def test_failed_producer(self):
        self.job["conclusion"] = "failure"
        with self.assertRaises(ValueError): self.check()
    def test_incomplete_producer(self):
        self.job["status"] = "in_progress"
        with self.assertRaises(ValueError): self.check()
    def test_wrong_attempt(self):
        self.job["run_attempt"] = 2
        with self.assertRaises(ValueError): self.check()
    def test_foreign_job(self):
        self.job["name"] = "another producer"
        with self.assertRaises(ValueError): self.check()
    def test_foreign_digest(self):
        self.artifact["digest"] = "sha256:" + "0"*64
        with self.assertRaises(ValueError): self.check()
    def test_foreign_artifact_source(self):
        self.artifact["workflow_run"]["head_sha"] = "0"*40
        with self.assertRaises(ValueError): self.check()
    def test_stale_artifact(self):
        self.artifact["created_at"] = "2026-12-02T01:06:23Z"
        with self.assertRaises(ValueError): self.check()
    def test_expired(self):
        self.artifact["expired"] = True
        with self.assertRaises(ValueError): self.check()

class Extraction(unittest.TestCase):
    def make(self, names):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        archive = root / "input.zip"
        with zipfile.ZipFile(archive, "w") as zipped:
            for name in names: zipped.writestr(name, b"observed")
        return archive, root / "fresh"
    def test_fresh_valid(self):
        archive, target = self.make(["case/raw.json"])
        audit.extract(archive, target)
        self.assertEqual((target/"case/raw.json").read_bytes(), b"observed")
        with self.assertRaises(ValueError): audit.extract(archive, target)
    def test_parent_path(self):
        archive, target = self.make(["../escape"])
        with self.assertRaises(ValueError): audit.extract(archive, target)
    def test_case_collision(self):
        archive, target = self.make(["raw.json", "RAW.JSON"])
        with self.assertRaises(ValueError): audit.extract(archive, target)
    def test_windows_path(self):
        archive, target = self.make(["C:\\escape"])
        with self.assertRaises(ValueError): audit.extract(archive, target)

if __name__ == "__main__":
    unittest.main()
