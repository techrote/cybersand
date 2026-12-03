import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
import review
import review_owner_archive as owner


class OwnerArchiveTests(unittest.TestCase):
    def identity(self, raw=b"inner ZIP test bytes"):
        digest = hashlib.sha256(raw).hexdigest()
        return {"source_commit": review.SOURCE, "disposition": "Draft/HOLD", "physical_owner_acceptance": False,
            "runtime_publication_eligible": False, "execution_status": "RELOCATED_AND_INDEPENDENT_EXECUTION_PENDING",
            "archive_bytes": len(raw), "archive_sha256": digest, "package_manifest_sha256": "b" * 64,
            "archive_revalidation": {"status": "passed", "source_commit": review.SOURCE, "archive_sha256": digest,
                "package_manifest_sha256": "b" * 64, "all_original_members_rehashed": True}}

    def test_complete_identity_is_retained(self):
        value = self.identity()
        owner.validate_identity(value, value["archive_bytes"])

    def test_source_disposition_and_false_execution_are_refused(self):
        for key, changed in (("source_commit", "0" * 40), ("physical_owner_acceptance", True),
                ("runtime_publication_eligible", True), ("disposition", "ACCEPT"),
                ("execution_status", "WINDOWS_PASSED"), ("archive_bytes", True), ("archive_sha256", "invalid")):
            with self.subTest(key=key):
                value = self.identity(); value[key] = changed
                with self.assertRaises(ValueError): owner.validate_identity(value, len(b"inner ZIP test bytes"))

    def test_incomplete_producer_rehash_is_refused(self):
        for key, changed in (("all_original_members_rehashed", False), ("archive_sha256", "c" * 64),
                ("source_commit", "0" * 40), ("status", "incomplete")):
            with self.subTest(key=key):
                value = self.identity(); value["archive_revalidation"][key] = changed
                with self.assertRaises(ValueError): owner.validate_identity(value, value["archive_bytes"])

    def test_exact_outer_identity_and_inner_bytes(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder); original=root/'outer.zip'; out=root/'output';out.mkdir()
            raw=b"inner ZIP test bytes"; value=self.identity(raw)
            with zipfile.ZipFile(original,'w') as archive:
                archive.writestr(owner.INNER,raw)
                archive.writestr(owner.SIDECAR,json.dumps(value))
            inner, actual=owner.read_outer(original,out)
            self.assertEqual(inner.read_bytes(),raw);self.assertEqual(actual,value)

    def test_unlisted_member_and_inner_tamper_refused(self):
        for mode in ('extra','tamper'):
            with self.subTest(mode=mode),tempfile.TemporaryDirectory() as folder:
                root=Path(folder);original=root/'outer.zip';out=root/'output';out.mkdir()
                raw=b"inner ZIP test bytes";value=self.identity(raw)
                with zipfile.ZipFile(original,'w') as archive:
                    archive.writestr(owner.INNER,b"other ZIP test bytes" if mode=='tamper' else raw)
                    archive.writestr(owner.SIDECAR,json.dumps(value))
                    if mode=='extra':archive.writestr('unlisted.txt','no')
                with self.assertRaises(ValueError):owner.read_outer(original,out)


if __name__ == '__main__':unittest.main()
