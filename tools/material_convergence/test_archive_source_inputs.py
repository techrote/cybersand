"""Raw package and canonical source identities remain distinct contracts.

These controls exercise the production helper recovered from the reviewed 6571
successor proposal. They are apparatus tests, not Windows execution receipts.
"""
from __future__ import annotations

import hashlib
import io
import unittest
import warnings
import zipfile

import publication as pub


class ArchiveSourceInputs(unittest.TestCase):
    def archive(self, records):
        stream = io.BytesIO()
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(stream, "w") as zipped:
                for name, content in records:
                    zipped.writestr("source/" + name, content)
        stream.seek(0)
        result = zipfile.ZipFile(stream)
        self.addCleanup(result.close)
        return result

    def fixture(self, name="tools/example.ps1", raw=b"a\r\nb\n", logical=b"a\nb\n"):
        identity = {"files_sha256": {"source/" + name: hashlib.sha256(raw).hexdigest()}}
        candidate = {"execution_inputs": {name: hashlib.sha256(logical).hexdigest()}}
        return self.archive([(name, raw)]), identity, candidate, pub.custody

    def test_registered_text_and_exact_raw_manifest_both_pass(self):
        result = pub.verify_archive_source_inputs(*self.fixture())
        self.assertEqual(result["normalizations"][0]["crlf_pairs"], 1)
        self.assertEqual(result["checked_inputs"], 1)
        self.assertEqual(result["source_bytes"], 5)

    def test_registered_filename_without_suffix_passes(self):
        result = pub.verify_archive_source_inputs(*self.fixture("tools/LICENSE"))
        self.assertEqual(result["checked_inputs"], 1)

    def test_binary_crlf_is_not_normalized(self):
        with self.assertRaisesRegex(ValueError, "canonical source"):
            pub.verify_archive_source_inputs(*self.fixture("godot/test.bin"))
        result = pub.verify_archive_source_inputs(*self.fixture(
            "godot/test.bin", raw=b"a\r\nb\n", logical=b"a\r\nb\n"))
        self.assertEqual(result["normalizations"], [])

    def test_non_newline_text_changes_are_refused(self):
        for raw in (b"changed\r\nb\n", b"a \r\nb\n", b"\xef\xbb\xbfa\r\nb\n", b"a\rb\n"):
            with self.subTest(raw=raw), self.assertRaisesRegex(ValueError, "canonical source"):
                pub.verify_archive_source_inputs(*self.fixture(raw=raw))

    def test_raw_manifest_mismatch_is_refused_before_normalization(self):
        zipped, identity, candidate, custody = self.fixture()
        identity["files_sha256"]["source/tools/example.ps1"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "exact raw manifest"):
            pub.verify_archive_source_inputs(zipped, identity, candidate, custody)

    def test_missing_duplicate_directory_and_empty_inputs_are_refused(self):
        for records in ([], [("tools/example.ps1", b"a\r\nb\n")] * 2):
            _, identity, candidate, custody = self.fixture()
            with self.subTest(records=records), self.assertRaisesRegex(ValueError, "Missing or duplicate"):
                pub.verify_archive_source_inputs(self.archive(records), identity, candidate, custody)
        with self.assertRaisesRegex(ValueError, "directory"):
            pub.verify_archive_source_inputs(*self.fixture("tools/example.ps1/"))
        zipped, identity, _, custody = self.fixture()
        with self.assertRaisesRegex(ValueError, "inventory is empty"):
            pub.verify_archive_source_inputs(zipped, identity, {"execution_inputs": {}}, custody)


if __name__ == "__main__":
    unittest.main()
