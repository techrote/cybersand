#!/usr/bin/env python3
"""Negative custody controls; these fixtures do not execute or qualify Godot."""
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import check_art_runtime as subject


class RuntimeAdmission(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.git("init", "--quiet")
        self.git("config", "user.name", "Runtime custody fixture")
        self.git("config", "user.email", "runtime-fixture@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        self.input = "native/include/cybersand/material.hpp"
        self.write(self.input, b"original complete fixture definition\n")
        self.runtimes = {}
        for platform in subject.PROVENANCE:
            native = "godot/addons/cybersand_native/bin/" + ("libcybersand_native.linux.x86_64.so" if platform == "linux" else "cybersand_native.windows.x86_64.dll")
            backend = "godot/addons/godot-rapier2d/bin/" + ("libgodot_rapier.linux.x86_64-unknown-linux-gnu.so" if platform == "linux" else "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll")
            self.runtimes[platform] = (native, backend)
            for kind, relative in (("native", native), ("backend", backend)):
                data = (platform + kind + "-synthetic-not-executable\n").encode()
                sha = hashlib.sha256(data).hexdigest()
                pointer = f"version https://git-lfs.github.com/spec/v1\noid sha256:{sha}\nsize {len(data)}\n".encode()
                self.write(relative, pointer)
                self.git("add", relative)
                self.write(relative, data)
                manifest = {"artifact": relative, "sha256": sha, "size": len(data),
                    "source_commit": "a" * 40, "validated_platform": platform,
                    "source_inputs": {self.input: hashlib.sha256((self.root / self.input).read_bytes()).hexdigest()}}
                provenance = subject.PROVENANCE[platform] if kind == "native" else f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json"
                self.write(provenance, json.dumps(manifest).encode())
        self.git("commit", "--quiet", "-m", "Synthetic committed payload identities")

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.root, stderr=subprocess.STDOUT)

    def write(self, relative, data):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def test_each_platform_uses_its_own_native_provenance(self):
        for platform in subject.PROVENANCE:
            result = subject.check(self.root, platform)
            native = result["provenance"]["native"]
            self.assertEqual(native["path"], subject.PROVENANCE[platform])
            self.assertEqual(native["sha256"], hashlib.sha256((self.root / native["path"]).read_bytes()).hexdigest())
            self.assertFalse(result["application_qualified"])

    def test_changed_native_definition_refuses_nonempty_binaries(self):
        self.write(self.input, b"changed current definition\n")
        with self.assertRaisesRegex(ValueError, "does not match source"):
            subject.check(self.root, "linux")

    def test_lfs_pointer_is_not_an_executed_native_payload(self):
        native = self.runtimes["linux"][0]
        self.write(native, self.git("show", "HEAD:" + native))
        with self.assertRaisesRegex(ValueError, "payload is absent or differs"):
            subject.check(self.root, "linux")

    def test_wrong_backend_payload_cannot_use_other_platform_receipt(self):
        self.write(self.runtimes["linux"][1], (self.root / self.runtimes["windows"][1]).read_bytes())
        with self.assertRaisesRegex(ValueError, "committed LFS pin"):
            subject.check(self.root, "linux")


if __name__ == "__main__":
    unittest.main()
