#!/usr/bin/env python3
"""Synthetic receipts test identity rejection, never runtime performance."""
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import mainline_control_manifest as manifest


class ControlIdentityTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="mainline-controls-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.repo = self.root / "source"
        self.repo.mkdir()
        self.git("init", "--quiet")
        self.git("config", "user.name", "Control fixture")
        self.git("config", "user.email", "fixture@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        (self.repo / "native/src").mkdir(parents=True)
        (self.repo / "native/src/fixture.cpp").write_bytes(b"native fixture\n")
        (self.repo / "harness.cpp").write_bytes(b"harness fixture\n")
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", "fixture")
        self.source = self.git("rev-parse", "HEAD").strip()
        self.directory = self.root / "controls"
        patch = mock.patch.object(manifest.request, "ROOT", self.repo)
        patch.start()
        self.addCleanup(patch.stop)
        patch = mock.patch.object(manifest, "TARGET_INPUTS", {
            name: ["harness.cpp"] for name in
            ("engine_bench", "world_lifecycle", "test_epoch_wrap", "test_wave_mask_extremes")})
        patch.start()
        self.addCleanup(patch.stop)
        patch = mock.patch.object(manifest.request, "REQUIRED_ANCESTORS", {"accepted_main": self.source})
        patch.start()
        self.addCleanup(patch.stop)
        self.values = {}
        for role in ("accepted_main", "cumulative", "cumulative_verify"):
            root = self.directory / role
            root.mkdir(parents=True)
            targets = ["engine_bench", "test_epoch_wrap", "test_wave_mask_extremes"] if role.endswith("_verify") else [
                "engine_bench", "world_lifecycle", "test_epoch_wrap", "test_wave_mask_extremes"]
            value = {"status": "passed", "source_commit": self.source, "harness_commit": self.source,
                     "source_worktree_status": "", "target_platform": "linux",
                     "mode": "verify" if role.endswith("_verify") else "release",
                     "targets": targets, "executables": {},
                     "source_inputs": {
                         "native/src/fixture.cpp": hashlib.sha256(b"native fixture\n").hexdigest(),
                         "harness:harness.cpp": hashlib.sha256(b"harness fixture\n").hexdigest()}}
            for name in targets:
                data = (role + "/" + name).encode()
                (root / name).write_bytes(data)
                value["executables"][name] = hashlib.sha256(data).hexdigest()
            self.values[role] = value
            self.write(role)

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.repo), *args], text=True, stderr=subprocess.PIPE)

    def write(self, role):
        (self.directory / role / "build.json").write_text(json.dumps(self.values[role]))

    def verify(self):
        return manifest.verify(self.directory, self.source, "linux", True)

    def test_exact_control_set_verifies(self):
        self.assertEqual(len(self.verify()["controls"]), 3)

    def test_tampered_executable_is_refused(self):
        (self.directory / "cumulative/engine_bench").write_bytes(b"other binary")
        with self.assertRaisesRegex(RuntimeError, "executable differs"):
            self.verify()

    def test_relabelled_source_is_refused(self):
        self.values["cumulative"]["source_commit"] = "f" * 40
        self.write("cumulative")
        with self.assertRaisesRegex(RuntimeError, "foreign control"):
            self.verify()

    def test_dirty_or_incomplete_build_is_refused(self):
        for key, value in (("source_worktree_status", "M native/src/world.cpp"),
                           ("status", "failed"), ("mode", "release")):
            original = dict(self.values["cumulative_verify"])
            self.values["cumulative_verify"][key] = value
            self.write("cumulative_verify")
            with self.subTest(key=key), self.assertRaisesRegex(RuntimeError, "foreign control"):
                self.verify()
            self.values["cumulative_verify"] = original
            self.write("cumulative_verify")

    def test_uncommitted_input_digest_is_refused(self):
        self.values["cumulative"]["source_inputs"]["native/src/fixture.cpp"] = hashlib.sha256(b"different source\n").hexdigest()
        self.write("cumulative")
        with self.assertRaisesRegex(RuntimeError, "committed source"):
            self.verify()

    def test_missing_target_is_refused(self):
        self.values["cumulative"]["targets"].remove("test_epoch_wrap")
        self.write("cumulative")
        with self.assertRaisesRegex(RuntimeError, "foreign control"):
            self.verify()

    def test_omitted_native_input_is_refused(self):
        self.values["cumulative"]["source_inputs"].pop("native/src/fixture.cpp")
        self.write("cumulative")
        with self.assertRaisesRegex(RuntimeError, "Incomplete source input"):
            self.verify()

    def test_instrumented_performance_binary_is_refused(self):
        self.values["cumulative"]["physical_hash_oracle"] = True
        self.write("cumulative")
        with self.assertRaisesRegex(RuntimeError, "enables the fingerprint oracle"):
            self.verify()


if __name__ == "__main__":
    unittest.main()
