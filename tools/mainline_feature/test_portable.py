"""Bounded custody controls; these do not simulate or qualify Windows execution."""
from __future__ import annotations

import copy
import os
from pathlib import Path
import stat
import struct
import sys
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import package_mainline_feature as package
import qualify_portable

GENERATED_TEXTURE = """[remap]

importer="texture"
type="CompressedTexture2D"
uid="uid://abc123"
path="res://.godot/imported/alpha-cutout.png-e55300f0a143bde734085e86b9d9e06e.ctex"
metadata={
"vram_texture": false
}

[deps]

source_file="res://data/strata2/imports/alpha-cutout.png"
dest_files=["res://.godot/imported/alpha-cutout.png-e55300f0a143bde734085e86b9d9e06e.ctex"]

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""
TEXTURE = "godot/data/strata2/imports/alpha-cutout.png"
AUTHORED_IMPORT = "godot/addons/godot-rapier2d/Radial2D.svg.import"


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
        for name in (TEXTURE, AUTHORED_IMPORT, AUTHORED_IMPORT.removesuffix(".import")):
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes((ROOT / name).read_bytes())
        before = package.files(root, omit_manifest=False)
        return root, before

    def test_import_metadata_is_bounded(self):
        root, before = self.imported_fixture()
        (root / "godot/a.gd.uid").write_text("uid://abc123\n")
        authored = root / AUTHORED_IMPORT
        authored.write_bytes(authored.read_bytes().replace(b"\n", b"\r\n"))
        (root / (TEXTURE + ".import")).write_bytes(GENERATED_TEXTURE.replace("\n", "\r\n").encode())
        (root / "godot/.godot").mkdir()
        (root / "godot/.godot/cache").write_bytes(b"runtime cache")
        after = qualify_portable.verify_import_delta(root, before)
        self.assertIn("godot/a.gd.uid", after)
        self.assertIn(TEXTURE + ".import", after)
        self.assertNotIn("godot/.godot/cache", after)

    def test_authored_import_settings_and_uid_cannot_change(self):
        root, before = self.imported_fixture()
        path = root / AUTHORED_IMPORT
        original = path.read_bytes()
        for replacement in (b"regenerated descriptor",
                            original.replace(b"compress/mode=0", b"compress/mode=1"),
                            original.replace(b"uid://cho3shol3rky2", b"uid://replacement"),
                            original.replace(b"res://addons/", b"res://different/")):
            with self.subTest(replacement=replacement[:40]):
                path.write_bytes(replacement)
                with self.assertRaisesRegex(ValueError, "immutable source"):
                    qualify_portable.verify_import_delta(root, before)

    def test_generated_import_cannot_change_settings_or_redirect_resources(self):
        root, before = self.imported_fixture()
        path = root / (TEXTURE + ".import")
        replacements = (
            "arbitrary descriptor",
            GENERATED_TEXTURE.replace("compress/mode=0", "compress/mode=1"),
            GENERATED_TEXTURE.replace('source_file="res://data/', 'source_file="res://other/'),
            GENERATED_TEXTURE.replace('path="res://.godot/imported/', 'path="res://scripts/'),
            GENERATED_TEXTURE.replace('uid="uid://abc123"', 'uid="invalid"'),
            GENERATED_TEXTURE.replace('uid="uid://abc123"', 'uid="uid://abc123"\nuid="uid://duplicate"'),
            GENERATED_TEXTURE + 'script="res://extra.gd"\n',
        )
        for replacement in replacements:
            with self.subTest(replacement=replacement[:40]):
                path.write_text(replacement)
                with self.assertRaisesRegex(ValueError, "unregistered execution"):
                    qualify_portable.verify_import_delta(root, before)

    def test_unreviewed_new_import_descriptor_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/other.png").write_bytes((root / TEXTURE).read_bytes())
        before = package.files(root, omit_manifest=False)
        (root / "godot/other.png.import").write_text(GENERATED_TEXTURE)
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

    def test_generated_import_requires_pinned_source_artwork(self):
        root, before = self.imported_fixture()
        (root / TEXTURE).write_bytes(b"changed image")
        before = package.files(root, omit_manifest=False)
        (root / (TEXTURE + ".import")).write_text(GENERATED_TEXTURE)
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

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

    def test_build_log_retention_copies_and_accepts_same_resolved_path(self):
        source = self.root / "producer.log"
        source.write_text("Pinned godot-cpp windows build command: actual retained output\n")
        expected = {"sha256": package.sha(source), "bytes": source.stat().st_size}
        candidate = self.root / "candidate"
        candidate.mkdir()
        target = candidate / "godot-cpp-build.log"
        package.retain_build_log(source, target, expected)
        package.retain_build_log(target.parent / "." / target.name, target, expected)
        self.assertEqual(package.sha(target), expected["sha256"])
        self.assertEqual(target.stat().st_size, expected["bytes"])

    def test_changed_attested_build_log_refused_before_copy(self):
        source = self.root / "producer.log"
        source.write_text("original build output\n")
        expected = {"sha256": package.sha(source), "bytes": source.stat().st_size}
        source.write_text("changed build output\n")
        target = self.root / "godot-cpp-build.log"
        with self.assertRaisesRegex(ValueError, "changed before retention"):
            package.retain_build_log(source, target, expected)
        self.assertFalse(target.exists())
        with self.assertRaisesRegex(ValueError, "changed before retention"):
            package.retain_build_log(source, source, expected)

    def test_zero_exit_engine_errors_are_refused(self):
        for index, message in enumerate(("ERROR: native engine failure", "SCRIPT ERROR: script failure",
                                         "Parse Error: parse failure", "Compile Error: compile failure",
                                         "Failed to load script resource")):
            folder = self.root / ("error-" + str(index))
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, "Engine or script failure"):
                qualify_portable.process([sys.executable, "-c", "print(" + repr(message) + ")"], folder,
                                         cwd=self.root, env=os.environ.copy(), timeout=10)
            record = package.read(folder / "process.json")
            self.assertEqual(record["exit_code"], 0)
            self.assertTrue(record["natural_exit"])
            self.assertFalse(record["timed_out"])

    def test_clean_natural_process_is_accepted(self):
        record = qualify_portable.process([sys.executable, "-c", "print('ordinary completion')"], self.root / "clean",
                                          cwd=self.root, env=os.environ.copy(), timeout=10)
        self.assertTrue(record["natural_exit"])

    def test_vc_runtime_stager_returns_exact_dll_digest_and_refuses_mutation(self):
        source, target = self.root / "vc", self.root / "package"
        source.mkdir()
        target.mkdir()
        fixture = bytearray(70)
        fixture[:2] = b"MZ"
        struct.pack_into("<I", fixture, 0x3C, 64)
        fixture[64:] = b"PE\0\0\x64\x86"
        (source / "vcruntime140.dll").write_bytes(fixture)
        for name in package.retained.VC_RUNTIME_FILES - {"vcruntime140.dll"}:
            (source / name).write_bytes(b"licence custody fixture")
        package.write(source / "vc-runtime-provenance.json", {
            "schema": 1, "files_sha256": {name: package.sha(source / name) for name in package.retained.VC_RUNTIME_FILES}})
        digest = package.retained.stage_vc_runtime(source, target)
        self.assertIsInstance(digest, str)
        self.assertRegex(digest, r"^[0-9a-f]{64}$")
        self.assertEqual(digest, package.sha(target / "vcruntime140.dll"))
        self.assertEqual(digest, package.retained.verify_vc_runtime(target)["files_sha256"]["vcruntime140.dll"])
        (target / "vcruntime140.dll").write_bytes(fixture + b"unattested")
        with self.assertRaisesRegex(ValueError, "hash mismatch"):
            package.retained.verify_vc_runtime(target)
        (source / "vcruntime140.dll").write_bytes(fixture + b"unattested")
        with self.assertRaisesRegex(ValueError, "hash mismatch"):
            package.retained.stage_vc_runtime(source, self.root / "rejected")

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
