#!/usr/bin/env python3
"""Ordinary launch receipts and process outcomes, without Windows emulation."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import verify_workbench_session_launcher as subject


class LauncherTests(unittest.TestCase):
    def ready(self):
        return {"source": "a" * 40, "workbench_installed": True, "world_generation": 2,
                "uploaded_revision": 3, "snapshot_serial": 4, "pending_hard_chunks": 0,
                "physics_required": False, "rapier_initialized": False}

    def text(self, receipt):
        return "SHARED_WORKBENCH_LAUNCH_READY\nWORKBENCH_LAUNCH_READY " + json.dumps(receipt) + "\n"

    def test_actual_native_readiness_is_required(self):
        receipt = self.ready()
        self.assertEqual(subject.readiness(self.text(receipt), receipt, "a" * 40), receipt)
        with self.assertRaisesRegex(ValueError, "readiness"):
            subject.readiness("Initialize godot-rust\n", receipt, "a" * 40)

    def test_wrong_source_or_incomplete_presentation_refused(self):
        for change in ({"source": "b" * 40}, {"uploaded_revision": -1}, {"workbench_installed": False},
                       {"pending_hard_chunks": 1}, {"physics_required": True, "rapier_initialized": False}):
            receipt = {**self.ready(), **change}
            with self.subTest(change=change), self.assertRaises(ValueError):
                subject.readiness(self.text(receipt), receipt, "a" * 40)

    def test_shipped_default_renderer_and_spaced_path_are_preserved(self):
        cold = subject.launcher_command(Path("cmd.exe"), Path("Fresh Evaluation Path"), navigation=False)
        navigation = subject.launcher_command(Path("cmd.exe"), Path("Fresh Evaluation Path"), navigation=True)
        self.assertIn('"Fresh Evaluation Path/Open Workbench.cmd"', cold)
        self.assertNotIn("--script", cold)
        self.assertNotIn("--headless", cold)
        self.assertNotIn("--rendering-driver", cold)
        self.assertIn("--script res://tests/test_workbench_session_navigation.gd", navigation)

    def test_execution_requires_real_windows(self):
        with mock.patch.object(subject.sys, "platform", "linux"), self.assertRaisesRegex(ValueError, "Actual Windows"):
            subject.run(argparse.Namespace())

    def test_successful_output_cannot_replace_actual_nonzero_status(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            process = mock.Mock(pid=42)
            process.wait.return_value = 7
            process.poll.return_value = 7
            def start(*arguments, **options):
                options["stdout"].write("WORKBENCH_SESSION_NAVIGATION: 31 checks, 0 failures\n")
                return process
            with mock.patch.object(subject.subprocess, "Popen", side_effect=start):
                result = subject.execute("synthetic command", root, {}, root / "case", 1200)
            self.assertEqual(result["status"], "failed")
            self.assertEqual(result["returncode"], 7)
            self.assertTrue(result["natural_completion"])

    def test_forced_timeout_is_never_natural_completion(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            process = mock.Mock(pid=42)
            process.wait.side_effect = subprocess.TimeoutExpired("synthetic command", 1200)
            process.poll.return_value = 143
            with mock.patch.object(subject.subprocess, "Popen", return_value=process), \
                    mock.patch.object(subject, "stop_process_tree") as stop:
                result = subject.execute("synthetic command", root, {}, root / "case", 1200)
            stop.assert_called_once_with(process)
            self.assertEqual(result["status"], "timeout")
            self.assertFalse(result["natural_completion"])


if __name__ == "__main__":
    unittest.main()
