import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest

import owner_entry as gate


class InstalledOwnerEntryTests(unittest.TestCase):
    def rows(self):
        return [dict(name=name, status="passed", natural_completion=True, returncode=0,
                     timeout_kind=None, launch_error=None, diagnostic_error=False,
                     skip_messages=[], runner_refused=False, requires_display=index < 2)
                for index, name in enumerate(gate.NAMES)]

    def test_complete_original_lifecycle_population(self):
        gate.validate_results(self.rows())

    def test_missing_duplicate_and_reordered_populations_refused(self):
        rows = self.rows()
        for candidate in ([], rows[:-1], rows + rows[:1], list(reversed(rows))):
            with self.subTest(candidate=[r["name"] for r in candidate]), self.assertRaises(ValueError):
                gate.validate_results(candidate)

    def test_false_or_incomplete_success_refused(self):
        for key, value in (("status", "skipped"), ("natural_completion", False),
                           ("returncode", True), ("returncode", 1), ("timeout_kind", "case"),
                           ("launch_error", "refused"), ("diagnostic_error", True),
                           ("skip_messages", ["incomplete"]), ("runner_refused", True),
                           ("requires_display", False)):
            rows = self.rows()
            rows[0][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                gate.validate_results(rows)

    def test_early_close_keeps_registered_headless_contract(self):
        rows = self.rows()
        rows[-1]["requires_display"] = True
        with self.assertRaises(ValueError):
            gate.validate_results(rows)

    def test_later_log_mutation_is_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            row = self.rows()[0]
            row['log'] = row['name'] + '.log'
            path = root / row['log']
            path.write_text('original actual output\n')
            row['log_sha256'] = gate.package_identity.digest(path)
            checker = SimpleNamespace(case_diagnostic_error=lambda *_args: False)
            gate.readback_originals(checker, [row], root)
            path.write_text('later replaced output\n')
            with self.assertRaisesRegex(ValueError, 'process log changed'):
                gate.readback_originals(checker, [row], root)

    def test_original_footer_refusal_overrides_success_row(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            row = self.rows()[0]
            row['log'] = row['name'] + '.log'
            (root / row['log']).write_text('zero exit without completed assertions\n')
            row['log_sha256'] = gate.package_identity.digest(root / row['log'])
            checker = SimpleNamespace(case_diagnostic_error=lambda *_args: True)
            with self.assertRaisesRegex(ValueError, 'completion receipt was refused'):
                gate.readback_originals(checker, [row], root)

    def receipts(self, root):
        values = {
            "installed-result.json": {"status": "passed", "actual_launcher": True,
                "source_commit": "a" * 40, "display": "Windows", "automatic_model_requests": False},
            "installed-execution.json": {"exit_code": 0, "timed_out": False,
                "launcher_working_directory_outside_package": True},
            "art-responsiveness.json": {"source_commit": "a" * 40, "teardown_completed": True,
                "automatic_requests": False, "events": [{"event": "workbench_ready"}]},
        }
        for name, value in values.items():
            (root / name).write_text(json.dumps(value))
        (root / "workbench.log").write_text("actual launcher log\n")
        return values

    def test_prior_shipped_cmd_receipts_are_bound_by_original_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            self.receipts(root)
            digests = gate.launcher_receipts(root, "a" * 40)
            self.assertEqual(len(digests), 4)
            self.assertTrue(all(len(value) == 64 for value in digests.values()))

    def test_other_source_or_unfinished_actual_launcher_refused(self):
        controls = (("installed-result.json", "source_commit", "b" * 40),
                    ("installed-result.json", "display", "headless"),
                    ("installed-result.json", "actual_launcher", False),
                    ("installed-execution.json", "timed_out", True),
                    ("installed-execution.json", "exit_code", True),
                    ("art-responsiveness.json", "teardown_completed", False),
                    ("art-responsiveness.json", "events", []))
        for name, key, value in controls:
            with self.subTest(name=name, key=key), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                values = self.receipts(root)
                values[name][key] = value
                (root / name).write_text(json.dumps(values[name]))
                with self.assertRaises(ValueError):
                    gate.launcher_receipts(root, "a" * 40)


if __name__ == "__main__":
    unittest.main()
