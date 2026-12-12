"""Join controls; synthetic receipts never stand in for hosted Windows evidence."""
from __future__ import annotations

from copy import deepcopy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import delivery_review as review

pub = review.pub
SOURCE, TREE = "a" * 40, "b" * 40


class CompleteConsumerReview(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        self.archive = self.directory / "owner.zip"
        self.evidence = self.directory / "original-evidence"
        self.evidence.mkdir()
        self.runtime = b"MZunit-test-fixture"
        self.identity = {"source_commit": SOURCE, "source_tree": TREE,
                         "native_inputs": {"native/src/world.cpp": "c" * 64},
                         "execution_inputs": {"native/src/world.cpp": "c" * 64}}
        self.candidate = dict(self.identity, schema="cybersand.material-audition.candidate",
                              schema_version=1, platform="windows",
                              artifact=pub.custody.RUNTIMES["windows"],
                              native_sha256=hashlib.sha256(self.runtime).hexdigest(),
                              native_bytes=len(self.runtime))
        self.write_archive()

    def write_archive(self):
        with zipfile.ZipFile(self.archive, "w") as zipped:
            zipped.writestr("qualification/candidate/" + pub.custody.MANIFEST,
                            json.dumps(self.candidate))
            zipped.writestr("qualification/candidate/" + Path(self.candidate["artifact"]).name,
                            self.runtime)
        self.digest = pub.custody.sha(self.archive)
        self.execution = {"source_commit": SOURCE, "archive_sha256": self.digest,
                          "package_manifest_sha256": "d" * 64}
        self.write_execution()

    def write_execution(self):
        (self.evidence / "independent-execution.json").write_text(json.dumps(self.execution))

    def run_review(self):
        return review.verify(SOURCE, self.archive, self.evidence, self.digest)

    def test_exact_candidate_reaches_complete_existing_consumer_without_publication(self):
        before = self.archive.read_bytes()
        with patch.object(pub.custody, "source_identity", return_value=self.identity), \
             patch.object(pub, "verify_independent", return_value=self.execution) as full, \
             patch.object(pub, "stage") as stage:
            result = self.run_review()
        full.assert_called_once_with(self.evidence, self.archive, self.candidate)
        stage.assert_not_called()
        self.assertEqual(result["status"], "passed")
        self.assertTrue(result["complete_verify_independent_executed"])
        self.assertFalse(result["runtime_publication_performed"])
        self.assertFalse(result["new_application_execution"])
        self.assertEqual(self.archive.read_bytes(), before)

    def test_missing_source_input_or_foreign_source_cannot_reach_complete_consumer(self):
        for key in ("source_commit", "source_tree", "native_inputs", "execution_inputs"):
            changed = deepcopy(self.identity)
            changed[key] = "f" * 40 if key.startswith("source_") else {}
            with self.subTest(key=key), patch.object(pub.custody, "source_identity", return_value=changed), \
                 patch.object(pub, "verify_independent") as full, self.assertRaisesRegex(ValueError, "source inputs"):
                self.run_review()
            full.assert_not_called()

    def test_actual_runtime_bytes_are_required_before_receipt_replay(self):
        self.runtime = b"MZchanged-runtime"
        self.write_archive()
        with patch.object(pub.custody, "source_identity", return_value=self.identity), \
             patch.object(pub, "verify_independent") as full, self.assertRaisesRegex(ValueError, "runtime bytes"):
            self.run_review()
        full.assert_not_called()

    def test_failed_complete_consumer_remains_a_failure(self):
        with patch.object(pub.custody, "source_identity", return_value=self.identity), \
             patch.object(pub, "verify_independent", side_effect=ValueError("retained full-path refusal")), \
             self.assertRaisesRegex(ValueError, "full-path refusal"):
            self.run_review()

    def test_source_and_archive_changes_during_review_are_refused(self):
        changed = dict(self.identity, source_tree="e" * 40)
        with patch.object(pub.custody, "source_identity", side_effect=[self.identity, changed]), \
             patch.object(pub, "verify_independent", return_value=self.execution), \
             self.assertRaisesRegex(ValueError, "source changed"):
            self.run_review()

        def mutate_archive(*_):
            with self.archive.open("ab") as stream:
                stream.write(b"post-review change")
            return self.execution

        with patch.object(pub.custody, "source_identity", return_value=self.identity), \
             patch.object(pub, "verify_independent", side_effect=mutate_archive), \
             self.assertRaisesRegex(ValueError, "archive changed"):
            self.run_review()

    def test_changed_receipt_or_unrequested_producer_is_refused(self):
        self.execution["archive_sha256"] = "f" * 64
        self.write_execution()
        with self.assertRaisesRegex(ValueError, "requested source or producer archive"):
            self.run_review()
        self.execution["archive_sha256"] = self.digest
        self.write_execution()

        def mutate_receipt(*_):
            self.write_execution()
            (self.evidence / "independent-execution.json").write_text("{}")
            return self.execution

        with patch.object(pub.custody, "source_identity", return_value=self.identity), \
             patch.object(pub, "verify_independent", side_effect=mutate_receipt), \
             self.assertRaisesRegex(ValueError, "receipt changed"):
            self.run_review()


if __name__ == "__main__":
    unittest.main()
