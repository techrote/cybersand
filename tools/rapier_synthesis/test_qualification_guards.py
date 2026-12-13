"""Artificial trace controls and real bounded child processes; no physics claim."""
import copy
from contextlib import redirect_stderr, redirect_stdout
import io
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import package_windows
import qualify
import run_workloads


class QualificationGuards(unittest.TestCase):
    def test_actual_children_receive_separate_profiles_without_inherited_owner_paths(self):
        names = ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA")
        child = "import json,os,pathlib; names=" + repr(names) + "; print(json.dumps({k:os.environ[k] for k in names})); [pathlib.Path(os.environ[k], 'child-owned').write_text('ok') for k in names]"
        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            out = Path(temp)
            inherited = {key: str(out / ("owner-" + key)) for key in names}
            with patch.dict(os.environ, inherited):
                rows = [qualify.execute(label, [sys.executable,"-c",child], out, 5)
                        for label in ("first-profile", "second-profile")]
            observations = [json.loads((out / (label + ".log")).read_text())
                            for label in ("first-profile", "second-profile")]
            for row, observed in zip(rows, observations):
                self.assertEqual(row["status"], "pass")
                self.assertEqual(observed, row["isolated_profile"])
                self.assertTrue(all(observed[key] != inherited[key] for key in names))
            self.assertTrue(all(observations[0][key] != observations[1][key] for key in names))
            self.assertFalse(any(Path(value).exists() for value in inherited.values()))

    def campaign(self, divergent):
        with tempfile.TemporaryDirectory() as temp:
            output = Path(temp) / "campaign"
            def artificial(root, engine, directory, case, attempt, timeout):
                return {"config": case, "attempt": attempt, "status": "pass",
                        "trace_sha256": str(attempt) if divergent else "same-artificial-trace"}
            argv = ["run_workloads.py", "--godot", "unused-test-engine", "--output", str(output),
                    "--cases", "one_body", "--repetitions", "2"]
            with patch.object(sys, "argv", argv), patch.object(run_workloads, "run", side_effect=artificial), \
                    patch.object(run_workloads, "identities", return_value={"scope": "artificial guard control"}), \
                    redirect_stdout(io.StringIO()):
                code = run_workloads.main()
            return code, json.loads((output / "summary.json").read_text())

    def test_repeated_trace_agreement_passes(self):
        code, report = self.campaign(False)
        self.assertEqual(code, 0)
        self.assertTrue(report["ok"])

    def test_divergent_successful_processes_fail_and_keep_both_traces(self):
        code, report = self.campaign(True)
        self.assertEqual(code, 1)
        self.assertFalse(report["ok"])
        self.assertEqual([row["trace_sha256"] for row in report["runs"]], ["0", "1"])

    def test_one_attempt_cannot_claim_repeat_qualification(self):
        with patch.object(sys, "argv", ["run_workloads.py", "--output", "unused", "--repetitions", "1"]), redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit) as error: run_workloads.main()
        self.assertEqual(error.exception.code, 2)

    def summaries(self):
        def summary(names):
            return {"runs": [{"config": {"id": name}, "attempt": attempt, "trace_sha256": name}
                             for name in names for attempt in range(2)],
                    "repeats": {name: {"attempts": 2, "exact_sample_repeat": True} for name in names}}
        owned = summary(["one_body", "bodies_32", "bodies_256"])
        return {"owned-w1": owned, "owned-w4": copy.deepcopy(owned),
                "legacy-w1": summary(["bodies_32", "bodies_256"])}

    def test_worker_and_legacy_comparisons_pass(self):
        self.assertTrue(qualify.compare_traces(self.summaries())["ok"])

    def test_worker_divergence_fails(self):
        reports = self.summaries()
        reports["owned-w4"]["runs"][0]["trace_sha256"] = "changed"
        self.assertFalse(qualify.compare_traces(reports)["ok"])

    def test_legacy_divergence_fails(self):
        reports = self.summaries()
        reports["legacy-w1"]["runs"][0]["trace_sha256"] = "changed"
        self.assertFalse(qualify.compare_traces(reports)["ok"])

    def test_terminal_json_requires_one_positive_boolean_record(self):
        marker = "RAPIER_SYNTHESIS_WORKSHOP_SMOKE"
        self.assertTrue(qualify.terminal_report(marker + ' {"ok":true}', marker)["ok"])
        for value in ["", marker + ' {"ok":false}', marker + ' {"ok":1}', marker + ' bad-json',
                      marker + ' {"ok":true}\n' + marker + ' {"ok":true}']:
            with self.subTest(value=value), self.assertRaises(ValueError): qualify.terminal_report(value, marker)

    def test_process_error_marker_and_timeout_controls(self):
        cases = [("ordinary", 'print("DONE")', 5, "DONE", "pass"),
                 ("diagnostic", 'print("ERROR: artificial negative control")', 5, None, "fail"),
                 ("missing", 'print("not-terminal")', 5, "DONE", "fail"),
                 ("blocked", "import time; time.sleep(10)", .1, None, "fail"),
                 ("false_json", 'print(\'RAPIER_SYNTHESIS_WORKSHOP_SMOKE {"ok":false}\')', 5,
                  "RAPIER_SYNTHESIS_WORKSHOP_SMOKE", "fail")]
        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            for name, code, timeout, marker, status in cases:
                row = qualify.execute(name, [sys.executable, "-c", code], Path(temp), timeout, marker)
                self.assertEqual(row["status"], status)
                self.assertTrue(row["joined"])

    def test_actual_utf8_child_terminal_remains_exact_under_cp1252_default(self):
        marker = "RAPIER_SYNTHESIS_WORKSHOP_SMOKE"
        terminal = {"ok": True, "checks": 3, "failures": [],
                    "status": "Capture cancelled · Two crests · 512² · 樹"}
        payload = (marker + " " + json.dumps(terminal, ensure_ascii=False) + "\n").encode("utf-8")
        original_read_text = Path.read_text

        def cp1252_default(path, encoding=None, errors=None):
            return original_read_text(path, encoding=encoding or "cp1252", errors=errors)

        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            out = Path(temp)
            # The process writes actual UTF-8 bytes. Only the observer's omitted
            # encoding is made Windows-like; no log or report is normalized.
            with patch.object(Path, "read_text", cp1252_default):
                row = qualify.execute("utf8", [sys.executable, "-c",
                    "import sys; sys.stdout.buffer.write(" + repr(payload) + ")"], out, 5, marker)
            self.assertEqual(row["status"], "pass")
            self.assertEqual(row["returncode"], 0)
            self.assertTrue(row["joined"])
            self.assertEqual((out / "utf8.log").read_bytes(), payload)
            self.assertEqual(row["log_sha256"], hashlib.sha256(payload).hexdigest())
            self.assertEqual(row["terminal_report"], terminal)
            actual = json.loads((out / "utf8.process.json").read_text(encoding="utf-8"))
            self.assertEqual(actual["terminal_report"], terminal)
            # The original wrong-locale interpretation is observably distinct;
            # it cannot inherit the new exact UTF-8 report.
            self.assertNotEqual(qualify.terminal_report(payload.decode("cp1252"), marker), terminal)

    def test_utf8_terminal_survives_a_real_non_utf8_python_locale(self):
        marker = "RAPIER_SYNTHESIS_WORKSHOP_SMOKE"
        terminal = {"ok": True, "status": "Capture cancelled · 512²"}
        payload = (marker + " " + json.dumps(terminal, ensure_ascii=False) + "\n").encode("utf-8")
        with tempfile.TemporaryDirectory() as temp:
            script = "\n".join([
                "import json, locale, sys",
                "from pathlib import Path",
                "sys.path.insert(0, " + repr(str(Path(qualify.__file__).parent)) + ")",
                "import qualify",
                "out = Path(" + repr(temp) + ")",
                "payload = " + repr(payload),
                "(out / 'source.log').write_bytes(payload)",
                "legacy = (out / 'source.log').read_text(errors='replace')",
                "row = qualify.execute('locale', [sys.executable, '-c', 'import sys; sys.stdout.buffer.write(' + repr(payload) + ')'], out, 5, " + repr(marker) + ")",
                "print(json.dumps({'encoding': locale.getpreferredencoding(False), 'legacy': legacy, 'row': row}))",
            ])
            result = subprocess.run([sys.executable, "-c", script], capture_output=True, timeout=15,
                env={**os.environ, "LC_ALL": "C", "PYTHONUTF8": "0", "PYTHONCOERCE_C_LOCALE": "0"})
            self.assertEqual(result.returncode, 0, result.stderr.decode("utf-8", errors="replace"))
            observed = json.loads(result.stdout.splitlines()[-1])
            self.assertNotEqual(observed["legacy"], payload.decode("utf-8"))
            self.assertEqual(observed["row"]["status"], "pass")
            self.assertEqual(observed["row"]["terminal_report"], terminal)
            self.assertEqual((Path(temp) / "locale.log").read_bytes(), payload)

    def test_explicit_unrelated_cwd_with_spaces_is_used(self):
        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            root = Path(temp)
            cwd = root / "unrelated cwd with spaces"
            cwd.mkdir()
            row = qualify.execute("cwd", [sys.executable, "-c", "import os; print(os.getcwd()); print('DONE')"],
                                  root, 5, "DONE", cwd=cwd)
            self.assertEqual(row["status"], "pass")
            self.assertEqual((root / "cwd.log").read_text().splitlines()[0], str(cwd))

    def test_engine_control_status_is_preserved_and_not_reported_as_success(self):
        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            row = qualify.execute("exit-23", [sys.executable, "-c", "print('ENGINE_CONTROL'); raise SystemExit(23)"],
                                  Path(temp), 5, "ENGINE_CONTROL")
            self.assertEqual(row["returncode"], 23)
            self.assertEqual(row["status"], "fail")
            self.assertTrue(row["joined"])
            self.assertTrue(row["marker_present"])

    def test_package_timeout_and_false_terminal_keep_receipts(self):
        with tempfile.TemporaryDirectory() as temp:
            log = Path(temp) / "blocked.log"
            with self.assertRaises(RuntimeError):
                package_windows.checked([sys.executable, "-c", "import time; time.sleep(10)"], log, timeout=.1)
            self.assertTrue(json.loads(log.with_suffix(".process.json").read_text())["timed_out"])
            log = Path(temp) / "false-terminal.log"
            with self.assertRaises(RuntimeError):
                package_windows.checked([sys.executable, "-c", 'print(\'RAPIER_SYNTHESIS_WORKSHOP_SMOKE {"ok":false}\')'],
                                        log, "RAPIER_SYNTHESIS_WORKSHOP_SMOKE")
            self.assertFalse(json.loads(log.with_suffix(".process.json").read_text())["ok"])


if __name__ == "__main__": unittest.main()
