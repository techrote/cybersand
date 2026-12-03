#!/usr/bin/env python3
"""Ordinary launch receipts and process outcomes, without Windows emulation."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import verify_workbench_session_launcher as subject
from bounded_campaign_process import CampaignRetirementError


class LauncherTests(unittest.TestCase):
    def owned_runner(self, returncode=0, *, timeout=False, descendants=False):
        def run(command, **options):
            owner = {"pid": 42, "returncode": returncode, "process_created": True,
                     "parent_left_descendants": descendants, "retirement_error": "", "timed_out": timeout,
                     "retirement_proof": {"complete": False, "scope": "synthetic historical handle limitation"}}
            options["record_path"].write_text(json.dumps(owner))
            options["stdout"].write("WORKBENCH_SESSION_NAVIGATION: 31 checks, 0 failures\n")
            if timeout:
                raise subprocess.TimeoutExpired(command, options["timeout"])
            if descendants:
                raise CampaignRetirementError("Campaign parent exited successfully with live descendants")
            return subprocess.CompletedProcess(command, returncode)
        return run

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
        self.assertIn('"' + str(Path("Fresh Evaluation Path") / "Open Workbench.cmd") + '"', cold)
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
            with mock.patch.object(subject, "run_campaign", side_effect=self.owned_runner(7)):
                result = subject.execute("synthetic command", root, {}, root / "case", 1200)
            self.assertEqual(result["status"], "failed")
            self.assertEqual(result["returncode"], 7)
            self.assertTrue(result["natural_completion"])

    def test_forced_timeout_is_never_natural_completion(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            with mock.patch.object(subject, "run_campaign", side_effect=self.owned_runner(143, timeout=True)):
                result = subject.execute("synthetic command", root, {}, root / "case", 1200)
            self.assertEqual(result["status"], "timeout")
            self.assertFalse(result["natural_completion"])

    def test_retained_descendant_refuses_successful_root(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            with mock.patch.object(subject, "run_campaign", side_effect=self.owned_runner(descendants=True)):
                result = subject.execute("synthetic command", root, {}, root / "case", 1200)
            self.assertEqual(result["status"], "failed")
            self.assertTrue(result["process_owner"]["parent_left_descendants"])

    def test_historical_handle_proof_is_preserved_as_unproven(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            with mock.patch.object(subject, "run_campaign", side_effect=self.owned_runner()):
                result = subject.execute("synthetic command", root, {}, root / "case", 1200)
            self.assertEqual(result["status"], "passed")
            self.assertFalse(result["process_owner"]["retirement_proof"]["complete"])
            self.assertIn("unproven", result["ownership_scope"])

    def test_environment_and_output_apply_only_to_owned_child(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            before = os.environ.get("WB_SESSION_OWNER_OPTION_TEST")
            environment = {**os.environ, "WB_SESSION_OWNER_OPTION_TEST": "isolated-value"}
            command = [sys.executable, "-c", "import os,sys; print(os.environ['WB_SESSION_OWNER_OPTION_TEST']); print('stderr',file=sys.stderr)"]
            with (root / "output.log").open("w") as stream:
                result = subject.run_campaign(command, cwd=root, timeout=20, record_path=root / "owner.json",
                                              env=environment, stdout=stream, stderr=subprocess.STDOUT)
            self.assertEqual(result.returncode, 0)
            self.assertCountEqual((root / "output.log").read_text().splitlines(), ["stderr", "isolated-value"])
            self.assertEqual(os.environ.get("WB_SESSION_OWNER_OPTION_TEST"), before)


if __name__ == "__main__":
    unittest.main()
