#!/usr/bin/env python3
"""Adversarial receipt controls; these do not replace the real Godot fixtures."""
import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_godot_regressions as runner

CASES = {
    "test_art_owner_evaluator_early_close": "ART_OWNER_EVALUATOR_EARLY_CLOSE",
    "test_art_owner_evaluator_sessions": "ART_OWNER_EVALUATOR_SESSIONS",
    "test_art_owner_evaluator_transition_close": "ART_OWNER_EVALUATOR_TRANSITION_CLOSE",
}


def receipt(name):
    row = {"checks": 41, "failures": 0, "physical_input_qualified": False}
    if name.endswith("_sessions"):
        row.update(workbench_instances=3, native_workers_retired=3,
                   owner_observer="actual", routes=["menu", "f2"])
    else:
        row.update(closing_entries=["res://main.tscn", "res://feature_launcher.tscn"],
                   pending_worker_was_started=True, stale_owner_callback_refused=True,
                   late_scene_injection="engine_deferred_observer_only")
    return row


def output(name, row=None):
    marker = CASES[name]
    row = receipt(name) if row is None else row
    prefix = "" if name.endswith("_early_close") else marker + "_RESULT " + json.dumps(row) + "\n"
    return prefix + marker + ": 41 checks, 0 failures\n"


class EvaluatorLifecycleContractTests(unittest.TestCase):
    def test_complete_original_receipt_shape_accepts_lf_and_crlf(self):
        for name in CASES:
            for newline in ("\n", "\r\n"):
                with self.subTest(name=name, newline=repr(newline)):
                    self.assertFalse(runner.case_diagnostic_error(name, output(name).replace("\n", newline), 0))

    def test_inherited_success_exit_cannot_replace_fixture_completion(self):
        for name in CASES:
            good = output(name)
            footer = good.splitlines()[-1] + "\n"
            for bad in ("", "ART_OWNER_TIMING_SAVED fixture.json\n", good.replace(footer, ""),
                        good + footer, good.replace("41 checks, 0 failures", "0 checks, 0 failures"),
                        good.replace("41 checks, 0 failures", "41 checks, 1 failures"),
                        good + "ERROR: native failure\n", good + "SCRIPT ERROR: failed assertion\n"):
                with self.subTest(name=name, bad=bad):
                    self.assertTrue(runner.case_diagnostic_error(name, bad, 0))
            for code in (None, False, True, 0.0, 1, -9, 3221225477):
                with self.subTest(name=name, code=repr(code)):
                    self.assertTrue(runner.case_diagnostic_error(name, good, code))

    def test_json_requires_one_strict_complete_record(self):
        for name in list(CASES)[1:]:
            good = output(name)
            record, footer = good.splitlines()
            prefix = CASES[name] + "_RESULT "
            raw = record[len(prefix):]
            for bad in (footer + "\n", record + "\n" + good,
                        prefix + "{" + "\n" + footer,
                        prefix + "[]\n" + footer,
                        prefix + raw.replace('"checks": 41', '"checks": 41, "checks": 41') + "\n" + footer,
                        prefix + raw.replace('"checks": 41', '"checks": NaN') + "\n" + footer):
                with self.subTest(name=name, bad=bad):
                    self.assertTrue(runner.case_diagnostic_error(name, bad, 0))
            for key, value in (("checks", True), ("checks", 41.0), ("checks", 40),
                               ("failures", False), ("failures", 1), ("failures", []),
                               ("physical_input_qualified", True), ("physical_input_qualified", 0)):
                row = receipt(name)
                row[key] = value
                with self.subTest(name=name, key=key, value=value):
                    self.assertTrue(runner.case_diagnostic_error(name, output(name, row), 0))

    def test_session_receipt_requires_all_three_retired_owners_and_both_routes(self):
        name = "test_art_owner_evaluator_sessions"
        for key, value in (("workbench_instances", True), ("workbench_instances", 2),
                           ("native_workers_retired", 2), ("native_workers_retired", True),
                           ("owner_observer", "mock"), ("routes", ["menu"]), ("routes", ["f2", "menu"])):
            row = receipt(name)
            row[key] = value
            with self.subTest(key=key, value=value):
                self.assertTrue(runner.case_diagnostic_error(name, output(name, row), 0))
        row = receipt(name)
        del row["native_workers_retired"]
        self.assertTrue(runner.case_diagnostic_error(name, output(name, row), 0))

    def test_pending_scene_receipt_requires_both_real_entries_and_boolean_observation(self):
        name = "test_art_owner_evaluator_transition_close"
        for key, value in (("closing_entries", ["res://main.tscn"]),
                           ("closing_entries", ["res://feature_launcher.tscn", "res://main.tscn"]),
                           ("stale_owner_callback_refused", False), ("stale_owner_callback_refused", 1),
                           ("late_scene_injection", "ordinary_navigation"), ("late_scene_injection", ""),
                           ("pending_worker_was_started", 1), ("pending_worker_was_started", None)):
            row = receipt(name)
            row[key] = value
            with self.subTest(key=key, value=value):
                self.assertTrue(runner.case_diagnostic_error(name, output(name, row), 0))
        row = receipt(name)
        row["pending_worker_was_started"] = False
        self.assertFalse(runner.case_diagnostic_error(name, output(name, row), 0))

    def test_registered_graphics_keep_windows_angle_and_original_watchdogs(self):
        cases = {case.name: case for case in runner.discover_cases()}
        for name in CASES:
            case = cases[name]
            graphical = not name.endswith("_early_close")
            with self.subTest(name=name):
                self.assertEqual(case.timeout, 3940)
                self.assertEqual(case.requires_display, graphical)
                self.assertTrue(runner.architecture_context.windows_applicable(case))
                for platform in ("linux", "win32"):
                    command = runner.case_command("godot", case, platform)
                    self.assertEqual("--headless" in command, not graphical)
                    if graphical:
                        self.assertIn("opengl3_angle" if platform == "win32" else "x11", command)


if __name__ == "__main__":
    unittest.main()
