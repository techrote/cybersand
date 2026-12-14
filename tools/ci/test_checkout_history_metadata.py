"""Orchestration controls only; no synthetic run claims Godot/Windows qualification."""
from contextlib import ExitStack, redirect_stdout
import io
import json
import os
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock

import run_godot_regressions as linux
import run_windows_godot_regressions as windows
import verify_checkout_history as history


class CheckoutMetadataTests(unittest.TestCase):
    def gate(self, platform, *, enabled=True, elapsed=0, guard_error=None, consume=0,
             expected_source="a" * 40):
        """Stop after metadata. All engine/runtime execution is deliberately refused."""
        with tempfile.TemporaryDirectory() as directory, ExitStack() as stack:
            root = Path(directory)
            output = root / "results"
            native, backend = root / "native.bin", root / "backend.bin"
            native.write_bytes(b"fixture native")
            backend.write_bytes(b"fixture backend")
            now = [100.0]
            child_commands = []

            def git_output(command, **kwargs):
                child_commands.append(command)
                self.assertEqual(command[0], "git", "No engine may launch in a metadata control")
                if command[-1] == "HEAD":
                    now[0] += elapsed
                    value = "a" * 40
                elif command[-1] == "HEAD^{tree}":
                    value = "b" * 40
                else:
                    self.fail("Unexpected metadata command: " + repr(command))
                return value if kwargs.get("text") else value.encode()

            def verify(_root, source, *, allowance_seconds):
                self.assertEqual(_root, root)
                self.assertEqual(source, expected_source)
                now[0] += consume
                if guard_error:
                    raise ValueError(guard_error)
                return {"schema": history.SCHEMA, "status": "passed", "source_sha": source,
                        "allowance_seconds": allowance_seconds}

            target = linux if platform == "linux" else windows
            case = linux.Case("metadata_control", ("--script", "fixture.gd"), 1200, 1)
            stack.enter_context(redirect_stdout(io.StringIO()))
            stack.enter_context(mock.patch.object(linux, "ROOT", root))
            stack.enter_context(mock.patch.object(windows, "ROOT", root))
            stack.enter_context(mock.patch.object(target, "time", SimpleNamespace(monotonic=lambda: now[0])))
            stack.enter_context(mock.patch.object(linux, "discover_cases", return_value=[case]))
            stack.enter_context(mock.patch.object(linux, "runtime_paths", return_value=(native, backend)))
            stack.enter_context(mock.patch.object(linux.subprocess, "check_output", side_effect=git_output))
            guard = stack.enter_context(mock.patch.object(history, "verify", side_effect=verify))
            execute = stack.enter_context(mock.patch.object(linux, "run_case"))
            if consume:
                runtime = stack.enter_context(mock.patch.object(linux, "verify_source_built_runtime",
                    return_value={"native_sha256": "c" * 64}))
            elif platform == "linux":
                runtime = stack.enter_context(mock.patch.object(linux, "verify_source_built_runtime",
                    side_effect=RuntimeError("control stopped after source verification")))
            else:
                runtime = stack.enter_context(mock.patch.object(windows, "verify_retained_runtime",
                    side_effect=RuntimeError("control stopped after source verification")))
            if platform == "linux":
                argv = ["linux-control", "--godot", "must-not-launch", "--output", str(output),
                        "--runtime-artifact", str(root / "candidate")]
                stack.enter_context(mock.patch.dict(os.environ, {"GITHUB_SHA": expected_source}))
            else:
                argv = ["windows-control", "--godot-archive", str(root / "must-not-open.zip"),
                        "--expected-source-sha", expected_source, "--output", str(output)]
                stack.enter_context(mock.patch.object(windows.sys, "platform", "win32"))
                stack.enter_context(mock.patch.object(windows.platform, "platform", return_value="Windows orchestration control"))
            if enabled:
                argv.append("--verify-checkout-history")
            stack.enter_context(mock.patch.object(sys, "argv", argv))
            status = target.main()
            report_path = output / ("timings.json" if platform == "linux" else "windows-execution.json")
            report = json.loads(report_path.read_text())
            receipt_path = output / "acquisition/source-history.json"
            receipt = json.loads(receipt_path.read_text()) if receipt_path.exists() else None
            self.assertEqual(status, 1, "Every orchestration control deliberately stops before cases")
            self.assertEqual(report["status"], "failed")
            self.assertFalse(report["completed"])
            self.assertEqual(report["incomplete_cases"], [case.name])
            execute.assert_not_called()
            return report, receipt, guard, runtime, child_commands

    def test_optional_flag_preserves_existing_local_route(self):
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                report, receipt, guard, runtime, _ = self.gate(platform, enabled=False)
                guard.assert_not_called()
                runtime.assert_called_once()
                self.assertIsNone(receipt)
                self.assertIn("stopped after source", str(report))

    def test_enabled_guard_has_at_most_thirty_seconds_inside_original_metadata_budget(self):
        for platform in ("linux", "windows"):
            for elapsed, allowance in ((0, 30), (293, 7)):
                with self.subTest(platform=platform, elapsed=elapsed):
                    _, receipt, guard, runtime, _ = self.gate(platform, elapsed=elapsed)
                    guard.assert_called_once()
                    self.assertEqual(guard.call_args.kwargs["allowance_seconds"], allowance)
                    self.assertEqual(receipt["allowance_seconds"], allowance)
                    runtime.assert_called_once()

    def test_exhausted_shared_metadata_budget_cannot_start_a_fresh_guard(self):
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                report, receipt, guard, runtime, _ = self.gate(platform, elapsed=301)
                guard.assert_not_called()
                runtime.assert_not_called()
                self.assertIsNone(receipt)
                self.assertIn("shared operation allowance", str(report))

    def test_guard_time_is_charged_to_the_existing_metadata_deadline(self):
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                report, receipt, guard, _, commands = self.gate(platform, elapsed=293, consume=7)
                guard.assert_called_once()
                self.assertEqual(receipt["allowance_seconds"], 7)
                self.assertIn("shared operation allowance", str(report))
                self.assertEqual(len(commands), 1, "No subsequent metadata child receives a refreshed budget")

    def test_failed_guard_keeps_receipt_and_prevents_runtime_or_case_execution(self):
        for platform in ("linux", "windows"):
            with self.subTest(platform=platform):
                report, receipt, guard, runtime, _ = self.gate(platform, guard_error="fixture missing parent")
                guard.assert_called_once()
                runtime.assert_not_called()
                self.assertEqual(receipt["status"], "failed")
                self.assertEqual(receipt["error"], "fixture missing parent")
                self.assertIn("fixture missing parent", str(report))

    def test_hosted_linux_guard_uses_tested_merge_sha_instead_of_observed_head(self):
        _, receipt, guard, _, _ = self.gate("linux", expected_source="d" * 40,
                                           guard_error="fixture exact source mismatch")
        self.assertEqual(guard.call_args.args[1], "d" * 40)
        self.assertEqual(receipt["source_sha"], "d" * 40)


if __name__ == "__main__":
    unittest.main()
