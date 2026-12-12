#!/usr/bin/env python3
"""Synthetic custody and readiness controls; not Windows application evidence."""
import copy
import json
import unittest
from admission_windows_delivery import verify_coverage, launch_admission, MARKER

SOURCE = "a" * 40
TREE = "b" * 40


class DeliveryContracts(unittest.TestCase):
    def report(self):
        return {"schema": "windows-godot-sharded-coverage-v2", "status": "passed",
                "source_sha": SOURCE, "source_tree": TREE, "run_id": "123", "attempt": "2",
                "unique_case_count": 12, "applicable_case_count": 12, "raw_logs_verified": 14,
                "artifact_custody": {"schema": "godot-artifact-custody-v1", "source_sha": SOURCE,
                    "run_id": "123", "consumer_attempt": "2", "platform": "windows",
                    "runtime": {"artifact_id": 17, "producer_attempt": "1", "api_head_sha": SOURCE}}}

    def verify(self, report):
        return verify_coverage(report, SOURCE, TREE, "123", "2", "17", "1")

    def test_original_receipt_and_prior_actual_producer_attempt(self):
        self.assertEqual(self.verify(self.report()), 12)

    def test_wrong_source_tree_run_attempt_counts_and_status_refuse(self):
        for key, value in (("source_sha", "c"*40), ("source_tree", "c"*40), ("run_id", "124"),
                           ("attempt", "1"), ("unique_case_count", 11), ("raw_logs_verified", 1),
                           ("status", "failed")):
            with self.subTest(key=key):
                row = self.report()
                row[key] = value
                with self.assertRaises(ValueError):
                    self.verify(row)

    def test_wrong_native_artifact_producer_attempt_and_head_refuse(self):
        for key, value in (("artifact_id", 18), ("artifact_id", "17"),
                           ("producer_attempt", "2"), ("api_head_sha", "c"*40)):
            with self.subTest(key=key, value=value):
                row = self.report()
                row["artifact_custody"]["runtime"][key] = value
                with self.assertRaises(ValueError):
                    self.verify(row)

    def test_exact_ordinary_workbench_admission(self):
        row = {"source_revision": SOURCE, "workbench_script": "res://scripts/shared_workbench.gd",
               "world_generation": 1, "worker_id": "-42", "extent": [1024, 512]}
        good = MARKER + json.dumps(row)
        self.assertEqual(launch_admission(good, SOURCE), row)
        for key, value in (("source_revision", TREE), ("world_generation", 0), ("worker_id", "0"),
                           ("extent", [1, 0]), ("workbench_script", "res://tests/fake.gd")):
            bad = copy.deepcopy(row)
            bad[key] = value
            with self.assertRaises(ValueError):
                launch_admission(MARKER + json.dumps(bad), SOURCE)
        for bad in ("", good + "\n" + good):
            with self.assertRaises(ValueError):
                launch_admission(bad, SOURCE)


if __name__ == "__main__":
    unittest.main()
