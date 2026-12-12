#!/usr/bin/env python3
"""Synthetic native admission controls; these bytes are never executed."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import native_runtime as native


class NativeAdmission(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="native-admission-test-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.git("init", "-q")
        self.git("config", "user.email", "qualification@example.invalid")
        self.git("config", "user.name", "Native admission control")
        for name in native.INPUTS + ["native/src/witness.cpp", "native/include/witness.hpp", "godot/native_extension/witness.cpp",
                                    "native/experiments/terramechanics/lab.cpp", "native/experiments/terramechanics/contact.hpp",
                                    "tools/objectshard_m5/native_debris/world_lane.hpp"]:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("// synthetic admission source\n")
        self.git("add", ".")
        self.git("commit", "-qm", "synthetic source identity")
        self.library = self.root / native.NAMES["linux"]
        header = bytearray(2048)
        header[:6] = b"\x7fELF\x02\x01"
        header[18:20] = (62).to_bytes(2, "little")
        self.library.write_bytes(header)
        self.manifest = self.root / "native-candidate.json"
        self.record = native.create(self.root, self.library, "linux", {
            # Synthetic bytes only: populate the complete required positive
            # schema so each refusal control reaches its intended boundary.
            "platform":"linux", "compiler":"g++-13 (synthetic admission fixture) 13.3.0\n",
            "godot_cpp_commit":"101ae38034304346a46ea9ea84ae156d3e860496",
            "scons":"4.10.1", "godot_cpp_library_sha256":"1"*64,
            "toolchain_drift":False, "windows_toolchain_archive_sha256":None})
        self.write()

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], stderr=subprocess.PIPE, text=True).strip()

    def write(self):
        self.manifest.write_text(json.dumps(self.record))

    def test_matching_source_hash_platform(self):
        result = native.verify(self.root, self.manifest, "linux")
        self.assertTrue(result["source_inputs_match"])
        self.assertFalse(result["accepted_runtime_publication"])

    def test_modified_source_is_refused(self):
        (self.root / "native/src/witness.cpp").write_text("// changed source\n")
        self.git("add", ".")
        self.git("commit", "-qm", "changed native input")
        with self.assertRaisesRegex(ValueError, "source input mismatch"):
            native.verify(self.root, self.manifest, "linux")

    def test_terramechanics_dependency_change_requires_genuine_rebuild(self):
        name = "native/experiments/terramechanics/contact.hpp"
        self.assertIn(name, self.record["source_inputs"])
        (self.root / name).write_text("// changed compiled vehicle dependency\n")
        self.git("add", name)
        self.git("commit", "-qm", "changed terramechanics input")
        with self.assertRaisesRegex(ValueError, "source input mismatch"):
            native.verify(self.root, self.manifest, "linux")

    def test_objectshard_dependency_change_requires_genuine_rebuild(self):
        name = "tools/objectshard_m5/native_debris/world_lane.hpp"
        self.assertIn(name, self.record["source_inputs"])
        (self.root / name).write_text("// changed compiled ObjectShard dependency\n")
        self.git("add", name)
        self.git("commit", "-qm", "changed ObjectShard input")
        with self.assertRaisesRegex(ValueError, "source input mismatch"):
            native.verify(self.root, self.manifest, "linux")

    def test_wrong_source_tree_is_refused(self):
        self.record["source_tree"] = "0" * 40
        self.write()
        with self.assertRaisesRegex(ValueError, "tree mismatch"):
            native.verify(self.root, self.manifest, "linux")

    def test_wrong_hash_is_refused(self):
        self.library.write_bytes(self.library.read_bytes() + b"changed")
        with self.assertRaisesRegex(ValueError, "hash/size mismatch"):
            native.verify(self.root, self.manifest, "linux")

    def test_wrong_platform_label_is_refused(self):
        self.record["platform"] = "windows"
        self.write()
        with self.assertRaisesRegex(ValueError, "platform/schema mismatch"):
            native.verify(self.root, self.manifest, "linux")

    def test_renamed_elf_cannot_pass_as_windows_with_matching_hash(self):
        destination = self.root / native.NAMES["windows"]
        destination.write_bytes(self.library.read_bytes())
        self.record.update(platform="windows", artifact=destination.name)
        self.write()
        with self.assertRaisesRegex(ValueError, "format or architecture mismatch"):
            native.verify(self.root, self.manifest, "windows")

    def test_wrong_machine_is_refused_even_with_updated_digest(self):
        data = bytearray(self.library.read_bytes())
        data[18:20] = (183).to_bytes(2, "little")
        self.library.write_bytes(data)
        self.record["sha256"] = native.admission.digest(self.library)
        self.write()
        with self.assertRaisesRegex(ValueError, "format or architecture mismatch"):
            native.verify(self.root, self.manifest, "linux")

    def test_compiler_identity_must_be_text(self):
        self.record["toolchain"]["compiler"] = True
        self.write()
        with self.assertRaisesRegex(ValueError, "compiler/dependency identity"):
            native.verify(self.root, self.manifest, "linux")

    def test_valid_windows_compiler_receipt_cannot_admit_linux_binary(self):
        self.record['toolchain'].update(platform='windows',
            compiler='clang version 23.1.0 (synthetic admission fixture)\nTarget: x86_64-w64-windows-gnu\n',
            windows_toolchain_archive_sha256='cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65')
        native.verify_toolchain(self.record['toolchain'],'windows')
        self.write()
        with self.assertRaisesRegex(ValueError,'toolchain scope'):
            native.verify(self.root,self.manifest,'linux')

    def test_manifest_creation_refuses_actual_build_input_drift(self):
        (self.root / 'tools/requirements-build.txt').write_bytes(b'changed before manifest creation\n')
        with self.assertRaisesRegex(ValueError, 'Uncommitted native build input'):
            native.create(self.root, self.library, 'linux', self.record['toolchain'])

    def test_explicit_lf_attributes_close_windows_native_checkout_drift(self):
        self.git('config', 'core.autocrlf', 'false')
        self.git('config', 'core.eol', 'crlf')
        paths = ['tools/requirements-build.txt', 'tools/toolchains/g++']
        (self.root / '.gitattributes').write_text('* text=auto\n')
        self.git('add', '.gitattributes')
        self.git('commit', '-qm', 'synthetic native Windows text checkout')
        for relative in paths:
            (self.root / relative).unlink()
        self.git('checkout-index', '--force', '--', *paths)
        self.assertTrue(all(b'\r\n' in (self.root / relative).read_bytes() for relative in paths))
        with self.assertRaisesRegex(ValueError, 'Uncommitted native build input'):
            native.create(self.root, self.library, 'linux', self.record['toolchain'])
        # Consume the actual repository attributes, not a duplicate test rule.
        (self.root / '.gitattributes').write_bytes((native.ROOT / '.gitattributes').read_bytes())
        self.git('add', '.gitattributes')
        self.git('commit', '-qm', 'apply source-exact build-input line ending policy')
        for relative in paths:
            (self.root / relative).unlink()
        self.git('checkout-index', '--force', '--', *paths)
        self.assertTrue(all(b'\r' not in (self.root / relative).read_bytes() for relative in paths))
        record = native.create(self.root, self.library, 'linux', self.record['toolchain'])
        self.assertEqual(record['build_inputs'], native.inputs(self.root, record['source_commit']))


if __name__ == "__main__":
    unittest.main()
