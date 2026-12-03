#!/usr/bin/env python3
"""Sensitivity controls for original-artifact recovery, independent of live credentials."""
import copy
import hashlib
import json
from pathlib import Path
import stat
import tempfile
import time
import unittest
from unittest import mock
import zipfile
import ci_evidence_replay as replay

class ReplayControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.addCleanup(self.temp.cleanup)
        self.selected = {"id": 30, "name": "original-proof", "size_in_bytes": 4,
                         "digest": "sha256:" + "c" * 64, "producer_job_id": 20,
                         "producer_job_name": "original producer", "producer_conclusion": "success"}
        self.expected = {"run_id": 10, "attempt": 1, "api_head": "a" * 40, "tree": "b" * 40,
                         "conclusion": "success", "artifacts": [self.selected]}
        self.registry = {"schema": "ci-original-evidence-replay-v1", "repository": replay.REPOSITORY,
                         "scope": "Original readback only", "limitations": [],
                         "verifier_source": replay.VERIFIER_SOURCE, "verifier_tree": replay.VERIFIER_TREE,
                         "runs": [self.expected]}
        self.run = {"id": 10, "run_attempt": 1, "status": "completed", "conclusion": "success",
                    "head_sha": "a" * 40, "head_commit": {"tree_id": "b" * 40}}
        self.job = {"id": 20, "run_id": 10, "run_attempt": 1, "head_sha": "a" * 40,
                    "name": "original producer", "status": "completed", "conclusion": "success",
                    "started_at": "2026-12-03T01:00:00Z", "completed_at": "2026-12-03T01:01:00Z"}
        self.artifact = {k: self.selected[k] for k in ("id", "name", "size_in_bytes", "digest")}
        self.artifact.update(expired=False, workflow_run={"id": 10, "head_sha": "a" * 40})

    def metadata(self, run=None, job=None, artifact=None):
        replay.verify_metadata(self.expected, run or self.run, [job or self.job], [artifact or self.artifact])

    def test_complete_metadata_control(self):
        replay.validate_registry(self.registry)
        self.metadata()

    def test_registry_rejects_aliases_unknown_fields_wrong_verifier_and_unbounded_payload(self):
        for mutate in (
            lambda x: x.update(repository="other/repository"),
            lambda x: x.update(verifier_source="d" * 40),
            lambda x: x.update(unregistered=True),
            lambda x: x["runs"].append(copy.deepcopy(x["runs"][0])),
            lambda x: x["runs"][0]["artifacts"].append(copy.deepcopy(self.selected)),
            lambda x: x["runs"][0]["artifacts"][0].update(size_in_bytes=replay.MAX_ARCHIVE + 1),
            lambda x: x["runs"][0].update(attempt=True),
        ):
            value = copy.deepcopy(self.registry)
            mutate(value)
            with self.subTest(value=value), self.assertRaises(ValueError):
                replay.validate_registry(value)

    def test_distinct_attempts_keep_distinct_registered_originals(self):
        row = copy.deepcopy(self.expected)
        row["attempt"] = 2
        row["artifacts"][0]["id"] = 31
        row["artifacts"][0]["producer_job_id"] = 21
        self.registry["runs"].append(row)
        replay.validate_registry(self.registry)

    def test_wrong_attempt_source_tree_and_incomplete_run(self):
        for key, value in (("run_attempt", 2), ("run_attempt", True), ("head_sha", "d" * 40),
                           ("head_commit", {"tree_id": "d" * 40}), ("status", "in_progress"),
                           ("conclusion", "failure")):
            row = copy.deepcopy(self.run)
            row[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.metadata(run=row)

    def test_wrong_or_failed_producer_is_not_replaced_by_artifact_success(self):
        for key, value in (("id", 99), ("name", "different producer"), ("head_sha", "d" * 40),
                           ("run_attempt", 2), ("run_attempt", True), ("run_id", 11), ("conclusion", "failure"),
                           ("completed_at", "2026-12-03T00:59:00Z")):
            row = copy.deepcopy(self.job)
            row[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.metadata(job=row)

    def test_expired_foreign_wrong_size_wrong_digest_and_missing_original(self):
        for key, value in (("expired", True), ("id", 99), ("name", "other"),
                           ("size_in_bytes", 5), ("digest", "sha256:" + "d" * 64),
                           ("workflow_run", {"id": 11, "head_sha": "a" * 40})):
            row = copy.deepcopy(self.artifact)
            row[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.metadata(artifact=row)
        with self.assertRaises(ValueError):
            replay.verify_metadata(self.expected, self.run, [], [self.artifact])

    def test_duplicate_producer_and_artifact_rows(self):
        with self.assertRaises(ValueError):
            replay.verify_metadata(self.expected, self.run, [self.job, self.job], [self.artifact])
        with self.assertRaises(ValueError):
            replay.verify_metadata(self.expected, self.run, [self.job], [self.artifact, self.artifact])

    def upload(self, digest=None):
        return ("2026-12-03T01:00:30.123Z SHA256 digest of uploaded artifact zip is " +
                (digest or "c" * 64) + "\n2026-12-03T01:00:30.456Z Artifact original-proof.zip "
                "successfully finalized. Artifact ID 30\n2026-12-03T01:00:30.789Z Artifact original-proof "
                "has been successfully uploaded! Final size is 4 bytes. Artifact ID is 30\n").encode()

    def test_upload_id_size_name_digest_and_ambiguity(self):
        original = self.upload()
        replay.verify_upload_log(original, self.selected)
        for value in (self.upload("d" * 64), original.replace(b"ID 30", b"ID 31"),
                      original.replace(b"size is 4", b"size is 5"), original + original,
                      original.replace(b"original-proof", b"other-proof")):
            with self.subTest(value=value), self.assertRaises(ValueError):
                replay.verify_upload_log(value, self.selected)

    def archive(self, names=("evidence/original.log",), data=b"original process bytes"):
        path = self.root / ("archive-" + str(len(list(self.root.glob("*.zip")))) + ".zip")
        with zipfile.ZipFile(path, "w", zipfile.ZIP_STORED) as value:
            for name in names:
                value.writestr(name, data)
        return path

    def extract(self, archive, deadline=None, allowance=10**8):
        return replay.inspect_extract(archive, self.root / "extracted",
                                      time.monotonic() + 30 if deadline is None else deadline, allowance)

    def test_streamed_original_bytes_and_member_digest(self):
        data = b"original process bytes"
        report = self.extract(self.archive(data=data))
        self.assertEqual((self.root / "extracted/evidence/original.log").read_bytes(), data)
        self.assertEqual(report["members"][0]["sha256"], hashlib.sha256(data).hexdigest())
        self.assertEqual(report["expanded_bytes"], len(data))

    def test_path_traversal_absolute_drive_backslash_and_case_alias_rejected(self):
        for names in (("../outside",), ("/outside",), ("C:/outside",), ("path\\outside",),
                      ("x", "X"), ("x", "x"), ("a/./b",)):
            with self.subTest(names=names), self.assertRaises(ValueError):
                self.extract(self.archive(names))
        self.assertFalse((self.root / "outside").exists())

    def test_symlink_cannot_be_extracted(self):
        path = self.root / "link.zip"
        with zipfile.ZipFile(path, "w") as value:
            info = zipfile.ZipInfo("link")
            info.create_system = 3
            info.external_attr = (stat.S_IFLNK | 0o777) << 16
            value.writestr(info, "../outside")
        with self.assertRaises(ValueError):
            self.extract(path)

    def test_directory_payload_or_crc_is_not_skipped(self):
        path = self.archive(names=("directory/",), data=b"unreported directory payload")
        with self.assertRaises(ValueError):
            self.extract(path)
        info = zipfile.ZipInfo("directory/")
        info.file_size, info.CRC = 0, 1
        with self.assertRaises(ValueError):
            replay.safe_member(info, set())
        good = self.archive(names=("empty/",), data=b"")
        report = self.extract(good)
        self.assertEqual(report["expanded_bytes"], 0)

    def test_crc_corruption_rejected_even_with_readable_central_directory(self):
        path = self.archive()
        data = bytearray(path.read_bytes())
        data[data.index(b"original process bytes")] ^= 1
        path.write_bytes(data)
        with self.assertRaises(zipfile.BadZipFile):
            self.extract(path)

    def test_deadline_expansion_and_preexisting_destination(self):
        path = self.archive()
        with self.assertRaises(ValueError):
            self.extract(path, allowance=1)
        with self.assertRaises(ValueError):
            self.extract(path, deadline=0)
        with self.assertRaises(ValueError):
            self.extract(path)

    def test_late_final_eof_is_not_admitted(self):
        path = self.archive()
        with mock.patch.object(replay.time, "monotonic", side_effect=[0, 0, 2]):
            with self.assertRaisesRegex(ValueError, "operation_deadline"):
                self.extract(path, deadline=1)

    def test_incomplete_or_changing_api_population_rejected(self):
        class Client:
            def __init__(self, values):
                self.values = iter(values)
            def request(self, path, limit):
                return json.dumps(next(self.values)).encode()
        cases = [
            [{"total_count": 1, "jobs": []}],
            [{"total_count": 2, "jobs": [{"id": 1}, {"id": 1}]}],
            [{"total_count": 101, "jobs": [{"id": n} for n in range(100)]},
             {"total_count": 102, "jobs": [{"id": 101}]}],
        ]
        for index, pages in enumerate(cases):
            with self.subTest(index=index), self.assertRaises(ValueError):
                replay.collect_inventory(Client(pages), "/fixed", "jobs", self.root / f"page-{index}", json.loads)

if __name__ == "__main__":
    unittest.main()
