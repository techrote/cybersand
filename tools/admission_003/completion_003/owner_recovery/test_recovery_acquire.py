"""Adverse identity checks over retained real Candidate A producer evidence."""
from pathlib import Path
import copy
import json
import unittest

import recovery_acquire as subject

BASE = Path(__file__).resolve().parent / "fixtures"
SOURCE = "2d017008a96ad3878d8544fde251c521aed63e1a"


class EvidenceBindingTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.producer = json.loads((BASE / "16168374120-producer.json").read_text())
        cls.metadata = json.loads((BASE / "16168374120-metadata.json").read_text())
        cls.expected = {key: cls.producer[key] for key in ("id", "run_id", "run_attempt", "name")}
        cls.row = {"artifact_id": cls.metadata["id"], "artifact_digest": cls.metadata["digest"],
                   "name": cls.metadata["name"]}
        cls.log = (BASE / "scope-native-producer.log").read_bytes()

    def test_real_successful_producer_and_original_upload(self):
        subject.producer_matches(self.producer, self.expected, SOURCE)
        subject.upload_matches(self.log, self.row)

    def test_changed_source_is_rejected(self):
        with self.assertRaises(ValueError):
            subject.producer_matches(self.producer, self.expected, "0" * 40)

    def test_non_successful_or_different_producer_is_rejected(self):
        changes = {"id": self.producer["id"] + 1, "run_id": self.producer["run_id"] + 1,
                   "run_attempt": 2, "name": "unrelated successful build", "status": "in_progress",
                   "conclusion": "failure", "head_sha": "0" * 40}
        for key, value in changes.items():
            with self.subTest(key=key), self.assertRaises(ValueError):
                candidate = copy.deepcopy(self.producer)
                candidate[key] = value
                subject.producer_matches(candidate, self.expected, SOURCE)

    def test_noncanonical_numeric_identity_is_rejected(self):
        for key in ("id", "run_id", "run_attempt"):
            for value in (True, 0, -1, str(self.producer[key])):
                with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                    actual, expected = copy.deepcopy(self.producer), dict(self.expected)
                    actual[key] = expected[key] = value
                    subject.producer_matches(actual, expected, SOURCE)

    def test_changed_archive_upload_identity_is_rejected(self):
        for key, value in (("artifact_id", 1), ("artifact_digest", "sha256:" + "0" * 64),
                           ("name", "unrelated-artifact")):
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.upload_matches(self.log, {**self.row, key: value})

    def test_unsafe_archive_member_is_rejected(self):
        for value in ("", "/x", "../x", "x/../y", "x//y", "x/./y", "C:/x", "x\\y", ".", ".."):
            with self.subTest(value=value), self.assertRaises(ValueError):
                subject.safe_member(value)

    def test_original_nested_input_names_are_supported(self):
        for value in ("native-candidate/candidate-provenance.json", "delivery-receipt.json",
                      "CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-" + SOURCE + ".zip"):
            self.assertEqual(subject.safe_member(value), value)


if __name__ == "__main__":
    unittest.main()
