"""Synthetic provenance adversaries; these fixture bytes are never runtime evidence."""
import copy
import json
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
                     "godot/scripts/pixelflyers/fixture.gd",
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


    def publication(self, *, commit=True):
        """Synthetic Git/LFS records only; never execution qualification."""
        source = self.git("rev-parse", "HEAD").decode().strip()
        binaries, records = {}, {}
        for platform in ("linux", "windows"):
            binary = self.binary
            if platform == "windows":
                binary = self.root / "fixture.dll"
                data = bytearray(128)
                data[:2] = b"MZ"
                struct.pack_into("<I", data, 0x3c, 64)
                data[64:70] = b"PE\0\0\x64\x86"
                binary.write_bytes(data)
            record = subject.sourcebuild(self.root, platform, binary, subject.capture(self.root, platform))
            record.update({"status": "validated-development-runtime", "validated_platform": platform,
                           "qualification": {"claimed_by_this_manifest": True, "scope": "synthetic refusal fixture only",
                                             "execution": {"source_commit": source, "native_sha256": record["sha256"]}}})
            manifest = self.root / subject.MANIFESTS[platform]
            artifact = self.root / subject.ARTIFACTS[platform]
            artifact.parent.mkdir(parents=True, exist_ok=True)
            manifest.write_text(json.dumps(record, sort_keys=True) + "\n", encoding="utf-8")
            artifact.write_text("version https://git-lfs.github.com/spec/v1\n"
                                + "oid sha256:" + record["sha256"] + "\nsize " + str(record["size"]) + "\n",
                                encoding="utf-8")
            binaries[platform], records[platform] = binary, record
        self.git("add", "--", *sorted(subject.PUBLICATION_PATHS))
        if commit:
            self.commit()
        return source, binaries, records

    def amend(self, *paths):
        self.git("add", "--", *paths)
        self.git("-c", "user.name=fixture", "-c", "user.email=fixture@example.invalid",
                 "commit", "--amend", "--no-edit", "--quiet")

    def test_publication_child_preserves_original_build_identity(self):
        source, binaries, records = self.publication()
        publication = self.git("rev-parse", "HEAD").decode().strip()
        self.assertNotEqual(source, publication)
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                result = subject.verify_published(self.root, platform, binaries[platform], records[platform])
                self.assertEqual(result, records[platform])
                self.assertEqual(result["source_commit"], source)
                self.assertEqual(result["build_commit"], source)
                self.assertEqual(result["build_capture"]["source_commit"], source)
                with self.assertRaises(ValueError):
                    subject.verify(self.root, platform, binaries[platform], records[platform])

    def next_application_source(self):
        name = "godot/scripts/pixelflyers/fixture.gd"
        path = self.root / name
        path.write_text(path.read_text() + "// next application-only source\n")
        self.git("add", "--", name)
        self.commit()

    def test_republication_accepts_both_unchanged_verified_binary_pointers(self):
        self.publication()
        self.next_application_source()
        source, binaries, records = self.publication()
        changed = set(self.git("diff", "--name-only", source, "HEAD").decode().splitlines())
        self.assertEqual(changed, set(subject.MANIFESTS.values()))
        for platform in ("linux", "windows"):
            self.assertEqual(subject.verify_published(self.root, platform, binaries[platform], records[platform]),
                             records[platform])

    def test_republication_accepts_one_unchanged_verified_binary_pointer(self):
        self.publication()
        self.next_application_source()
        self.binary.write_bytes(self.binary.read_bytes() + b"new synthetic native bytes")
        source, binaries, records = self.publication()
        changed = set(self.git("diff", "--name-only", source, "HEAD").decode().splitlines())
        self.assertEqual(changed, set(subject.MANIFESTS.values()) | {subject.ARTIFACTS["linux"]})
        for platform in ("linux", "windows"):
            self.assertEqual(subject.verify_published(self.root, platform, binaries[platform], records[platform]),
                             records[platform])

    def test_republication_rejects_one_stale_manifest_even_with_unchanged_binaries(self):
        self.publication()
        self.next_application_source()
        _, binaries, records = self.publication(commit=False)
        self.git("checkout", "HEAD", "--", subject.MANIFESTS["windows"])
        self.commit()
        with self.assertRaises(ValueError):
            subject.verify_published(self.root, "linux", binaries["linux"], records["linux"])

    def test_publication_change_contract_rejects_empty_binary_only_or_unrelated_deltas(self):
        records = set(subject.MANIFESTS.values())
        binaries = set(subject.ARTIFACTS.values())
        for changed in (set(), binaries, {subject.MANIFESTS["linux"]},
                        records | {"godot/scripts/pixelflyers/fixture.gd"}):
            with self.subTest(changed=changed):
                self.assertFalse(subject.publication_changes_valid(changed))
        for changed in (records, records | {subject.ARTIFACTS["windows"]}, records | binaries):
            with self.subTest(changed=changed):
                self.assertTrue(subject.publication_changes_valid(changed))

    def test_publication_mode_rejects_an_unpublished_candidate(self):
        with self.assertRaises(ValueError):
            subject.verify_published(self.root, "linux", self.binary, self.manifest)

    def test_publication_rejects_missing_or_unrelated_committed_paths(self):
        base = self.git("rev-parse", "HEAD").decode().strip()
        for mode in ("missing", "application", "unrelated"):
            with self.subTest(mode=mode):
                self.git("reset", "--hard", base)
                _, binaries, records = self.publication(commit=False)
                if mode == "missing":
                    self.git("reset", "HEAD", "--", subject.ARTIFACTS["windows"])
                else:
                    name = ("godot/scripts/pixelflyers/fixture.gd" if mode == "application" else "unrelated.txt")
                    (self.root / name).write_text("unqualified change\n")
                    self.git("add", "--", name)
                self.commit()
                with self.assertRaises(ValueError):
                    subject.verify_published(self.root, "linux", binaries["linux"], records["linux"])

    def test_publication_rejects_dirty_or_staged_application_source(self):
        _, binaries, records = self.publication()
        name = "godot/scripts/pixelflyers/fixture.gd"
        for staged in (False, True):
            with self.subTest(staged=staged):
                (self.root / name).write_text("unqualified live change\n")
                if staged:
                    self.git("add", "--", name)
                with self.assertRaises(subprocess.CalledProcessError):
                    subject.verify_published(self.root, "linux", binaries["linux"], records["linux"])
                self.git("reset", "--hard", "HEAD")

    def test_publication_rejects_descendants_and_merge_commits(self):
        source, binaries, records = self.publication()
        published_tree = self.git("rev-parse", "HEAD^{tree}").decode().strip()
        self.git("-c", "user.name=fixture", "-c", "user.email=fixture@example.invalid",
                 "commit", "--allow-empty", "-qm", "later unrelated commit")
        later = self.git("rev-parse", "HEAD").decode().strip()
        with self.assertRaises(ValueError):
            subject.verify_published(self.root, "linux", binaries["linux"], records["linux"])
        merged = self.git("-c", "user.name=fixture", "-c", "user.email=fixture@example.invalid",
                          "commit-tree", published_tree, "-p", source, "-p", later, "-m", "synthetic merge").decode().strip()
        self.git("reset", "--hard", merged)
        with self.assertRaises(ValueError):
            subject.verify_published(self.root, "linux", binaries["linux"], records["linux"])

    def test_publication_rejects_relabelled_or_uncommitted_manifest(self):
        _, binaries, records = self.publication()
        for key in ("source_commit", "source_tree", "build_capture", "qualification"):
            with self.subTest(key=key):
                bad = copy.deepcopy(records["linux"])
                if key == "source_commit":
                    bad[key] = self.git("rev-parse", "HEAD").decode().strip()
                elif key == "source_tree":
                    bad[key] = "0" * 40
                elif key == "build_capture":
                    bad[key]["source_commit"] = "0" * 40
                else:
                    bad[key]["scope"] = "substituted acceptance text"
                with self.assertRaises(ValueError):
                    subject.verify_published(self.root, "linux", binaries["linux"], bad)

    def test_publication_rejects_replaced_runtime_bytes_or_pointer(self):
        _, binaries, records = self.publication()
        before = binaries["linux"].read_bytes()
        binaries["linux"].write_bytes(before + b"changed")
        with self.assertRaises(ValueError):
            subject.verify_published(self.root, "linux", binaries["linux"], records["linux"])
        binaries["linux"].write_bytes(before)
        name = subject.ARTIFACTS["linux"]
        path = self.root / name
        path.write_text(path.read_text().replace(records["linux"]["sha256"], "0" * 64))
        self.amend(name)
        with self.assertRaises(ValueError):
            subject.verify_published(self.root, "linux", binaries["linux"], records["linux"])

    def test_publication_rejects_a_committed_unqualified_record(self):
        _, binaries, records = self.publication()
        bad = records["linux"]
        bad["qualification"]["claimed_by_this_manifest"] = False
        name = subject.MANIFESTS["linux"]
        (self.root / name).write_text(json.dumps(bad) + "\n")
        self.amend(name)
        with self.assertRaises(ValueError):
            subject.verify_published(self.root, "linux", binaries["linux"], bad)


if __name__ == "__main__":
    unittest.main()
