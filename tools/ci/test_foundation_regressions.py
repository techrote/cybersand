#!/usr/bin/env python3
"""Keep focused foundation replay subordinate to the original cases and gates."""

from dataclasses import replace
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import run_foundation_regressions as subject


class OriginalPopulationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.original = subject.runner.discover_cases()

    def test_actual_discovery_keeps_exact_original_objects(self):
        selected = subject.select_cases(self.original, "both")
        self.assertEqual([case.name for case in selected], list(subject.ORIGINAL_CASES.values()))
        for case in selected:
            self.assertIs(case, next(item for item in self.original if item.name == case.name))

    def test_missing_duplicate_shortened_or_headless_original_refuses(self):
        selected = subject.select_cases(self.original, "both")
        for invalid in (selected[:-1], selected + [selected[0]],
                        [replace(selected[0], timeout=60), selected[1]],
                        [replace(selected[0], requires_display=False), selected[1]],
                        [replace(selected[0], flags=("--script", "res://shortened.gd")), selected[1]]):
            with self.subTest(cases=invalid), self.assertRaises(ValueError):
                subject.select_cases(invalid, "both")

    def test_each_selection_is_named_and_unambiguous(self):
        for key, name in subject.ORIGINAL_CASES.items():
            self.assertEqual([case.name for case in subject.select_cases(self.original, key)], [name])
        with self.assertRaises(ValueError):
            subject.select_cases(self.original, "all")


class OriginalExecutionTests(unittest.TestCase):
    def exercise(self, failed_names):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        output = Path(temporary.name)
        cases = subject.select_cases(subject.runner.discover_cases(), "both")
        calls = []

        def original_run(godot, case, directory, role, **kwargs):
            calls.append((case, role))
            filename = case.name + ".log"
            (directory / filename).write_text("retained raw log\n", encoding="utf-8")
            failed = case.name in failed_names
            return {"name": case.name, "role": role, "status": "failed" if failed else "passed", "log": filename}, failed

        report = {"results": [], "log_sha256": {}, "executed_case_count": 0, "completed": False}
        with mock.patch.object(subject.runner, "run_case", side_effect=original_run):
            subject.execute_cases("original-engine", cases, output, report,
                                  subject.runner.scheduling.ExecutionBudget())
        return cases, calls, report

    def test_first_failed_original_does_not_hide_second_case(self):
        cases, calls, report = self.exercise({subject.ORIGINAL_CASES["water"]})
        self.assertEqual([case.name for case, _ in calls], ["import", *subject.ORIGINAL_CASES.values()])
        self.assertIs(calls[1][0], cases[0])
        self.assertIs(calls[2][0], cases[1])
        self.assertTrue(report["completed"])
        self.assertEqual(report["executed_case_count"], 2)
        self.assertEqual([row["status"] for row in report["results"]], ["passed", "failed", "passed"])

    def test_failed_import_leaves_originals_incomplete(self):
        _, calls, report = self.exercise({"import"})
        self.assertEqual([case.name for case, _ in calls], ["import"])
        self.assertFalse(report["completed"])
        self.assertEqual(report["executed_case_count"], 0)
        self.assertEqual(report["incomplete_cases"], list(subject.ORIGINAL_CASES.values()))
        self.assertEqual(report["incomplete_reason"], "import_failed")


if __name__ == "__main__":
    unittest.main()
