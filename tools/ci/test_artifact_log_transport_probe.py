#!/usr/bin/env python3
"""Reject false historical receipt inputs before lossless transport replay."""
import copy
import hashlib
import io
import json
from pathlib import Path
import tempfile
import time
import unittest
import zipfile

import artifact_log_transport_probe as probe
from godot_attempt_custody import CustodyError


class OriginalReceiptTests(unittest.TestCase):
    def setUp(self):
        self.log = b"original application output\n"
        self.row = {"receipt_path": "case/timings.json", "case_name": "original_case", "shard_index": 68,
                    "log_path": "case/original_case.log", "log_bytes": len(self.log),
                    "log_sha256": hashlib.sha256(self.log).hexdigest()}
        self.selection = {"source_sha": "a" * 40, "source_tree": "b" * 40, "run_id": 123, "run_attempt": 1}
        self.receipt = {"status": "passed", "completed": True,
                        "identity": {"source_sha": "a" * 40, "source_tree": "b" * 40, "run_id": "123",
                                     "run_attempt": "1", "shard_index": 68, "shard_count": 132},
                        "results": [{"name": "original_case", "role": "case", "status": "passed",
                                     "returncode": 0, "natural_completion": True, "skip_messages": [],
                                     "timeout_kind": None, "launch_error": None, "capture_error": None,
                                     "diagnostic_error": False, "log": "original_case.log",
                                     "log_sha256": self.row["log_sha256"], "seconds": 1.0,
                                     "command": ["godot", "--script", "res://tests/original_case.gd"],
                                     "timeout_seconds": 1200.0, "requires_display": False}]}

    def archive(self, receipt=None, log=None):
        value = io.BytesIO()
        with zipfile.ZipFile(value, "w") as archive:
            archive.writestr(self.row["receipt_path"], json.dumps(receipt if receipt is not None else self.receipt))
            archive.writestr(self.row["log_path"], self.log if log is None else log)
        return value.getvalue()

    def check_receipt(self, receipt):
        with zipfile.ZipFile(io.BytesIO(self.archive(receipt))) as archive:
            return probe.original_receipt(archive, self.row, self.selection)

    def test_original_receipt_stays_historical(self):
        value = self.check_receipt(self.receipt)
        self.assertEqual(value["original_case"]["log_sha256"], self.row["log_sha256"])
        self.assertEqual(value["qualification"], "historical receipt authenticated; no case renewal")

    def test_failed_or_incomplete_producer_rejected(self):
        for field, value in (("status", "failed"), ("completed", False), ("completed", 1)):
            with self.subTest(field=field, value=value):
                receipt = copy.deepcopy(self.receipt)
                receipt[field] = value
                with self.assertRaises(CustodyError):
                    self.check_receipt(receipt)

    def test_wrong_source_run_attempt_or_assignment_rejected(self):
        for field, value in (("source_sha", "c" * 40), ("source_tree", "c" * 40), ("run_id", "124"),
                             ("run_attempt", "2"), ("shard_index", 69), ("shard_count", 133)):
            with self.subTest(field=field):
                receipt = copy.deepcopy(self.receipt)
                receipt["identity"][field] = value
                with self.assertRaises(CustodyError):
                    self.check_receipt(receipt)

    def test_failed_skipped_unnatural_or_false_exit_rejected(self):
        for field, value in (("status", "failed"), ("role", "import"), ("returncode", 1),
                             ("returncode", False), ("natural_completion", False), ("skip_messages", ["skip"]),
                             ("timeout_kind", "ordinary"), ("capture_error", "lost bytes"),
                             ("launch_error", "missing"), ("diagnostic_error", True)):
            with self.subTest(field=field):
                receipt = copy.deepcopy(self.receipt)
                receipt["results"][0][field] = value
                with self.assertRaises(CustodyError):
                    self.check_receipt(receipt)

    def test_missing_and_duplicate_case_rejected(self):
        for rows in ([], self.receipt["results"] * 2):
            receipt = copy.deepcopy(self.receipt)
            receipt["results"] = rows
            with self.assertRaises(CustodyError):
                self.check_receipt(receipt)

    def test_changed_log_seal_and_path_rejected(self):
        for field, value in (("log_sha256", "c" * 64), ("log", "other.log")):
            receipt = copy.deepcopy(self.receipt)
            receipt["results"][0][field] = value
            with self.assertRaises(CustodyError):
                self.check_receipt(receipt)

    def test_changed_case_execution_contract_rejected(self):
        for field, value in (("command", ["godot", "--script", "res://tests/other.gd"]),
                             ("timeout_seconds", 1800), ("requires_display", True)):
            receipt = copy.deepcopy(self.receipt)
            receipt["results"][0][field] = value
            with self.assertRaises(CustodyError):
                self.check_receipt(receipt)

    def test_original_byte_import_checks_exact_log_hash(self):
        with tempfile.TemporaryDirectory() as temporary:
            original, receipt = probe.unpack_pinned_original(self.archive(), Path(temporary) / "good",
                                                             self.row, self.selection, time.monotonic() + 10)
            self.assertEqual(original[self.row["log_path"]]["sha256"], self.row["log_sha256"])
            with self.assertRaises(CustodyError):
                probe.unpack_pinned_original(self.archive(log=b"x" * len(self.log)), Path(temporary) / "bad",
                                             self.row, self.selection, time.monotonic() + 10)

    def test_expired_common_deadline_rejected(self):
        with self.assertRaises(TimeoutError):
            probe.stream(io.BytesIO(self.log), None, time.monotonic() - 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
