"""Independent owner-command and immutable extraction boundaries.

These tests stop before the owned Windows process boundary. Real graphical and
shipped-command execution remains the separate extracted-delivery campaign.
"""
import io
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile

import owner_tools
import package as delivery


class OwnerDelivery(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="owner delivery with spaces ")
        self.addCleanup(temporary.cleanup); self.root = Path(temporary.name)
        self.package = self.root / "package with spaces"; self.package.mkdir()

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
