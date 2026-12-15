#!/usr/bin/env python3
"""Committed template pins are authoritative over downloads and restored caches."""
from __future__ import annotations

import copy
import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

SPEC = importlib.util.spec_from_file_location("web_prepare", Path(__file__).with_name("prepare_toolchain.py"))
assert SPEC and SPEC.loader
prepare = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(prepare)


class TemplatePinTests(unittest.TestCase):
    def test_missing_or_changed_cache_is_refused(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            expected = {"web_dlink_release.zip": hashlib.sha256(b"official").hexdigest()}
            with self.assertRaisesRegex(ValueError, "missing or changed"):
                prepare.verify_templates(root, expected)
            (root / "web_dlink_release.zip").write_bytes(b"replacement")
            with self.assertRaisesRegex(ValueError, "missing or changed"):
                prepare.verify_templates(root, expected)

    def test_independently_pinned_cache_needs_no_mutable_checksum_download(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "web-templates").mkdir()
            lock = copy.deepcopy(prepare.LOCK)
            lock["godot"]["templates"]["files"] = {"web_dlink_release.zip": hashlib.sha256(b"official").hexdigest()}
            (root / "web-templates/web_dlink_release.zip").write_bytes(b"official")
            with patch.object(prepare, "LOCK", lock), patch.object(prepare, "download") as download:
                _, _, admission = prepare.prepare_templates(root)
            self.assertEqual(admission, "pinned-extracted-template-cache")
            download.assert_not_called()

    def test_archive_and_extracted_template_must_both_match(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            lock = copy.deepcopy(prepare.LOCK)
            lock["godot"]["templates"]["files"] = {"web_dlink_release.zip": hashlib.sha256(b"official").hexdigest()}
            archive_path = root / lock["godot"]["templates"]["filename"]
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr("templates/web_dlink_release.zip", b"replacement")
            lock["godot"]["templates"]["sha512"] = prepare.digest(archive_path, "sha512")
            with patch.object(prepare, "LOCK", lock):
                with self.assertRaisesRegex(ValueError, "differs inside official archive"):
                    prepare.prepare_templates(root)

    def test_good_archive_extracts_only_pinned_web_templates(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            lock = copy.deepcopy(prepare.LOCK)
            lock["godot"]["templates"]["files"] = {"web_dlink_release.zip": hashlib.sha256(b"official").hexdigest()}
            archive_path = root / lock["godot"]["templates"]["filename"]
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr("templates/web_dlink_release.zip", b"official")
                archive.writestr("templates/unrelated-platform.bin", b"not-needed")
            lock["godot"]["templates"]["sha512"] = prepare.digest(archive_path, "sha512")
            with patch.object(prepare, "LOCK", lock):
                directory, _, admission = prepare.prepare_templates(root)
            self.assertEqual(admission, "pinned-archive-and-extracted-templates")
            self.assertEqual([p.name for p in directory.iterdir()], ["web_dlink_release.zip"])
            self.assertFalse(archive_path.exists())


if __name__ == "__main__":
    unittest.main()
