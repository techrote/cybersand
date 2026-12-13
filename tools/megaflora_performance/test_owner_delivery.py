"""Independent owner-command and immutable extraction boundaries.

These tests stop before the owned Windows process boundary. Real graphical and
shipped-command execution remains the separate extracted-delivery campaign.
"""
import io
import hashlib
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile
import warnings

import owner_tools
import package as delivery


class OwnerDelivery(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="owner delivery with spaces ")
        self.addCleanup(temporary.cleanup); self.root = Path(temporary.name)
        self.package = self.root / "package with spaces"; self.package.mkdir()

    def archive_fixture(self, files=None, inventory=None, duplicates=()):
        files = files or {"source/owner-guide.md": b"preserved guide", "native-comparison/control.exe": b"inert fixture"}
        declared = inventory if inventory is not None else {
            name: hashlib.sha256(value).hexdigest() for name, value in files.items()}
        manifest = json.dumps({"source_commit": "a" * 40, "files_sha256": declared}).encode()
        archive = self.root / "retained download.zip"
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as zipped:
                zipped.writestr(delivery.MANIFEST, manifest)
                for name, value in files.items():
                    zipped.writestr(name, value)
                for name in duplicates:
                    zipped.writestr(name, files[name])
        return archive, delivery.custody.sha(archive), hashlib.sha256(manifest).hexdigest()

    def test_archive_revalidation_streams_every_declared_member(self):
        archive, digest, manifest = self.archive_fixture()
        result = delivery.verify_archive_payload(archive, digest, "a" * 40, manifest)
        self.assertEqual(result["status"], "passed")
        self.assertEqual(result["payload_files"], 2)
        self.assertEqual(result["payload_bytes"], len(b"preserved guideinert fixture"))
        self.assertTrue(result["all_original_members_rehashed"])

    def test_archive_changed_after_execution_is_refused(self):
        archive, digest, manifest = self.archive_fixture()
        with archive.open("ab") as stream:
            stream.write(b"post-execution alteration")
        with self.assertRaisesRegex(ValueError, "changed during extracted execution"):
            delivery.verify_archive_payload(archive, digest, "a" * 40, manifest)

    def test_archive_revalidation_rejects_missing_extra_duplicate_and_changed_members(self):
        intact = {"source/owner-guide.md": b"preserved guide", "native-comparison/control.exe": b"inert fixture"}
        declared = {name: hashlib.sha256(value).hexdigest() for name, value in intact.items()}
        variations = (
            ({"source/owner-guide.md": intact["source/owner-guide.md"]}, (), "inventory"),
            ({**intact, "unlisted.txt": b"unlisted"}, (), "inventory"),
            (intact, ("source/owner-guide.md",), "duplicate ZIP"),
            ({**intact, "source/owner-guide.md": b"changed"}, (), "payload changed"),
        )
        for files, duplicates, reason in variations:
            with self.subTest(reason=reason):
                archive, digest, manifest = self.archive_fixture(files, declared, duplicates)
                with self.assertRaisesRegex(ValueError, reason):
                    delivery.verify_archive_payload(archive, digest, "a" * 40, manifest)

    def test_archive_revalidation_binds_extracted_manifest_and_source(self):
        archive, digest, manifest = self.archive_fixture()
        for source, expected_manifest, reason in (("b" * 40, manifest, "another source"),
                                                  ("a" * 40, "f" * 64, "manifest differs")):
            with self.subTest(reason=reason), self.assertRaisesRegex(ValueError, reason):
                delivery.verify_archive_payload(archive, digest, source, expected_manifest)

    def test_seal_produces_one_pending_draft_archive_and_refuses_replacement(self):
        archive, _, _ = self.archive_fixture()
        with zipfile.ZipFile(archive) as zipped:
            zipped.extractall(self.package)
        identity = json.loads((self.package / delivery.MANIFEST).read_text())
        sealed = self.root / "sealed delivery.zip"
        with patch.object(delivery, "verify", return_value=identity):
            self.assertEqual(delivery.seal(self.package, sealed), identity)
            with self.assertRaisesRegex(ValueError, "new sealed ZIP"):
                delivery.seal(self.package, sealed)
        receipt = json.loads(sealed.with_suffix(".identity.json").read_text())
        self.assertEqual(receipt["archive_sha256"], delivery.custody.sha(sealed))
        self.assertEqual(receipt["execution_status"], "RELOCATED_AND_INDEPENDENT_EXECUTION_PENDING")
        self.assertFalse(receipt["runtime_publication_eligible"])
        self.assertFalse(receipt["physical_owner_acceptance"])

    def test_relocated_consumer_uses_exact_original_archive_without_repacking(self):
        archive, digest, manifest = self.archive_fixture()
        identity = dict(source_commit="a" * 40)
        evidence = self.root / "relocated evidence"
        def inherited(arguments):
            self.assertEqual(arguments[-2:], ["--sealed-archive-sha256", digest])
            self.assertEqual(arguments[arguments.index("--archive") + 1], archive)
            self.assertIn(" ", str(arguments[arguments.index("--output") + 1]))
            evidence.mkdir()
            delivery.custody.write(evidence / "package-execution.json", {
                "status": "passed", "source_commit": identity["source_commit"],
                "archive_sha256": digest, "package_manifest_sha256": manifest})
        with patch.object(delivery, "os", SimpleNamespace(name="nt")), \
                patch.object(delivery, "verify", return_value=identity), \
                patch.object(delivery, "predecessor", side_effect=inherited), \
                patch.object(delivery.shutil, "make_archive", side_effect=AssertionError("Must not repack")):
            result = delivery.relocated(archive, evidence, digest, identity["source_commit"])
        self.assertEqual(delivery.custody.sha(archive), digest)
        self.assertTrue(result["sealed_archive_consumed"])
        self.assertTrue(result["archive_revalidation"]["all_original_members_rehashed"])

    def test_relocated_consumer_refuses_post_execution_archive_changes(self):
        archive, digest, manifest = self.archive_fixture()
        identity = dict(source_commit="a" * 40)
        evidence = self.root / "relocated evidence"
        def inherited(arguments):
            evidence.mkdir()
            delivery.custody.write(evidence / "package-execution.json", {
                "status": "passed", "source_commit": identity["source_commit"],
                "archive_sha256": digest, "package_manifest_sha256": manifest})
            with archive.open("ab") as stream:
                stream.write(b"post-execution alteration")
        with patch.object(delivery, "os", SimpleNamespace(name="nt")), \
                patch.object(delivery, "verify", return_value=identity), \
                patch.object(delivery, "predecessor", side_effect=inherited):
            with self.assertRaisesRegex(ValueError, "changed during extracted execution"):
                delivery.relocated(archive, evidence, digest, identity["source_commit"])

    def test_post_execution_archive_corruption_prevents_independent_pass(self):
        archive, digest, _ = self.archive_fixture({"Godot_v4.7-stable_win64_console.exe": b"inert engine"})
        identity = dict(source_commit="a" * 40, native_sha256="b" * 64)
        evidence = self.root / "independent results"
        calls = []
        def owned_boundary(command, log, environment, timeout, **kwargs):
            calls.append(log.name)
            log.parent.mkdir(parents=True, exist_ok=True)
            log.write_text("Synthetic process boundary; no Windows execution.\n")
            if log.name == "native-comparison.log":
                target = evidence / "native-comparison/report.json"
                target.parent.mkdir()
                target.write_text('{"status":"passed"}')
            if log.name == "mature-application.log":
                with archive.open("ab") as stream:
                    stream.write(b"changed after all shipped commands")
            return {"status": "passed", "exit_code": 0}
        with patch.object(delivery, "os", SimpleNamespace(name="nt", environ={"SystemRoot": r"C:\Windows"}, pathsep=";")), \
                patch.object(delivery, "verify", return_value=identity), \
                patch.object(delivery.lab, "dependency_environment", return_value={}), \
                patch.object(delivery.custody, "run_process", side_effect=owned_boundary), \
                patch.object(delivery.custody, "verify", return_value=identity), \
                patch.object(delivery.audition, "verified_launcher"), \
                patch.object(delivery.legacy_app, "verify_execution"), \
                patch.object(delivery.performance_app, "verify_execution"):
            with self.assertRaisesRegex(ValueError, "changed during extracted execution"):
                delivery.independent(archive, evidence, digest, identity["source_commit"])
        self.assertEqual(calls[-1], "mature-application.log")
        self.assertIn("legacy-botanical.log", calls)
        result = json.loads((evidence / "independent-execution.json").read_text())
        self.assertEqual(result["status"], "failed")
        self.assertFalse(result["physical_owner_acceptance"])

    def test_shipped_commands_establish_bundled_dependency_search(self):
        for action in delivery.COMMANDS.values():
            command = delivery.command(action).decode()
            for setting in ('set "PYTHONHOME="', 'set "PYTHONPATH="', 'set "GIT_DIR="',
                            'set "GIT_WORK_TREE="', 'set "GIT_CONFIG_NOSYSTEM=1"',
                            'set "GIT_CONFIG_GLOBAL=NUL"', 'set "PYTHONDONTWRITEBYTECODE=1"'):
                self.assertIn(setting, command)
            self.assertIn("dependencies\\git\\cmd", command)
            self.assertIn('python.exe" -B ', command)
            self.assertIn(' --package "%~dp0."', command)
            self.assertIn("exit /b %CYBERSAND_RESULT%", command)

    def test_verifier_failure_propagates_and_child_disables_bytecode(self):
        argv = ["owner_tools.py", "verify", "--package", str(self.package), "--noninteractive"]
        with patch.object(owner_tools.sys, "argv", argv), patch.object(owner_tools.subprocess, "call", return_value=7) as run:
            with self.assertRaises(SystemExit) as stopped:
                owner_tools.main()
        self.assertEqual(stopped.exception.code, 7)
        self.assertEqual(run.call_args.args[0][1], "-B")

    def test_results_cannot_be_written_inside_sealed_package(self):
        target = self.package / "new results"
        argv = ["owner_tools.py", "diagnostics", "--package", str(self.package), "--output", str(target)]
        with patch.object(owner_tools.sys, "argv", argv), patch.object(owner_tools.sys, "stderr", io.StringIO()):
            with self.assertRaises(SystemExit) as stopped:
                owner_tools.main()
        self.assertEqual(stopped.exception.code, 2)
        self.assertFalse(target.exists())

    def test_existing_results_cannot_be_overwritten(self):
        target = self.root / "existing receipt"; target.mkdir()
        sentinel = target / "receipt.txt"; sentinel.write_text("retained original")
        argv = ["owner_tools.py", "compare", "--package", str(self.package), "--output", str(target)]
        with patch.object(owner_tools.sys, "argv", argv), patch.object(owner_tools.sys, "stderr", io.StringIO()):
            with self.assertRaises(SystemExit):
                owner_tools.main()
        self.assertEqual(sentinel.read_text(), "retained original")

    def test_downloaded_archive_hash_is_checked_before_extraction(self):
        archive = self.root / "archive.zip"; archive.write_bytes(b"inert archive identity fixture")
        evidence = self.root / "evidence"
        with patch.object(delivery, "os", SimpleNamespace(name="nt")):
            with self.assertRaisesRegex(ValueError, "Downloaded archive differs"):
                delivery.independent(archive, evidence, "f" * 64, "a" * 40)
        self.assertFalse(evidence.exists())

    def test_independent_extraction_invokes_shipped_command_in_isolated_environment(self):
        archive = self.root / "fixture.zip"
        with zipfile.ZipFile(archive, "w") as zipped:
            zipped.writestr(delivery.MANIFEST, "{}")
        identity = dict(source_commit="a" * 40, native_sha256="b" * 64)
        calls = []
        def owned_boundary(command, log, environment, timeout, **kwargs):
            calls.append((command, log, environment, timeout))
            raise RuntimeError("synthetic process boundary; no Windows execution")
        with patch.object(delivery, "os", SimpleNamespace(name="nt", environ={"SystemRoot": r"C:\Windows"}, pathsep=";")), \
                patch.object(delivery, "verify", return_value=identity), \
                patch.object(delivery.lab, "dependency_environment", return_value={}), \
                patch.object(delivery.custody, "run_process", side_effect=owned_boundary):
            with self.assertRaisesRegex(RuntimeError, "synthetic process boundary"):
                delivery.independent(archive, self.root / "evidence", delivery.custody.sha(archive), identity["source_commit"])
        command, log, environment, timeout = calls[0]
        self.assertEqual(Path(command[0]).name, "Verify performance package.cmd")
        self.assertIn("--noninteractive", command)
        self.assertNotIn("dependencies", environment["PATH"])
        self.assertIn("not-a-python-install", environment["PYTHONHOME"])
        self.assertIn("not-a-git-repository", environment["GIT_DIR"])
        self.assertIn(" ", str(Path(command[0]).parent))
        self.assertFalse(log.parent.is_relative_to(Path(command[0]).parent))
        result = json.loads((self.root / "evidence/independent-execution.json").read_text())
        self.assertEqual(result["status"], "failed")
        self.assertFalse(result["physical_owner_acceptance"])


if __name__ == "__main__":
    unittest.main()
