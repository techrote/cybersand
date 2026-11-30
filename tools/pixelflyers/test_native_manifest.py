"""Synthetic provenance adversaries; these fixture bytes are never runtime evidence."""
import copy
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest

import native_manifest as subject


class ManifestTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.git("init","--quiet")
        for name in ["native/include/cybersand/aircraft_structure.hpp",
                     "godot/native_extension/cyber_aircraft_structure.hpp",
                     "tools/build_native_extension.sh", "tools/build_native_extension_windows.sh",
                     "tools/build_pinned_godot_cpp.sh", "third_party/native-toolchain.lock.json"]:
            path = self.root/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text("// synthetic committed source fixture\n",encoding="utf-8")
        self.git("add",".")
        self.commit()
        self.binary = self.root / "fixture.so"
        data = bytearray(128)
        data[:6] = b"\x7fELF\x02\x01"
        struct.pack_into("<H",data,18,62)
        self.binary.write_bytes(data)
        self.captured = subject.capture(self.root,"linux")
        self.manifest = subject.sourcebuild(self.root,"linux",self.binary,self.captured)

    def git(self,*args):
        return subprocess.check_output(["git","-C",str(self.root),*args],stderr=subprocess.PIPE,timeout=30)

    def commit(self):
        self.git("-c","user.name=fixture","-c","user.email=fixture@example.invalid","commit","-qm","fixture")

    def test_identity_passes_without_inheriting_acceptance(self):
        self.assertEqual(subject.verify(self.root,"linux",self.binary,self.manifest),self.manifest)
        self.assertFalse(self.manifest["qualification"]["claimed_by_this_manifest"])
        self.assertNotIn("native_gates",self.manifest)
        self.assertNotIn("native_input_binding",self.manifest)

    def test_binary_tamper_refused(self):
        with self.binary.open("ab") as stream: stream.write(b"changed")
        with self.assertRaises(ValueError): subject.verify(self.root,"linux",self.binary,self.manifest)

    def test_platform_mismatch_refused(self):
        with self.assertRaises(ValueError): subject.validate_binary(self.binary,"windows")

    def test_x86_64_windows_header(self):
        data = bytearray(128)
        data[:2] = b"MZ"
        struct.pack_into("<I",data,0x3c,64)
        data[64:70] = b"PE\0\0\x64\x86"
        self.binary.write_bytes(data)
        capture = subject.capture(self.root,"windows")
        manifest = subject.sourcebuild(self.root,"windows",self.binary,capture)
        self.assertEqual(subject.verify(self.root,"windows",self.binary,manifest),manifest)
        data[68] = 0x4c
        self.binary.write_bytes(data)
        with self.assertRaises(ValueError): subject.validate_binary(self.binary,"windows")

    def test_truncated_runtime_refused(self):
        self.binary.write_bytes(b"\x7fELF")
        with self.assertRaises(ValueError): subject.validate_binary(self.binary,"linux")

    def test_dirty_native_source_refused(self):
        (self.root/"native/include/cybersand/aircraft_structure.hpp").write_text("changed\n")
        with self.assertRaises(subprocess.CalledProcessError): subject.capture(self.root,"linux")

    def test_untracked_native_header_refused(self):
        (self.root/"native/include/cybersand/untracked.hpp").write_text("untracked\n")
        with self.assertRaises(ValueError): subject.capture(self.root,"linux")

    def test_dirty_builder_refused(self):
        (self.root/"tools/build_native_extension.sh").write_text("changed\n")
        with self.assertRaises(ValueError): subject.capture(self.root,"linux")

    def test_new_commit_after_capture_refused(self):
        (self.root/"native/include/cybersand/aircraft_structure.hpp").write_text("changed\n")
        self.git("add",".")
        self.commit()
        with self.assertRaises(ValueError): subject.sourcebuild(self.root,"linux",self.binary,self.captured)

    def test_complete_roster_and_manifest_fields_enforced(self):
        for key in ["source_commit","source_tree","build_commit","sha256","source_inputs","builder_inputs","build_capture"]:
            with self.subTest(key=key):
                bad = copy.deepcopy(self.manifest)
                bad[key] = {} if isinstance(bad[key],dict) else "0"*40
                with self.assertRaises(ValueError): subject.verify(self.root,"linux",self.binary,bad)


if __name__ == "__main__":
    unittest.main()
