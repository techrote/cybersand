"""Reject source drift and failed mandatory execution at final packaging."""
from __future__ import annotations

import copy
from pathlib import Path
import subprocess
import tempfile
import unittest

import authenticate_published as final


class PublishedSourceControls(unittest.TestCase):
    def test_real_git_publication_frontier_refuses_an_application_edit(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)

            def git(*args):
                return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()

            git("init", "-q")
            git("config", "user.name", "test")
            git("config", "user.email", "test@example.invalid")
            allowed = root / final.publication.PUBLICATION_FILES[0]
            allowed.parent.mkdir(parents=True)
            allowed.write_text("old runtime identity\n")
            application = root / "godot/scripts/main.gd"
            application.parent.mkdir(parents=True)
            application.write_text("qualified application\n")
            git("add", ".")
            git("commit", "-qm", "qualified source")
            qualified = git("rev-parse", "HEAD")
            allowed.write_text("new runtime identity\n")
            git("add", ".")
            git("commit", "-qm", "runtime publication")
            published, tree = git("rev-parse", "HEAD"), git("rev-parse", "HEAD^{tree}")
            final.verify_checkout(root, qualified, published, tree)
            with self.assertRaisesRegex(ValueError, "checkout differs"):
                final.verify_checkout(root, qualified, published, "0" * 40)
            application.write_text("unqualified application\n")
            with self.assertRaisesRegex(ValueError, "Uncommitted source"):
                final.verify_checkout(root, qualified, published, tree)
            git("add", ".")
            git("commit", "--amend", "--no-edit", "-q")
            with self.assertRaisesRegex(ValueError, "Application or qualification source changed"):
                final.verify_checkout(root, qualified, git("rev-parse", "HEAD"), git("rev-parse", "HEAD^{tree}"))

    def test_each_mandatory_job_must_succeed_on_the_same_source_and_run(self):
        listing = {"total_count": len(final.REQUIRED_JOBS), "jobs": [
            {"name": name, "id": index + 1, "status": "completed", "conclusion": "success", "run_id": 123,
             "head_sha": "a" * 40} for index, name in enumerate(final.REQUIRED_JOBS)]}
        final.verify_jobs(listing, "a" * 40, "123")
        for field, value in (("conclusion", "failure"), ("conclusion", "skipped"), ("status", "in_progress"),
                             ("head_sha", "b" * 40), ("run_id", 456)):
            for index in range(len(final.REQUIRED_JOBS)):
                changed = copy.deepcopy(listing)
                changed["jobs"][index][field] = value
                with self.subTest(field=field, index=index), self.assertRaisesRegex(ValueError, "did not succeed"):
                    final.verify_jobs(changed, "a" * 40, "123")
        duplicate = copy.deepcopy(listing)
        duplicate["jobs"].append(duplicate["jobs"][0])
        with self.assertRaisesRegex(ValueError, "ambiguous"):
            final.verify_jobs(duplicate, "a" * 40, "123")

    def test_original_execution_cannot_be_relabelled_or_partially_successful(self):
        source, native, manifest = "a" * 40, {"sha256": "b" * 64}, "c" * 64
        report = {"schema": "cybersand-development-baseline010-application-controls-v1", "status": "PASS",
                  "platform": "windows", "native_sha256": native["sha256"], "runtime_manifest_sha256": manifest,
                  "source_commit": source, "actual_application_execution": True, "errors": [],
                  "rendering_profile": final.rendering_profile.contract(),
                  "cases": [{"status": "PASS", "rendering_environment": {
                      final.rendering_profile.VARIABLE: final.rendering_profile.POLICY}}]}
        final.validate_execution(report, source, "windows", native, manifest, "application")
        for field, value in (("source_commit", "d" * 40), ("native_sha256", "e" * 64),
                             ("runtime_manifest_sha256", "f" * 64), ("errors", ["ownership failure"]),
                             ("cases", []), ("cases", [{"status": "FAIL"}]), ("actual_application_execution", False)):
            changed = copy.deepcopy(report)
            changed[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                final.validate_execution(changed, source, "windows", native, manifest, "application")


if __name__ == "__main__":
    unittest.main()
