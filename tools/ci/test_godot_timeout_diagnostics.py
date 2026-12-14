"""Exercise failure evidence against live children, including a stuck process."""

from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from types import SimpleNamespace
from unittest import mock

import godot_timeout_diagnostics as diagnostics
import run_godot_regressions as runner
import godot_process_monitor as monitor


class LinuxRetirementWaitTests(unittest.TestCase):
    def test_running_descendant_must_be_observed_terminal_after_root_join(self):
        now = [0.0]
        clock = SimpleNamespace(monotonic=lambda: now[0], sleep=lambda seconds: now.__setitem__(0, now[0] + seconds))
        with mock.patch.object(diagnostics, "time", clock), mock.patch.object(diagnostics, "_linux_group_states",
                side_effect=[{123: "R"}, {123: "S"}, {123: "Z"}]) as snapshots:
            diagnostics._wait_linux_group_retired(100, 2.0)
        self.assertEqual(snapshots.call_count, 3)
        self.assertGreater(now[0], 0)
        self.assertLess(now[0], 2.0)

    def test_persistent_running_descendant_fails_inside_same_cleanup_allowance(self):
        now = [0.0]
        clock = SimpleNamespace(monotonic=lambda: now[0], sleep=lambda seconds: now.__setitem__(0, now[0] + seconds))
        with mock.patch.object(diagnostics, "time", clock), mock.patch.object(diagnostics, "_linux_group_states",
                return_value={123: "R"}), self.assertRaisesRegex(TimeoutError, "survived bounded cleanup"):
            diagnostics._wait_linux_group_retired(100, 0.02)
        self.assertEqual(now[0], 0.02)

    def test_group_inventory_keeps_real_states_and_excludes_other_sessions(self):
        import time
        with tempfile.TemporaryDirectory() as directory:
            proc = Path(directory)
            for pid, state, group, session in ((1, "R", 100, 100), (2, "Z", 100, 100),
                                                (3, "S", 200, 200), (4, "R", 100, 200)):
                entry = proc / str(pid); entry.mkdir()
                (entry / "stat").write_text(f"{pid} (fixture with (parentheses)) {state} 0 {group} {session} 0\n")
            self.assertEqual(diagnostics._linux_group_states(100, time.monotonic() + 2, proc), {1: "R", 2: "Z"})
            with self.assertRaises(TimeoutError):
                diagnostics._linux_group_states(100, time.monotonic() - 1, proc)

    def test_unreadable_inventory_is_not_accepted_as_retirement(self):
        with mock.patch.object(diagnostics, "_linux_group_states", side_effect=PermissionError("fixture denied")):
            with self.assertRaises(PermissionError):
                diagnostics._wait_linux_group_retired(100, 2.0)


class DiagnosticsTests(unittest.TestCase):
    def test_last_phase_ignores_unrelated_and_truncated_output(self):
        output = ('banner\nCYBERSAND_PROGRESS {"phase":"teardown","steps":240}\n'
                  'CYBERSAND_PROGRESS {"phase":\n')
        self.assertEqual(diagnostics.last_progress(output), {"phase": "teardown", "steps": 240})
        self.assertIsNone(diagnostics.last_progress("banner only"))

    def test_issue233_and_legacy_markers_preserve_the_last_actual_phase(self):
        output = ('CYBERSAND_PROGRESS {"phase":"step","steps":120}\n'
                  'REGRESSION_PROGRESS case=fixture phase=roster_step rig=ripper tick=300\n')
        self.assertEqual(diagnostics.last_progress(output), {
            "case": "fixture", "phase": "roster_step", "rig": "ripper", "tick": 300,
        })

    def test_timeout_capture_observes_live_child_and_preserves_failure(self):
        observed = []

        def capture(pid, path):
            # A process that has already been reaped cannot provide this result.
            observed.append(pid)
            path.mkdir()
            (path / "snapshot.json").write_text(json.dumps({"pid": pid}))

        class ImmediateCapture:
            error = None

            def __init__(self, pid, path, _context):
                diagnostics.snapshot(pid, path)

            def poll(self, _now):
                pass

            def close(self, _reason=None):
                pass

        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            output = Path(directory)
            command = [sys.executable, "-u", "-c",
                       'import time; print(\'CYBERSAND_PROGRESS {"phase":"step","steps":120}\'); time.sleep(10)']
            case = runner.Case("stuck", (), 0.2, 1)
            with (mock.patch.object(runner, "case_command", return_value=command),
                  mock.patch.object(diagnostics, "snapshot", side_effect=capture),
                  mock.patch.object(monitor, "_Capture", ImmediateCapture)):
                result, failed = runner.run_case("unused", case, output, "case")
            self.assertTrue((output / "stuck-diagnostics/snapshot.json").is_file())
        self.assertTrue(observed)
        self.assertTrue(failed)
        self.assertEqual(result["status"], "timeout")
        self.assertEqual(result["timeout_seconds"], 0.2)
        self.assertEqual(result["last_progress"]["phase"], "step")
        self.assertIsNone(result["returncode"])

    def test_native_command_timeout_is_bounded_despite_descendant_output_handles(self):
        import time
        command = [sys.executable, "-u", "-c", (
            "import subprocess,sys,time;"
            "subprocess.Popen([sys.executable,'-c','import time;time.sleep(30)']);"
            "print('before native timeout');time.sleep(30)"
        )]
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            began = time.perf_counter()
            with mock.patch.object(diagnostics, "COMMAND_SECONDS", 0.2):
                result = diagnostics._command("stuck", command, output)
            self.assertLess(time.perf_counter() - began, 8)
            self.assertIn("TimeoutExpired", result["error"])
            self.assertIn("before native timeout", (output / "stuck.txt").read_text())

    def test_native_command_output_is_bounded(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            result = diagnostics._command("large", [sys.executable, "-c", (
                "import sys;sys.stdout.write('o'*200000);sys.stderr.write('e'*200000)"
            )], output)
            text = (output / "large.txt").read_text()
        self.assertEqual(result["returncode"], 0)
        self.assertIn("output capped", text)
        self.assertLess(len(text), 81000)

    def test_linux_capture_retains_tree_wait_state_and_explicit_ptrace_refusal(self):
        commands = []
        def command(name, argv, output):
            commands.append((name, argv))
            (output / (name + ".txt")).write_text("ptrace: Operation not permitted")
            return {"name": name, "returncode": 1}

        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            with (mock.patch.object(diagnostics.sys, "platform", "linux"),
                  mock.patch.object(diagnostics.shutil, "which", side_effect=lambda name: "/usr/bin/" + name),
                  mock.patch.object(diagnostics, "_command", side_effect=command)):
                diagnostics.snapshot(123, output)
            result = json.loads((output / "snapshot.json").read_text())
            self.assertIn("Operation not permitted", (output / "stacks.txt").read_text())
        self.assertEqual(commands[0][1][:4], ["ps", "--forest", "-s", "123"])
        self.assertIn("wchan:32", commands[0][1][-1])
        self.assertEqual(commands[1][1][:4], ["ps", "-T", "-p", "123"])
        self.assertEqual(commands[2][1][:3], ["sudo", "-n", "gdb"])
        self.assertIn("ptrace refusal", result["stack_capture"])

    def test_platform_snapshot_is_bounded_and_records_capture_outcome(self):
        child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
        try:
            with tempfile.TemporaryDirectory() as directory:
                output = Path(directory)
                diagnostics.snapshot(child.pid, output)
                result = json.loads((output / "snapshot.json").read_text())
                self.assertEqual(result["pid"], child.pid)
                self.assertTrue(result["commands"])
                self.assertIsNone(child.poll())
                if sys.platform == "win32":
                    self.assertTrue(list(output.glob("*.dmp")), (output / "minidump.txt").read_text())
        finally:
            child.kill()
            child.wait(timeout=5)


if __name__ == "__main__":
    unittest.main()
