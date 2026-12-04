#!/usr/bin/env python3
"""Exercise portable packaging with bounded synthetic files and receipts."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import sys
import tarfile
import tempfile
import unittest
from unittest import mock
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import package_workbench_sessions as subject


def archive_of(files):
    output = io.BytesIO()
    with tarfile.open(fileobj=output, mode="w") as archive:
        for name, data in files.items():
            item = tarfile.TarInfo(name)
            item.size = len(data)
            archive.addfile(item, io.BytesIO(data))
    return output.getvalue()


class PackagingTests(unittest.TestCase):
    def test_launcher_uses_own_path_and_propagates_both_real_outcomes(self):
        text = subject.launcher_text({"source_commit": "a" * 40})
        self.assertIn('cd /d "%~dp0"', text)
        self.assertIn('set "WB_WORKBENCH_EVALUATOR=1"', text)
        self.assertIn('set "workbench_import_exit=%errorlevel%"', text)
        self.assertIn('exit /b %workbench_import_exit%', text)
        self.assertIn('set "workbench_exit=%errorlevel%"', text)
        self.assertTrue(text.endswith('exit /b %workbench_exit%\n'))
        self.assertIn('--path "%~dp0godot" %* -- --workbench', text)
        self.assertNotIn("--quit-after", text)

    def test_unqualified_campaign_cannot_create_an_evaluator(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "package"
            args = argparse.Namespace(qualification=Path(temporary), output=output)
            with mock.patch.object(subject, "source_identity", return_value={"source_commit": "a", "source_tree": "b"}), \
                    mock.patch.object(subject, "verify_campaign", side_effect=ValueError("incomplete")), \
                    self.assertRaisesRegex(ValueError, "incomplete"):
                subject.build(args)
            self.assertFalse(output.exists())

    def test_archived_source_is_verified_against_original_committed_bytes(self):
        original = b'extends SceneTree\n'
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            path = folder / "godot/test.gd"
            path.parent.mkdir()
            path.write_bytes(original)
            with mock.patch.object(subject, "committed_archive", return_value=archive_of({"godot/test.gd": original})):
                self.assertEqual(subject.archived_inventory(folder), {"godot/test.gd": hashlib.sha256(original).hexdigest()})
                path.write_bytes(b"changed\n")
                with self.assertRaisesRegex(ValueError, "Archived source differs"):
                    subject.archived_inventory(folder)

    def test_materialized_file_must_match_committed_pointer_and_size(self):
        data = b"MZordinary synthetic runtime fixture"
        expected = hashlib.sha256(data).hexdigest()
        pointer = f"version https://git-lfs.github.com/spec/v1\noid sha256:{expected}\nsize {len(data)}\n".encode()
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            path = folder / subject.windows.NATIVE
            path.parent.mkdir(parents=True)
            path.write_bytes(data)
            with mock.patch.object(subject, "committed_archive", return_value=archive_of({subject.windows.NATIVE: pointer})):
                self.assertEqual(subject.archived_inventory(folder)[subject.windows.NATIVE], expected)
                path.write_bytes(pointer)
                with self.assertRaisesRegex(ValueError, "Materialized"):
                    subject.archived_inventory(folder)

    def test_evidence_copy_preserves_logs_and_excludes_saved_profiles(self):
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            source, destination = folder / "source", folder / "copy"
            names = {"session-results.json": "{}", "identity.json": "{}", "preflight/import.log": "original import",
                     "repeat-001/test_case/exercise/test_case.log": "original output",
                     "repeat-001/test_case/exercise/phase-context.json": "{}",
                     "repeat-001/test_case/exercise/engine-lab.png": "original captured framebuffer",
                     "repeat-001/test_case/profile/private.json": "saved project",
                     "parent-budget/receipt.json": "original parent receipt",
                     "parent-budget/api-response.json": "original current-attempt API observation"}
            for name, value in names.items():
                path = source / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(value)
            campaign = {"preflight": {"log": "import.log"}, "results": [{"evidence_directory": "repeat-001/test_case/exercise",
                                                                        "process": {"log": "test_case.log"},
                                                                        "phase_context": {"file": "phase-context.json"},
                                                                        "screenshots": {"engine-lab.png": "verified before copy"}}]}
            campaign["parent_budget"] = {"identity": {"retained_files": {
                "receipt": {"file": "parent-budget/receipt.json"},
                "api_response": {"file": "parent-budget/api-response.json"}}}}
            subject.copy_evidence(source, destination, campaign)
            self.assertEqual((destination / "repeat-001/test_case/exercise/test_case.log").read_text(), "original output")
            self.assertFalse((destination / "repeat-001/test_case/profile").exists())
            self.assertEqual((destination / "repeat-001/test_case/exercise/engine-lab.png").read_text(), "original captured framebuffer")
            self.assertEqual((destination / "parent-budget/receipt.json").read_text(), "original parent receipt")
            self.assertEqual((destination / "parent-budget/api-response.json").read_text(), "original current-attempt API observation")
            self.assertEqual(len(subject.snapshot(destination)), 8)

    def test_original_archive_can_be_verified_and_extracted_to_spaced_path(self):
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            path = folder / "original.zip"
            manifest = json.dumps({"files_sha256": {"file.txt": hashlib.sha256(b"payload").hexdigest()}}).encode()
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr(subject.MANIFEST, manifest)
                archive.writestr("file.txt", b"payload")
            _, files, _ = subject.inspect_archive(path, subject.sha(path), hashlib.sha256(manifest).hexdigest())
            target = folder / "fresh evaluator path with spaces"
            subject.extract_original(path, target, files)
            self.assertEqual(subject.snapshot(target), files)
            with self.assertRaisesRegex(ValueError, "absent extraction"):
                subject.extract_original(path, target, files)


if __name__ == "__main__":
    unittest.main()
