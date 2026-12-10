#!/usr/bin/env python3
"""Bounded authoring-path and evidence-ownership controls; no Godot or compiler."""
from __future__ import annotations

import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

import run_originals

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools/material_catalogue"))
spec = importlib.util.spec_from_file_location("lab", ROOT / "tools/material_catalogue/lab.py")
lab = importlib.util.module_from_spec(spec)
sys.modules["lab"] = lab
spec.loader.exec_module(lab)


class ExternalProfileControls(unittest.TestCase):
    def setUp(self):
        self.owner = tempfile.TemporaryDirectory(prefix="006c-profile-controls-")
        self.base = Path(self.owner.name).resolve()
        self.root = self.base / "repository"
        self.root.mkdir()
        self.output = self.root / "build" / "case"
        self.output.mkdir(parents=True)
        self.temp = self.base / "runner-temp"
        self.temp.mkdir()
        self.environment = patch.dict(os.environ, {"RUNNER_TEMP": str(self.temp)})
        self.environment.start()

    def tearDown(self):
        self.environment.stop()
        self.owner.cleanup()

    def fresh(self):
        return run_originals.profile_location(self.root, self.output, "material-lab")

    def test_unrelated_routes_keep_the_original_location(self):
        path, custody = run_originals.profile_location(self.root, self.output, "step")
        self.assertEqual(path, self.output / "profiles")
        self.assertFalse(custody["external_owned_root"])

    def test_other_platforms_and_routes_do_not_inherit_a_windows_compiler(self):
        self.assertEqual(run_originals.original_material_lab_toolchain(ROOT, "step", "windows"), ({}, None))
        self.assertEqual(run_originals.original_material_lab_toolchain(ROOT, "material-lab", "linux"), ({}, None))

    def test_absent_original_windows_compiler_refuses_instead_of_falling_back(self):
        if os.name == "nt":
            self.skipTest("This absence control runs on the independent Linux reviewer; actual Windows version is checked by the observer")
        with self.assertRaisesRegex(ValueError, "Original Windows Material Lab compiler is unavailable"):
            run_originals.original_material_lab_toolchain(ROOT, "material-lab", "windows")

    def test_actual_original_response_guard_accepts_external_and_refuses_internal(self):
        external, custody = self.fresh()
        self.assertTrue(custody["created_new_empty"])
        self.assertFalse(external.is_relative_to(self.root))
        # Invoke the unchanged original guard, using its actual source root.
        lab._protocol_paths({"op": "create"}, external / "request.json", external / "response.json", None)
        with self.assertRaises(Exception) as caught:
            lab._protocol_paths({"op": "create"}, external / "request.json",
                                lab.ROOT / "build" / "006c-response-must-be-refused.json", None)
        self.assertIn("response must be outside the source repository", str(caught.exception))
        self.assertFalse((lab.ROOT / "build" / "006c-response-must-be-refused.json").exists())

    def test_inside_repository_runner_temp_is_refused_and_new_empty_root_removed(self):
        with patch.dict(os.environ, {"RUNNER_TEMP": str(self.output)}):
            with self.assertRaisesRegex(ValueError, "outside the source repository"):
                self.fresh()
        self.assertEqual(list(self.output.iterdir()), [])

    def test_two_new_roots_never_share_an_owner(self):
        first, _ = self.fresh()
        second, _ = self.fresh()
        self.assertNotEqual(first, second)
        self.assertNotEqual(first.stat().st_ino, second.stat().st_ino)

    def test_all_profile_evidence_is_retained_before_owned_cleanup(self):
        profile, custody = self.fresh()
        payloads = {"1/APPDATA/Godot/app_userdata/Cyber Sand Reference Sandbox/capture.png": b"raw image",
                    "1/TEMP/response.json": b'{"ok":true}',
                    "2/TEMP/compiled/experiment.bin": bytes(range(256)),
                    "3/XDG_DATA_HOME/authoring.log": b"original authoring output\n"}
        for name, payload in payloads.items():
            path = profile / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(payload)
        (profile / "empty-directory").mkdir()
        run_originals.retain_external_profiles(profile, self.output, custody)
        self.assertFalse(profile.exists())
        self.assertTrue(custody["cleanup_completed"] and custody["archived"])
        manifest_path = self.output / custody["manifest"]
        self.assertEqual(hashlib.sha256(manifest_path.read_bytes()).hexdigest(), custody["manifest_sha256"])
        manifest = json.loads(manifest_path.read_text())
        self.assertEqual({row["path"] for row in manifest["files"]}, set(payloads))
        for row in manifest["files"]:
            self.assertEqual(row["sha256"], hashlib.sha256(payloads[row["path"]]).hexdigest())
            self.assertEqual((self.output / manifest["retained_root"] / row["path"]).read_bytes(), payloads[row["path"]])
        self.assertTrue((self.output / manifest["retained_root"] / "empty-directory").is_dir())

    def test_foreign_symlink_is_refused_without_deleting_foreign_or_owned_data(self):
        profile, custody = self.fresh()
        foreign = self.base / "foreign.txt"
        foreign.write_bytes(b"foreign owner")
        (profile / "aliased-response").symlink_to(foreign)
        with self.assertRaisesRegex(ValueError, "bounded regular file"):
            run_originals.retain_external_profiles(profile, self.output, custody)
        self.assertTrue(profile.exists())
        self.assertEqual(foreign.read_bytes(), b"foreign owner")
        self.assertFalse(custody["archived"])

    def test_replaced_root_is_refused_before_copy_or_cleanup(self):
        profile, custody = self.fresh()
        prior = profile.with_name(profile.name + "-retained-original")
        profile.rename(prior)
        profile.mkdir()
        (profile / "foreign.txt").write_bytes(b"replacement owner")
        with self.assertRaisesRegex(ValueError, "owner was replaced"):
            run_originals.retain_external_profiles(profile, self.output, custody)
        self.assertTrue(prior.exists() and profile.exists())
        self.assertFalse((self.output / "material-lab-profile-evidence").exists())

    def test_corrupted_copy_refuses_cleanup(self):
        profile, custody = self.fresh()
        (profile / "response.json").write_bytes(b"original response")
        actual_copy = shutil.copy2
        def corrupt(source, destination):
            actual_copy(source, destination)
            Path(destination).write_bytes(b"wrong")
        with patch.object(run_originals.shutil, "copy2", side_effect=corrupt):
            with self.assertRaisesRegex(ValueError, "changed during retention"):
                run_originals.retain_external_profiles(profile, self.output, custody)
        self.assertEqual((profile / "response.json").read_bytes(), b"original response")
        self.assertFalse(custody["cleanup_completed"])

    def test_preexisting_archive_is_refused_without_overwrite(self):
        profile, custody = self.fresh()
        destination = self.output / "material-lab-profile-evidence"
        destination.mkdir()
        (destination / "existing.txt").write_bytes(b"existing owner")
        with self.assertRaises(FileExistsError):
            run_originals.retain_external_profiles(profile, self.output, custody)
        self.assertTrue(profile.exists())
        self.assertEqual((destination / "existing.txt").read_bytes(), b"existing owner")


if __name__ == "__main__":
    unittest.main()
