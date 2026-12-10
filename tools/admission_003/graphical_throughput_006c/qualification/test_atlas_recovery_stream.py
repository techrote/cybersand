#!/usr/bin/env python3
"""Bounded archive custody controls for the read-only recovery stream."""
import hashlib
import io
import json
from pathlib import Path
import tarfile
import tempfile
import unittest
import zipfile

import recover_atlas_cohort as recovery


class StreamControls(unittest.TestCase):
    def archive(self, entries):
        result = io.BytesIO()
        with tarfile.open(fileobj=result, mode="w") as target:
            for name, data in entries:
                item = tarfile.TarInfo(name)
                item.size = len(data)
                target.addfile(item, io.BytesIO(data))
        raw = result.getvalue()
        recovery.TAR_BYTES = len(raw)
        recovery.TAR_SHA = hashlib.sha256(raw).hexdigest()
        zipped = io.BytesIO()
        with zipfile.ZipFile(zipped, "w", zipfile.ZIP_DEFLATED) as target:
            target.writestr(recovery.TAR, raw)
        return raw, zipfile.ZipFile(io.BytesIO(zipped.getvalue()))

    def test_complete_hash_and_explicit_omissions(self):
        entries = [("godot/tests/fixture.gd", b"exact fixture\n"), (".gitattributes", b"*.gd text\n"),
                   (recovery.MISSION + "observer.py", b"exact observer\n"),
                   ("historical/unknown.bin", b"unclassified repository content\0")]
        raw, zipped = self.archive(entries)
        with zipped, tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            result = recovery.recover_source(zipped, output, {entries[0][0]})
            self.assertEqual(result["sha256"], hashlib.sha256(raw).hexdigest())
            self.assertEqual(result["bytes"], len(raw))
            self.assertEqual(len(result["members"]), 4)
            self.assertEqual(result["retained_files"], 3)
            for row, (name, data) in zip(result["members"], entries):
                self.assertEqual(row["sha256"], hashlib.sha256(data).hexdigest())
                self.assertEqual(row["bytes"], len(data))
                self.assertEqual(row["retained"], name != "historical/unknown.bin")
            self.assertIn("No unused-content claim", result["members"][-1]["retention_scope"])

    def test_missing_required_refused(self):
        _raw, zipped = self.archive([("present", b"data")])
        with zipped, tempfile.TemporaryDirectory() as temporary:
            with self.assertRaisesRegex(ValueError, "Required executed input omitted"):
                recovery.recover_source(zipped, Path(temporary), {"missing"})

    def test_complete_tar_digest_refused(self):
        _raw, zipped = self.archive([("present", b"data")])
        recovery.TAR_SHA = "0" * 64
        with zipped, tempfile.TemporaryDirectory() as temporary:
            with self.assertRaisesRegex(ValueError, "Entire executed-source tar bytes/digest differ"):
                recovery.recover_source(zipped, Path(temporary), {"present"})

    def test_duplicate_source_refused(self):
        _raw, zipped = self.archive([("same", b"first"), ("same", b"second")])
        with zipped, tempfile.TemporaryDirectory() as temporary:
            with self.assertRaisesRegex(ValueError, "Duplicate executed-source member"):
                recovery.recover_source(zipped, Path(temporary), {"same"})

    def test_unsafe_member_refused(self):
        for name in ("../escape", "/absolute", "C:/drive", "a\\escape"):
            with self.assertRaises(ValueError):
                recovery.safe_name(name)


if __name__ == "__main__":
    unittest.main()
