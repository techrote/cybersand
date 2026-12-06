"""Bounded custody controls; these do not simulate or qualify Windows execution."""
from __future__ import annotations

import copy
from pathlib import Path
import stat
import sys
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import package_mainline_feature as package
import qualify_portable


class PortableControls(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="cybersand-portable-")
        self.root = Path(self.temporary.name)

    def tearDown(self):
        self.temporary.cleanup()

    def archive(self, rows):
        target = self.root / "candidate.zip"
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
            for name, data in rows:
                archive.writestr(name, data)
        return target

    def test_pristine_archive_round_trip_and_unknown_file(self):
        archive = self.archive([("godot/project.godot", b"application"), ("candidate-manifest.json", b"{}")])
        ledger = package.inspect_zip(archive, package.sha(archive))
        target = self.root / "path with spaces"
        package.extract_zip(archive, target, ledger)
        self.assertEqual(package.files(target, omit_manifest=False), ledger)
        (target / "extra.txt").write_text("not admitted")
        self.assertNotEqual(package.files(target, omit_manifest=False), ledger)

    def test_corrupt_archive_digest_refused(self):
        archive = self.archive([("ok.txt", b"ok")])
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            package.inspect_zip(archive, "0" * 64)

    def test_case_alias_refused(self):
        archive = self.archive([("Godot.exe", b"a"), ("godot.exe", b"b")])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            package.inspect_zip(archive)

    def test_unsafe_windows_paths_refused(self):
        for name in (".", "../escape", "/absolute", "C:/drive", "path\\alias", "nul.txt", "a/COM1", "trailing.", "a//b"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                package.safe(name)

    def test_linked_zip_member_refused(self):
        archive = self.root / "candidate.zip"
        member = zipfile.ZipInfo("redirect")
        member.create_system = 3
        member.external_attr = (stat.S_IFLNK | 0o777) << 16
        with zipfile.ZipFile(archive, "w") as bundle:
            bundle.writestr(member, "elsewhere")
        with self.assertRaisesRegex(ValueError, "linked"):
            package.inspect_zip(archive)

    def test_extraction_never_reuses_existing_directory(self):
        archive = self.archive([("a", b"a")])
        target = self.root / "existing"
        target.mkdir()
        (target / "owner-save").write_text("preserve")
        with self.assertRaisesRegex(ValueError, "absent"):
            package.extract_zip(archive, target, package.inspect_zip(archive))
        self.assertEqual((target / "owner-save").read_text(), "preserve")

    def imported_fixture(self):
        root = self.root / "runtime"
        (root / "godot").mkdir(parents=True)
        (root / "godot/a.gd").write_text("extends Node\n")
        (root / "godot/image.png").write_bytes(b"image")
        (root / "godot/image.png.import").write_text("authored descriptor")
        before = package.files(root, omit_manifest=False)
        return root, before

    def test_import_metadata_is_bounded(self):
        root, before = self.imported_fixture()
        (root / "godot/a.gd.uid").write_text("uid://abc123\n")
        (root / "godot/image.png.import").write_text("regenerated descriptor")
        (root / "godot/.godot").mkdir()
        (root / "godot/.godot/cache").write_bytes(b"runtime cache")
        after = qualify_portable.verify_import_delta(root, before)
        self.assertIn("godot/a.gd.uid", after)
        self.assertNotIn("godot/.godot/cache", after)

    def test_import_source_replacement_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/a.gd").write_text("changed executable source")
        with self.assertRaisesRegex(ValueError, "immutable source"):
            qualify_portable.verify_import_delta(root, before)

    def test_import_extra_executable_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/unlisted.dll").write_bytes(b"runtime")
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

    def test_import_invalid_uid_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/a.gd.uid").write_text("not a generated UID")
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

    def test_exact_source_and_production_pins_required(self):
        pins = package.locked_dependencies()
        source = {"source_commit": "a" * 40, "source_tree": "b" * 40, "source_inputs": {"source.cpp": "c" * 64},
                  "sha256": "d" * 64, "size": 1024}
        runtime = {"schema": "cybersand-mainline-native-candidate-v1", "source_commit": source["source_commit"],
                   "source_tree": source["source_tree"], "source_inputs": source["source_inputs"], "target": "windows",
                   "artifact": package.native.NATIVE, "sha256": source["sha256"], "size": source["size"],
                   "production_promotion": False, "toolchain_lock_sha256": package.sha(ROOT / "third_party/native-toolchain.lock.json"),
                   "compiler": {"path": "compiler", "version": "clang version 23.1.0", "sha256": "e" * 64},
                   "godot_cpp": {"commit": pins["godot-cpp"]["version"], "static_library_sha256": "f" * 64}}
        receipt = {"schema": package.BUILD_SCHEMA, "complete": True, "toolchain_drift": False,
                   "source_commit": source["source_commit"], "source_tree": source["source_tree"],
                   "native_sha256": source["sha256"], "toolchain_lock_sha256": runtime["toolchain_lock_sha256"],
                   "compiler": runtime["compiler"], "godot_cpp": runtime["godot_cpp"],
                   "llvm_mingw_archive_sha256": pins["llvm-mingw"]["sha256"],
                   "scons_wheel_sha256": pins["SCons"]["sha256"], "scons_version": pins["SCons"]["version"],
                   "build_scripts": {name: package.sha(ROOT / name) for name in package.BUILD_SCRIPTS},
                   "build_logs": {label: {"sha256": "1" * 64, "bytes": 10} for label in ("godot-cpp", "extension")}}
        package.validate_build(source, runtime, receipt)
        changes = [("source_commit", "0" * 40), ("source_tree", "0" * 40), ("native_sha256", "0" * 64),
                   ("toolchain_drift", True), ("llvm_mingw_archive_sha256", "0" * 64), ("scons_version", "unqualified")]
        for key, value in changes:
            altered = copy.deepcopy(receipt)
            altered[key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                package.validate_build(source, runtime, altered)

if __name__ == "__main__":
    unittest.main()
