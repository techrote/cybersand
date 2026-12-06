"""Actual small process controls; these are not Godot qualification evidence."""
from contextlib import redirect_stdout
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ci"))
import run_godot_regressions as runner


class ProcessObservation(unittest.TestCase):
    def execute(self, code, *, enabled=True, timeout=10):
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(io.StringIO()):
            command = [sys.executable, "-u", "-c", code]
            case = runner.Case("recovery_observer_control", (), timeout, 1.0)
            with mock.patch.object(runner, "case_command", return_value=command):
                record, failed = runner.run_case(sys.executable, case, Path(directory), "case",
                                               observe_process_tree=enabled)
            self.assertEqual(record["command"], command)
            self.assertEqual(record["timeout_seconds"], timeout)
            return record, failed

    def test_actual_child_is_separate_from_launcher_and_default_stays_off(self):
        child = "import time; data=bytearray(16*1024*1024); end=time.monotonic()+1.3\nwhile time.monotonic()<end: sum(data[::4096])"
        parent = "import subprocess,sys; subprocess.run([sys.executable,'-u','-c'," + repr(child) + "],check=True)"
        row, failed = self.execute(parent)
        self.assertFalse(failed)
        self.assertEqual(row["status"], "passed")
        observed = row["process_tree_resources"]
        self.assertTrue(observed["available"])
        self.assertEqual(observed["root_pid"], row["pid"])
        self.assertEqual(len(observed["process_identities"]), 2)
        self.assertGreater(observed["observed_cpu_seconds"], 0)
        self.assertGreater(observed["peak_observed_tree_rss_bytes"], 16 * 1024 * 1024)
        unobserved, failed = self.execute("print('original control')", enabled=False)
        self.assertFalse(failed)
        self.assertNotIn("process_tree_resources", unobserved)

    def test_engine_error_and_nonzero_exit_remain_original_failures(self):
        for code in ("print('SCRIPT ERROR: retained failure')", "raise SystemExit(7)"):
            row, failed = self.execute(code)
            self.assertTrue(failed)
            self.assertEqual(row["status"], "failed")

    def test_observer_unavailability_cannot_substitute_launcher_success(self):
        import strata_process_metrics
        with mock.patch.object(strata_process_metrics, "ProcessTree", side_effect=RuntimeError("unavailable control")):
            row, failed = self.execute("print('original control')")
        self.assertFalse(failed)
        self.assertFalse(row["process_tree_resources"]["available"])
        self.assertIn("unavailable control", row["process_tree_resources"]["observation_errors"][0])

    def test_original_timeout_retains_failure_and_observations(self):
        class NoCapture:
            error = None
            def __init__(self, *args): pass
            def poll(self, *args): pass
            def close(self, *args): pass
        with mock.patch.object(runner.process_monitor, "_Capture", NoCapture), \
                mock.patch.object(runner, "_capture_timeout_snapshot"):
            row, failed = self.execute("import time; time.sleep(20)", timeout=0.8)
        self.assertTrue(failed)
        self.assertEqual(row["status"], "timeout")
        self.assertEqual(row["timeout_kind"], "case_deadline")
        self.assertFalse(row["natural_completion"])
        self.assertTrue(row["process_tree_resources"]["available"])


if __name__ == "__main__":
    unittest.main()
