#!/usr/bin/env python3
"""Frozen-tree path regression and independent materialisation corruption tests."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import tarfile
import tempfile
import unittest
from unittest import mock

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("package", HERE/"megaflora_007_package.py")
package = importlib.util.module_from_spec(spec)
spec.loader.exec_module(package)
REPO = Path(os.environ.get("MEGAFLORA_PACKAGE_TEST_CHECKOUT", HERE.parents[1]))
SOURCE = "023fd847a904a1e05d549acd3de6c7178445145a"


class FrozenDependency(unittest.TestCase):
    def test_real_selected_tree_resolves_hyphenated_addon(self):
        dependency = package.rapier_dependency(REPO, SOURCE)
        self.assertEqual(dependency["path"], "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll")
        self.assertEqual(dependency["sha256"], "b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7")
        self.assertEqual(dependency["bytes"], 9987072)
        self.assertEqual((dependency["addon_tag"], dependency["crate_version"]), ("v0.35.2", "0.35.1"))

    def mutate(self, path, transform):
        original = package.git
        def overridden(root, *args):
            data = original(root, *args)
            if args == ("show", SOURCE+":"+path):
                return transform(data)
            return data
        return mock.patch.object(package, "git", side_effect=overridden)

    def test_descriptor_and_published_override_must_agree(self):
        path = "godot/addons/godot-rapier2d/godot-rapier2d.gdextension"
        with self.mutate(path, lambda b: b.replace(b"libgodot_rapier.windows.x86_64-pc-windows-msvc.dll", b"different.windows.dll")):
            with self.assertRaisesRegex(ValueError, "runtime artifact differs"):
                package.rapier_dependency(REPO, SOURCE)

    def test_lfs_payload_identity_must_agree_with_provenance(self):
        path = "godot/addons/godot-rapier2d/runtime-provenance.windows.json"
        def changed(data):
            value = json.loads(data)
            value["sha256"] = "0"*64
            return json.dumps(value).encode()
        with self.mutate(path, changed):
            with self.assertRaisesRegex(ValueError, "provenance differs from frozen LFS"):
                package.rapier_dependency(REPO, SOURCE)

    def test_build_input_drift_is_not_accepted_as_same_dependency(self):
        path = "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch"
        with self.mutate(path, lambda b: b+b"\n"):
            with self.assertRaisesRegex(ValueError, "Rapier build input differs"):
                package.rapier_dependency(REPO, SOURCE)


class SeparateLfsMaterialisation(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = self.root/"source"
        self.out = self.root/"package"
        self.rel = "godot/tools/gentek_reciprocal.exe"
        self.tracked = self.source/self.rel
        self.tracked.parent.mkdir(parents=True)
        self.payload = b"MZ frozen executable regression fixture\x00\x01"
        self.oid = hashlib.sha256(self.payload).hexdigest()
        self.pointer = f"version https://git-lfs.github.com/spec/v1\noid sha256:{self.oid}\nsize {len(self.payload)}\n".encode()
        self.tracked.write_bytes(self.pointer)
        self.object = self.root/"objects"/self.oid
        self.object.parent.mkdir()
        self.object.write_bytes(self.payload)
        def fake_git(root, *args):
            if args == ("show", SOURCE+":"+self.rel):
                return self.pointer
            if args[0:2] == ("rev-parse", "--git-path"):
                return str(self.object).encode()
            self.fail("Unexpected Git request: "+repr(args))
        patch = mock.patch.object(package, "git", side_effect=fake_git)
        patch.start()
        self.addCleanup(patch.stop)

    def test_pointer_remains_exact_and_payload_materialises_separately(self):
        package.copy_lfs(self.source, self.rel, self.out, SOURCE)
        self.assertEqual(self.tracked.read_bytes(), self.pointer)
        self.assertEqual((self.out/self.rel).read_bytes(), self.payload)

    def test_changed_tracked_pointer_is_rejected(self):
        self.tracked.write_bytes(self.pointer+b"\n")
        with self.assertRaisesRegex(ValueError, "tracked source LFS pointer changed"):
            package.copy_lfs(self.source, self.rel, self.out, SOURCE)
        self.assertFalse((self.out/self.rel).exists())

    def test_corrupt_materialised_object_is_rejected(self):
        self.object.write_bytes(b"X"+self.payload[1:])
        with self.assertRaisesRegex(ValueError, "LFS object digest/length mismatch"):
            package.copy_lfs(self.source, self.rel, self.out, SOURCE)
        self.assertFalse((self.out/self.rel).exists())

    def test_missing_materialised_object_is_rejected(self):
        self.object.unlink()
        with self.assertRaisesRegex(ValueError, "LFS object digest/length mismatch"):
            package.copy_lfs(self.source, self.rel, self.out, SOURCE)


class FrozenArchiveInputs(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.out = Path(self.temp.name)
        self.name = "godot/batch_lab/prompts/.gitattributes"
        self.original = package.git(REPO, "show", SOURCE+":"+self.name)
        (self.out/self.name).parent.mkdir(parents=True)
        (self.out/self.name).write_bytes(self.original)
        self.candidate = {"execution_inputs":{self.name:hashlib.sha256(self.original).hexdigest()}}

    def test_archive_overrides_host_crlf_and_retains_source_only_lfs_pointer(self):
        names = [self.name, "godot/.godot/.gdignore", "godot/tools/gentek_reciprocal"]
        config = {"GIT_CONFIG_COUNT":"2", "GIT_CONFIG_KEY_0":"core.eol", "GIT_CONFIG_VALUE_0":"crlf",
                  "GIT_CONFIG_KEY_1":"core.autocrlf", "GIT_CONFIG_VALUE_1":"true"}
        with tempfile.TemporaryFile() as stream, mock.patch.dict(os.environ, config):
            package.archive_source(REPO, SOURCE, stream, names)
            stream.seek(0)
            with tarfile.open(fileobj=stream) as archive:
                for name in names:
                    self.assertEqual(archive.extractfile(name).read(), package.git(REPO,"show",SOURCE+":"+name))

    def test_registered_application_input_matches(self):
        result = package.verify_application_inputs(REPO, self.out, self.candidate, SOURCE)
        self.assertEqual(result["registered_input_count"], 1)

    def test_unregistered_metadata_conversion_is_rejected(self):
        self.assertIn(b"\n", self.original)
        (self.out/self.name).write_bytes(self.original.replace(b"\r\n",b"\n").replace(b"\n",b"\r\n"))
        with self.assertRaisesRegex(ValueError, "archived application input differs"):
            package.verify_application_inputs(REPO, self.out, self.candidate, SOURCE)

    def test_missing_platform_source_input_is_rejected(self):
        (self.out/self.name).unlink()
        with self.assertRaisesRegex(ValueError, "missing archived application input"):
            package.verify_application_inputs(REPO, self.out, self.candidate, SOURCE)

    def test_only_original_declared_text_normalization_is_retained(self):
        name = "godot/.godot/.gdignore"
        original = package.git(REPO,"show",SOURCE+":"+name)
        (self.out/name).parent.mkdir(parents=True)
        (self.out/name).write_bytes(original.replace(b"\n",b"\r\n"))
        candidate = {"execution_inputs":{name:hashlib.sha256(original).hexdigest()}}
        self.assertEqual(package.verify_application_inputs(REPO,self.out,candidate,SOURCE)["registered_input_count"],1)


if __name__ == "__main__":
    unittest.main()
