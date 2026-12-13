#!/usr/bin/env python3
"""Failure controls for the mission008 runtime publication boundary."""
import copy
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import publish_runtime as target

SOURCE = "1" * 40

def original():
    return {"id": 10, "head_sha": SOURCE, "head_branch": target.BRANCH,
            "event": "workflow_dispatch", "path": ".github/workflows/" + target.WORKFLOW,
            "run_attempt": 2, "status": "completed", "conclusion": "success"}

def jobs():
    rows = [{"name": name, "status": "completed", "conclusion": "success"} for name in target.SELECTED_JOBS]
    rows.append({"name": "native-build", "status": "completed", "conclusion": "skipped"})
    return {"total_count": len(rows), "jobs": rows}

def artifact():
    row = {"id": 31, "name": "rapier-production-application-linux-10-2",
           "expired": False, "size_in_bytes": 3, "digest": "sha256:" + hashlib.sha256(b"abc").hexdigest(),
           "workflow_run": {"id": 10, "head_sha": SOURCE}}
    return {"total_count": 1, "artifacts": [row]}

class PublicationBoundaryTests(unittest.TestCase):
    def test_exact_completed_original_selected_population(self):
        target.selected_run(original(), SOURCE)
        target.selected_jobs(jobs())

    def test_success_label_without_exact_job_population_is_refused(self):
        value = jobs()
        value["jobs"].pop()
        value["total_count"] -= 1
        with self.assertRaisesRegex(ValueError, "population"):
            target.selected_jobs(value)

    def test_fresh_run_cannot_replace_selected_qualification(self):
        value = jobs()
        value["jobs"][-1]["conclusion"] = "success"
        with self.assertRaisesRegex(ValueError, "incomplete"):
            target.selected_jobs(value)

    def test_failed_original_control_is_refused(self):
        value = jobs()
        value["jobs"][0]["conclusion"] = "failure"
        with self.assertRaisesRegex(ValueError, "incomplete"):
            target.selected_jobs(value)

    def test_incomplete_job_inventory_is_refused(self):
        value = jobs()
        value["total_count"] += 1
        with self.assertRaisesRegex(ValueError, "inventory"):
            target.selected_jobs(value)

    def test_wrong_source_or_other_branch_cannot_qualify(self):
        for field, value in [("head_sha", "2" * 40), ("head_branch", "main"),
                             ("event", "push"), ("path", ".github/workflows/other.yml")]:
            row = original()
            row[field] = value
            with self.assertRaisesRegex(ValueError, "identity"):
                target.selected_run(row, SOURCE)

    def test_pending_or_failed_run_cannot_qualify(self):
        for status, conclusion in [("in_progress", None), ("completed", "failure")]:
            row = original()
            row.update(status=status, conclusion=conclusion)
            with self.assertRaisesRegex(ValueError, "did not succeed"):
                target.selected_run(row, SOURCE)

    def test_duplicate_original_runs_are_refused(self):
        with self.assertRaisesRegex(ValueError, "Ambiguous"):
            target.run_page({"total_count": 2, "workflow_runs": [original(), original()]}, SOURCE)

    def test_incomplete_run_inventory_is_refused(self):
        with self.assertRaisesRegex(ValueError, "inventory"):
            target.run_page({"total_count": 101, "workflow_runs": [original()]}, SOURCE)

    def test_exact_attempt_application_archive(self):
        row = target.application_artifact(artifact(), "linux", original(), SOURCE)
        self.assertEqual(row["id"], 31)

    def test_wrong_attempt_archive_is_not_reused(self):
        value = artifact()
        value["artifacts"][0]["name"] = "rapier-production-application-linux-10-1"
        with self.assertRaisesRegex(ValueError, "missing"):
            target.application_artifact(value, "linux", original(), SOURCE)

    def test_expired_wrong_source_or_digest_archive_is_refused(self):
        for mutation in ("expired", "source", "digest"):
            value = artifact()
            row = value["artifacts"][0]
            if mutation == "expired":
                row["expired"] = True
            elif mutation == "source":
                row["workflow_run"]["head_sha"] = "2" * 40
            else:
                row["digest"] = "sha256:unknown"
            with self.assertRaisesRegex(ValueError, "metadata"):
                target.application_artifact(value, "linux", original(), SOURCE)

    def test_duplicate_archive_is_refused(self):
        value = artifact()
        value["artifacts"].append(copy.deepcopy(value["artifacts"][0]))
        value["total_count"] = 2
        with self.assertRaisesRegex(ValueError, "ambiguous"):
            target.application_artifact(value, "linux", original(), SOURCE)

    def test_changed_branch_refuses_before_publication(self):
        row = {"ref": "refs/heads/" + target.BRANCH, "object": {"type": "commit", "sha": "2" * 40}}
        with self.assertRaisesRegex(ValueError, "lease"):
            target.lease(SOURCE, lambda endpoint: row)

    def test_only_assigned_branch_can_be_atomic_target(self):
        arguments = target.push_arguments(SOURCE)
        self.assertEqual(arguments, ["git", "push",
            "--force-with-lease=refs/heads/" + target.BRANCH + ":" + SOURCE,
            "origin", "HEAD:refs/heads/" + target.BRANCH])
        self.assertNotIn("--force", arguments)

    def test_actual_push_remote_matches_authorized_repository(self):
        for url in ("https://github.com/techrote/cybersand", "https://github.com/techrote/cybersand.git"):
            with patch.object(target, "git", return_value=url) as observed:
                self.assertEqual(target.verified_origin(Path("."))["repository"], target.REPOSITORY)
                observed.assert_called_once_with(Path("."), "remote", "get-url", "--push", "--all", "origin")

    def test_other_or_multiple_push_destinations_are_refused(self):
        for value in ("https://github.com/other/repo.git", "https://github.com/techrote/cybersand.git\nhttps://github.com/other/repo.git", ""):
            with patch.object(target, "git", return_value=value):
                with self.assertRaisesRegex(ValueError, "single authorized"):
                    target.verified_origin(Path("."))

    def test_extra_staged_application_or_doc_change_is_refused(self):
        allowed = {"runtime.dll", "runtime-provenance.json"}
        target.staged_paths(["runtime.dll"], allowed)
        for changed in ([], ["runtime.dll", "godot/scripts/main.gd"], ["docs/audit.md"]):
            with self.assertRaisesRegex(ValueError, "non-runtime"):
                target.staged_paths(changed, allowed)

    def test_original_publisher_modification_is_refused(self):
        with patch.object(target, "git", side_effect=[SOURCE, "2" * 40]):
            with self.assertRaisesRegex(ValueError, "authority changed"):
                target.original_publisher(Path("."), SOURCE)

    def test_uncommitted_original_publisher_is_refused(self):
        with patch.object(target, "git", side_effect=[SOURCE, target.ORIGINAL_PUBLISHER_BLOB, "2" * 40]):
            with self.assertRaisesRegex(ValueError, "Uncommitted"):
                target.original_publisher(Path("."), SOURCE)

    def test_actual_archive_hash_and_size_checked(self):
        class Fetch:
            API = "https://api.github.com/repos/techrote/cybersand"
            @staticmethod
            def request(endpoint):
                self.assertEqual(endpoint, Fetch.API + "/actions/artifacts/31/zip")
                return io.BytesIO(b"abc")
        with tempfile.TemporaryDirectory() as directory:
            metadata = artifact()["artifacts"][0]
            destination = Path(directory) / "original.zip"
            target.download_original(Fetch, metadata, destination)
            self.assertEqual(destination.read_bytes(), b"abc")
            metadata["digest"] = "sha256:" + "0" * 64
            with self.assertRaisesRegex(ValueError, "hash"):
                target.download_original(Fetch, metadata, Path(directory) / "tampered.zip")

    def test_oversized_original_archive_stops_download(self):
        class Fetch:
            API = "https://api.github.com/repos/techrote/cybersand"
            @staticmethod
            def request(endpoint):
                return io.BytesIO(b"abcdef")
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaisesRegex(ValueError, "declared size"):
                target.download_original(Fetch, artifact()["artifacts"][0], Path(directory) / "large.zip")

if __name__ == "__main__":
    unittest.main()
