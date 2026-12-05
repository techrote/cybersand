"""Real bounded process and identity refusal controls; no engine/GPU claim."""
from contextlib import redirect_stdout
import copy
import hashlib
import io
import json
from pathlib import Path
import sys
import tempfile
import time
import unittest

import diagnose_first_archive as diagnostic
import startup_process_observer as observer


class StartupObservationTests(unittest.TestCase):
    def test_real_process_cpu_samples_keep_command_log_status_and_timeout(self):
        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            out = Path(temp)
            command = [sys.executable, "-c", "import time; end=time.monotonic()+0.9\nwhile time.monotonic()<end: pass\ntime.sleep(0.3); print('DONE')"]
            row = diagnostic.run_process("cpu", command, out, 5, "DONE")
            data = json.loads((out / "cpu.resources.json").read_text(encoding="utf-8"))
            self.assertEqual(row["command"], command)
            self.assertEqual(row["timeout_seconds"], 5)
            self.assertEqual(row["returncode"], 0)
            self.assertEqual(row["status"], "pass")
            self.assertTrue(row["joined"])
            self.assertEqual(row["log_sha256"], hashlib.sha256((out / "cpu.log").read_bytes()).hexdigest())
            self.assertTrue(data["sampler_joined"])
            self.assertTrue(data["compiler_observer_joined"])
            self.assertFalse(data["engine_process_contract_changed"])
            self.assertTrue(data["resources"]["available"], data)
            self.assertEqual(data["resources"]["root_pid"], row["pid"])
            self.assertGreater(data["resources"]["observed_cpu_seconds"], 0)
            self.assertEqual(data["compiler"]["status"], "unavailable")

    def test_failed_exit_and_original_timeout_are_not_cleared_by_observer(self):
        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            out = Path(temp)
            for label, script, timeout, expected in [
                ("failure", "print('DONE'); raise SystemExit(23)", 5, 23),
                ("timeout", "import time; time.sleep(10)", 0.1, None),
            ]:
                row = diagnostic.run_process(label, [sys.executable, "-c", script], out, timeout, "DONE")
                self.assertEqual(row["status"], "fail")
                self.assertTrue(row["joined"])
                if expected is not None:
                    self.assertEqual(row["returncode"], expected)
                else:
                    self.assertTrue(row["timed_out"])
                data = json.loads((out / (label + ".resources.json")).read_text(encoding="utf-8"))
                self.assertTrue(data["sampler_joined"])

    def test_compiler_identity_rejects_reused_pid_wrong_process_and_executable(self):
        row = {"pid": 123, "start_id": 456}
        expected = {"path": str(Path("sealed") / "Godot.exe")}
        good = {"status": "observed", "requested_pid": 123,
                "process": {"created_100ns": 456, "image_path": expected["path"]}}
        self.assertTrue(observer.compiler_identity_matches(good, row, expected))
        for key, value in [("pid", 124), ("start_id", 457)]:
            self.assertFalse(observer.compiler_identity_matches(good, dict(row, **{key: value}), expected))
        for path in ["unrelated/Godot.exe", "sealed/other.exe", ""]:
            bad = copy.deepcopy(good); bad["process"]["image_path"] = path
            self.assertFalse(observer.compiler_identity_matches(bad, row, expected))
        self.assertFalse(observer.compiler_identity_matches({"status": "unavailable"}, row, expected))

    def test_engine_metadata_requires_exact_sealed_identity_without_reading_exe(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); name = "Godot_v4.7-stable_win64.exe"
            manifest = {"engine": {"runtime_sha256": "a" * 64}, "files_sha256": {name: "a" * 64}, "source_commit": "b" * 40}
            (root / "physics-package.json").write_text(json.dumps(manifest), encoding="utf-8")
            expected = observer.expected_engine(["cmd.exe", "/c", str(root / "Open.cmd")])
            self.assertEqual(expected["sha256"], "a" * 64)
            self.assertFalse((root / name).exists())  # No measured-cache warming; caller owns payload validation.
            manifest["files_sha256"][name] = "c" * 64
            (root / "physics-package.json").write_text(json.dumps(manifest), encoding="utf-8")
            with self.assertRaises(ValueError):
                observer.expected_engine([str(root / "Open.cmd")])

    def test_phase_readback_is_bounded_without_duplicate_or_partial_records(self):
        with tempfile.TemporaryDirectory() as temp:
            log = Path(temp) / "phase.log"
            log.write_bytes(b'WORKBENCH_LAUNCH_PROGRESS []\nWORKBENCH_LAUNCH_PROGRESS {"phase":"first_render_submission","elapsed_msec":10}\nWORKBENCH_LAUNCH_PROGRESS {')
            sample = observer.StartupObserver([], log);sample.started = time.monotonic();sample._phases();sample._phases()
            self.assertEqual(len(sample.phases), 1)
            self.assertEqual(sample.phases[0]["engine_elapsed_msec"], 10)

    def test_unavailable_metrics_are_explicit_and_observer_retires(self):
        def unavailable(*args):
            raise RuntimeError("synthetic unavailable process API")
        with tempfile.TemporaryDirectory() as temp:
            sample = observer.StartupObserver([], Path(temp) / "absent.log", tree_factory=unavailable)
            sample.begin(123, time.monotonic());data = sample.finish()
            self.assertEqual(data["status"], "unavailable")
            self.assertTrue(data["sampler_joined"])
            self.assertFalse(data["resources"]["available"])
            self.assertTrue(any("synthetic unavailable" in x for x in data["errors"]))


if __name__ == "__main__":
    unittest.main()
