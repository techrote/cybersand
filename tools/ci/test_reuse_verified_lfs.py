"""Real Git/LFS witnesses for pristine packaging object reuse; no application run."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest
from unittest import mock

import reuse_verified_lfs as reuse


class VerifiedReuse(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="verified LFS reuse ", ignore_cleanup_errors=True)
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name).resolve()
        self.source = self.root / "qualified donor"
        self.destination = self.root / "pristine packaging"
        self.source.mkdir()
        environment = mock.patch.dict(os.environ, {"GIT_LFS_SKIP_SMUDGE": "1"})
        environment.start()
        self.addCleanup(environment.stop)
        self.env = dict(os.environ, GIT_LFS_SKIP_SMUDGE="1")
        self.command(self.source, "init", "-q")
        self.command(self.source, "config", "user.name", "Local fixture")
        self.command(self.source, "config", "user.email", "fixture@example.invalid")
        self.command(self.source, "config", "core.autocrlf", "false")
        self.command(self.source, "lfs", "install", "--local")
        (self.source / ".gitattributes").write_text("*.dll filter=lfs diff=lfs merge=lfs -text\n*.exe filter=lfs diff=lfs merge=lfs -text\n")
        self.paths = ["native/runtime.dll", "tools/native helper.exe"]
        for number, path in enumerate(self.paths):
            target = self.source / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(b"MZ\0" + bytes(range(256)) * (8192 + number))
        self.command(self.source, "add", ".gitattributes", *self.paths)
        self.command(self.source, "commit", "-qm", "Retained fixture objects")
        self.commit = self.command(self.source, "rev-parse", "HEAD").decode().strip()
        self.command(self.root, "clone", "-q", str(self.source), str(self.destination))
        self.command(self.destination, "lfs", "install", "--local")
        self.pointers = {path: self.command(self.source, "show", "HEAD:" + path) for path in self.paths}
        for path in self.paths:
            self.assertEqual((self.destination / path).read_bytes(), self.pointers[path])

    def command(self, root, *args):
        return subprocess.check_output(["git", *args], cwd=root, env=self.env, stderr=subprocess.PIPE, timeout=120)

    def invoke(self):
        return reuse.reuse(self.source, self.destination, self.commit, self.paths)

    def test_direct_copy_witness_and_normal_checkout_preserve_exact_clean_source(self):
        first = self.paths[0]
        shutil.copyfile(self.source / first, self.destination / first)
        self.assertTrue(self.command(self.destination, "status", "--porcelain=v1"))
        self.assertEqual(self.command(self.destination, "diff", "--exit-code"), b"")
        with self.assertRaisesRegex(ValueError, "pristine LFS pointer"):
            self.invoke()
        (self.destination / first).write_bytes(self.pointers[first])
        tree = self.command(self.destination, "write-tree")
        result = self.invoke()
        self.assertTrue(result["passed"])
        self.assertFalse(result["network_fetch"])
        self.assertEqual(len(result["objects"]), 2)
        self.assertEqual(self.command(self.destination, "status", "--porcelain=v1"), b"")
        self.assertEqual(self.command(self.destination, "write-tree"), tree)
        for path in self.paths:
            self.assertEqual((self.destination / path).read_bytes(), (self.source / path).read_bytes())
            self.assertEqual(self.command(self.destination, "show", ":" + path), self.pointers[path])

    def test_changed_donor_is_refused_before_destination_materialization(self):
        target = self.source / self.paths[-1]
        with target.open("r+b") as stream:
            stream.write(b"bad")
        with self.assertRaisesRegex(ValueError, "Donor bytes differ"):
            self.invoke()
        for path in self.paths:
            self.assertEqual((self.destination / path).read_bytes(), self.pointers[path])

    def test_foreign_source_and_changed_destination_are_refused(self):
        with self.assertRaisesRegex(ValueError, "selected source"):
            reuse.reuse(self.source, self.destination, "1" * 40, self.paths)
        first = self.paths[0]
        (self.destination / first).write_bytes(b"local authored bytes")
        with self.assertRaisesRegex(ValueError, "pristine LFS pointer"):
            self.invoke()
        self.assertEqual((self.destination / first).read_bytes(), b"local authored bytes")


if __name__ == "__main__":
    unittest.main()
