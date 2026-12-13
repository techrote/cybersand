import hashlib
import importlib.util
import io
import json
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import unittest
import zipfile

import evidence_archive as archive


class MultipartEvidenceTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.original = self.root / "original evidence.zip"
        with zipfile.ZipFile(self.original, "w") as packed:
            packed.writestr("original/ticks.csv", "tick,native_ns\n1,42\n")
            packed.writestr("original/state.bin", bytes(range(256)))
        self.raw = self.original.read_bytes()
        self.digest = hashlib.sha256(self.raw).hexdigest()

    def split(self):
        descriptor = archive.segment_archive(self.original, part_bytes=128)
        return json.loads(descriptor.read_text())

    def read(self, path=None, module=archive):
        with module.open_archive(path or self.original, self.digest, len(self.raw)) as source:
            return source.read()

    def test_legacy_flat_archive_and_receipt_mismatch(self):
        self.assertEqual(self.read(), self.raw)
        with self.assertRaisesRegex(ValueError, "digest differs"):
            with archive.open_archive(self.original, "0" * 64, len(self.raw)):
                pass

    def test_missing_part_is_not_hidden_by_complete_local_archive(self):
        value = self.split()
        (self.root / value["parts"][1]["file"]).unlink()
        self.assertTrue(self.original.exists())
        with self.assertRaisesRegex(ValueError, "missing or linked part"):
            self.read()

    def test_corrupt_part_is_not_hidden_by_complete_local_archive(self):
        value = self.split()
        part = self.root / value["parts"][0]["file"]
        raw = bytearray(part.read_bytes())
        raw[-1] ^= 1
        part.write_bytes(raw)
        with self.assertRaisesRegex(ValueError, "part content differs"):
            self.read()

    def test_manifest_order_extent_and_external_path_refused(self):
        value = self.split()
        descriptor = archive.manifest_path(self.original)
        for mutation in ("ordering", "length", "path", "original"):
            changed = json.loads(json.dumps(value))
            if mutation == "ordering":
                changed["parts"][0], changed["parts"][1] = changed["parts"][1], changed["parts"][0]
            elif mutation == "length":
                changed["parts"][0]["bytes"] += 1
            elif mutation == "path":
                changed["parts"][0]["file"] = "../outside.part"
            else:
                changed["original_sha256"] = "0" * 64
            descriptor.write_text(json.dumps(changed))
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                self.read()

    def test_roundtrip_without_flat_file_and_original_zip_members(self):
        self.split()
        self.original.unlink()
        self.assertEqual(self.read(), self.raw)
        with archive.open_archive(self.original, self.digest, len(self.raw)) as source:
            with zipfile.ZipFile(source) as packed:
                self.assertEqual(packed.read("original/state.bin"), bytes(range(256)))

    def test_fresh_git_export_requires_every_committed_part(self):
        # Reproduce the delivery fault: the old complete ZIP is ignored and
        # exists only in the producer checkout. Only committed parts may qualify.
        value = self.split()
        (self.root / ".gitignore").write_text("*.zip\n")
        (self.root / ".gitattributes").write_text("*.part-* -text -diff\n")
        shutil.copyfile(archive.__file__, self.root / "archive_io.py")
        def git(*args):
            return subprocess.check_output(["git", "-C", str(self.root), *args], stderr=subprocess.PIPE)
        git("init", "-q")
        git("add", ".")
        git("-c", "user.name=Evidence test", "-c", "user.email=evidence@example.invalid",
            "commit", "-qm", "Retain parts only")
        self.assertNotIn(self.original.name.encode(), git("ls-files", "--", "*.zip"))
        fresh = self.root / "fresh Git export with spaces"
        fresh.mkdir()
        with tarfile.open(fileobj=io.BytesIO(git("archive", "HEAD"))) as packed:
            packed.extractall(fresh, filter="data")
        self.assertFalse((fresh / self.original.name).exists())
        spec = importlib.util.spec_from_file_location("exported_archive_io", fresh / "archive_io.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.assertEqual(self.read(fresh / self.original.name, module), self.raw)
        part = fresh / value["parts"][0]["file"]
        saved = part.read_bytes()
        part.unlink()
        with self.assertRaisesRegex(ValueError, "missing or linked part"):
            self.read(fresh / self.original.name, module)
        part.write_bytes(bytes([saved[0] ^ 1]) + saved[1:])
        with self.assertRaisesRegex(ValueError, "part content differs"):
            self.read(fresh / self.original.name, module)


if __name__ == "__main__":
    unittest.main()
